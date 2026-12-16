/// Ein MCP-Client, der sich so mit dem Plugin verbindet wie moocp: Streamable
/// HTTP auf `127.0.0.1`, der Schlüssel als `Authorization: Bearer`, die Adresse
/// der App unter `capabilities.experimental.moocp` beim `initialize`.
library;

import 'dart:io';

import 'package:mcp_dart/mcp_dart.dart';

/// Ein fester Schlüssel für Tests.
const testSchluessel = 'testschluessel-nur-fuer-tests';

/// Die Adresse der App, die die Tests beim `initialize` mitgeben.
const testAppAdresse = 'http://127.0.0.1:45678';

/// Ein freier Port: Er wird gebunden und sofort wieder freigegeben.
Future<int> freierPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

/// Eine Verbindung zum Plugin auf [port]. Mit [schluessel] `null` geht kein
/// `Authorization`-Kopf mit. Ein abgewiesener Schlüssel lässt [verbinden]
/// scheitern.
final class TestVerbindung {
  TestVerbindung._(this._client, this._transport);

  static Future<TestVerbindung> verbinden(
    int port, {
    String? schluessel = testSchluessel,
    String adresse = testAppAdresse,
  }) async {
    final transport = StreamableHttpClientTransport(
      Uri.parse('http://127.0.0.1:$port/mcp'),
      opts: StreamableHttpClientTransportOptions(
        requestInit: {
          'headers': {
            if (schluessel != null) 'Authorization': 'Bearer $schluessel',
          },
        },
        reconnectionOptions: const StreamableHttpReconnectionOptions(
          maxReconnectionDelay: 1000,
          initialReconnectionDelay: 1000,
          reconnectionDelayGrowFactor: 1,
          maxRetries: 0,
        ),
      ),
    );
    final client = McpClient(
      const Implementation(name: 'moocp-test', version: '1'),
      options: McpClientOptions(
        // Der Ablauf mit `initialize`: Nur dort gibt es die capabilities, in
        // denen die Adresse der App mitgeht.
        protocol: McpProtocol.legacy,
        capabilities: ClientCapabilities(
          experimental: {
            'moocp': {'schnittstelle': 2, 'adresse': adresse},
          },
        ),
      ),
    );
    try {
      await client.connect(transport).timeout(const Duration(seconds: 10));
    } on Object {
      await _schliessen(client, transport);
      rethrow;
    }
    return TestVerbindung._(client, transport);
  }

  final McpClient _client;
  final StreamableHttpClientTransport _transport;

  Future<List<Tool>> werkzeuge() async => (await _client.listTools()).tools;

  /// Ruft [name] auf, mit dem Instanzprofil [profil] in `_meta`, dazu die
  /// Einträge [meta] (etwa das Token des Aufrufs, `moocp/aufruf`).
  Future<CallToolResult> aufrufen(
    String name, {
    Map<String, Object?> argumente = const {},
    String profil = 'moodle',
    Map<String, Object?> meta = const {},
  }) => _client.request<CallToolResult>(
    JsonRpcCallToolRequest(
      id: -1,
      params: CallToolRequest(name: name, arguments: argumente).toJson(),
      meta: {'moocp/profil': profil, ...meta},
    ),
    CallToolResult.fromJson,
    RequestOptions(timeout: const Duration(seconds: 10)),
  );

  /// Schickt die Mitteilung [methode] an das Plugin, wie moocp es mit `ende`
  /// und `profil` tut.
  Future<void> benachrichtigen(
    String methode, [
    Map<String, dynamic>? params,
  ]) => _client.notification(
    JsonRpcNotification(method: methode, params: params),
  );

  Future<void> schliessen() => _schliessen(_client, _transport);

  static Future<void> _schliessen(
    McpClient client,
    StreamableHttpClientTransport transport,
  ) async {
    try {
      await transport.terminateSession().timeout(const Duration(seconds: 1));
    } on Object {
      // Ohne Sitzung oder ohne Antwort bleibt es beim Schließen.
    }
    try {
      await client.close().timeout(const Duration(seconds: 1));
    } on Object {
      // Schon zu.
    }
  }
}

/// Der Text der Antwort [ergebnis]: der erste Textinhalt.
String antwortText(CallToolResult ergebnis) =>
    ergebnis.content.whereType<TextContent>().first.text;
