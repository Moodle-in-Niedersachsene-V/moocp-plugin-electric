# 09 Messung: vollständige Logikaufgabe in der STACK-Frage

Status: resolved

Wo in einer STACK-Frage kann die vollständige Logikaufgabe (JSON, mit Positionen und Gegenproben) stehen, sodass (a) Lernende sie nie im Browser bekommen, (b) sie Import, Export, neue Version und Kurssicherung unverändert übersteht, (c) moocp sie beim Lesen der Frage liefert (`frage_lesen`, `fragen_lesen` oder XML-Export)? Kandidaten: Kommentar oder Zeichenkettenvariable in den Fragenvariablen, Fragennotiz, Testfälle. Im Testkurs (bbs-bass, Kurs 43) mit einer kleinen Probefrage messen.

Ergebnis: gewählte Stelle mit Begründung in ADR 0004 nachtragen.

## Comments

Messung (2026-12-11, bbs-bass, Kurs 43, Sammlung „LOGO-Framework Probe“ cmid 17523, STACK 2026101500): Probefrage „Probe: Ablage der Logikaufgabe“ (Sachnummer `elektro-probe-ablage-01`) mit der Logikaufgabe „Mühle mit Zuführband“ als JSON (3807 Zeichen, ergänzt um Umlaute, typografische und gerade Anführungszeichen, Backslash, `<tag>`, `&`, `>`) an vier Stellen: A Kommentar `/* … */` in den Fragenvariablen, B Zeichenkettenvariable `elektro_aufgabe: "…"` in den Fragenvariablen, C Fragennotiz, D Beschreibung eines Testfalls. Import mit `fragen_importieren` (Frage 18213, Testfall bestanden), danach unveränderter Rundlauf als neue Version mit `fragen_version_importieren` (Frage 18214, Rundlaufprobe bestanden).

Ergebnis Rücklesen (XML-Export über `fragen_lesen` und `frage_lesen`), nach Import und nach neuer Version gleich: A, B und C zeichengleich. D wird von Moodle auf 231 Zeichen abgeschnitten (die Rundlaufprobe von moocp meldet es) und scheidet aus.

Kurssicherung: Die Fragensammlung „LOGO-Framework Probe“ (cmid 17523) mit `sichern_aktivitaet` ohne Nutzerdaten gesichert (.mbz). In `questions.xml` stehen beide Versionen der Probefrage (18213, 18214); A, B und C sind in beiden zeichengleich mit dem JSON (3807 Zeichen). Nicht gemessen: Lernendensicht im Browser (`bildschirmfoto`: Edge auf diesem Rechner nicht steuerbar). Begründung statt Messung: Fragenvariablen rechnet STACK nur auf dem Server; sie erreichen den Browser nur über Platzhalter im Fragetext. Die Fragennotiz zeigt STACK nur Lehrkräften (Antwortanalyse, Berichte); sie wird aber zu jedem Versuch gespeichert.

Entscheidung: A, Kommentar in den Fragenvariablen; nachgetragen in ADR 0004. Probefragen und Sicherung in Moodle danach gelöscht.
