# 34 Review 2: Aufgabe von Anfang bis Ende im Erstellmodus

Status: ready-for-human
Meilenstein: 3
Blocked by: 24, 25, 26, 27, 28, 29, 30, 31, 32, 33

## Ziel
Der Entwickler baut eine Aufgabe von Anfang bis Ende im lokalen Erstellmodus (Editor, Simulation, Prüfung, Bewertung), ohne Moodle.

## Umfang
- Durchgang mit `elektro_stromlaufplan_editor` und den Werkzeugen `…_pruefen` und `…_bewerten` an einem der Beispiele (Spezifikation, Entscheidung 26).
- Zu klären: die in Review 1 offen gebliebenen Punkte aus Architektur, Abschnitt 10, die gemessene Grenze von 10 Quellen (Ticket 26), die Verständlichkeit der Meldungen der Formregeln, die Rückmeldung für Lernende.
- Ergebnis: Änderungswünsche als Tickets oder Kommentare unter diesem Ticket.

## Abnahme
- Der Entwickler hat Aufgabe, Prüfung und Bewertung durchgespielt und bestätigt oder Änderungen benannt.

## Hinweise
- Review durch den Entwickler; kein Agent setzt den Status auf erledigt.

## Comments

- Aus dem Bau der Verhaltensbewertung (Ticket 26), dem Entwickler zu zeigen: (1) Strengere Lesarten, wo die Architektur offen war: Eine Anforderung, die ein im Plan fehlendes Betriebsmittel nennt, ist nie erfüllt (sonst erfüllte ein fehlendes Betriebsmittel Sicherheitsanforderungen von selbst); `vorher(…)` ist beim Einschalten 0; mehr als 100000 Zustände machen den Bericht ungültig mit 0 Punkten; zwei Betriebsmittel unter einem Kennzeichen machen den Plan ungültig. (2) Grenze des Verfahrens: Anforderungen der Form „S1 -> Q1“ sind einseitig; ein dauernd erregtes Schütz erfüllt sie. Abhilfe liegt in der Aufgabe (`setzt_voraus`, Gegenanforderung), nicht im Kern; der Skill muss Lehrkräfte darauf hinweisen. (3) Suchzeit: Die Beispiele brauchen 9 bis 38 Zustände und unter 40 ms; ein ungünstiger Plan mit 10 Quellen und 12 Haltekreisen braucht in QuickJS 87 s (im Browser etwa 4 s). Die Aufgabenprüfung im Plugin muss die Suche in Scheiben mit Abbruch nutzen.
