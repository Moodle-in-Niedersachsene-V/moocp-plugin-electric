// Die Debug-Informationen des Editors (Knopf „Debug-Informationen kopieren“:
// im Erstellmodus immer, für Lernende erst nach dem Freischalten), geprüft an
// den reinen Funktionen von `editor.js` ohne Oberfläche in QuickJS. Ob der
// Knopf im Browser wirklich kopiert und das Freischalten über die Statuszeile
// klappt, prüft nur ein Browser. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiel = 'test/logik/beispiele/muehle-band';

void main() {
  late JsEngine engine;

  setUpAll(() async {
    final quellen = await StackQuellen.ausWebOrdner();
    engine = JsEngine();
    final r = engine.auswerten(
      '${quellen.logoSim}\n${quellen.editor}\n;typeof LogoEditor',
    );
    expect(r.istFehler, isFalse, reason: r.text);
  });
  tearDownAll(() => engine.freigeben());

  String lies(String pfad) =>
      File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

  /// Wertet [ausdruck] aus; `E` ist `LogoEditor`, die Aufgabe steht als
  /// `aufgabe`, eine Lösung als `schaltung`.
  String js(String ausdruck) {
    final aufgabe = lies('web/beispiele/logik/muehle-band.json');
    final schaltung = lies(
      p.join(_beispiel, 'loesungen', 'richtig_selbsthaltung.json'),
    );
    final r = engine.auswerten(
      '(function(){ var E = LogoEditor;'
      ' var aufgabe = ${jsonEncode(jsonDecode(aufgabe))};'
      ' var schaltung = ${jsonEncode(jsonDecode(schaltung))};'
      ' return $ausdruck; })()',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return r.text;
  }

  group('Zusammenstellen', () {
    test('enthält Aufgabe, Schaltung und Bewertung als lesbares JSON', () {
      final text = js('''E.debugText([
        ['Aufgabe', function () { return { titel: aufgabe.titel }; }],
        ['Schaltung', function () { return { schaltung: schaltung }; }],
        ['Bewertung', function () { return { punkte: 3, hoechstpunkte: 5, bericht: { gegenbeispiel: ['Start: I1=0'] } }; }],
      ])''');
      expect(text, startsWith('# Debug-Informationen LOGO-Editor'));
      expect(text, contains('## Aufgabe'));
      expect(text, contains('## Schaltung'));
      expect(text, contains('## Bewertung'));
      expect(text, contains('"hoechstpunkte": 5'));
      expect(text, contains('"gegenbeispiel": [\n'));
      expect(text, contains('neg_aus'));
      // Reihenfolge der Abschnitte bleibt.
      expect(
        text.indexOf('## Aufgabe'),
        lessThan(text.indexOf('## Schaltung')),
      );
      expect(
        text.indexOf('## Schaltung'),
        lessThan(text.indexOf('## Bewertung')),
      );
    });

    test('ein scheiternder Abschnitt verhindert die übrigen nicht', () {
      final text = js('''E.debugText([
        ['Vorher', function () { return { ok: 1 }; }],
        ['Kaputt', function () { throw new Error('Simulation kaputt'); }],
        ['Nachher', function () { return { ok: 2 }; }],
      ])''');
      expect(text, contains('"ok": 1'));
      expect(text, contains('Simulation kaputt'));
      expect(text, contains('"ok": 2'));
    });

    test(
      'ein Wert, der sich nicht in Text umwandeln lässt, steht als Fehler',
      () {
        final text = js('''E.debugText([
        ['Zyklus', function () { var a = {}; a.a = a; return a; }],
        ['Danach', function () { return { ok: 3 }; }],
      ])''');
        expect(text, contains('ließ sich nicht in Text umwandeln'));
        expect(text, contains('"ok": 3'));
      },
    );

    test('Mengen und Tabellen werden lesbar', () {
      final text = js('''E.debugText([
        ['Mengen', function () { return { m: new Set(['Q1']), t: new Map([['I1', 1]]) }; }],
      ])''');
      expect(text, contains('"Q1"'));
      expect(text, contains('"I1": 1'));
    });

    test('Schlüssel des Plugins im Pfad und Parameter stehen nicht darin', () {
      final text = js('''E.debugText([
        ['Adresse', function () { return {
          a: 'http://127.0.0.1:8123/GEHEIM123/logik/editor/erstellen.html',
          b: '/GEHEIM123/api/entwurf',
          c: 'https://moodle.example/review.php?attempt=7&sesskey=GEHEIM456',
          fehler: 'Fehler (http://127.0.0.1:8123/GEHEIM123/logik/editor/editor.js:12)',
        }; }],
      ])''');
      expect(text, isNot(contains('GEHEIM')));
      expect(text, contains('/<Schlüssel>/logik/editor/erstellen.html'));
      expect(text, contains('attempt=7'));
    });
  });

  group('Wer den Knopf sieht', () {
    String sichtbar(String ansicht) => js(
      'String(E.debugKnopfSichtbar(Object.assign('
      "{ erstellen: false, freigeschaltet: false }, $ansicht)))",
    );

    test('der Erstellmodus hat ihn immer', () {
      expect(sichtbar('{ erstellen: true }'), 'true');
    });

    test('Seiten für Lernende haben ihn erst nach dem Freischalten', () {
      // Schülermodus und Rückblick auf einen Versuch: Der Editor kann die
      // Lehrkraft dort nicht von Lernenden unterscheiden.
      expect(sichtbar('{}'), 'false');
      expect(sichtbar('{ freigeschaltet: true }'), 'true');
    });

    test('Freischalten: fünfmal die Statuszeile in drei Sekunden', () {
      expect(js('E.DEBUG_KLICKS'), '5');
      expect(js('E.DEBUG_FENSTER_MS'), '3000');
    });
  });

  group('Aufgabe im Text für Lernende', () {
    test(
      'ohne den Schalter „Musterlösung“ fehlen Musterlösung und Gegenproben',
      () {
        final text = js('''E.debugText([
        ['Aufgabe', function () {
          var a = Object.assign({}, aufgabe, { anzeige: { feedback: true },
            gegenproben: [{ name: 'leer', schaltung: { bloecke: [] }, punkte: 0 }] });
          return E.debugAufgabe(a);
        }],
      ])''');
        expect(text, isNot(contains('"musterloesung"')));
        expect(text, isNot(contains('"gegenproben"')));
        expect(text, contains('ausgelassen: musterloesung, gegenproben'));
        // Anforderungen stehen ohnehin in der Seite (ADR 0008) und bleiben.
        expect(text, contains('"anforderungen"'));
      },
    );

    test('die Freigabe der Zeitfunktionen bleibt', () {
      final text = js('''E.debugText([
        ['Aufgabe', function () {
          return E.debugAufgabe(Object.assign({}, aufgabe, { zeitbausteine: true, anzeige: {} }));
        }],
      ])''');
      expect(text, contains('"zeitbausteine": true'));
    });

    test('mit dem Schalter „Musterlösung“ bleibt die Aufgabe ganz', () {
      final text = js('''E.debugText([
        ['Aufgabe', function () {
          return E.debugAufgabe(Object.assign({}, aufgabe, { anzeige: { musterloesung: true } }));
        }],
      ])''');
      expect(text, contains('"musterloesung"'));
      expect(text, isNot(contains('ausgelassen')));
    });
  });

  test('der Editor setzt den Knopf nur über diese Entscheidung', () async {
    // Schutz gegen ein späteres Zeigen des Knopfes an anderer Stelle.
    final quelle = lies('web/logik/editor/editor.js');
    // Lernende schalten ihn über die Statuszeile frei, auch mit der Tastatur.
    expect(
      quelle,
      contains("class: 'le-status', tabindex: erstellen ? null : '0'"),
    );
    expect(
      RegExp(r'debugKnopf\.hidden = ').allMatches(quelle).length,
      1,
      reason: 'sichtbar wird er nur über debugKnopfSichtbar',
    );
    expect(quelle, contains('debugKnopf.hidden = !debugKnopfSichtbar('));
  });
}
