import 'ausdruck.dart';
import 'logikaufgabe.dart';
import 'schaltung.dart';
import 'bericht.dart';
import 'teilloesung.dart';

/// Der Prüfkern, wie ihn die Bewertung braucht. Die Fassung des Plugins ist
/// JavaScript (`web/logik/kern/`), ausgeführt in QuickJS; die Domäne kennt
/// davon nur diese Schnittstelle.
///
/// Alle Methoden werfen [PruefkernFehler], wenn der Kern selbst scheitert.
abstract interface class Pruefkern {
  /// Bewertet [schaltungen] gegen [aufgabe]; ein Bericht je Schaltung in
  /// derselben Reihenfolge. Eine ungültige Schaltung ergibt einen Bericht mit
  /// `gueltig == false`, keine Ausnahme. Mit [abgabe] darf eine Schaltung Ein-
  /// und Ausgänge haben, die die Aufgabe nicht hat (Lösung von Lernenden); sie
  /// werden wie in der STACK-Frage bewertet.
  List<Bericht> bewerte(
    Logikaufgabe aufgabe,
    List<Schaltung> schaltungen, {
    bool abgabe = false,
  });

  /// Sätze zu Zeitparametern der Musterlösung, die keine Anforderung bemerkt
  /// („Keine Anforderung bemerkt eine andere Zeit bei B003 (TH)“); leer bei
  /// Aufgaben ohne Zeitbausteine. Setzt eine Musterlösung mit voller Punktzahl
  /// voraus.
  List<String> zeitMeldungen(Logikaufgabe aufgabe);

  /// Fehler beim Übersetzen von [schaltung] in ein Netz (leer = in Ordnung).
  List<String> uebersetzungsfehler(Logikaufgabe aufgabe, Schaltung schaltung);

  /// Je Schleife in [schaltung], die über keinen Merker und keinen Ausgang
  /// führt, eine Meldung (leer = in Ordnung; ADR 0010). [schaltung] ist im
  /// Schaltungsformat, auch ungeprüft, wie ein Entwurf sie mitbringt: Der Editor
  /// lädt eine solche Schaltung nicht, also soll sie gar nicht erst hinein.
  List<String> rueckfuehrungsfehler(Map<String, Object?> schaltung);

  /// Meldung, falls die Eingänge oder Anforderungen von [aufgabe] der Kern
  /// nicht verarbeiten kann (unbekannte Art, unbekannte Voraussetzung,
  /// Syntaxfehler in einem Ausdruck); sonst `null`.
  String? aufgabeFehler(Logikaufgabe aufgabe);

  /// Indizes (ab 0) der Ausgänge, die in [ausdruck] unter `steigt(...)`
  /// vorkommen. Ein Ausdruck mit Syntaxfehler ergibt eine leere Menge; den
  /// Fehler meldet [aufgabeFehler].
  Set<int> steigendeAusgaenge(Logikaufgabe aufgabe, String ausdruck);

  /// Der Ausdrucksbaum von [ausdruck] mit den Namen aus [aufgabe]. Wirft
  /// [LogikFormatFehler] mit der Meldung des Parsers, wenn der Ausdruck
  /// ungültig ist (Syntaxfehler, unbekannter Name).
  Ausdruck ausdruck(Logikaufgabe aufgabe, String ausdruck);

  /// Die Antwort für den Maxima-Kern: Bausteinliste (je Baustein Typcode,
  /// Quellen, Negationsmaske) und je Ausgang der Aufgabe der Bausteinindex
  /// (ab 1). Wirft [LogikFormatFehler], wenn die Schaltung ungültig ist. Mit
  /// [abgabe] wie bei [bewerte]: fremde Ein- und Ausgänge sind erlaubt, so
  /// schreibt der Editor die Antwort einer Lernenden.
  Antwortliste antwortliste(
    Logikaufgabe aufgabe,
    Schaltung schaltung, {
    bool abgabe = false,
  });

  /// Die Auswertung, die der Editor in der STACK-Frage mit der Antwort abgibt:
  /// die Zahlenliste (`antwort`, wie [antwortliste] sie liefert) und die
  /// Zeichenkette für das Antwortfeld mit Punkten, Rückmeldung und Hash
  /// (`auswertung`, Format in `logo-pruef.js`). [kennung] und [schluessel] gehören
  /// der Frage. Wirft [LogikFormatFehler], wenn die Schaltung ungültig ist.
  ({String antwort, String auswertung}) auswertung(
    Logikaufgabe aufgabe,
    Schaltung schaltung, {
    required int kennung,
    required int schluessel,
  });

  /// Die [auswertung] (wie [auswertung] sie liefert) zur [antwort] mit einem
  /// Text, der so gekürzt ist, dass sie höchstens [maxBytes] UTF-8-Bytes
  /// hat, und dem dazu passenden Hash; die Punkte bleiben. Passt sie schon,
  /// kommt sie unverändert zurück. Wirft [LogikFormatFehler], wenn selbst ohne
  /// Text zu wenig Platz bleibt.
  String kuerzeAuswertung(
    String auswertung,
    String antwort, {
    required int kennung,
    required int schluessel,
    required int maxBytes,
  });

  /// Das Kennzeichen (der Hash `z` der Auswertung), das der Editor zu
  /// [kennung], [schluessel], den Zahlen der Antwortliste (flach), den
  /// [punkte] und dem [text] der Auswertung schreibt und die Frage prüft.
  int kennzeichen({
    required int schluessel,
    required int kennung,
    required List<int> zahlen,
    required int punkte,
    required String text,
  });

  /// Vergleicht das Verhalten von [alt] und [neu], zwei Schaltungen von
  /// [aufgabe] (gleiche Ein- und Ausgänge): Zeigen beide bei jeder Folge von
  /// Eingangswechseln ab dem Einschalten nach jedem Schritt dieselben Ausgänge?
  /// Eine ungültige Schaltung oder ein zu großer Zustandsraum ergibt
  /// [VerhaltenUnbestimmt], keine Ausnahme.
  Verhaltensvergleich vergleiche(
    Logikaufgabe aufgabe,
    Schaltung alt,
    Schaltung neu,
  );

  /// Je Ausgang, den die Musterlösung von [aufgabe] baut, die [Teilloesung]
  /// in der Reihenfolge der Ausgänge (ohne Musterlösung keine). Eine Teillösung
  /// ohne Bausteine (nur ein Ausgang) oder eine, die schwingt, fehlt. Wirft
  /// [LogikFormatFehler], wenn die Musterlösung ungültig ist.
  List<Teilloesung> teilloesungen(Logikaufgabe aufgabe);

  /// Gibt die Betriebsmittel des Kerns frei. Mehrfaches Aufrufen schadet nicht.
  void freigeben();
}

/// Das Ergebnis von [Pruefkern.vergleiche].
sealed class Verhaltensvergleich {
  const Verhaltensvergleich();
}

/// Beide Schaltungen zeigen bei jeder Folge dieselben Ausgänge.
final class VerhaltenGleich extends Verhaltensvergleich {
  const VerhaltenGleich();
}

/// Die kürzeste Folge, nach der die Ausgänge sich unterscheiden: [folge] ist
/// das Einschalten und je Schritt ein Eingangswechsel in Worten, [alt] und
/// [neu] sind die Ausgänge beider Schaltungen danach („M1=1 M2=0“ oder
/// „Schaltung schwingt“).
final class VerhaltenVerschieden extends Verhaltensvergleich {
  const VerhaltenVerschieden(
    this.folge, {
    required this.alt,
    required this.neu,
  });

  final List<String> folge;
  final String alt;
  final String neu;
}

/// Der Vergleich ließ sich nicht entscheiden; [grund] ist für die KI.
final class VerhaltenUnbestimmt extends Verhaltensvergleich {
  const VerhaltenUnbestimmt(this.grund);

  final String grund;
}

/// Die Zahlenliste `[bl, aus]`, die `lk_bewerte` als Antwort erwartet.
class Antwortliste {
  final List<List<int>> bloecke;
  final List<int> ausgaenge;

  const Antwortliste(this.bloecke, this.ausgaenge);
}

/// Der Prüfkern konnte nicht geladen werden oder ist bei der Arbeit gescheitert.
class PruefkernFehler implements Exception {
  final String meldung;

  const PruefkernFehler(this.meldung);

  @override
  String toString() => 'PruefkernFehler: $meldung';
}
