// Der gemeinsame Fehler beim Lesen einer Aufgabe: Logik- und Stromlaufplan-
// aufgabe werfen denselben Typ, und `LogikFormatFehler` ist ein anderer Name
// dafür.
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart'
    show LogikFormatFehler;
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

void main() {
  test('LogikFormatFehler ist derselbe Typ wie FormatFehler', () {
    expect(() => Logikaufgabe.ausJsonText('{'), throwsA(isA<FormatFehler>()));
    expect(
      () => Stromlaufplanaufgabe.ausJsonText('{'),
      throwsA(isA<LogikFormatFehler>()),
    );
  });
}
