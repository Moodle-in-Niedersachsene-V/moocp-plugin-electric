# 05 Übersetzung und Betriebsmittel

Status: ready-for-agent
Meilenstein: 1
Blocked by: 04

## Ziel
`uebersetze(aufgabe, schaltung, fremde)` fasst Symbole mit gleichem Kennzeichen zu Betriebsmitteln zusammen und gleicht sie mit der Aufgabe ab.

## Umfang
- `web/stromlaufplan/kern/plan-sim.js`: `PlanSim.uebersetze` nach Architektur, Abschnitt 2.3: Gruppierung nach getrimmtem `bmk`, Hauptsymbol (Symbol mit `antrieb`), mehrere Symbole mit gleichem Hand- oder Sensorantrieb erlaubt, jedes weitere Hauptsymbol ist ein Gültigkeitsfehler mit Nennung der Symbole, Kontakt ohne Hauptsymbol bleibt in Ruhelage, Betriebsmittel der Aufgabe zählt nur bei passender `art` (sonst abwesend, mit Hinweistext „S1 ist in der Aufgabe ein Taster, im Plan ein Schalter“). Fremde und fehlende Betriebsmittel nach Abschnitt 5.1.
- Die Anlage hält die Tabellen Anschluss → Netz und Netz → Anschlüsse mit `bmk` und `text` (Architektur, Abschnitt 2.5, Querverweis).

## Abnahme
- Neuer Test `test/stromlaufplan/betriebsmittel_test.dart`: Gruppierung, Hauptsymbol, Tasterverriegelung (mehrere Kontakte eines Tasters), zwei Spulen unter einem Kennzeichen als Fehler, Spule plus Taster als Fehler, falsche `art`, fremde und fehlende Betriebsmittel.
- Ergebnisse nennen Bauteile nach `id` sortiert.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- ADR-Entwurf 0017: ODER zweier Spulen ist verworfen, nichts dergleichen einbauen.

## Comments
