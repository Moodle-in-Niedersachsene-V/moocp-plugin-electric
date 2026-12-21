import 'dart:convert';

import '../../../core/json/json_lesen.dart';
import '../../../core/stack/auswertung_text.dart';
import 'plan_bericht.dart';
import 'plan_frage_daten.dart';
import 'plan_pruefkern.dart';
import 'stromlaufplan.dart';

/// Was die Frage mit einer Antwort tut, nachgerechnet.
sealed class Abnahme {
  const Abnahme();
}

/// `ans1` oder `ans2` lässt sich nicht lesen oder nicht bewerten; [grund] sagt,
/// welches und warum.
final class AbnahmeUnlesbar extends Abnahme {
  final String grund;

  const AbnahmeUnlesbar(this.grund);
}

/// Die Antwort ließ sich lesen und neu bewerten.
final class AbnahmeGerechnet extends Abnahme {
  /// Ob `ans1` der Fingerabdruck des Plans aus `ans2` ist. Maxima prüft das
  /// nicht, die Frage nimmt nur `ans1` und `ans3` ab; ein Editor schreibt beide
  /// immer zusammen. Ein Plan, den der Kern nicht lesen kann, passt zu keinem
  /// Fingerabdruck.
  final bool antwortPasst;

  /// Ob die Frage `ans3` annimmt: Form, Höchstpunkte und Kennzeichen stimmen
  /// zu `ans1` (wie `lk_abnahme` in `logo-abnahme.mac`). Sonst bekommt die
  /// Antwort in der Frage 0 Punkte.
  final bool bestaetigt;

  /// Punkte und Text aus `ans3`, wenn es die Form `punkte;z;text` hat, auch
  /// unbestätigt; sonst `null`. Ohne [bestaetigt] zählen sie nicht.
  final ({int punkte, String text})? auswertung;

  /// Der Plan aus `ans2`, neu bewertet. Ist er nicht zu bewerten, ist
  /// `gueltig` falsch und `fehler` nennt den Grund, mit 0 Punkten: ein Plan
  /// mit Fehlern, mit zu vielen Quellen und einer, dessen Suche die
  /// Zustandsgrenze erreicht ([PlanBericht.zuGrossZumPruefen]), sind keine
  /// Pläne, die nichts tun.
  final PlanBericht bericht;

  /// Die Auswertung, die der Editor zu `ans2` in `ans3` schreiben würde (Punkte
  /// und Text, ohne Kennzeichen), frisch gerechnet; `null`, wenn der Kern den
  /// Plan nicht lesen kann. Wer neu bewertet, vergleicht sie mit [auswertung].
  final ({int punkte, String text})? neueAuswertung;

  const AbnahmeGerechnet({
    required this.antwortPasst,
    required this.bestaetigt,
    required this.auswertung,
    required this.bericht,
    required this.neueAuswertung,
  });
}

/// So viele Zeichen darf jedes der drei Antwortfelder höchstens haben: Ein
/// Plan des Editors hat einige zehntausend; was darüber hinausgeht, ist keine
/// Antwort des Editors und wird nicht gelesen.
const hoechstlaengeEinerAntwort = 4 * 1024 * 1024;

/// Rechnet für eine Antwort nach, was die Frage [frage] tut: [ans1] ist der
/// Fingerabdruck des Plans, [ans2] der Plan als JSON, [ans3] die Auswertung
/// `punkte;z;text`, jeweils so, wie der Editor sie ins Antwortfeld schreibt
/// (umschließende Anführungszeichen, wie sie Testfälle tragen, sind erlaubt).
///
/// Wirft nichts für die Zeichenketten der Antwort: Ein leeres, zu langes oder
/// unlesbares `ans1` oder `ans2`, ein Plan, an dem der Kern scheitert, und ein
/// `ans2` ohne Plan sind [AbnahmeUnlesbar]; ein `ans3`, das nicht die Form
/// `punkte;z;text` hat oder zu lang ist, ist eine Antwort ohne [auswertung].
/// Wirft [FormatFehler], wenn der Kern die Aufgabe der [frage] nicht lesen
/// kann, und [PlanPruefkernFehler], wenn der Kern nicht (mehr) arbeitet.
Abnahme rechneAbnahmeNach(
  StromlaufplanPruefkern kern,
  FrageDaten frage, {
  required String ans1,
  required String ans2,
  required String ans3,
}) {
  final List<int> gegeben;
  try {
    _begrenzen(ans1);
    gegeben = _fingerabdruck(ans1);
  } on FormatFehler catch (e) {
    return AbnahmeUnlesbar('ans1: ${e.meldung}');
  }
  final Stromlaufplan plan;
  try {
    _begrenzen(ans2);
    plan = Stromlaufplan.ausJsonText(ohneAnfuehrungszeichen(ans2));
  } on FormatFehler catch (e) {
    return AbnahmeUnlesbar('ans2: ${e.meldung}');
  } on StackOverflowError {
    return const AbnahmeUnlesbar('ans2: Der Plan ist zu tief verschachtelt.');
  }
  final auswertung = ans3.length > hoechstlaengeEinerAntwort
      ? null
      : auswertungAusText(ans3);
  final PlanBericht bericht;
  final bool passt;
  ({int punkte, String text})? neu;
  try {
    bericht = kern.bewerte(frage.aufgabe, [plan]).single;
    passt = _passt(kern, plan, gegeben);
    neu = _neueAuswertung(kern, frage, plan);
  } on PlanPruefkernFehler catch (e) {
    // Ein Plan, an dem der Kern scheitert (etwa ein Feld, das der JavaScript-
    // Kern nicht verträgt), ist eine Antwort, die sich nicht lesen lässt.
    return AbnahmeUnlesbar('ans2: ${e.meldung}');
  }
  return AbnahmeGerechnet(
    antwortPasst: passt,
    bestaetigt: auswertungBestaetigt(
      auswertung,
      hoechst: frage.hoechst,
      kennzeichenVon: (punkte, text) => kern.kennzeichen(
        schluessel: frage.schluessel,
        kennung: frage.kennung,
        zahlen: gegeben,
        punkte: punkte,
        text: text,
      ),
    ),
    auswertung: auswertung == null
        ? null
        : (punkte: auswertung.punkte, text: auswertung.text),
    bericht: bericht,
    neueAuswertung: neu,
  );
}

void _begrenzen(String text) {
  if (text.length > hoechstlaengeEinerAntwort) {
    throw FormatFehler(
      'Der Text ist mit ${text.length} Zeichen länger als die '
      '$hoechstlaengeEinerAntwort, die ein Antwortfeld haben darf.',
    );
  }
}

List<int> _fingerabdruck(String text) {
  final j = jsonDecodeOderFehler(text);
  if (j is List && j.every((x) => x is int)) return j.cast<int>();
  throw const FormatFehler('Erwartet ist eine Liste ganzer Zahlen.');
}

bool _passt(
  StromlaufplanPruefkern kern,
  Stromlaufplan plan,
  List<int> gegeben,
) {
  try {
    return jsonEncode(kern.fingerabdruck(plan)) == jsonEncode(gegeben);
  } on FormatFehler {
    return false;
  }
}

({int punkte, String text})? _neueAuswertung(
  StromlaufplanPruefkern kern,
  FrageDaten frage,
  Stromlaufplan plan,
) {
  try {
    final neu = kern.auswertung(
      frage.aufgabe,
      plan,
      kennung: frage.kennung,
      schluessel: frage.schluessel,
    );
    final teile = auswertungAusText(neu.auswertung);
    return teile == null ? null : (punkte: teile.punkte, text: teile.text);
  } on FormatFehler {
    return null;
  }
}
