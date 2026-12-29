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
- Aus Ticket 06, hier zu erledigen: `lib/features/logik/data/stack_bloecke.dart` (`editorAufgabe`) lässt `zeitbausteine` weg; `maxima_uebersetzung.dart` meldet `zeitablauf` nur als „unbekannte Art“; die Aufgabenprüfung muss `erreichbar` ablehnen und `beginn` verlangen; `lib/features/logik/mcp/logik_werkzeuge.dart` gibt für `zeitablauf` einen leeren `ausdruck` aus.
- Die Regeln der Zeitparameter stehen in Dart (`zeitbaustein.dart`) und in `logo-zeit.js`. Ein Test vergleicht beide über gültige, ungültige und zufällige Parameter mit festem Keim: gleiche Entscheidung gültig oder ungültig, gleiche Zahlen.
- Vertrag der Maschine für `ElektroZeitablauf` (Kopf von `zeitablauf.js`): `schluessel(z)` muss hier alle ausstehenden Fristen enthalten, also nicht `LogoZeit.schluessel` allein (der lässt Zeitpunkte für `immer` weg), sonst fallen verschiedene Zweige zusammen. `frist` ist absolute Laufzeit in ms. Ein Impuls braucht ein Ereignis mit `frist = zeit`, das ihn beendet. Sätze der Maschine kommen als `throw { satz }`. Eine leere Liste heißt „schwingt“. `beginn` als Pflichtfeld prüft der Aufrufer.
- Ein Test vergleicht die Formregeln von `zeitablauf` in Dart (`zeitablauf.dart`) und JS (`pruefeForm`) an denselben gültigen und ungültigen Beispielen.
- Aus Ticket 02, hier zu erledigen: `uebersetze` nimmt Zeitbausteine an, sobald `logo-zeit.js` geladen ist, auch ohne `zeitbausteine: true`; ohne Freigabe müssen sie unbekannt sein. Der dritte Wert „unbestimmt“ des Zufallsgenerators fehlt im Zeitkern noch.
