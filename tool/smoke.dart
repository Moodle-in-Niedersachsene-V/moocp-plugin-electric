// Prüft einen entpackten Plugin-Ordner so, wie er auf dem Rechner einer
// Lehrkraft läuft: Inhalt, Start wie durch moocp (`--port`, Schlüssel in der
// Umgebung), Werkzeuge, eine Bewertung durch den Prüfkern (QuickJS aus lib/,
// JS und Beispielaufgabe aus web/) und ein sauberes Ende. Es braucht weder ein
// laufendes moocp noch einen Browser.
//
//   dart run tool/smoke.dart <Plugin-Ordner>
//
// Der Release-Workflow ruft es auf jedem System mit dem entpackten Paket auf.
// Aus dem Projekt nimmt es nur zwei Schaltungen mit bekannter Punktzahl und den
// MCP-Client der Tests.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show silenceMcpLogs;

import '../test/support/mcp_client.dart';

const _hoechstdauer = Duration(minutes: 2);

const _loesungen = 'test/logik/beispiele/muehle-band/loesungen';

final class _Fehlschlag implements Exception {
  _Fehlschlag(this.grund);

  final String grund;

  @override
  String toString() => grund;
}

void _verlange(bool bedingung, String grund) {
  if (!bedingung) throw _Fehlschlag(grund);
}

Process? _plugin;

Future<void> main(List<String> argumente) async {
  if (argumente.length != 1) {
    stderr.writeln('Aufruf: dart run tool/smoke.dart <Plugin-Ordner>');
    exit(2);
  }
  final frist = Timer(_hoechstdauer, () {
    _plugin?.kill();
    stderr.writeln('SMOKE-TEST GESCHEITERT: nach $_hoechstdauer abgebrochen.');
    exit(1);
  });
  silenceMcpLogs();
  var code = 0;
  try {
    await _pruefe(Directory(argumente.single).absolute.path);
    stdout.writeln('SMOKE-TEST BESTANDEN');
  } on Object catch (fehler, spur) {
    stderr.writeln('SMOKE-TEST GESCHEITERT: $fehler');
    if (fehler is! _Fehlschlag) stderr.writeln(spur);
    code = 1;
  } finally {
    _plugin?.kill();
    frist.cancel();
  }
  exit(code);
}

Future<void> _pruefe(String ordner) async {
  File datei(String pfad) => File('$ordner/$pfad');
  Map<String, Object?> json(File d) =>
      (jsonDecode(d.readAsStringSync()) as Map).cast<String, Object?>();

  // 1. Inhalt.
  _verlange(datei('plugin.json').existsSync(), 'plugin.json fehlt in $ordner.');
  final beschreibung = json(datei('plugin.json'));
  final programm = datei(beschreibung['program'] as String);
  _verlange(
    programm.existsSync(),
    'Das Programm ${beschreibung['program']} fehlt.',
  );
  if (!Platform.isWindows) {
    _verlange(
      programm.statSync().mode & 0x49 == 0x49,
      'Das Programm ist nicht ausführbar.',
    );
  }
  for (final name in ['LICENSE.md', 'LIZENZEN.txt']) {
    _verlange(datei(name).existsSync(), '$name fehlt.');
  }
  final skills = (beschreibung['skills'] as List).cast<String>();
  _verlange(skills.isNotEmpty, 'plugin.json nennt keinen Skill.');
  for (final skill in skills) {
    _verlange(
      datei('skills/$skill/SKILL.md').existsSync(),
      'Der Skill $skill fehlt.',
    );
  }
  stdout.writeln('ok: plugin.json, Programm, Skills und Lizenzen sind da');

  // 2. Start wie durch moocp. Der Arbeitsordner ist leer, damit das Programm
  // nichts aus dem Quelltext findet.
  final leer = await Directory.systemTemp.createTemp('elektro-smoke-');
  try {
    final port = await freierPort();
    final plugin = _plugin = await Process.start(
      programm.path,
      ['--port', '$port'],
      environment: {'MOOCP_PLUGIN_SCHLUESSEL': testSchluessel},
      workingDirectory: leer.path,
    );
    plugin.stdout.drain<void>().ignore();
    plugin.stderr.listen(stderr.add);
    int? beendet;
    unawaited(plugin.exitCode.then((code) => beendet = code));

    TestVerbindung? verbindung;
    while (verbindung == null) {
      _verlange(beendet == null, 'Das Plugin endete mit Code $beendet.');
      try {
        verbindung = await TestVerbindung.verbinden(port);
      } on Object {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }

    // 3. Werkzeuge.
    final namen = [for (final w in await verbindung.werkzeuge()) w.name];
    for (final name in ['elektro_info', 'elektro_logik_bewerten']) {
      _verlange(namen.contains(name), 'Das Werkzeug $name fehlt: $namen');
    }
    stdout.writeln(
      'ok: das Plugin startet und bietet ${namen.length} '
      'Werkzeuge an: ${namen.join(', ')}',
    );

    Future<String> rufe(
      String name, [
      Map<String, Object?> argumente = const {},
    ]) async {
      final antwort = await verbindung!.aufrufen(name, argumente: argumente);
      final text = antwortText(antwort);
      _verlange(antwort.isError != true, '$name scheitert: $text');
      return text;
    }

    final info = await rufe('elektro_info');
    _verlange(
      info == '${beschreibung['name']} ${beschreibung['version']}',
      'elektro_info nennt „$info“.',
    );

    // 4. Bewerten: Ohne die QuickJS-Bibliothek oder web/ gibt es keine Punkte.
    final aufgabe = json(datei('web/beispiele/logik/muehle-band.json'));
    final projekt = File.fromUri(Platform.script).parent.parent.path;
    for (final (loesung, punkte) in [
      ('richtig_selbsthaltung', '12 von 12 Punkten'),
      ('fehler_negation_fehlt', '7 von 12 Punkten'),
    ]) {
      final text = await rufe('elektro_logik_bewerten', {
        'aufgabe': aufgabe,
        'schaltung': json(File('$projekt/$_loesungen/$loesung.json')),
      });
      _verlange(
        text.contains(punkte),
        '$loesung sollte $punkte bekommen:\n$text',
      );
    }
    stdout.writeln('ok: der Prüfkern des Pakets bewertet die Beispiellösungen');

    // 5. moocp beendet das Plugin.
    await verbindung.benachrichtigen('notifications/moocp/ende');
    final code = await plugin.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () => throw _Fehlschlag('Das Plugin endet nicht.'),
    );
    _verlange(code == 0, 'Das Plugin endete mit Code $code.');
    await verbindung.schliessen();
    stdout.writeln('ok: das Plugin endet auf Anweisung von moocp');
  } finally {
    _plugin?.kill();
    try {
      await leer.delete(recursive: true);
    } on FileSystemException {
      // Windows gibt den Arbeitsordner eines eben beendeten Programms
      // manchmal noch nicht frei.
    }
  }
}
