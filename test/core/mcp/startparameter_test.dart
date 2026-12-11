import 'package:elektro/core/mcp/startparameter.dart';
import 'package:test/test.dart';

void main() {
  const umgebung = {schluesselVariable: 'geheim'};

  group('Startparameter.lesen', () {
    test('liest Port und Schlüssel', () {
      final start = Startparameter.lesen(['--port', '47902'], umgebung);
      expect(start, isNotNull);
      expect(start!.port, 47902);
      expect(start.schluessel, 'geheim');
      expect(start.entwicklung, isFalse);
    });

    test('--entwicklung schaltet den Entwicklungsbetrieb ein', () {
      final start = Startparameter.lesen([
        '--port',
        '47902',
        '--entwicklung',
      ], umgebung);
      expect(start!.entwicklung, isTrue);
    });

    test('ohne Port gibt es nichts anzubieten', () {
      expect(Startparameter.lesen([], umgebung), isNull);
      expect(Startparameter.lesen(['--port'], umgebung), isNull);
    });

    test('ein ungültiger Port wird abgewiesen', () {
      for (final port in ['0', '-1', '65536', 'abc', '', '80.5']) {
        expect(
          Startparameter.lesen(['--port', port], umgebung),
          isNull,
          reason: port,
        );
      }
    });

    test('ohne Schlüssel oder mit leerem Schlüssel gibt es nichts', () {
      expect(Startparameter.lesen(['--port', '47902'], {}), isNull);
      expect(
        Startparameter.lesen(['--port', '47902'], {schluesselVariable: ''}),
        isNull,
      );
    });

    test('der Schlüssel kommt nie von der Kommandozeile', () {
      expect(
        Startparameter.lesen(['--port', '47902', '--schluessel', 'x'], {}),
        isNull,
      );
    });
  });
}
