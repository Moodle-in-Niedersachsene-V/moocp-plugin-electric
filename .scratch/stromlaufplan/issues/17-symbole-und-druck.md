# 17 Symbole und Druck

Status: ready-for-agent
Meilenstein: 2
Blocked by: 02, 11
Merkmale: parallel möglich

## Ziel
Jeder Bauteiltyp lässt sich im Browser und ohne Browser (Druck) zeichnen.

## Umfang
- Architektur, Abschnitt 7.2 (`symbole.js`) und Abschnitt 2.1; Bauteile der Spezifikation (Entscheidung 6).
- `web/stromlaufplan/editor/symbole.js`: `SYMBOLE[symbol](bauteil, zustand) -> Knoten`, gebaut mit `EditorTeile.dom.bauen`, damit derselbe Code im Browser und in `DruckKnoten` zeichnet. Anzugverzögerte Spule als Kasten mit Kreuz, abfallverzögerte als gefüllter Kasten, verzögerte Kontakte mit dem passenden Bogensymbol. Keine eingezeichneten Verbindungskreuze oder gestrichelten Wirklinien zwischen getrennten Symbolen. Paletten-Symbole zeigen nie Anschlussbezeichnungen.
- `web/stromlaufplan/editor/plan.css`: Stile.

## Abnahme
- Neuer Test `test/stromlaufplan/druck_test.dart`: SVG wohlgeformt, je Typ eine Gruppe.
- `einbettung_test.dart` deckt die neuen Dateien ab.
- Die Tests der Logikaufgabe laufen unverändert; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Alle neuen JS- und CSS-Dateien halten Architektur, Abschnitt 7.3 ein; der SVG-Namensraum kommt aus `SVG_NS()`.
- Zeichenfunktionen bleiben im Editor; der Kern enthält keine Zeichenpfade (Architektur, Abschnitt 2).

## Comments
