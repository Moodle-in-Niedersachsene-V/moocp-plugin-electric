# 07 Kurzschluss und Auslösen von Schutzorganen

Status: ready-for-agent
Meilenstein: 1
Blocked by: 06

## Ziel
Ein Kurzschluss wird erkannt, und es steht fest, welches Schutzorgan auslöst.

## Umfang
- `web/stromlaufplan/kern/plan-sim.js`: `auswerten` ergänzt um Architektur, Abschnitt 3.3, Punkte 2 und 3: Knoten mit zwei verschiedenen Potentialen aus {L1, L2, L3, N, PE} außer dem Paar N plus PE; Schutzorgan mit `kurzschlussschutz` löst aus, wenn der Weg ohne diesen Pol die beiden Enden an zwei verschiedene Potentiale legt; Pole mit gleichem Netz an beiden Enden werden ignoriert; ohne auslösendes Organ ist es ein ungeschützter Kurzschluss (Kennzeichen bleibt gesetzt).

## Abnahme
- Neuer Test `test/stromlaufplan/kurzschluss_test.dart`: parallele Sicherungen lösen beide aus, ein Schutzorgan im toten Zweig löst nicht aus, ungeschützter Kurzschluss, N plus PE ist kein Kurzschluss.
- Ergebnis unabhängig von der Zeichenreihenfolge.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Die Überschätzung bei einer Schleife an einem einzigen Netz ist gewollt und gehört in den ADR 0015 (Architektur, Abschnitt 10, Punkt 13).

## Comments
