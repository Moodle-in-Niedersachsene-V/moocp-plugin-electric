import '../../../core/engine/engine_stand.dart';
import '../../../core/moodle/aufgabentext.dart';
import '../../../core/moodle/element_datei.dart';
import '../../../core/moodle/element_rahmen.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import 'druck_fassung.dart';
import 'stack_bloecke.dart';
import 'stack_quellen.dart';

export '../../../core/moodle/element_datei.dart'
    show ElementDatei, ElementFehler;
export '../../../core/moodle/element_rahmen.dart' show hoeheElement, rahmenFuer;
export 'element_regeln.dart' show elementFehler;

/// Kennung des Blocks mit der Logikaufgabe in der Element-Datei.
const logikElementBlock = 'elektro-logikaufgabe';

/// Start des Editors in der Element-Datei: Die Aufgabe kommt aus dem JSON-Block
/// der Datei, damit sie nur einmal darin steht. „Öffnen …“ und „Speichern“
/// hängen im Editor beide an `anzeige.export`: Ohne den Schalter gibt es im
/// Element keinen Dateieintrag, nur die Zwischenablage. Mit `anzeige.export`
/// trägt der Rahmen `allow-downloads` (nur mit Codeausnahme), und „Speichern“
/// speichert den Stand als JSON (Vorgabe des Editors ohne `dateiErzeugen`;
/// „Öffnen …“ liest ihn wieder). Die Option `vollbild` setzt nur, wer
/// `allowfullscreen` am Rahmen hat; der Editor zeigt den Knopf ohnehin nur, wo
/// der Browser Vollbild erlaubt. Mit [abgabe] startet ihn `abgabe.js`, das ihn
/// mit dem Abgabebaustein von moocp verbindet.
String _start({required bool vollbild, required bool abgabe}) =>
    '''

  var AUFGABE = JSON.parse(document.getElementById('$logikElementBlock').textContent);
  window.${abgabe ? 'EditorTeile.abgabe.starte(window.LogoEditor, ' : 'LogoEditor.starte('}document.getElementById('logo-editor'), AUFGABE, { fuellen: true${vollbild ? ', vollbild: true' : ''} });''';

/// Erzeugt aus einer Logikaufgabe die Element-Datei (ADR 0004): ein
/// vollständiges HTML-Dokument ohne eigenen CSP-Kopf (den setzt moocp) mit
/// Editor im Schülermodus, dem Prüfkern nur bei `anzeige.feedback` und der
/// vollständigen Logikaufgabe als JSON-Block. Lernende können den Block lesen.
/// Dazu kommt die Papierfassung ([DruckFassung]) für den Druck der Seite.
class ElementErzeuger {
  final StackQuellen _quellen;

  const ElementErzeuger(this._quellen);

  /// In der Papierfassung steht [aufgabentextHtml], ohne ihn das Feld
  /// `aufgabentext` in Absätzen. Mit [abgabe] ist das Element für die
  /// Beschreibung einer Aktivität Aufgabe: Lernende geben ihren Stand daraus ab
  /// und finden ihn wieder (ADR 0026). [engineStand] sind die Zahlen der Engine;
  /// ohne Angabe die einer Aufgabe ohne Vorgänger. [stamm] ist der Dateiname
  /// ohne Endung, ohne Angabe aus dem Titel. [jsonAusMoodle] ist das JSON eines
  /// vorhandenen Elements, aus dem [aufgabe] gelesen ist; es bleibt erhalten
  /// ([baueElement]).
  ///
  /// Wirft [LogikFormatFehler], wenn die Aufgabe unvollständig ist, und
  /// [ElementFehler], wenn moocp die Datei abwiese (etwa wegen einer Adresse
  /// im Aufgabentext) oder [abgabe] nicht zu den Anzeige-Schaltern passt.
  ElementDatei erzeuge(
    Logikaufgabe aufgabe, {
    String? aufgabentextHtml,
    bool abgabe = false,
    EngineStand? engineStand,
    String? stamm,
    Object? jsonAusMoodle,
  }) {
    final titel = aufgabe.titel;
    if (titel == null || titel.trim().isEmpty) {
      throw const LogikFormatFehler('titel fehlt.');
    }
    if (aufgabe.anzeige.musterloesung == true &&
        aufgabe.musterloesung == null) {
      throw const LogikFormatFehler(
        'anzeige.musterloesung ist true, aber musterloesung fehlt.',
      );
    }
    final q = _quellen.fuer(aufgabe);
    final teile = [
      q.logoSim,
      if (aufgabe.anzeige.feedback == true) q.logoPruef,
      q.hilfe,
      abgabe ? q.editorMitAbgabe : q.editor,
    ].map(ohneKommentareUndEinzug);
    final herunterladen = aufgabe.anzeige.export == true;
    final vollbild = aufgabe.anzeige.vollbild == true;
    final start = ohneKommentareUndEinzug(
      _start(vollbild: vollbild, abgabe: abgabe),
    );
    final aufgabentext = aufgabe.aufgabentext;
    final drucktext =
        aufgabentextHtml ??
        (aufgabentext == null || aufgabentext.isEmpty
            ? null
            : aufgabentextAlsHtml(aufgabentext));
    return baueElement(
      titel: titel,
      behaelterId: 'logo-editor',
      blockId: logikElementBlock,
      blockJson: aufgabe.alsJson(),
      code:
          "(function () {\n  'use strict';\n${[...teile, start].join('\n;\n')}\n})();",
      css: ohneKommentareUndEinzug(
        [q.editorCss, if (abgabe) q.abgabeCss].join('\n'),
      ),
      papier: (stamm) =>
          DruckFassungErzeuger(_quellen)
              .erzeuge(aufgabe, stamm, aufgabentextHtml: drucktext),
      herunterladen: herunterladen,
      vollbild: vollbild,
      abgabe: abgabe,
      engineStand: engineStand ?? neuerEngineStand(null),
      stamm: stamm,
      blockAusMoodle: jsonAusMoodle,
    );
  }
}

/// Die Logikaufgabe als JSON für ein Skriptelement: jedes `<` als `\u003c`
/// (gültiges JSON), damit weder `</script` noch `<!--` im Text das Element
/// stört.
String aufgabeAlsJsonBlock(Logikaufgabe aufgabe) =>
    jsonFuerSkriptelement(aufgabe.alsJson());

/// Gewinnt die Logikaufgabe aus einer Element-Datei zurück, mit oder ohne den
/// Kopf von moocp. Wirft [LogikFormatFehler], wenn der Block fehlt oder kein
/// gültiges JSON enthält.
Logikaufgabe aufgabeAusElement(String html) {
  final inhalt = jsonBlockInhalt(html, logikElementBlock);
  if (inhalt == null) {
    throw const LogikFormatFehler(
      'Die Datei enthält keinen Block „$logikElementBlock“: Sie stammt nicht von '
      'diesem Plugin.',
    );
  }
  return Logikaufgabe.ausJsonText(inhalt);
}
