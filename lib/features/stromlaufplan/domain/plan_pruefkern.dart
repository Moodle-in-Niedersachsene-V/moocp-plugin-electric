import 'plan_bericht.dart';
import 'plan_zuordnung.dart';
import 'stromlaufplan.dart';
import 'stromlaufplanaufgabe.dart';

/// Der Prüfkern, wie ihn die Bewertung des Stromlaufplans braucht. Die Fassung
/// des Plugins ist JavaScript (`web/stromlaufplan/kern/`), ausgeführt in
/// QuickJS; die Domäne kennt davon nur diese Schnittstelle.
///
/// Alle Methoden werfen [PlanPruefkernFehler], wenn der Kern selbst scheitert,
/// und [FormatFehler] (`core/json/json_lesen.dart`), wenn er die Aufgabe nicht
/// lesen kann.
///
/// Die Bewertung und die Werkzeuge rufen `bewerte`, `bewerteBegrenzt`,
/// `teilloesungsplaene`, `schaltungsfehler`, `editorLadefehler`, `aufgabeFehler`,
/// `offeneEntscheidungen`, `zeitmutationen`, `vorgabeUnterschiede`, `steigende` und
/// `formverstoesse`; `fingerabdruck`, `auswertung`, `kuerzeAuswertung`,
/// `kennzeichen`, `netzliste` und `zuordnung` sind die Schnittstelle für die
/// STACK-Frage (Testfälle und Abnahme in Dart) und das Zurücklesen.
abstract interface class StromlaufplanPruefkern {
  /// Bewertet [plaene] gegen [aufgabe]; ein Bericht je Plan in derselben
  /// Reihenfolge. Ein ungültiger Plan ergibt einen Bericht mit
  /// `gueltig == false`, keine Ausnahme; eine Aufgabe, die sich nicht bewerten
  /// lässt, wirft [FormatFehler] mit den Sätzen von [aufgabeFehler].
  List<PlanBericht> bewerte(
    Stromlaufplanaufgabe aufgabe,
    List<Stromlaufplan> plaene,
  );

  /// Wie [bewerte], aber die Suche untersucht je Plan höchstens
  /// [hoechstZustaende] Zustände; ist sie dann nicht fertig oder hat ein
  /// einzelner Schritt zu viele mögliche Zustände
  /// ([PlanBericht.zuGrossZumPruefen]), steht an der Stelle des Plans `null`. So
  /// friert die Aufgabenprüfung bei einer zu großen Aufgabe
  /// nicht ein. Wirft [FormatFehler] wie [bewerte].
  List<PlanBericht?> bewerteBegrenzt(
    Stromlaufplanaufgabe aufgabe,
    List<Stromlaufplan> plaene, {
    required int hoechstZustaende,
  });

  /// Die Pläne der Teillösungen: die Musterlösung der [aufgabe] ohne das
  /// Hauptsymbol je eines Schützes, Zeitrelais, einer Leuchte oder eines Motors
  /// der Aufgabe.
  /// Leer bei einer Aufgabe mit Fehlern oder ohne Musterlösung. Welches Bauteil
  /// das Hauptsymbol eines Betriebsmittels ist, sagt allein der Kern.
  List<PlanOhneHauptsymbol> teilloesungsplaene(Stromlaufplanaufgabe aufgabe);

  /// Fehler von [schaltung] als Plan zur [aufgabe] (leer = in Ordnung): was der
  /// Kern beim Lesen und Übersetzen meldet, auch Kennzeichen, die zwei
  /// Betriebsmittel verwechseln.
  List<String> schaltungsfehler(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung,
  );

  /// Der Satz des Editors, warum er [schaltung] nicht laden kann, etwa weil er
  /// eine Leitung zwischen ihren Enden nicht verlegen kann; `null`, wenn er sie
  /// lädt. Eine solche Vorgabe oder Musterlösung zeigt der Editor nur mit einem
  /// Startfehler.
  String? editorLadefehler(Stromlaufplan schaltung);

  /// Was der Kern an [aufgabe] nicht lesen kann, als Sätze (leer = in
  /// Ordnung): ungültige Betriebsmittel oder Anforderungen, unbekannte
  /// Voraussetzungen und Formregeln, und eine Musterlösung, die gegen eine der
  /// Formregeln verstößt.
  List<String> aufgabeFehler(Stromlaufplanaufgabe aufgabe);

  /// Was beim Erstellen von [aufgabe] noch zu entscheiden ist, als Sätze (leer =
  /// nichts): für jedes Schutzorgan, das eine Anforderung nennt, was ein Gerät
  /// mit derselben Schutzfunktion an seiner Stelle wert ist. Kein Fehler im
  /// Sinn von [aufgabeFehler]: Die Aufgabe ist lesbar, und [bewerte] rechnet
  /// sie; dann gilt ein solches Gerät ohne Abzug als vorhanden.
  List<String> offeneEntscheidungen(Stromlaufplanaufgabe aufgabe);

  /// Sätze zu Zeiten der Musterlösung (Zeitrelais, Parameter der
  /// Zeitbausteine), die keine Anforderung `zeitablauf` mit Punkten bemerkt:
  /// Die Prüfung ändert jede und rechnet die Abläufe neu. Leer bei Aufgaben
  /// ohne Zeitbausteine und ohne `zeitablauf`. Setzt eine Musterlösung mit
  /// voller Punktzahl voraus.
  List<String> zeitmutationen(Stromlaufplanaufgabe aufgabe);

  /// Was an den gesperrten Teilen der Vorgabe von [aufgabe] in [schaltung]
  /// fehlt oder anders ist, als Aufzählung mit den Namen der Teile; `null`, wenn
  /// die Vorgabe nicht gesperrt ist oder in [schaltung] steckt (die Lage der
  /// Beschriftungen und der freie Text zählen nicht). Die Rechnung ist die der
  /// Sperre im Editor.
  String? vorgabeUnterschiede(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung,
  );

  /// Wie viele Ereignisquellen (Betätigungen, Schutzorgane, Zeitrelais) die
  /// Aufgabe belegt und wie viele die Prüfung höchstens durchspielt, die
  /// Quellen fremder Bauteile in den Plänen der Lernenden eingerechnet. Null
  /// belegte, solange die Aufgabe nicht lesbar ist.
  ({int belegt, int hoechstens}) quellenZahl(Stromlaufplanaufgabe aufgabe);

  /// Die Kennzeichen der Betriebsmittel, die in [ausdruck] unter `steigt(...)`
  /// vorkommen (für die Anlaufregel bei Leuchten und Motoren). Ein Ausdruck, der
  /// sich nicht lesen lässt, ergibt eine leere Menge; den Fehler meldet
  /// [aufgabeFehler].
  Set<String> steigende(Stromlaufplanaufgabe aufgabe, String ausdruck);

  /// Die Formregeln für [schaltung]; [aufgabe] liefert nur die Stufe der
  /// Strompfadnummern, die Sollzeiten und die geforderten Arten.
  PlanFormregeln formverstoesse(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung,
  );

  /// Das Antwortfeld `ans1` der STACK-Frage: Formatversion, Zahl der Bauteile,
  /// Zahl der Leitungen und zwei Prüfsummen über das, was die Bewertung liest.
  /// Wirft [FormatFehler], wenn sich [schaltung] nicht als Plan lesen lässt.
  List<int> fingerabdruck(Stromlaufplan schaltung);

  /// Die Auswertung, die der Editor in der STACK-Frage mit dem Plan abgibt: der
  /// Fingerabdruck als JSON-Text (`antwort`) und die Zeichenkette für das
  /// Antwortfeld mit Punkten, Kennzeichen und Rückmeldung (`auswertung`).
  /// [kennung] und [schluessel] gehören der Frage. Wirft [FormatFehler], wenn
  /// die Aufgabe oder der Plan sich nicht lesen lassen.
  ({String antwort, String auswertung}) auswertung(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung, {
    required int kennung,
    required int schluessel,
  });

  /// Die [auswertung] zur [antwort] mit einem Text, der so gekürzt ist, dass sie
  /// höchstens [maxBytes] UTF-8-Bytes hat, und dem dazu passenden Kennzeichen;
  /// die Punkte bleiben. Passt sie schon, kommt sie unverändert zurück. Wirft
  /// [FormatFehler], wenn selbst ohne Text zu wenig Platz bleibt.
  String kuerzeAuswertung(
    String auswertung,
    String antwort, {
    required int kennung,
    required int schluessel,
    required int maxBytes,
  });

  /// Das Kennzeichen (der Hash `z` der Auswertung), das der Editor zu
  /// [kennung], [schluessel], den Zahlen der Antwort (flach), den [punkte] und
  /// dem [text] der Auswertung schreibt und die Frage prüft.
  int kennzeichen({
    required int schluessel,
    required int kennung,
    required List<int> zahlen,
    required int punkte,
    required String text,
  });

  /// Die elektrischen Netze von [schaltung] nach der einen Verbindungsregel.
  PlanNetze netzliste(Stromlaufplan schaltung);

  /// Je Bauteil mit Innenleben (die LOGO!), was Verdrahtung, Programm und
  /// Zuordnungsliste von [schaltung] je Adresse sagen; leer ohne ein solches
  /// Bauteil. Wirft [FormatFehler], wenn sich [schaltung] nicht als Plan lesen
  /// lässt.
  List<PlanZuordnung> zuordnung(Stromlaufplan schaltung);

  /// Vergleicht das Verhalten von [alt] und [neu], zwei Plänen von [aufgabe]:
  /// Zeigen beide bei jeder Folge von Betätigungen ab dem Einschalten nach
  /// jedem Schritt dasselbe an den Betriebsmitteln der Aufgabe? Ein ungültiger
  /// Plan, zu viele Quellen oder ein zu großer Zustandsraum ergeben
  /// [PlanVerhaltenUnbestimmt], keine Ausnahme; wirft [FormatFehler], wenn der
  /// Kern die [aufgabe] nicht lesen kann.
  PlanVerhaltensvergleich vergleiche(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan alt,
    Stromlaufplan neu,
  );

  /// Gibt die Betriebsmittel des Kerns frei. Mehrfaches Aufrufen schadet nicht.
  void freigeben();
}

/// Das Ergebnis von [StromlaufplanPruefkern.vergleiche].
sealed class PlanVerhaltensvergleich {
  const PlanVerhaltensvergleich();
}

/// Beide Pläne zeigen bei jeder Folge dasselbe.
final class PlanVerhaltenGleich extends PlanVerhaltensvergleich {
  const PlanVerhaltenGleich();
}

/// Der kürzeste Ablauf, nach dem sich die Pläne unterscheiden. [folge] ist das
/// Einschalten und je Schritt eine Betätigung in Worten, wie ein Gegenbeispiel
/// der Bewertung sie schreibt; [alt] und [neu] sagen, was danach im bisherigen
/// und im neuen Plan an ist, [unterschiede] nennt die Größen, die sich
/// unterscheiden. [quellen], [start] und [ablauf] haben die Form wie im
/// [PlanBericht] (Zählung der Quellen ab 1) und lassen den Ablauf nachspielen:
/// Ein Schritt, den ein Plan nicht kennt (das Ablaufen einer Zeit, die dort
/// nicht läuft), bleibt für ihn ohne Wirkung. Hat ein Schritt wegen eines
/// Wettlaufs mehrere Endstände, sagt nur [folge], welcher gemeint ist.
final class PlanVerhaltenVerschieden extends PlanVerhaltensvergleich {
  const PlanVerhaltenVerschieden({
    required this.folge,
    required this.alt,
    required this.neu,
    required this.unterschiede,
    required this.quellen,
    required this.start,
    required this.ablauf,
  });

  final List<String> folge;
  final String alt;
  final String neu;
  final List<String> unterschiede;
  final List<PlanQuelle> quellen;
  final List<int> start;
  final List<PlanSchritt> ablauf;
}

/// Der Vergleich ließ sich nicht entscheiden; [grund] ist für die KI. Das gilt
/// nie als gleich.
final class PlanVerhaltenUnbestimmt extends PlanVerhaltensvergleich {
  const PlanVerhaltenUnbestimmt(this.grund);

  final String grund;
}

/// Die Musterlösung ohne das Hauptsymbol eines Betriebsmittels oder mit leerem
/// Innenleben eines Bauteils ([ohneInneres]).
class PlanOhneHauptsymbol {
  /// Kennzeichen und Art des Betriebsmittels, dessen Hauptsymbol fehlt.
  final String kennzeichen;
  final String art;

  /// Die Kennungen der entfernten Bauteile.
  final List<String> bauteile;
  final Stromlaufplan plan;

  /// `true`: Statt eines Hauptsymbols fehlt das Innenleben eines Bauteils (das
  /// Programm der LOGO!); [bauteile] nennt das Bauteil, das im Plan bleibt.
  final bool ohneInneres;

  const PlanOhneHauptsymbol({
    required this.kennzeichen,
    required this.art,
    required this.bauteile,
    required this.plan,
    this.ohneInneres = false,
  });
}

/// Die Netze eines Plans (`PlanSim.netze`): Netznummern von 0 bis [anzahl] - 1,
/// unabhängig von der Reihenfolge der Eingabe vergeben.
class PlanNetze {
  final int anzahl;

  /// Netz je Anschluss, Schlüssel `<bauteilId>.<anschluss>`.
  final Map<String, int> anschluss;

  /// Netz je Leitung, Schlüssel die Kennung der Leitung.
  final Map<String, int> leitung;

  /// Netz je Schiene, Schlüssel die Kennung der Schiene.
  final Map<String, int> schiene;

  /// Je Netz die Leiter der Schienen darin, sortiert (`['L1']`, im Kurzschluss
  /// `['L1', 'N']`).
  final List<List<String>> leiter;

  /// Was der Kern am Plan nicht lesen kann (ein Eintrag, der kein Objekt ist,
  /// ein unbekannter Typ, ungültige Felder): Die Netze bilden dann nur den Teil,
  /// den er lesen konnte. Leer = der Plan ist vollständig gelesen.
  final List<String> fehler;

  /// Je Bauteil mit Innenleben, was daran für sein Verhalten zählt
  /// (`PlanSim.pruefformInneres`, bei der LOGO! ihr Programm ohne Lagen) als
  /// Text nach Bauteilkennung: Gleicher Text heißt gleiches Verhalten.
  final Map<String, String> innenleben;

  const PlanNetze({
    this.fehler = const [],
    this.innenleben = const {},
    required this.anzahl,
    required this.anschluss,
    required this.leitung,
    required this.schiene,
    required this.leiter,
  });
}

/// Der Prüfkern konnte nicht geladen werden oder ist bei der Arbeit gescheitert.
class PlanPruefkernFehler implements Exception {
  final String meldung;

  const PlanPruefkernFehler(this.meldung);

  @override
  String toString() => 'PlanPruefkernFehler: $meldung';
}
