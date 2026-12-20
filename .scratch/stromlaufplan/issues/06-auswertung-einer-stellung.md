# 06 Auswertung einer Stellung

Status: ready-for-agent
Meilenstein: 1
Blocked by: 05

## Ziel
Für eine feste Kontaktstellung sind Potentialknoten, Verbraucher, Motoren und Diagnosen bestimmt.

## Umfang
- `web/stromlaufplan/kern/plan-sim.js`: `auswerten` (nach Stellung gemerkt) nach Architektur, Abschnitt 3.3, Punkte 1, 4, 5, 6 und 7: Potentialknoten über geschlossene Kontakte und leitende Pole (Abschnitt 3.2), Verbraucher Spule und Leuchte unter Strom nur bei Phase an einer und genau N an der anderen Klemme, Diagnosetexte („in Reihe mit …“, „Rückleiter fehlt“, „PE ist kein Rückleiter“, „liegt zwischen zwei Außenleitern“), `motor3` mit Drehrichtung rechts/links, `motor6` mit Stern und Dreieck.
- Kurzschluss und Auslösen (Punkte 2 und 3) folgen in Ticket 07.

## Abnahme
- Neue Tests `test/stromlaufplan/verbraucher_test.dart` und `test/stromlaufplan/motor_test.dart` (alle sechs Phasenfolgen, Stern, Dreieck, falsche Brücken).
- Ein Knoten mit zwei Potentialen hat kein definiertes Potential, nichts an ihm ist unter Strom.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Diagnosen wirken nur auf Anzeige und Bericht, nicht auf das Verhalten.
- Die Motorschutzrelais-Pole leiten immer (Architektur, Abschnitt 3.2).

## Comments
