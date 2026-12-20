import '../../../core/moodle/element_rahmen.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import 'druck_fassung.dart';
import 'element_regeln.dart';
import 'stack_bloecke.dart';
import 'stack_quellen.dart';

export '../../../core/moodle/element_rahmen.dart' show hoeheElement, rahmenFuer;
export 'element_regeln.dart' show elementFehler;

/// Die Datei lässt sich nicht erzeugen, etwa weil moocp sie als Element
/// abwiese.
class ElementFehler implements Exception {
  final String meldung;

  const ElementFehler(this.meldung);

  @override
  String toString() => 'ElementFehler: $meldung';
}

/// Kennung des Blocks mit der Logikaufgabe in der Element-Datei.
const _blockId = 'elektro-logikaufgabe';

/// Ein Element: die HTML-Datei und der Rahmen, der sie in eine Seite bindet.
class ElementDatei {
  /// Name der Datei in `dateien/` des Arbeitsordners von moocp.
  final String dateiname;

  /// Die Datei ohne den Kopf, den moocp beim Schreiben setzt.
  final String html;

  /// Der `<iframe>` für den Text der Seite; er fällt aus dem Druck.
  final String rahmen;

  /// Das Recht „Herunterladen“ trägt der Rahmen (`allow-downloads`); der
  /// Editor bietet dann „Speichern“ an.
  final bool herunterladen;

  /// Das Recht „Vollbild“ trägt der Rahmen (`allowfullscreen`).
  final bool vollbild;

  /// Die Papierfassung (HTML-Block, nur im Druck sichtbar).
  final String papierfassung;

  /// Die SVG-Dateien der Papierfassung (Name zu Inhalt), neben [dateiname] in
  /// `dateien/` abzulegen.
  final Map<String, String> dateien;

  const ElementDatei({
    required this.dateiname,
    required this.html,
    required this.rahmen,
    required this.herunterladen,
    required this.vollbild,
    required this.papierfassung,
    required this.dateien,
  });

  /// Trägt der Rahmen mehr als `sandbox="allow-scripts"`? Dann schreibt moocp
  /// den Ausschnitt nur mit einer Codeausnahme (moocp E43).
  bool get brauchtCodeausnahme => herunterladen || vollbild;

  /// Der Ausschnitt für den Text der Seite: Rahmen und Papierfassung.
  String get ausschnitt => '$rahmen\n$papierfassung';
}

/// Start des Editors in der Element-Datei: Die Aufgabe kommt aus dem JSON-Block
/// der Datei, damit sie nur einmal darin steht. „Öffnen …“ und „Speichern“
/// hängen im Editor beide an `anzeige.export`: Ohne den Schalter gibt es im
/// Element keinen Dateieintrag, nur die Zwischenablage. Mit `anzeige.export`
/// trägt der Rahmen `allow-downloads` (nur mit Codeausnahme), und „Speichern“
/// speichert den Stand als JSON (Vorgabe des Editors ohne `dateiErzeugen`;
/// „Öffnen …“ liest ihn wieder). Die Option `vollbild` setzt nur, wer
/// `allowfullscreen` am Rahmen hat; der Editor zeigt den Knopf ohnehin nur, wo
/// der Browser Vollbild erlaubt.
String _start({required bool vollbild}) =>
    '''

  var AUFGABE = JSON.parse(document.getElementById('$_blockId').textContent);
  window.LogoEditor.starte(document.getElementById('logo-editor'), AUFGABE, { fuellen: true${vollbild ? ', vollbild: true' : ''} });''';

/// Erzeugt aus einer Logikaufgabe die Element-Datei (ADR 0004): ein
/// vollständiges HTML-Dokument ohne eigenen CSP-Kopf (den setzt moocp) mit
/// Editor im Schülermodus, dem Prüfkern nur bei `anzeige.feedback` und der
/// vollständigen Logikaufgabe als JSON-Block. Lernende können den Block lesen.
/// Dazu kommt die Papierfassung ([DruckFassung]) für den Druck der Seite.
class ElementErzeuger {
  final StackQuellen _quellen;

  const ElementErzeuger(this._quellen);

  /// Wirft [LogikFormatFehler], wenn die Aufgabe unvollständig ist, und
  /// [ElementFehler], wenn moocp die Datei abwiese (etwa wegen einer Adresse
  /// im Aufgabentext).
  ElementDatei erzeuge(Logikaufgabe aufgabe) {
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
    final teile = [
      _quellen.logoSim,
      if (aufgabe.anzeige.feedback == true) _quellen.logoPruef,
      _quellen.hilfe,
      _quellen.editor,
    ].map(ohneKommentare);
    final herunterladen = aufgabe.anzeige.export == true;
    final vollbild = aufgabe.anzeige.vollbild == true;
    final start = _start(vollbild: vollbild);
    final code =
        "(function () {\n  'use strict';\n${[...teile, start].join('\n;\n')}\n})();";
    final css = _quellen.editorCss;
    // Ein „</script“ im Code oder „</style“ im Stil beendete das Element
    // vorzeitig; die Quellen enthalten das nicht, ein Austausch könnte es.
    for (final (text, was) in [(code, 'script'), (css, 'style')]) {
      if (RegExp('</$was|<!--', caseSensitive: false).hasMatch(text)) {
        throw ElementFehler('Im $was steht „</$was“ oder „<!--“.');
      }
    }
    final dateiname = '${dateinamenStammZu(titel)}.html';
    final html =
        '''<!DOCTYPE html>
<html lang="de">
<head>
<meta charset="utf-8">
<title>${htmlMaskiert(titel)}</title>
<style>
$css
body { margin: 0; padding: .5rem; background: transparent; }
#logo-editor { height: calc(100vh - 1rem); }
</style>
</head>
<body>
<div id="logo-editor"></div>
${jsonBlockElement(_blockId, aufgabe.alsJson())}
<script>
$code
</script>
</body>
</html>
''';
    final fehler = elementFehler(html);
    if (fehler.isNotEmpty) {
      throw ElementFehler(
        'moocp würde das Element abweisen:\n${fehler.map((f) => '  - $f').join('\n')}',
      );
    }
    final aufgabentext = aufgabe.aufgabentext;
    final papier = DruckFassungErzeuger(_quellen).erzeuge(
      aufgabe,
      dateinamenStammZu(titel),
      aufgabentextHtml: aufgabentext == null || aufgabentext.isEmpty
          ? null
          : '<p>${htmlMaskiert(aufgabentext)}</p>',
    );
    return ElementDatei(
      dateiname: dateiname,
      html: html,
      rahmen: rahmenFuer(
        dateiname,
        titel,
        herunterladen: herunterladen,
        vollbild: vollbild,
      ),
      herunterladen: herunterladen,
      vollbild: vollbild,
      papierfassung: papier.html,
      dateien: papier.dateien,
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
  final inhalt = jsonBlockInhalt(html, _blockId);
  if (inhalt == null) {
    throw const LogikFormatFehler(
      'Die Datei enthält keinen Block „$_blockId“: Sie stammt nicht von '
      'diesem Plugin.',
    );
  }
  return Logikaufgabe.ausJsonText(inhalt);
}
