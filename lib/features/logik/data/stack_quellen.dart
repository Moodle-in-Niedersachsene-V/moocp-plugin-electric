import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/web/gemeinsame_quellen.dart';
import '../domain/pruefkern.dart';
import 'web_ordner.dart';

/// Die JavaScript-, CSS- und Maxima-Quellen, aus denen eine STACK-Frage ihre
/// Blöcke baut. Sie sind austauschbar, damit sich eine Frage auch mit anderen
/// Fassungen erzeugen lässt (etwa in Tests).
class StackQuellen {
  /// `ausdruck.js` aus `web/gemeinsam/kern/` und danach `logo-sim.js`, so wie
  /// beide hintereinander geladen werden.
  final String logoSim;

  /// `auswertung.js` aus `web/gemeinsam/kern/` und danach `logo-pruef.js`.
  final String logoPruef;
  final String hilfe;

  /// Die gemeinsamen Editor-Dateien ([gemeinsameEditorDateien]) und danach
  /// `editor.js`, so wie sie hintereinander geladen werden.
  final String editor;

  /// Die gemeinsamen Stile ([gemeinsameEditorStile]) und danach `editor.css`.
  final String editorCss;

  /// `logo-kern.mac` unverändert. Der Maxima-Kern ist nicht im Bewertungsweg der
  /// Frage (die Frage prüft nur die Auswertung des Editors, [abnahmeMac]); er
  /// bleibt als gleichwertige zweite Umsetzung und für Tests.
  final String kernMac;

  /// `logo-abnahme.mac` unverändert; [abnahmeMaxima] macht daraus den Text der Frage.
  final String abnahmeMac;

  const StackQuellen({
    required this.logoSim,
    required this.logoPruef,
    required this.hilfe,
    required this.editor,
    required this.editorCss,
    required this.kernMac,
    required this.abnahmeMac,
  });

  /// Liest die Quellen aus `web/logik/` im Ordner [webOrdner]; ohne Angabe
  /// wird der Ordner neben dem Programm gesucht ([findeWebOrdner]). Wirft
  /// [PruefkernFehler], wenn eine Datei fehlt.
  static Future<StackQuellen> ausWebOrdner([Directory? webOrdner]) async {
    final web = (webOrdner ?? await findeWebOrdner()).path;
    final logik = p.join(web, 'logik');
    String liesAus(String ordner, String unter) {
      final datei = File(p.join(ordner, unter));
      try {
        // Zeilenenden vereinheitlichen: Die Frage soll nicht davon abhängen,
        // wie Git die Dateien ausgecheckt hat.
        return datei.readAsStringSync().replaceAll('\r\n', '\n');
      } on FileSystemException catch (e) {
        throw PruefkernFehler('${datei.path} lässt sich nicht lesen: $e');
      }
    }

    String lies(String unter) => liesAus(logik, unter);

    final gemeinsam = [
      for (final datei in gemeinsameEditorDateien) liesAus(web, datei),
    ];
    final gemeinsamCss = [
      for (final datei in gemeinsameEditorStile) liesAus(web, datei),
    ];

    return StackQuellen(
      logoSim: [
        liesAus(web, 'gemeinsam/kern/ausdruck.js'),
        lies('kern/logo-sim.js'),
      ].join('\n'),
      logoPruef: [
        liesAus(web, 'gemeinsam/kern/auswertung.js'),
        lies('kern/logo-pruef.js'),
      ].join('\n'),
      hilfe: lies('editor/hilfe.js'),
      editor: [...gemeinsam, lies('editor/editor.js')].join('\n'),
      editorCss: [...gemeinsamCss, lies('editor/editor.css')].join('\n'),
      kernMac: lies('kern/logo-kern.mac'),
      abnahmeMac: lies('kern/logo-abnahme.mac'),
    );
  }

  /// Die Abnahme ohne Kommentare und Leerzeilen, so wie sie in die
  /// Fragenvariablen kommt.
  String get abnahmeMaxima => abnahmeMac
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
      .split(RegExp(r'\r?\n'))
      .map((z) => z.trimRight())
      .where((z) => z.trim().isNotEmpty)
      .join('\n');
}
