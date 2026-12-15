# 02 JS-Kern, Bericht und Anzeige: Punkte nach Verhalten, Einzelfehler als Diagnose

Status: ready-for-agent
Blocked by: 01

Abschnitte 1, 2, 3 und die ersten beiden Punkte von Abschnitt 6 der [Spec](../spec.md); Entscheidung in [ADR 0009](../../../docs/adr/0009-punkte-nur-nach-verhalten.md). Das ist das Kernticket: Danach rechnet alles, was im Browser und im Plugin bewertet, nach der neuen Regel.

## Auftrag

**`web/logik/kern/logo-pruef.js`**

- `bewerteListe(daten, antwort)` nimmt genau `[bl, aus]` und liefert das Ergebnis von `bewerteOhne`. Ein dritter Eintrag ist keine gültige Antwort mehr.
- `mitKorrektur`, `fehlerort` und `eingangskegel` entfallen (auch aus `intern`). `aufgabeDaten` liest `betrifft` nicht mehr und meldet dazu nichts; ein `betrifft` in der Aufgabe stört nicht.
- `sucher(daten, antwort, optionen)` und `sucheKorrektur` suchen nach Abschnitt 2 der Spec: die erste Änderung in der Reihenfolge von `alleHinweise`, nach der die Schaltung nicht schwingt und die volle Punktzahl erreicht; sonst `null`. `weiter(ms)` und `hinweis()` bleiben. Das Ergebnis hängt nie von der Zeit ab.
- Abkürzungen nach Abschnitt 2, nur wenn sie das Ergebnis nicht ändern; `optionen.ohneAbkuerzung` schaltet sie für den Test ab.
- `bericht(aufgabe, schaltung, daten, vorgabe, fremde)` bewertet, sucht (außer mit `vorgabe`) und gibt die Korrektur getrennt vom Ergebnis an `berichtAus` weiter; `berichtAus` baut `korrektur: { text, hinweis, baustein }`. Die Punkte des Berichts sind immer die von `bewerteOhne`.
- `korrekturText` ohne den Parameter `sicher` und ohne „vermutlich“ (Texte in Abschnitt 3).
- `rueckmeldungsText` nach Abschnitt 3.
- `auswerter` bleibt in seinem Ablauf (Budget, Stücke, `offen`), nur mit der neuen Suche; den Vermerk `offen` nimmt Ticket 04 heraus.
- Kopfkommentar der Datei und die Kommentare der geänderten Funktionen beschreiben den neuen Stand.

**`web/logik/kern/logo-probe.js`**

- Kandidaten „Einzelfehler“ ohne den Ausschluss „leerer Fehlerort“; jeder Kandidat wird einmal nach Verhalten bewertet. Die Schleife „Gewählte genau bewerten“ und der Schalter `korrektur` von `bewerte` entfallen. Auswahl (`waehleProben`), Beschreibungen und Ergebnisform bleiben.

**`web/logik/editor/editor.js`, `editor.css`**

- `rueckmeldungAnzeige` und `zeichneRueckmeldung`: Kasten „Nur ein Fehler“ mit den Texten aus Abschnitt 3; der Zusatz „Zählt trotzdem …“ an den Zeilen und seine CSS-Klasse entfallen. Der Kasten erscheint überall, wo die Rückmeldung erscheint (Lernende mit „Lösung prüfen“, Versuch im Lesemodus, Modus „Bewertung prüfen“).

**Dart**

- `lib/features/logik/domain/bericht.dart`: `Korrektur` mit `text`, `hinweis`, `baustein`; `ort`, `zaehlt`, `zaehltText`, `gewinn` und `Anforderungsergebnis.durchKorrektur` entfallen.
- `lib/features/logik/domain/bewertung.dart`: `berichtText` nach Abschnitt 3.
- `lib/features/logik/data/stack_frage.dart`: Der Name eines Testfalls mit Korrektur endet auf „ (Einzelfehler)“ statt „ (mit vermuteter Korrektur)“.
- `lib/features/logik/domain/probeloesung.dart` und weitere Kommentare, die „mit Korrektursuche bewertet“ sagen.

**Maxima bleibt in diesem Ticket, wie es ist.** Tests, die Ergebnisse mit Hinweis oder die Suche zwischen JS-Kern und Maxima-Kern vergleichen, entfallen hier; der Vergleich der Bewertung ohne Hinweis bleibt und muss weiter bitgleich sein. Den Maxima-Kern räumt Ticket 03 auf.

**Tests.** Tests, die die Gutschrift über die Korrektur festhalten (`test/logik/korrektur_test.dart`, Teile von `probeloesungen_test.dart`, `bewertung_pruefen_test.dart`, `editor_rueckmeldung_test.dart`, `fremde_ein_ausgaenge_test.dart`, `werkzeuge_test.dart`, `stack_frage_test.dart`, Soll-Punkte von Gegenproben in `test/logik/beispiele/`), schreibst du auf die neue Regel um. Das ist die beschlossene Änderung, kein Abschwächen. Tests, die anderes prüfen, bleiben unverändert grün. Neu:

- Das Prüfbeispiel der Spec als Testdaten in `test/support/steinmuehle_pruefbeispiel.dart` (ohne `betrifft`) und ein Test je Zeile der Tabelle „Erwartet“ (Punkte, verletzte Anforderungen, Text der Korrektur bzw. keine).
- Für das Prüfbeispiel und für `test/logik/beispiele/muehle-band`: Jede Ein-Schritt-Änderung der Musterlösung, die nicht schwingt und Punkte kostet, hat eine Korrektur, und die Korrektur angewandt ergibt die volle Punktzahl.
- Zufallsschaltungen (`test/support/zufall.dart`): Die Punkte des Berichts sind die von `bewerteListe`; hat der Bericht eine Korrektur, erreicht die korrigierte Schaltung die volle Punktzahl; hat er keine, erreicht keine Änderung aus `alleHinweise` sie.
- Die Abkürzungen ändern das Ergebnis nicht (Zufallsschaltungen und Beispiele, mit und ohne `ohneAbkuerzung`).
- Bei mehreren Korrekturen gilt die erste der festen Reihenfolge.
- Das Beispiel aus `test/support/korrektur_beispiel.dart` (fehlende Negation am R-Eingang): Punkte nach Verhalten, die Korrektur nennt die Negation.
- Ein Pin an einem Eingang, den die Aufgabe nicht hat: Die Suche behandelt ihn als unbeschaltet, der Text nennt ihn als angeschlossen.
- Editor: der Kasten mit den drei Texten; keine Zeile „Zählt trotzdem“.

**Doku**

- `docs/design.md`: Abschnitt „Bewertung und Korrektur“ neu nach der Spec (Punkte, Einzelfehler und Suche, Abkürzungen, Rückmeldung, Probelösungen ohne Zweiteilung); die Absätze „Fehlerort“, „Leerer Fehlerort“ und die Punkteregel entfallen. Der Satz zum Fehlerort unter „Fremde Ein- und Ausgänge“, der Absatz „Lernende“ (blauer Kasten) und die Zeile zu `logo-pruef.js` in der Ordnerliste passen dazu. Die Messtabellen misst du neu (Suche im JS-Kern für muehle-band und die große Aufgabe, Probelösungen für die drei Aufgaben) und trägst die Werte ein; die Spalte „Maxima mit Hinweis“ entfällt. Liegt die große Aufgabe der bisherigen Tabelle nicht im Repository, miss mit einer selbst gebauten gleicher Größe (8 Eingänge, 16 Bausteine) und nenne sie im Kommentar des Tickets.
- `docs/requirements.md`, L2, dritter Punkt, neu: „Punkte gibt es nur für das Verhalten der abgegebenen Schaltung. Hat eine Lösung genau einen Fehler (eine fehlende oder überzählige Negation, ein falscher Bausteintyp, ein falsch angeschlossener Eingang), nach dessen Behebung sie die volle Punktzahl erreicht, nennt die Rückmeldung die Stelle; die Punkte ändert das nicht. Teilpunkte dafür vergibt die Lehrkraft beim Nachbewerten ([ADR 0009](adr/0009-punkte-nur-nach-verhalten.md)).“
- `README.md`: der Absatz zu „Lösung prüfen“ im Benutzerhandbuch (ein einzelner Fehler und was deshalb zählt) nach Abschnitt 3 der Spec.
- `GLOSSARY.md`: **Einzelfehler** neu (eine Lösung, die nach genau einer Ein-Schritt-Änderung die volle Punktzahl erreicht; auch die Art einer Probelösung). **Korrektur** neu (diese Änderung; die Rückmeldung nennt sie unter „Nur ein Fehler“, die Punkte ändert sie nicht). **Fehlerort** und **betrifft** entfallen.
- `CHANGELOG.md`: eine Zeile.

## Akzeptanz

- Alle genannten Tests grün, dazu Formatter und Analyzer.
- Außerhalb von `web/logik/kern/logo-kern.mac`, der Übersetzung nach Maxima und ihren Tests (Ticket 03), dem Feld `betrifft` im Dart-Modell und seinen Texten (Ticket 05), dem Skill (Ticket 08), `docs/adr/` und `.scratch/` beschreibt nichts mehr eine Gutschrift über eine Korrektur. Zur Kontrolle: `rg "Fehlerort|mitKorrektur|durch_korrektur|durchKorrektur|zaehlt_text|Zählt trotzdem"` findet dort nichts, und jede Fundstelle von „vermutlich“ oder „vermutet“ hat mit der Korrektur nichts zu tun.
- Im Kommentar des Tickets: die neuen Messwerte; ob die Tests mit dem Tag `maxima` gelaufen sind; was du im Browser nicht ansehen konntest. Dauert die Suche für die große Aufgabe in Node länger als 2 s, steht das dort mit der Zahl.
