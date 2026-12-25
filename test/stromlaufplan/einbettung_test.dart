import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/logik/data/stack_bloecke.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_bloecke.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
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

  test('der erzeugte Code der Frage besteht dieselben Prüfungen', () async {
    final quellen = await PlanStackQuellen.ausWebOrdner();
    for (final name in [
      'selbsthaltung',
      'wendeschuetz',
      'stern-dreieck',
      'wendeschuetz-logo',
    ]) {
      final aufgabe = Stromlaufplanaufgabe.ausJson(
        JsonObjekt.von(
          jsonDecode(
            File('test/stromlaufplan/beispiele/$name/aufgabe.json')
                .readAsStringSync(),
          ) as Map,
          'Aufgabe',
        ),
      );
      final codes = {
        'Editor-Code': planEditorCode(
          quellen,
          aufgabe,
          kennung: 1,
          schluessel: 2,
        ),
        'Code der Musterlösung': planMusterCode(quellen, aufgabe),
      };
      for (final MapEntry(key: art, value: code) in codes.entries) {
        final grund = '$name, $art';
        expect(() => pruefeCode(code, art), returnsNormally, reason: grund);
        expect(
          elementFehler('<body><script>\n$code\n</script></body>'),
          isEmpty,
          reason: grund,
        );
        expect(
          RegExp(r'\b(import|fetch)\b').hasMatch(code),
          isFalse,
          reason: grund,
        );
        // Alles steckt in einer Funktion.
        expect(code, startsWith("(function () {\n  'use strict';"));
        expect(code, endsWith('})();'));
      }
    }
  });

  test('der Code der Element-Datei besteht dieselben Prüfungen', () async {
    final quellen = await PlanStackQuellen.ausWebOrdner();
    for (final name in [
      'selbsthaltung',
      'wendeschuetz',
      'stern-dreieck',
      'wendeschuetz-logo',
    ]) {
      final j = (jsonDecode(
        File('test/stromlaufplan/beispiele/$name/aufgabe.json')
            .readAsStringSync(),
      ) as Map).cast<String, Object?>();
      for (final (feedback, vollbild) in [(true, true), (false, false)]) {
        final aufgabe = Stromlaufplanaufgabe.ausJson(
          JsonObjekt.von({
            ...j,
            'anzeige': {
              'feedback': feedback,
              'musterloesung': feedback,
              'export': false,
              'vollbild': vollbild,
            },
          }, 'Aufgabe'),
        );
        final datei = PlanElementErzeuger(quellen).erzeuge(aufgabe);
        final code = RegExp(r'<script>\n([\s\S]*?)\n</script>')
            .allMatches(datei.html)
            .last[1]!;
        final grund = '$name, feedback=$feedback';
        // Mit LOGO! trägt das Element den Editor der Logikaufgabe, in dem „[[“
        // vorkommt. Das stört nur STACK, und die Frage schreibt es um (oben).
        if (!aufgabe.enthaeltLogo) {
          expect(() => pruefeCode(code, grund), returnsNormally, reason: grund);
        }
        expect(elementFehler(datei.html), isEmpty, reason: grund);
        expect(
          RegExp(r'\b(import|fetch)\b').hasMatch(code),
          isFalse,
          reason: grund,
        );
      }
    }
  });
}
