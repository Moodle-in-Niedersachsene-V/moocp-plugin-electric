# Bewertung als Bibliothek

Status: resolved

Entscheidung und Gründe: [ADR 0012](../../docs/adr/0012-bewertung-als-bibliothek.md).

## Ziel

[ADR 0009](../../docs/adr/0009-punkte-nur-nach-verhalten.md) legt Teilpunkte in das Ermessen der Lehrkraft; ein Punktevorschlag, den sie verantwortet, liegt außerhalb dieses Plugins. Damit ein anderes Dart-Programm so etwas bauen kann, braucht es die Tatsachen der Bewertung strukturiert, nicht nur den Text von `elektro_logik_bewerten`. Das Plugin macht deshalb den Lese- und Bewertungsteil als öffentliche Bibliothek `lib/logik.dart` zugänglich. Es liest weiter keine Versuche und keine Abgaben; die Bibliothek bekommt nur Zeichenketten und gibt Werte zurück.

## Tickets

1. [Öffentliche Bibliothek](issues/01-oeffentliche-bibliothek.md)
2. [Schaltung als Text und Vergleich im Aufbau](issues/02-schaltung-als-text-und-aufbauvergleich.md)
