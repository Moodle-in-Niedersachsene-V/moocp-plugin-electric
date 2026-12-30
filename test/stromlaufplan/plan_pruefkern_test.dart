// Der Prüfkern des Stromlaufplans über QuickJS, wie das Plugin ihn aufruft:
// Die Beispiele aus Issue #60 treffen ihr erwartetes Ergebnis, Fehler kommen
// als die vereinbarten Ausnahmen, und die Auswertung für die STACK-Frage
// stimmt mit dem Kennzeichen des Kerns überein.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bericht.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

String _lies(String pfad) => File(pfad).readAsStringSync();

Stromlaufplanaufgabe _aufgabe(String beispiel) =>
    Stromlaufplanaufgabe.ausJsonText(
      _lies('test/stromlaufplan/beispiele/$beispiel/aufgabe.json'),
    );

Stromlaufplan _loesung(String beispiel, String name) =>
    Stromlaufplan.ausJsonText(
      _lies('test/stromlaufplan/beispiele/$beispiel/loesungen/$name.json'),
    );

/// Die Aufgabe mit einer Änderung am JSON.
Stromlaufplanaufgabe _geaendert(
  Stromlaufplanaufgabe aufgabe,
  void Function(Map<String, Object?> json) aendere,
) {
  final json = (jsonDecode(jsonEncode(aufgabe.alsJson())) as Map)
      .cast<String, Object?>();
  aendere(json);
  return Stromlaufplanaufgabe.ausJson(JsonObjekt.von(json, 'Aufgabe'));
}

/// Punkte der Lösungen, wie `verhalten_test.dart` und `formregeln_test.dart`
/// sie festhalten (Verhalten und Form zusammen).
const _punkte = {
  'selbsthaltung': {
    'muster': 31,
    'ohne-sicherung': 29,
    'beschriftung-falsch': 26,
    'ohne-selbsthaltung': 28,
    'motor-am-netz': 22,
    'pol-ueberbrueckt': 23,
    'kurzschluss-taster': 16,
    'schuetz-dauernd-erregt': 11,
    'aus-als-schliesser': 12,
    'leer': 0,
    'flattert': 0,
  },
  'wendeschuetz': {
    'muster': 30,
    'ohne-sicherung': 28,
    'ohne-selbsthaltung': 28,
    'ohne-verriegelung': 23,
    'pol-ueberbrueckt': 28,
    'kurzschluss-taster': 8,
    'leer': 0,
    'flattert': 0,
  },
  'stern-dreieck': {
    'muster': 30,
    'ohne-sicherung': 28,
    'ohne-selbsthaltung': 28,
    'ohne-verriegelung': 7,
    'pol-ueberbrueckt': 28,
    'kurzschluss-taster': 7,
    'leer': 0,
    'flattert': 0,
  },
  'wendeschuetz-logo': {
    'anders-richtig': 30,
    'aus-in-der-liste-als-schliesser': 29,
    'beschriftung-falsch': 29,
    'eingang-nicht-verdrahtet': 0,
    'flattert': 0,
    'leer': 0,
    'motorschutz-nur-im-spulenkreis': 27,
    'muster': 30,
    'ohne-selbsthaltung': 26,
    'ohne-sicherung': 28,
    'verriegelung-nur-im-programm': 24,
  },
};

void main() {
  late JsStromlaufplanPruefkern kern;

  setUpAll(() async => kern = await JsStromlaufplanPruefkern.laden());
  tearDownAll(() => kern.freigeben());

  group('bewerte', () {
    for (final MapEntry(key: beispiel, value: faelle) in _punkte.entries) {
      for (final MapEntry(key: name, value: punkte) in faelle.entries) {
        test('$beispiel/$name: $punkte Punkte', () {
          final aufgabe = _aufgabe(beispiel);
          final bericht = kern.bewerte(aufgabe, [
            _loesung(beispiel, name),
          ]).single;
          expect(bericht.gueltig, isTrue, reason: '${bericht.fehler}');
          expect(bericht.punkte, punkte);
        });
      }
    }

    test(
      'die Musterlösung bekommt alle Punkte und der Bericht hat seine Form',
      () {
        final aufgabe = _aufgabe('selbsthaltung');
        final b = kern.bewerte(aufgabe, [
          _loesung('selbsthaltung', 'muster'),
        ]).single;
        expect(b.hoechstpunkte, 31);
        expect(b.punkte, b.hoechstpunkte);
        expect(b.schwingt, isFalse);
        expect([for (final q in b.quellen) q.name], ['S0', 'S1', 'F2']);
        expect(b.quellen.any((q) => q.fremd), isFalse);
        expect(b.hinweise, isEmpty);
        expect(b.ergebnisse.first.id, 'stabil');
        expect(b.ergebnisse.first.erfuellt, isTrue);
        expect(b.ergebnisse.first.art, isNull);
        expect(
          [for (final e in b.ergebnisse.skip(1)) e.id],
          [for (final a in aufgabe.anforderungen) a.id],
        );
        expect(b.ergebnisse.fold(0, (s, e) => s + e.erreicht), 31);
        final form = b.ergebnisse.firstWhere((e) => e.art == 'form');
        expect(form.regel, isNotNull);
        expect(form.verstoesse, isEmpty);
        final funktion = b.ergebnisse.firstWhere(
          (e) => e.kategorie == 'funktion',
        );
        expect(funktion.verstoesse, isNull);
      },
    );

    test('eine verletzte Anforderung hat ein Gegenbeispiel', () {
      final b = kern.bewerte(_aufgabe('selbsthaltung'), [
        _loesung('selbsthaltung', 'ohne-selbsthaltung'),
      ]).single;
      final z = b.ergebnisse.singleWhere((e) => e.id == 'selbsthaltung');
      expect(z.erfuellt, isFalse);
      expect(z.erreicht, 0);
      expect(z.start, isNotNull);
      expect(z.ablauf, isNotEmpty);
      expect(z.ablauf!.first, isA<PlanSchritt>());
      expect(z.gegenbeispiel!.first, startsWith('Einschalten'));
      expect(z.gegenbeispiel, hasLength(z.ablauf!.length + 1));
    });

    test('Formverstöße nennen Bauteile und Satz', () {
      final b = kern.bewerte(_aufgabe('selbsthaltung'), [
        _loesung('selbsthaltung', 'ohne-sicherung'),
      ]).single;
      final z = b.ergebnisse.singleWhere((e) => e.regel == 'absicherung');
      expect(z.erfuellt, isFalse);
      expect(z.verstoesse, hasLength(2));
      expect(z.verstoesse!.first.bauteile, isNotEmpty);
      expect(z.verstoesse!.first.text, contains('nicht abgesichert'));
      expect(z.erreicht, 0);
    });

    test('ein Flattern schwingt und hat keine Punkte', () {
      final b = kern.bewerte(_aufgabe('wendeschuetz'), [
        _loesung('wendeschuetz', 'flattert'),
      ]).single;
      expect(b.schwingt, isTrue);
      final stabil = b.ergebnisse.first;
      expect(stabil.erfuellt, isFalse);
      expect(stabil.schwingend, isNotEmpty);
      expect(
        b.ergebnisse
            .where((e) => e.nichtAngerechnet)
            .every((e) => e.grund!.contains('schwingt')),
        isTrue,
      );
      expect(
        b.ergebnisse.map(
          (e) => (e.nichtAngerechnet, e.erreichtOhneVoraussetzung),
        ),
        everyElement(anyOf((false, null), (true, 0))),
      );
    });

    test('der leere Plan nennt, was fehlt', () {
      final b = kern.bewerte(_aufgabe('selbsthaltung'), [
        _loesung('selbsthaltung', 'leer'),
      ]).single;
      expect(b.hinweise, contains('M1 fehlt im Plan.'));
      expect(
        b.ergebnisse.where((e) => e.fehlt != null).first.fehlt,
        isNotEmpty,
      );
    });

    test('ein Bericht je Plan in der Reihenfolge der Pläne', () {
      final aufgabe = _aufgabe('selbsthaltung');
      final berichte = kern.bewerte(aufgabe, [
        _loesung('selbsthaltung', 'leer'),
        _loesung('selbsthaltung', 'muster'),
        _loesung('selbsthaltung', 'ohne-sicherung'),
      ]);
      expect([for (final b in berichte) b.punkte], [0, 31, 29]);
      expect(kern.bewerte(aufgabe, const []), isEmpty);
    });

    test('ein Plan mit Fehlern ist kein Ausnahmefall', () {
      final plan = _loesung('selbsthaltung', 'muster');
      final doppelt = Stromlaufplan(
        bauteile: [...plan.bauteile, plan.bauteile.first],
        leitungen: plan.leitungen,
        strompfade: plan.strompfade,
      );
      final b = kern.bewerte(_aufgabe('selbsthaltung'), [doppelt]).single;
      expect(b.gueltig, isFalse);
      expect(b.fehler, isNotEmpty);
      expect(b.punkte, 0);
      expect(b.ergebnisse, isEmpty);
      expect(b.hoechstpunkte, 31);
    });

    test('eine Aufgabe, die sich nicht bewerten lässt, wirft FormatFehler', () {
      final kaputt = _geaendert(_aufgabe('selbsthaltung'), (j) {
        (j['betriebsmittel'] as List).first['art'] = 'gibtsnicht';
      });
      expect(
        () => kern.bewerte(kaputt, [Stromlaufplan.leer]),
        throwsA(
          isA<FormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('gibtsnicht'),
          ),
        ),
      );
    });
  });

  group('aufgabeFehler und schaltungsfehler', () {
    test('die Beispielaufgaben haben keinen Fehler', () {
      for (final beispiel in _punkte.keys) {
        expect(
          kern.aufgabeFehler(_aufgabe(beispiel)),
          isEmpty,
          reason: beispiel,
        );
      }
    });

    test('Sätze zu einer fehlerhaften Aufgabe', () {
      final kaputt = _geaendert(_aufgabe('selbsthaltung'), (j) {
        (j['anforderungen'] as List).first['ausdruck'] = 'laeuft und';
        (j['anforderungen'] as List)[1]['setzt_voraus'] = ['unbekannt'];
      });
      final saetze = kern.aufgabeFehler(kaputt);
      expect(saetze, hasLength(greaterThanOrEqualTo(2)));
      expect(saetze.any((s) => s.contains('unbekannt')), isTrue);
    });

    test('Fehler eines Plans', () {
      final aufgabe = _aufgabe('selbsthaltung');
      expect(
        kern.schaltungsfehler(aufgabe, _loesung('selbsthaltung', 'muster')),
        isEmpty,
      );
      final plan = _loesung('selbsthaltung', 'muster');
      final doppelt = Stromlaufplan(
        bauteile: [...plan.bauteile, plan.bauteile.first],
        leitungen: plan.leitungen,
      );
      expect(kern.schaltungsfehler(aufgabe, doppelt), isNotEmpty);
    });
  });

  group('steigende', () {
    final aufgabe = _aufgabe('selbsthaltung');

    test('die Betriebsmittel unter steigt(...)', () {
      expect(kern.steigende(aufgabe, 'steigt(S1)'), {'S1'});
      expect(
        kern.steigende(aufgabe, 'steigt(Q1) oder nicht steigt(P1) und M1'),
        {'Q1', 'P1'},
      );
      expect(kern.steigende(aufgabe, 'S1 und Q1'), isEmpty);
    });

    test('ein Ausdruck, der sich nicht lesen lässt, ergibt nichts', () {
      expect(kern.steigende(aufgabe, 'steigt('), isEmpty);
      expect(kern.steigende(aufgabe, 'steigt(Unbekannt)'), isEmpty);
    });

    test('die Aufgabe selbst ändert sich dadurch nicht', () {
      final vorher = jsonEncode(aufgabe.alsJson());
      kern.steigende(aufgabe, 'steigt(S1)');
      expect(jsonEncode(aufgabe.alsJson()), vorher);
    });
  });

  group('formverstoesse', () {
    test('die Musterlösung verstößt gegen keine Regel', () {
      final f = kern.formverstoesse(
        _aufgabe('selbsthaltung'),
        _loesung('selbsthaltung', 'muster'),
      );
      expect(f.gueltig, isTrue);
      expect(f.regeln.keys, {
        'kennzeichen',
        'anschluesse',
        'strompfade',
        'absicherung',
        'motorschutz',
        'zeitrelais',
        'geraeteart',
        'zuordnung',
      });
      expect(f.regeln.values.expand((r) => r.verstoesse), isEmpty);
      expect(f.regeln['kennzeichen']!.beurteilt, greaterThan(0));
    });

    test('ohne Sicherung zwei Verstöße der Absicherung', () {
      final f = kern.formverstoesse(
        _aufgabe('selbsthaltung'),
        _loesung('selbsthaltung', 'ohne-sicherung'),
      );
      expect(f.regeln['absicherung']!.verstoesse, hasLength(2));
      expect(f.regeln['kennzeichen']!.verstoesse, isEmpty);
    });

    test('ein Plan mit Fehlern hat keine Regeln', () {
      final plan = _loesung('selbsthaltung', 'muster');
      final f = kern.formverstoesse(
        _aufgabe('selbsthaltung'),
        Stromlaufplan(
          bauteile: [...plan.bauteile, plan.bauteile.first],
          leitungen: plan.leitungen,
        ),
      );
      expect(f.gueltig, isFalse);
      expect(f.fehler, isNotEmpty);
      expect(f.regeln, isEmpty);
    });
  });

  group('Fingerabdruck und Auswertung', () {
    final aufgabe = _aufgabe('selbsthaltung');

    test('Gestalt des Fingerabdrucks', () {
      final plan = _loesung('selbsthaltung', 'muster');
      final a = kern.fingerabdruck(plan);
      expect(a, hasLength(5));
      expect(a[0], 2);
      expect(a[2], plan.leitungen.length);
      expect(a[3], inInclusiveRange(0, 0x7fffffff));
      expect(a[4], inInclusiveRange(0, 0x7fffffff));
      expect(kern.fingerabdruck(plan), a);
    });

    test(
      'er hängt nicht von der Reihenfolge der Bauteile ab, wohl vom Inhalt',
      () {
        final plan = _loesung('selbsthaltung', 'muster');
        final umgekehrt = Stromlaufplan(
          bauteile: plan.bauteile.reversed.toList(),
          leitungen: plan.leitungen,
          strompfade: plan.strompfade,
          weitere: plan.weitere,
        );
        expect(kern.fingerabdruck(umgekehrt), kern.fingerabdruck(plan));
        final anderes = _loesung('selbsthaltung', 'ohne-sicherung');
        expect(kern.fingerabdruck(anderes), isNot(kern.fingerabdruck(plan)));
      },
    );

    test('Auswertung: Punkte, Kennzeichen und Rückmeldung', () {
      final plan = _loesung('selbsthaltung', 'ohne-selbsthaltung');
      final e = kern.auswertung(aufgabe, plan, kennung: 4711, schluessel: 99);
      expect(jsonDecode(e.antwort), kern.fingerabdruck(plan));
      final teile = e.auswertung.split(';');
      expect(teile.first, '28');
      expect(teile[2], contains('Nicht erfüllt'));
      expect(
        int.parse(teile[1]),
        kern.kennzeichen(
          schluessel: 99,
          kennung: 4711,
          zahlen: kern.fingerabdruck(plan),
          punkte: 28,
          text: teile.sublist(2).join(';'),
        ),
      );
      // Das Kennzeichen hängt am Schlüssel der Frage.
      expect(
        kern.kennzeichen(
          schluessel: 100,
          kennung: 4711,
          zahlen: kern.fingerabdruck(plan),
          punkte: 28,
          text: teile[2],
        ),
        isNot(int.parse(teile[1])),
      );
    });

    test('ohne Rückmeldung bleibt der Text leer', () {
      final stumm = _geaendert(aufgabe, (j) {
        (j['anzeige'] as Map)['feedback'] = false;
      });
      final e = kern.auswertung(
        stumm,
        _loesung('selbsthaltung', 'ohne-selbsthaltung'),
        kennung: 1,
        schluessel: 2,
      );
      expect(e.auswertung, matches(RegExp(r'^28;\d+;$')));
    });

    test(
      'Kürzen: kurz genug bleibt, sonst Text gekürzt und Kennzeichen neu',
      () {
        final plan = _loesung('selbsthaltung', 'ohne-selbsthaltung');
        final e = kern.auswertung(aufgabe, plan, kennung: 4711, schluessel: 99);
        String kuerze(int max) => kern.kuerzeAuswertung(
          e.auswertung,
          e.antwort,
          kennung: 4711,
          schluessel: 99,
          maxBytes: max,
        );
        final laenge = utf8.encode(e.auswertung).length;
        expect(kuerze(laenge), e.auswertung);

        final kurz = kuerze(laenge - 10);
        expect(utf8.encode(kurz).length, lessThanOrEqualTo(laenge - 10));
        final teile = kurz.split(';');
        expect(teile.first, '28');
        expect(teile.sublist(2).join(';'), endsWith('…'));
        expect(
          int.parse(teile[1]),
          kern.kennzeichen(
            schluessel: 99,
            kennung: 4711,
            zahlen: kern.fingerabdruck(plan),
            punkte: 28,
            text: teile.sublist(2).join(';'),
          ),
        );
      },
    );

    test('Kürzen ohne Platz wirft FormatFehler', () {
      expect(
        () => kern.kuerzeAuswertung(
          '19;123456;${'x' * 50}',
          '[1,2,3,4,5]',
          kennung: 1,
          schluessel: 2,
          maxBytes: 3,
        ),
        throwsA(isA<FormatFehler>()),
      );
    });
  });

  group('netzliste', () {
    test('Netze des Plans', () {
      final plan = _loesung('selbsthaltung', 'muster');
      final netze = kern.netzliste(plan);
      expect(netze.anzahl, greaterThan(1));
      expect(netze.leiter, hasLength(netze.anzahl));
      expect(netze.leiter.where((l) => l.contains('L1')), isNotEmpty);
      expect(netze.anschluss.keys, everyElement(contains('.')));
      expect(netze.anschluss.values, everyElement(lessThan(netze.anzahl)));
      expect(
        netze.leitung.keys,
        unorderedEquals([for (final l in plan.leitungen) l['id']]),
      );
      final schienen = [
        for (final b in plan.bauteile)
          if (b['typ'] == 'schiene') b['id'],
      ];
      expect(netze.schiene.keys, unorderedEquals(schienen));
    });

    test('der leere Plan hat keine Netze', () {
      final netze = kern.netzliste(Stromlaufplan.leer);
      expect(netze.anzahl, 0);
      expect(netze.anschluss, isEmpty);
    });
  });

  group('Laden und Freigeben', () {
    test('fehlender web-Ordner gibt eine klare Meldung', () async {
      final leer = Directory.systemTemp.createTempSync('elektro_plan_web_');
      addTearDown(() => leer.deleteSync(recursive: true));
      await expectLater(
        JsStromlaufplanPruefkern.laden(webOrdner: leer),
        throwsA(
          isA<PlanPruefkernFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('ausdruck.js'),
          ),
        ),
      );
    });

    test('Freigeben mehrfach schadet nicht', () async {
      final eigener = await JsStromlaufplanPruefkern.laden();
      eigener.freigeben();
      eigener.freigeben();
    });
  });
}
