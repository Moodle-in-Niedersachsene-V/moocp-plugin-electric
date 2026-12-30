# 0033 Ausprobieren in der Ansicht der Lernenden, ohne Moodle

Status: gilt. Löst in [ADR 0011](0011-bewertung-ausprobieren-statt-beurteilen.md) den verworfenen Punkt „Eine Vorschau der Schüleransicht vor dem Einspielen“ ab, soweit er die Ansicht selbst ausschließt; dass sie kein Schritt vor dem Einspielen ist, gilt weiter.

## Entscheidung

**Eine Seite für beide Aufgabenarten.** `elektro_ausprobieren` öffnet sie im Browser der Lehrkraft. Sie zeigt den Editor, wie Lernende ihn bekommen, mit einer Beispielaufgabe, einer eigenen Aufgabe oder einer geöffneten Lösung. Darüber steht eine kleine Leiste für die Wahl der Aufgabe, den Anfang (Vorgabe oder Musterlösung) und „Lösung prüfen“.

**Sie sagt, was sie nicht ist.** Ein Satz steht immer da: Moodle und STACK laufen hier nicht, die Vorschau in Moodle ersetzt die Seite nicht. Der Ablauf beim Anlegen bleibt, wie er ist: Die KI bietet die Seite an, wenn jemand das Werkzeug kennenlernen oder eine Aufgabe vor dem Einspielen sehen will, und verlangt sie nie.

**Die Beispiele sind die der Tests.** `web/beispiele/` ist ihre einzige Fassung; an denselben Dateien prüfen die Tests die Kerne. Die Lösungen zu den Beispielen bleiben bei den Tests.

**Eine Lösung öffnet sich auch ohne ihre Aufgabe**, dann ohne Bewertung. Ein gespeicherter Stand trägt keine Anforderungen, und die Seite rät sie nicht aus Titel oder Aufbau. Passt der Titel zur gewählten Aufgabe, öffnet sie sich dort und lässt sich prüfen.

**Die KI liest, was offen ist**, mit einem eigenen Werkzeug (`elektro_ausprobieren_lesen`). Die Lesewerkzeuge des Erstellmodus sprechen von Entwurf, Standnummer und „Fertig“, die es hier nicht gibt, und eine Sitzung zeigt entweder das eine oder das andere. Mit eigenem `EditorDienst` bleibt ein offener Erstellmodus offen.

**Nichts davon geht nach Moodle.** Die Seite liegt in eigenen Dateien und benutzt die Editoren unverändert; die Engine ([ADR 0031](0031-engine-nummer-und-austausch.md)) ändert sich nicht.

## Gründe

- ADR 0011 lehnte die Vorschau als Verdopplung der Vorschau in Moodle ab. Dafür taugt die Seite weiterhin nicht. Sie dient etwas anderem: Eine Kollegin lernt das Werkzeug kennen, ohne dass etwas in einem Kurs steht, und eine Lösung, die als Datei oder Text vorliegt, lässt sich ansehen und mit der KI besprechen. Beides kann die Vorschau in Moodle nicht.
- Die Seite „Ausprobieren“ des Erstellmodus prüft die Bewertung einer Aufgabe, die gerade entsteht. Sie zeigt den Editor der Lehrkraft und setzt eine Aufgabe voraus.

## Verworfen

- **Den Erstellmodus um eine Schüleransicht erweitern:** Er ist nach dieser Frage nicht aufgebaut (Kopf, drei Seiten, „Fertig“), und Beispiele oder fremde Lösungen gehören nicht in eine Aufgabe, die gerade entsteht.
- **Die Entwicklerseiten ausliefern:** Man stellt sie über die Adresse ein, und ihre Schalter sind für die Entwicklung gemacht.
- **Alle Dateien beider Editoren in eine Seite laden:** Der geladene Kern der LOGO! bringt sein Bauteil in jede Leiste; Lernende sehen es nur in Aufgaben mit LOGO!. Der Editor läuft deshalb in einem Rahmen, der je Aufgabe neu entsteht.
- **Die gespeicherte HTML-Seite eines Tests und den Rahmen von Moodle nachbilden:** Das wäre die Vorschau, die ADR 0011 zu Recht ablehnt.

## Grenzen

- Ohne ihre Aufgabe ist bei einer Logiklösung nicht bekannt, welche Eingänge Schalter oder Öffner sind; die Seite simuliert alle als Taster Schließer und sagt es.
- Was offen ist, kann die KI lesen. Die Seite bittet, nichts mit Namen zu öffnen; prüfen kann sie das nicht.
