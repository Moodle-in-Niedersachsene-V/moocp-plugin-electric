# 05 `betrifft` aus Format, Prüfung und Einordnung entfernen

Status: ready-for-agent
Blocked by: 03

Abschnitt 5 der [Spec](../spec.md). Seit den Tickets 02 und 03 wertet kein Prüfkern `betrifft` mehr aus; hier verschwindet das Feld aus dem Dart-Modell und allem, was es beschreibt oder verlangt.

## Auftrag

- `lib/features/logik/domain/logikaufgabe.dart`: `Anforderung.betrifft` entfällt. Eine Logikaufgabe, deren Anforderungen `betrifft` tragen (Altbestand in Moodle), wird ohne Fehler gelesen; `alsJson` schreibt das Feld nicht. Prüfe, wie `Anforderung.ausJson` mit Feldern umgeht, die es nicht kennt, und halte dich für `betrifft` daran, dass es weder Fehler noch Ausgabe gibt.
- `lib/features/logik/domain/bewertung.dart`: `hinweise` (Anforderungen ohne `betrifft`) entfällt. Gibt es danach keine Hinweise mehr, entfällt auch ihr Weg durch `lib/features/logik/mcp/logik_werkzeuge.dart` (`hinweisZeilen`, der Satz in der Antwort von `elektro_logik_pruefen` und in der Beschreibung des Werkzeugs).
- `lib/features/logik/domain/aenderung.dart`: Betroffene Anforderungen findet `ordneAenderungEin` nur noch über den Namen im `ausdruck`; die Regel für Namen mit anderen Zeichen als Buchstaben, Ziffern und `_` bleibt.
- `lib/features/logik/mcp/logik_werkzeuge.dart`: `betrifft?` aus `_aufgabeBeschreibung`.
- `web/logik/editor/editor.js`: Prüfe, ob die Klasse `Entwurf` oder eine andere Stelle `betrifft` kennt; wenn ja, entfernen. Anforderungen reicht der Editor weiter unverändert durch.
- Testdaten und Tests: `betrifft` aus `test/logik/beispiele/*/aufgabe.json`, `test/support/` und den Tests; `aenderung_test.dart` und `werkzeuge_test.dart` folgen der neuen Regel. Neu: Lesen und Schreiben einer Logikaufgabe mit `betrifft` (Feld ist danach weg, kein Fehler); eine Änderung an einem Eingang nennt die Anforderungen, die ihn im `ausdruck` haben.
- `skills/elektro-logikaufgabe/references/format.md`: `betrifft` aus dem Beispiel und der Feldliste. Den übrigen Skill ändert Ticket 08.
- `docs/design.md`: Abschnitt „Änderung einordnen“ (nur noch über den Ausdruck), Tabelle der Werkzeuge (`elektro_logik_pruefen` ohne Hinweise, wenn es keine mehr gibt).
- `CHANGELOG.md`: eine Zeile.

## Akzeptanz

- `rg betrifft` findet nur noch `docs/adr/0009-punkte-nur-nach-verhalten.md`, `.scratch/`, den Lesetest für Altbestand und `skills/elektro-logikaufgabe/` außer `references/format.md` (Ticket 08).
- `elektro_logik_pruefen` meldet für die Beispiele „in Ordnung“ ohne Zusatz.
- Formatter, Analyzer, Tests grün.
