# 03 Plugin-Gerüst: Beschreibungsdatei, MCP-Server, Entwickeln mit moocp

Status: resolved
Blocked by: 01

`plugin.json` (Name `moocp-plugin-electric`, Kurzname `elektro`, Schnittstelle, Programm, Skills `logikaufgabe`, Entwicklungsport) und MCP-Server unter `lib/core/mcp/` nach moocp E35, Vorbild: Beispiel-Plugin `../moocp/example/example-plugin/` und `../moocp-grade` (MCP mit `mcp_dart`). Port und Schlüssel aus der Umgebung, Adresse der App beim Verbindungsaufbau. Ein Werkzeug `elektro_info` (Version) als Probe. Skripte zum Bauen und zum Entwickeln mit `--plugin-entwicklung` wie bei moocp-grade.

Akzeptanz: Mit der installierten moocp-App im Entwicklungsmodus erscheint `elektro_info` und antwortet. Tests für Start, Schlüsselprüfung und Werkzeugliste.

Abnahme (2026-12-11): Plugin-Seite automatisch geprüft (Tests über MCP, gebautes Programm mit Port und Schlüssel gestartet, `elektro_info` antwortet). Der Weg über moocp mit KI-Sitzung ist nicht bestätigt: Der Versuch des Entwicklers hing ohne Antwort und wurde abgebrochen. Nachholen mit einem halbautomatischen Durchlauf (ein Klick im Dialog „Entwicklungs-Plugin anhängen“, danach ruft ein Testprogramm die Werkzeuge über moocp ohne KI auf), sobald eine sinnvolle Funktion steht.
