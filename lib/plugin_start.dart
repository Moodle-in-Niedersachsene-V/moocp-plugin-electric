import 'dart:async';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show silenceMcpLogs;

import 'core/mcp/eingabe_ende.dart';
import 'core/mcp/plugin_server.dart';
import 'core/mcp/startparameter.dart';
import 'core/mcp/werkzeug.dart';
import 'elektro.dart';

/// Wie lange das Beenden des Servers höchstens dauern darf, bevor das Programm
/// endet.
const serverStoppenHoechstens = Duration(seconds: 2);

/// Startet das Plugin, wie moocp es startet (README von moocp, Teil 4, „Start
/// und Verbindung“): mit `--port <Zahl>` in [argumente] und dem Schlüssel in
/// `MOOCP_PLUGIN_SCHLUESSEL` ([umgebung]). Das Plugin bietet MCP auf
/// `127.0.0.1` an und endet, wenn [eingabe], seine Standardeingabe, endet; mit
/// `--entwicklung` endet es nicht damit, sondern wenn sein Entwickler es
/// beendet.
///
/// Fehlen Port oder Schlüssel oder sind sie ungültig, ruft es `beenden(2)` und
/// gibt `null` zurück; ohne beides gäbe es nichts anzubieten. Was das Plugin
/// auf stdout und stderr schreibt, verwirft moocp.
///
/// [beenden] ist im Programm `exit`; Tests geben eine Aufzeichnung mit.
Future<PluginServer?> startePlugin(
  List<String> argumente, {
  required Map<String, String> umgebung,
  required List<Werkzeug> werkzeuge,
  required Stream<List<int>> eingabe,
  required void Function(int code) beenden,
}) async {
  // Auch die Meldungen der MCP-Bibliothek gehören nirgends hin: Was in ihnen
  // steht, ist nicht geprüft.
  silenceMcpLogs();
  final start = Startparameter.lesen(argumente, umgebung);
  if (start == null) {
    beenden(2);
    return null;
  }
  final server = PluginServer(
    kurzname: pluginKurzname,
    name: pluginName,
    version: pluginVersion,
    schluessel: start.schluessel,
    werkzeuge: werkzeuge,
    port: start.port,
  );
  await server.start();

  // Zum Entwickeln von Hand gestartet: Es gibt kein moocp am anderen Ende der
  // Standardeingabe, und das Plugin läuft, bis sein Entwickler es beendet.
  if (!start.entwicklung) {
    beiEndeDerEingabe(
      eingabe,
      () => unawaited(() async {
        await server.stop().timeout(serverStoppenHoechstens, onTimeout: () {});
        beenden(0);
      }()),
    );
  }
  return server;
}

/// Der Einstieg des Programms: echte Umgebung, echte Standardeingabe.
Future<void> startePluginImProgramm(
  List<String> argumente,
  List<Werkzeug> werkzeuge,
) async {
  await startePlugin(
    argumente,
    umgebung: Platform.environment,
    werkzeuge: werkzeuge,
    eingabe: stdin,
    beenden: exit,
  );
}
