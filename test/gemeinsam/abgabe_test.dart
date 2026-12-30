// Das Abgeben aus dem Editor (`gemeinsam/editor/abgabe.js`): der Ablauf mit
// Attrappen für Seite und Editor und das Lesen eines abgegebenen Stands. Knopf
// und Band im Editor zeigt die Entwicklerseite `docs/images/quelle/abgabe.html`.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/web/gemeinsame_quellen.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:test/test.dart';

import '../support/js_zugriff.dart';

class _Abgabe extends JsZugriff {
  _Abgabe(super.engine);
}

/// `neu(stand)` baut eine Abgabe über einem gedachten Editor, dessen Stand
/// `plan` ist; `log` hält fest, was sie nach außen tut, `fristen` die wartenden
/// Fristen, `bild` was zuletzt gezeigt wurde.
const _attrappen = r'''
  var A = EditorTeile.abgabe;
  var log, fristen, bild, plan, zieht, ladeFehler, abgabe;
  function neu(aufheben) {
    log = []; fristen = []; bild = null; plan = {n: 0}; zieht = false; ladeFehler = '';
    abgabe = new A.Abgabe({
      melde: function () { log.push('melde'); },
      sende: function (text) { log.push(['sende', text]); },
      meldeOffen: function (offen) { log.push(['offen', offen]); },
      warte: function (tu, ms) { fristen.push([tu, ms]); },
      stand: function () { return plan; },
      lade: function (text) {
        log.push(['lade', text]);
        if (ladeFehler) return {ok: false, meldung: ladeFehler};
        plan = JSON.parse(text);
        abgabe.geaendert();
        return {ok: true, meldung: 'geladen'};
      },
      beschaeftigt: function () { return zieht; },
      zeige: function (knopf, art, text) { bild = {knopf: knopf, art: art, text: text}; },
      aufheben: aufheben || '',
    });
    return abgabe;
  }
  function aendere(n) { plan = {n: n}; abgabe.geaendert(); }
  function antwort(state, canSubmit) {
    abgabe.empfange({moocpSubmission: 1, type: 'load', state: state, canSubmit: canSubmit});
  }
''';

// Mit einem anderen Programm erzeugt, nicht mit dem geprüften Code.
const _stand = '{"plan_stand":1,"titel":"Mühle – Teil 1 😀"}';
const _marke =
    'MOOCP-STAND:1:262c2e30:'
    'eyJwbGFuX3N0YW5kIjoxLCJ0aXRlbCI6Ik3DvGhsZSDigJMgVGVpbCAxIPCfmIAifQ==';
const _andereMarke = 'MOOCP-STAND:1:35634140:endlaQ==';

void main() {
  late _Abgabe js;

  setUpAll(() async {
    js = _Abgabe(
      await JsZugriff.ladeEngine([
        for (final datei in [...gemeinsameEditorDateien, abgabeDatei])
          datei.split('/'),
      ], zusatz: _attrappen),
    );
  });
  tearDownAll(() => js.freigeben());

  /// Führt [tu] mit einer neuen Abgabe aus und gibt den Wert [ausdruck] zurück.
  Object? nach(String tu, String ausdruck, {String aufheben = ''}) {
    js.ausfuehren('neu(${jsonEncode(aufheben)}); $tu');
    return js.wert(ausdruck);
  }

  group('Anmelden', () {
    test('höchstens zehnmal im Abstand von 500 ms', () {
      expect(
        nach(
          'abgabe.melde(); while (fristen.length) { var f = fristen.shift(); '
              'log.push(f[1]); f[0](); }',
          '[log.filter(function (x) { return x === "melde"; }).length, '
              'log.filter(function (x) { return x === 500; }).length, bild]',
        ),
        [10, 10, null],
      );
    });

    test('nach der Antwort nicht mehr', () {
      expect(
        nach('abgabe.melde(); antwort(null, true); fristen[0][0]();', 'log'),
        ['melde'],
      );
    });

    test('andere Nachrichten zählen nicht', () {
      expect(
        nach(
          'abgabe.empfange(null); abgabe.empfange("load"); '
              'abgabe.empfange({moocpSubmission: 2, type: "load", canSubmit: true}); '
              'abgabe.empfange({moocpSubmission: 1, type: "submit", canSubmit: true});',
          '[abgabe.beantwortet, bild]',
        ),
        [false, null],
      );
    });
  });

  group('Der Knopf', () {
    test('erscheint nur, wenn sich abgeben lässt', () {
      expect(nach('antwort(null, true);', 'bild'), {
        'knopf': true,
        'art': '',
        'text': '',
      });
      expect(nach('antwort(null, "ja");', 'bild.knopf'), false);
    });

    test('nach der endgültigen Abgabe steht der Stand da, ohne Knopf und '
        'ohne Hinweis', () {
      expect(nach('antwort(\'{"n":5}\', false); aendere(6);', '[log, bild]'), [
        [
          ['lade', '{"n":5}'],
        ],
        {'knopf': false, 'art': '', 'text': ''},
      ]);
    });

    test('eine spätere Nachricht ändert nur, ob sich abgeben lässt', () {
      expect(
        nach(
          'antwort(null, true); antwort(\'{"n":5}\', false);',
          '[log, bild.knopf, plan.n]',
        ),
        [<Object?>[], false, 0],
      );
    });
  });

  group('Wiederherstellen', () {
    test('im unberührten Editor, ohne dass das Laden ihn berührt', () {
      expect(
        nach(
          'antwort(\'{ "n": 5 }\', true);',
          '[plan.n, abgabe.beruehrt, bild.text]',
        ),
        [5, false, ''],
      );
    });

    for (final (was, tu) in [
      ('nach einer Änderung', 'aendere(1);'),
      (
        'nach einer Änderung und Rückgängig',
        'aendere(1); plan = {n: 0}; abgabe.geaendert();',
      ),
      ('nach einer Eingabe in ein Feld', 'abgabe.beruehre();'),
      ('während gezogen wird', 'zieht = true;'),
    ]) {
      test('nicht $was; das Band sagt es', () {
        final r =
            nach('$tu antwort(\'{"n":5}\', true);', '[log, bild]') as List;
        expect(
          (r.first as List).where((x) => (x as List).first == 'lade'),
          isEmpty,
        );
        expect(r.last, containsPair('art', 'fehler'));
        expect(
          (r.last as Map)['text'],
          contains('Du hattest schon angefangen'),
        );
        expect(r.last, containsPair('knopf', true));
      });
    }

    test('ein Stand, der nicht lädt: die Meldung des Editors im Band', () {
      final r = nach(
        'ladeFehler = "Dieser Stand gehört zu einer anderen Aufgabe."; '
            'antwort("{}", true);',
        'bild',
      ) as Map;
      expect(r['art'], 'fehler');
      expect(
        r['text'],
        contains('Dieser Stand gehört zu einer anderen Aufgabe.'),
      );
      expect(r['knopf'], true);
    });
  });

  group('Abgeben', () {
    test('schickt den Stand sofort, so wie die Datei ihn schreibt', () {
      expect(nach('antwort(null, true); aendere(3); abgabe.gibAb();', 'log'), [
        ['offen', true],
        ['sende', '{"n":3}'],
      ]);
      expect(js.wert('bild.art'), 'uebergeben');
    });

    test('der Hinweis steht, solange der Stand vom übergebenen abweicht', () {
      expect(nach('antwort(null, true); aendere(3);', 'bild.text'), '');
      expect(
        nach('antwort(null, true); abgabe.gibAb(); aendere(3);', 'bild.text'),
        contains('noch einmal „Abgeben“'),
      );
      js.ausfuehren('aendere(0);');
      expect(js.wert('bild.text'), '');
      js.ausfuehren('aendere(4); abgabe.gibAb();');
      expect(js.wert('bild.art'), 'uebergeben');
    });

    test('auch gegenüber dem wiederhergestellten Stand', () {
      expect(
        nach('antwort(\'{"n":5}\', true); aendere(6);', 'bild.art'),
        'hinweis',
      );
    });

    test('bis 64 KiB in UTF-8, darüber mit einem Satz statt einer Abgabe', () {
      // {"t":"…"} sind 8 Zeichen um den Text, „ä“ sind zwei Bytes.
      const gross = 'plan = {t: new Array(32765).join("ä")};';
      expect(
        nach(
          '$gross antwort(null, true); abgabe.gibAb();',
          'log.map(function (x) { return x[0]; })',
        ),
        ['offen', 'sende'],
      );
      expect(js.wert('A.bytes(JSON.stringify(plan))'), 65536);
      final r = nach(
        '$gross plan.t += "x"; antwort(null, true); abgabe.gibAb();',
        '[log, bild]',
        aufheben: ' Aufheben: Zwischenablage.',
      ) as List;
      expect((r.first as List).map((x) => (x as List).first), ['offen']);
      final bild = r.last as Map;
      expect(bild['art'], 'fehler');
      expect(bild['text'], contains('zu groß'));
      expect(bild['text'], endsWith('Aufheben: Zwischenablage.'));
    });
  });

  group('Offene Änderungen', () {
    /// Nur die Meldungen an die Seite über offene Änderungen.
    const offen =
        'log.filter(function (x) { return x[0] === "offen"; })'
        '.map(function (x) { return x[1]; })';

    test('nie ohne Antwort der Seite oder ohne Abgabemöglichkeit', () {
      expect(nach('abgabe.melde(); aendere(1);', offen), isEmpty);
      expect(
        nach('antwort(null, false); aendere(1); aendere(2);', offen),
        isEmpty,
      );
      expect(nach('antwort(\'{"n":5}\', false); aendere(6);', offen), isEmpty);
    });

    test('einmal bei der ersten Änderung, einmal bei der Rückkehr', () {
      expect(nach('antwort(null, true);', offen), isEmpty);
      expect(nach('antwort(null, true); aendere(1); aendere(2);', offen), [
        true,
      ]);
      js.ausfuehren('aendere(0); abgabe.geaendert(); aendere(3);');
      expect(js.wert(offen), [true, false, true]);
    });

    test('gegenüber dem geladenen Stand, ohne Meldung durch das Laden', () {
      expect(nach('antwort(\'{"n":5}\', true);', offen), isEmpty);
      js.ausfuehren('aendere(6); aendere(7); aendere(5);');
      expect(js.wert(offen), [true, false]);
    });

    test('was vor der Antwort geändert wurde, meldet die Antwort', () {
      expect(nach('aendere(1); antwort(null, true);', offen), [true]);
      expect(nach('aendere(1); antwort(\'{"n":5}\', true);', offen), [true]);
    });

    test('nach dem Abgeben nimmt der Baustein sie selbst zurück; danach '
        'zählt jede Änderung wieder', () {
      expect(
        nach(
          'antwort(null, true); aendere(1); abgabe.gibAb();',
          'log.map(function (x) { return x[0]; })',
        ),
        ['offen', 'sende'],
      );
      js.ausfuehren('aendere(2); aendere(3);');
      expect(js.wert(offen), [true, true]);
      js.ausfuehren('aendere(1);');
      expect(js.wert(offen), [true, true, false]);
    });

    test('ein zu großer Stand bleibt offen', () {
      expect(
        nach(
          'antwort(null, true); plan = {t: new Array(70000).join("x")}; '
          'abgabe.geaendert(); abgabe.gibAb(); aendere(1);',
          offen,
        ),
        [true],
      );
    });
  });

  group('Abgegebener Text', () {
    Object? lies(String text) => js.rufe('A.leseAbgabe', [text]);

    test('ohne Marke geht der Text unverändert weiter', () {
      expect(lies('{"plan_stand":1}'), isNull);
      expect(lies(''), isNull);
    });

    test('allein und mitten in kopiertem Text', () {
      expect(lies(_marke), {'text': _stand});
      expect(
        lies(
          'Stand des interaktiven Elements dieser Aufgabe. Bitte nicht '
          'verändern.\n\n$_marke\nBearbeiten',
        ),
        {'text': _stand},
      );
    });

    test('ein gekürzter neben dem vollen stört nicht', () {
      expect(lies('${_marke.substring(0, 40)}...\n$_marke'), {'text': _stand});
      expect(lies('$_marke\n$_marke'), {'text': _stand});
    });

    test('beschädigt, gekürzt, andere Version oder zwei Stände', () {
      String fehler(String text) => (lies(text) as Map)['fehler'] as String;
      expect(fehler(_marke.replaceFirst('eyJ', 'eyK')), contains('beschädigt'));
      expect(fehler(_marke.substring(0, 40)), contains('beschädigt'));
      expect(fehler('MOOCP-STAND:'), contains('beschädigt'));
      expect(
        fehler(_marke.replaceFirst('STAND:1:', 'STAND:2:')),
        contains('nicht kennt'),
      );
      expect(fehler('$_marke $_andereMarke'), contains('mehrere Abgaben'));
    });
  });

  group('Hin- und Rückweg über die Abgabe', () {
    /// Führt den Stand von [aufgabe] und [loesung] in der Form der Abgabe durch
    /// den Editor aus [quellen]; `E` nennt sein Modell mit `standErzeugen` und
    /// `standLesen`.
    void rundweg(
      String quellen,
      String modell,
      String aufgabe,
      String loesung,
    ) {
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      final geladen = engine.auswerten('$quellen\n;1');
      expect(geladen.istFehler, isFalse, reason: geladen.text);
      String js(String ausdruck) {
        final r = engine.auswerten(
          '(function () { var E = $modell; var aufgabe = $aufgabe; '
          'var loesung = $loesung; return $ausdruck; })()',
        );
        expect(r.istFehler, isFalse, reason: r.text);
        return r.text;
      }

      final stand = js('JSON.stringify(E.standErzeugen(aufgabe, loesung))');
      final base64Text = base64.encode(utf8.encode(stand));
      final marke = jsonEncode(
        'Stand\nMOOCP-STAND:1:${_crc32(base64Text)}:$base64Text\n',
      );
      expect(js('EditorTeile.abgabe.leseAbgabe($marke).text'), stand);
      expect(
        js(
          'JSON.stringify(E.standLesen('
          'EditorTeile.abgabe.leseAbgabe($marke).text, aufgabe).schaltung) '
          '=== JSON.stringify(E.standErzeugen(aufgabe, loesung).schaltung)',
        ),
        'true',
      );
    }

    String lies(String pfad) => File(pfad).readAsStringSync();

    test('Logikaufgabe', () async {
      final q = await StackQuellen.ausWebOrdner();
      const ordner = 'test/logik/beispiele/muehle-band';
      rundweg(
        '${q.logoSim}\n${q.editorMitAbgabe}',
        'LogoEditor',
        lies('web/beispiele/logik/muehle-band.json'),
        lies('$ordner/loesungen/richtig_selbsthaltung.json'),
      );
    });

    test('Stromlaufplan', () async {
      final q = await PlanStackQuellen.ausWebOrdner();
      const ordner = 'test/stromlaufplan/beispiele/stern-dreieck';
      rundweg(
        '${q.kernGemeinsam}\n${q.sim}\n${q.pruef}\n${q.editorMitAbgabe}',
        'PlanEditor',
        lies('web/beispiele/stromlaufplan/stern-dreieck.json'),
        lies('$ordner/loesungen/muster.json'),
      );
    });
  });
}

/// CRC-32 wie in ZIP und PNG, unabhängig vom geprüften Code.
String _crc32(String text) {
  var crc = 0xFFFFFFFF;
  for (final byte in ascii.encode(text)) {
    crc ^= byte;
    for (var k = 0; k < 8; k++) {
      crc = (crc >> 1) ^ (crc.isOdd ? 0xEDB88320 : 0);
    }
  }
  return (crc ^ 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');
}
