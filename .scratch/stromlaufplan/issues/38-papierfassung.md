# 38 Papierfassung

Status: resolved
Meilenstein: 4
Blocked by: 33, 35, 37
Merkmale: parallel möglich

## Ziel
Eine Aufgabe lässt sich als Papierfassung ausgeben: Bauteilbogen und Vorlage mit der Vorgabe, nie mit der Lösung.

## Umfang
- Architektur, Abschnitt 8.4 („Papierfassung“) und Abschnitt 7.2 („Print without browser“).
- `web/stromlaufplan/editor/editor.js`: `PlanEditor.druckBauteile(aufgabe)` (Symbole mit ihren Namen) und `PlanEditor.druckVorlage(aufgabe)` (die Vorgabe auf dem Blatt), beide über `ohneBrowser` und `druckSvg`.
- `lib/features/stromlaufplan/data/plan_druck_fassung.dart`: Dateien `<stamm>-bauteile.svg` und `<stamm>-vorlage.svg`, gleiches HTML-Gerüst und Nur-Druck-Klassen wie bei der Logikaufgabe.

## Abnahme
- Neuer Test `test/stromlaufplan/plan_druck_fassung_test.dart`: die Ausgabe enthält nie die Musterlösung.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Zu prüfen: ob die Papierfassung in der Logikaufgabe über das Elementwerkzeug oder ein eigenes Werkzeug ausgegeben wird, und dasselbe Muster übernehmen; ändert es die Werkzeugdatei, läuft dieses Ticket nach 37 (dort eingetragen).
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments

- Stand: Bauteilbogen und Vorlage als SVG aus dem Zeichencode des Editors (`PlanEditor.druckBauteile`, `druckVorlage`), Betriebsmitteltabelle, Lösungsplatz; nie etwas von der Musterlösung. Die Papierfassung steht im Element und wie bei der Logikfrage im Fragetext der STACK-Frage. Der Bauteilbogen zeigt alle Bauteile der Palette, nicht nur die der Aufgabe. Nicht geprüft: echter Druck.
