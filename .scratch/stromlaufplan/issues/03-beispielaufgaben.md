# 03 Beispielaufgaben als Testdaten

Status: ready-for-agent
Meilenstein: 1
Blocked by: 02
Merkmale: parallel möglich

## Ziel
Drei Beispielaufgaben mit mehreren Lösungsvarianten liegen als JSON-Testdaten vor, damit alle folgenden Kern- und Werkzeugtests dieselben Pläne benutzen.

## Umfang
- `test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json`, `…/wendeschuetz/aufgabe.json`, `…/stern-dreieck/aufgabe.json`: Aufgaben im Format aus Architektur, Abschnitt 1.2 (Betriebsmittel, Anforderungen, Beschriftungsstufen, Vorgabe, Musterlösung).
- `test/stromlaufplan/beispiele/<aufgabe>/loesungen/*.json`: je Aufgabe richtig, falsch, leer, „schmeichelhaft“ (Plan, der ein Verhalten nur scheinbar erfüllt) und ohne Verriegelung, im Schaltungsformat aus Abschnitt 1.1.
- Bauteile mit Positionen angeben (kein Auto-Layout in v1); `von`/`nach` für Leitungen sind erlaubt.
- Erfundene, schulübliche Daten; die Musterlösungen sind normgerecht beschriftet (Spezifikation, Entscheidungen 9 bis 14).

## Abnahme
- Alle Pläne laden ohne Fehler durch `PlanSim.lies` (Test in `test/stromlaufplan/format_test.dart` oder eigener Test `beispiele_test.dart`, der jede Datei liest).
- Die Beispiele sind in `docs/`-Texten nicht doppelt beschrieben; sie dienen als Testdaten.
- `dart analyze` ohne Meldungen, `dart format` angewendet; die Logik-Suite bleibt grün.

## Hinweise
- Die Dateien werden von den Tickets 04 bis 09, 26, 27, 30 und 36 benutzt; Dateinamen deshalb stabil halten.

## Comments
