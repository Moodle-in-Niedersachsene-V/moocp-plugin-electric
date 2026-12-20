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

/// `ans1` oder `ans2` lässt sich nicht lesen; [grund] sagt, welches und warum.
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

  /// Der Plan aus `ans2`, neu bewertet.
  final PlanBericht bericht;

  const AbnahmeGerechnet({
    required this.antwortPasst,
    required this.bestaetigt,
    required this.auswertung,
    required this.bericht,
  });
}

/// Rechnet für eine Antwort nach, was die Frage [frage] tut: [ans1] ist der
/// Fingerabdruck des Plans, [ans2] der Plan als JSON, [ans3] die Auswertung
/// `punkte;z;text`, jeweils so, wie der Editor sie ins Antwortfeld schreibt
/// (umschließende Anführungszeichen, wie sie Testfälle tragen, sind erlaubt).
///
/// Wirft [PlanPruefkernFehler], wenn der Kern selbst scheitert.
Abnahme rechneAbnahmeNach(
  StromlaufplanPruefkern kern,
  FrageDaten frage, {
  required String ans1,
  required String ans2,
  required String ans3,
}) {
  final List<int> gegeben;
  try {
    gegeben = _fingerabdruck(ans1);
  } on FormatFehler catch (e) {
    return AbnahmeUnlesbar('ans1: ${e.meldung}');
  }
  final Stromlaufplan plan;
  try {
    plan = Stromlaufplan.ausJsonText(ohneAnfuehrungszeichen(ans2));
  } on FormatFehler catch (e) {
    return AbnahmeUnlesbar('ans2: ${e.meldung}');
  }
  final auswertung = auswertungAusText(ans3);
  return AbnahmeGerechnet(
    antwortPasst: _passt(kern, plan, gegeben),
    bestaetigt:
        auswertung != null &&
        auswertung.punkte <= frage.hoechst &&
        auswertung.kennzeichen ==
            kern.kennzeichen(
              schluessel: frage.schluessel,
              kennung: frage.kennung,
              zahlen: gegeben,
              punkte: auswertung.punkte,
              text: auswertung.text,
            ),
    auswertung: auswertung == null
        ? null
        : (punkte: auswertung.punkte, text: auswertung.text),
    bericht: kern.bewerte(frage.aufgabe, [plan]).single,
  );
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
