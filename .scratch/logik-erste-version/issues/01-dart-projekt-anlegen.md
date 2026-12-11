# 01 Dart-Projekt anlegen

Status: ready-for-agent

Kommandozeilenprogramm in Dart ohne Flutter nach [Design](../../../docs/design.md), Abschnitt „Ordner“: `pubspec.yaml`, `analysis_options.yaml` (`package:lints/recommended.yaml`), `bin/elektro.dart`, leere Ordner `lib/core/`, `lib/features/logik/{domain,data,mcp}`, `test/`. `.gitignore` für Dart.

Akzeptanz: `dart analyze` ohne Befund, `dart test` läuft (ein Platzhaltertest), `dart run` startet und endet sauber. README, Entwicklerhandbuch: Voraussetzungen (Dart SDK, Visual Studio Build Tools für QuickJS) und Bauen.
