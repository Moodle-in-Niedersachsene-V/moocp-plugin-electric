import 'dart:convert';

import '../../../core/stack/stack_text.dart';
import '../domain/logikaufgabe.dart';
import 'stack_quellen.dart';
import 'stack_vorlagen.dart';

export '../../../core/stack/stack_text.dart'
    show
        StackFrageFehler,
        dateinameZu,
        dateinamenStammZu,
        fuerStack,
        ohneKommentareUndEinzug,
        pruefeCode;

/// Höhe der Rahmen in Pixel: der Editor füllt sie ganz aus (Option fuellen).
const hoeheEditor = 760;
const hoeheMuster = 520;

/// Kennung der Frage in Moodle aus dem Titel.
String idnummerZu(String titel) => 'logo-${idnummerStammZu(titel)}';

List<Map<String, Object?>> _ausgaenge(Logikaufgabe a) => [
  // Was die Lernenden kennen; `anlaufschutz` ist eine Entscheidung der
  // Lehrkraft für die Prüfung der Aufgabe und gehört nicht in den Browser.
  for (final g in a.ausgaenge) {'id': g.id, 'name': ?g.name, 'text': ?g.text},
];

/// Die Aufgabe, wie der Editor im Fragetext sie bekommt: eine Positivliste
/// dessen, was er braucht. Der Editor bewertet in STACK selbst, deshalb stehen
/// die Anforderungen immer darin (Lernende können sie im Quelltext lesen; die
/// Entscheidung steht im ADR 0008), ihre Texte aber nur mit Feedback. Die
/// Musterlösung gibt es nur mit freigegebener Musterlösung; Gegenproben und
/// andere Felder für Lehrkräfte nie. Der Fragetext erreicht den Browser der
/// Lernenden.
Map<String, Object?> editorAufgabe(Logikaufgabe a) => {
  'titel': ?a.titel,
  'aufgabentext': ?a.aufgabentext,
  'eingaenge': [for (final e in a.eingaenge) e.alsJson()],
  'ausgaenge': _ausgaenge(a),
  if (a.zeitbausteine) 'zeitbausteine': true,
  'anforderungen': [
    for (final x in a.anforderungen)
      a.anzeige.feedback == true ? x.alsJson() : (x.alsJson()..remove('text')),
  ],
  'anzeige': a.anzeige.alsJson(),
  if (a.vorgabeGesperrt) 'vorgabe_gesperrt': true,
  'ausgangsstellung': ?a.ausgangsstellung?.alsJson(),
  if (a.anzeige.musterloesung == true)
    'musterloesung': ?a.musterloesung?.alsJson(),
};

/// JavaScript für den Block im Fragetext: Simulation, Prüfkern (der Editor
/// bewertet damit und schreibt die Auswertung ins Antwortfeld), Hilfe und
/// Editor mit der Aufgabe von [editorAufgabe]. [kennung] und [schluessel] sind
/// die Zahlen der Frage, mit denen der Editor die Auswertung kennzeichnet
/// (siehe `logo-abnahme.mac`).
///
/// Alles steckt in der Funktion `logoHaupt`. Ihr Text
/// (`Function.prototype.toString`) ist die Quelle der heruntergeladenen
/// HTML-Seite: Sie enthält denselben Code und startet ihn ohne `stack_js` im
/// eigenständigen Betrieb.
String editorCode(
  StackQuellen quellen,
  Logikaufgabe aufgabe, {
  required int kennung,
  required int schluessel,
}) {
  final q = quellen.fuer(aufgabe);
  final teile = [
    q.logoSim,
    q.logoPruef,
    q.hilfe,
    q.editor,
  ].map(ohneKommentareUndEinzug);
  final start = einsetzen(editorStart, {
    'CSS': jsonEncode(ohneKommentareUndEinzug(q.editorCss)),
    'AUFGABE': jsonEncode(editorAufgabe(aufgabe)),
    'DIAGNOSE': 'false',
    'DATEINAME': jsonEncode(dateinameZu(aufgabe.titel)),
    'KENNUNG': '$kennung',
    'SCHLUESSEL': '$schluessel',
    'STARTFEHLER': startFehler,
  });
  const kopf = "(function logoHaupt() {\n  'use strict';\n";
  return fuerStack(
    '$kopf${[...teile, ohneKommentareUndEinzug(start)].join('\n;\n')}\n})();',
  );
}

/// JavaScript für den zweiten Block im allgemeinen Feedback: nur Simulation
/// und Editor, die Musterlösung als eigene Lösung im Lesemodus. Ohne Prüfkern
/// und Hilfe (nichts davon ist im Lesemodus erreichbar), ohne gebundene
/// Eingaben. Wirft [StackFrageFehler], wenn die Aufgabe keine Musterlösung hat.
String musterCode(StackQuellen quellen, Logikaufgabe aufgabe) {
  final muster = aufgabe.musterloesung;
  if (muster == null) {
    throw const StackFrageFehler('Die Aufgabe hat keine Musterlösung.');
  }
  final q = quellen.fuer(aufgabe);
  final teile = [q.logoSim, q.editor].map(ohneKommentareUndEinzug);
  final klein = {
    'titel': ?aufgabe.titel,
    'eingaenge': [for (final e in aufgabe.eingaenge) e.alsJson()],
    'ausgaenge': _ausgaenge(aufgabe),
    if (aufgabe.zeitbausteine) 'zeitbausteine': true,
    'anzeige': {'feedback': false, 'musterloesung': false, 'export': false},
  };
  final start = einsetzen(musterStart, {
    'CSS': jsonEncode(ohneKommentareUndEinzug(q.editorCss)),
    'AUFGABE': jsonEncode(klein),
    'MUSTER': jsonEncode(muster.alsJson()),
    'STARTFEHLER': startFehler,
  });
  return fuerStack(
    "(function () {\n  'use strict';\n${[...teile, ohneKommentareUndEinzug(start)].join('\n;\n')}\n})();",
  );
}
