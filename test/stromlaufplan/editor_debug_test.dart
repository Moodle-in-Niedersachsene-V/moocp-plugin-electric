// Die Debug-Informationen des Stromlaufplan-Editors
// (`editor/debug-abschnitte.js` mit `gemeinsam/editor/debug.js`), geprüft ohne
// Oberfläche in QuickJS mit einem nachgestellten Kontext des Editors. Knopf,
// Freischalten und Kopieren prüft nur ein Browser.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/js_zugriff.dart';

const _namen = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];

class _Zugriff extends JsZugriff {
  _Zugriff(super.engine);
}

Map<String, Object?> _aufgabe(String name) => (jsonDecode(
  File('test/stromlaufplan/beispiele/$name/aufgabe.json').readAsStringSync(),
) as Map).cast();

/// Die Aufgabe, wie ein Element sie trägt: mit allem, was Lernende nicht
/// sehen sollen, jeweils mit einer Marke „GEHEIM“.
Map<String, Object?> _mitGeheimem(String name, {bool muster = false}) {
  final a = _aufgabe(name);
  final plan = (a['musterloesung'] as Map).cast<String, Object?>();
  return {
    ...a,
    'anzeige': {'feedback': false, 'musterloesung': muster},
    'musterloesung': {...plan, 'merkmal': 'GEHEIM_MUSTER'},
    'gegenproben': [
      {'name': 'GEHEIM_PROBE', 'schaltung': plan, 'punkte': 0},
    ],
    'teilloesungen': ['GEHEIM_TEIL'],
    'notiz_der_lehrkraft': 'GEHEIM_NOTIZ',
    'betriebsmittel': [
      for (final b in a['betriebsmittel'] as List)
        {...b as Map, 'anlaufschutz': false, 'merkmal': 'GEHEIM_BM'},
    ],
    'anforderungen': [
      for (final x in a['anforderungen'] as List)
        {...x as Map, 'text': 'GEHEIM_TEXT', 'merkmal': 'GEHEIM_ANF'},
    ],
  };
}

void main() {
  late _Zugriff js;

  setUpAll(() async {
    js = _Zugriff(
      await JsZugriff.ladeEngine(
        [
          ['gemeinsam', 'editor', 'grund.js'],
          ['gemeinsam', 'editor', 'dom.js'],
          ['gemeinsam', 'editor', 'debug.js'],
          ['stromlaufplan', 'editor', 'debug-abschnitte.js'],
        ],
        zusatz: '''
globalThis.kontext = function (aufgabe, mehr) {
  var plan = { bauteile: [], leitungen: [] };
  var seite = { id: 'eigen', modell: { nurLesen: false, schaltung: function () { return plan; } } };
  return Object.assign({
    erstellen: false, lesen: false, aufgabe: aufgabe, optionen: {}, seite: seite, satz: { liste: [seite] },
    sim: null, status: { meldung: '' }, ansicht: { zoom: 1 }, stufen: function () { return { strompfade: 'automatisch' }; },
  }, mehr);
};
''',
      ),
    );
  });
  tearDownAll(() => js.freigeben());

  String text(Map<String, Object?> aufgabe, [String mehr = '{}']) =>
      js.wert('PlanDebug.text(kontext(${jsonEncode(aufgabe)}, $mehr))')
          as String;

  group('Seiten für Lernende', () {
    for (final name in _namen) {
      test('$name: keine Musterlösung, keine Gegenproben, nichts Fremdes', () {
        final t = text(_mitGeheimem(name));
        expect(t, startsWith('# Debug-Informationen Stromlaufplan-Editor'));
        expect(t, isNot(contains('GEHEIM')));
        expect(t, isNot(contains('"musterloesung": {')));
        expect(t, isNot(contains('"gegenproben"')));
        expect(t, isNot(contains('"anlaufschutz"')));
        expect(
          t,
          contains('ausgelassen: musterloesung, gegenproben, teilloesungen'),
        );
        expect(t, contains('"betriebsmittel"'));
        expect(t, contains('"anforderungen"'));
      });
    }

    test('mit Rückmeldung stehen die Texte der Anforderungen dabei', () {
      final a = {
        ..._mitGeheimem('selbsthaltung'),
        'anzeige': {'feedback': true, 'musterloesung': false},
      };
      expect(text(a), contains('GEHEIM_TEXT'));
      expect(text(a), isNot(contains('GEHEIM_MUSTER')));
    });

    test(
      'die Zeitfunktionen und der Ablauf einer Anforderung stehen dabei',
      () {
        final a = {
          ..._mitGeheimem('selbsthaltung'),
          'zeitbausteine': true,
          'anforderungen': [
            {
              'id': 'nachlauf',
              'art': 'zeitablauf',
              'punkte': 1,
              'beginn': '2026-03-02T12:00:00',
              'ein': ['MARKE_EIN'],
              'ablauf': [
                {
                  'bei': 1,
                  'ein': ['MARKE_ABLAUF'],
                },
              ],
              'erwartet': [
                {'von': 0, 'bis': 1, 'gilt': 'MARKE_GILT'},
              ],
            },
          ],
        };
        final t = text(a);
        expect(t, contains('"zeitbausteine": true'));
        expect(t, contains('2026-03-02T12:00:00'));
        for (final marke in ['MARKE_EIN', 'MARKE_ABLAUF', 'MARKE_GILT']) {
          expect(t, contains(marke));
        }
      },
    );

    test('mit dem Schalter „Musterlösung“ bleibt die Aufgabe ganz', () {
      final t = text(_mitGeheimem('selbsthaltung', muster: true));
      expect(t, contains('GEHEIM_MUSTER'));
      expect(t, isNot(contains('ausgelassen:')));
    });
  });

  test('im Erstellmodus steht der Entwurf darin', () {
    final t = text(
      _aufgabe('selbsthaltung'),
      "{ erstellen: true, entwurf: { exportiere: function () { return { entwurf: true, titel: 'Mein Entwurf' }; } }, "
      'datei: { veraendert: function () { return true; } } }',
    );
    expect(t, contains('Mein Entwurf'));
    expect(t, contains('"veraendertSeitSpeichern": true'));
  });

  test('ein scheiternder Abschnitt verhindert die übrigen nicht', () {
    final t = text(
      _aufgabe('selbsthaltung'),
      "{ sim: { steuerung: { anzeige: function () { throw new Error('Simulation kaputt'); } } } }",
    );
    expect(t, contains('Simulation kaputt'));
    expect(t, contains('"strompfade": "automatisch"'));
    expect(t, contains('## Letzte Fehler der Seite'));
  });

  test('Schlüssel im Pfad jeder Seite und jedes Skripts sind geschwärzt', () {
    final t = js.wert(
      'EditorTeile.debug.schwaerzeSchluessel('
      "'http://127.0.0.1:1/GEHEIM/stromlaufplan/editor/erstellen.html "
      "http://127.0.0.1:1/GEHEIM/gemeinsam/editor/debug.js:12 /GEHEIM/api/stand ?sesskey=GEHEIM')",
    ) as String;
    expect(t, isNot(contains('GEHEIM')));
    expect(t, contains('/<Schlüssel>/stromlaufplan/editor/erstellen.html'));
    expect(t, contains('/<Schlüssel>/gemeinsam/editor/debug.js:12'));
  });
}
