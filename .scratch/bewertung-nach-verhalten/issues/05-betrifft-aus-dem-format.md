# 05 `betrifft` aus Format, Prüfung und Einordnung entfernen

Status: done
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

## Comments

Umgesetzt wie im Auftrag. `Anforderung.ausJson` liest nur bekannte Felder, ein `betrifft` im Altbestand wird also ohne Fehler übergangen und von `alsJson` nicht geschrieben; neuer Test `test/logik/logikaufgabe_test.dart`. `Bewertung.hinweise` und der ganze Weg der Hinweise in `logik_werkzeuge.dart` sind weg (`_pruefeAufgabe` gibt nur noch die Meldungen), `elektro_logik_pruefen` antwortet für die Beispiele mit einer Zeile ohne Zusatz (Test in `werkzeuge_test.dart`, auch für Altbestand mit `betrifft`). `ordneAenderungEin` findet Anforderungen nur über den Namen im `ausdruck`. In `editor.js` kam `betrifft` nicht vor. `betrifft` entfernt aus den Beispielaufgaben, `steinmuehle.dart`, `korrektur_beispiel.dart`, `probeloesungen_test.dart`, `format.md`, `docs/design.md`, CHANGELOG. Der Test „ein betrifft in der Aufgabe ändert nichts“ in `korrektur_test.dart` setzt jetzt `betrifft` und vergleicht mit der Aufgabe ohne. `test/logik/vergleich/*/aufgabe.stack.xml` mit dem Generator aus `stack_frage_test.dart` neu erzeugt (nicht von Hand): Die eingebettete Aufgabe trägt kein `betrifft` mehr. Die Dateien `*.json` mit LF-Zeilenenden sind LF geblieben; die Dart-Dateien `logikaufgabe.dart`, `bewertung.dart`, `aenderung.dart`, `logik_werkzeuge.dart`, `steinmuehle.dart`, `probeloesungen_test.dart`, `werkzeuge_test.dart`, `korrektur_test.dart` sind im Repository schon mit CRLF eingecheckt und behielten es.
