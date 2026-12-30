# 0022 Der Aufgabentext für Lernende steht in Moodle

Status: gilt.

Eine Aufgabe trägt in ihren Daten das Feld `aufgabentext`. Über dem Editor steht in Moodle ein Text, den Lernende lesen: der Fragetext einer Frage, der Text einer Seite. Beide können auseinanderlaufen, sobald jemand den Text in Moodle bearbeitet oder die KI einen eigenen Text mit Bild oder Tabelle mitgibt. Das gilt für Logikaufgaben und Stromlaufplanaufgaben gleich.

## Entscheidung

**Was Lernende lesen, steht in Moodle.** Der Editor zeigt das Feld im Schülermodus nicht an.

**Das Feld ist die Notiz, aus der dieser Text entsteht.** Es ist einfacher Text: Eine Leerzeile beginnt einen Absatz, ein Zeilenumbruch bleibt einer; HTML und Markdown gibt es darin nicht. Bilder, Tabellen und Listen gibt die KI als eigenes HTML über den Parameter `aufgabentext` der Werkzeuge mit und hält dann Feld und Text im selben Schritt gleich.

**Beim Ändern einer Aufgabe aus Moodle vergleicht das Plugin beide.** Entspricht der Text in Moodle dem, was das bisherige Feld erzeugt, schreibt das Plugin ihn aus dem Feld neu. Weicht er ab, bleibt er unverändert stehen, das Werkzeug meldet es und zeigt beide Texte, und die KI klärt mit der Lehrkraft, was gilt. Ersetzt wird ein abweichender Text nur durch den Parameter.

**Beim Austausch der Engine bleibt der Text in Moodle immer stehen** ([ADR 0031](0031-engine-nummer-und-austausch.md)), auch wenn er dem Feld entspricht: An der Aufgabe ändert sich dabei nichts, also gibt es nichts neu zu schreiben.

**Beim Element steht der Text einmal: über dem Rahmen.** Von dort lesen ihn Lernende am Bildschirm, und von dort wird er gedruckt. Die Papierfassung wiederholt ihn nicht; das Werkzeug nennt der KI den Text, der über den Rahmen gehört. Steht er auf einer Seite nur in der Papierfassung oder dort anders als darüber, bleibt er beim Austausch der Engine und beim Ändern stehen: Was gedruckt wurde, verschwindet nicht. Entfernt wird er aus der Papierfassung nur, wenn derselbe Text sicher sichtbar darüber steht.

Grund: Ein Bild oder eine Tabelle trägt das Feld nicht, also kann es nie die einzige Stelle sein; und ein in Moodle bearbeiteter Text darf beim nächsten Ändern nicht still verloren gehen.

## Verworfen

- **Das Feld aus den Daten entfernen:** Beim Erstellen braucht die KI den Auftrag der Lehrkraft an einer Stelle, und ohne Feld hätte eine neu erzeugte Aufgabe keinen Text über dem Editor.
- **Den Editor das Feld anzeigen lassen und in Moodle nichts schreiben:** Sobald über dem Editor ein Bild oder ein ausführlicher Text steht, stünde die Aufgabe zweimal untereinander.
- **Den Text beim Element nur in die Papierfassung schreiben oder in beide:** Das eine ließe Lernende am Bildschirm ohne Aufgabe, das andere druckte sie doppelt.
- **HTML oder Markdown im Feld:** Es stünde in Daten, die der Editor als Text behandelt, und müsste an jeder Stelle geprüft werden, die es ausgibt.
- **Ein Zeichen im erzeugten HTML, das „erzeugt“ von „bearbeitet“ trennt:** Der Vergleich mit dem, was das Feld erzeugt, leistet dasselbe auch für Fragen, die es schon gibt.
