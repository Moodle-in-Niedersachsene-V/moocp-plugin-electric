# 12 Editor-Herauslösung E2: verlauf.js und seiten.js

Status: ready-for-agent
Meilenstein: 2
Blocked by: 11
Merkmale: berührt die Logikaufgabe

## Ziel
Rückgängig/Wiederholen und die Seitenverwaltung sind als gemeinsame Klassen verfügbar, ohne dass sich der Logikeditor ändert.

## Umfang
- Architektur, Abschnitt 7.1, Schritt E2.
- `web/gemeinsam/editor/verlauf.js`: Klasse `Verlauf` (`merke`, `verbuche`, `buche`, `vergiss`, `rueckgaengig`, `wiederholen`, `kann…`, `MAX_VERLAUF`) über zwei Rückrufe `momentaufnahme`/`stelleWieder`.
- `web/gemeinsam/editor/seiten.js`: Klasse `Seiten` ohne die `schalter`-Methoden, die in einer Logik-Unterklasse bleiben.
- `web/logik/editor/editor.js`: `Modell` behält seine Methodennamen als Einzeiler-Delegationen; die Schnittstelle von `LogoEditor._modell` bleibt unverändert.

## Abnahme
- Die Tests der Logikaufgabe laufen unverändert: `test/logik/editor_stand_test.dart`, `editor_nummern_test.dart`, `test/werkzeuge_test.dart`.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.
- Falls sich die Klasse `Seiten` mit Verschlusszustand aus ungelesenen Teilen von `starte` verfängt: anhalten und Ticket teilen (Architektur, Abschnitt 10, Punkt 2).

## Comments
