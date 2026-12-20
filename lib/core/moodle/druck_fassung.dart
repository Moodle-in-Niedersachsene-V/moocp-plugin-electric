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
