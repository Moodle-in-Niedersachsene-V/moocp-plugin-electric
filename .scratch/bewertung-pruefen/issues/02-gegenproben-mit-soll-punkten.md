# 02 Gegenproben mit Soll-Punkten

Status: resolved
Blocked by: –

Abschnitt 4 der [Spec](../spec.md), letzter Punkt.

## Auftrag

- Gegenprobe bekommt ein optionales Feld `punkte` (Soll-Punkte, Zahl). Lesen, schreiben, unbekannte Felder bleiben wie bisher erhalten.
- `elektro_logik_pruefen` (`Bewertung.pruefeAufgabe`) meldet jede Gegenprobe mit `punkte`, die andere Punkte bekommt, in Worten („Die Gegenprobe ‚…' bekommt 7 Punkte, die Lehrkraft hat 1 Punkt festgelegt.“).
- STACK-Frage: Gegenproben mit `punkte` werden Testfälle mit genau diesen Punkten (so wie heute Gegenproben Testfälle werden; `stack_frage.dart`).
- Gegenproben ohne `punkte` verhalten sich wie bisher.

## Akzeptanz

- Tests für Lesen/Schreiben, Prüfmeldung und Testfall.
- `docs/design.md`, `skills/elektro-logikaufgabe/references/format.md`, GLOSSARY (Gegenprobe), CHANGELOG aktuell.
- Formatter, Analyzer, Tests grün.

## Comments

- Umgesetzt: `Gegenprobe.punkte` (ganze Zahl, optional), Meldung in `Bewertung.pruefeAufgabe`, Testfall-Punkte in `stack_frage.dart`; Tests in `test/logik/gegenproben_punkte_test.dart`. Editor (`Entwurf.rest`) und `ordneAenderungEin` reichen `punkte` ohne Änderung durch.
