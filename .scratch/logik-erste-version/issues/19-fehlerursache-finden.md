# 19 Fehlerursache finden und gerecht bewerten

Status: resolved
Blocked by: –

Ein einzelner Fehler kann mehrere Anforderungen kippen. Beispiel: Am R-Eingang des RS-Flipflops fehlt die Negation für den Aus-Taster (Öffner). Die Mühle läuft nie an, also scheitern „S3 schaltet ein“, „Selbsthaltung“ und „S4 schaltet aus“. Eine Lehrkraft gäbe den Punkt für das Einschalten, weil der Weg von S3 richtig ist, und keine Punkte für Halten und Ausschalten. Dazu bekäme der Schüler gern die Rückmeldung „Am Eingang R von B002 fehlt eine Negation“.

## Lösung

1. **Korrektur suchen, im Browser.** Erreicht eine Lösung nicht die volle Punktzahl, probiert der JS-Kern jede Ein-Schritt-Korrektur durch: (a) Negation an einem Anschluss setzen oder entfernen, (b) Bausteintyp tauschen (AND/OR/NAND/NOR/XOR untereinander, RS: S und R tauschen), (c) einen Eingang eines Bausteins oder Ausgangs anders verbinden (anderes Signal, offenen Anschluss anschließen, Verbindung entfernen). Gewählt wird die Korrektur mit den meisten Punkten nach Schritt 3; bei Gleichstand die erste in fester Reihenfolge. Gemessen: im Browser höchstens einige Sekunden bei der größten Aufgabe, meist Millisekunden; in Maxima wäre die Suche zu langsam (Messung in `scratchpad/t19`, Bericht im Ticket-Kommentar unten).
1a. **Maxima prüft nur nach.** In der STACK-Frage gibt der Editor die gefundene Korrektur als Hinweis mit der Antwort ab. Maxima bewertet die Schaltung des Schülers wie heute und, wenn ein Hinweis da ist, zusätzlich die korrigierte Schaltung; vorher prüft es, dass der Hinweis wirklich eine Ein-Schritt-Korrektur der abgegebenen Schaltung ist (sonst wird er verworfen). Ein gefälschter Hinweis bringt nichts: Er kann nur eine andere zulässige Korrektur nennen, und die ehrliche Suche wählt die mit den meisten Punkten. Ohne Hinweis (alte Antworten, Abgabe ohne Suche) gilt die heutige Bewertung. Elemente brauchen Maxima nicht.
2. **Fehlerort.** Die Eingänge, deren Signalweg durch den korrigierten Anschluss läuft (Eingänge im Eingangskegel des Anschlusses), sind „vom Fehler betroffen“. Im Beispiel: S4.
3. **Punkte.** Eine Anforderung, die an der Schaltung des Schülers erfüllt ist, zählt wie bisher. Eine nicht erfüllte Anforderung zählt, wenn sie an der korrigierten Schaltung erfüllt ist und keiner der Eingänge, die sie `betrifft`, vom Fehler betroffen ist. `setzt_voraus` gilt weiter, ausgewertet mit derselben Regel. Die Punkte werden nie weniger als ohne Korrektur.
4. **`betrifft`** ist ein neues, optionales Feld je Anforderung: die Eingänge, deren Wirkung die Anforderung prüft (Einschalten: S3; Selbsthaltung: S3 und S4, weil sie bis zum Ausschalten hält; Ausschalten: S4). Ohne `betrifft` zählt die Anforderung nie über eine Korrektur (heutiges Verhalten). Die KI setzt es beim Entwurf und zeigt es in der Tabelle der Anforderungen als Spalte „Punkte bleiben bei einem Fehler im Signalweg von … nicht erhalten“ in Lehrkraft-Sprache; `elektro_logik_pruefen` meldet Anforderungen ohne `betrifft` als Hinweis, nicht als Fehler.
5. **Rückmeldung.** Der Bericht nennt die gefundene Korrektur in Schülersprache („Am Eingang R von B002 fehlt vermutlich eine Negation.“ bzw. „… ist vermutlich eine Negation zu viel.“) und sagt, welche Anforderungen deshalb trotzdem zählen. Sie erscheint, wo heute die Rückmeldung erscheint (Schalter `feedback`, STACK-Feedback).
6. **Beide Kerne.** JS-Kern und Maxima-Kern bleiben gleichwertig; die Vergleichs- und Orakeltests decken die Korrektursuche mit ab.

## Abnahme

- Laufzeit gemessen (erledigt): volle Suche in Maxima zu langsam, im JS-Kern schnell genug; deshalb Suche im Browser, Nachprüfung in Maxima.
- Die Bewertung in Maxima mit Hinweis kostet höchstens etwa das Doppelte der heutigen.
- Das Beispiel oben bekommt den Punkt für das Einschalten, nicht die für Halten und Ausschalten, und die Rückmeldung nennt die fehlende Negation.
- Eine richtige Lösung und eine Lösung ohne eindeutige Ein-Schritt-Korrektur werden wie bisher bewertet.
- Skill (`anforderungen.md`, `format.md`, SKILL.md), docs/design.md, GLOSSARY, CHANGELOG angepasst. Tests in beiden Kernen.

## Messung (2026-12-12)

Prototypen in `C:\Users\steinmann\AppData\Local\Temp\claude\s\785488811357\scratchpad\t19\` (`korr.js` Kandidaten aller drei Arten, `lib.js` Kegel und Spur, `suche2.mac`, `vorfilter.js`). Kandidatenpunkte in Maxima und JS bitgleich.

| Aufgabe | Bewertung heute JS / Maxima | Suche (a) JS / Maxima | (b) JS / Maxima | (c) JS / Maxima |
|---|---|---|---|---|
| muehle-band (4 Eingänge) | 0,3 ms / 25 ms | 3 ms / 0,8 s | 2 ms / 0,3 s | 30 ms / 6 s |
| groß, 8 Eingänge, 16–18 Bausteine | 4–15 ms / 3–12 s | 0,1–0,7 s / 1–8 min | 0,1–0,2 s / 1,5–2 min | 4–12 s / Stunden |

Stolpersteine aus dem Prototyp: Kandidatenreihenfolge muss in beiden Kernen gleich sein (an der Reihenfolge der `bl`-Einträge); beim Typtausch mit XOR ändert sich die Pinzahl (nur erlauben, wenn Pins 3/4 offen und nicht negiert); RS-Tausch tauscht auch die Negationsbits; offene Eingänge liefern bei AND/NAND 1, sonst 0; schwingende Kandidaten zählen als schlechtester Wert; `lk_bes` wächst über Aufrufe und ist zu räumen; keine Entscheidung nach gemessener Zeit. Vorfilter über Gegenbeispiele verkleinert die Kandidaten stark, hilft aber nicht, wenn nur eine `erreichbar`-Anforderung fehlt.

Nebenbefund: Schon die heutige Bewertung der großen Aufgabe (12 s in Maxima) liegt über dem vermuteten STACK-Zeitlimit von 10 s (`castimeout`, ungeprüft). Eigenes Ticket 21.

## Umsetzung (2026-12-12)

Richtung nach Entscheidung des Entwicklers geändert (docs/adr/0008-bewertung-im-browser.md): Die STACK-Frage bewertet vollständig im JS-Kern im Browser, einschließlich der Korrektursuche; Maxima prüft nur eine Prüfsumme der Auswertung und übernimmt Punkte und Rückmeldung. Die Punkte 1a und die Nachprüfung eines Hinweises in Maxima gelten deshalb nicht mehr für die Frage; der Maxima-Kern (`logo-kern.mac`) trägt dieselben Regeln (Hinweis, Fehlerort, Suche, Punkteregel) als gleichwertige zweite Umsetzung, die Vergleichs- und Orakeltests decken sie mit ab.

- Regel (docs/design.md, „Bewertung und Korrektur“): Korrektur der drei Arten, Auswahl nach Punkten, feste Reihenfolge (Negationen, Typtausch, Verbindungen). Beim Fehlerort einer Verbindung zählt der Kegel des Anschlusses vor und nach der Korrektur. Eine Korrektur bringt nur einer freien Anforderung Punkte (keiner ihrer `betrifft`-Eingänge im Fehlerort), und ihre ganze Hülle muss in der korrigierten Schaltung gelten; sonst würde das Abklemmen eines Ausgangs Sicherheitsanforderungen leer erfüllen. Gegenbeispiel-Vorfilter und Kegel-Filter ändern das Ergebnis nicht (Test mit und ohne).
- `betrifft` je Anforderung, Meldung in `elektro_logik_pruefen` (Hinweis, kein Fehler), Beispiele, Skill (Regel und Tabellenspalte in Lehrkraft-Sprache).
- STACK-Frage: drei Eingaben, Auswertung `punkte;z;offen;text`, Abnahme in `logo-abnahme.mac`, Suche in Stücken mit Zwischenergebnissen, Warnleisten mit festem Platz, Nachbewerten in der Versuchsansicht.
- Gemessen (Änderung bis Antwortfeld, Chrome): muehle-band 15 bis 20 ms; große Aufgabe: erste Auswertung (Vermerk offen) nach rund 200 ms, vollständig nach 1,4 s, Warnleiste ab 0,5 s nach der ersten.
- Nicht geprüft: das Verhalten in Moodle (Zeichenketten im String-Eingabefeld, `{@…@}` mit Zeichenketten, `stringproc` im CAS von STACK), die Zeit für `postMessage` an STACK.
