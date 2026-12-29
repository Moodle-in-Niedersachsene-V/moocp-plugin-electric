# 08 Bewertung der Logikaufgabe

Status: ready-for-agent
Blocked by: 02, 06, 07
Merkmale: riskant

Grundlage: [Spezifikation](../spec.md)

## Ziel
Logikaufgaben mit Zeit werden bewertet und geprüft.

## Umfang
- Neu: `web/logik/kern/logo-zeitpruef.js`. Ändern: `web/logik/kern/logo-pruef.js` (Weiche, Gültigkeit, `=== 8 || === 9`, Kopf), `lib/features/logik/data/`, `lib/features/logik/domain/bericht.dart`. Die alte Suche bleibt unangetastet.
- Zuerst klären, ob `stack_frage.dart` beim Erzeugen die Maxima-Übersetzung aufruft; eine Aufgabe mit Zeit darf dort nicht scheitern.
- Aufgabenprüfung: jeden Zeitparameter der Musterlösung um ±20 % ändern, TH und TL tauschen, Nocken verschieben; Meldung „Keine Anforderung bemerkt eine andere Zeit bei B003 (TH)“.
- Beispielaufgabe `test/logik/beispiele/treppenhaus/`.

## Abnahme
- `test/logik/zeit_bewertung_test.dart`: zwei richtige Lösungen mit anderem Aufbau bekommen volle Punkte; falsche Zeit, vertauschte TH/TL und falscher Nocken verlieren genau die passende Anforderung, und das Gegenbeispiel zeigt nachgespielt in `LogoZeit` den Fehler; Zufall „nach TH an“ erfüllt, „nach TH/2 an“ nicht; `erreichbar` wird abgelehnt.
- Gleichheitstest: alle bestehenden Beispiele und Lösungen ergeben über den neuen Weg dieselben Punkte wie über den alten.
- Maxima lehnt mit klarem Satz ab; mit Tag `maxima`: `lk_gueltig` weist die Codes 10 bis 16 ab.
- Messung: 8 Eingänge mit 4 Zeitbausteinen, Ziel in Node unter 0,5 s; QuickJS messen. Die Grenze der Zustände bleibt.

## Comments
