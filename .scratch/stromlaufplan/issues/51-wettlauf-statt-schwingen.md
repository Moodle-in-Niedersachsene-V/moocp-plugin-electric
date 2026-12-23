# 51 Wettlauf statt Schwingen

Status: resolved

Teil der [Spec](../spec.md).

## Was zu tun ist

Alle Spulen werden aus derselben Stellung beurteilt und schalten gemeinsam. Stehen im selben Durchlauf zwei Relais an, von denen jedes über einen Öffner des anderen liegt, ziehen beide an, fallen beide ab und so fort: Der Kern meldet „schwingt“ und 0 Punkte. In Wirklichkeit gewinnt eines. Die Regel dafür steht in [ADR 0021](../../../docs/adr/0021-wettlauf.md).

1. `plan-sim.js`: Wettlauf erkennen, alle Ausgänge liefern (jeder zuerst, dazu der Gleichstand), Schwingen nur für Kreise, die ohne wiederholten Gleichstand bestehen und die keine dauernd anstehende Änderung beendet.
2. `plan-pruef.js`: jedem Ausgang nachgehen; das Gegenbeispiel nennt ihn; der Vergleich zweier Pläne beachtet alle.
3. Bericht in Dart: die Nummer des Ausgangs am Schritt.
4. Editor: Simulation nimmt den ersten Ausgang und sagt, dass die Reihenfolge nicht feststeht.
5. Akten und Skill; der Skill beschreibt die Regel allgemein und sagt nichts über die Bewertung bestimmter Schaltungsarten.

## Akzeptanz

- Zwei und drei gegenseitig gesperrte Relais schwingen nicht; ein Relais über seinen eigenen Öffner schwingt weiter, auch daneben.
- Eine „immer“-Anforderung, die ein Ausgang verletzt, scheitert, und das Gegenbeispiel nennt den Ausgang.
- Andere Reihenfolge und Kennungen im Plan: derselbe Bericht.
- Die Berichte der Beispielaufgaben (Lösungen, Teillösungen) sind bitgleich zu vorher.

## Comments

1. Das Wendeschütz-Beispiel ohne die beiden Öffner der Taster bekommt 22 von 29 statt 0 (der Gleichstand macht einen Kurzschluss), 44 Zustände.
2. Der Relaiszähler im Test zum Schwingen schaltete von Stand zu Stand mehrere Relais zugleich und kann nach der Regel schwingen (eines fällt jedes Mal ab, bevor das nächste angezogen ist). Der Test der vielen Durchläufe benutzt jetzt einen Zähler, bei dem je Schritt ein Relais schaltet; der alte Zähler steht als eigener Fall daneben.
3. Ein Kreis, in dem ein Relais dauernd ansteht und nie schaltet, zählt nicht als Schwingen (sein Schalten beendet ihn). Der alte Relaiszähler schwingt auch danach: Der Grund des zweiten Relais fällt in jeder Runde weg.
4. Die ungünstigsten Pläne der Messung haben gleich viele Zustände wie vorher und brauchen in Node etwa die Hälfte mehr Zeit.
5. Die Anzeige im Editor ist nur ohne Browser geprüft.
