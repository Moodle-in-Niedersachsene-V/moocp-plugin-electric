// Der Stand einer Lösung als Text (Datei und Zwischenablage) und der Entwurf
// der Lehrkraft, geprüft an den reinen Funktionen von `editor.js`: Sie laufen
// ohne Oberfläche in QuickJS. Die Menüs und Knöpfe selbst prüft nur ein
// Browser; hier steht, was sich ohne ihn prüfen lässt. Kein Maxima nötig.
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
    expect(r.text, 'object');
  });
  tearDownAll(() => engine.freigeben());

  String lies(String pfad) =>
      File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

  /// Wertet [ausdruck] aus; die Aufgabe steht als `aufgabe`, eine Lösung als
  /// `schaltung`, `E` ist `LogoEditor._modell`.
  String js(String name, String ausdruck) {
    final aufgabe = lies(p.join(_beispiel, 'aufgabe.json'));
    final schaltung = lies(p.join(_beispiel, 'loesungen', '$name.json'));
    final r = engine.auswerten(
      '(function(){ var E = LogoEditor._modell;'
      ' var aufgabe = ${jsonEncode(jsonDecode(aufgabe))};'
      ' var schaltung = ${jsonEncode(jsonDecode(schaltung))};'
      ' return $ausdruck; })()',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return r.text;
  }

  group('Stand als Text', () {
    for (final name in [
      'richtig_selbsthaltung',
      'richtig_negiert',
      'richtig_eingangsbausteine',
      'schwingt',
      'leer',
    ]) {
      test('Hin- und Rückweg über den Text ergibt denselben Stand: $name', () {
        // Dieselben Schritte wie „In Zwischenablage kopieren“ und „Aus
        // Zwischenablage laden“.
        final r = js(name, '''(function(){
          var text = E.standAlsText(E.standErzeugen(aufgabe, schaltung));
          var gelesen = E.standLesen(text, aufgabe);
          if (gelesen.fehler) return 'Fehler: ' + gelesen.fehler;
          return JSON.stringify(gelesen.schaltung) === JSON.stringify(schaltung) ? 'gleich' : 'verschieden';
        })()''');
        expect(r, 'gleich');
      });

      test('Hin- und Rückweg über die HTML-Datei ergibt denselben Stand: '
          '$name', () {
        final r = js(name, '''(function(){
          var seite = E.seiteAlsHtml(aufgabe.titel, '/* Editor */', E.standErzeugen(aufgabe, schaltung));
          var gelesen = E.standLesen(seite, aufgabe);
          if (gelesen.fehler) return 'Fehler: ' + gelesen.fehler;
          return JSON.stringify(gelesen.schaltung) === JSON.stringify(schaltung) ? 'gleich' : 'verschieden';
        })()''');
        expect(r, 'gleich');
      });
    }

    test('Text einer anderen Aufgabe wird abgewiesen', () {
      final r = js('richtig_selbsthaltung', '''(function(){
        var stand = E.standErzeugen(aufgabe, schaltung);
        stand.titel = 'Andere Aufgabe';
        return E.standLesen(E.standAlsText(stand), aufgabe).fehler || 'kein Fehler';
      })()''');
      expect(r, contains('gehört zur Aufgabe'));
    });

    test('Beliebiger Text aus der Zwischenablage wird abgewiesen', () {
      final r = js('leer', '''(function(){
        return [E.standLesen('Hallo Welt', aufgabe).fehler, E.standLesen('', aufgabe).fehler].join('|');
      })()''');
      expect(r, contains('keine gespeicherte Lösung'));
      expect(r.split('|').every((t) => t.isNotEmpty), isTrue);
    });
  });

  group('Entwurf', () {
    test('der Schalter zwischenablage geht durch, Vorgabe ist aus', () {
      final r = js('leer', '''(function(){
        var an = new E.Entwurf({ anzeige: { feedback: true, zwischenablage: true } }).exportiere().anzeige;
        var aus = new E.Entwurf({}).exportiere().anzeige;
        return JSON.stringify([an, aus]);
      })()''');
      expect(jsonDecode(r), [
        {
          'feedback': true,
          'musterloesung': false,
          'export': false,
          'zwischenablage': true,
        },
        {
          'feedback': false,
          'musterloesung': false,
          'export': false,
          'zwischenablage': false,
        },
      ]);
    });
  });
}
