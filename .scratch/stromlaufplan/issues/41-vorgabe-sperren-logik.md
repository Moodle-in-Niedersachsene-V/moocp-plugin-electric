# 41 „Vorgabe sperren“ im Logikeditor und im Logikaufgabenformat

Status: ready-for-agent
Meilenstein: 4
Blocked by: 40
Merkmale: berührt die Logikaufgabe

## Ziel
Auch die Logikaufgabe bekommt die Option `vorgabe_gesperrt`, ohne dass sich Schaltungsformat oder Bewertung ändern.

## Umfang
- Architektur, Abschnitt 7.5 (Logikeditor); Spezifikation, Entscheidung 16 (Option kommt in beide Editoren).
- `web/logik/editor/editor.js`: Nichts wird gespeichert. Ein Baustein ist gesperrt, wenn die Option gesetzt ist und seine `id` in `ausgangsstellung.bloecke` steht; ein Pin ist gesperrt, wenn die Vorgabe dort eine Quelle hat; Negationen gesperrter Bausteine sind gesperrt; freie Pins dürfen verdrahtet werden. Beim Laden eines Stands mit gesetzter Option: fehlt oder ändert sich ein gesperrtes Teil, wird der Stand mit Meldung abgelehnt.
- Feld `vorgabe_gesperrt` (Standard falsch) im Format der Logikaufgabe: Lesen und Schreiben in `lib/features/logik/domain/logikaufgabe.dart`, die Elementdateien und Rückgabe an Lernende (Positivliste), Auswahlkästchen im Erstellmodus (`web/logik/editor/erstellen.html`).
- Dokumentation im Skill der Logikaufgabe (`skills/elektro-logikaufgabe/`, Pfad vorher prüfen).

## Abnahme
- Neuer Test `test/logik/vorgabe_sperren_test.dart`; alle bestehenden Tests laufen unverändert, besonders `logikaufgabe`-, `element_datei_test.dart`, `stack_frage_test.dart`.
- Das Verhalten ohne gesetzte Option ist unverändert; das Schaltungsformat und der Bewertungsweg ändern sich nicht.
- Logik-Suite grün (`test/skills_test.dart` eingeschlossen); `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Dies ist die einzige gewollte Verhaltensänderung des Logikeditors.
- Zu prüfen: wo das Feld im Dart-Modell der Logikaufgabe zusammen mit den Anzeigeschaltern gelesen wird, damit unbekannte Felder und Rückwärtsverträglichkeit erhalten bleiben.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
