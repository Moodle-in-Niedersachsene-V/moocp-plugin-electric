# 36 STACK-Frage

Status: resolved
Meilenstein: 4
Blocked by: 35, 32

## Ziel
Aus einer Stromlaufplanaufgabe wird eine bewertete STACK-Frage mit Fingerabdruck als `ans1`.

## Umfang
- Architektur, Abschnitt 8.4 (Frage), Abschnitt 6 (`ans1`) und Abschnitt 7.3 (STACK-Testeingaben); Spezifikation, Entscheidungen 1 und 2.
- `lib/features/stromlaufplan/data/plan_stack_bloecke.dart`, `plan_stack_frage.dart`, `plan_stack_ablage.dart` (Marker `ELEKTRO_STROMLAUFPLANAUFGABE`), `lib/features/stromlaufplan/domain/plan_frage_daten.dart`, `plan_abnahme.dart`.
- Erste Zeile der Fragenvariablen `/* ELEKTRO_STROMLAUFPLANAUFGABE json */`, danach der Text von `logo-abnahme.mac` unverändert, dann `lk_schluessel`, `lk_kennung`, `lk_hoechst`, `lk_muster` (Fingerabdruck der Musterlösung); dieselben Variablennamen wie bei der Logikfrage. Eingaben `ans1` (algebraisch, Fingerabdruckliste), `ans2` (Zeichenkette, Schaltungs-JSON), `ans3` (Zeichenkette, `punkte;z;text`). Testfälle: Musterlösung, leerer Plan, jede Gegenprobe, „Auswertung gehört nicht zur Schaltung“; `ans2` in Testfällen bleibt `"{}"`, `ans3` wird mit neu gerechnetem Hash gekürzt.
- Werkzeug `elektro_stromlaufplan_frage` in `lib/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart`.
- Was Lernende erreicht (`editorAufgabe`, Positivliste): Titel, Text, `betriebsmittel`, `beschriftung`, `vorgabe_gesperrt`, `anzeige`, Vorgabe, Anforderungszeilen mit Ausdrücken/Regeln und Punkten (Texte nur mit Rückmeldung), Musterlösung nur mit ihrem Schalter, Gegenproben nie.

## Abnahme
- Neue Tests `test/stromlaufplan/plan_stack_frage_test.dart` und `test/stromlaufplan/plan_frage_abnahme_test.dart` (Tag `maxima`: `lk_abnahme` akzeptiert die Fingerabdruckliste; ohne Maxima wird das gemeldet).
- Keine Testfälle gehen wegen der 255-Zeichen-Grenze verloren.
- `einbettung_test.dart` prüft den erzeugten eingebetteten Code; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Zuständig für diesen Schritt ist auch die Größenkontrolle der Frage (Architektur, Abschnitt 10, Punkt 3); gemessen wird in Ticket 44.
- Dieses Ticket und die Tickets 37 und 38 ändern dieselbe Werkzeugdatei und laufen deshalb nacheinander.

## Comments

- Stand: `lk_abnahme` nimmt die Fingerabdruckliste unverändert an; Maxima nimmt alle Testfälle der drei Beispiele an und weist je zwölf Fälschungen ab. Das Werkzeug verlangt `vorlage`; einen Parameter `datei` haben die Planwerkzeuge nicht. Die Musterlösung steht wie bei der Logikfrage immer in der allgemeinen Rückmeldung (Moodle zeigt sie nach den Überprüfungsoptionen des Tests). Größe: 924 bis 938 KB je Frage, etwa das 2,1-Fache einer Logikfrage, weil der ganze Editor (auch `hilfe.js` und `aufgabenkopf.js`) im Fragetext und eine zweite Fassung in der Rückmeldung steckt. Nicht geprüft: Import nach Moodle, der Editor in einem echten STACK-Block.
