import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/web/gemeinsame_quellen.dart';
import '../../../core/web/web_ordner.dart';
import '../../logik/data/stack_quellen.dart'
    show kalenderDatei, logikZeitEditorDateien, zeitPruefDateien;
import '../domain/plan_pruefkern.dart';

/// Der gemeinsame Kern mit der Erkundung der Zustände unter `web/`; nur der
/// Stromlaufplan braucht ihn.
const erkundungDatei = 'gemeinsam/kern/erkundung.js';

/// Die Bibliothek der Bauteile, die Simulation und die Bewertung des
/// Stromlaufplans unter `web/`.
const planBibliothekDatei = 'stromlaufplan/kern/plan-bibliothek.js';
const planSimDatei = 'stromlaufplan/kern/plan-sim.js';
const planPruefDatei = 'stromlaufplan/kern/plan-pruef.js';

/// Der Kern der LOGO! 230RCE: die Simulation der Logikaufgabe (braucht
/// `ausdruck.js`) und ihr Bauteil im Stromlaufplan (braucht Bibliothek und
/// Simulation des Plans). Der Prüfkern lädt ihn immer; Frage und Element tragen
/// ihn nur bei einer Aufgabe mit LOGO!
/// (`Stromlaufplanaufgabe.enthaeltLogo`).
const planLogoKernDateien = <String>[
  'logik/kern/logo-sim.js',
  'stromlaufplan/kern/plan-logo.js',
];

/// Der Zeitkern der LOGO!, den nur eine Aufgabe mit Zeitbausteinen trägt. Er
/// gehört vor `plan-logo.js`, das die Zeitbausteine sonst nicht kennt, und
/// `logo-zeit.js` zwischen `logo-sim.js` und dieses.
const planZeitKernDateien = <String>[kalenderDatei, planLogoZeitDatei];
const planLogoZeitDatei = 'logik/kern/logo-zeit.js';

/// [planLogoKernDateien] mit dem Zeitbaustein-Kern dazwischen; der Kalender
/// steht vor ihnen.
final planLogoZeitKernDateien = <String>[
  planLogoKernDateien.first,
  planLogoZeitDatei,
  ...planLogoKernDateien.skip(1),
];

/// Was die Bewertung eines `zeitablauf` rechnet, nach [kalenderDatei] und vor
/// `plan-pruef.js`.
final planZeitablaufDatei = zeitPruefDateien.singleWhere(
  (d) => d.endsWith('/zeitablauf.js'),
);

/// Die Editor-Dateien der Zeitbausteine, nach [planLogoEditorDateien]: nur für
/// eine Aufgabe mit LOGO! und Zeitbausteinen.
final planLogoZeitEditorDateien = <String>[
  for (final datei in logikZeitEditorDateien) 'logik/editor/$datei',
];

/// Die Hilfetexte zu den Bausteinen der Logikaufgabe. Ihr Editor zeigt sie nur
/// beim Bearbeiten.
const logikHilfeDatei = 'logik/editor/hilfe.js';

/// Was der Plan-Editor nur für die LOGO! braucht, nach [planEditorDateien]: das
/// Feld mit der Zuordnungsliste, das Programm und seine Anzeige in der
/// Simulation, dazu der Editor der Logikaufgabe samt Hilfetexten, in dem das
/// Programm erscheint. `editor.js` kommt ohne sie aus. Sie brauchen
/// [planLogoKernDateien] und die gemeinsamen Editor-Dateien. Frage und Element tragen ihn nur bei einer Aufgabe mit LOGO!.
const planLogoEditorDateien = <String>[
  'stromlaufplan/editor/andockfeld.js',
  'stromlaufplan/editor/zuordnung.js',
  'stromlaufplan/editor/programm.js',
  'stromlaufplan/editor/programm-anzeige.js',
  logikHilfeDatei,
  'logik/editor/editor.js',
];

/// Die Stile zu [planLogoEditorDateien]; sie gelten nach [planEditorStile].
const planLogoStile = <String>['logik/editor/editor.css'];

/// Die Dateien des Modells des Editors (ohne Oberfläche), die der Prüfkern in
/// Dart zusätzlich lädt: Ob die Musterlösung die gesperrte Vorgabe enthält,
/// entscheidet dieselbe Rechnung wie die Sperre im Editor
/// (`PlanModell.vorgabeUnterschiede`). Die Frage und das Element tragen sie
/// ohnehin mit dem Editor.
const planModellDateien = <String>[
  'gemeinsam/editor/grund.js',
  'gemeinsam/editor/dom.js',
  'gemeinsam/editor/verlauf.js',
  'stromlaufplan/editor/leitungen.js',
  'stromlaufplan/editor/beschriftung.js',
  'stromlaufplan/editor/symbole.js',
  'stromlaufplan/editor/modell.js',
];

/// Findet den Ordner `web/` neben dem Programm und erkennt ihn am Prüfkern des
/// Stromlaufplans. Wirft [PlanPruefkernFehler], wenn es keinen gibt.
Future<Directory> findePlanWebOrdner() async {
  try {
    return await findeWebOrdner(kennDatei: planSimDatei);
  } on WebOrdnerFehler catch (e) {
    throw PlanPruefkernFehler(e.meldung);
  }
}

/// Die JavaScript-Quellen des Prüfkerns des Stromlaufplans in der Reihenfolge,
/// in der sie geladen werden: erst die gemeinsamen Kerne (`web/gemeinsam/kern/`),
/// dann die des Stromlaufplans (`web/stromlaufplan/kern/`).
class PlanQuellen {
  /// Die Kerne, die jede Aufgabe braucht, Pfade unter `web/` in
  /// Ladereihenfolge (die der LOGO! nur eine Aufgabe mit LOGO!); was eine
  /// Aufgabe mit Zeit zusätzlich trägt, siehe [planZeitKernDateien].
  static final dateien = [
    for (final datei in gemeinsameKernDateien) p.normalize(datei),
    p.normalize(erkundungDatei),
    p.normalize(planBibliothekDatei),
    p.normalize(planSimDatei),
    for (final datei in planLogoKernDateien) p.normalize(datei),
    p.normalize(planPruefDatei),
  ];

  /// [dateien] samt den Zeitkernen: Was der Prüfkern im Plugin lädt und
  /// `erstellen.html` nennt, weil beide jede Aufgabe bekommen können.
  static final alleDateien = [
    for (final datei in gemeinsameKernDateien) p.normalize(datei),
    p.normalize(erkundungDatei),
    p.normalize(kalenderDatei),
    p.normalize(planZeitablaufDatei),
    p.normalize(planBibliothekDatei),
    p.normalize(planSimDatei),
    for (final datei in planLogoZeitKernDateien) p.normalize(datei),
    p.normalize(planPruefDatei),
  ];

  /// Der Text der Dateien aus [alleDateien], in derselben Reihenfolge.
  final List<String> kern;

  /// Der Text der Dateien aus [planModellDateien], in derselben Reihenfolge.
  final List<String> modell;

  const PlanQuellen(this.kern, this.modell);

  /// Liest die Quellen aus dem Ordner [webOrdner]; ohne Angabe wird der Ordner
  /// neben dem Programm gesucht. Wirft [PlanPruefkernFehler], wenn der Ordner
  /// oder eine Datei fehlt.
  static Future<PlanQuellen> ausWebOrdner([Directory? webOrdner]) async {
    final web = webOrdner ?? await findePlanWebOrdner();
    return PlanQuellen(
      [for (final datei in alleDateien) _lesen(p.join(web.path, datei))],
      [
        for (final datei in planModellDateien)
          _lesen(p.join(web.path, p.normalize(datei))),
      ],
    );
  }

  static String _lesen(String pfad) {
    try {
      return File(pfad).readAsStringSync();
    } on FileSystemException catch (e) {
      throw PlanPruefkernFehler(
        'Die Datei des Prüfkerns lässt sich nicht lesen: $pfad (${e.message}).',
      );
    }
  }
}

/// Die Dateien des Plan-Editors unter `web/` in Ladereihenfolge, wie
/// `stromlaufplan/editor/erstellen.html` sie nach den Kernen nennt (dahinter
/// [planLogoEditorDateien]; ohne die Seite `erstellseite.js`, die nur dort
/// spricht): erst die gemeinsamen Editor-Dateien, dann die des Stromlaufplans,
/// zuletzt `editor.js`.
/// Die STACK-Frage trägt sie alle; ein Test hält die Liste und die Seite
/// zusammen.
const planEditorDateien = <String>[
  ...gemeinsameEditorDateien,
  ...zeitEditorDateien,
  'stromlaufplan/editor/leitungen.js',
  'stromlaufplan/editor/beschriftung.js',
  'stromlaufplan/editor/symbole.js',
  'stromlaufplan/editor/modell.js',
  'stromlaufplan/editor/einrasten.js',
  'stromlaufplan/editor/entwurf.js',
  'stromlaufplan/editor/sim-steuerung.js',
  'stromlaufplan/editor/sim-anzeige.js',
  'stromlaufplan/editor/rueckmeldung.js',
  'stromlaufplan/editor/pruefung.js',
  'stromlaufplan/editor/debug-abschnitte.js',
  'stromlaufplan/editor/zeiger.js',
  'stromlaufplan/editor/palette.js',
  'stromlaufplan/editor/eigenschaften.js',
  'stromlaufplan/editor/strompfade.js',
  'stromlaufplan/editor/sim-modus.js',
  'stromlaufplan/editor/rueckmeldung-ansicht.js',
  'stromlaufplan/editor/datei.js',
  'stromlaufplan/editor/editor.js',
];

/// Was nur die Seite des Erstellmodus zusätzlich lädt, nach [planEditorDateien]
/// und vor [planLogoEditorDateien]: die Hilfe, der Kopf der Aufgabe und der
/// Entwurf der Lehrkraft, dazu ihr Stil nach [planEditorStile]. Frage, Element und
/// Papierfassung betten es nicht ein.
const planErstellDateien = <String>[
  'stromlaufplan/editor/hilfe.js',
  'stromlaufplan/editor/aufgabenkopf.js',
  'stromlaufplan/editor/erstellen.js',
];
const planErstellStil = 'stromlaufplan/editor/erstellen.css';

/// Die Stile des Plan-Editors unter `web/` in Reihenfolge: die gemeinsamen, dann
/// `plan.css`.
const planEditorStile = <String>[
  ...gemeinsameEditorStile,
  uhrStil,
  'stromlaufplan/editor/plan.css',
];
