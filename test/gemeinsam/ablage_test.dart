// „Speichern“ fragt nach dem Dateinamen (`gemeinsam/editor/ablage.js`): Prüfung
// und Vorbelegung des Namens und der Weg über den Speicherdialog des Browsers
// oder das Herunterladen. Das Fenster selbst prüft nur ein Browser. QuickJS
// führt keine wartenden Promise-Aufgaben aus, deshalb antworten die Attrappen
// des Speicherdialogs sofort.
import 'package:test/test.dart';

import '../support/js_zugriff.dart';

class _Ablage extends JsZugriff {
  _Ablage(super.engine);
}

/// `ablauf(dialog)` speichert „plan“ mit der Endung „.json“; `dialog` ist
/// `showSaveFilePicker` (oder `undefined`). `log` hält fest, was geschah.
const _attrappen = r'''
  var A = EditorTeile.ablage;
  function sofort(wert, fehler) {
    return {
      then: function (ja, nein) {
        if (fehler) return nein ? (nein(fehler), sofort()) : sofort(undefined, fehler);
        var r = ja ? ja(wert) : wert;
        return r && r.then ? r : sofort(r);
      },
    };
  }
  function fehlerMitName(name) { var f = new Error(name); f.name = name; return f; }
  function griff(name, schreibFehler) {
    return {name: name, createWritable: function () {
      return sofort({
        write: function (text) { log.push(['schreibe', text]); return sofort(undefined, schreibFehler); },
        close: function () { log.push(['schliesse']); return sofort(); },
      });
    }};
  }
  var log, ui;
  function ablauf(dialog) {
    log = [];
    globalThis.showSaveFilePicker = dialog;
    ui = new EditorTeile.AblageOberflaeche({}, {}, []);
    ui.herunterladen = function (name, text) { log.push(['lade', name, text]); };
    ui.schreibeDatei('plan', '.json', {text: '{}', mime: 'text/html;charset=utf-8'}, {
      gespeichert: function (name, heruntergeladen) { log.push(['gespeichert', name, heruntergeladen]); },
      misslungen: function (f) { log.push(['misslungen', f.name]); },
    });
    return [log, ui.zuletztName];
  }
''';

void main() {
  late _Ablage js;

  setUpAll(() async {
    js = _Ablage(
      await JsZugriff.ladeEngine([
        ['gemeinsam', 'editor', 'grund.js'],
        ['gemeinsam', 'editor', 'dom.js'],
        ['gemeinsam', 'editor', 'ablage.js'],
      ], zusatz: _attrappen),
    );
  });
  tearDownAll(() => js.freigeben());

  Map<String, Object?> pruefe(String eingabe, [String endung = '.json']) =>
      js.rufe('A.pruefeDateiname', [eingabe, endung]) as Map<String, Object?>;

  group('Dateiname prüfen', () {
    test('ein gewöhnlicher Name gilt, ohne Weißraum am Rand', () {
      expect(pruefe('  Wendeschütz Müller 2 '), {
        'stamm': 'Wendeschütz Müller 2',
        'meldung': '',
      });
    });

    test('ohne Namen wird nicht gespeichert', () {
      for (final eingabe in ['', '   ', '.json']) {
        expect(pruefe(eingabe)['meldung'], 'Gib einen Dateinamen ein.');
      }
    });

    test('eine mitgetippte Endung fällt weg', () {
      expect(pruefe('Plan.JSON')['stamm'], 'Plan');
      expect(pruefe('Plan.entwurf.json', '.entwurf.json')['stamm'], 'Plan');
      expect(pruefe('Plan.json', '.entwurf.json')['stamm'], 'Plan');
      expect(pruefe('Teil 1.2', '.json')['stamm'], 'Teil 1.2');
    });

    test('unzulässige Zeichen werden je einmal genannt', () {
      expect(
        pruefe(r'a/b\c:d/e')['meldung'],
        r'Diese Zeichen darf ein Dateiname nicht enthalten: / \ :',
      );
      for (final zeichen in ['*', '?', '"', '<', '>', '|']) {
        expect(pruefe('a$zeichen')['meldung'], endsWith(': $zeichen'));
      }
      expect(pruefe('a\tb')['meldung'], contains('unsichtbares Zeichen'));
    });

    test('Punkt am Rand, Gerätename und Überlänge', () {
      expect(pruefe('.plan')['meldung'], contains('Punkt'));
      expect(pruefe('plan.')['meldung'], contains('Punkt'));
      expect(pruefe('con')['meldung'], contains('reserviert'));
      expect(pruefe('LPT1.alt')['meldung'], contains('reserviert'));
      expect(pruefe('Contactor')['meldung'], '');
      expect(pruefe('a' * 100)['meldung'], '');
      expect(pruefe('a' * 101)['meldung'], contains('zu lang'));
    });
  });

  test('der Entwurf hat eine zweiteilige Endung', () {
    expect(js.rufe('A.zerlegeDateiname', ['muehle.entwurf.json']), {
      'stamm': 'muehle',
      'endung': '.entwurf.json',
    });
    expect(js.rufe('A.zerlegeDateiname', ['muehle-loesung.html']), {
      'stamm': 'muehle-loesung',
      'endung': '.html',
    });
  });

  test(
    'vorbelegt: Lernende erst nach der eigenen Wahl, die Lehrkraft gleich',
    () {
      Object? vor(String zuletzt, bool erstellen) =>
          js.rufe('A.vorbelegung', [zuletzt, erstellen, 'muehle']);
      expect(vor('', false), '');
      expect(vor('mein plan', false), 'mein plan');
      expect(vor('', true), 'muehle');
      expect(vor('mein plan', true), 'mein plan');
    },
  );

  group('Speichern', () {
    test('ohne Speicherdialog wird unter dem Namen heruntergeladen', () {
      expect(js.wert('ablauf(undefined)'), [
        [
          ['lade', 'plan.json', '{}'],
          ['gespeichert', 'plan.json', true],
        ],
        'plan',
      ]);
    });

    test('der Speicherdialog bekommt Namen und Medientyp; gemerkt wird, was '
        'dort gewählt wurde', () {
      final r = js.wert('''(function () {
        var angaben;
        var r = ablauf(function (o) { angaben = o; return sofort(griff('anders.json')); });
        return [angaben, r];
      })()''');
      expect(r, [
        {
          'suggestedName': 'plan.json',
          'types': [
            {
              'accept': {
                'text/html': ['.json'],
              },
            },
          ],
        },
        [
          [
            ['schreibe', '{}'],
            ['schliesse'],
            ['gespeichert', 'anders.json', false],
          ],
          'anders',
        ],
      ]);
    });

    test('ein Abbruch im Speicherdialog speichert nichts', () {
      expect(
        js.wert(
          'ablauf(function () { return sofort(null, fehlerMitName("AbortError")); })',
        ),
        [[], ''],
      );
    });

    test('ein abgelehnter Speicherdialog führt zum Herunterladen', () {
      for (final dialog in [
        'function () { return sofort(null, fehlerMitName("SecurityError")); }',
        'function () { throw fehlerMitName("SecurityError"); }',
      ]) {
        expect(js.wert('ablauf($dialog)[0][0]'), ['lade', 'plan.json', '{}']);
      }
    });

    test('scheitert das Schreiben, wird das gemeldet und nichts gemerkt', () {
      expect(
        js.wert('''ablauf(function () {
          return sofort(griff('plan.json', fehlerMitName('NotAllowedError')));
        })'''),
        [
          [
            ['schreibe', '{}'],
            ['misslungen', 'NotAllowedError'],
          ],
          '',
        ],
      );
    });
  });
}
