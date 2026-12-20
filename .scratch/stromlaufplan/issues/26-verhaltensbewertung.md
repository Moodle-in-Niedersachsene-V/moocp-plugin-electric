# 26 Verhaltensbewertung

Status: ready-for-agent
Meilenstein: 3
Blocked by: 09, 24, 25

## Ziel
Eine Stromlaufplanaufgabe wird nach Verhalten bewertet: Anforderungen, Gegenbeispiele, Bericht und Punkte.

## Umfang
- Architektur, Abschnitt 5.1 und 5.3; Format der Aufgabe aus Abschnitt 1.2; Spezifikation, Entscheidungen 18 bis 22.
- `web/stromlaufplan/kern/plan-pruef.js` (`PlanPruef`): Maschine für `ElektroErkundung` über `PlanSim`; Eingänge in der Reihenfolge von `betriebsmittel` (Taster, Schalter, Not-Halt, Grenztaster, Näherungsschalter, Schutzorgane, je Zeitrelais eine Zeitquelle); Beobachtungsgrößen nach Tabelle 5.1 inklusive `oeffner(X)`/`schliesser(X)`, `rechts`, `links`, `stern`, `dreieck`, reserviertem Namen `kurzschluss`; vorhandene Sprache unverändert (`nicht`, `und`, `oder`, `->`, `vorher()`, `steigt()`, `faellt()`, `immer`/`erreichbar`, `setzt_voraus`, „Bedingung muss eintreten“); Gegenbeispiel mit `start`, `ablauf` und `gegenbeispiel`-Zeilen; Punkte und Bericht in der Form des Logikberichts; erste Zeile bleibt das eingebaute `stabil`; `hinweise` für fehlende oder abweichende Betriebsmittel und Diagnosen; `GRENZE` 100000 Zustände; Aufgabenprüfung lehnt mehr als 10 Quellen ab (Meldung „Mehr als 10 Betätigungen und Schutzorgane: Die Prüfung wird zu langsam.“); kein Einzelfehler-Suchlauf in v1 (`korrektur` fehlt im Bericht).
- Messung der Suchzeit mit den Beispielen aus Ticket 03 und einem ungünstigsten Plan mit 10 Quellen; Ergebnis als Kommentar unter diesem Ticket, das Limit bestätigt oder korrigiert.

## Abnahme
- Neue Tests `test/stromlaufplan/verhalten_test.dart` und `test/stromlaufplan/bedingung_test.dart` (Beispiele aus 03: richtige Lösung volle Punkte, falsche mit Gegenbeispiel, leerer Plan 0 Punkte, schmeichelhafter Plan nicht großzügiger als ein Mensch, ohne Verriegelung verliert Sicherheit).
- Ergebnis unabhängig von der Reihenfolge der Eingabefelder.
- `einbettung_test.dart` deckt `plan-pruef.js` ab; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Die Bewertung bleibt algorithmisch; keine Sonderfälle für eine beobachtete Lösung oder Aufgabe (`.claude/rules/project.md`, `docs/adr/0009-punkte-nur-nach-verhalten.md` vorher lesen).
- Architektur, Abschnitt 10, Punkt 10: Das Limit von 10 Quellen ist eine Schätzung; hier messen.
- Zeit wird nicht als Sekundenvergleich bewertet, nur als Ereignis (Spezifikation, Entscheidung 19).
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
