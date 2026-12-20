# 10 Editor-Herauslösung E0: Verdrahtung, grund.js, Browser-Checkliste

Status: ready-for-human (umgesetzt; offen: Checkliste im Browser durchspielen)
Meilenstein: 2
Merkmale: berührt die Logikaufgabe, riskant

## Ziel
Der Mechanismus, mit dem gemeinsame Editor-Dateien vor `editor.js` geladen werden, steht, die ersten Hilfsfunktionen liegen in `grund.js`, und für die nicht automatisch prüfbaren Schritte gibt es eine geschriebene Browser-Checkliste mit einem Ausgangslauf.

## Umfang
- Architektur, Abschnitt 7.1 (Schritt E0) und Abschnitt 6 (Verdrahtung).
- `web/gemeinsam/editor/grund.js` (global `EditorTeile`): `raster`, `begrenze`, `klemme`, `textBreite`, `klon`, `einzeilig`, `formatiereJson`, `dateiname`, ein einziger Kennungszähler `EditorTeile.naechsteKennung()` (Architektur, Abschnitt 7.0, Zeile `instanzZaehler`).
- `lib/features/logik/data/stack_quellen.dart`: `StackQuellen.editor` liefert die gemeinsamen Dateien in Reihenfolge vor `editor.js`; `StackQuellen.editorCss` liefert `teile.css` vor `editor.css` (Datei `teile.css` darf hier schon leer entstehen). Die Liste der gemeinsamen Dateien soll nur einmal in Dart stehen.
- `web/logik/editor/editor.js`: holt die Hilfen aus `EditorTeile` und benutzt denselben Zähler.
- `web/logik/editor/erstellen.html` und `docs/images/quelle/szene.html`: Skript-Tags für die neuen Dateien.
- `web/logik/editor/editor.js` nur umstellen; kein Verhalten ändern.
- Browser-Checkliste in `.scratch/stromlaufplan/` (Dateiname z. B. `editor-checkliste.md`): Bauteil setzen, verdrahten, Rückgängig und Wiederholen, Zoom, Menü per Maus und Tastatur, Dialog, Datei, Zwischenablage, Simulation, Lösung prüfen, Seitenwechsel, Fertig; im echten Erstellmodus und in einem erzeugten Element.

## Abnahme
- Der eingebettete Code einer Logikfrage besteht weiterhin `pruefeCode`.
- Checkliste einmal als Ausgangslauf durchgespielt, Ergebnis in der Datei festgehalten (oder offen gelassen und ausdrücklich als nicht ausgeführt gemeldet, falls kein Browserlauf möglich ist).
- Die Tests der Logikaufgabe laufen unverändert: alle `test/logik/editor_*_test.dart`, `stack_frage_test.dart`, `element_datei_test.dart`, `druck_fassung_test.dart`.
- GLOSSARY-/Doku-Änderungen entfallen hier.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- `stack_bloecke.dart`, `element_datei.dart`, `druck_fassung.dart` und alle Tests, die `quellen.editor` benutzen, dürfen nicht angepasst werden müssen.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.
- Schritt ist „Code verschieben, unter denselben lokalen Namen wieder importieren“.

## Comments
