# 30 Aufgabenprüfung und Teillösungen

Status: ready-for-agent
Meilenstein: 3
Blocked by: 29

## Ziel
Eine Aufgabe wird vor der Veröffentlichung auf Sinn und Vollständigkeit geprüft, und Teillösungen werden als Fakten erzeugt.

## Umfang
- Architektur, Abschnitt 8.3 (Liste der Prüfungen in `pruefen`) und Abschnitt 5.3 (Teillösungen).
- `lib/features/stromlaufplan/domain/plan_bewertung.dart`: `pruefeAufgabe`, `teilloesungen`, `berichtText`, spiegelbildlich zu `Bewertung.pruefeAufgabe` der Logik. Prüft: eindeutige `id`, reservierter Name `stabil`, bekannte `setzt_voraus`, entschiedene `anzeige`-Schalter, Vorgabe und Musterlösung vorhanden und gültig, leerer Plan ergibt 0 Punkte, unveränderte Vorgabe ergibt 0 Punkte, Musterlösung volle Punkte und ohne Formverstöße, Gegenproben mit genau `punkte`, Anlaufregel je `leuchte`/`motor*` außer bei `anlaufschutz: false`, die Formzeilenprüfungen aus Abschnitt 5.2, und als Tatsache (nicht blockierend) „keine Anforderung der Kategorie Sicherheit“.
- Teillösungen: die Musterlösung ohne das Hauptsymbol je eines `schuetz`/`leuchte`/`motor*` der Aufgabe, als Abgabe bewertet.

## Abnahme
- Neuer Test `test/stromlaufplan/plan_bewertung_test.dart` mit je einem Fall pro Prüfpunkt (auf Basis der Beispiele aus Ticket 03).
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Textberichte für Lehrkräfte wie bei der Logikaufgabe; Fakten statt Meldungen für Teillösungen.

## Comments
