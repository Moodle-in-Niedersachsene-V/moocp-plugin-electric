import '../domain/plan_aufbauvergleich.dart';
import '../domain/plan_frage_daten.dart';
import '../domain/plan_netzliste.dart';
import '../domain/plan_pruefkern.dart';
import '../domain/stromlaufplan.dart';
import '../domain/stromlaufplanaufgabe.dart';
import 'plan_stack_ablage.dart' as ablage;

// Die Funktionen der öffentlichen Bibliothek `lib/stromlaufplan.dart`, die
// denselben Namen tragen wie die von `lib/logik.dart`: Wer beide benutzt,
// importiert mit Präfix. Die Leser sind die der Ablage (`plan_stack_ablage.dart`,
// die Werkzeuge rufen sie weiter dort); die Bibliothek unterscheidet zusätzlich
// die Frage einer Logikaufgabe.

/// Kennung am Anfang der Fragenvariablen einer Logikaufgabe dieses Plugins
/// (`ELEKTRO_LOGIKAUFGABE` in `features/logik/data/stack_ablage.dart`); ein Test
/// hält beide zusammen.
const _logikKopf = '/* ELEKTRO_LOGIKAUFGABE ';

bool _istLogikaufgabe(String text) => text.trimLeft().startsWith(_logikKopf);

/// Die Stromlaufplanaufgabe aus dem Text der Fragenvariablen einer Frage dieses
/// Plugins; `null`, wenn es die Frage einer Logikaufgabe ist (so unterscheidet
/// ein Programm, das beide Bibliotheken benutzt, die Arten). Wirft
/// `FormatFehler`, wenn der Text keine Frage dieses Plugins ist oder die
/// Aufgabe nicht zu lesen ist.
Stromlaufplanaufgabe? aufgabeAusFragenvariablen(String text) =>
    _istLogikaufgabe(text) ? null : ablage.aufgabeAusFragenvariablen(text);

/// Aufgabe, Kennung, Schlüssel und Höchstpunkte aus dem Text der
/// Fragenvariablen einer Frage dieses Plugins; `null` für die Frage einer
/// Logikaufgabe. Wirft `FormatFehler`, wenn der Text keine Frage dieses Plugins
/// ist oder die Aufgabe, eine der drei Zeilen `lk_kennung`, `lk_schluessel`,
/// `lk_hoechst` fehlt oder nicht zu lesen ist.
FrageDaten? frageDatenAusFragenvariablen(String text) =>
    _istLogikaufgabe(text) ? null : ablage.frageDatenAusFragenvariablen(text);

/// Der Plan als kurzer Text, eine Zeile je Netz (siehe [planNetzliste]), mit
/// den Netzen, die [kern] bildet. Mit [woertlich] stehen Kennzeichen und
/// Anschlussbezeichnungen darin, wie der Plan sie schreibt; sonst ersetzt `?`
/// alles, was nicht die übliche Form hat. Wirft `FormatFehler`, wenn der Kern den Plan
/// nicht lesen kann. Anders als bei der Logikaufgabe braucht sie den Kern, weil
/// die Netze aus der Lage der Leitungen entstehen.
String netzliste(
  StromlaufplanPruefkern kern,
  Stromlaufplan plan, {
  bool woertlich = false,
}) => planNetzliste(plan, kern.netzliste(plan), woertlich: woertlich);

/// Ob [plan] im Aufbau gleich [bezug] ist, sonst die Unterschiede in Worten
/// (siehe [vergleichePlanAufbau]); im Zweifel „verschieden“.
PlanAufbauvergleich vergleicheAufbau(
  StromlaufplanPruefkern kern,
  Stromlaufplan plan,
  Stromlaufplan bezug,
) => vergleichePlanAufbau(kern, plan, bezug);
