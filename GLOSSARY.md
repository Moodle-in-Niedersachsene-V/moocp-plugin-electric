# Fachsprache

## Allgemein

- **Funktion:** ein in sich geschlossener Teil des Plugins mit eigenen Werkzeugen und Skills, z. B. die Logikaufgaben. Weitere Funktionen kommen später hinzu.
- **Element:** interaktive HTML-Datei im Dateibereich eines Moodle-Textfelds, im abgeschotteten Rahmen eingebunden (Begriff aus moocp).

## Logikaufgaben

- **Logikaufgabe:** eine Aufgabe, in der Lernende eine Verknüpfungssteuerung im Editor bauen. Nicht zu verwechseln mit der Moodle-Aktivität **Aufgabe**, die immer „Aktivität Aufgabe“ heißt, wo Verwechslung droht. Im Code: `Logikaufgabe`, im Dateiformat weiter `aufgabe.json`.
- **Einsatzort:** wo eine Logikaufgabe in Moodle steht: STACK-Frage in einem Test, Textseite, Textfeld, Beschreibung einer Aktivität Aufgabe.
- **Papierfassung:** der Block, der nur im Druck der Moodle-Seite oder der Testvorschau erscheint: Bausteine, Ein- und Ausgänge, Ausgangsstellung und Platz zum Zeichnen von Hand, nie die Lösung.
- **Ausgangsstand:** die Logikaufgabe, wie sie beim Ändern in Moodle steht und mit der der Editor geöffnet wurde. Mit ihr vergleicht das Plugin den fertigen Stand und ordnet die Änderung ein (nur Form, Schaltung, Ein- und Ausgänge).
- **Prüfung / Übung:** Prüfung ist eine Logikaufgabe in einem bewerteten Test; Übung jeder andere Einsatz, auch ein Test ohne Gewicht.
- **Editor:** der Baukasten-Editor im Stil von LOGO!Soft Comfort. **Schülermodus** für Lernende, **Erstellmodus** und **Modus „Bewertung prüfen“** für Lehrkräfte.
- **Schaltung:** was im Editor gebaut wird; Liste von Bausteinen (I, Q, AND, OR, NOT, XOR, NAND, NOR, RS) mit ihren Quellen.
- **Ausgangsstellung:** die Schaltung, mit der Lernende beginnen.
- **Musterlösung:** eine richtige Schaltung der Lehrkraft; muss die volle Punktzahl erreichen.
- **Anforderung:** eine Regel über das Verhalten mit Punkten, als Ausdruck über „betätigt“ und Ausgangswerte (`immer` oder `erreichbar`).
- **Anlauf-Regel:** Anforderung „Antrieb läuft nur mit seinem Start-Befehl an“ (`steigt(M) -> Start`); findet gesetzt gebliebene Flipflops.
- **Gegenprobe:** eine gespeicherte Lösung mit erwartetem Ergebnis, die die Logikaufgabe richtig beurteilen muss, meist eine gefährliche Lösung oder eine zweite richtige mit anderem Aufbau. In STACK zugleich Testfall. Optional mit Soll-Punkten (`punkte`), die die Lehrkraft festlegt; sie sind dann die Punkte des Testfalls, und die Aufgabenprüfung meldet eine Abweichung.
- **Probelösung:** eine vom Plugin erzeugte unfertige Lösung zur Musterlösung (Teillösung ohne einen Ausgang oder Einzelfehler), höchstens fünf je Aufgabe; an ihr sieht die Lehrkraft, wie das Bewertungsschema bewertet („Bewertung prüfen“). Ihr **Bewertungsbild** ist die Menge der angerechneten Anforderungen; Probelösungen mit gleichem Bild fallen zusammen.
- **Bewertung prüfen:** der Modus des Editors, in dem die Lehrkraft Probelösungen und eigene Lösungen durchsieht, ihre Bewertung sieht und je Lösung ein Urteil gibt; geöffnet mit `elektro_logik_bewertung_pruefen`.
- **Eigene Lösung:** eine Schaltung, die die Lehrkraft im Modus „Bewertung prüfen“ selbst anlegt (leer, von der Musterlösung oder von der gezeigten Lösung) und ausprobiert; sie braucht wie eine Probelösung ein Urteil.
- **Urteil:** die Entscheidung der Lehrkraft zu einer Lösung: „Punkte passen“ oder „Sollte N Punkte bekommen“ (mit optionalem Grund). Jedes Urteil wird eine Gegenprobe mit Soll-Punkten; ein Urteil gilt nach einer Änderung des Schemas nur weiter, wenn die Punkte gleich geblieben sind und zum Soll passen.
- **Prüfkern:** rechnet die Bewertung aus; der **JS-Kern** (im Browser, auch in der STACK-Frage, und für die Prüfungen im Plugin) und der **Maxima-Kern** (gleichwertige zweite Umsetzung, nicht im Bewertungsweg der STACK-Frage) mit bitgleichen Ergebnissen.
- **Korrektur:** die Ein-Schritt-Änderung an der Schaltung eines Lernenden (Negation, Bausteintyp, Verbindung), mit der der JS-Kern die meisten Punkte findet; als **Hinweis** wandert sie mit der Antwort. Die Rückmeldung nennt sie als vermutete Stelle.
- **Fehlerort:** die Eingänge, deren Signalweg durch die korrigierte Stelle läuft (Eingangskegel des Anschlusses). Eine Anforderung zählt über eine Korrektur nur, wenn keiner der Eingänge, die sie `betrifft`, im Fehlerort liegt.
- **betrifft:** je Anforderung die Eingänge, deren Wirkung sie prüft; ohne `betrifft` zählt eine Anforderung nie über eine Korrektur.
- **Auswertung:** was der Editor in der STACK-Frage ins Antwortfeld schreibt (Punkte, Rückmeldung, Vermerk „offen“, Hash); Maxima prüft nur den Hash und übernimmt Punkte und Rückmeldung.
- **Nachbewerten:** Die Lehrkraft öffnet einen Versuch, der Editor rechnet die Auswertung im Browser der Lehrkraft aus, sie trägt die Punkte mit „Bewertung überschreiben“ ein; nötig bei einer offenen oder nicht bestätigten Auswertung.
- **Feedback:** „Lösung prüfen“ im Editor durch den JS-Kern; keine Note.
- **Anzeige-Schalter:** Freigaben der Lehrkraft für Lernende: Feedback, Musterlösung, Export, Zwischenablage.
- **Entwurf:** Logikaufgabe ohne Anforderungen, wie sie aus dem Erstellmodus kommt.
