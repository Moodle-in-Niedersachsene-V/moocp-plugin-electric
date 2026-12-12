# 04 Editor-Modus „Bewertung prüfen“ und Werkzeuge

Status: resolved
Blocked by: 02, 03

Abschnitte 3 und 4 der [Spec](../spec.md).

## Auftrag

- Editor-Modus wie in Abschnitt 3: Durchblättern, gesperrte Schaltung mit Simulation, Bewertung rechts, Urteil („Punkte passen“ / „Sollte ☐ Punkte bekommen“, „Warum?“), eigene Lösungen (Dialog leer / Musterlösung / gezeigte Probelösung; bearbeitbar mit Rückgängig, entfernen), Übersicht mit Zuständen, „Fertig“ erst mit allen Urteilen (Grund und Sprung zur ersten offenen), Abbrechen. Tastatur vollständig.
- Werkzeug: Öffnen des Modus mit der fertigen Logikaufgabe (Schnitt: Parameter an `elektro_logik_editor` oder eigenes Werkzeug; im Ticket entscheiden, in `docs/design.md` festhalten). Beim Wiederöffnen nach einer Schemaänderung: alle Lösungen (auch eigene) neu bewerten; Urteil bleibt nur, wenn die Punkte gleich sind und zu den Soll-Punkten passen.
- `elektro_logik_editor_lesen` nach „Fertig“: je Lösung Beschreibung, Punkte, Urteil, Soll-Punkte, Begründung; die Logikaufgabe mit allen Urteilen als Gegenproben mit `punkte` (Ticket 02). Ohne Abweichung: kurz, wie bei „nur Form“.
- Interaktionsregeln in `.claude/rules/ui-*.md` beachten.

## Akzeptanz

- Tests für Werkzeug und Ergebnis (Testprogramm, nicht über eine KI-Sitzung); Editor-Logik in QuickJS testbar wie `editor_stand_test.dart`.
- Bildschirmfotos und Beschreibung in README (Lehrkraft) und `docs/design.md` (Interaktionsdesign, Werkzeuge); CHANGELOG.
- Formatter, Analyzer, Tests grün.

## Hinweise aus Ticket 03

- Schnittstelle: `LogoPruef.probeSucher(aufgabe)` → `{ weiter(ms) → fertig, ergebnis() → Liste }` im Browser nutzen (in Stücken, Editor bleibt bedienbar, Fortschritt zeigen); `LogoPruef.probeloesungen(aufgabe)` rechnet in einem Zug. Eintrag: `{ art, regel, beschreibung, schaltung (mit x/y), punkte, hoechstpunkte, angerechnet }`. Im Plugin `Pruefkern.probeloesungen` (QuickJS: Steinmühle 9,6 s, große Aufgabe 62 s) – deshalb im Editor rechnen, nicht im Werkzeug.
- Der Code der Probelösungen steckt seit Ticket 03 in `logo-pruef.js` und damit in jeder STACK-Frage und jedem Element (+ ~175 Zeilen). Lernende brauchen ihn nie: so aufteilen, dass er nur im Erstellmodus/Modus „Bewertung prüfen“ geladen wird, und die Vergleichsdaten `test/logik/vergleich/*/aufgabe.stack.xml` wieder erzeugen.
- Beschreibung der Teillösung: Bleiben Bausteine des entfernten Ausgangs stehen, weil ein anderer Ausgang sie nutzt (Rückführung über den Flipflop), stimmt „fehlt, nur der Rest ist gebaut“ nicht ganz. Dann etwa „Q2 Mühle ist nicht angeschlossen“; sonst wie bisher.
- Die Auswahlnummer `regel` wird der Lehrkraft nicht gezeigt.

## Comments

- Umgesetzt: Modus „Bewertung prüfen“ in `web/logik/editor/editor.js` (Option `modus: 'bewertung'`), Seite `bewertung.html`, Logik der Lösungen und Urteile in `bewertung-pruefen.js` (QuickJS-testbar), Werkzeug `elektro_logik_bewertung_pruefen`, Antworten von `elektro_logik_editor_lesen` (offen, nach „Fertig“ mit und ohne Abweichung), `BewertungPruefenErgebnis` in der Domäne. Tests: `test/logik/bewertung_pruefen_test.dart`. Bildschirmfoto `docs/images/editor-bewertung.png` (Szene `bewertung` in `docs/images/quelle/`).
- Entscheidungen (Gründe in `docs/design.md`, Abschnitt „Modus „Bewertung prüfen““): eigenes Werkzeug statt Parameter; Lesen bleibt `elektro_logik_editor_lesen`. Die Urteile sind das einzige Gedächtnis (Gegenproben mit `punkte`, Name = Beschreibung + Urteil): Beim Wiederöffnen sind sie Lösungen, eine neu berechnete Probelösung mit gleichem Aufbau übernimmt das Urteil, übrige bleiben eigene Lösungen. Ein Urteil bleibt nur, wenn die Punkte gleich sind und zum Soll passen.
- Der Code der Probelösungen steht in `web/logik/kern/logo-probe.js` (erweitert `LogoPruef`) und ist nicht mehr in STACK-Frage und Element; die Vergleichsdaten `aufgabe.stack.xml` sind neu erzeugt. Teillösung: „Q2 Mühle ist nicht angeschlossen“, wenn der Baustein vor dem Ausgang stehen bleibt (Steinmühle); sonst wie bisher.
- Nicht im Browser einer Lehrkraft erprobt, nur in Chrome ohne Fenster (Skript mit Tastatur, Übersicht, eigener Lösung, Urteil, Fertig, Wiederöffnen). Der Skill (Ticket 05) kennt das neue Werkzeug noch nicht.
