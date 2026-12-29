import '../engine/engine_stand.dart';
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

  /// Das Element gibt seinen Stand an den Abgabebaustein von moocp: für die
  /// Beschreibung einer Aktivität Aufgabe.
  final bool abgabe;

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
    required this.abgabe,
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
/// [abgabe] sagt, dass [code] seinen Stand an den Abgabebaustein gibt.
/// Wirft [ElementFehler], wenn moocp die Datei abwiese (etwa wegen einer
/// Adresse im Aufgabentext) oder wenn sie mit einem Rahmen, der mehr Rechte
/// trägt, abgeben soll.
/// [engineStand] kommt als eigener Block neben den der Aufgabe. [stamm] ist der
/// Dateiname ohne Endung, ohne Angabe aus [titel] gebildet; ein vorhandenes
/// Element behält so seinen Namen. [blockAusMoodle] ist der Block eines
/// vorhandenen Elements: Er bleibt, wie er dort steht, auch mit Feldern, die
/// diese Fassung nicht kennt; aus [blockJson] kommen nur Angaben dazu, die ihm
/// fehlen (Vorgaben neuerer Fassungen).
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
  required EngineStand engineStand,
  String? stamm,
  Object? blockAusMoodle,
  bool abgabe = false,
  bool textSicher = false,
}) {
  // Der Abgabebaustein hört nur auf Rahmen mit genau sandbox="allow-scripts",
  // und moocp setzt ihn nur neben ein Element ohne weitere Rechte.
  if (abgabe && (herunterladen || vollbild)) {
    throw const ElementFehler(
      'Abgeben aus dem Element geht nicht zusammen mit anzeige.export '
      '(Herunterladen) oder anzeige.vollbild: Der Rahmen trüge mehr Rechte, '
      'und der Abgabebaustein von moocp beachtet ihn dann nicht. Setze beide '
      'auf false (der Stand kommt aus der Abgabe zurück; zum Mitnehmen gibt es '
      'anzeige.zwischenablage) oder erzeuge das Element mit mit_abgabe: false.',
    );
  }
  // Ein „</script“ im Code oder „</style“ im Stil beendete das Element
  // vorzeitig; die Quellen enthalten das nicht, ein Austausch könnte es.
  for (final (text, was) in [(code, 'script'), (css, 'style')]) {
    if (RegExp('</$was|<!--', caseSensitive: false).hasMatch(text)) {
      throw ElementFehler('Im $was steht „</$was“ oder „<!--“.');
    }
  }
  final name = stamm ?? dateinamenStammZu(titel);
  final dateiname = '$name.html';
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
${jsonBlockElement(blockId, _ergaenzt(blockAusMoodle, blockJson), textSicher: textSicher)}
${engineStand.elementBlock}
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
  final druck = papier(name);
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
    abgabe: abgabe,
    papierfassung: druck.html,
    dateien: druck.dateien,
  );
}

/// [vorhanden], ergänzt um die Angaben aus [gelesen], die darin fehlen. Listen
/// haben auf beiden Seiten dieselben Einträge, denn [gelesen] ist aus
/// [vorhanden] gelesen.
Object? _ergaenzt(Object? vorhanden, Object? gelesen) =>
    switch ((vorhanden, gelesen)) {
      (null, _) => gelesen,
      (final Map v, final Map g) => {
        for (final MapEntry(:key, :value) in v.entries)
          key: _ergaenzt(value, g[key]),
        for (final MapEntry(:key, :value) in g.entries)
          if (!v.containsKey(key)) key: value,
      },
      (final List v, final List g) when v.length == g.length => [
        for (final (i, wert) in v.indexed) _ergaenzt(wert, g[i]),
      ],
      _ => vorhanden,
    };
