# 0008 Bewertung im Browser, Maxima prüft nur

Status: gilt.

## Entscheidung

In der STACK-Frage bewertet der JS-Prüfkern (`web/logik/kern/logo-pruef.js`) im Browser der Lernenden, einschließlich der Suche nach einer Ein-Schritt-Korrektur (Ticket 19). Der Editor schreibt zu jeder Schaltung die Auswertung `punkte;z;offen;text` in das dritte Antwortfeld (`ans3`), zusammen mit der Zahlenliste (`ans1`) und der Schaltung (`ans2`). `z` ist ein einfacher Hash (Modul 2^31-1) über einen Schlüssel und eine Kennung, die nur die Frage kennt, die Zahlenliste, die Punkte, den Vermerk `offen` und den Text. Maxima (`web/logik/kern/logo-abnahme.mac`, `lk_abnahme`) rechnet nicht nach, sondern prüft `z` und übernimmt Punkte und Rückmeldung. Passt `z` nicht oder fehlt die Auswertung, gibt es 0 Punkte und die Meldung „Die Auswertung deiner Lösung konnte nicht bestätigt werden. Deine Lehrkraft sieht sie sich an.“ Solange die Suche noch läuft (`offen = 1`), gibt es 0 Punkte und „Deine Lösung konnte in der verfügbaren Zeit nicht vollständig ausgewertet werden. Deine Lehrkraft bewertet sie nach.“ Die Lehrkraft findet solche Versuche an den 0 Punkten.

Die Abgabe wird nicht abgefangen: Der Editor läuft im abgeschotteten Rahmen von `stack_js`, sieht das Formular nicht und kann es nicht aufhalten; Seitenwechsel über die Testnavigation und die automatische Abgabe am Zeitende rufen `form.submit()` ohne Ereignis. Stattdessen enthält das Antwortfeld zu jedem Zeitpunkt eine zur Schaltung passende Auswertung: Zahlenliste, Schaltung und Auswertung gehen immer im selben Zug hinaus; die Grundbewertung und die Korrektursuche laufen zuerst in einem Durchlauf mit festem Zeitbudget; wird die Suche in diesem Budget fertig, steht die vollständige Auswertung im Feld. Sonst steht zunächst die Bewertung ohne Korrektur mit Vermerk `offen`, danach schreibt die Suche in Stücken jedes bessere Zwischenergebnis, nie ein schlechteres, und am Ende die vollständige Auswertung. Eine neue Änderung verwirft die laufende Suche. Im ungünstigsten Fall (Abgabe während der laufenden Suche) steht `offen` im Feld: 0 Punkte, die Lehrkraft bewertet nach. Zwei Warnleisten (oben und unten, fester Platz) bitten, kurz zu warten, solange die Auswertung länger als etwa eine halbe Sekunde läuft.

Nachbewerten: In der Versuchsansicht der Lehrkraft (der Editor nur lesend) rechnet der Editor die vollständige Auswertung im Browser der Lehrkraft aus und zeigt Punkte und Rückmeldung, auch ohne den Schalter `feedback`; die Lehrkraft trägt die Punkte mit „Bewertung überschreiben“ ein.

Anforderungen (Ausdrücke, Punkte, `betrifft`, ohne Texte, wenn `feedback` aus ist) und der JS-Kern stehen damit immer im Fragetext, auch im bewerteten Test. Das ist freigegeben: In Klausuren läuft Moodle im Safe Exam Browser, bei Übungstests ist es unkritisch. Die Musterlösung bleibt im bewerteten Test weiter draußen.

Der Maxima-Prüfkern (`logo-kern.mac`, die Übersetzung nach Maxima) bleibt als gleichwertige zweite Umsetzung mit denselben Regeln (Hinweis, Fehlerort, Suche) erhalten und wird mit den Vergleichs- und Orakeltests mitgepflegt. Er ist nicht mehr im Bewertungsweg der Frage.

## Gründe

- Laufzeit, gemessen (Ticket 19): Die Korrektursuche kostet in Maxima bei der Aufgabe muehle-band (4 Eingänge) bis zu 6 s, bei einer großen Aufgabe (8 Eingänge, 16 bis 18 Bausteine) Stunden; schon die Bewertung allein braucht dort 3 bis 12 s und liegt über dem vermuteten Zeitlimit des CAS in STACK. Im JS-Kern im Browser sind es Millisekunden bis wenige Sekunden.
- Klausuren laufen im Safe Exam Browser; dort ist der Quelltext der Frage kein Geheimnis, das sich lohnt zu schützen. Die Prüfsumme verhindert nur, dass Lernende ihre Punkte durch Eintragen im Antwortfeld ändern; sie ist kein Schutz gegen jemanden, der den Quelltext liest und den Hash nachbaut.

## Verworfen

- **Volle Bewertung in Maxima:** zu langsam (siehe oben), die Suche nach einer Korrektur sprengt das Zeitlimit von STACK schon bei mittleren Aufgaben.
- **Der Editor sucht, Maxima prüft den Hinweis nach:** Maxima müsste die korrigierte Schaltung bewerten (rund das Doppelte der heutigen Zeit), bei großen Aufgaben schon die einfache Bewertung nicht schaffen, und die Regeln stünden doppelt im Bewertungsweg.
- **Schalter für die Lehrkraft (Suche an oder aus):** Sie kann die Folgen nicht einschätzen; eine Entscheidung ohne Vorgabewert, die sie nicht treffen kann, ist keine Hilfe.
- **Die Abgabe abfangen und erst nach der Auswertung freigeben:** technisch unmöglich (siehe Entscheidung).
