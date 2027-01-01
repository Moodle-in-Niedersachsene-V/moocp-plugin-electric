# 0023 Auslieferung als Paket statt eigenem Installer

Status: gilt.

## Entscheidung

Ein Release enthält je System (Linux x64, Windows x64, macOS arm64) das Paket `elektro_<system>_<arch>_<version>.moocp` (ein Zip mit dem Plugin-Ordner an der Wurzel) und seine Prüfsumme `….moocp.sha256`, dazu einmal `plugin.json`. GitHub Actions baut, prüft und veröffentlicht es, wenn ein Tag `v<version>` gepusht wird. Installiert, aktualisiert und deinstalliert wird das Plugin in moocp. Einen eigenen Installer gibt es nicht.

Grund: moocp installiert, prüft und aktualisiert Pakete selbst und unterstützt eigene Installer nicht mehr. Mit dem Paket prüft moocp Prüfsumme, Beschreibungsdatei und Inhalt, bevor etwas im Plugin-Ordner landet, und es braucht keine Einrichtung, die über das Entpacken hinausgeht.

Unter Linux und macOS heißt das Programm `bin/elektro`, unter Windows `bin/elektro.exe`. moocp startet genau die Datei, die `program` in der `plugin.json` des Pakets nennt; deshalb unterscheidet sich `plugin.json` zwischen den Paketen in diesem einen Feld. Einzeln im Release liegt die Fassung für Windows, wie im Repository.

## Verworfen

- **Das Programm überall `elektro.exe` nennen**, damit `plugin.json` in allen Paketen gleich ist: Ist Wine unter Linux für die Endung `.exe` eingetragen, startet das System Wine statt des Programms. Außerdem lädt das von `dart build cli` gebaute Programm unter Linux seinen Code aus `lib/libdartaot<eigener Dateiname>.so` und startet nach dem Umbenennen nicht mehr.
- **Pakete von Hand auf einem Rechner bauen:** `dart build cli` übersetzt nur für das System, auf dem es läuft; ein Release von Hand enthielt deshalb nur Windows. Von Hand hängt es außerdem am Stand des einen Rechners, und die Prüfung des entpackten Pakets entfällt leicht.
- **Den NSIS-Installer daneben behalten:** Er wäre ein zweiter Weg, den moocp nicht unterstützt: Die Zustimmung nennt dann „eigener Installer“, die Prüfungen am Paket entfallen, und ein Eintrag unter „Installierte Apps“ bliebe neben der Verwaltung in moocp stehen. Dazu kämen NSIS als Voraussetzung und eine zweite Datei je Release.
