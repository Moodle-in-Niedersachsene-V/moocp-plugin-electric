import '../stack/stack_text.dart';
import 'druck_fassung.dart';
import 'element_rahmen.dart';
import 'element_regeln.dart';

/// Die Datei lässt sich nicht erzeugen, etwa weil moocp sie als Element
/// abwiese.
class ElementFehler implements Exception {
  final String meldung;

  const ElementFehler(this.meldung);

  @override
  String toString() => 'ElementFehler: $meldung';
}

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

/// Baut die Element-Datei einer Aufgabe: ein vollständiges HTML-Dokument ohne
/// eigenen CSP-Kopf (den setzt moocp) mit dem Editor im Behälter
/// `<div id="[behaelterId]">`, dem JSON-Block [blockId] mit [blockJson] und dem
/// Skript [code]. [papier] zeichnet die Papierfassung zum Dateinamenstamm.
/// Mit [textSicher] stehen die Texte im Block so, dass kein Text der Lehrkraft
/// die Prüfregeln auslöst (`jsonFuerCode`).
/// Wirft [ElementFehler], wenn moocp die Datei abwiese (etwa wegen einer
/// Adresse im Aufgabentext).
ElementDatei baueElement({
  required String titel,
  required String behaelterId,
  required String blockId,
  required Object? blockJson,
  required String code,
  required String css,
  required DruckFassung Function(String stamm) papier,
  required bool herunterladen,
  required bool vollbild,
  bool textSicher = false,
}) {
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
#$behaelterId { height: calc(100vh - 1rem); }
</style>
</head>
<body>
<div id="$behaelterId"></div>
${jsonBlockElement(blockId, blockJson, textSicher: textSicher)}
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
  final druck = papier(dateinamenStammZu(titel));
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
    papierfassung: druck.html,
    dateien: druck.dateien,
  );
}
