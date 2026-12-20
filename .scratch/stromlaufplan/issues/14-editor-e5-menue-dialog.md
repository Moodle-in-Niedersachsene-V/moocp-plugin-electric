# 14 Editor-Herauslösung E5: menue.js und dialog.js

Status: ready-for-agent
Meilenstein: 2
Blocked by: 13
Merkmale: berührt die Logikaufgabe, riskant

## Ziel
Menüs, Kontextmenüs und Dialoge sind als Klassen `Menue` und `Dialog` gemeinsam nutzbar.

## Umfang
- Architektur, Abschnitt 7.1, Schritt E5.
- `web/gemeinsam/editor/menue.js`: `baueMenue`, `oeffneMenue`, `schliesseMenue`, `kontextmenue` als Klasse `Menue(wurzel, kennung, aufraeumer)`.
- `web/gemeinsam/editor/dialog.js`: `oeffneDialog`, `schliesseDialog`, `frage` als Klasse `Dialog(wurzel)`.
- `web/logik/editor/editor.js` entsprechend umgestellt.

## Abnahme
- Browser-Checkliste aus Ticket 10 durchgespielt (Menü per Maus und Tastatur, Dialog, Kontextmenü), Ergebnis in der Checklistendatei festgehalten; nicht ausgeführte Punkte werden ausdrücklich als nicht geprüft gemeldet.
- Die Tests der Logikaufgabe laufen unverändert.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- Für diesen Schritt gibt es keinen automatischen Beweis (Architektur, Abschnitt 10, Punkt 2): verfängt sich der Code in Zustand aus `starte`, anhalten und das Ticket teilen.
- Dokument-Hörer des Menüs werden über den Aufräumer-Mechanismus registriert, wie in Ticket 16 verlangt.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
