# 11 Editor-Herauslösung E1: dom.js

Status: ready-for-agent
Meilenstein: 2
Blocked by: 10
Merkmale: berührt die Logikaufgabe

## Ziel
Die DOM- und SVG-Bausteine des Logikeditors liegen in einer gemeinsamen Datei, die auch ohne Browser (Druck) arbeitet.

## Umfang
- Architektur, Abschnitt 7.1, Schritt E1.
- `web/gemeinsam/editor/dom.js`: `SVG_NS`, `ohneDom`, `ohneBrowser`, `xmlText`, `DruckKnoten`, `bauen`, `h`, `s`, `fange`, `pfad`, `druckSvg` (Stil als Parameter).
- `web/logik/editor/editor.js`: übernimmt die Namen am Anfang aus `EditorTeile.dom`, Rumpf bleibt.
- Dateilisten wie in Ticket 10 ergänzen (eine einzige Dart-Liste; Seiten `erstellen.html`, `szene.html`).

## Abnahme
- Die Papierfassung (Druckdateien) ist byte-identisch zu vorher.
- Die Tests der Logikaufgabe laufen unverändert: `test/logik/druck_fassung_test.dart`, `editor_*_test.dart`, `stack_frage_test.dart`, `element_datei_test.dart`.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- Der SVG-Namensraum wird nie ausgeschrieben; er kommt aus `SVG_NS()` (Architektur, Abschnitt 7.3).
- Die Dateien dürfen weiterhin nur an die Funktionsweise von `pruefeCode` stoßen: keine verbotenen Wörter.

## Comments
