import 'dart:math';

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

/// Ob die Auswertung der Abgabe von der Frage stammt: Sie hat die Form, nennt
/// höchstens [hoechst] Punkte, und ihr Kennzeichen ist das, das
/// [kennzeichenVon] für diese Punkte und diesen Text rechnet (der Schlüssel der
/// Frage steckt darin).
bool auswertungBestaetigt(
  ({int punkte, int kennzeichen, String text})? auswertung, {
  required int hoechst,
  required int Function(int punkte, String text) kennzeichenVon,
}) =>
    auswertung != null &&
    auswertung.punkte <= hoechst &&
    auswertung.kennzeichen ==
        kennzeichenVon(auswertung.punkte, auswertung.text);

/// Kennung und Schlüssel einer Frage. Sie stehen in den Fragenvariablen und im
/// Code des Editors und gehen in das Kennzeichen jeder Auswertung ein: Nur mit
/// denselben Zahlen nimmt eine Frage eine gespeicherte Antwort an.
typedef Fragenkennung = ({int kennung, int schluessel});

/// Die Zahlen einer neu erzeugten Frage.
Fragenkennung neueKennung(Random zufall) {
  final kennung = 1 + zufall.nextInt(2147483000);
  final schluessel = 1 + zufall.nextInt(2147483000);
  return (kennung: kennung, schluessel: schluessel);
}
