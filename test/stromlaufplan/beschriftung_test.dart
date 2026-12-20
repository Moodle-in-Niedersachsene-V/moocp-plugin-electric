import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Die reinen Regeln der Beschriftung (`editor/beschriftung.js`): Stufen, das
/// nächste freie Kennzeichen, das Betriebsmittel eines abhängigen Kontakts, die
/// Ordnungsziffer und die Auswahllisten.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async => js = await PlanEditorZugriff.laden());
  tearDownAll(() => js.freigeben());

  Object? ruf(String f, [List<Object?> a = const []]) =>
      js.rufe('PlanBeschriftung.$f', a);

  Map<String, Object?> b(
    String id,
    String typ, [
    String? bmk,
    Map<String, Object?>? anschluesse,
  ]) => {
    'id': id,
    'typ': typ,
    'x': 0,
    'y': 0,
    'bmk': ?bmk,
    'anschluesse': ?anschluesse,
  };

  group('Stufen', () {
    test('ohne Angabe gelten freitext, freitext und automatisch', () {
      expect(ruf('stufen', [null, false]), {
        'kennzeichen': 'freitext',
        'anschluesse': 'freitext',
        'strompfade': 'automatisch',
      });
    });

    test('Angaben der Aufgabe gelten, Unbekanntes fällt auf den Standard', () {
      expect(
        ruf('stufen', [
          {
            'kennzeichen': 'automatisch',
            'anschluesse': 'gibtEsNicht',
            'strompfade': 'von_hand',
          },
          false,
        ]),
        {
          'kennzeichen': 'automatisch',
          'anschluesse': 'freitext',
          'strompfade': 'von_hand',
        },
      );
      // Strompfade kennt keine Auswahlliste.
      expect(
        (ruf('stufen', [
          {'strompfade': 'auswahlliste'},
          false,
        ]) as Map)['strompfade'],
        'automatisch',
      );
    });

    test('im Erstellmodus ist alles eine vorbelegte Auswahlliste', () {
      expect(
        ruf('stufen', [
          {
            'kennzeichen': 'freitext',
            'anschluesse': 'automatisch',
            'strompfade': 'von_hand',
          },
          true,
        ]),
        {
          'kennzeichen': 'auswahlliste',
          'anschluesse': 'auswahlliste',
          'strompfade': 'von_hand',
        },
      );
    });
  });

  group('Kennzeichen', () {
    test('das nächste freie Kennzeichen füllt Lücken je Buchstabe', () {
      final plan = [
        b('A', 'spule', 'Q1'),
        b('B', 'spule', 'Q3'),
        b('C', 'spule', 'K1'),
      ];
      expect(ruf('vorschlagKennzeichen', [plan, 'spule']), 'Q2');
      expect(ruf('nummerFrei', [plan, 'K']), 2);
      expect(ruf('nummerFrei', [plan, 'F']), 1);
      expect(ruf('vorschlagKennzeichen', [<Object?>[], 'spule']), 'Q1');
    });

    test('ein Bauteil ohne Hauptsymbol-Art bekommt keinen Vorschlag', () {
      expect(ruf('vorschlagKennzeichen', [<Object?>[], 'schliesser']), '');
    });

    test('Schlüssel ignoriert äußere Leerzeichen und ein führendes Minus', () {
      expect(ruf('kennzeichenSchluessel', [' -Q1 ']), 'Q1');
      expect(ruf('zerlegeKennzeichen', ['-K12']), {
        'buchstabe': 'K',
        'nummer': '12',
      });
      expect(ruf('zerlegeKennzeichen', ['Q']), isNull);
    });

    test('abhängige Kontakte können Hauptsymbole wählen, kein Verbraucher', () {
      final plan = [
        b('A', 'spule', 'Q1'),
        b('B', 'leuchte', 'P1'),
        b('C', 'spule', '-Q1'),
        b('D', 'spule', 'K1'),
        b('E', 'schliesser', 'Q1'),
      ];
      final kandidaten = (ruf('gehoertZuKandidaten', [plan]) as List)
          .cast<Map>();
      expect([for (final k in kandidaten) k['bmk']], ['Q1', 'K1']);
      expect((ruf('vorschlagGehoertZu', [plan]) as Map)['bmk'], 'K1');
      expect(ruf('vorschlagGehoertZu', [<Object?>[]]), isNull);
    });
  });

  group('Anschlussbezeichnungen', () {
    test('Spule A1/A2, dreipoliges Hauptsymbol 1-2, 3-4, 5-6', () {
      expect(ruf('anschlussVorschlag', [<Object?>[], b('S', 'spule', 'Q1')]), {
        'o': 'A1',
        'u': 'A2',
      });
      final haupt = ruf('anschlussVorschlag', [
        <Object?>[],
        b('H', 'hauptkontakt3', 'Q1'),
      ]) as Map;
      expect(haupt.values.toSet(), {'1', '2', '3', '4', '5', '6'});
    });

    test('die Ordnungsziffer des Hilfskontakts ist je Betriebsmittel frei', () {
      final erster = b('E1', 'schliesser', 'Q1', {'o': '13', 'u': '14'});
      final zweiter = b('E2', 'schliesser', 'Q1');
      expect(
        ruf('anschlussVorschlag', [
          [erster],
          zweiter,
        ]),
        {'o': '23', 'u': '24'},
      );
      // Ein Öffner hat die Funktionsziffern 1 und 2.
      expect(
        ruf('anschlussVorschlag', [
          [erster],
          b('E3', 'oeffner', 'Q1'),
        ]),
        {'o': '21', 'u': '22'},
      );
      // Ein anderes Betriebsmittel fängt wieder bei 1 an.
      expect(
        ruf('anschlussVorschlag', [
          [erster],
          b('E4', 'schliesser', 'K1'),
        ]),
        {'o': '13', 'u': '14'},
      );
    });

    test('Motor trägt keine Bezeichnungen, eine Leuchte hat keine Regel', () {
      expect(
        ruf('anschlussVorschlag', [<Object?>[], b('M', 'motor3', 'M1')]),
        {},
      );
      expect(
        ruf('anschlussVorschlag', [<Object?>[], b('L', 'leuchte', 'P1')]),
        {},
      );
    });

    test(
      'die Auswahlliste enthält auch falsche Paare und das eingetragene',
      () {
        final pol = {'pol': 1, 'o': 'o', 'u': 'u'};
        final liste = (ruf('paarAuswahl', [
          'spule',
          <String, Object?>{},
          pol,
        ]) as List).cast<String>();
        expect(liste, contains('A1-A2'));
        expect(liste.length, greaterThan(1));
        final eigene = (ruf('paarAuswahl', [
          'spule',
          {'o': 'X1', 'u': 'X2'},
          pol,
        ]) as List).cast<String>();
        expect(eigene.first, 'X1-X2');
        expect(
          ruf('paarAuswahl', ['schliesser', <String, Object?>{}, pol]),
          isNotNull,
        );
        expect(
          ruf('paarAuswahl', ['leuchte', <String, Object?>{}, pol]),
          isNull,
        );
      },
    );
  });

  group('Plätze der Beschriftungen', () {
    late JsEngine engine;

    setUpAll(() async {
      final web = await findeWebOrdner();
      engine = JsEngine();
      for (final datei in [
        'gemeinsam/editor/grund.js',
        'gemeinsam/editor/dom.js',
        'stromlaufplan/kern/plan-bibliothek.js',
        'stromlaufplan/editor/beschriftung.js',
        'stromlaufplan/editor/symbole.js',
      ]) {
        final r = engine.auswerten(
          File(p.join(web.path, datei)).readAsStringSync(),
        );
        if (r.istFehler) throw StateError('$datei: ${r.text}');
      }
      final r = engine.auswerten('''
globalThis.ueberschneidungen = function (plan) {
  const schnitt = (a, b) => a.x1 < b.x2 && b.x1 < a.x2 && a.y1 < b.y2 && b.y1 < a.y2;
  const marken = [];
  const koerper = [];
  plan.bauteile.forEach((b) => {
    if (b.typ === 'schiene') return;
    const k = PlanSymbole.begrenzung(b);
    koerper.push({ id: b.id, k: k });
    PlanBeschriftung.marken(b, k, EditorTeile.textBreite).forEach((m) => marken.push({ id: b.id, name: m.name, m: m }));
  });
  const strecken = [];
  plan.leitungen.forEach((l) => {
    if (!l.punkte) return;
    for (let i = 1; i < l.punkte.length; i++) {
      const a = l.punkte[i - 1];
      const c = l.punkte[i];
      strecken.push({ x1: Math.min(a[0], c[0]) - 0.5, x2: Math.max(a[0], c[0]) + 0.5, y1: Math.min(a[1], c[1]) - 0.5, y2: Math.max(a[1], c[1]) + 0.5 });
    }
  });
  const fehler = [];
  marken.forEach((m, i) => {
    marken.forEach((o, j) => { if (j > i && schnitt(m.m, o.m)) fehler.push(m.id + '.' + m.name + ' x ' + o.id + '.' + o.name); });
    koerper.forEach((c) => { if (c.id !== m.id && schnitt(m.m, c.k)) fehler.push(m.id + '.' + m.name + ' x Körper ' + c.id); });
    strecken.forEach((s) => { if (schnitt(m.m, s)) fehler.push(m.id + '.' + m.name + ' x Leitung'); });
  });
  return fehler;
};
''');
      if (r.istFehler) throw StateError(r.text);
    });

    tearDownAll(() => engine.freigeben());

    for (final beispiel in ['selbsthaltung', 'wendeschuetz', 'stern-dreieck']) {
      test('$beispiel: Beschriftungen der Musterlösung überdecken nichts', () {
        final plan = File(
          'test/stromlaufplan/beispiele/$beispiel/loesungen/muster.json',
        ).readAsStringSync();
        final r = engine.auswerten(
          'JSON.stringify(ueberschneidungen(JSON.parse(${jsonEncode(plan)})))',
        );
        expect(r.istFehler, isFalse, reason: r.text);
        expect(jsonDecode(r.text), isEmpty);
      });
    }
  });
  group('startwerte', () {
    Map<String, Object?> stufe(String kennzeichen, String anschluesse) => {
      'kennzeichen': kennzeichen,
      'anschluesse': anschluesse,
      'strompfade': 'automatisch',
    };

    Map<String, Object?> startwerte(
      List<Object?> plan,
      String typ,
      Map<String, Object?> stufen,
      bool erstellen,
    ) => (ruf('startwerte', [plan, typ, stufen, erstellen]) as Map).cast();

    test(
      'in der Stufe automatisch bekommt ein Hauptsymbol seine Vorschläge',
      () {
        expect(
          startwerte(
            [b('A', 'spule', 'Q1')],
            'spule',
            stufe('automatisch', 'automatisch'),
            false,
          ),
          {
            'bmk': 'Q2',
            'anschluesse': {'o': 'A1', 'u': 'A2'},
          },
        );
      },
    );

    test('in den anderen Stufen bekommt es nichts', () {
      for (final st in ['freitext', 'auswahlliste']) {
        expect(
          startwerte([b('A', 'spule', 'Q1')], 'spule', stufe(st, st), false),
          isEmpty,
        );
      }
    });

    test('im Erstellmodus ist alles vorbelegt, auch bei der Stufe '
        'Auswahlliste', () {
      // `stufen` setzt im Erstellmodus nur auswahlliste; vorbelegt wird
      // trotzdem mit dem automatischen Vorschlag.
      expect(
        startwerte(
          [b('A', 'spule', 'Q1')],
          'spule',
          (ruf('stufen', [null, true]) as Map).cast(),
          true,
        ),
        {
          'bmk': 'Q2',
          'anschluesse': {'o': 'A1', 'u': 'A2'},
        },
      );
    });

    test('im Erstellmodus bekommt ein Kontakt das Kennzeichen des letzten '
        'Betriebsmittels und dessen Bezeichnungen', () {
      final plan = [b('A', 'spule', 'Q1'), b('B', 'spule', 'K1')];
      final w = startwerte(
        plan,
        'schliesser',
        (ruf('stufen', [null, true]) as Map).cast(),
        true,
      );
      expect(w['bmk'], 'K1');
      expect(w['anschluesse'], isNotNull);
      expect(
        (w['anschluesse'] as Map).values,
        everyElement(matches(RegExp(r'^[1-9][1-4]$'))),
      );
    });

    test('ohne Betriebsmittel hat ein Kontakt kein Kennzeichen, aber '
        'Bezeichnungen nach der Regel', () {
      final w = startwerte(
        [],
        'schliesser',
        (ruf('stufen', [null, true]) as Map).cast(),
        true,
      );
      expect(w.containsKey('bmk'), isFalse);
    });

    test('Text, Quelle und Unbekanntes bekommen nichts', () {
      expect(
        startwerte([], 'text', stufe('automatisch', 'automatisch'), true),
        isEmpty,
      );
      expect(
        startwerte(
          [],
          'gibtEsNicht',
          stufe('automatisch', 'automatisch'),
          true,
        ),
        isEmpty,
      );
    });
  });
}
