// Prüft `plugin.json` gegen die Regeln, nach denen moocp ein Plugin lädt
// (README von moocp, Teil 4, „Plugins“, und `docs/plugins/schnittstelle-v2.md`
// dort, „Beschreibungsdatei“): Bricht die Datei eine Regel, lädt
// moocp das Plugin nicht, und das fiele sonst erst beim Ausprobieren mit moocp
// auf. Dazu die Version, die in `pubspec.yaml`, `plugin.json` und im Code
// steht.
//
// Die Regeln stehen hier als Daten und sind nicht der Code von moocp.

import 'dart:convert';
import 'dart:io';

import 'package:elektro/elektro.dart';
import 'package:elektro/werkzeuge.dart';
import 'package:test/test.dart';

/// Die Versionen der Plugin-Schnittstelle, die moocp bietet.
const _angeboteneSchnittstellen = {3};

/// Die Skills von moocp; ein Skill eines Plugins darf nicht so heißen.
const _skillsVonMoocp = {'lernsituation', 'moodle', 'moodle-fragen'};

/// Die Entwicklungsports des Beispiel-Plugins von moocp :
/// Alle Plugins sollen gleichzeitig im Debugger laufen können.
const _portDesBeispiels = 47900;

final _kurzname = RegExp(r'^[a-z][a-z0-9]*$');
final _skillName = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');

Map<String, Object?> _lesen() =>
    jsonDecode(File('plugin.json').readAsStringSync()) as Map<String, Object?>;

void main() {
  late Map<String, Object?> json;
  setUp(() => json = _lesen());

  test('Name, Kurzname und Version stimmen mit dem Code überein', () {
    expect(json['name'], pluginName);
    expect(json['shortName'], pluginKurzname);
    expect(json['version'], pluginVersion);
  });

  test('die Version steht auch in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final treffer = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(treffer?.group(1), pluginVersion);
  });

  test('die Felder haben die Längen und Formen, die moocp verlangt', () {
    expect((json['name'] as String).length, lessThanOrEqualTo(60));
    expect((json['version'] as String).length, lessThanOrEqualTo(30));
    expect((json['publisher'] as String).length, lessThanOrEqualTo(100));
    expect((json['description'] as String).length, lessThanOrEqualTo(300));
    final kurzname = json['shortName'] as String;
    expect(kurzname, matches(_kurzname));
    expect(kurzname.length, lessThanOrEqualTo(12));
    expect(_angeboteneSchnittstellen, contains(json['apiVersion']));
    expect(json['updateSources'], isA<List<Object?>>());
  });

  test('das Programm liegt relativ im Plugin-Ordner', () {
    final programm = json['program'] as String;
    expect(programm, isNotEmpty);
    expect(programm, isNot(contains(':')));
    expect(programm, isNot(startsWith('/')));
    expect(programm, isNot(startsWith(r'\')));
    expect(programm.split(RegExp(r'[/\\]')), isNot(contains('..')));
    // Die Bibliothek von QuickJS liegt in lib/ neben bin/: Das Programm
    // gehört in bin/ des Ausgabeordners von `dart build cli`.
    expect(programm, startsWith('bin/'));
  });

  test('Skills heißen wie der Kurzname oder beginnen damit', () {
    final skills = (json['skills'] as List<Object?>).cast<String>();
    expect(skills, contains('elektro-logikaufgabe'));
    // moocp installiert nur Skills, die so heißen wie der Kurzname oder mit
    // „<kurzname>-“ beginnen.
    final kurzname = json['shortName'] as String;
    for (final skill in skills) {
      expect(skill, matches(_skillName));
      expect(skill, isNot(isIn(_skillsVonMoocp)));
      expect(
        skill == kurzname || skill.startsWith('$kurzname-'),
        isTrue,
        reason: '$skill beginnt nicht mit „$kurzname-“',
      );
    }
  });

  test('der Entwicklungsport ist frei und gehört keinem anderen Plugin', () {
    final port = json['developmentPort'] as int;
    expect(port, inInclusiveRange(1, 65535));
    expect(port, isNot(_portDesBeispiels));
  });

  test('plugin.json enthält keine Zusatzadressen (ADR 0006)', () {
    expect(json.containsKey('additionalAddresses'), isFalse);
  });

  test('„tools“ sagt, dass das Plugin Werkzeuge meldet', () {
    // Meldet ein Plugin ohne die Angabe Werkzeuge, lädt moocp es nicht.
    expect(ausgelieferteWerkzeuge(), isNotEmpty);
    expect(json['tools'], isTrue);
  });

  test('plugin.json meldet keine Aktionen (docs/design.md)', () {
    expect(json.containsKey('actions'), isFalse);
  });

  test('die Update-Quelle ist das eigene Repository', () {
    expect(json['updateSources'], [
      'Moodle-in-Niedersachsene-V/moocp-plugin-electric',
    ]);
  });
}
