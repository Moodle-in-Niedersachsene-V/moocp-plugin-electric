# 12 Befunde aus dem Review der Stromlaufplan-Bewertung

Status: resolved
Blocked by: 05, 09

Grundlage: [Spezifikation](../spec.md). Zeilennummern gelten für Commit b4734a9.

## Umfang
1. Kritisch: `spieleNach` (`web/stromlaufplan/kern/plan-pruef.js:1628`) verliert den Impuls einer Schaltuhr, die Bewertung wirft, und der Stand der Lernenden wird nicht mehr gespeichert. Den Impuls wie in `schritt` mitführen.
2. Hoch: `rechneAblaeufe` rechnet am Stück und friert die Seite ein (5 bis 30 s bei schnellen Impulsgebern). Eine feste Zahl Ereignisse je Bericht, gleichmäßig auf die Anforderungen `zeitablauf` verteilt (dadurch unabhängig von Reihenfolge und Rechner), und Rechnen in den Zeitscheiben der Suche.
3. Hoch: Zweige eines Schütz-Wettlaufs mit verschiedenen laufenden LOGO!-Zeiten werden zusammengelegt (`plan-sim.js:2664`, `3286`). Die Fristen der Zeitbausteine gehören in beide Schlüssel. Zeitrelais: Eine Unterbrechung der Spule nur während des Umschaltens der Schütze startet die Zeit nicht neu, in Simulation und Bewertung gleich (Wiederbereitschaftszeit eines Zeitrelais ist länger als die Umschaltzeit eines Schützes); das steht in ADR 0030.
4. Mittel: `kurzschluss` im `zeitablauf` gehört zum letzten Schritt statt zum Zeitpunkt. Über alle Schritte eines Zeitpunkts sammeln, danach gilt nur, was andauert.
5. Mittel: `vergleiche` meldet „gleich“, obwohl die Leitungen andere Netze bilden (`plan-pruef.js:3881`, `3919`). Zusätzlich gleiche Netze verlangen, sonst „unbestimmt“.
6. Niedrig: Schwingt nur eine Reihenfolge gleichzeitiger Betätigungen, geht das in `stelleAlle` und `alle` unter. Ein leerer Zweig macht das Ergebnis leer.
7. Niedrig: Das Gegenbeispiel nennt weder die Stellung eines fremden Schalters noch den Gewinner eines Wettlaufs. `zeitmutationen` meldet Relaiszeiten von 0,01 s und 0,02 s nie.

## Abnahme
- Je Befund ein Test, der vorher rot war. Bestehende Bewertungen unverändert. Das Beispiel mit neun Impulsgebern braucht in Node höchstens 3 s für den Zeitteil, und zwischen zwei Scheiben liegen höchstens 100 ms.

## Comments
- Nachprüfung bestanden. Dabei aufgefallen und behoben: Auch die Zustandssuche läuft jetzt in Scheiben, zusammen mit den Abläufen höchstens 500 ms am Stück; bis zum Ende gilt eine vorläufige Bewertung ohne Punkte.
