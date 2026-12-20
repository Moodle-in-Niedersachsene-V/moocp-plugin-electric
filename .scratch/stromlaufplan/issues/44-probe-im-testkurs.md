# 44 Probe im Testkurs und Abschlussreview nach Aktenlage

Status: ready-for-agent
Meilenstein: 4
Blocked by: 41, 42, 43
Merkmale: riskant

## Ziel
Die Funktion wird einmal mit erfundenen Daten im Testkurs ausprobiert, und danach prüft ein zusätzliches Review, ob nach Aktenlage und Softwarestand alles richtig gebaut ist.

## Umfang
- Spezifikation, Entscheidung 26 (mit Moodle erst jetzt, im Testkurs, den der Entwickler genannt hat, nur mit erfundenen Daten); Architektur, Abschnitt 10, Punkt 3.
- Mit den Beispielaufgaben aus Ticket 03 eine STACK-Frage und ein Element im Testkurs anlegen (Skill `moodle`; Kursnummer und Adresse des Testkurses erfragt der Agent beim Entwickler und schreibt sie nicht in Dateien des Repositorys).
- Gemessen und festgehalten werden: Größe von `ans2` für typische Pläne und für den größten Beispielplan, Größe des Fragetexts samt eingebettetem Editorcode, Laufzeit der Bewertung in Moodle.
- Ist es zu groß: Felder mit Standardwerten aus dem gespeicherten Plan weglassen und den Simulationskern aus der Musterlösungsansicht lassen; das Ergebnis dem Entwickler vorlegen, nicht eigenmächtig umbauen.
- Danach ein zusätzliches Review nach Aktenlage: stimmen Spezifikation, Architektur, ADRs, Tickets, Code und Tests überein; Bericht an den Entwickler mit offenen Punkten.

## Abnahme
- Frage und Element laufen im Testkurs mit erfundenen Daten; Bewertung und Rückmeldung verhalten sich wie im lokalen Erstellmodus.
- Die gemessenen Größen stehen unter `## Comments`.
- Das Abschlussreview liegt als Bericht vor; offene Punkte sind benannt.
- Es bleiben keine Testdaten mit echten Personenbezügen zurück; aufgeräumt wird nach Absprache mit dem Entwickler.

## Hinweise
- Keine Testergebnisse, Versuche oder Abgaben echter Lernender lesen.
- Nach Aktenlage heißt: ein echter Feldtest folgt erst nach diesem Ticket.

## Comments
