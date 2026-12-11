import 'package:elektro/core/js/js_engine.dart';
import 'package:test/test.dart';

void main() {
  late JsEngine engine;

  setUp(() => engine = JsEngine());
  tearDown(() => engine.freigeben());

  test('wertet einen Ausdruck aus', () {
    final ergebnis = engine.auswerten('1 + 2 * 3');

    expect(ergebnis.istFehler, isFalse);
    expect(ergebnis.text, '7');
  });

  test('behält Zustand über mehrere Aufrufe', () {
    engine.auswerten(
      'var zaehler = 10; function plus(n) { return zaehler += n; }',
    );

    expect(engine.auswerten('plus(5)').text, '15');
    expect(engine.auswerten('plus(1)').text, '16');
    expect(engine.auswerten('zaehler').text, '16');
  });

  test('meldet einen Syntaxfehler als Ergebnis', () {
    final ergebnis = engine.auswerten('var = ;');

    expect(ergebnis.istFehler, isTrue);
    expect(ergebnis.text, contains('SyntaxError'));
  });

  test('meldet eine geworfene Ausnahme als Ergebnis', () {
    final ergebnis = engine.auswerten('throw new Error("kaputt")');

    expect(ergebnis.istFehler, isTrue);
    expect(ergebnis.text, contains('kaputt'));
  });

  test('bleibt nach einem Fehler benutzbar', () {
    engine.auswerten('var a = 4;');
    engine.auswerten('throw new Error("x")');

    expect(engine.auswerten('a * 2').text, '8');
  });

  test('reicht Unicode unverändert hin und zurück', () {
    const text = 'Größe ✓ 漢字 😀';

    expect(engine.auswerten('"$text"').text, text);
    // Das Emoji besteht in JavaScript aus zwei UTF-16-Einheiten wie in Dart.
    expect(engine.auswerten('"$text".length').text, '${text.length}');
    // Großschreibung macht aus „ß“ zwei Zeichen; Dart tut das nicht, daher fest.
    expect(engine.auswerten('"$text".toUpperCase()').text, 'GRÖSSE ✓ 漢字 😀');
    expect(
      engine.auswerten('Array.from("$text").reverse().join("")').text,
      text.runes.toList().reversed.map(String.fromCharCode).join(),
    );
  });

  test('verwirft die Auswertung nach dem Freigeben mit einer Ausnahme', () {
    final andere = JsEngine()..freigeben();

    expect(() => andere.auswerten('1'), throwsStateError);
    andere.freigeben();
  });
}
