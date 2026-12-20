# 23 Review 1: gemeinsame Ansicht der Entwicklerszene

Status: ready-for-human
Meilenstein: 2
Blocked by: 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22

## Ziel
Der Entwickler geht den Editor und die Simulation in der Entwicklerszene gemeinsam durch (ohne Moodle), damit Zeichnen, Beschriften und Simulieren vor dem Bau des Prüfkerns bestätigt sind.

## Umfang
- Entwicklerszene `docs/images/quelle/stromlaufplan-szene.html` mit den Beispielaufgaben aus Ticket 03 durchspielen (Spezifikation, Entscheidung 26).
- Zu klären (Architektur, Abschnitt 10): Punkt 1 Überlappungsprobe, Punkt 4 Reihenfolge der Anschlussbezeichnungen, Punkt 5 führendes „-“ im Kennzeichen, Punkt 6 Verbraucher zwischen zwei Außenleitern, Punkt 7 Lampenklemmen, Punkt 9 Strompfad-Zweige.
- Ergebnis: Liste der Änderungswünsche als neue Tickets oder Kommentare unter diesem Ticket.

## Abnahme
- Der Entwickler hat jeden Punkt der Browser-Checkliste für den Planeditor gesehen und bestätigt oder Änderungen benannt.
- Entscheidungen zu den genannten Punkten stehen unter `## Comments`.

## Hinweise
- Review durch den Entwickler; kein Agent setzt den Status auf erledigt.

## Comments

- Schaltzeichen (Ticket 17), anzusehen auf `docs/images/quelle/symbole.html`: Die Zeichen sind nach der Konvention „Schaltstück unten angelenkt, Betätigung von links nach rechts“ gezeichnet, aber nicht gegen ein Normblatt abgeglichen. Vom Entwickler zu beurteilen: thermischer und magnetischer Auslöser an Leitungsschutzschalter und Motorschutzschalter (Kästen links an der Wirklinie, Kreuz am festen Kontakt), Motorschutzrelais (je Pol ein Kasten mit Bimetallzeichen), Grenztaster (Rolle an der Wirklinie statt Zeichen am Schaltstück), Näherungsschalter (Raute), Raste (offenes V), Größe und Lage des Verzögerungszeichens (die Doppellinie läuft leicht schräg zum Schaltstück), Maße allgemein.

- Aus dem Simulationsmodus (Ticket 22), vom Entwickler zu bestätigen: (1) Ein Zeitrelais ohne Zeitangabe läuft in der Simulation mit 5 s; das Band sagt es. (2) Eine Planänderung beendet die Simulation, ein Seitenwechsel startet sie auf der neuen Seite neu. (3) Aus einem schwingenden Zustand schaltet die Simulation nicht weiter; „Zurücksetzen“ beginnt von vorn. Offen im Code: Der Editor bestimmt doppelt zum Kern, welcher Knoten kurzgeschlossen ist (`istKurzschlussKnoten`); der Kern sollte es ausführen.

- Aus dem Review der Bedienung (Meilenstein 2), vom Entwickler zu entscheiden: (1) Schaltzeichen: Leitungsschutzschalter und Motorschutzschalter sind geschlossen gezeichnet, Lehrbücher zeichnen sie in Ausstellung offen; beim Motorschutzrelais endet die Strombahn am Kasten, statt durch die Stufenlinie zu laufen; am Not-Halt-Öffner fehlt das Zeichen für Zwangsöffnung; Schützkontakte ohne Halbkreis; Raste als offenes V statt Keil. (2) „Not-Halt (Schließer)“ steht nach Spezifikation in der Leiste; ein Not-Halt ist zwangsöffnend, eine Lehrkraft wird die Schließer-Fassung beanstanden. (3) Dreipoliges Verdrahten in einem Zug gibt es nicht; die Selbsthaltung braucht 23 einzelne Leitungen, 9 davon im Hauptstromkreis. (4) Bei Strompfaden von Hand zeigt nichts, wo der Editor Zweige zählt; in der Musterlösung der Selbsthaltung steht F1 in eigener Spalte und zählt als Strompfad. (5) Die Überlappungsprobe des Simulationskerns (ADR 0015) wartet auf die Bestätigung des Entwicklers.
