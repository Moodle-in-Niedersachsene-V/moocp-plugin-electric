import 'dart:convert';

import '../../../core/stack/stack_text.dart';
import '../../logik/domain/zeitablauf.dart';
import '../domain/stromlaufplan.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_stack_quellen.dart';
import 'plan_stack_vorlagen.dart';

/// Höhe der Rahmen in Pixel: der Editor füllt sie ganz aus (Option fuellen).
const planHoeheEditor = 760;
const planHoeheMuster = 520;

/// Kennung der Frage in Moodle aus dem Titel.
String planIdnummerZu(String titel) => 'plan-${idnummerStammZu(titel)}';

// Was Lernende kennen: nur benannte Felder, nie ein unbekanntes. Die Aufgabe
// kennt `weitere` Felder (alles, was eine neuere Fassung oder die KI dazugibt);
// sie gehören nicht in den Browser.

Map<String, Object?> _betriebsmittel(Betriebsmittel b) => {
  'kennzeichen': b.kennzeichen,
  'art': b.art,
  if (b.auchZulaessig.isNotEmpty) 'auch_zulaessig': b.auchZulaessig,
  'text': ?b.text,
  'zeit': ?b.zeit,
  // `anlaufschutz` ist eine Entscheidung der Lehrkraft für die Prüfung der
  // Aufgabe und gehört nicht in den Browser.
};

Map<String, Object?> _anforderung(PlanAnforderung x, {required bool mitText}) =>
    {
      'id': x.id,
      'art': x.art,
      'ausdruck': ?x.ausdruck,
      'regel': ?x.regel,
      'punkte': x.punkte,
      'kategorie': ?x.kategorie,
      if (x.setztVoraus.isNotEmpty) 'setzt_voraus': x.setztVoraus,
      if (mitText) 'text': ?x.text,
      // Den Ablauf rechnet der Editor selbst nach, wie die Ausdrücke.
      if (x.art == artZeitablauf)
        for (final e in x.weitere.entries)
          if (zeitablaufFelder.contains(e.key)) e.key: e.value,
    };

Map<String, Object?> _beschriftung(Beschriftung b) => {
  'kennzeichen': b.kennzeichen,
  'anschluesse': b.anschluesse,
  'strompfade': b.strompfade,
};

Map<String, Object?> _anzeige(PlanAnzeige a) => {
  'feedback': ?a.feedback,
  'musterloesung': ?a.musterloesung,
  'export': ?a.export,
  'zwischenablage': ?a.zwischenablage,
  'vollbild': ?a.vollbild,
};

// Die Einträge eines Plans gehören dem Editor und gehen ganz hinein; fremde
// Felder auf der Ebene des Plans nicht.
Map<String, Object?> _plan(Stromlaufplan p) {
  final j = p.alsJson();
  return {
    'bauteile': j['bauteile'],
    'leitungen': j['leitungen'],
    if (j.containsKey('strompfade')) 'strompfade': j['strompfade'],
  };
}

/// Die Aufgabe, wie der Editor im Fragetext sie bekommt: eine Positivliste
/// dessen, was er braucht. Der Editor bewertet in STACK selbst, deshalb stehen
/// die Anforderungen immer darin (Lernende können sie im Quelltext lesen; die
/// Entscheidung steht im ADR 0008), ihre Texte aber nur mit Feedback. Die
/// Musterlösung gibt es nur mit freigegebener Musterlösung; Gegenproben und
/// alle Felder, die diese Fassung nicht kennt, nie. Der Fragetext erreicht den
/// Browser der Lernenden.
Map<String, Object?> planEditorAufgabe(Stromlaufplanaufgabe a) => {
  'titel': ?a.titel,
  'aufgabentext': ?a.aufgabentext,
  'betriebsmittel': [for (final b in a.betriebsmittel) _betriebsmittel(b)],
  'beschriftung': _beschriftung(a.beschriftung),
  'vorgabe_gesperrt': a.vorgabeGesperrt,
  if (a.zeitbausteine) 'zeitbausteine': true,
  'anforderungen': [
    for (final x in a.anforderungen)
      _anforderung(x, mitText: a.anzeige.feedback == true),
  ],
  'anzeige': _anzeige(a.anzeige),
  if (a.ausgangsstellung case final vorgabe?)
    'ausgangsstellung': _plan(vorgabe),
  if (a.anzeige.musterloesung == true)
    if (a.musterloesung case final muster?) 'musterloesung': _plan(muster),
};

/// JavaScript für den Block im Fragetext: Kerne, Bewertung (der Editor bewertet
/// damit und schreibt Fingerabdruck, Plan und Auswertung in die Antwortfelder),
/// Hilfe und Editor mit der Aufgabe von [planEditorAufgabe]. [kennung] und
/// [schluessel] sind die Zahlen der Frage, mit denen der Editor die Auswertung
/// kennzeichnet (siehe `logo-abnahme.mac`). Bei einer Aufgabe mit LOGO! kommen
/// ihr Kern und der Editor für ihr Programm dazu. Alles steckt in einer Funktion. Die
/// Texte der Aufgabe stehen mit [jsonFuerCode] im Code, damit kein Text der
/// Lehrkraft die Prüfung des Codes auslöst.
String planEditorCode(
  PlanStackQuellen quellen,
  Stromlaufplanaufgabe aufgabe, {
  required int kennung,
  required int schluessel,
}) {
  final logo = aufgabe.enthaeltLogo;
  final zeit = logo && aufgabe.zeitbausteine;
  final ablauf = aufgabe.enthaeltZeitablauf;
  final teile = [
    quellen.kernGemeinsam,
    if (zeit || ablauf) quellen.kalender,
    if (ablauf) quellen.zeitablauf,
    quellen.sim,
    if (logo) zeit ? quellen.logoZeitKern : quellen.logoKern,
    quellen.pruef,
    zeit || ablauf ? quellen.editorOhneKalender : quellen.editor,
    if (logo) quellen.logoEditor,
    if (zeit) quellen.logoZeitEditor,
  ].map(ohneKommentareUndEinzug);
  final start = einsetzen(editorStart, {
    'CSS': jsonEncode(ohneKommentareUndEinzug(quellen.css(mitLogo: logo))),
    'AUFGABE': jsonFuerCode(planEditorAufgabe(aufgabe)),
    'DIAGNOSE': 'false',
    'KENNUNG': '$kennung',
    'SCHLUESSEL': '$schluessel',
    'STARTFEHLER': startFehler,
  });
  return fuerStack(
    "(function () {\n  'use strict';\n${[...teile, ohneKommentareUndEinzug(start)].join('\n;\n')}\n})();",
  );
}

/// JavaScript für den zweiten Block im allgemeinen Feedback: nur Simulation und
/// Editor, die Musterlösung als eigene Lösung im Lesemodus. Ohne Bewertung und
/// Hilfe (nichts davon ist im Lesemodus erreichbar, auch nicht die Hilfe zu den
/// Bausteinen, die der Editor der Logikaufgabe nur beim Rechtsklick während des
/// Bearbeitens anbietet), ohne gebundene Eingaben.
/// Bei einer Aufgabe mit LOGO! kommen ihr Kern (er braucht die gemeinsamen
/// Kerne) und der Editor für ihr Programm dazu.
/// Wirft [StackFrageFehler], wenn die Aufgabe keine Musterlösung hat.
String planMusterCode(PlanStackQuellen quellen, Stromlaufplanaufgabe aufgabe) {
  final muster = aufgabe.musterloesung;
  if (muster == null) {
    throw const StackFrageFehler('Die Aufgabe hat keine Musterlösung.');
  }
  final logo = aufgabe.enthaeltLogo;
  final zeit = logo && aufgabe.zeitbausteine;
  final teile = [
    if (logo) quellen.kernGemeinsam,
    if (zeit) quellen.kalender,
    quellen.sim,
    if (logo) zeit ? quellen.logoZeitKern : quellen.logoKern,
    zeit ? quellen.editorOhneKalender : quellen.editor,
    if (logo) quellen.logoEditorLesen,
    if (zeit) quellen.logoZeitEditor,
  ].map(ohneKommentareUndEinzug);
  final klein = {
    'titel': ?aufgabe.titel,
    'betriebsmittel': [
      for (final b in aufgabe.betriebsmittel) _betriebsmittel(b),
    ],
    'beschriftung': _beschriftung(aufgabe.beschriftung),
    if (aufgabe.zeitbausteine) 'zeitbausteine': true,
    'anzeige': {'feedback': false, 'musterloesung': false, 'export': false},
  };
  final start = einsetzen(musterStart, {
    'CSS': jsonEncode(ohneKommentareUndEinzug(quellen.css(mitLogo: logo))),
    'AUFGABE': jsonFuerCode(klein),
    'MUSTER': jsonFuerCode(_plan(muster)),
    'STARTFEHLER': startFehler,
  });
  return fuerStack(
    "(function () {\n  'use strict';\n${[...teile, ohneKommentareUndEinzug(start)].join('\n;\n')}\n})();",
  );
}
