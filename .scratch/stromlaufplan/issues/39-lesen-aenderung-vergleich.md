# 39 Werkzeug lesen, Änderungseinordnung, Vergleich

Status: resolved
Meilenstein: 4
Blocked by: 38, 28

## Ziel
Die KI kann ein Stromlaufplan-Element oder eine -Frage lesen und eine Änderung einordnen.

## Umfang
- Architektur, Abschnitt 8.3, 8.4 (Änderungseinordnung) und 5.3 (`vergleiche`).
- `web/stromlaufplan/kern/plan-pruef.js`: `PlanPruef.vergleiche(aufgabe, a, b)` als Produktsuche zweier Maschinen über dieselben Quellen mit Ergebnis gleich, verschieden mit Spur oder unbestimmt am Limit.
- `lib/features/stromlaufplan/domain/plan_aenderung.dart`: `ordnePlanAenderungEin` mit `NurForm` (Titel, Texte, `anzeige`, Positionen, die `strukturSchluessel` gleich lassen, Versatz von Beschriftungen, freier Text), `SchaltungGeaendert` (Struktur von Vorgabe oder Musterlösung, Anforderungszeilen, Gegenproben, `beschriftung`, `vorgabe_gesperrt`), `BetriebsmittelGeaendert` (Liste geändert, mit den Anforderungszeilen, die einen geänderten Eintrag nennen).
- `lib/features/stromlaufplan/domain/plan_netzliste.dart`, `plan_aufbauvergleich.dart`: Netzliste und Aufbauvergleich (nur im Dart-Teil, Regeln aus Abschnitt 8.5: „im Zweifel verschieden“).
- Werkzeug `elektro_stromlaufplan_lesen` in `lib/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart` (liest Frage oder Element zurück, wie das Logikwerkzeug).

## Abnahme
- Neuer Test `test/stromlaufplan/plan_aenderung_test.dart`: jede der drei Einordnungen, Formänderung lässt den Strukturschlüssel gleich.
- `einbettung_test.dart` bleibt grün; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- `PlanPruef.vergleiche` und die Netzliste sind in der Architektur genannt, aber keinem früheren Ticket zugeordnet; sie entstehen hier.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments

- Abweichung: Eingeordnet wird nach dem Fingerabdruck, nicht nach einem Strukturschlüssel. Ein verschobenes Bauteil ändert den Fingerabdruck und gilt deshalb als „Schaltung geändert“; der Verhaltensvergleich klärt dann, dass sich nichts geändert hat. Strenger als das Ticket, nie großzügiger. Der Vergleich sieht nur Verhalten: „ohne Sicherung“ ist gegen die Musterlösung „gleich“; den Unterschied meldet die Aufgabenprüfung über die Formregeln. Nicht geprüft: der Editor mit `datei` im echten Browser.
