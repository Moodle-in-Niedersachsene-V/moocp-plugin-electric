# 32 Werkzeuge pruefen und bewerten

Status: ready-for-agent
Meilenstein: 3
Blocked by: 30, 31

## Ziel
Die KI kann eine Aufgabe prüfen und eine Lösung bewerten lassen und erhält Textberichte wie bei der Logikaufgabe.

## Umfang
- Architektur, Abschnitt 8.3.
- `lib/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart`: `elektro_stromlaufplan_pruefen` und `elektro_stromlaufplan_bewerten`, gleiche Parameter wie die Logikwerkzeuge; ohne `aufgabe` wird der fertige Stand aus dem Editor genommen.

## Abnahme
- Textberichte entsprechen in Aufbau denen der Logikaufgabe.
- Test in `test/stromlaufplan/werkzeuge_test.dart` ergänzt.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Zu prüfen: Aufbau des Berichts der Logikwerkzeuge, damit die Gliederung („Kategorie“, Gegenbeispiel) vergleichbar bleibt.

## Comments
