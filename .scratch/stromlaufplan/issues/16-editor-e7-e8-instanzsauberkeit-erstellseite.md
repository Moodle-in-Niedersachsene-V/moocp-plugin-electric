# 16 Editor-Herauslösung E7 und E8: Instanzsauberkeit, erstellseite.js

Status: ready-for-agent
Meilenstein: 2
Blocked by: 15
Merkmale: berührt die Logikaufgabe, riskant

## Ziel
Mehrere Editoren können unabhängig auf einer Seite laufen, und das Standnummer-Protokoll der Erstellseite liegt in einer gemeinsamen Datei.

## Umfang
- Architektur, Abschnitt 7.0 (Tabelle und Regeln für beide Editoren) und Abschnitt 7.1, Schritte E7 und E8.
- `web/logik/editor/editor.js`: `securitypolicyviolation` nur in der Instanz, die den Download gestartet hat; jeder Dokument- und Fenster-Hörer läuft über die Liste `aufraeumer`, `editor.beende()` führt sie aus, `beforeunload` wird eine Option der Hostseite; `nummernDaten` (Modulebene) in die Instanz oder den `Entwurf` verlegen; kein Zugriff auf `window.logoEditor` im Editorcode; Tastaturkürzel an `wurzel`, `wurzel` oder die Zeichenfläche nimmt beim Zeigerdruck den Fokus.
- `web/gemeinsam/editor/erstellseite.js`: das Inline-Skript von `web/logik/editor/erstellen.html` (Standnummer-Protokoll) mit der Editor-Fabrik als Parameter; wird nur von lokalen Seiten geladen, nie eingebettet. `erstellen.html` entsprechend umgestellt.
- Entwickler-Seite mit zwei Logikeditoren nebeneinander (z. B. in `docs/images/quelle/`), nicht ausgeliefert.

## Abnahme
- Auf der Seite mit zwei Logikeditoren arbeiten Zoom, Rückgängig, Menüs und Kürzel unabhängig voneinander; `beende()` hinterlässt keinen Hörer.
- Browser-Checkliste aus Ticket 10 durchgespielt und festgehalten.
- Die Tests der Logikaufgabe laufen unverändert, besonders `test/werkzeuge_test.dart` und `test/core/web/editor_dienst_test.dart`.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- Zu prüfen: wie der Logikeditor den Fokus bei Zeigerdruck behandelt (Architektur, Abschnitt 7.0, Ende) und was `nummernDaten` zwischenspeichert.
- Seitenweit bleibt der Fehler-Hörer aus Ticket 13.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
