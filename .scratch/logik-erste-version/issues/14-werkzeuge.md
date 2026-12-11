# 14 Werkzeuge der Logikaufgaben

Status: needs-triage
Blocked by: 05, 08, 12, 13

MCP-Werkzeuge unter `lib/features/logik/mcp/`. Vorschlag, vor dem Bau mit dem Entwickler abstimmen:
- `elektro_logik_editor`: öffnet den Editor leer, mit Entwurf der KI oder mit einer Logikaufgabe aus einer gelesenen Datei; gibt den Stand zurück.
- `elektro_logik_pruefen`: prüft eine Logikaufgabe (L2), Meldungen in Worten.
- `elektro_logik_bewerten`: bewertet eine Schaltung, Bericht mit Gegenbeispielen.
- `elektro_logik_frage`: erzeugt die STACK-Frage als Datei im Arbeitsordner (Vorlage, Aufgabentext).
- `elektro_logik_element`: erzeugt das Element als Datei im Arbeitsordner und gibt den `<iframe>`-Ausschnitt zurück.
- `elektro_logik_lesen`: gewinnt die Logikaufgabe aus einer von moocp gelesenen Frage oder Element-Datei zurück.

Arbeitsdateien im Unterordner des Plugins im Arbeitsordner (ADR 0006).
