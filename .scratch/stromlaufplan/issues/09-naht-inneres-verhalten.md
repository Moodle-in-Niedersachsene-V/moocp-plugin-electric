# 09 Naht für Bauteile mit innerem Verhalten

Status: ready-for-agent
Meilenstein: 1
Blocked by: 08
Merkmale: parallel möglich

## Ziel
Ein Bauteil kann ein eigenes Innenleben mitbringen; die Schnittstelle ist im Kern vorhanden und mit einer Testattrappe bewiesen, ohne dass in v1 eine echte Logikeinheit gebaut wird.

## Umfang
- `web/stromlaufplan/kern/plan-sim.js`: `PlanSim.registriereInneres(name, {erzeuge, schritt, schluessel, ereignisse})` nach Architektur, Abschnitt 2.5. Eine Bibliotheksreihe kann `inneres: '<name>'` tragen; sie benennt Versorgungs-, Eingangs- und Ausgangsklemmen. Der Durchlauf aus Abschnitt 3.4 ruft `schritt` zusammen mit den Spulen; Ausgangskontakte verhalten sich wie Kontakte eines Betriebsmittels; der innere Zustand liegt unter `inneres[bauteilId]` und kommt unverändert aus `PlanSim.anzeige`.
- `web/stromlaufplan/kern/plan-bibliothek.js`: Feld `inneres` in der Eintragsform (nur als Möglichkeit; kein echtes Bauteil in v1).

## Abnahme
- Neuer Test `test/stromlaufplan/inneres_test.dart` mit einer Testattrappe (Stromstoßrelais): getrieben vom Durchlauf, Zustand erscheint in `anzeige`, `schluessel` geht in den Zustandsschlüssel ein.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Innere Komponenten besitzen keine eigenen Zeitgeber; ihre Zeitereignisse kommen über `ereignisse` (Architektur, Abschnitt 4). In v1 liefert die Attrappe `[]`.
- Keine echte LOGO! bauen (Spezifikation, Entscheidungen 23 bis 25).

## Comments
