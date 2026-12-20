import 'dart:io';

import 'package:elektro/features/logik/data/element_regeln.dart';
import 'package:elektro/features/logik/data/stack_bloecke.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Jede JavaScript-Datei des Stromlaufplans muss in einer Moodle-Frage und in
/// einem Element bestehen, wie die der Logikaufgabe. Die Dateien werden
/// gesucht, nicht aufgezählt: Spätere Dateien fallen vom ersten Tag an auf.
/// Dazu kommen die Kerndateien, die der Stromlaufplan mit anderen teilt
/// (`gemeinsam/kern`).
void main() {
  late List<File> dateien;

  setUpAll(() async {
    final web = await findeWebOrdner();
    dateien = [
      for (final ordner in [
        p.join(web.path, 'stromlaufplan'),
        p.join(web.path, 'gemeinsam', 'kern'),
      ])
        ...Directory(ordner)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.js')),
    ]..sort((a, b) => a.path.compareTo(b.path));
  });

  test('es gibt Dateien zu prüfen', () {
    expect(dateien, isNotEmpty);
  });

  test('der Code besteht die Prüfungen für Fragen und Elemente', () {
    for (final datei in dateien) {
      final name = p.basename(datei.path);
      final code = ohneKommentare(datei.readAsStringSync());
      expect(() => pruefeCode(code, name), returnsNormally, reason: name);
      expect(
        elementFehler('<body><script>\n$code\n</script></body>'),
        isEmpty,
        reason: name,
      );
    }
  });

  test('keine Vorlagenzeichenketten, und import und fetch nirgends', () {
    for (final datei in dateien) {
      final text = datei.readAsStringSync();
      expect(
        ohneKommentare(text).contains('`'),
        isFalse,
        reason: '${datei.path}: Vorlagenzeichenkette',
      );
      expect(
        RegExp(r'\b(import|fetch)\b').hasMatch(text),
        isFalse,
        reason: datei.path,
      );
    }
  });
}
