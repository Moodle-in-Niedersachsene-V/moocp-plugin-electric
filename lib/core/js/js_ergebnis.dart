/// Ergebnis einer JavaScript-Auswertung: entweder der Wert oder die Fehlermeldung.
///
/// Fehler kommen als Wert zurück und nicht als Ausnahme, weil Fehler in
/// JavaScript-Code (Syntaxfehler, `throw`) im Betrieb vorkommen und der
/// Aufrufer sie auswerten soll, statt dass das Programm abbricht.
class JsErgebnis {
  /// Der Wert als Zeichenkette (wie `String(wert)` in JavaScript), bei einem
  /// Fehler die Fehlermeldung.
  final String text;

  /// Ob die Auswertung mit einem Fehler endete.
  final bool istFehler;

  const JsErgebnis({required this.text, required this.istFehler});

  @override
  String toString() => istFehler ? 'Fehler: $text' : text;
}
