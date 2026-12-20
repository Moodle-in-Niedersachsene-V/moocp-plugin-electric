/// Entfernt die umschließenden Anführungszeichen, mit denen Testfälle der Frage
/// ihre Zeichenkettenwerte tragen.
String ohneAnfuehrungszeichen(String s) =>
    s.length >= 2 && s.startsWith('"') && s.endsWith('"')
    ? s.substring(1, s.length - 1)
    : s;

/// Zerlegt `punkte;z;text` wie `lk_abnahme`: Punkte und z bestehen aus 1 bis 12
/// Ziffern, der Text ist der Rest hinter dem zweiten Semikolon. `null`, wenn die
/// Form nicht stimmt. Umschließende Anführungszeichen sind erlaubt.
({int punkte, int kennzeichen, String text})? auswertungAusText(String ans3) {
  final m = RegExp(r'^(\d{1,12});(\d{1,12});([\s\S]*)$')
      .firstMatch(ohneAnfuehrungszeichen(ans3));
  if (m == null) return null;
  return (punkte: int.parse(m[1]!), kennzeichen: int.parse(m[2]!), text: m[3]!);
}
