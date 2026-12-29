# 09 Bewertung der Stromlaufplanaufgabe

Status: ready-for-agent
Blocked by: 05, 06, 07
Merkmale: riskant

Grundlage: [Spezifikation](../spec.md)

## Ziel
Pläne mit Zeitrelais und LOGO!-Zeitbausteinen werden mit einem Zeitmodell bewertet.

## Umfang
- `web/stromlaufplan/kern/plan-pruef.js`, `lib/features/stromlaufplan/data/`, `lib/features/stromlaufplan/domain/{plan_bericht,plan_abnahme}.dart`. `erkundung.js` bleibt unverändert.

## Abnahme
- `test/stromlaufplan/zeit_bewertung_test.dart`: Relais und LOGO! zusammen mit gleichen und verschiedenen Zeiten; ein Plan, der nur wegen 3 s < 5 s richtig ist, besteht `zeitablauf` und fällt bei `immer` weiter durch; Wettlauf mit zwei Endständen; Relais ohne Zeit; Zufall im Plan.
- Der Fingerabdruck ändert sich mit `par`, nicht mit der Lage. Bestehende `berichte.json` bleiben gleich. Messung mit LOGO!.

## Comments
