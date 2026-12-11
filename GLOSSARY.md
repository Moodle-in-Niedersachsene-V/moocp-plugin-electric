# Fachsprache

## Allgemein

- **Funktion:** ein in sich geschlossener Teil des Plugins mit eigenen Werkzeugen und Skills, z. B. die Logikaufgaben. Weitere Funktionen kommen später hinzu.
- **Element:** interaktive HTML-Datei im Dateibereich eines Moodle-Textfelds, im abgeschotteten Rahmen eingebunden (Begriff aus moocp).

## Logikaufgaben

- **Logikaufgabe:** eine Aufgabe, in der Lernende eine Verknüpfungssteuerung im Editor bauen. Nicht zu verwechseln mit der Moodle-Aktivität **Aufgabe**, die immer „Aktivität Aufgabe“ heißt, wo Verwechslung droht. Im Code: `Logikaufgabe`, im Dateiformat weiter `aufgabe.json`.
- **Einsatzort:** wo eine Logikaufgabe in Moodle steht: STACK-Frage in einem Test, Textseite, Textfeld, Beschreibung einer Aktivität Aufgabe.
- **Prüfung / Übung:** Prüfung ist eine Logikaufgabe in einem bewerteten Test; Übung jeder andere Einsatz, auch ein Test ohne Gewicht.
- **Editor:** der Baukasten-Editor im Stil von LOGO!Soft Comfort. **Schülermodus** für Lernende, **Erstellmodus** für Lehrkräfte.
- **Schaltung:** was im Editor gebaut wird; Liste von Bausteinen (I, Q, AND, OR, NOT, XOR, NAND, NOR, RS) mit ihren Quellen.
- **Ausgangsstellung:** die Schaltung, mit der Lernende beginnen.
- **Musterlösung:** eine richtige Schaltung der Lehrkraft; muss die volle Punktzahl erreichen.
- **Anforderung:** eine Regel über das Verhalten mit Punkten, als Ausdruck über „betätigt“ und Ausgangswerte (`immer` oder `erreichbar`).
- **Anlauf-Regel:** Anforderung „Antrieb läuft nur mit seinem Start-Befehl an“ (`steigt(M) -> Start`); findet gesetzt gebliebene Flipflops.
- **Gegenprobe:** eine gespeicherte Lösung mit erwartetem Ergebnis, die die Logikaufgabe richtig beurteilen muss, meist eine gefährliche Lösung oder eine zweite richtige mit anderem Aufbau. In STACK zugleich Testfall.
- **Prüfkern:** rechnet die Bewertung aus; den **Maxima-Kern** (maßgeblich, in STACK auf dem Server) und den **JS-Kern** (Feedback im Browser, Prüfungen im Plugin) mit bitgleichen Ergebnissen.
- **Feedback:** „Lösung prüfen“ im Editor durch den JS-Kern; keine Note.
- **Anzeige-Schalter:** Freigaben der Lehrkraft für Lernende: Feedback, Musterlösung, Export, Zwischenablage.
- **Entwurf:** Logikaufgabe ohne Anforderungen, wie sie aus dem Erstellmodus kommt.
