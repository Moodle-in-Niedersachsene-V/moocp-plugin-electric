import 'dart:async';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart' show silenceMcpLogs;

import 'core/mcp/eingabe_ende.dart';
import 'core/mcp/lebenszyklus.dart';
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
/// `127.0.0.1` an und endet, wenn [eingabe], seine Standardeingabe, endet oder
/// moocp `notifications/moocp/ende` schickt; beides schließt zuerst die
/// Fenster ([Lebenszyklus.appEndet]) und beendet das Programm nur einmal. Mit
/// `--entwicklung` endet es nicht damit, sondern wenn sein Entwickler es
/// beendet: Das Ende der Eingabe tut dann nichts, und `ende` schließt nur die
/// Fenster. Meldet moocp ein Profil als abgemeldet, ausgeschaltet oder
/// entfernt, schließt [Lebenszyklus.profilEndet] dessen Fenster.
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
  Lebenszyklus lebenszyklus = const OhneFenster(),
}) async {
  // Auch die Meldungen der MCP-Bibliothek gehören nirgends hin: Was in ihnen
  // steht, ist nicht geprüft.
  silenceMcpLogs();
  final start = Startparameter.lesen(argumente, umgebung);
  if (start == null) {
    beenden(2);
    return null;
  }
  late final PluginServer server;
  var beendet = false;

  // Ein Weg für `ende` und das Ende der Eingabe: Kommen beide, endet das
  // Programm trotzdem nur einmal.
  Future<void> enden() async {
    if (beendet) return;
    beendet = true;
    await _fensterSchliessen(lebenszyklus);
    try {
      await server.stop().timeout(serverStoppenHoechstens, onTimeout: () {});
    } on Object {
      // Beim Beenden zählt nur noch das Beenden selbst.
    }
    beenden(0);
  }

  server = PluginServer(
    kurzname: pluginKurzname,
    name: pluginName,
    version: pluginVersion,
    schluessel: start.schluessel,
    werkzeuge: werkzeuge,
    port: start.port,
    beiEnde: () {
      if (start.entwicklung) {
        // Das Startskript des Entwicklers hält das Plugin über moocp hinaus am
        // Leben; nur die Fenster gehen zu.
        unawaited(_fensterSchliessen(lebenszyklus));
      } else {
        unawaited(enden());
      }
    },
    beiProfilEnde: (profil) => unawaited(() async {
      try {
        await lebenszyklus.profilEndet(profil);
      } on Object {
        // Ein Fenster, das sich nicht schließen lässt, darf das Plugin nicht
        // mitreißen.
      }
    }()),
  );
  await server.start();

  // Zum Entwickeln von Hand gestartet: Es gibt kein moocp am anderen Ende der
  // Standardeingabe, und das Plugin läuft, bis sein Entwickler es beendet.
  if (!start.entwicklung) {
    beiEndeDerEingabe(eingabe, () => unawaited(enden()));
  }
  return server;
}

/// Schließt alle Fenster; scheitert das, bleiben sie offen: Das Ende des
/// Programms oder der Entwicklungslauf soll daran nicht hängen.
Future<void> _fensterSchliessen(Lebenszyklus lebenszyklus) async {
  try {
    await lebenszyklus.appEndet();
  } on Object {
    // Siehe oben: Ein Fenster, das sich nicht schließen lässt, hält nichts auf.
  }
}

/// Der Einstieg des Programms: echte Umgebung, echte Standardeingabe.
Future<void> startePluginImProgramm(
  List<String> argumente,
  List<Werkzeug> werkzeuge, {
  Lebenszyklus lebenszyklus = const OhneFenster(),
}) async {
  await startePlugin(
    argumente,
    umgebung: Platform.environment,
    werkzeuge: werkzeuge,
    eingabe: stdin,
    beenden: exit,
    lebenszyklus: lebenszyklus,
  );
}
