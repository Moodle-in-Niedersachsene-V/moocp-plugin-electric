# 56 Beispielaufgabe mit LOGO!

Status: resolved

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

## Answer

`test/stromlaufplan/beispiele/wendeschuetz-logo/`: „Wendeschaltung mit LOGO!“, 30 Punkte, mit elf Lösungen; Aufzeichnungen unter `test/stromlaufplan/vergleich/wendeschuetz-logo/`, wählbar in `stromlaufplan-szene.html` und `abgabe.html`.

- Die Vorgabe hat Schienen und LOGO! mit gesperrter Liste (Kennzeichen und Kommentar vorgegeben, Schaltverhalten leer): Alle belegen dieselben Klemmen, und die Lernenden müssen Schließer und Öffner selbst erkennen.
- Abweichend von Punkt 2 liegt der Öffner von F2 an einem eigenen Eingang (I4) statt in Reihe mit dem Aus-Taster: So hat er eine eigene Zeile in der Liste. Das Programm sieht F2 wie gefordert; die Lösung `motorschutz-nur-im-spulenkreis` zeigt, was sonst geschieht.
- Die Frage ist 1,84 MB groß, über der Grenze von 1,65 MB ([Ticket 59](59-groesse-der-frage-mit-logo.md)); ob Moodle sie nimmt, zeigt [Ticket 60](60-probe-in-moodle.md).
