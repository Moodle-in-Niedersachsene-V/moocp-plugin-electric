// Prüft die Skills des Plugins gegen plugin.json und die Werkzeuge: Ein Skill,
// der ein Werkzeug nennt, das es nicht gibt, oder eine Referenz, die fehlt,
// fiele sonst erst im Gespräch mit der KI auf.

import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/features/ausprobieren/mcp/ausprobier_werkzeuge.dart';
import 'package:elektro/features/engine/mcp/engine_werkzeuge.dart';
import 'package:elektro/features/logik/mcp/logik_werkzeuge.dart';
import 'package:elektro/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart';
import 'package:test/test.dart';

/// Je Funktion des Plugins ihr Skill, die Vorsilbe ihrer Werkzeuge und die
/// Werkzeuge selbst: Der Skill nennt jedes Werkzeug seiner Funktion.
final _funktionen = <({String skill, String vorsilbe, List<Werkzeug> alle})>[
  (
    skill: 'elektro-logikaufgabe',
    vorsilbe: 'elektro_logik_',
    alle: LogikWerkzeuge().alle,
  ),
  (
    skill: 'elektro-stromlaufplanaufgabe',
    vorsilbe: 'elektro_stromlaufplan_',
    alle: StromlaufplanWerkzeuge().alle,
  ),
];

List<File> _dateien(String skill) =>
    Directory('skills/$skill')
        .listSync(recursive: true)
        .whereType<File>()
        .where((d) => d.path.endsWith('.md'))
        .toList();

/// Die Namen mit [vorsilbe], die die Dateien des Skills nennen; „elektro_logik_…“
/// als Sammelname zählt nicht.
Set<String> _genannt(String skill, String vorsilbe) => {
  for (final datei in _dateien(skill))
    ...RegExp('${RegExp.escape(vorsilbe)}[a-z]+(?:_[a-z]+)*')
        .allMatches(datei.readAsStringSync())
        .map((m) => m.group(0)!),
};

void main() {
  final json = jsonDecode(
    File('plugin.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final skills = (json['skills'] as List<Object?>).cast<String>();

  test('plugin.json meldet den Skill jeder Funktion', () {
    expect(skills, containsAll(_funktionen.map((f) => f.skill)));
  });

  test('das Planungsgespräch bespricht jeden Anzeige-Schalter', () {
    final text = File('skills/gemeinsam/planungsgespraech.md')
        .readAsStringSync();
    for (final schalter in [
      'feedback',
      'musterloesung',
      'export',
      'zwischenablage',
      'vollbild',
    ]) {
      expect(text, contains('(`$schalter`'));
    }
  });

  test('die gemeinsame Anleitung zum Aktualisieren nennt beide Werkzeuge', () {
    final genannt = RegExp('elektro_engine_[a-z]+')
        .allMatches(File('skills/gemeinsam/engine.md').readAsStringSync())
        .map((m) => m.group(0)!)
        .toSet();
    expect(genannt, {for (final w in EngineWerkzeuge(const []).alle) w.name});
  });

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

      test('jede genannte Referenz gibt es, im Skill oder gemeinsam', () {
        final text = File('skills/$skill/SKILL.md').readAsStringSync();
        for (final m in RegExp(r'references/([a-z_]+\.md)').allMatches(text)) {
          final eigene = File('skills/$skill/references/${m[1]}').existsSync();
          final gemeinsame = File('skills/gemeinsam/${m[1]}').existsSync();
          // Beides zugleich hieße: Der Bau überschreibt die eigene Datei.
          expect(eigene != gemeinsame, isTrue, reason: m[1]);
        }
      });

      test('das Planungsgespräch gehört zum Skill', () {
        expect(
          File('skills/$skill/SKILL.md').readAsStringSync(),
          contains('references/planungsgespraech.md'),
        );
      });

      test('das Ausprobieren ohne Moodle bieten beide Skills an', () {
        expect(_genannt(skill, 'elektro_a'), {
          for (final w in AusprobierWerkzeuge().alle) w.name,
        });
      });

      test('das Aktualisieren gehört zum Skill', () {
        final text = File('skills/$skill/SKILL.md').readAsStringSync();
        expect(text, contains('references/engine.md'));
        final vorhanden = {
          for (final w in EngineWerkzeuge(const []).alle) w.name,
        };
        final genannt = _genannt(skill, 'elektro_engine_');
        expect(genannt, vorhanden);
      });

      test('genannte Werkzeuge elektro_… gibt es', () {
        for (final f in _funktionen) {
          final vorhanden = f.alle.map((w) => w.name).toSet();
          final genannt = _genannt(skill, f.vorsilbe);
          expect(
            vorhanden.containsAll(genannt),
            isTrue,
            reason: 'unbekannt: ${genannt.difference(vorhanden)}',
          );
          if (f.skill == skill) {
            expect(genannt, isNotEmpty);
            expect(
              genannt,
              equals(vorhanden),
              reason: 'der Skill nennt nicht alle',
            );
          }
        }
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
