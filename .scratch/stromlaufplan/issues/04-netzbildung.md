# 04 Netzbildung

Status: ready-for-agent
Meilenstein: 1
Blocked by: 02

## Ziel
Aus einem Plan werden die elektrischen Netze nach der einen Verbindungsregel abgeleitet, identisch für Kern und Zeichencode.

## Umfang
- `web/stromlaufplan/kern/plan-sim.js`: `PlanSim.netze(schaltung)` nach Architektur, Abschnitt 3.1 und der Verbindungsregel aus Abschnitt 1.1: Union-Find über alle Anschlüsse und Leitungsenden, Punkt-auf-Linie-Regel, Anschlüsse auf demselben Rasterpunkt, Kreuzen ohne Endpunkt ohne Verbindung, Überlappen verbindet; `von`/`nach` als logische Verbindung; Schiene trägt ihr `leiter` als Potential. Nur ganzzahlig, einmal je Plan.
- Ergebnis: Netznummer je Anschluss.

## Abnahme
- Neuer Test `test/stromlaufplan/netze_test.dart` mit Fällen: Ende auf Anschluss, Ende auf Leitung, Kreuzung, Überlappung, Anschluss auf Anschluss, Anschluss auf Schiene, `von`/`nach`.
- Ergebnis hängt nicht von der Reihenfolge von `bauteile` und `leitungen` ab.
- `einbettung_test.dart` bleibt grün; Logik-Suite grün; `dart analyze` sauber, `dart format` angewendet.

## Hinweise
- Alle Tickets 04 bis 09 ändern `plan-sim.js` und laufen deshalb nacheinander.
- Es gibt weder Verbindungspunkt-Bauteil noch Knotenliste (ADR-Entwurf 0014).

## Comments
