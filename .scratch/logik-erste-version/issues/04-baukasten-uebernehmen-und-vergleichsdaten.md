# 04 Baukasten übernehmen und Vergleichsdaten erzeugen

Status: ready-for-agent
Blocked by: 01

Aus `../logo-stack-framework` übernehmen: `kern/logo-sim.js`, `kern/logo-pruef.js`, `kern/logo-kern.mac` nach `web/logik/kern/`; `editor/editor.js`, `editor.css`, `hilfe.js`, `erstellen.html`, `index.html` nach `web/logik/editor/`; `beispiele/` nach `test/logik/beispiele/`; `test/einschwingen-voll.mac` nach `test/logik/`. JS-Dateien unverändert.

Vergleichsdaten einmalig mit dem alten Node-Code erzeugen und unter `test/logik/vergleich/` ablegen: für jedes Beispiel die Maxima-Daten (`maxima.js`), der Bericht als Text und JSON (`pruefe.js --js`), das Ergebnis von `pruefeAufgabe`, die STACK-XML mit fester Vorlage (`stack-frage.js`). Das Skript dafür liegt nur im Ticket-Kommentar, nicht im Repository.

Akzeptanz: Dateien liegen; Herkunft (Commit des alten Repositorys) im Kommentar unten.
