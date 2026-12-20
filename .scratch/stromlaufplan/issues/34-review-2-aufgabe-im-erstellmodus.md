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

- Aus dem Bau der Formregeln (Ticket 27), dem Entwickler zu zeigen: (1) Eine Formzeile ohne etwas zu Beurteilendes gibt 0 Punkte (leerer Plan, `absicherung` ohne Verbraucher, `zeitrelais` ohne Relais). (2) Ein falscher Kennbuchstabe am Hauptsymbol trifft auch dessen abhängige Kontakte und kostet mehrere Punkte. (3) Der Verstoßsatz der Regel `kennzeichen` nennt den richtigen Buchstaben („Ein Taster trägt den Kennbuchstaben S.“) und verrät damit, was geprüft wird; entscheiden, ob er das soll. (4) `anschluesse` prüft die Reihenfolge der beiden Nummern nicht, `strompfade` nicht die Lückenlosigkeit, `zeitrelais` nicht die Art der Spule. (5) Ein schwingender Plan bekommt auch in den Formzeilen 0 Punkte. (6) Die Beispielaufgaben haben zusätzliche Anforderungen (`nur_auf_befehl`, `motor_nur_mit_schuetz`, `einschalten_links`); „Motor direkt am Netz“ verliert in der Selbsthaltung trotzdem nur 2 von 22 Punkten, weil die Aufgabe diese Zeile so gewichtet – die Gewichte mit dem Entwickler ansehen. (7) Einordnung von Änderungen: Der Strukturschlüssel enthält keine Lagen, die Regel `strompfade` liest sie; Empfehlung: Schlüssel lassen, zusätzlich die Zweiggruppierung aus `PlanSim.zweige` und die Zuordnung der Strompfadmarken vergleichen (für das Paket, das Änderungen einordnet).

- Aus Ticket 30, dem Entwickler zu zeigen: (1) Die Aufgabenprüfung bricht eine einzelne Suche nach 1000 Zuständen ab (`hoechstZustaendeDerPruefung`; die Beispiele brauchen höchstens 38, 1000 Zustände dauern in QuickJS etwa 3 s) und sagt dann, die Aufgabe sei zu groß. Ob die Grenze für echte Aufgaben reicht, zeigt sich an den ersten eigenen Aufgaben. (2) Die Anlaufregel verlangt je Leuchte und Motor eine Anforderung der Form `steigt(M1) -> …`. Die drei Beispiele sichern den Motor anders ab (`rechts(M1) -> Q1` und „Q1 zieht nur auf Befehl an“) und tragen deshalb `anlaufschutz: false`. Die Prüfung erkennt die gleichwertige Absicherung nicht; das ist eine Grenze der Prüfung, kein Mangel der Aufgaben. (3) Teillösungen der Beispiele: ohne Q1 oder M1 je 0 Punkte; Selbsthaltung ohne P1 21 von 22; Wendeschütz ohne Q2 6 von 27; Stern-Dreieck ohne Q2 oder Q3 je 13 von 28 (die Zeilen zu Kurzschluss, Aus-Öffner, Netzschütz, Befehl und die vier Formzeilen bleiben erfüllt).

- Aus Ticket 32, dem Entwickler zu zeigen: Die Lösung „ohne Selbsthaltung“ der Selbsthaltungsaufgabe bekommt 19 von 22 Punkten (nur die Zeile „bleibt eingeschaltet“ mit 3 Punkten fällt). Das folgt aus den Gewichten und Voraussetzungen der Beispielaufgabe, nicht aus dem Kern.

- Aus Ticket 48, dem Entwickler zu zeigen und zu entscheiden: (1) Fremde Betätigungen und Zeitrelais werden mitgeprüft; mehr als 10 Quellen zusammen machen den Plan unprüfbar (0 Punkte mit Satz). (2) Fremde Schutzorgane werden nicht von Hand ausgelöst; Lücke und Alternative (jede Aufgabe nennt alle Schutzorgane, Pläne mit zusätzlicher Sicherung verlieren dann „einschalten“) siehe Ticket 48. (3) Neue Größe `spannung(M)`; die Beispiele verlangen „Motor hat nur bei angezogenem Schütz Spannung“ mit 2 Punkten. (4) „verriegelt“ gilt in Wendeschütz und Stern-Dreieck nur ohne Kurzschluss und überschneidet sich dann mit „kein Kurzschluss“; in Stern-Dreieck lässt sich die Verriegelung nicht verletzen, ohne dass auch die Umschaltung fällt. (5) Neue Punkte der Beispiele: Selbsthaltung 24 (Schütz dauernd erregt 5, Aus als Schließer 6, Motor am Netz 21, Pol überbrückt 22), Wendeschütz 29 (ohne Verriegelung 22, Motor am Netz 19), Stern-Dreieck 29 (ohne Verriegelung 7). „Motor am Netz“ mit 21 von 24 und „ohne Selbsthaltung“ mit 21 von 24 bleiben eine Frage der Gewichte. (6) Taster heißen im Gegenbeispiel „drücken“, „drücken und halten“, „loslassen“.
