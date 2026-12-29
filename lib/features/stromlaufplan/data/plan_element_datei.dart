import '../../../core/engine/engine_stand.dart';
import '../../../core/json/json_lesen.dart';
import '../../../core/moodle/aufgabentext.dart';
import '../../../core/moodle/element_datei.dart';
import '../../../core/moodle/element_rahmen.dart';
import '../../../core/stack/stack_text.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_druck_fassung.dart';
import 'plan_stack_quellen.dart';

export '../../../core/moodle/element_datei.dart'
    show ElementDatei, ElementFehler;
export '../../../core/moodle/element_regeln.dart' show elementFehler;

/// Kennung des Blocks mit der Stromlaufplanaufgabe in der Element-Datei.
const planElementBlock = 'elektro-stromlaufplanaufgabe';

/// Kennung des Behälters, in dem der Editor steht.
const _behaelterId = 'plan-editor';

/// Start des Editors in der Element-Datei: Die Aufgabe kommt aus dem JSON-Block
/// der Datei, damit sie nur einmal darin steht. Scheitert der Start, steht im
/// Rahmen eine Meldung statt einer leeren Fläche. „Öffnen …“ und „Speichern“
/// hängen im Editor beide an `anzeige.export`: Ohne den Schalter gibt es im
/// Element keinen Dateieintrag, nur die Zwischenablage. Mit `anzeige.export`
/// trägt der Rahmen `allow-downloads` (nur mit Codeausnahme), und „Speichern“
/// speichert den Stand als JSON. Die Option `vollbild` setzt nur, wer
/// `allowfullscreen` am Rahmen hat; der Editor zeigt den Knopf ohnehin nur, wo
/// der Browser Vollbild erlaubt. Mit [abgabe] startet ihn `abgabe.js`, das ihn
/// mit dem Abgabebaustein von moocp verbindet.
String _start({required bool vollbild, required bool abgabe}) =>
    '''

  var kasten = document.getElementById('$_behaelterId');
  try {
    var AUFGABE = JSON.parse(document.getElementById('$planElementBlock').textContent);
    window.${abgabe ? 'EditorTeile.abgabe.starte(window.PlanEditor, ' : 'PlanEditor.starte('}kasten, AUFGABE, { fuellen: true${vollbild ? ', vollbild: true' : ''} });
  } catch (fehler) {
    // Statt eines leeren Rahmens sagt das Element, was nicht geht; die Konsole bekommt die Ausnahme auch.
    if (window.console && window.console.error) window.console.error('Schaltungseditor:', fehler);
    kasten.textContent = '';
    kasten.style.cssText = 'height:auto;padding:12px;border:1px solid #C0392B;background:#FDECEA;color:#333;font:14px/1.4 sans-serif';
    var hinweis = document.createElement('p');
    hinweis.style.margin = '0 0 6px';
    hinweis.textContent = 'Der Schaltungseditor konnte nicht starten. Bitte gib deiner Lehrkraft Bescheid.';
    var technik = document.createElement('p');
    technik.style.cssText = 'margin:0;font:12px/1.35 Consolas,monospace;color:#555';
    technik.textContent = 'Technische Angabe: ' + (fehler && fehler.message ? fehler.message : String(fehler));
    kasten.appendChild(hinweis);
    kasten.appendChild(technik);
  }''';

/// Erzeugt aus einer Stromlaufplanaufgabe die Element-Datei: ein vollständiges
/// HTML-Dokument ohne eigenen CSP-Kopf (den setzt moocp) mit dem Editor im
/// Lösungsmodus, dem Prüfkern nur bei `anzeige.feedback`, dem Kern und Editor
/// der LOGO! nur bei einer Aufgabe mit LOGO! und der Aufgabe als
/// JSON-Block (ADR 0004): vollständig mit Musterlösung, Gegenproben und allem,
/// was die Lehrkraft entschieden hat, damit die Aufgabe am Einsatzort ohne
/// Verlust gelesen und geändert werden kann. Lernende können den Block lesen;
/// für Übungen ist das hingenommen. Dazu kommt die Papierfassung ([PlanDruckFassungErzeuger])
/// für den Druck der Seite.
class PlanElementErzeuger {
  final PlanStackQuellen _quellen;

  const PlanElementErzeuger(this._quellen);

  /// In der Papierfassung steht [aufgabentextHtml], ohne ihn das Feld
  /// `aufgabentext` in Absätzen. Mit [abgabe] ist das Element für die
  /// Beschreibung einer Aktivität Aufgabe: Lernende geben ihren Stand daraus ab
  /// und finden ihn wieder (ADR 0026). [engineStand] sind die Zahlen der Engine;
  /// ohne Angabe die einer Aufgabe ohne Vorgänger. [stamm] ist der Dateiname
  /// ohne Endung, ohne Angabe aus dem Titel. [jsonAusMoodle] ist das JSON eines
  /// vorhandenen Elements, aus dem [aufgabe] gelesen ist; es bleibt erhalten
  /// ([baueElement]).
  ///
  /// Wirft [FormatFehler], wenn die Aufgabe unvollständig ist, und
  /// [ElementFehler], wenn moocp die Datei abwiese (etwa wegen einer Adresse im
  /// Aufgabentext) oder [abgabe] nicht zu den Anzeige-Schaltern passt.
  ElementDatei erzeuge(
    Stromlaufplanaufgabe aufgabe, {
    String? aufgabentextHtml,
    bool abgabe = false,
    EngineStand? engineStand,
    String? stamm,
    Object? jsonAusMoodle,
  }) {
    final titel = aufgabe.titel;
    if (titel == null || titel.trim().isEmpty) {
      throw const FormatFehler('titel fehlt.');
    }
    if (aufgabe.anzeige.musterloesung == true &&
        aufgabe.musterloesung == null) {
      throw const FormatFehler(
        'anzeige.musterloesung ist true, aber musterloesung fehlt.',
      );
    }
    final mitPruefung = aufgabe.anzeige.feedback == true;
    // Die Prüfung und die LOGO! brauchen die gemeinsamen Kerne; die Simulation
    // läuft sonst ohne sie.
    final logo = aufgabe.enthaeltLogo;
    final zeit = logo && aufgabe.zeitbausteine;
    final ablauf = mitPruefung && aufgabe.enthaeltZeitablauf;
    final teile = [
      if (mitPruefung || logo) _quellen.kernGemeinsam,
      if (zeit || ablauf) _quellen.kalender,
      if (ablauf) _quellen.zeitablauf,
      _quellen.sim,
      if (logo) zeit ? _quellen.logoZeitKern : _quellen.logoKern,
      if (mitPruefung) _quellen.pruef,
      if (zeit || ablauf)
        abgabe
            ? _quellen.editorMitAbgabeOhneKalender
            : _quellen.editorOhneKalender
      else
        abgabe ? _quellen.editorMitAbgabe : _quellen.editor,
      if (logo) _quellen.logoEditor,
      if (zeit) _quellen.logoZeitEditor,
      _start(vollbild: aufgabe.anzeige.vollbild == true, abgabe: abgabe),
    ].map(ohneKommentareUndEinzug);
    final herunterladen = aufgabe.anzeige.export == true;
    final vollbild = aufgabe.anzeige.vollbild == true;
    final aufgabentext = aufgabe.aufgabentext;
    final drucktext =
        aufgabentextHtml ??
        (aufgabentext == null || aufgabentext.isEmpty
            ? null
            : aufgabentextAlsHtml(aufgabentext));
    return baueElement(
      titel: titel,
      behaelterId: _behaelterId,
      blockId: planElementBlock,
      blockJson: aufgabe.alsJson(),
      code: "(function () {\n  'use strict';\n${teile.join('\n;\n')}\n})();",
      css: ohneKommentareUndEinzug(
        [
          _quellen.css(mitLogo: logo),
          if (abgabe) _quellen.abgabeCss,
        ].join('\n'),
      ),
      papier: (stamm) =>
          PlanDruckFassungErzeuger(_quellen)
              .erzeuge(aufgabe, stamm, aufgabentextHtml: drucktext),
      herunterladen: herunterladen,
      vollbild: vollbild,
      abgabe: abgabe,
      engineStand: engineStand ?? neuerEngineStand(null),
      stamm: stamm,
      blockAusMoodle: jsonAusMoodle,
      textSicher: true,
    );
  }
}

/// Gewinnt die Aufgabe aus einer Element-Datei zurück, mit oder ohne den Kopf
/// von moocp, ohne Verlust (auch Gegenproben, `anlaufschutz` und unbekannte
/// Felder). Wirft [FormatFehler], wenn der Block fehlt oder kein gültiges JSON
/// enthält.
Stromlaufplanaufgabe aufgabeAusElement(String html) {
  final inhalt = jsonBlockInhalt(html, planElementBlock);
  if (inhalt == null) {
    throw const FormatFehler(
      'Die Datei enthält keinen Block „$planElementBlock“: Sie stammt nicht von '
      'diesem Plugin.',
    );
  }
  return Stromlaufplanaufgabe.ausJsonText(inhalt);
}
