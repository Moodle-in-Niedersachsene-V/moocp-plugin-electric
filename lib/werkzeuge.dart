import 'package:mcp_dart/mcp_dart.dart' show JsonObject;

import 'core/mcp/lebenszyklus.dart';
import 'core/mcp/werkzeug.dart';
import 'elektro.dart';
import 'features/ausprobieren/mcp/ausprobier_werkzeuge.dart';
import 'features/engine/mcp/engine_werkzeuge.dart';
import 'features/logik/data/logik_aufgabenart.dart';
import 'features/logik/mcp/logik_werkzeuge.dart';
import 'features/stromlaufplan/data/plan_aufgabenart.dart';
import 'features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart';

/// Das ausgelieferte Plugin: hier führt sich zusammen, was die Funktionen unter
/// `lib/features/<name>/mcp/` mitbringen (Werkzeuge und was beim Ende von moocp
/// oder eines Instanzprofils zu schließen ist), dazu die Probe `elektro_info`,
/// die zu keiner Funktion gehört. Der MCP-Server in `lib/core/mcp/` kennt die
/// Funktionen nicht. Werkzeuge und Lebenszyklus gehören zu denselben
/// Funktionen, weil nur sie wissen, welche Fenster ihre Werkzeuge geöffnet
/// haben.
({List<Werkzeug> werkzeuge, Lebenszyklus lebenszyklus}) ausgeliefertesPlugin() {
  final logik = LogikWerkzeuge();
  final plan = StromlaufplanWerkzeuge();
  final ausprobieren = AusprobierWerkzeuge();
  final engine = EngineWerkzeuge([logikAufgabenart, planAufgabenart]);
  return (
    werkzeuge: [
      elektroInfo,
      ...logik.alle,
      ...plan.alle,
      ...ausprobieren.alle,
      ...engine.alle,
    ],
    lebenszyklus: MehrereLebenszyklen([logik, plan, ausprobieren]),
  );
}

/// Die Werkzeuge des ausgelieferten Plugins ([ausgeliefertesPlugin]).
List<Werkzeug> ausgelieferteWerkzeuge() => ausgeliefertesPlugin().werkzeuge;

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
