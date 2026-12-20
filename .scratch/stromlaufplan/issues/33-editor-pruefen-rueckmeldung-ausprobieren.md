# 33 Editor: Lösung prüfen, Rückmeldung, Ausprobieren, Formverstöße auf der Musterlösung-Seite

Status: ready-for-agent
Meilenstein: 3
Blocked by: 22, 28, 31

## Ziel
Lernende können ihre Lösung prüfen lassen und sehen die Rückmeldung nach Kategorien; die Lehrkraft sieht Formverstöße der Musterlösung sofort.

## Umfang
- Architektur, Abschnitt 7.2 („Pages“, „Student mode, read-only mode, Nachbewerten“) und Abschnitt 5.3 (Rückmeldung).
- `web/stromlaufplan/editor/editor.js`: „Lösung prüfen“ über `PlanPruef` im Browser; Rückmeldeliste im Stil von `rueckmeldungAnzeige`, nach `kategorie` gruppiert; eine Formzeile listet ihre Verstöße, ein Klick darauf wählt die betroffenen Symbole aus; Seite „Ausprobieren“ gehört nicht zur Aufgabe; Seite „Musterlösung“ zeigt Formverstöße live, sobald `PlanPruef` geladen ist; Optionen `nurLesen`, `sperre()` und „Nachbewerten“ wie beim Logikeditor; Rückmeldung nur mit `anzeige.feedback` oder wenn für die Lehrkraft gesperrt.
- Sicherstellen, dass die neue Seite `web/stromlaufplan/editor/erstellen.html` alles Nötige lädt.

## Abnahme
- Neuer Test `test/stromlaufplan/rueckmeldung_test.dart` (Ansichtsmodell, QuickJS).
- Browser-Checkliste (Planeditor): Lösung prüfen, Rückmeldung anklicken, Ausprobieren, Formverstöße auf der Musterlösung-Seite, Studierenden- und Lesemodus.
- `einbettung_test.dart` bleibt grün; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.
- Die Bewertung ist ein Hinweis, ob Lernende auf dem richtigen Weg sind (Spezifikation, Entscheidung 21).

## Comments

- Aus Ticket 28: `PlanPruef.auswertungText` schreibt als Rückmeldungstext bisher nur „Nicht erfüllt: …“ und die Sätze zu „kann nicht geprüft werden“ und „schwingt“. Hier entscheiden, was Lernende im Test lesen sollen (Formverstöße mit Bauteil, Gegenbeispiel), in den 900 Zeichen, die `bereinigeText` lässt.
