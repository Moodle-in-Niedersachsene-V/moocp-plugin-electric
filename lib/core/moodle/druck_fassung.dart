/// Die Papierfassung lässt sich nicht erzeugen, weil der Editor die Zeichnung
/// nicht liefert.
class DruckFassungFehler implements Exception {
  final String meldung;

  const DruckFassungFehler(this.meldung);

  @override
  String toString() => 'DruckFassungFehler: $meldung';
}

/// Die Papierfassung einer Aufgabe: ein HTML-Block, der nur im Druck
/// erscheint, und die SVG-Dateien, auf die er verweist.
class DruckFassung {
  /// Der Block mit `ab-nur-drucken d-none d-print-block` (Druckaufbereitung
  /// „Aufgabenblatt-Druck“, siehe docs/design.md).
  final String html;

  /// Dateiname (für `@@PLUGINFILE@@/…`) zu SVG-Text.
  final Map<String, String> dateien;

  const DruckFassung({required this.html, required this.dateien});
}

/// Der Editor schreibt keine Adresse in seinen Code (moocp weist sie in
/// Fragen ab); den SVG-Namensraum, den `<img>` braucht, setzt dieser Schritt.
String svgMitNamensraum(String svg) =>
    svg.replaceFirst('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" ');

/// Raum zum Zeichnen: so viele Karofelder von 2 cm (12 cm).
const _loesungsplatz = 6;

/// Anfang der Klasse eines Karofelds (dahinter die Höhe eines Felds).
const zeichenplatzKlasse = 'ab-loesungsplatz';

/// Karofelder zum Zeichnen; [druckBlock] setzt sie an das Ende.
final zeichenplatz = List.filled(
  _loesungsplatz,
  '<div class="$zeichenplatzKlasse-2"></div>',
).join('\n');

/// Ob [name] eine SVG-Datei der Papierfassung zum Dateinamenstamm [stamm] ist.
/// Die Endungen stehen fest, damit `muehle` nicht die Bilder von `muehle-2`
/// bekommt.
bool istPapierDatei(String stamm, String? name) =>
    name != null &&
    name.startsWith('$stamm-') &&
    RegExp(r'^(bausteine|bauteile|vorlage|programm(-\d+)?)\.svg$')
        .hasMatch(name.substring(stamm.length + 1));

/// Der Rahmen der Papierfassung um [inhalt]: der Aufgabentext (HTML, wenn es
/// einen gibt) vorweg, der Raum zum Zeichnen am Ende.
String druckBlock(List<String> inhalt, {String? aufgabentextHtml}) => [
  '<div class="ab-nur-drucken d-none d-print-block">',
  if (aufgabentextHtml != null && aufgabentextHtml.isNotEmpty) aufgabentextHtml,
  ...inhalt,
  zeichenplatz,
  '</div>',
].join('\n');
