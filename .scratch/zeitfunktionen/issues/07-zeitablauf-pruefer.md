# 07 Prüfer für `zeitablauf`

Status: ready-for-agent
Blocked by: 02
Merkmale: riskant

Grundlage: [Spezifikation](../spec.md)

## Ziel
Ein beschriebener Ablauf wird exakt nachgerechnet, unabhängig von der Aufgabenart.

## Umfang
- Neu: `web/gemeinsam/kern/zeitablauf.js`.

## Abnahme
- `test/gemeinsam/zeitablauf_test.dart` mit einer Spielzeugmaschine: Umschalten genau bei `von` und genau bei `bis`; `einmal` mit Zwischenzustand; unbestimmt; mehrere Endstände; Ereignisgrenze; Uhr stellen; jeder Formfehler.

## Comments
