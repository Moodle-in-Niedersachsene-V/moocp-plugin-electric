import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/stack/abnahme_maxima.dart';
import '../../../core/web/gemeinsame_quellen.dart';
import '../../logik/data/stack_quellen.dart' show kalenderDatei;
import '../domain/plan_pruefkern.dart';
import 'plan_quellen.dart';

/// Die JavaScript-, CSS- und Maxima-Quellen, aus denen die STACK-Frage einer
/// Stromlaufplanaufgabe ihre Blöcke baut. Wie bei der Logikaufgabe austauschbar,
/// damit sich eine Frage auch mit anderen Fassungen erzeugen lässt (etwa in
/// Tests).
class PlanStackQuellen {
  /// `ausdruck.js`, `auswertung.js` und `erkundung.js` aus `web/gemeinsam/kern/`,
  /// so wie sie vor dem Kern des Stromlaufplans geladen werden.
  final String kernGemeinsam;

  /// `plan-bibliothek.js` und `plan-sim.js`: was die Simulation im Editor
  /// braucht, auch im Lesemodus der Musterlösung.
  final String sim;

  /// `logo-sim.js` und `plan-logo.js` ([planLogoKernDateien]), nach [sim]. Wie
  /// [logoEditor] und [logoCss] nur für eine Aufgabe mit LOGO!.
  final String logoKern;

  /// `plan-pruef.js`: die Bewertung, die der Editor in der Frage rechnet.
  final String pruef;

  /// Was nur eine Aufgabe mit Zeit zusätzlich trägt: der Kalender (vor den
  /// beiden folgenden), `zeitablauf.js` für die Bewertung solcher Abläufe und
  /// für eine LOGO! mit Zeitbausteinen ihr Kern (statt [logoKern]) und die
  /// Editor-Dateien dazu (nach [logoEditor]).
  final String kalender;
  final String zeitablauf;
  final String logoZeitKern;
  final String logoZeitEditor;

  /// [editor] und [editorMitAbgabe] ohne den Kalender, für Aufgaben, die ihn
  /// schon bei den Kernen haben.
  final String editorOhneKalender;
  final String editorMitAbgabeOhneKalender;

  /// Die gemeinsamen Editor-Dateien und die des Plan-Editors bis `editor.js`
  /// ([planEditorDateien]).
  final String editor;

  /// Wie [editor], mit `abgabe.js` ([abgabeDatei]) nach den gemeinsamen
  /// Dateien: nur für das Element in der Aktivität Aufgabe.
  final String editorMitAbgabe;

  /// Der Stil zu [editorMitAbgabe] ([abgabeStil]), nach allen anderen.
  final String abgabeCss;

  /// Die gemeinsamen Stile und `plan.css` ([planEditorStile]).
  final String editorCss;

  /// Der Editor der Logikaufgabe ([planLogoEditorDateien]), nach [editor].
  final String logoEditor;

  /// Wie [logoEditor] ohne die Hilfetexte zu den Bausteinen
  /// ([logikHilfeDatei]): für die Musterlösung, die nur im Lesemodus läuft.
  final String logoEditorLesen;

  /// Die Stile des Editors der Logikaufgabe ([planLogoStile]).
  final String logoCss;

  /// `logo-abnahme.mac` unverändert; [abnahmeMaxima] macht daraus den Text der
  /// Frage. Die Abnahme prüft nur die Prüfsumme der Auswertung und gilt für
  /// beide Aufgabenarten (ADR 0019).
  final String abnahmeMac;

  const PlanStackQuellen({
    required this.kernGemeinsam,
    required this.sim,
    required this.pruef,
    required this.editor,
    required this.editorCss,
    required this.abnahmeMac,
    this.logoKern = '',
    this.logoEditor = '',
    this.logoEditorLesen = '',
    this.logoCss = '',
    this.editorMitAbgabe = '',
    this.abgabeCss = '',
    this.kalender = '',
    this.zeitablauf = '',
    this.logoZeitKern = '',
    this.logoZeitEditor = '',
    this.editorOhneKalender = '',
    this.editorMitAbgabeOhneKalender = '',
  });

  /// Die Stile der Seite; mit [mitLogo] auch die des Editors für das Programm.
  String css({required bool mitLogo}) =>
      mitLogo ? '$editorCss\n$logoCss' : editorCss;

  /// Liest die Quellen aus dem Ordner [webOrdner]; ohne Angabe wird der Ordner
  /// neben dem Programm gesucht ([findePlanWebOrdner]). Wirft
  /// [PlanPruefkernFehler], wenn eine Datei fehlt.
  static Future<PlanStackQuellen> ausWebOrdner([Directory? webOrdner]) async {
    final web = (webOrdner ?? await findePlanWebOrdner()).path;
    String lies(String unter) {
      final datei = File(p.join(web, unter));
      try {
        // Zeilenenden vereinheitlichen: Die Frage soll nicht davon abhängen,
        // wie Git die Dateien ausgecheckt hat.
        return datei.readAsStringSync().replaceAll('\r\n', '\n');
      } on FileSystemException catch (e) {
        throw PlanPruefkernFehler('${datei.path} lässt sich nicht lesen: $e');
      }
    }

    String liesAlle(Iterable<String> dateien) => dateien.map(lies).join('\n');
    final abgabeEditorDateien = [
      ...gemeinsameEditorDateien,
      abgabeDatei,
      ...planEditorDateien.skip(gemeinsameEditorDateien.length),
    ];
    String ohneKalender(List<String> dateien) =>
        liesAlle(dateien.where((d) => d != kalenderDatei));

    return PlanStackQuellen(
      kernGemeinsam: liesAlle([...gemeinsameKernDateien, erkundungDatei]),
      sim: liesAlle([planBibliothekDatei, planSimDatei]),
      pruef: lies(planPruefDatei),
      editor: liesAlle(planEditorDateien),
      editorMitAbgabe: liesAlle(abgabeEditorDateien),
      editorOhneKalender: ohneKalender(planEditorDateien),
      editorMitAbgabeOhneKalender: ohneKalender(abgabeEditorDateien),
      kalender: lies(kalenderDatei),
      zeitablauf: lies(planZeitablaufDatei),
      logoZeitKern: liesAlle(planLogoZeitKernDateien),
      logoZeitEditor: liesAlle(planLogoZeitEditorDateien),
      abgabeCss: lies(abgabeStil),
      editorCss: liesAlle(planEditorStile),
      abnahmeMac: lies('logik/kern/logo-abnahme.mac'),
      logoKern: liesAlle(planLogoKernDateien),
      logoEditor: liesAlle(planLogoEditorDateien),
      logoEditorLesen: liesAlle(
        planLogoEditorDateien.where((d) => d != logikHilfeDatei),
      ),
      logoCss: liesAlle(planLogoStile),
    );
  }

  /// Die Abnahme ohne Kommentare und Leerzeilen, so wie sie in die
  /// Fragenvariablen kommt.
  String get abnahmeMaxima => abnahmeMaximaAus(abnahmeMac);
}
