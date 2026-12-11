import 'package:elektro/core/mcp/schluesselvergleich.dart';
import 'package:test/test.dart';

void main() {
  test('gleiche Texte sind gleich', () {
    expect(gleichInKonstanterZeit('Bearer abc', 'Bearer abc'), isTrue);
  });

  test('ein fehlender Kopf ist nie gleich', () {
    expect(gleichInKonstanterZeit(null, 'Bearer abc'), isFalse);
  });

  test(
    'ein abweichendes Zeichen, ein kürzerer und ein längerer Text nicht',
    () {
      expect(gleichInKonstanterZeit('Bearer abd', 'Bearer abc'), isFalse);
      expect(gleichInKonstanterZeit('Bearer ab', 'Bearer abc'), isFalse);
      expect(gleichInKonstanterZeit('Bearer abcd', 'Bearer abc'), isFalse);
      expect(gleichInKonstanterZeit('', 'Bearer abc'), isFalse);
    },
  );
}
