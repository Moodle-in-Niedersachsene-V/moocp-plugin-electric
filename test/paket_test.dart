// Prüft, was `erstelle_archiv.ps1` (Windows) bzw. `erstelle_archiv.sh` (Linux,
// macOS; braucht `zip` und `unzip`) in ein Release legt: die Namen der Dateien,
// die Form der Prüfsumme und die Kopie von `plugin.json`, nach den Regeln, nach
// denen moocp ein Paket annimmt. Gepackt wird ein Plugin-Ordner mit einem
// Platzhalter statt des Programms; gebaut wird nichts.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/elektro.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

final _system = Platform.isWindows
    ? 'windows'
    : Platform.isMacOS
    ? 'macos'
    : 'linux';

/// Der Name eines Pakets je System, wie moocp ihn liest.
final _paketName = RegExp(
  '^[a-z][a-z0-9]{0,11}_${_system}_(x64|arm64)_[A-Za-z0-9._-]{1,30}\\.moocp\$',
);

void main() {
  late Directory ordner;
  setUp(() => ordner = Directory.systemTemp.createTempSync('elektro-paket-'));
  tearDown(() => ordner.deleteSync(recursive: true));

  /// Startet das Skript mit Fingerabdrücken, deren letzte Engine
  /// [freigegeben] ist oder nicht.
  Future<ProcessResult> packe(
    String plugin,
    String ausgabe, {
    required bool freigegeben,
  }) {
    final abdruecke = File(p.join(ordner.path, 'fingerabdruecke.json'))
      ..writeAsStringSync(
        jsonEncode([
          {'engine': 1, 'sha256': '', 'freigegeben': true},
          {'engine': 2, 'sha256': '', 'freigegeben': freigegeben},
        ]),
      );
    return Platform.isWindows
        ? Process.run('powershell', [
            '-NoProfile',
            '-ExecutionPolicy',
            'Bypass',
            '-File',
            'erstelle_archiv.ps1',
            '-Plugin',
            plugin,
            '-Ausgabe',
            ausgabe,
            '-Fingerabdruecke',
            abdruecke.path,
          ])
        : Process.run('bash', [
            'erstelle_archiv.sh',
            '--plugin',
            plugin,
            '--ausgabe',
            ausgabe,
            '--fingerabdruecke',
            abdruecke.path,
          ]);
  }

  test('ohne freigegebene Engine packt das Skript nicht', () async {
    final ausgabe = p.join(ordner.path, 'release');

    final lauf = await packe(
      p.join(ordner.path, 'plugin'),
      ausgabe,
      freigegeben: false,
    );

    expect(lauf.exitCode, isNot(0));
    expect('${lauf.stderr}', contains('freigegeben'));
    expect(Directory(ausgabe).existsSync(), isFalse);
  });

  test('das Skript legt Paket, Prüfsumme und plugin.json ab', () async {
    final plugin = p.join(ordner.path, 'plugin');
    final ausgabe = Directory(p.join(ordner.path, 'release'));
    final programm = p.join(plugin, 'bin', 'elektro.exe');
    File(programm).createSync(recursive: true);
    if (!Platform.isWindows) Process.runSync('chmod', ['+x', programm]);
    final beschreibung = File('plugin.json')
        .copySync(p.join(plugin, 'plugin.json'));

    final lauf = await packe(plugin, ausgabe.path, freigegeben: true);
    expect(lauf.exitCode, 0, reason: '${lauf.stdout}\n${lauf.stderr}');

    final namen = [for (final e in ausgabe.listSync()) p.basename(e.path)];
    final paket = namen.singleWhere((name) => name.endsWith('.moocp'));
    expect(paket, matches(_paketName));
    expect(paket, startsWith('${pluginKurzname}_${_system}_'));
    expect(paket, endsWith('_$pluginVersion.moocp'));
    expect(namen, unorderedEquals([paket, '$paket.sha256', 'plugin.json']));

    final summe = File(p.join(ausgabe.path, '$paket.sha256')).readAsBytesSync();
    expect(
      utf8.decode(summe),
      matches(RegExp('^[0-9a-f]{64}  ${RegExp.escape(paket)}\n\$')),
    );
    expect(
      File(p.join(ausgabe.path, 'plugin.json')).readAsBytesSync(),
      beschreibung.readAsBytesSync(),
    );
  });
}
