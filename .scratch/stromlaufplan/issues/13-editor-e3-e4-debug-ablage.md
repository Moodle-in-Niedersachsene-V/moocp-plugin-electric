# 13 Editor-Herauslösung E3 und E4: debug.js und reiner Teil von ablage.js

Status: ready-for-agent
Meilenstein: 2
Blocked by: 12
Merkmale: berührt die Logikaufgabe

## Ziel
Fehlerprotokoll, Debug-Ausgabe und die reinen Stand-Umwandlungen liegen in gemeinsamen Dateien.

## Umfang
- Architektur, Abschnitt 7.1, Schritte E3 und E4.
- `web/gemeinsam/editor/debug.js`: `letzteFehler`, `merkeFehler`, `schwaerzeSchluessel`, `debugJson`, `versuche`, `debugKnopfSichtbar`, Konstanten. Der seitenweite Fehler-Hörer (`error`, `unhandledrejection`) bleibt seitenweit und wird so abgesichert, dass zwei Editor-Dateien ihn nicht doppelt installieren (Architektur, Abschnitt 7.0, erste Tabellenzeile).
- `web/gemeinsam/editor/ablage.js` (reiner Teil): `standAlsText`, `standAlsSkript`, `seiteAlsHtml` mit den Markern als Parameter. `standErzeugen` und `standLesen` bleiben in der Logikdatei.
- `web/logik/editor/editor.js` entsprechend umgestellt.

## Abnahme
- Die Tests der Logikaufgabe laufen unverändert: `test/logik/editor_debug_test.dart`, `editor_stand_test.dart`.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- `editor_debug_test.dart` liest `editor.js` als Text (um Zeile 175): vor dem Verschieben prüfen, was er behauptet, und die Behauptung erhalten. Der Test selbst darf nicht geändert werden.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
