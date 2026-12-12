# 02 Verhalten der alten und neuen Musterlösung vergleichen

Status: resolved
Blocked by: 01

Ticket 01 ordnet eine geänderte Musterlösung als Stufe „Schaltung“ ein und prüft nur, ob sie alle Anforderungen erfüllt. Das übersieht neues Verhalten, das keine Anforderung prüft: Baut die Lehrkraft eine Verriegelung in die Musterlösung ein, erfüllt die neue Musterlösung die alten Anforderungen weiter, aber Lernende ohne Verriegelung bekommen trotzdem volle Punkte. Ob das Bewertungsschema noch passt, entscheidet erst die Frage, ob sich die Schaltung noch gleich verhält.

## Lösung

1. **Vergleich im Prüfkern.** Zwei Schaltungen derselben Logikaufgabe (gleiche Ein- und Ausgänge) verhalten sich gleich, wenn sie bei jeder Folge von Eingangsbelegungen, beginnend beim Einschalten, nach jedem Schritt dieselben Ausgänge zeigen (eingeschwungen, nach denselben Regeln, die der Prüfkern beim Bewerten anwendet, auch für Schaltungen, die nicht einschwingen). Die Logikaufgaben kennen keine Zeitbausteine, und es gibt höchstens 8 Eingänge, also ist der Vergleich vollständig über den gemeinsamen Zustandsraum möglich. Ergebnis: gleich, oder die kürzeste Folge, nach der sich die Ausgänge unterscheiden, mit beiden Ausgangsbelegungen. Gerechnet wird im JS-Kern (`web/logik/kern/`), wo auch die Gegenbeispiele entstehen; die Schnittstelle `Pruefkern` bekommt eine Methode dafür. Erst prüfen, ob es im Kern schon etwas Passendes gibt (Erreichbarkeit, Gegenbeispielsuche), und das wiederverwenden.

2. **Stufe „Schaltung“ verfeinert.** Hat sich die Musterlösung geändert, vergleicht das Plugin nach „Fertig“ alte und neue Musterlösung:
   - **Gleiches Verhalten** und Prüfung in Ordnung: wie bisher „Nur Form/Schaltung“, kurze Antwort ohne JSON („Musterlösung umgebaut, verhält sich gleich; Anforderungen gelten weiter“), direkt erzeugen ohne `aufgabe`.
   - **Anderes Verhalten:** Die Antwort nennt die Folge in der Sprache der Lehrkraft (wie die Gegenbeispiele im Bericht: Eingänge mit Namen, Ablauf in Worten) und was alte und neue Musterlösung danach zeigen; die KI soll sie der Lehrkraft vorlegen und mit ihr die Anforderungen ergänzen. Antwort mit JSON; Erzeugen ohne `aufgabe` ist dann gesperrt (wie bei Meldungen der Prüfung).
   - Nur die Ausgangsstellung geändert: kein Vergleich nötig (sie bestimmt nicht das Bewertungsschema); die Prüfung aus 01 deckt sie ab.

3. Skill, Werkzeugbeschreibung von `elektro_logik_editor_lesen` und Doku entsprechend.

## Abnahme

- Tests für den Vergleich mit festen Beispielen aus `test/logik/beispiele/`: `richtig_selbsthaltung` gegen `richtig_negiert`/`richtig_eingangsbausteine` (gleich), gegen die `gefaehrlich_…`-Lösungen (verschieden, Folge und Ausgänge geprüft), eine Schaltung, die schwingt.
- Werkzeugtest: Musterlösung nur umgebaut → keine JSON-Antwort, Erzeugen ohne `aufgabe` geht; Musterlösung mit neuem Verhalten → Antwort mit Folge und JSON, Erzeugen ohne `aufgabe` abgewiesen.
- `dart format`, `dart analyze` ohne Befund, `dart test` grün; Kerntests gegen Maxima bleiben grün (der Vergleich braucht kein Gegenstück im Maxima-Kern, er läuft nicht in der STACK-Frage).
- Doku: `docs/design.md` (Einordnung), Skill, `CHANGELOG.md` falls noch nicht durch 01 abgedeckt.

## Umsetzung

Gebaut: `LogoPruef.vergleiche` in `web/logik/kern/logo-pruef.js` (Breitensuche über Paare von Zuständen mit dem Rechenwerk `rechner` der Bewertung, kürzeste Folge bis zum ersten Unterschied; Schwingen wie bei der Bewertung); `Pruefkern.vergleiche` mit sealed `Verhaltensvergleich` (`VerhaltenGleich`, `VerhaltenVerschieden`, `VerhaltenUnbestimmt`); `SchaltungGeaendert.musterloesungGeaendert`; `elektro_logik_editor_lesen` vergleicht bei geänderter Musterlösung und ohne Meldungen und antwortet nur bei „gleich“ kurz. Zusätzlich aus der Durchsicht von 01: Das Kriterium für geänderte Ein- und Ausgänge steht nur noch in der Domäne (`geaenderteEinUndAusgaenge`), `einUndAusgaengeGeaendert` im Editor liest Entwürfe leniently in `Eingang`/`Ausgang` und ruft sie; die nachgespielte Seite im Werkzeugtest kann über `standAendern` einen beliebigen Stand melden. Tests: `test/logik/verhalten_test.dart`, drei neue Werkzeugtests. Doku: design, Skill, CHANGELOG, Werkzeugbeschreibung.

Entscheidungen: Ein zu großer Zustandsraum, eine ungültige Schaltung oder eine fehlende alte Musterlösung ist „nicht entscheidbar“ und wird wie ein Unterschied behandelt (JSON-Antwort mit Grund). Verglichen wird nur bei geänderter Musterlösung und ohne Meldungen der Prüfung.

`logo-pruef.js` steckt in jeder erzeugten STACK-Frage: Die Vergleichsdaten `test/logik/vergleich/*/aufgabe.stack.xml` wurden neu erzeugt (Diff nur die neue Funktion, rein additiv). Neue Fragen tragen die Funktion als ungenutzten Code mit.

Nicht verifiziert: Kerntests gegen Maxima (der Vergleich läuft nicht dort); echter Browser.
