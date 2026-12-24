// `ordnePlanAenderungEin`: wie weit eine Änderung an einer Stromlaufplanaufgabe
// reicht. Ob sich ein Plan geändert hat, sagt allein der Fingerabdruck des
// Kerns: Was ihn ändert, ist mindestens `PlanSchaltungGeaendert`.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_aenderung.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

Map<String, Object?> _beispiel(String name) => (jsonDecode(
  File('test/stromlaufplan/beispiele/$name/aufgabe.json').readAsStringSync(),
) as Map).cast();

T _kopie<T>(T wert) => jsonDecode(jsonEncode(wert)) as T;

Stromlaufplanaufgabe _aufgabe(Map<String, Object?> json) =>
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(json, 'Aufgabe'));

List<Map<String, Object?>> _liste(Object? wert) =>
    (wert as List).cast<Map>().map((m) => m.cast<String, Object?>()).toList();

Map<String, Object?> _bauteil(
  Map<String, Object?> plan,
  String bmk, [
  int n = 0,
]) => _liste(plan['bauteile']).where((b) => b['bmk'] == bmk).elementAt(n);

void main() {
  late JsStromlaufplanPruefkern kern;

  setUpAll(() async => kern = await JsStromlaufplanPruefkern.laden());
  tearDownAll(() => kern.freigeben());

  /// Die Änderung, die [aendere] an der Aufgabe `selbsthaltung` bewirkt. Mit
  /// einem freien Textbauteil in Vorgabe und Musterlösung, damit sich dessen
  /// Text ändern lässt.
  PlanAenderung einordnen(void Function(Map<String, Object?> aufgabe) aendere) {
    final alt = _kopie(_beispiel('selbsthaltung'));
    for (final k in ['ausgangsstellung', 'musterloesung']) {
      ((alt[k] as Map)['bauteile'] as List).add({
        'id': 'T1',
        'typ': 'text',
        'x': 500,
        'y': 60,
        'text': 'Rechtslauf',
      });
    }
    final neu = _kopie(alt);
    aendere(neu);
    return ordnePlanAenderungEin(kern, _aufgabe(alt), _aufgabe(neu));
  }

  Map<String, Object?> muster(Map<String, Object?> a) =>
      (a['musterloesung'] as Map).cast();
  Map<String, Object?> vorgabe(Map<String, Object?> a) =>
      (a['ausgangsstellung'] as Map).cast();

  group('PlanNurForm', () {
    final faelle = <String, void Function(Map<String, Object?>)>{
      'der Titel': (a) => a['titel'] = 'Ein anderer Titel',
      'der Aufgabentext': (a) => a['aufgabentext'] = 'Anderer Text',
      'der Text eines Betriebsmittels': (a) =>
          _liste(a['betriebsmittel']).first['text'] = 'Anders genannt',
      'die Reihenfolge der Betriebsmittel': (a) =>
          a['betriebsmittel'] = (a['betriebsmittel'] as List).reversed.toList(),
      'die Reihenfolge der Anforderungen': (a) =>
          a['anforderungen'] = (a['anforderungen'] as List).reversed.toList(),
      'ein Anzeige-Schalter': (a) => (a['anzeige'] as Map)['feedback'] = false,
      'der Versatz von Beschriftungen': (a) {
        for (final b in _liste(muster(a)['bauteile'])) {
          b['lage'] = {
            'bmk': [9, -9],
            'text': [2, 2],
          };
        }
      },
      'der Inhalt eines freien Textes': (a) =>
          _liste(muster(a)['bauteile']).last['text'] = 'Ganz anderer Text',
      'die Festsetzung eines Bauteils (fest)': (a) =>
          _liste(vorgabe(a)['bauteile']).first['fest'] = true,
      'die Reihenfolge der Bauteile und Leitungen': (a) {
        muster(a)['bauteile'] = (muster(a)['bauteile'] as List).reversed
            .toList();
        muster(a)['leitungen'] = (muster(a)['leitungen'] as List).reversed
            .toList();
      },
      'die Reihenfolge der Felder': (a) {
        final m = muster(a);
        a['musterloesung'] = {
          for (final k in m.keys.toList().reversed) k: m[k],
        };
      },
    };
    faelle.forEach((name, aendere) {
      test(name, () => expect(einordnen(aendere), isA<PlanNurForm>()));
    });

    test('ohne jede Änderung', () {
      expect(einordnen((_) {}), isA<PlanNurForm>());
    });
  });

  group('PlanSchaltungGeaendert', () {
    final faelle = <String, void Function(Map<String, Object?>)>{
      'ein Bauteil der Musterlösung wird verschoben': (a) =>
          _bauteil(muster(a), 'S0')['x'] = 999,
      'eine Leitung der Musterlösung fällt weg': (a) =>
          (muster(a)['leitungen'] as List).removeLast(),
      'eine Leitung wird verlegt': (a) =>
          _liste(muster(a)['leitungen']).first['punkte'] = [
            [1, 1],
            [2, 2],
          ],
      'ein Bauteil bekommt ein anderes Kennzeichen': (a) =>
          _bauteil(muster(a), 'P1')['bmk'] = 'P2',
      'ein Bauteil bekommt einen anderen Typ': (a) =>
          _bauteil(muster(a), 'S1')['typ'] = 'taster_oe',
      'eine Anschlussbezeichnung ändert sich': (a) =>
          _bauteil(muster(a), 'S0')['anschluesse'] = {'o': '11', 'u': '99'},
      'das Gerät wird gedreht': (a) => _bauteil(muster(a), 'M1')['dreh'] = 90,
      'die Vorgabe ändert sich': (a) =>
          _liste(vorgabe(a)['bauteile']).first['x'] = 12345,
      'Strompfadnummern kommen dazu': (a) => muster(a)['strompfade'] = [
        {'x': 100, 'nr': '1'},
      ],
      'eine Anforderung': (a) => _liste(a['anforderungen']).first['punkte'] = 7,
      'der Text einer Anforderung': (a) =>
          _liste(a['anforderungen']).first['text'] = 'Anders',
      'eine Anforderung fällt weg': (a) =>
          (a['anforderungen'] as List).removeLast(),
      'eine Gegenprobe': (a) => _liste(a['gegenproben']).first['punkte'] = 3,
      'die Gegenproben fehlen': (a) => a.remove('gegenproben'),
      'die Beschriftungsstufe': (a) =>
          (a['beschriftung'] as Map)['kennzeichen'] = 'freitext',
      'die Sperre der Vorgabe': (a) => a['vorgabe_gesperrt'] = true,
      'der Anlaufschutz': (a) =>
          _liste(a['betriebsmittel']).last['anlaufschutz'] = true,
      'ein unbekanntes Feld der Aufgabe': (a) => a['neu'] = 1,
      'ein unbekanntes Feld der Anzeige': (a) =>
          (a['anzeige'] as Map)['neu'] = true,
    };
    faelle.forEach((name, aendere) {
      test(name, () {
        final r = einordnen(aendere);
        expect(r, isA<PlanSchaltungGeaendert>());
      });
    });

    test('die Musterlösung wird als geändert gemeldet, die Vorgabe nicht', () {
      final m = einordnen((a) => _bauteil(muster(a), 'S0')['x'] = 999);
      expect((m as PlanSchaltungGeaendert).musterloesungGeaendert, isTrue);
      final v = einordnen(
        (a) => _liste(vorgabe(a)['bauteile']).first['x'] = 12345,
      );
      expect((v as PlanSchaltungGeaendert).musterloesungGeaendert, isFalse);
    });

    test('Anforderungen und Gegenproben sind einzeln gemeldet', () {
      final a = einordnen(
        (a) => _liste(a['anforderungen']).first['punkte'] = 7,
      );
      expect(a.anforderungenGeaendert, isTrue);
      expect(a.gegenprobenGeaendert, isFalse);
      final g = einordnen((a) => _liste(a['gegenproben']).first['punkte'] = 3);
      expect(g.anforderungenGeaendert, isFalse);
      expect(g.gegenprobenGeaendert, isTrue);
    });
  });

  group('PlanBetriebsmittelGeaendert', () {
    test(
      'ein neues Kennzeichen nennt die Anforderungen, die das alte lesen',
      () {
        final r = einordnen((a) {
          _liste(a['betriebsmittel'])
                  .singleWhere((b) => b['kennzeichen'] == 'Q1')['kennzeichen'] =
              'Q9';
        });
        expect(r, isA<PlanBetriebsmittelGeaendert>());
        final ids = (r as PlanBetriebsmittelGeaendert).betroffeneAnforderungen
            .map((a) => a.id)
            .toList();
        expect(ids, contains('einschalten'));
        expect(ids, isNot(contains('laeuft')));
        final alt = _aufgabe(_beispiel('selbsthaltung'));
        for (final a in r.betroffeneAnforderungen) {
          expect(a.ausdruck, contains('Q1'));
        }
        expect(
          ids.length,
          alt.anforderungen
              .where((a) => (a.ausdruck ?? '').contains('Q1'))
              .length,
        );
      },
    );

    test('eine andere Art', () {
      final r = einordnen(
        (a) => _liste(a['betriebsmittel']).first['art'] = 'schalter',
      );
      expect(r, isA<PlanBetriebsmittelGeaendert>());
    });

    test('eine weitere zulässige Art', () {
      final r = einordnen(
        (a) => _liste(a['betriebsmittel']).singleWhere(
          (b) => b['kennzeichen'] == 'F2',
        )['auch_zulaessig'] = ['motorschutzschalter'],
      );
      expect(r, isA<PlanBetriebsmittelGeaendert>());
    });

    test('ein Betriebsmittel fällt weg oder kommt dazu', () {
      expect(
        einordnen((a) => (a['betriebsmittel'] as List).removeLast()),
        isA<PlanBetriebsmittelGeaendert>(),
      );
      expect(
        einordnen(
          (a) => (a['betriebsmittel'] as List).add({
            'kennzeichen': 'S5',
            'art': 'taster',
          }),
        ),
        isA<PlanBetriebsmittelGeaendert>(),
      );
    });

    test('die Sollzeit eines Betriebsmittels', () {
      final r = einordnen((a) => _liste(a['betriebsmittel']).first['zeit'] = 5);
      expect(r, isA<PlanBetriebsmittelGeaendert>());
    });

    test('mit Änderungen an Anforderungen und Gegenproben zugleich', () {
      final r = einordnen((a) {
        _liste(a['betriebsmittel']).first['art'] = 'schalter';
        _liste(a['anforderungen']).first['punkte'] = 7;
        _liste(a['gegenproben']).first['punkte'] = 3;
      });
      expect(r.anforderungenGeaendert, isTrue);
      expect(r.gegenprobenGeaendert, isTrue);
    });

    test('ein altes Kennzeichen, das sich im Ausdruck nicht sicher finden lässt: alle', () {
      final alt = _kopie(_beispiel('selbsthaltung'));
      _liste(alt['betriebsmittel'])
              .singleWhere((b) => b['kennzeichen'] == 'Q1')['kennzeichen'] =
          'Q 1';
      final r = ordnePlanAenderungEin(
        kern,
        _aufgabe(alt),
        _aufgabe(_beispiel('selbsthaltung')),
      );
      expect(
        (r as PlanBetriebsmittelGeaendert).betroffeneAnforderungen,
        hasLength(_aufgabe(alt).anforderungen.length),
      );
    });
  });

  group('der Fingerabdruck entscheidet', () {
    // Was auch immer an einem Plan ändert, was die Bewertung liest, ändert den
    // Fingerabdruck: Dann ist die Einordnung nie PlanNurForm. Die Änderungen
    // reichen von Kleinigkeiten bis zu allem, was ein Plan hat.
    final aenderungen = <String, void Function(Map<String, Object?>)>{
      'x eines Bauteils': (p) => _liste(p['bauteile']).first['x'] = 1,
      'y eines Bauteils': (p) => _liste(p['bauteile']).first['y'] = 1,
      'dreh': (p) => _liste(p['bauteile']).last['dreh'] = 90,
      'Typ': (p) => _bauteil(p, 'S0')['typ'] = 'taster_s',
      'Kennzeichen': (p) => _bauteil(p, 'S0')['bmk'] = 'S7',
      'Anschlussbezeichnung': (p) =>
          _bauteil(p, 'S0')['anschluesse'] = {'o': '11', 'u': '99'},
      'Zeit': (p) => _bauteil(p, 'Q1', 1)['zeit'] = 5,
      'Länge einer Schiene': (p) => _liste(p['bauteile']).first['laenge'] = 1,
      'Leiter einer Schiene': (p) =>
          _liste(p['bauteile']).first['leiter'] = 'L2',
      'Punkte einer Leitung': (p) => _liste(p['leitungen']).first['punkte'] = [
        [1, 2],
        [3, 4],
      ],
      'Ende einer Leitung': (p) =>
          _liste(p['leitungen']).first['nach'] = 'B1.o',
      'Leitung fällt weg': (p) => (p['leitungen'] as List).removeLast(),
      'Bauteil fällt weg': (p) => (p['bauteile'] as List).removeLast(),
      'Strompfadnummer': (p) => p['strompfade'] = [
        {'x': 1, 'nr': '1'},
      ],
      'Kennung': (p) => _liste(p['bauteile']).first['id'] = 'B77',
      'Text mit falschem Typ': (p) => _liste(p['bauteile']).first['text'] = 5,
    };

    // Die Vorgabe der Beispiele hat nur Schienen und ein paar Geräte, keine
    // Leitungen.
    const nurMuster = {
      'Typ',
      'Kennzeichen',
      'Anschlussbezeichnung',
      'Zeit',
      'Punkte einer Leitung',
      'Ende einer Leitung',
      'Leitung fällt weg',
    };
    for (final k in ['musterloesung', 'ausgangsstellung']) {
      aenderungen.forEach((name, aendere) {
        if (k == 'ausgangsstellung' && nurMuster.contains(name)) return;
        test('$k: $name', () {
          final alt = _kopie(_beispiel('selbsthaltung'));
          final neu = _kopie(alt);
          aendere((neu[k] as Map).cast());
          final a = _aufgabe(alt);
          final n = _aufgabe(neu);
          final vorher = kern.fingerabdruck(
            (k == 'musterloesung' ? a.musterloesung : a.ausgangsstellung)!,
          );
          final nachher = kern.fingerabdruck(
            (k == 'musterloesung' ? n.musterloesung : n.ausgangsstellung)!,
          );
          final r = ordnePlanAenderungEin(kern, a, n);
          if (jsonEncode(vorher) != jsonEncode(nachher)) {
            expect(r, isNot(isA<PlanNurForm>()));
          }
          expect(
            jsonEncode(vorher) != jsonEncode(nachher),
            isTrue,
            reason: 'die Änderung verändert den Fingerabdruck',
          );
        });
      });
    }

    test('was den Fingerabdruck nicht ändert, bleibt PlanNurForm', () {
      final alt = _beispiel('selbsthaltung');
      final neu = _kopie(alt);
      for (final b in _liste((neu['musterloesung'] as Map)['bauteile'])) {
        b['lage'] = {
          'bmk': [5, 5],
        };
        b['fest'] = true;
      }
      final a = _aufgabe(alt);
      final n = _aufgabe(neu);
      expect(
        kern.fingerabdruck(n.musterloesung!),
        kern.fingerabdruck(a.musterloesung!),
      );
      expect(ordnePlanAenderungEin(kern, a, n), isA<PlanNurForm>());
    });
  });

  group('fehlende Pläne', () {
    test('keine Musterlösung vor und nach der Änderung: gleich', () {
      final alt = _beispiel('selbsthaltung')..remove('musterloesung');
      final neu = _kopie(alt)..['titel'] = 'Neu';
      expect(
        ordnePlanAenderungEin(kern, _aufgabe(alt), _aufgabe(neu)),
        isA<PlanNurForm>(),
      );
    });

    test('eine Musterlösung kommt dazu oder fällt weg', () {
      final voll = _beispiel('selbsthaltung');
      final leer = _kopie(voll)..remove('musterloesung');
      final dazu = ordnePlanAenderungEin(kern, _aufgabe(leer), _aufgabe(voll));
      final weg = ordnePlanAenderungEin(kern, _aufgabe(voll), _aufgabe(leer));
      for (final r in [dazu, weg]) {
        expect((r as PlanSchaltungGeaendert).musterloesungGeaendert, isTrue);
      }
    });

    test('ein Plan, den der Kern nicht lesen kann, gilt als geändert', () {
      final alt = _beispiel('selbsthaltung');
      final neu = _kopie(alt);
      (neu['musterloesung'] as Map)['bauteile'] = [
        {'id': 'B1', 'typ': 'schiene', 'x': 1, 'y': 1},
      ];
      final r = ordnePlanAenderungEin(kern, _aufgabe(alt), _aufgabe(neu));
      expect(r, isNot(isA<PlanNurForm>()));
    });
  });

  test('Stromlaufplan.ausJson und der Fingerabdruck lesen dieselben Pläne', () {
    final plan = Stromlaufplan.ausJson(
      JsonObjekt.von(
        (_beispiel('selbsthaltung')['musterloesung'] as Map).cast(),
        'Plan',
      ),
    );
    expect(kern.fingerabdruck(plan), hasLength(5));
  });
}
