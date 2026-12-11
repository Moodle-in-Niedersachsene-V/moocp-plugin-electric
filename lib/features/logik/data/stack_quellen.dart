import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/pruefkern.dart';
import 'web_ordner.dart';

/// Die JavaScript-, CSS- und Maxima-Quellen, aus denen eine STACK-Frage ihre
/// Blöcke baut. Sie sind austauschbar, damit sich eine Frage auch mit anderen
/// Fassungen erzeugen lässt (etwa in Tests).
class StackQuellen {
  final String logoSim;
  final String logoPruef;
  final String hilfe;
  final String editor;
  final String editorCss;

  /// `logo-kern.mac` unverändert; [kernMaxima] macht daraus den Text der Frage.
  final String kernMac;

  const StackQuellen({
    required this.logoSim,
    required this.logoPruef,
    required this.hilfe,
    required this.editor,
    required this.editorCss,
    required this.kernMac,
  });

  /// Liest die Quellen aus `web/logik/` im Ordner [webOrdner]; ohne Angabe
  /// wird der Ordner neben dem Programm gesucht ([findeWebOrdner]). Wirft
  /// [PruefkernFehler], wenn eine Datei fehlt.
  static Future<StackQuellen> ausWebOrdner([Directory? webOrdner]) async {
    final logik = p.join((webOrdner ?? await findeWebOrdner()).path, 'logik');
    String lies(String unter) {
      final datei = File(p.join(logik, unter));
      try {
        // Zeilenenden vereinheitlichen: Die Frage soll nicht davon abhängen,
        // wie Git die Dateien ausgecheckt hat.
        return datei.readAsStringSync().replaceAll('\r\n', '\n');
      } on FileSystemException catch (e) {
        throw PruefkernFehler('${datei.path} lässt sich nicht lesen: $e');
      }
    }

    return StackQuellen(
      logoSim: lies('kern/logo-sim.js'),
      logoPruef: lies('kern/logo-pruef.js'),
      hilfe: lies('editor/hilfe.js'),
      editor: lies('editor/editor.js'),
      editorCss: lies('editor/editor.css'),
      kernMac: lies('kern/logo-kern.mac'),
    );
  }

  /// Maxima-Kern ohne Kommentare und Leerzeilen, so wie er in die
  /// Fragenvariablen kommt.
  String get kernMaxima => kernMac
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
      .split(RegExp(r'\r?\n'))
      .map((z) => z.trimRight())
      .where((z) => z.trim().isNotEmpty)
      .join('\n');
}
