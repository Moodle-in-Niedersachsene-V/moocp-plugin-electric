/// Bewertung von Stromlaufplanaufgaben als Bibliothek: aus einer STACK-Frage
/// dieses Plugins und einer Antwort die Tatsachen rechnen (Punkte nach
/// Verhalten, Bericht je Anforderung, Abnahme der Auswertung), ohne das Plugin
/// zu starten. Dazu der Plan als kurzer Text ([netzliste]), der Vergleich
/// zweier Pläne im Aufbau ([vergleicheAufbau]) und je LOGO! die Tatsachen zu
/// ihrer Zuordnungsliste ([StromlaufplanPruefkern.zuordnung]), alles ohne eigene
/// Bewertung.
///
/// Gegenstück zu `package:elektro/logik.dart` mit denselben Funktionsnamen
/// (`aufgabeAusFragenvariablen`, `frageDatenAusFragenvariablen`,
/// `rechneAbnahmeNach`, `netzliste`, `vergleicheAufbau`); wer beide Bibliotheken
/// benutzt, importiert sie mit Präfix. [aufgabeAusFragenvariablen] und
/// [frageDatenAusFragenvariablen] liefern `null` für die Frage einer
/// Logikaufgabe: Wer eine Frage nicht kennt, fragt erst diese Bibliothek, dann
/// die der Logikaufgabe.
///
/// Die Bibliothek bekommt nur Zeichenketten (Fragenvariablen, Antwortfelder)
/// und gibt Werte zurück; sie liest weder Moodle noch Versuche. Wer daraus
/// einen Punktevorschlag macht, liegt außerhalb (`docs/adr/0009-…` und
/// `docs/adr/0012-…`). Stabil gemeint sind genau die hier exportierten Namen;
/// alles andere unter `lib/` ist Innenleben des Plugins.
///
/// Der Prüfkern ist JavaScript aus `web/stromlaufplan/kern/` und
/// `web/gemeinsam/kern/`: [JsStromlaufplanPruefkern.laden] sucht den
/// `web/`-Ordner neben dem Paket oder dem gebauten Plugin, oder bekommt ihn mit
/// `webOrdner` ausdrücklich. Wer einen [JsStromlaufplanPruefkern] anlegt, gibt
/// ihn wieder frei.
library;

export 'features/stromlaufplan/data/js_plan_pruefkern.dart'
    show JsStromlaufplanPruefkern;
export 'features/stromlaufplan/data/plan_bibliothek_funktionen.dart';
export 'features/stromlaufplan/domain/plan_abnahme.dart';
export 'features/stromlaufplan/domain/plan_aufbauvergleich.dart';
export 'features/stromlaufplan/domain/plan_bericht.dart';
export 'features/stromlaufplan/domain/plan_bewertung.dart';
export 'features/stromlaufplan/domain/plan_frage_daten.dart';
export 'features/stromlaufplan/domain/plan_netzliste.dart';
export 'features/stromlaufplan/domain/plan_pruefkern.dart';
export 'features/stromlaufplan/domain/plan_zuordnung.dart';
export 'features/stromlaufplan/domain/stromlaufplan.dart';
export 'features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
export 'core/json/json_lesen.dart' show JsonObjekt, FormatFehler;
