# 31 Editor-Werkzeuge und Erstellseite

Status: resolved
Meilenstein: 3
Blocked by: 16, 22, 29

## Ziel
Die KI kann den Stromlaufplan-Editor öffnen, lesen und ändern, mit demselben Standnummer-Protokoll wie bei der Logikaufgabe.

## Umfang
- Architektur, Abschnitt 8.3 (Werkzeuge, Editor-Dienst), Abschnitt 8.1 (`plan_editor.dart`, `stromlaufplan_werkzeuge.dart`).
- `lib/features/stromlaufplan/data/plan_editor.dart` (Gegenstück zu `LogikEditor`, Seite `stromlaufplan/editor/erstellen.html`), `lib/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart` (`StromlaufplanWerkzeuge implements Lebenszyklus`) mit `elektro_stromlaufplan_editor`, `elektro_stromlaufplan_editor_lesen`, `elektro_stromlaufplan_editor_aendern` und den Parametern und der Arbeitsordnerbehandlung wie bei den Logikwerkzeugen.
- `web/stromlaufplan/editor/erstellen.html`: lokale Seite mit `erstellseite.js`; lädt die gemeinsamen Dateien, `ausdruck.js`, `auswertung.js`, `erkundung.js`, `plan-bibliothek.js`, `plan-sim.js`, `plan-pruef.js`, `symbole.js`, `modell.js`, `leitungen.js`, `editor.js`, `plan.css`; Stromlaufplan-`hilfe.js` als Hilfetexte der Seite (`web/stromlaufplan/editor/hilfe.js`).
- `lib/werkzeuge.dart` liefert beide Werkzeuglisten und einen kombinierten Lebenszyklus (`MehrereLebenszyklen` in `lib/core/mcp/lebenszyklus.dart`, ruft beide auf).
- Jedes Feature besitzt seine eigene `EditorDienst`-Instanz; es kann je Feature ein Editor offen sein.

## Abnahme
- Öffnen, Lesen und Ändern mit Standnummer funktionieren; beide Features enden mit dem Profil sauber.
- Neuer Test `test/stromlaufplan/werkzeuge_test.dart`; `test/werkzeuge_test.dart` erweitert (Liste der Werkzeuge, Lebenszyklus); `test/core/web/editor_dienst_test.dart` bleibt unverändert grün.
- Die Logikwerkzeuge verhalten sich unverändert.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Verworfen: ein gemeinsamer Editor-Dienst (würde Logikcode anfassen).
- Die Erstellseiten sind die einzigen Stellen, die mit dem Plugin sprechen; sie werden nie eingebettet.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.
- Zu prüfen: ob die Logik-Seite `erstellen.html` seit Ticket 16 `erstellseite.js` schon nutzt; die Plan-Seite folgt demselben Muster.

## Comments

- Stand: Die Werkzeuge haben noch keinen Parameter `datei` (Arbeitsordner kommt mit den Einsatzorten, Tickets 36 bis 39). Etwa 40 Zeilen sind aus den Logikwerkzeugen kopiert (Editor bei Bedarf anlegen, Anleitungssätze, Auswertung der Änderungsergebnisse); zusammenführen in Ticket 35.
