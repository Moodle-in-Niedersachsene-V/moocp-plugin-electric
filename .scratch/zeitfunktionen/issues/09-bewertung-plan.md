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
- Aus Ticket 06, hier zu erledigen: `lib/features/stromlaufplan/data/plan_stack_bloecke.dart` lässt `zeitbausteine` und die Felder von `zeitablauf` weg, das Zurücklesen einer solchen Frage wirft; `lib/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart` gibt für `zeitablauf` einen leeren `ausdruck` aus.
- Vertrag der Maschine für `ElektroZeitablauf` (Kopf von `zeitablauf.js`): `schluessel(z)` muss hier alle ausstehenden Fristen enthalten, also nicht `LogoZeit.schluessel` allein (der lässt Zeitpunkte für `immer` weg), sonst fallen verschiedene Zweige zusammen. `frist` ist absolute Laufzeit in ms. Ein Impuls braucht ein Ereignis mit `frist = zeit`, das ihn beendet. Sätze der Maschine kommen als `throw { satz }`. Eine leere Liste heißt „schwingt“. `beginn` als Pflichtfeld prüft der Aufrufer.
- `zeitablauf.js` ist nach dem Review geändert: `naechste` liefert alle gleichzeitig fälligen Ereignisse, jede Reihenfolge wird verfolgt. `schluessel` muss kanonisch sein (gleich, egal in welcher Reihenfolge Werte oder Fristen entstanden) und alle Fristen enthalten; Zustände werden nie verändert. Relaisfristen sind gerundete ganze Millisekunden. Test: Das Umordnen von Bauteilen und Bausteinen ändert keine Punkte.
