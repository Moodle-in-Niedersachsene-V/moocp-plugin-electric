import 'package:mcp_dart/mcp_dart.dart' show JsonObject;

import 'core/mcp/werkzeug.dart';
import 'elektro.dart';
import 'features/logik/mcp/logik_werkzeuge.dart';

/// Die Werkzeuge des ausgelieferten Plugins: hier führt sich zusammen, was die
/// Funktionen unter `lib/features/<name>/mcp/` mitbringen, und die Probe
/// `elektro_info`, die zu keiner Funktion gehört. Der MCP-Server in
/// `lib/core/mcp/` kennt die Funktionen nicht.
List<Werkzeug> ausgelieferteWerkzeuge() => [
  elektroInfo,
  ...LogikWerkzeuge().alle,
];

/// Die Probe, dass moocp das Plugin erreicht: nennt Namen und Version.
final elektroInfo = Werkzeug(
  name: '${pluginKurzname}_info',
  titel: 'Plugin-Information',
  beschreibung:
      'Nennt Name und Version des Plugins moocp-plugin-electric; '
      'zeigt, dass das Plugin läuft und antwortet.',
  wirkung: Wirkung.lesend,
  eingabe: const JsonObject(),
  aufruf: (aufruf) async => const Antwort.text('$pluginName $pluginVersion'),
);
