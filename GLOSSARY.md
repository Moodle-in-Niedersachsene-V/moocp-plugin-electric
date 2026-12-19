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
- **Editor:** der Baukasten-Editor im Stil von LOGO!Soft Comfort. **Schülermodus** für Lernende, **Erstellmodus** für Lehrkräfte.
- **Schaltung:** was im Editor gebaut wird; Liste von Bausteinen (I, Q, M, AND, OR, NOT, XOR, NAND, NOR, RS) mit ihren Quellen.
- **Merker:** Baustein M (M1–M7, jede Nummer höchstens einmal) mit einem Eingang, der sein Signal durchreicht; Quelle anderer Bausteine, aber kein Ausgang der Aufgabe. Sondermerker gibt es nicht.
- **Rückführung:** eine Schleife in der Schaltung, über die ein Baustein (mittelbar) seinen eigenen Ausgang liest; sie muss über einen Ausgang (Q) oder Merker (M) laufen, sonst ist die Schaltung ungültig ([ADR 0010](docs/adr/0010-rueckfuehrung-nur-ueber-merker-oder-ausgang.md)).
- **Ausgangsstellung:** die Schaltung, mit der Lernende beginnen.
- **Musterlösung:** eine richtige Schaltung der Lehrkraft; muss die volle Punktzahl erreichen.
- **Anforderung:** eine Regel über das Verhalten mit Punkten, als Ausdruck über „betätigt“ und Ausgangswerte (`immer` oder `erreichbar`).
- **Anlauf-Regel:** Anforderung „Antrieb läuft nur mit seinem Start-Befehl an“ (`steigt(M) -> Start`); findet gesetzt gebliebene Flipflops.
- **Gegenprobe:** eine gespeicherte Lösung mit erwartetem Ergebnis, die die Logikaufgabe richtig beurteilen muss, meist eine gefährliche Lösung oder eine zweite richtige mit anderem Aufbau. In STACK zugleich Testfall. Optional mit Soll-Punkten (`punkte`), die die Lehrkraft festlegt; sie sind dann die Punkte des Testfalls, und die Aufgabenprüfung meldet eine Abweichung.
- **Ausprobieren:** die dritte Seite des Erstellmodus neben Ausgangsstellung und Musterlösung. Die Lehrkraft baut dort eine beliebige Lösung und sieht mit „Lösung prüfen“ die Rückmeldung, die Lernende bekämen; die Seite gehört nicht zur Aufgabe. Nur mit Anforderungen.
- **Teillösung:** die Musterlösung ohne einen Ausgang und ohne die Bausteine, die nur zu ihm führen. Die Schema-Prüfung (`elektro_logik_pruefen`) nennt je Ausgang ihre Punkte als Tatsache: Bekommt sie Punkte für Anforderungen des fehlenden Ausgangs, fehlt diesen eine Voraussetzung.
- **Netzliste:** die Schaltung als kurzer Text mit einer Zeile je Baustein (`B004 = RS(S: I1, R: B003)`), ohne Positionen und ohne Freitext der Schaltung; für Menschen und Sprachmodelle, die Abgaben durchsehen.
- **Aufbauvergleich:** ob zwei Schaltungen im Aufbau gleich sind (derselbe Graph aus Bausteinen, unabhängig von Nummern, Reihenfolge und Lage), sonst die Unterschiede in Worten. Im Zweifel „verschieden“. Nicht zu verwechseln mit dem Vergleich im Verhalten, den der Prüfkern rechnet.
- **Prüfkern:** rechnet die Bewertung aus; der **JS-Kern** (im Browser, auch in der STACK-Frage, und für die Prüfungen im Plugin) und der **Maxima-Kern** (gleichwertige zweite Umsetzung, nicht im Bewertungsweg der STACK-Frage) mit bitgleichen Ergebnissen.
- **Einzelfehler:** eine Lösung, die nach genau einer Ein-Schritt-Änderung (Negation umschalten, Bausteintyp tauschen, Quelle eines Pins ändern) die volle Punktzahl erreicht. Nur der JS-Kern sucht ihn.
- **Korrektur:** die Ein-Schritt-Änderung, die einen Einzelfehler behebt; die Rückmeldung nennt sie unter „Nur ein Fehler“, die Punkte ändert sie nie.
- **Auswertung:** was der Editor in der STACK-Frage ins Antwortfeld schreibt (Punkte, Rückmeldung, Hash; die Punkte stehen von Anfang an fest, nur die Zeile „Nur ein Fehler“ kann später dazukommen); Maxima prüft nur den Hash und übernimmt Punkte und Rückmeldung.
- **Nachbewerten:** Die Lehrkraft öffnet einen Versuch, der Editor rechnet die Auswertung im Browser der Lehrkraft aus, sie trägt die Punkte mit „Bewertung überschreiben“ ein; nötig bei einer nicht bestätigten Auswertung, möglich immer, etwa für Teilpunkte bei einem Einzelfehler.
- **Feedback:** „Lösung prüfen“ im Editor durch den JS-Kern; keine Note.
- **Anzeige-Schalter:** Freigaben der Lehrkraft für Lernende: Feedback, Musterlösung, Export (Herunterladen), Zwischenablage und, freiwillig, Vollbild (nur im Element).
- **Entwurf:** Logikaufgabe ohne Anforderungen, wie sie aus dem Erstellmodus kommt.
