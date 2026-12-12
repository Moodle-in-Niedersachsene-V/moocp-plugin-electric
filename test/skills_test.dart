// Prüft die Skills des Plugins gegen plugin.json und die Werkzeuge: Ein Skill,
// der ein Werkzeug nennt, das es nicht gibt, oder eine Referenz, die fehlt,
// fiele sonst erst im Gespräch mit der KI auf.

import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/mcp/logik_werkzeuge.dart';
import 'package:test/test.dart';

List<File> _dateien(String skill) =>
    Directory('skills/$skill')
        .listSync(recursive: true)
        .whereType<File>()
        .where((d) => d.path.endsWith('.md'))
        .toList();

void main() {
  final json = jsonDecode(
    File('plugin.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final skills = (json['skills'] as List<Object?>).cast<String>();

  for (final skill in skills) {
    group('Skill $skill', () {
      final kopf = RegExp(r'^---\nname: (.+)\ndescription: "(.+)"\n---\n')
          .firstMatch(
            File('skills/$skill/SKILL.md')
                .readAsStringSync()
                .replaceAll('\r\n', '\n'),
          );

      test('SKILL.md hat Name und Beschreibung', () {
        expect(kopf, isNotNull);
        expect(kopf!.group(1), skill);
        expect(kopf.group(2)!.length, lessThan(1024));
      });

      test('jede Datei unter references/ ist in SKILL.md genannt', () {
        final text = File('skills/$skill/SKILL.md').readAsStringSync();
        for (final datei in Directory('skills/$skill/references').listSync()) {
          final name = datei.uri.pathSegments.last;
          expect(text, contains('references/$name'));
        }
      });

      test('genannte Werkzeuge elektro_… gibt es', () {
        final vorhanden = LogikWerkzeuge().alle.map((w) => w.name).toSet();
        final genannt = <String>{};
        for (final datei in _dateien(skill)) {
          genannt.addAll(
            RegExp(r'elektro_logik_[a-z]+(?:_[a-z]+)*')
                .allMatches(datei.readAsStringSync())
                .map((m) => m.group(0)!),
          );
        }
        expect(genannt, isNotEmpty);
        expect(
          vorhanden.containsAll(genannt),
          isTrue,
          reason: 'unbekannt: ${genannt.difference(vorhanden)}',
        );
        expect(
          genannt,
          equals(vorhanden),
          reason: 'der Skill nennt nicht alle',
        );
      });

      test('keine Verweise auf den alten Baukasten', () {
        for (final datei in _dateien(skill)) {
          final text = datei.readAsStringSync().toLowerCase();
          expect(text, isNot(contains('logo-stack-framework')));
          expect(text, isNot(contains('npm test')));
          expect(text, isNot(contains('werkzeuge/')));
        }
      });
    });
  }
}
