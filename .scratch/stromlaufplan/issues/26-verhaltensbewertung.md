# 26 Verhaltensbewertung

Status: resolved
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

- Messung der Suche (`test/stromlaufplan/messung_suche_test.dart`, Tag `messung`, 2026-12-20, ein Rechner, Schätzwerte): Die drei Beispiele haben 9 bis 38 Zustände und brauchen in QuickJS 8 bis 34 ms, in Node unter 10 ms. Der ungünstigste Plan mit 10 Quellen (je 5 Setz- und Rücksetzschalter, dazu Haltekreise) hat bei 5, 7, 10, 12 Haltekreisen 3125, 5825, 15125, 31317 Zustände und braucht in QuickJS 4,1 s, 9,8 s, 36 s, 87 s (1,3 bis 2,8 ms je Zustand), in Node 0,25 s, 0,5 s, 1,9 s, 4,4 s; mit 15 Haltekreisen sind es 90245 Zustände und in Node 16 s, in QuickJS hochgerechnet über 4 Minuten. Fazit: Die Grenze von 10 Quellen hält die Zustandszahl bei Aufgaben dieser Art im Rahmen, aber die Quellenzahl allein schützt nicht, denn die Zustände wachsen auch mit den Speichergliedern des Plans, und 100000 Zustände sind in QuickJS rund fünf Minuten; GRENZE und Quellenzahl sind deshalb nicht geändert, die Lehrkraft-Seite sollte die weiterlaufende Suche (`laufe`) nutzen und die synchrone Prüfung nur für kleine Pläne.
