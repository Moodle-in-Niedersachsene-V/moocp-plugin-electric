# 03 Plugin-Gerüst: Beschreibungsdatei, MCP-Server, Entwickeln mit moocp

Status: ready-for-agent
Blocked by: 01

`plugin.json` (Name `moocp-plugin-electric`, Kurzname `elektro`, Schnittstelle, Programm, Skills `logikaufgabe`, Entwicklungsport) und MCP-Server unter `lib/core/mcp/` nach moocp E35, Vorbild: Beispiel-Plugin `../moocp/example/example-plugin/` und `../moocp-grade` (MCP mit `mcp_dart`). Port und Schlüssel aus der Umgebung, Adresse der App beim Verbindungsaufbau. Ein Werkzeug `elektro_info` (Version) als Probe. Skripte zum Bauen und zum Entwickeln mit `--plugin-entwicklung` wie bei moocp-grade.

Akzeptanz: Mit der installierten moocp-App im Entwicklungsmodus erscheint `elektro_info` und antwortet. Tests für Start, Schlüsselprüfung und Werkzeugliste.
