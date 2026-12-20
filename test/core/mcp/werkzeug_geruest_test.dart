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
}
