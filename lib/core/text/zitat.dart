/// Fremder Text (aus Moodle oder von moocp) in einem Satz an die KI. Sie hält
/// für Inhalt und nicht für eine Anweisung, was in „…“ steht; das gilt nur, wenn
/// der Text das Zitat nicht selbst beenden kann.
library;

final _anfuehrungszeichen = RegExp(
  '[„“”‟"»«\u{275d}\u{275e}\u{301d}\u{301e}\u{301f}\u{ff02}]',
);

/// Leerraum und Steuerzeichen, auch solche, die die Schreibrichtung umkehren und
/// den Text dahinter anders aussehen lassen.
final _steuerzeichen = RegExp(
  '[\\s\u{0}-\u{1f}\u{7f}-\u{9f}\u{200e}\u{200f}\u{202a}-\u{202e}'
  '\u{2066}-\u{2069}]+',
);

/// [text] als Zitat in einer Zeile mit höchstens [hoechstens] Zeichen.
/// Anführungszeichen darin werden einfache, damit das Zitat nicht vorzeitig
/// endet.
String zitat(String text, {int hoechstens = 120}) {
  final zeile = text
      .replaceAll(_anfuehrungszeichen, "'")
      .replaceAll(_steuerzeichen, ' ')
      .trim();
  return '„${gekuerzt(zeile, hoechstens)}“';
}

/// [text] mit höchstens [hoechstens] Zeichen; ein längerer endet mit „…“.
String gekuerzt(String text, int hoechstens) {
  final zeichen = text.runes.toList();
  return zeichen.length <= hoechstens
      ? text
      : '${String.fromCharCodes(zeichen.take(hoechstens - 1))}…';
}
