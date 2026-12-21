// Das Gerüst der Werkzeuge: Was die KI beheben kann, wird zur Antwort mit
// Meldung; alles andere geht weiter.
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/core/mcp/werkzeug_geruest.dart';
import 'package:test/test.dart';

Antwort? _nichts(Object fehler) => null;

void main() {
  test('eine Anleitung wird zur Fehlerantwort mit ihrer Meldung', () async {
    final a = await melde(
      () async => throw const Anleitung('Mach X.'),
      _nichts,
    );
    expect(a.fehler, isTrue);
    expect(a.text, 'Mach X.');
  });

  test('ein bekannter Fehler wird übersetzt', () async {
    final a = await melde(
      () async => throw const FormatException('kaputt'),
      (f) => f is FormatException ? Antwort.fehler('Lesefehler: $f') : null,
    );
    expect(a.fehler, isTrue);
    expect(a.text, contains('Lesefehler'));
  });

  test('ein unbekannter Fehler geht weiter', () {
    expect(
      melde(() async => throw StateError('Programmfehler'), _nichts),
      throwsStateError,
    );
  });

  test('eine Antwort kommt unverändert zurück', () async {
    final a = await melde(() async => const Antwort.text('ok'), _nichts);
    expect(a.text, 'ok');
    expect(a.fehler, isFalse);
  });

  test('objektOderNull nimmt nur Objekte', () {
    expect(objektOderNull({'a': 1}), {'a': 1});
    expect(objektOderNull([1]), isNull);
    expect(objektOderNull(null), isNull);
  });

  group('Parameter von Werkzeugen', () {
    test('ein Objekt kommt zurück, ein fehlender Parameter ist null', () {
      expect(
        objektParameter({
          'a': {'x': 1},
        }, 'a'),
        {'x': 1},
      );
      expect(objektParameter(<String, Object?>{}, 'a'), isNull);
      expect(objektParameter({'a': null}, 'a'), isNull);
    });

    test('ein Parameter anderen Typs wird gemeldet, nicht übergangen', () {
      for (final falsch in [
        'text',
        5,
        true,
        [1],
      ]) {
        expect(
          () => objektParameter({'aufgabe': falsch}, 'aufgabe'),
          throwsA(
            isA<Anleitung>().having(
              (a) => a.meldung,
              'Meldung',
              contains('„aufgabe“ muss ein JSON-Objekt sein'),
            ),
          ),
          reason: '$falsch',
        );
      }
    });

    test('ein Text kommt zurück, leer oder fehlend ist null', () {
      expect(textParameter({'a': 'x'}, 'a'), 'x');
      expect(textParameter({'a': ''}, 'a'), isNull);
      expect(textParameter(<String, Object?>{}, 'a'), isNull);
      expect(textParameter({'a': null}, 'a'), isNull);
    });

    test('ein Parameter anderen Typs als Text wird gemeldet', () {
      for (final falsch in [
        5,
        true,
        [1],
        {'a': 1},
      ]) {
        expect(
          () => textParameter({'vorlage': falsch}, 'vorlage'),
          throwsA(
            isA<Anleitung>().having(
              (a) => a.meldung,
              'Meldung',
              contains('„vorlage“ muss ein Text sein'),
            ),
          ),
          reason: '$falsch',
        );
      }
    });
  });
}
