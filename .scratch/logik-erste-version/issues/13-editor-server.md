# 13 Lokaler Webserver und Editor für Lehrkräfte

Status: ready-for-agent
Blocked by: 03, 04

`lib/core/web/`: `HttpServer` auf `127.0.0.1`, freier Port, Zufallsschlüssel in der Adresse, Anfragen ohne Schlüssel abgelehnt, liefert Dateien aus `web/` aus, öffnet den Standardbrowser (Windows, Linux, macOS). Für die Logikaufgaben: `erstellen.html` bekommt den Entwurf vom Server statt aus `entwurf.js` und sendet mit „Fertig – an die KI geben“ und „Abbrechen“ zurück; die Seite zeigt danach, dass sie sich schließen lässt. Ein offener Aufruf endet mit Fertig, Abbruch in der Seite, Abbruch durch die KI oder einem neuen Aufruf (ADR 0002, Design „Editor für Lehrkräfte“). Server endet, wenn kein Editor offen ist.

Akzeptanz: Tests mit HTTP-Client für Schlüssel, Rückgabe, Abbruch, Ersetzen; `entwurf.js`-Weg und Download-Ordner entfallen.
