// Eine Frage aus Moodle neu erzeugen, deren Papierfassung die Lehrkraft dort
// ergänzt hat: elektro_logik_frage nennt, was die neue Version nicht übernimmt.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/app_zugang.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/features/logik/mcp/logik_werkzeuge.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

class _Zugang implements AppZugang {
  const _Zugang(this.pfad);

  final String pfad;

  @override
  Future<String> arbeitsunterordner() async => pfad;

  @override
  Future<Werkzeugantwort> werkzeug(
    String name,
    Map<String, Object?> argumente,
  ) => throw UnsupportedError('Kein Werkzeug von moocp erwartet: $name');
}

void main() {
  final aufgabe = (jsonDecode(
    File('test/engine/beispiele/logik.json').readAsStringSync(),
  ) as Map).cast<String, Object?>();
  late Directory arbeit;
  final werkzeuge = LogikWerkzeuge();

  setUp(() {
    arbeit = Directory(
      Directory.systemTemp
          .createTempSync('elektro_papier_')
          .resolveSymbolicLinksSync(),
    );
  });
  tearDown(() => arbeit.deleteSync(recursive: true));

  Future<Antwort> frage(Map<String, Object?> aufgabe, String vorlage) async {
    final datei = File(p.join(arbeit.path, 'vorlage.xml'))
      ..writeAsStringSync(vorlage);
    final a = await werkzeuge.frage.aufruf(
      Werkzeugaufruf(
        argumente: {'aufgabe': aufgabe, 'vorlage': datei.path},
        profil: null,
        appAdresse: null,
        appZugang: _Zugang(p.join(arbeit.path, 'plugin-elektro')),
      ),
    );
    expect(a.fehler, isFalse, reason: a.text);
    return a;
  }

  String lies(Antwort a) =>
      File(p.join(arbeit.path, a.text.split('\n')[1])).readAsStringSync();

  test('eigener Inhalt wird genannt, eine geänderte Aufgabe nicht', () async {
    final alt = lies(
      await frage(
        aufgabe,
        '<quiz><question type="stack"><stackversion><text>2026101500</text>'
        '</stackversion></question></quiz>',
      ),
    ).replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n');
    final neu = {
      ...aufgabe,
      'titel': 'Ganz andere Anlage',
      'eingaenge': [
        for (final (i, e)
            in (aufgabe['eingaenge'] as List)
                .cast<Map<String, Object?>>()
                .indexed)
          if (i == 0) {...e, 'text': 'Neue Bedeutung'} else e,
      ],
    };
    final ohne = await frage(neu, alt);
    expect(lies(ohne), contains('<td>Neue Bedeutung</td>'));
    expect(ohne.text, isNot(contains('Papierfassung')));

    const ueberschrift = '<p><strong>Bausteine</strong></p>';
    expect(alt, contains(ueberschrift));
    final mit = await frage(
      neu,
      alt.replaceFirst(
        ueberschrift,
        '<p>Name: ____</p><p><img src="@@PLUGINFILE@@/a.png"></p>$ueberschrift',
      ),
    );
    expect(
      mit.text,
      allOf(
        contains('Papierfassung'),
        contains('Name: ____'),
        contains('a.png'),
        isNot(contains('Kennzeichen')),
      ),
    );
  });
}
