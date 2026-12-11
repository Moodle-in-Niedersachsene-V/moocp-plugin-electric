# 08 STACK-Frage erzeugen

Status: ready-for-agent
Blocked by: 07, 09

`werkzeuge/stack-frage.js` nach Dart: Fragetext mit `[[jsxgraph]]`-Block, gebundene Eingaben `ans1`/`ans2`, Rückmeldebaum mit `lk_bewerte`, allgemeines Feedback mit der Musterlösung, Testfälle (Musterlösung, leere Abgabe, jede Gegenprobe) mit Punkten aus dem JS-Kern, Prüfung des Codes auf das, was moocp und STACK abweisen. Vorlage mit der STACK-Version der Instanz wie bisher.

Gewollte Abweichungen von den Vergleichsdaten (L5, ADR 0004):
- Der Fragetext enthält die Musterlösung nur bei `anzeige.musterloesung`, die Anforderungen nur bei `anzeige.feedback`. Ohne Feedback braucht der Editor im Fragetext weder Anforderungen noch JS-Kern.
- Die vollständige Logikaufgabe steht an der Stelle, die Ticket 09 ermittelt.
- Neuer Anzeige-Schalter `zwischenablage` (Ticket 10) wird durchgereicht.

Akzeptanz: Sonst zeichengleich mit den Vergleichsdaten; Test, dass kein Fragetext ohne Freigabe Musterlösung oder Anforderungen enthält.
