# 02 JS-Kern, Bericht und Anzeige: Punkte nach Verhalten, Einzelfehler als Diagnose

Status: resolved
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

## Comments

Umgesetzt wie im Auftrag. Abweichungen und Beobachtungen:

- Die Suche (`sucher`) bildet die „Heilungsmenge“: jede nicht angerechnete Anforderung mit Punkten und jede nicht erfüllte Anforderung in der Hülle ihrer Voraussetzungen. Der Baustein muss in den Kegel der Ausgänge jeder dieser Anforderungen wirken (Schnitt, nicht Vereinigung wie früher); für jede verletzte „immer“-Anforderung der Menge muss die Korrektur ihr Gegenbeispiel überstehen. Mit `ohneAbkuerzung` identisches Ergebnis in allen Tests.
- `anwende` liefert nur noch `{ bl }` (`vor`/`nach` dienten allein dem Fehlerort). `bewerteOhne` heißt jetzt `bewerteListe`.
- `rueckmeldungAnzeige` liefert den Kasten als `korrektur: { titel, text, erklaerung }` (`kastenEinzelfehler`), damit die drei Texte ohne DOM testbar sind; `zeichneRueckmeldung` zeichnet ihn nur noch.
- Gestrichen: der Test „betrifft mit einem unbekannten Eingang wird gemeldet“ (`werkzeuge_test.dart`) und seine Entsprechung in `korrektur_test.dart`; `aufgabeDaten` liest `betrifft` nicht mehr und meldet dazu nichts (ersetzt durch Tests, dass ein `betrifft` nicht stört). Die Hinweis-Meldung „Anforderungen ohne betrifft“ in `Bewertung.hinweise` bleibt bis Ticket 05.
- `abnahme_test.dart` (Maxima) rechnet jetzt mit dem Prüfbeispiel statt dem Ticket-Beispiel, weil dessen Korrektur bei Budget 0 im ersten Schritt gefunden wird und es dort keine „offene“ Auswertung gibt.
- Zufallsschaltungen: Mit allen sieben Anforderungen erreicht keine Zufallsschaltung durch eine Änderung die volle Punktzahl; die Tests der Suche nehmen die Anforderungen a1, a2, a7 (jede dritte nicht schwingende Schaltung hat dann eine Korrektur).
- Entfernt aus `kern_vergleich_test.dart` (Maxima): Antworten mit Hinweis (drei Abschnitte) und der Vergleich der Suche. `test/support/maxima_bericht.dart` bewertet in Maxima ohne Hinweis und übergibt die Korrektur der JS-Suche an `berichtAus`. Die Hilfe `maximaSuchen` in `test/support/maxima.dart` ist jetzt ungenutzt (Ticket 03).
- Neu: `test/support/steinmuehle_pruefbeispiel.dart` (Prüfbeispiel der Spec); die Punkte der Tabelle „Erwartet“ stimmen alle; 221 Ein-Schritt-Änderungen der Musterlösung kosten Punkte und haben alle eine Korrektur, die zur vollen Punktzahl führt. Für `muehle-band` sind es 252.
- Vergleichsdaten erzeugt (nicht von Hand): `test/logik/vergleich/*/aufgabe.stack.xml` mit dem Generator aus `stack_frage_test.dart`, `fehler_negation_fehlt.bericht.txt/.json` mit `Bewertung`; die Lösung `fehler_negation_fehlt.json` hat jetzt 7 statt 8 Punkte.

Messungen (Node, V8, Rechner des Entwicklers; alle Ein-Schritt-Änderungen der Musterlösung, die nicht schwingen und Punkte kosten, je mit voller Suche):

| Aufgabe | Bewertung | Suche Median | Suche größte |
|---|---|---|---|
| muehle-band (4 Eingänge, 10 Bausteine), 252 Fälle | 0,2 ms | 1,2 ms | 7 ms |
| Steinmühle `test/support/steinmuehle.dart` (6/8), 267 Fälle | 0,5 ms | 2,3 ms | 30 ms |
| groß (8 Eingänge, 16 Bausteine, 300 Zustände), 648 Fälle | 1,7 ms | 80 ms (ohne Abkürzungen 0,53 s) | 1,3 s |

Die große Aufgabe liegt nicht im Repository. Ich habe sie aus dem Prüfbeispiel gebaut: dazu die Eingänge S5 (Taster Schließer) und S6 (Taster Öffner), die Ausgänge Q3 (Pumpe) und Q4, fünf weitere Anforderungen (Pumpe läuft nur mit S5 an, nur mit dem Band, S6 schaltet sie aus, Pumpe ein, Q4 nur mit Pumpe und Mühle) und die Bausteine B006 bis B012 samt Q3 und Q4 (insgesamt 16 Bausteine). Die Suche für sie dauerte in einzelnen Läufen bei hoher Last des Rechners bis 4,2 s (größte Zeit), im ruhigen Lauf 1,3 s, mehr als 2 s ist also möglich (auf einem Schulrechner bis zum Dreifachen); das Budget des Auswerters (150 ms) fängt das ab: Die Punkte stehen sofort fest, nur die Zeile „Nur ein Fehler“ kommt später. Probelösungen in Node: 17 ms, 72 ms, 1,9 s; in QuickJS: 0,4 s, 1,8 s, 42 s (muehle-band, Steinmühle, groß).

Tests: `dart format` (keine Änderung offen), `dart analyze` ohne Befunde, `dart test` grün (503 Tests, darunter die 29 mit Tag `maxima`: Maxima 5.50 unter `C:\maxima-5.50.0\bin\maxima.bat` lief, nichts übersprungen). Das neue `korrektur_test.dart` braucht in QuickJS rund drei Minuten.

Nicht im Browser angesehen: der Kasten „Nur ein Fehler“ in `zeichneRueckmeldung` (DOM, Aussehen, Platz in der Rückmeldung bei langem Text), die Rückmeldung in den drei Orten (Lösung prüfen, Versuch im Lesemodus, Modus „Bewertung prüfen“); getestet sind nur die Daten dafür (`rueckmeldungAnzeige`) und der Text der STACK-Rückmeldung.
