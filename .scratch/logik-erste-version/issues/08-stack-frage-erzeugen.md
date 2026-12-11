# 08 STACK-Frage erzeugen

Status: resolved
Blocked by: 07, 09

`werkzeuge/stack-frage.js` nach Dart: Fragetext mit `[[jsxgraph]]`-Block, gebundene Eingaben `ans1`/`ans2`, Rückmeldebaum mit `lk_bewerte`, allgemeines Feedback mit der Musterlösung, Testfälle (Musterlösung, leere Abgabe, jede Gegenprobe) mit Punkten aus dem JS-Kern, Prüfung des Codes auf das, was moocp und STACK abweisen. Vorlage mit der STACK-Version der Instanz wie bisher.

Gewollte Abweichungen von den Vergleichsdaten (L5, ADR 0004):
- Der Fragetext enthält die Musterlösung nur bei `anzeige.musterloesung`, die Anforderungen nur bei `anzeige.feedback`. Ohne Feedback braucht der Editor im Fragetext weder Anforderungen noch JS-Kern.
- Die vollständige Logikaufgabe steht an der Stelle, die Ticket 09 ermittelt.
- Neuer Anzeige-Schalter `zwischenablage` (Ticket 10) wird durchgereicht.

Akzeptanz: Sonst zeichengleich mit den Vergleichsdaten; Test, dass kein Fragetext ohne Freigabe Musterlösung oder Anforderungen enthält.

## Comments

Umgesetzt in `lib/features/logik/data/stack_frage.dart` (mit `stack_bloecke`, `stack_quellen`, `stack_ablage`, `stack_vorlagen`). Gegenproben gehören jetzt zur Logikaufgabe (`gegenproben`) und stehen im Kommentar, nie im Fragetext. Vergleich: muehle-band zeichengleich bis auf Kommentarzeile und Beschreibung der Frage; hauptschalter zusätzlich bis auf den Editor-Block (Positivliste). Der Vergleich nutzt die alte `editor.js` als `test/logik/vergleich/editor-alt.js`. Offen für Ticket 14: Dateien schreiben, Werkzeuge, Zurücklesen aus der echten moocp-Antwort.
