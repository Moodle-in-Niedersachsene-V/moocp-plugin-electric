import 'dart:async';
import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart';

import 'app_adresse.dart';
import 'app_zugang.dart';
import 'schluesselvergleich.dart';
import 'werkzeug.dart';

/// Der MCP-Server des Plugins, wie moocp ihn erwartet (README von moocp, Teil
/// 4, „Start und Verbindung“): MCP über Streamable HTTP unter
/// `http://127.0.0.1:<Port>/mcp`, nur auf `127.0.0.1`, und jede Anfrage ohne
/// den Kopf `Authorization: Bearer <Schlüssel>` wird abgewiesen.
///
/// Die Werkzeuge bekommt er von außen ([Werkzeug]); welche Funktionen es gibt,
/// weiß er nicht.
final class PluginServer {
  /// [kurzname] ist der aus `plugin.json`, mit dem jeder Werkzeugname beginnt.
  /// [name] und [version] nennt der Server beim `initialize`. [port] 0 wählt
  /// einen freien Port. Ein Werkzeugname, der moocp nicht genügt, ist ein
  /// Fehler des Programmierers und wirft [ArgumentError] schon hier, nicht erst
  /// beim Verbinden.
  PluginServer({
    required this.kurzname,
    required this.name,
    required this.version,
    required this._schluessel,
    required List<Werkzeug> werkzeuge,
    this._port = 0,
    this.beiEnde,
    this.beiProfilEnde,
  }) : _werkzeuge = List.unmodifiable(werkzeuge) {
    final gesehen = <String>{};
    for (final werkzeug in _werkzeuge) {
      final grund = werkzeugnameFehler(kurzname, werkzeug.name);
      if (grund != null) {
        throw ArgumentError('Der Werkzeugname „${werkzeug.name}“ $grund.');
      }
      if (!gesehen.add(werkzeug.name)) {
        throw ArgumentError('Das Werkzeug „${werkzeug.name}“ gibt es doppelt.');
      }
    }
  }

  final String kurzname;
  final String name;
  final String version;
  final String _schluessel;
  final List<Werkzeug> _werkzeuge;
  final int _port;

  /// Wird gerufen, wenn moocp `notifications/moocp/ende` schickt.
  final void Function()? beiEnde;

  /// Wird mit dem technischen Profilnamen gerufen, wenn moocp mitteilt, dass
  /// das Profil abgemeldet, ausgeschaltet oder entfernt ist.
  final void Function(String profil)? beiProfilEnde;

  /// Die Mitteilung, dass die App endet (moocp E42).
  static const methodeEnde = 'notifications/moocp/ende';

  /// Die Mitteilung über den Zustand eines Instanzprofils (moocp E42);
  /// `params`: `profil` und `zustand`.
  static const methodeProfil = 'notifications/moocp/profil';

  /// Die Zustände aus [methodeProfil], nach denen Fenster des Profils zugehen.
  static const _zustaendeMitEnde = {'abgemeldet', 'ausgeschaltet', 'entfernt'};

  /// Der Satz, den die KI bei einer unerwarteten Ausnahme bekommt, statt ihrer
  /// Meldung: Die Meldung könnte Namen oder Pfade tragen.
  static const unerwartetText =
      'Dieses Werkzeug ist unerwartet fehlgeschlagen.';

  /// Der Kopf, in dem moocp bei jedem `tools/call` das Instanzprofil mitgibt
  /// (`_meta`).
  static const metaProfil = 'moocp/profil';

  /// Der Kopf mit dem Token des laufenden Aufrufs (`_meta`). Er ist geheim wie
  /// der Schlüssel: Er geht nur an die Adresse der App und nirgends sonst hin.
  static const metaAufruf = 'moocp/aufruf';

  /// Die Angabe in `_meta` eines Werkzeugs, wie viele Sekunden moocp darauf
  /// wartet (moocp, `docs/plugins/schnittstelle-v2.md`; höchstens 3600).
  static const metaZeitgrenze = 'moocp/zeitgrenze';

  late final StreamableMcpServer _http = StreamableMcpServer(
    serverFactory: (_) => _mcpServer(),
    host: '127.0.0.1',
    port: _port,
    path: '/mcp',
    enableJsonResponse: true,
    allowedHosts: const {'127.0.0.1', 'localhost'},
    authenticator: (anfrage) => gleichInKonstanterZeit(
      anfrage.headers.value(HttpHeaders.authorizationHeader),
      'Bearer $_schluessel',
    ),
  );

  /// Der Port, auf dem der Server lauscht; nach [start] gültig.
  int get port => _http.boundPort;

  Future<void> start() => _http.start();

  Future<void> stop() => _http.stop();

  /// Ein MCP-Server je Sitzung; moocp verbindet sich bei jedem Start und bei
  /// jedem Wiederverbinden neu.
  McpServer _mcpServer() {
    final server = McpServer(Implementation(name: name, version: version));
    server.server.setNotificationHandler<JsonRpcNotification>(
      methodeEnde,
      (_) async => beiEnde?.call(),
      (params, meta) =>
          JsonRpcNotification(method: methodeEnde, params: params, meta: meta),
    );
    server.server.setNotificationHandler<JsonRpcNotification>(
      methodeProfil,
      (mitteilung) async {
        // Eingabe von außen: nur ein nichtleerer Name und ein bekannter
        // Zustand zählen, alles andere wird übergangen.
        final params = mitteilung.params;
        final profil = params?['profil'];
        final zustand = params?['zustand'];
        if (profil is String &&
            profil.isNotEmpty &&
            zustand is String &&
            _zustaendeMitEnde.contains(zustand)) {
          beiProfilEnde?.call(profil);
        }
      },
      (params, meta) => JsonRpcNotification(
        method: methodeProfil,
        params: params,
        meta: meta,
      ),
    );
    for (final werkzeug in _werkzeuge) {
      server.registerTool(
        werkzeug.name,
        description: werkzeug.beschreibung,
        inputSchema: werkzeug.eingabe,
        annotations: ToolAnnotations(
          title: werkzeug.titel,
          readOnlyHint: werkzeug.wirkung.readOnlyHint,
          destructiveHint: werkzeug.wirkung.destructiveHint,
          // Die Werkzeuge reden nur mit moocp und dem eigenen Speicher.
          openWorldHint: false,
        ),
        meta: switch (werkzeug.zeitgrenze) {
          null => null,
          final grenze => {metaZeitgrenze: grenze.inSeconds},
        },
        callback: (argumente, extra) async {
          final profil = extra.meta?[metaProfil];
          final token = extra.meta?[metaAufruf];
          // Beim `initialize` dieser Sitzung genannt.
          final adresse = appAdresse(
            server.server.getClientCapabilities()?.experimental?['moocp'],
          );
          final abbruch = Completer<void>();
          final abbruchHoerer = extra.signal.onAbort.listen((_) {
            if (!abbruch.isCompleted) abbruch.complete();
          });
          if (extra.signal.aborted && !abbruch.isCompleted) abbruch.complete();
          final aufruf = Werkzeugaufruf(
            argumente: argumente,
            profil: profil is String ? profil : null,
            appAdresse: adresse,
            appZugang: adresse != null && token is String
                ? HttpAppZugang(
                    adresse: adresse,
                    schluessel: _schluessel,
                    aufrufToken: token,
                    abbruch: abbruch.future,
                  )
                : null,
            abbruch: abbruch.future,
          );
          try {
            final antwort = await _antworten(werkzeug, aufruf);
            return CallToolResult(
              content: [TextContent(text: antwort.text)],
              isError: antwort.fehler,
            );
          } finally {
            await abbruchHoerer.cancel();
          }
        },
      );
    }
    return server;
  }

  /// Ruft das Werkzeug auf. Jede Ausnahme wird zu einem festen Satz, denn ihre
  /// Meldung ist nicht geprüft.
  Future<Antwort> _antworten(Werkzeug werkzeug, Werkzeugaufruf aufruf) async {
    try {
      return await werkzeug.aufruf(aufruf);
    } on Object {
      return const Antwort.fehler(unerwartetText);
    }
  }
}
