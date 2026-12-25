# 59 Größe der Frage mit LOGO!

Status: resolved

## Ziel

Eine STACK-Frage mit LOGO! ist höchstens 1,65 MB groß.

## Answer

Frage und Element tragen JavaScript und CSS ohne Einzug und ohne ganze Kommentarzeilen (`ohneKommentareUndEinzug`), und der Block der Musterlösung lässt die Hilfetexte zu den Bausteinen weg, die im Lesemodus nicht erreichbar sind. Gemessen an den Beispielen: Frage `wendeschuetz-logo` 1,65 MB (vorher 1,84 MB), `selbsthaltung` 1,13 MB (vorher 1,26 MB), Element `wendeschuetz-logo` 0,86 MB (vorher 0,96 MB). Der Abstand zur Grenze ist bei `wendeschuetz-logo` nur rund 5 KB.

Verworfen:

- Den Editor der Logikaufgabe aus dem Block der Musterlösung nehmen (rund 0,17 MB): Lernende könnten das Programm der Musterlösung nicht mehr ansehen und in der Simulation nicht mehr verfolgen.
- Eine Kopie des Editors für beide Blöcke: Jeder Block läuft in einem eigenen abgeschotteten Rahmen und kann den Code des anderen nicht lesen; ein Umweg über die Seite der Frage wäre ein neuer Mechanismus, dessen Verhalten in STACK nicht erprobt ist.
- Weiter verkleinern (Namen kürzen, Zeilen zusammenziehen, Kommentare hinter Code entfernen): ohne Zerlegen in Tokens nicht sicher.

## Hinweise

- Messen: `dart test test/stromlaufplan/messung_groesse_test.dart --run-skipped -t messung -r expanded`.
- Ob Moodle die Größe überhaupt stört, zeigt [Ticket 60](60-probe-in-moodle.md).
