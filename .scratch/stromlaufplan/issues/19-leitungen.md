# 19 Leitungen verlegen

Status: ready-for-agent
Meilenstein: 2
Blocked by: 02
Merkmale: parallel möglich

## Ziel
Die reine Leitungslogik des Editors (Verlegen, Enden auf Leitungen, Aufschneiden, Neu-Verlegen beim Verschieben, Verbindungspunkte) ist ohne Oberfläche getestet.

## Umfang
- Architektur, Abschnitt 7.2 (`leitungen.js`) und Verbindungsregel aus Abschnitt 1.1; Spezifikation, Entscheidung 15.
- `web/stromlaufplan/editor/leitungen.js` (rein): `verlege(von, nach, hindernisse)` in fester Reihenfolge (gerade, die zwei L-Formen, die Z-Formen mit Knick in der Mitte, senkrecht zuerst, dann waagerecht zuerst; erster Weg ohne Kreuzung eines Bauteilkörpers und ohne Verlauf entlang fremder Leitungen, sonst L senkrecht zuerst); Verschieben eines inneren Abschnitts (`verschiebeAbschnitt`) streckt nur die Nachbarn; Ende auf Leitung oder Schiene als Rasterpunkt unter dem Zeiger, auf diese Linie projiziert; Bauteil auf eine Leitung fallen lassen schneidet sie zwischen den zwei Anschlüssen; Verschieben eines Bauteils legt angeschlossene Leitungen neu und projiziert aufsitzende Enden; `verzweigungspunkte(leitungen)` für die Punkte bei drei oder mehr Richtungen.

## Abnahme
- Neuer Test `test/stromlaufplan/leitungen_test.dart`: Kandidatenreihenfolge, Ende auf Leitung, Schnitt beim Fallenlassen, Neu-Verlegen beim Verschieben, Punkte.
- `einbettung_test.dart` deckt die Datei ab; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Verworfen: A* wie im Logikeditor und Router-Wiederverwendung (Architektur, Abschnitt 7.1 Ende, 7.2). Der Router der Logik wird nicht benutzt.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
