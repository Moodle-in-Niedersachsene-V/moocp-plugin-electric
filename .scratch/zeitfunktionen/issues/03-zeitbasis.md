# 03 Zeitbasis und SimSteuerung

Status: ready-for-agent
Blocked by: 02 (nur kalender.js)

Grundlage: [Spezifikation](../spec.md)

## Ziel
Es gibt eine Zeitbasis, die der Stromlaufplan schon benutzt.

## Umfang
- Neu: `web/gemeinsam/editor/zeitbasis.js`. Ändern: `web/stromlaufplan/editor/sim-steuerung.js` (Schleife herausziehen).
- Ladelisten für alle neuen Dateien dieser Spezifikation: `lib/core/web/gemeinsame_quellen.dart`, `web/*/editor/erstellen.html`, `docs/images/quelle/`, `test/support/plan_editor_zugriff.dart`. Fragen der Logikaufgabe ohne Zeitbausteine laden die Zeitdateien nicht.

## Abnahme
- `test/gemeinsam/zeitbasis_test.dart`: Reihenfolge nach Frist, dann Rang; später Takt (einziger Takt bei 10 s, Kette 3+4 s endet bei 7 s); 1000er-Grenze; Uhr vor und zurück lässt die Laufzeit unverändert; `stoppe`.
- `test/stromlaufplan/sim_steuerung_test.dart` läuft unverändert grün.

## Comments
