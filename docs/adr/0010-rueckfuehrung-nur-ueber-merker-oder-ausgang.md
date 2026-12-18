# 0010 Rückführung nur über einen Merker oder Ausgang

Status: gilt.

## Entscheidung

**Regel.** Jede Schleife in einer Schaltung führt über mindestens einen Ausgang (Q) oder Merker (M). Eine Schaltung, die das verletzt, auch ein Baustein, der seinen eigenen Ausgang liest, ist ungültig wie eine mit unbekanntem Baustein: Sie bekommt keine Punkte, und die Meldung nennt die beteiligten Bausteine und sagt, dass die Rückführung einen Merker oder Ausgang dazwischen braucht. So ist es in LOGO!.

**Merker.** Der Baustein M hat einen Eingang und reicht sein Signal durch wie Q. Er darf Quelle anderer Bausteine sein, ist aber nie ein Ausgang der Aufgabe und zählt bei keiner Anforderung. Es gibt die Nummern M1 bis M7, jede höchstens einmal in einer Schaltung; alle sind gewöhnliche Merker.

**Überall dieselbe Regel.** Beide Prüfkerne prüfen sie (JS-Kern: `LogoSim.rueckfuehrungenOhneMerker`, Maxima-Kern: `lk_rueckfuehrung_ok`) und rechnen weiter bitgleich. Die Suche nach dem Einzelfehler schlägt keine Änderung vor, die eine solche Schleife schließt (`LogoPruef.anwende` liefert dafür nichts). Der Editor hält nie eine solche Schaltung: Verbinden und Umhängen lehnen die Leitung ab, Laden (Datei, Zwischenablage, Änderung der KI, Aufgabendaten) lehnt die ganze Schaltung ab und lässt den Inhalt, wie er war. Die MCP-Werkzeuge zum Editor weisen eine solche Quelle schon vorher ab. Alle nutzen dieselbe Funktion des JS-Kerns.

**Simulation.** Sie bleibt, wie sie ist: Der Merker verzögert nichts, der Ruhezustand stellt sich wie bisher nach einem Schritt ein. Das ist dieselbe bewusste Abweichung von LOGO!, die in `logo-sim.js` (`einschwingen`) beschrieben ist.

Die Regel gilt für jede Aufgabe und betrifft die Gültigkeit einer Schaltung, nicht ihre Punkte; [ADR 0009](0009-punkte-nur-nach-verhalten.md) bleibt unberührt.

## Gründe

- Anlass war eine Probelösung im Modus „Bewertung prüfen“, in der ein Eingang eines ODER-Bausteins an dessen eigenem Ausgang hing. In LOGO! lässt sich das nicht bauen; die Lehrkraft sah eine Lösung, die es dort nicht gibt.
- Lernende sollen bauen, was auch auf der Steuerung geht. Eine Rückführung ohne Merker ist dort ein Fehler, also hier auch.
- Strenger als bisher, aber nicht großzügiger: Es kann nur eine Schaltung ungültig werden, die es vorher nicht war.

## Verworfen

- **Nur die Probelösungen filtern.** Lernende könnten solche Schleifen weiter bauen und bekämen Punkte dafür, und die Suche nach dem Einzelfehler schlüge sie weiter als Korrektur vor. Die Regel gehört zum Modell, nicht zu einer Stelle, die sie zufällig zeigt.
- **Sondermerker** (Anlaufmerker M8, Displaymerker und die übrigen aus LOGO!). Keine Aufgabe braucht sie; der Anlaufmerker hinge zudem an einem Einschaltschritt, den die Simulation nicht hat. Sie kommen nur mit einer eigenen Entscheidung dazu.
- **Alte Schaltungen mit solchen Schleifen anzeigen und bearbeitbar lassen.** Es gibt keine alten Dateien, mit denen der Editor verträglich bleiben müsste; ein Editor, der eine ungültige Schaltung hält, bräuchte einen zweiten, duldenden Weg durch alle Funktionen.
