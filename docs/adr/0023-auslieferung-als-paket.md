# 0023 Auslieferung als Paket statt eigenem Installer

Status: gilt.

## Entscheidung

Ein Release enthält das Paket `elektro_windows_<arch>_<version>.moocp` (ein Zip mit dem Plugin-Ordner an der Wurzel), seine Prüfsumme `….moocp.sha256` und `plugin.json` einzeln. Installiert, aktualisiert und deinstalliert wird das Plugin in moocp. Einen eigenen Installer gibt es nicht.

Grund: moocp installiert, prüft und aktualisiert Pakete selbst und unterstützt eigene Installer nicht mehr. Mit dem Paket prüft moocp Prüfsumme, Beschreibungsdatei und Inhalt, bevor etwas im Plugin-Ordner landet, und es braucht keine Einrichtung, die über das Entpacken hinausgeht.

## Verworfen

- **Den NSIS-Installer daneben behalten:** Er wäre ein zweiter Weg, den moocp nicht unterstützt: Die Zustimmung nennt dann „eigener Installer“, die Prüfungen am Paket entfallen, und ein Eintrag unter „Installierte Apps“ bliebe neben der Verwaltung in moocp stehen. Dazu kämen NSIS als Voraussetzung und eine zweite Datei je Release.
