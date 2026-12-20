# 21 Beschriftung, drei Stufen, Strompfade

Status: ready-for-agent
Meilenstein: 2
Blocked by: 20

## Ziel
Alle Beschriftungen sind einzeln verschiebbar, die drei Beschriftungsstufen arbeiten, und Strompfadnummern werden automatisch oder von Hand vergeben.

## Umfang
- Architektur, Abschnitt 7.2 („Labels“, „Three levels per group“), Format aus Abschnitt 1.1 (`bmk`, `text`, `anschluesse`, `lage`, `strompfade`), Regeln aus Abschnitt 2.2 und Zweigbildung aus Abschnitt 5.2 (`strompfade`).
- `web/stromlaufplan/editor/editor.js`, `web/stromlaufplan/editor/modell.js`: jede Beschriftung (Kennzeichen, freier Text, Anschlussbezeichnungen, Strompfadnummer) ist ein eigener verschiebbarer Text, Versatz in `lage`; Doppelklick auf ein Bauteil öffnet „Eigenschaften“ (Kennzeichen, freier Text, Anschlüsse, bei Verzögerungsspulen die Zeit).
- Kennzeichen: `automatisch` (erster erlaubter Buchstabe plus nächste freie Zahl; abhängiger Kontakt fragt „gehört zu“), `auswahlliste` (Buchstaben B, E, F, K, M, P, Q, S plus Zahlenfeld), `freitext`. Anschlüsse: `automatisch` (Beschriftung nach Regel, nächste freie Ordnungsziffer), `auswahlliste` (`auswahl` der Regel mit falschen Einträgen), `freitext`. Strompfade: `automatisch` (Zweige von links nach rechts, 1…n über jedem Zweig, nichts gespeichert) oder `von_hand` (Doppelklick in der Leiste über dem Zweig, gespeichert in `strompfade`).
- Die reine Zweigbildung (Abschnitt 5.2: Cluster aus sich überlappenden waagerechten Anschlussausdehnungen) wird hier einmal als reine Funktion geschrieben, und zwar in `web/stromlaufplan/kern/plan-sim.js` als `PlanSim.zweige(schaltung)`, damit Ticket 27 sie wiederverwendet, statt sie zu doppeln.
- Der Erstellmodus verhält sich immer wie „Auswahlliste, vorbelegt“ (Spezifikation, Entscheidung 14).
- Palette-Symbole zeigen keine Anschlussbezeichnungen.

## Abnahme
- Neuer Test `test/stromlaufplan/strompfad_test.dart`: Zweige (dreipoliges Symbol zählt einmal, paralleler Zweig eigene Nummer), automatische Nummern.
- Browser-Checkliste (Planeditor): drei Stufen je Gruppe, Beschriftungen verschieben, Eigenschaften.
- `einbettung_test.dart` bleibt grün; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Zu bestätigen mit dem Entwickler am Ende von Meilenstein 2: wo `PlanSim.zweige` wohnt, ist eine Umsetzungsentscheidung dieses Tickets; die Architektur sagt nur, dass Zweige aus Bauteilpositionen ohne Leitungsgeometrie gebildet werden.
- Architektur, Abschnitt 10, Punkt 9: Ein um 90° gedrehtes Bauteil kann zwei Zweige verbinden; hinnehmen.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
