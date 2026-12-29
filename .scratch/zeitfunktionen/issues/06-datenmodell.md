# 06 Datenmodell in Dart

Status: ready-for-agent
Blocked by: keine

Grundlage: [Spezifikation](../spec.md)

## Ziel
Aufgaben mit Zeitbausteinen und `zeitablauf` lassen sich verlustfrei lesen, schreiben und vergleichen.

## Umfang
- `lib/features/logik/domain/{schaltung,aufbau,aufbauvergleich,aenderung,netzliste,logikaufgabe}.dart`, `lib/features/stromlaufplan/domain/{stromlaufplanaufgabe,plan_netzliste,plan_aufbauvergleich}.dart`: `par`, sieben Typen, `zeitbausteine`, Anforderungsart `zeitablauf`.
- Der Vergleich nennt Parameter („B003: TH 3 s statt 5 s“). Aus `par` einer Antwort gelangen nur geprüfte Zahlen und Zeiten nach außen, nie fremder Text.

## Abnahme
- Hin- und Rückweg in den vorhandenen Testdateien; alte Aufgaben erzeugen zeichengleiches JSON; ungültige Parameter und Formfehler in `zeitablauf` melden die Stelle.

## Comments
