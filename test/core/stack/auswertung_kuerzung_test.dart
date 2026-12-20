// Das gemeinsame Kürzen der Auswertung (`punkte;z;text`): Ergebnis nie länger
// als erlaubt, auch wenn das neue Kennzeichen mehr Stellen hat als das alte.
import 'dart:convert';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/stack/auswertung_kuerzung.dart';
import 'package:test/test.dart';

void main() {
  late JsEngine engine;

  setUp(() {
    engine = JsEngine();
    final geladen = engine.auswerten(auswertungKuerzung);
    expect(geladen.istFehler, isFalse, reason: geladen.text);
  });
  tearDown(() => engine.freigeben());

  /// Kürzt mit einem Kennzeichen, das bei kurzem Text zehnstellig und sonst
  /// zweistellig ist: das neue Kennzeichen hat dann mehr Stellen als das alte.
  Map<String, Object?> kuerze(String auswertung, int maxBytes) {
    final ergebnis = engine.auswerten(
      'JSON.stringify(ElektroKuerzung.kuerze('
      '${jsonEncode(auswertung)}, "[[1,2],[3]]", 1234, 5678, $maxBytes, '
      '(s, k, z, p, t) => (t.length < 100 ? 1234567890 : 12), '
      '(p, z, t) => p + ";" + z + ";" + t))',
    );
    expect(ergebnis.istFehler, isFalse, reason: ergebnis.text);
    return (jsonDecode(ergebnis.text) as Map).cast();
  }

  test('was schon passt, kommt unverändert zurück', () {
    expect(kuerze('5;12;kurz', 100), {'auswertung': '5;12;kurz'});
  });

  test('ein Kennzeichen mit mehr Stellen überschreitet die Grenze nicht', () {
    final auswertung = '5;12;${'abcdefghij ' * 40}';
    for (var max = 30; max < 200; max++) {
      final e = kuerze(auswertung, max);
      final text = e['auswertung']! as String;
      expect(utf8.encode(text).length, lessThanOrEqualTo(max), reason: '$max');
      expect(text, endsWith('…'));
    }
  });

  test('ohne Platz meldet es einen Fehler', () {
    expect(kuerze('5;12;${'x' * 50}', 3), contains('fehler'));
  });
}
