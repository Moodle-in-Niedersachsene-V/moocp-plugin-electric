# 56 Beispielaufgabe mit LOGO!

Status: ready-for-agent

## Ziel

Eine Beispielaufgabe mit LOGO! unter `test/stromlaufplan/beispiele/` (etwa eine Wendeschützsteuerung mit Verriegelung in Programm und Verdrahtung), mit der sich Editor, Bewertung, Frage, Element und Werkzeuge an einem vollständigen Fall ansehen und prüfen lassen.

## Was zu tun ist

1. `aufgabe.json` mit Vorgabe, Musterlösung (mit Programm und stimmiger Zuordnungsliste), Anforderungen samt Formregel Zuordnungsliste und Gegenproben, darunter die Verriegelung nur im Programm.
2. Den Öffner von F2 in Reihe mit dem Aus-Taster an einen Eingang legen; im Spulenkreis allein behielte das Programm den Befehl, während F2 ausgelöst ist.
3. Die aufgezeichneten Berichte, Fragen, Elemente und Papierfassungen ergänzen (`VERGLEICH_NEU=1`); die der vorhandenen Beispiele ändern sich nicht.
4. Die Werkzeuge `elektro_stromlaufplan_pruefen`, `_bewerten`, `_frage`, `_element` und `_editor` an diesem Beispiel ausführen und die Antworten lesen.

## Fertig wenn

- Die Musterlösung bekommt volle Punkte, jede Gegenprobe ihre Soll-Punkte, und die Prüfung meldet „in Ordnung“.
- Die Entwicklerseite `stromlaufplan-szene.html` lädt das Beispiel.

## Hinweise

- Die LOGO! ist zwischen den äußeren Klemmen 200 Pixel breit; in `PlanSkizze` kommt sie als letztes Bauteil.
