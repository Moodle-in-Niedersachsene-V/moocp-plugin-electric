# moocp-plugin-electric

Ein Plugin für moocp mit besonderen Erweiterungen für Elektrotechnik und Mechatronik.

## Beschreibung

Das Plugin ergänzt moocp um Funktionen für den Unterricht in Elektrotechnik und Mechatronik. Die erste Funktion, Logikaufgaben (Lernende bauen und simulieren eine Verknüpfungssteuerung im Stil von LOGO!Soft Comfort, in einem Moodle-Test oder auf einer Kursseite), ist in Arbeit; noch ist nichts umgesetzt.

## Lizenz

Dieses Projekt steht unter der MIT-Lizenz, siehe [LICENSE.md](LICENSE.md).

## Screenshots

<!-- Screenshots aus docs/images/. -->

## Quickstart

<!-- Der kürzeste Weg zum ersten Ergebnis: installieren, starten, erster Schritt. -->

# Benutzerhandbuch

<!-- Vollständiges Handbuch. Beschreiben, was sich aus der Software selbst nicht erschließt. -->

# Entwicklerhandbuch

## Voraussetzungen

- [Dart SDK](https://dart.dev/get-dart) 3.14 oder neuer; das Dart aus einer Flutter-Installation genügt.
- Unter Windows die Visual Studio Build Tools mit der Arbeitsauslastung „Desktopentwicklung mit C++“: Beim Bauen wird QuickJS aus dem C-Quelltext übersetzt ([ADR 0001](docs/adr/0001-dart-mit-quickjs.md)).

## Bauen und Starten

```
dart pub get
dart build cli
build/cli/<Plattform>/bundle/bin/elektro
```

`dart build cli` übersetzt dabei QuickJS aus dem C-Quelltext und legt die Bibliothek (`quickjs_wrapper.dll`, `.so`, `.dylib`) im Ordner `lib/` neben `bin/` ab; beide Ordner gehören zusammen. Zum Entwickeln genügt `dart run` bzw. `dart test`, das den Hook ebenfalls ausführt.

## Als Plugin bauen und mit moocp entwickeln

moocp startet das Plugin als eigenes Programm und spricht es über MCP an (moocp E35; README von moocp, Teil 4, „Plugins“). Den fertigen Plugin-Ordner (`bin/`, `lib/`, `web/`, `plugin.json`, `skills/`) baut unter Windows

```
powershell -ExecutionPolicy Bypass -File bauen.ps1 [-Ziel <Ordner>]
```

nach `build/elektro` (auf dem Mac und unter Linux `bash bauen.sh`; `plugin.json` nennt bisher nur das Programm für Windows, `bin/elektro.exe`). Installiert ist das Plugin, wenn der Ordner als `plugins/elektro` im Einstellungsordner von moocp liegt (Windows: `%APPDATA%\moocp\plugins\elektro`).

Zum Entwickeln hängt sich die installierte moocp an das laufende Plugin an, ohne dass es installiert sein muss:

```
powershell -ExecutionPolicy Bypass -File starte_debug_plugin.ps1 [-Moocp <Pfad zur moocp.exe>]
bash starte_debug_plugin.sh [<Pfad zum Programm von moocp>]
```

Das Skript erzeugt einen Schlüssel, startet das Plugin aus dem Quelltext auf dem `entwicklungsPort` aus `plugin.json` (47902) und dann moocp mit `--plugin-entwicklung`. moocp muss vorher beendet sein; es fragt im Dialog „Entwicklungs-Plugin anhängen“. Danach steht das Werkzeug `elektro_info` zur Verfügung. Enter im Skript startet das Plugin nach einer Änderung mit demselben Schlüssel neu.

Die Version steht in `pubspec.yaml`, `plugin.json` und `lib/elektro.dart`; `test/plugin_json_test.dart` hält sie zusammen.

QuickJS aktualisiert man von Hand mit `./update_quickjs.sh` (lädt den neuesten Stand von quickjs-ng, ersetzt `third_party/quickjs/` und trägt die Version in `hook/build.dart` ein), danach `dart test`.

## Fremder Code

QuickJS-ng ist als Quelltext unter `third_party/quickjs/` eingebettet und steht unter der MIT-Lizenz ([third_party/quickjs/LICENSE](third_party/quickjs/LICENSE)). Die Dart-Abhängigkeiten stehen unter BSD-3-Clause bzw. MIT (siehe Kommentar in `pubspec.yaml`).

## Tests

```
dart format .
dart analyze
dart test
```

Die Tests mit Maxima (Tag `maxima`) vergleichen den JS-Prüfkern bitgleich mit dem Maxima-Kern und spielen Zufallsschaltungen und Bedienfolgen gegen die Simulation durch (`test/logik/kern_vergleich_test.dart`, `test/logik/orakel_test.dart`). Maxima 5.50 wird als Prozess gestartet; gefunden wird es unter `C:\maxima-5.50.0\bin\maxima.bat` oder über die Umgebungsvariable `MAXIMA` (Pfad zu `maxima.bat` bzw. `maxima`). Ohne Maxima werden diese Tests mit Hinweis übersprungen, nicht rot. Mit Maxima läuft `dart test` rund eine Minute; nur die Maxima-Tests laufen mit `dart test -t maxima`, alle anderen mit `dart test -x maxima`. Die Zufallsschaltungen haben feste Startwerte, die Tests sind deterministisch.

## Projektstruktur

Die Ordner und ihre Aufgaben stehen im [Design](docs/design.md#ordner).

## Weitere Dokumentation

- [Anforderungen](docs/requirements.md)
- [Design](docs/design.md)
- [Entscheidungen](docs/adr/)
- [Fachsprache](GLOSSARY.md)
- [Changelog](CHANGELOG.md)
