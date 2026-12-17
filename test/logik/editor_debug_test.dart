// Die Debug-Informationen des Editors (Knopf „Debug-Informationen kopieren“
// in den Ansichten der Lehrkraft), geprüft an den reinen Funktionen von
// `editor.js` ohne Oberfläche in QuickJS. Ob der Knopf im Browser wirklich
// kopiert, prüft nur ein Browser. Kein Maxima nötig.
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
    final aufgabe = lies(p.join(_beispiel, 'aufgabe.json'));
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
          a: 'http://127.0.0.1:8123/GEHEIM123/logik/editor/bewertung.html',
          b: '/GEHEIM123/api/entwurf',
          c: 'https://moodle.example/review.php?attempt=7&sesskey=GEHEIM456',
          fehler: 'Fehler (http://127.0.0.1:8123/GEHEIM123/logik/editor/editor.js:12)',
        }; }],
      ])''');
      expect(text, isNot(contains('GEHEIM')));
      expect(text, contains('/<Schlüssel>/logik/editor/bewertung.html'));
      expect(text, contains('attempt=7'));
    });
  });

  group('Wer den Knopf sieht', () {
    String sichtbar(String ansicht) => js(
      'String(E.debugKnopfSichtbar(Object.assign('
      "{ erstellen: false, pruefen: false, nachbewertung: false, lesen: false }, $ansicht)))",
    );

    test('„Bewertung prüfen“ hat ihn', () {
      expect(sichtbar('{ pruefen: true, lesen: true }'), 'true');
    });

    test('Erstellmodus und Nachbewerten haben ihn nicht', () {
      expect(sichtbar('{ erstellen: true }'), 'false');
      // Die Rückblick-Seite in Moodle sehen auch Lernende.
      expect(sichtbar('{ nachbewertung: true, lesen: true }'), 'false');
    });

    test('Ansicht der Lernenden hat ihn nicht', () {
      // Bearbeiten ohne und mit „Lösung prüfen“, abgegebener Versuch mit
      // Rückmeldung, Musterlösung im Feedback.
      expect(sichtbar('{}'), 'false');
      expect(sichtbar('{ lesen: true }'), 'false');
      expect(sichtbar('{ nachbewertung: true }'), 'false');
    });
  });

  test('der Editor setzt den Knopf nur über diese Entscheidung', () async {
    // Schutz gegen ein späteres Zeigen des Knopfes an anderer Stelle.
    final quelle = lies('web/logik/editor/editor.js');
    expect(
      RegExp(r'debugKnopf\.hidden = ').allMatches(quelle).length,
      1,
      reason: 'sichtbar wird er nur über debugKnopfSichtbar',
    );
    expect(quelle, contains('debugKnopf.hidden = !debugKnopfSichtbar('));
  });
}
