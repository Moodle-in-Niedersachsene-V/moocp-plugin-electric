# Changelog

Eine Überschrift je nennenswerter Änderung, nach Versionen gruppiert. Details stehen in der Git-Historie.

## Unveröffentlicht

- Dart-Projekt angelegt
- QuickJS eingebunden (JsEngine)
- Plugin-Gerüst: `plugin.json`, MCP-Server für moocp, Werkzeug `elektro_info`, Skripte zum Bauen und Entwickeln
- Baukasten für Logikaufgaben übernommen (Prüfkerne, Editor, Beispiele, Vergleichsdaten)
- Prüfkern über QuickJS: Aufgaben prüfen und Lösungen bewerten, Bericht mit Gegenbeispielen
- Logikaufgabe und Antwort nach Maxima übersetzen (ohne Maxima-Prozess), dazu Testhilfe zum Aufruf von Maxima
- Lokaler Webserver und Editor im Browser: Entwurf vom Plugin holen, „Fertig – an die KI geben“ oder „Abbrechen“ zurücksenden
- Kerntests: JS-Kern gegen Maxima-Kern bitgleich, Orakeltests mit Zufallsschaltungen (Tag `maxima`, ohne Maxima übersprungen)
