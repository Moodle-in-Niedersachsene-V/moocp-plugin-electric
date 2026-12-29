# 0008 Bewertung im Browser, Maxima prüft nur

Status: gilt.

## Entscheidung

In der STACK-Frage bewertet der JS-Prüfkern (`web/logik/kern/logo-pruef.js`) im Browser der Lernenden, einschließlich der Suche nach dem Einzelfehler ([ADR 0009](0009-punkte-nur-nach-verhalten.md); sie entfällt in Aufgaben mit Zeitbausteinen, [ADR 0029](0029-zeitbausteine-und-zeitablauf.md)). Der Editor schreibt zu jeder Schaltung die Auswertung `punkte;z;text` in das dritte Antwortfeld (`ans3`), zusammen mit der Zahlenliste (`ans1`) und der Schaltung (`ans2`). `z` ist ein einfacher Hash (Modul 2^31-1) über einen Schlüssel und eine Kennung, die nur die Frage kennt, die Zahlenliste, die Punkte und den Text. Maxima (`web/logik/kern/logo-abnahme.mac`, `lk_abnahme`) rechnet nicht nach, sondern prüft `z` und übernimmt Punkte und Rückmeldung. Passt `z` nicht oder fehlt die Auswertung, gibt es 0 Punkte und die Meldung „Die Auswertung deiner Lösung konnte nicht bestätigt werden. Deine Lehrkraft sieht sie sich an.“ Die Lehrkraft findet solche Versuche an den 0 Punkten.

Die Abgabe wird nicht abgefangen: Der Editor läuft im abgeschotteten Rahmen von `stack_js`, sieht das Formular nicht und kann es nicht aufhalten; Seitenwechsel über die Testnavigation und die automatische Abgabe am Zeitende rufen `form.submit()` ohne Ereignis. Stattdessen enthält das Antwortfeld zu jedem Zeitpunkt eine zur Schaltung passende Auswertung mit den endgültigen Punkten: Zahlenliste, Schaltung und Auswertung gehen immer im selben Zug hinaus. Die Punkte stehen sofort fest; die Suche nach dem Einzelfehler liefert nur die Zeile „Nur ein Fehler“ der Rückmeldung. Sie läuft zuerst in einem Durchlauf mit festem Zeitbudget; wird sie fertig, steht die vollständige Auswertung im Feld. Sonst steht zunächst die Auswertung ohne diese Zeile im Feld, und findet die Suche danach eine Korrektur, folgt genau eine zweite Auswertung mit ihr (gleiche Punkte). Eine neue Änderung verwirft die laufende Suche. Eine Abgabe verliert also zu keinem Zeitpunkt Punkte; es gibt keine offene Auswertung und keine Warnung an Lernende.

Nachbewerten: In der Versuchsansicht der Lehrkraft (der Editor nur lesend) rechnet der Editor die Auswertung im Browser der Lehrkraft aus und zeigt Punkte und Rückmeldung, auch ohne den Schalter `feedback`; die Lehrkraft trägt die Punkte mit „Bewertung überschreiben“ ein.

Anforderungen (Ausdrücke, Punkte, ohne Texte, wenn `feedback` aus ist) und der JS-Kern stehen damit immer im Fragetext, auch im bewerteten Test. Das ist freigegeben: In Klausuren läuft Moodle im Safe Exam Browser, bei Übungstests ist es unkritisch. Die Musterlösung bleibt im bewerteten Test weiter draußen.

Der Maxima-Prüfkern (`logo-kern.mac`, die Übersetzung nach Maxima) bleibt als gleichwertige zweite Umsetzung der Bewertung nach Verhalten erhalten (ohne die Suche nach dem Einzelfehler) und wird mit den Vergleichs- und Orakeltests mitgepflegt. Er ist nicht mehr im Bewertungsweg der Frage. Zeit rechnet er nicht: Er wird dafür nicht erweitert und lehnt Aufgaben mit Zeit mit einem klaren Satz ab ([ADR 0029](0029-zeitbausteine-und-zeitablauf.md)). Die Abnahme in der Frage rechnet nicht nach und gilt für sie wie für jede Aufgabe.

## Gründe

- Laufzeit, gemessen an der früheren Korrektursuche im Maxima-Kern (`lk_suche`), die wie die Suche nach dem Einzelfehler jede Ein-Schritt-Änderung bewertete: Sie kostete bei der Aufgabe muehle-band (4 Eingänge) bis zu 6 s, bei einer großen Aufgabe (8 Eingänge, 16 bis 18 Bausteine) Stunden; schon die Bewertung allein braucht dort 3 bis 12 s und liegt über dem vermuteten Zeitlimit des CAS in STACK. Im JS-Kern im Browser sind es Millisekunden bis wenige Sekunden.
- Klausuren laufen im Safe Exam Browser; dort ist der Quelltext der Frage kein Geheimnis, das sich lohnt zu schützen. Die Prüfsumme verhindert nur, dass Lernende ihre Punkte durch Eintragen im Antwortfeld ändern; sie ist kein Schutz gegen jemanden, der den Quelltext liest und den Hash nachbaut.

## Verworfen

- **Volle Bewertung in Maxima:** zu langsam (siehe oben), die Suche nach dem Einzelfehler sprengt das Zeitlimit von STACK schon bei mittleren Aufgaben.
- **Der Editor sucht, Maxima prüft die Korrektur nach:** Maxima müsste die korrigierte Schaltung bewerten (rund das Doppelte der Zeit), bei großen Aufgaben schon die einfache Bewertung nicht schaffen, und die Regeln stünden doppelt im Bewertungsweg.
- **Schalter für die Lehrkraft (Suche an oder aus):** Sie kann die Folgen nicht einschätzen; eine Entscheidung ohne Vorgabewert, die sie nicht treffen kann, ist keine Hilfe.
- **Die Abgabe abfangen und erst nach der Auswertung freigeben:** technisch unmöglich (siehe Entscheidung).
