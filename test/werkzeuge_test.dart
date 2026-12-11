import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/mcp/plugin_server.dart';
import 'package:elektro/core/mcp/werkzeug.dart';
import 'package:elektro/elektro.dart';
import 'package:elektro/werkzeuge.dart';
import 'package:mcp_dart/mcp_dart.dart';
import 'package:test/test.dart';

import 'support/mcp_client.dart';

void main() {
  silenceMcpLogs();

  late PluginServer server;
  late TestVerbindung verbindung;

  setUp(() async {
    server = PluginServer(
      kurzname: pluginKurzname,
      name: pluginName,
      version: pluginVersion,
      schluessel: testSchluessel,
      werkzeuge: ausgelieferteWerkzeuge(),
    );
    await server.start();
    addTearDown(server.stop);
    verbindung = await TestVerbindung.verbinden(server.port);
    addTearDown(verbindung.schliessen);
  });

  test('die Werkzeugliste enthält elektro_info', () async {
    final namen = (await verbindung.werkzeuge()).map((w) => w.name);
    expect(namen, contains('elektro_info'));
  });

  test('die Werkzeugliste enthält die Werkzeuge der Logikaufgaben', () async {
    final namen = (await verbindung.werkzeuge()).map((w) => w.name);
    expect(
      namen,
      containsAll([
        'elektro_logik_editor',
        'elektro_logik_pruefen',
        'elektro_logik_bewerten',
        'elektro_logik_frage',
        'elektro_logik_element',
        'elektro_logik_lesen',
      ]),
    );
  });

  test('elektro_logik_pruefen nimmt die Aufgabe als Objekt über MCP', () async {
    final aufgabe = jsonDecode(
      File('test/logik/beispiele/muehle-band/aufgabe.json').readAsStringSync(),
    );
    final ergebnis = await verbindung.aufrufen(
      'elektro_logik_pruefen',
      argumente: {'aufgabe': aufgabe},
    );
    expect(ergebnis.isError, isFalse, reason: antwortText(ergebnis));
    expect(antwortText(ergebnis), contains('in Ordnung'));
  });

  test('alle ausgelieferten Werkzeuge genügen den Regeln von moocp', () {
    for (final werkzeug in ausgelieferteWerkzeuge()) {
      expect(
        werkzeugnameFehler(pluginKurzname, werkzeug.name),
        isNull,
        reason: werkzeug.name,
      );
      expect(werkzeug.beschreibung, isNotEmpty, reason: werkzeug.name);
    }
  });

  test('elektro_info nennt Name und Version des Plugins', () async {
    final ergebnis = await verbindung.aufrufen('elektro_info');
    expect(ergebnis.isError, isFalse);
    expect(antwortText(ergebnis), '$pluginName $pluginVersion');
  });

  test('der Server nennt dieselbe Version beim initialize', () async {
    expect(server.version, pluginVersion);
    expect(pluginVersion, matches(RegExp(r'^\d+\.\d+\.\d+$')));
  });
}
