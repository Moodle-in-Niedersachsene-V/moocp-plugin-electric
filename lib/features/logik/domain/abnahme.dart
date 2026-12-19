import 'dart:convert';

import 'bericht.dart';
import 'frage_daten.dart';
import 'json_lesen.dart';
import 'pruefkern.dart';
import 'schaltung.dart';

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
  /// Ob `ans1` die Antwortliste der Schaltung aus `ans2` ist. Maxima prüft das
  /// nicht, die Frage nimmt nur `ans1` und `ans3` ab; ein Editor schreibt beide
  /// immer zusammen. Eine ungültige Schaltung passt zu keiner Zahlenliste.
  final bool antwortPasst;

  /// Ob die Frage `ans3` annimmt: Form, Höchstpunkte und Kennzeichen stimmen
  /// zu `ans1` (wie `lk_abnahme` in `logo-abnahme.mac`). Sonst bekommt die
  /// Antwort in der Frage 0 Punkte.
  final bool bestaetigt;

  /// Punkte und Text aus `ans3`, wenn es die Form `punkte;z;text` hat, auch
  /// unbestätigt; sonst `null`. Ohne [bestaetigt] zählen sie nicht.
  final ({int punkte, String text})? auswertung;

  /// Die Schaltung aus `ans2`, neu bewertet als Abgabe.
  final Bericht bericht;

  const AbnahmeGerechnet({
    required this.antwortPasst,
    required this.bestaetigt,
    required this.auswertung,
    required this.bericht,
  });
}

/// Rechnet für eine Antwort nach, was die Frage [frage] tut: [ans1] ist die
/// Zahlenliste der Schaltung, [ans2] die Schaltung als JSON, [ans3] die
/// Auswertung `punkte;z;text`, jeweils so, wie der Editor sie ins Antwortfeld
/// schreibt (umschließende Anführungszeichen, wie sie Testfälle tragen, sind
/// erlaubt).
///
/// Wirft [PruefkernFehler], wenn der Kern selbst scheitert.
Abnahme rechneAbnahmeNach(
  Pruefkern kern,
  FrageDaten frage, {
  required String ans1,
  required String ans2,
  required String ans3,
}) {
  final Antwortliste gegeben;
  try {
    gegeben = _antwortliste(ans1);
  } on LogikFormatFehler catch (e) {
    return AbnahmeUnlesbar('ans1: ${e.meldung}');
  }
  final Schaltung schaltung;
  try {
    schaltung = Schaltung.ausJsonText(_ohneAnfuehrungszeichen(ans2));
  } on LogikFormatFehler catch (e) {
    return AbnahmeUnlesbar('ans2: ${e.meldung}');
  }
  final bericht = kern.bewerte(frage.aufgabe, [schaltung], abgabe: true).single;
  final auswertung = _auswertung(ans3);
  final zahlen = [for (final b in gegeben.bloecke) ...b, ...gegeben.ausgaenge];
  return AbnahmeGerechnet(
    antwortPasst: _passt(kern, frage, schaltung, gegeben),
    bestaetigt:
        auswertung != null &&
        auswertung.punkte <= frage.hoechst &&
        auswertung.kennzeichen ==
            kern.kennzeichen(
              schluessel: frage.schluessel,
              kennung: frage.kennung,
              zahlen: zahlen,
              punkte: auswertung.punkte,
              text: auswertung.text,
            ),
    auswertung: auswertung == null
        ? null
        : (punkte: auswertung.punkte, text: auswertung.text),
    bericht: bericht,
  );
}

/// Zerlegt `punkte;z;text` wie `lk_abnahme`: Punkte und z bestehen aus 1 bis 12
/// Ziffern, der Text ist der Rest hinter dem zweiten Semikolon. `null`, wenn die
/// Form nicht stimmt.
({int punkte, int kennzeichen, String text})? _auswertung(String ans3) {
  final m = RegExp(r'^(\d{1,12});(\d{1,12});([\s\S]*)$')
      .firstMatch(_ohneAnfuehrungszeichen(ans3));
  if (m == null) return null;
  return (punkte: int.parse(m[1]!), kennzeichen: int.parse(m[2]!), text: m[3]!);
}

Antwortliste _antwortliste(String text) {
  final j = jsonDecodeOderFehler(text);
  if (j is List && j.length == 2) {
    final bloecke = j[0];
    final ausgaenge = j[1];
    if (bloecke is List &&
        ausgaenge is List &&
        bloecke.every((b) => b is List && b.every((x) => x is int)) &&
        ausgaenge.every((x) => x is int)) {
      return Antwortliste(
        [
          for (final b in bloecke) [for (final x in b as List) x as int],
        ],
        [for (final x in ausgaenge) x as int],
      );
    }
  }
  throw const LogikFormatFehler(
    'Erwartet ist eine Liste aus Bausteinliste und Ausgangsliste ganzer Zahlen.',
  );
}

bool _passt(
  Pruefkern kern,
  FrageDaten frage,
  Schaltung schaltung,
  Antwortliste gegeben,
) {
  try {
    final erwartet = kern.antwortliste(frage.aufgabe, schaltung, abgabe: true);
    return jsonEncode([erwartet.bloecke, erwartet.ausgaenge]) ==
        jsonEncode([gegeben.bloecke, gegeben.ausgaenge]);
  } on LogikFormatFehler {
    return false;
  }
}

String _ohneAnfuehrungszeichen(String s) =>
    s.length >= 2 && s.startsWith('"') && s.endsWith('"')
    ? s.substring(1, s.length - 1)
    : s;
