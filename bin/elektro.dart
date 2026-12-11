import 'package:elektro/plugin_start.dart';
import 'package:elektro/werkzeuge.dart';

/// Der Einstieg des Plugins. Wie das Programm startet und endet, steht an
/// `startePlugin`.
Future<void> main(List<String> argumente) =>
    startePluginImProgramm(argumente, ausgelieferteWerkzeuge());
