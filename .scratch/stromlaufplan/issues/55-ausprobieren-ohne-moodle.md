# 55 Ausprobieren ohne Moodle für Lehrkräfte

Status: needs-triage

## Ziel
Eine Lehrkraft kann beide Editoren aus Sicht der Lernenden ausprobieren, bevor sie eine Aufgabe in Moodle einsetzt: eine Beispielaufgabe oder die eigene Aufgabe öffnen, lösen, simulieren, prüfen lassen und die Rückmeldung sehen, ohne Kurs und ohne Import.

## Ausgangslage
Für die Entwicklung gibt es Seiten, die genau das tun (`docs/images/quelle/stromlaufplan-szene.html`, `docs/images/quelle/szene.html`): Sie laden den Editor aus `web/` mit einer Beispielaufgabe, wahlweise mit Musterlösung oder leer, im Lösen- oder Erstellmodus. Sie haben sich im gemeinsamen Test bewährt, sind aber nur über einen lokalen Server und Adressparameter erreichbar.

## Vorschlag
- Ein Werkzeug des Plugins öffnet die Ansicht der Lernenden im Browser, so wie heute den Erstellmodus: mit der Aufgabe aus dem Editor oder einer Beispielaufgabe.
- Auf der Seite eine kleine Leiste statt Adressparametern: Aufgabe wählen, leer oder mit Musterlösung beginnen, Stufe der Rückmeldung, Ansicht wie im Test oder wie im Element.
- Der Skill bietet es an, wenn eine Lehrkraft das Werkzeug kennenlernen will oder eine Aufgabe vor dem Einspielen sehen möchte.

## Zu klären
- Abgrenzung zu [ADR 0011](../../../docs/adr/0011-bewertung-ausprobieren-statt-beurteilen.md): Dort ist eine Vorschau der Schüleransicht vor dem Einspielen abgelehnt, weil sie nicht zeigt, was Moodle zeigt (STACK, Rahmen, Fragenverhalten, Abgabe). Das Ausprobieren hier wäre ausdrücklich kein Ersatz für die Vorschau in Moodle; die Seite muss das sagen. Die Entscheidung gehört als ADR festgehalten.
- Ob die Entwicklerseiten dafür umziehen (nach `web/`) oder eine eigene Seite entsteht, die dieselben Bausteine lädt.

## Weitere Anwendungsfälle (vom Entwickler)
- Kennenlernen mit den Beispielaufgaben samt ihrer Bewertung: Ein Kollege löst, simuliert, lässt prüfen und sieht Punkte und Rückmeldung. Eine leere Seite ohne bewertete Beispiele ist dafür nicht gemeint.
- Einen Stand von irgendwoher öffnen und gemeinsam ansehen: Eine Lehrkraft hat eine JSON-Datei (aus Moodle exportiert, von Lernenden, aus der Zwischenablage) und will sie im Editor sehen, weiterbearbeiten oder mit der KI besprechen. Zu prüfen ist, was davon schon geht (Laden fremder Stände im Erstellmodus, Bewerten beliebiger Schaltungen über die Werkzeuge) und was fehlt: Öffnen ohne vorher gewählte Aufgabe, und dass die KI den geöffneten Stand zu sehen bekommt.
