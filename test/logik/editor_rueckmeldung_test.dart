// Was die Rückmeldungsleiste des Editors zu einem Bericht mit vermuteter
// Korrektur zeigt, geprüft an `rueckmeldungAnzeige` (ohne Oberfläche in
// QuickJS). Kein Maxima nötig.
import 'dart:convert';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:test/test.dart';

import '../support/korrektur_beispiel.dart';

void main() {
  late JsEngine engine;

  setUpAll(() async {
    final q = await StackQuellen.ausWebOrdner();
    engine = JsEngine();
    final r = engine.auswerten(
      '${q.logoSim}\n${q.logoPruef}\n${q.editor}\n;typeof LogoEditor',
    );
    expect(r.istFehler, isFalse, reason: r.text);
  });
  tearDownAll(() => engine.freigeben());

  Map<String, Object?> anzeige({bool ohneTexte = false}) {
    final aufgabe = jsonDecode(jsonEncode(korrekturAufgabe)) as Map;
    if (ohneTexte) {
      for (final a in aufgabe['anforderungen'] as List) {
        (a as Map).remove('text');
      }
    }
    final r = engine.auswerten(
      '(function(){ var b = LogoPruef.bericht(${jsonEncode(aufgabe)}, ${jsonEncode(korrekturFehler)});'
      ' return JSON.stringify(LogoEditor._modell.rueckmeldungAnzeige(b)); })()',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return (jsonDecode(r.text) as Map).cast();
  }

  test('die vermutete Korrektur steht in der Anzeige', () {
    final a = anzeige();
    final k = a['korrektur'] as Map;
    expect(k['text'], 'Am Eingang R von B1 fehlt vermutlich eine Negation.');
    expect(k['gewinn'], 1);
    expect(k['zaehlt_text'], ['S3 schaltet M ein.']);
  });

  test('Zeilen, die nur dank der Korrektur zählen, sind gekennzeichnet', () {
    final zeilen = (anzeige()['zeilen'] as List).cast<Map>();
    final nachId = {for (final z in zeilen) (z['r'] as Map)['id']: z};
    expect(nachId['ein']!['durchKorrektur'], isTrue);
    expect(nachId['ein']!['art'], 'falsch');
    expect(nachId['haelt']!['durchKorrektur'], isFalse);
    expect(nachId['aus']!['durchKorrektur'], isFalse);
  });

  test('ohne Texte der Anforderungen zeigt die Zeile die Id', () {
    final zeilen = (anzeige(ohneTexte: true)['zeilen'] as List).cast<Map>();
    expect(zeilen.map((z) => z['text']), containsAll(['ein', 'haelt', 'aus']));
  });
}
