// Was die Rückmeldungsleiste des Editors zu einem Bericht mit einem
// Einzelfehler zeigt, geprüft an `rueckmeldungAnzeige` (ohne Oberfläche in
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

  test('der Kasten „Nur ein Fehler“ hat die drei Texte', () {
    final k = anzeige()['korrektur'] as Map;
    expect(k['titel'], 'Nur ein Fehler');
    expect(k['text'], 'Am Eingang R von B1 fehlt eine Negation.');
    expect(
      k['erklaerung'],
      'Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl. '
      'Die Punkte zeigen, was sie ohne die Änderung leistet.',
    );
  });

  test('ohne Einzelfehler gibt es keinen Kasten', () {
    final r = engine.auswerten(
      '(function(){ var b = LogoPruef.bericht(${jsonEncode(korrekturAufgabe)}, ${jsonEncode(korrekturMuster)});'
      ' return JSON.stringify(LogoEditor._modell.rueckmeldungAnzeige(b).korrektur); })()',
    );
    expect(r.text, 'null');
  });

  test('die Punkte der Zeilen sind die nach Verhalten', () {
    final zeilen = (anzeige()['zeilen'] as List).cast<Map>();
    final nachId = {for (final z in zeilen) (z['r'] as Map)['id']: z};
    for (final id in ['ein', 'haelt', 'aus']) {
      expect(nachId[id]!['art'], 'falsch', reason: id);
      expect((nachId[id]!['r'] as Map)['erreicht'], 0, reason: id);
    }
    expect(jsonEncode(zeilen), isNot(contains('trotzdem')));
  });

  test('ohne Texte der Anforderungen zeigt die Zeile die Id', () {
    final zeilen = (anzeige(ohneTexte: true)['zeilen'] as List).cast<Map>();
    expect(zeilen.map((z) => z['text']), containsAll(['ein', 'haelt', 'aus']));
  });
}
