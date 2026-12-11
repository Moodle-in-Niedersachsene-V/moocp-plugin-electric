import 'dart:convert';

import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';
import 'element_regeln.dart';
import 'stack_bloecke.dart';
import 'stack_quellen.dart';

export 'element_regeln.dart' show elementFehler;

/// Die Datei lässt sich nicht erzeugen, etwa weil moocp sie als Element
/// abwiese.
class ElementFehler implements Exception {
  final String meldung;

  const ElementFehler(this.meldung);

  @override
  String toString() => 'ElementFehler: $meldung';
}

/// Höhe des Rahmens in Pixel; der Rahmen passt sich nicht an, und der Editor
/// füllt ihn ganz aus (gemessen, Ticket 11: 900 reichen).
const hoeheElement = 900;

/// Kennung des Blocks mit der Logikaufgabe in der Element-Datei.
const _blockId = 'elektro-logikaufgabe';

/// Ein Element: die HTML-Datei und der Rahmen, der sie in eine Seite bindet.
class ElementDatei {
  /// Name der Datei in `dateien/` des Arbeitsordners von moocp.
  final String dateiname;

  /// Die Datei ohne den Kopf, den moocp beim Schreiben setzt.
  final String html;

  /// Der `<iframe>`-Ausschnitt für den Text der Seite.
  final String rahmen;

  const ElementDatei({
    required this.dateiname,
    required this.html,
    required this.rahmen,
  });
}

/// Start des Editors in der Element-Datei: Die Aufgabe kommt aus dem JSON-Block
/// der Datei, damit sie nur einmal darin steht. Herunterladen geht im
/// abgeschotteten Rahmen nicht (`sandbox` ohne `allow-downloads`), deshalb
/// `dateiErzeugen: null`: „Speichern“ fehlt dann im Menü, „Öffnen …“ und die
/// Zwischenablage bleiben.
const _start =
    '''

  var AUFGABE = JSON.parse(document.getElementById('$_blockId').textContent);
  window.LogoEditor.starte(document.getElementById('logo-editor'), AUFGABE, { fuellen: true, dateiErzeugen: null });''';

String _html(String s) => const HtmlEscape(HtmlEscapeMode.attribute).convert(s);

/// Der Rahmen für eine Element-Datei nach den Regeln von moocp: nur
/// `allow-scripts`, ein `title` für Screenreader, feste Höhe.
String rahmenFuer(String dateiname, String titel) =>
    '<iframe sandbox="allow-scripts" src="@@PLUGINFILE@@/${_html(dateiname)}" '
    'title="${_html(titel)}" class="w-100 border-0" height="$hoeheElement">'
    '</iframe>';

/// Erzeugt aus einer Logikaufgabe die Element-Datei (ADR 0004): ein
/// vollständiges HTML-Dokument ohne eigenen CSP-Kopf (den setzt moocp) mit
/// Editor im Schülermodus, dem Prüfkern nur bei `anzeige.feedback` und der
/// vollständigen Logikaufgabe als JSON-Block. Lernende können den Block lesen.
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
    final code =
        "(function () {\n  'use strict';\n${[...teile, _start].join('\n;\n')}\n})();";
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
<title>${_html(titel)}</title>
<style>
$css
body { margin: 0; padding: .5rem; background: transparent; }
#logo-editor { height: calc(100vh - 1rem); }
</style>
</head>
<body>
<div id="logo-editor"></div>
<script type="application/json" id="$_blockId">
${aufgabeAlsJsonBlock(aufgabe)}
</script>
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
    return ElementDatei(
      dateiname: dateiname,
      html: html,
      rahmen: rahmenFuer(dateiname, titel),
    );
  }
}

/// Die Logikaufgabe als JSON für ein Skriptelement: jedes `<` als `\u003c`
/// (gültiges JSON), damit weder `</script` noch `<!--` im Text das Element
/// stört.
String aufgabeAlsJsonBlock(Logikaufgabe aufgabe) =>
    jsonEncode(aufgabe.alsJson()).replaceAll('<', '\\u003c');

final _block = RegExp(
  '<script\\b[^>]*\\bid="$_blockId"[^>]*>([\\s\\S]*?)</script\\s*>',
  caseSensitive: false,
);

/// Gewinnt die Logikaufgabe aus einer Element-Datei zurück, mit oder ohne den
/// Kopf von moocp. Wirft [LogikFormatFehler], wenn der Block fehlt oder kein
/// gültiges JSON enthält.
Logikaufgabe aufgabeAusElement(String html) {
  final m = _block.firstMatch(ohneMoocpKopf(html));
  if (m == null) {
    throw const LogikFormatFehler(
      'Die Datei enthält keinen Block „$_blockId“: Sie stammt nicht von '
      'diesem Plugin.',
    );
  }
  return Logikaufgabe.ausJsonText(m[1]!);
}
