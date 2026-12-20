# 22 Simulationsmodus mit SimSteuerung

Status: ready-for-agent
Meilenstein: 2
Blocked by: 21, 09

## Ziel
Im Editor lässt sich die Schaltung ausprobieren: Taster drücken, Schalter umlegen, Schutzorgane auslösen, Zeiten laufen sichtbar ab.

## Umfang
- Architektur, Abschnitt 7.2 („Simulation mode“), Abschnitt 4 (Zeit in der Simulation) und Abschnitt 2.1 (Betätigungsarten).
- `web/stromlaufplan/editor/editor.js`: `SimSteuerung` (ein Exemplar je Editor, einzige Zeitquelle; `jetzt` und der 100-ms-Takt einspritzbar); nach jedem Schritt Vergleich der anstehenden Abläufe mit den vorherigen: neue erhalten die Frist `jetzt() + zeit·1000`, entfallene werden verworfen; ein Takt löst fällige Abläufe als `schritt({art:'zeit'})` aus und aktualisiert den Countdown an der Spule. Darstellung über `PlanSim.anzeige`: Leitungen nach Potential gefärbt (Phase, N, keines), geschlossene Kontakte geschlossen, erregte Spulen und Leuchten hervorgehoben, Motor mit Richtungspfeil und Y/Δ, Countdown, ausgelöste Organe markiert, Band für Kurzschluss mit Diagnosetext. Bedienung nach Abschnitt 2.1: `taster` solange gedrückt wie der Zeiger unten, `schalter`, `not_halt`, `grenztaster`, `naeherungsschalter` schalten je Klick um, alle Schutzorgane wechseln je Klick „ausgelöst“/„zurückgesetzt“.
- Die `SimSteuerung` muss ohne DOM mit Testuhr betreibbar sein (Architektur, Abschnitt 4).

## Abnahme
- Neuer Test `test/stromlaufplan/sim_steuerung_test.dart` (QuickJS): Zeit von Hand getrieben, Frist, Verwerfen, mehrere Relais.
- Browser-Checkliste (Planeditor): Selbsthaltung, Wendeschütz, Stern-Dreieck mit Zeitrelais in der Entwicklerszene, Kurzschlussband, Auslösen.
- `einbettung_test.dart` bleibt grün; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Innere Komponenten besitzen keine eigenen Zeitgeber; eine Uhr für Plan und späteres eingebettetes Programm (Architektur, Abschnitt 7.6).
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
