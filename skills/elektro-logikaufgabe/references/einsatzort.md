# Erzeugen und einspielen

Gilt nach dem Ja der Lehrkraft zu den Anforderungen und nach „in Ordnung“ von `elektro_logik_pruefen`. Wie immer bei moocp steht vor dem Schreiben ein Plan mit Ja (Skill `moodle`, `moodle-fragen`); in den Plan gehören die Stelle in Moodle (Aktivität und Ort darin, in Moodle-Sprache wie in `SKILL.md`), Name, die Schalter, Punkte und was die Lehrkraft in der Freigabe sieht.

Die Werkzeuge schreiben Dateien nur in den Arbeitsordner von moocp, in dem sie auch lesen; Pfade außerhalb weisen sie ab.

## Test (STACK-Frage)

1. **Vorlage:** Für eine neue Frage baut `stack_xml` einmal je Sitzung eine kleine STACK-Frage mit einem Testfall und der STACK-Version der Instanz (Anleitung im Skill `moodle-fragen`, `references/stack.md`). Für eine neue Version einer bestehenden Frage ist die Vorlage die XML, die `frage_lesen` oder `fragen_lesen` von ihr gelesen hat: Daraus kommen STACK-Version, Kennung und Sachnummer. Ihr Pfad ist der Parameter `vorlage`; ihr übriger Inhalt geht nicht in die Frage.
2. `elektro_logik_frage(aufgabe, vorlage, aufgabentext?)` schreibt die XML in den Ordner des Plugins im Arbeitsordner. Der `aufgabentext` ist HTML über dem Editor: die ausführliche Aufgabe, meist mit dem Technologieschema als Bild (Bild und Regeln für HTML: Skill `moodle`, `references/html.md`); ohne ihn steht der `aufgabentext` der Logikaufgabe dort. Die Antwort nennt Pfad, Sachnummer, Punkte und Testfälle (Musterlösung, leere Abgabe, jede Gegenprobe).
3. **Einspielen:** eine neue Frage mit `fragen_importieren(sammlung, kategorie, datei)`; eine bestehende als neue Version mit `fragen_version_importieren` (Verlauf, Sachnummer und Plätze in Tests bleiben; Einzelheiten und Fehlerfälle im Skill `moodle-fragen`). Die Antwort von `elektro_logik_frage` sagt, welcher der beiden Wege gilt. Eine neue Frage bekommt ihre Sachnummer aus dem Titel der Logikaufgabe.
4. **Nachweis:** Alle Testfälle bestehen; `stack_testen` auf der neuen Version. Eine STACK-Frage ohne bestandene Testfälle wird nicht ausgeliefert. Weist ein Schutzdienst der Instanz das Formular ab, gibt es die Frage nur per Import; Änderungen laufen deshalb immer über eine neue Version.
5. **In den Test:** die Frage kommt wie jede Frage in einen Test (`aktivitaet_anlegen`, `test_aendern`; Skill `moodle-fragen`).

Was Lernende im Browser bekommen: den Editor und, je nach Schalter, „Lösung prüfen“ und die Musterlösung. Der Editor bewertet im Browser der Lernenden, Maxima prüft nur, dass die Auswertung zur Abgabe gehört. Deshalb stehen die Anforderungen (Ausdrücke und Punkte, ohne ihre Texte) und der Prüfkern immer im Quelltext der Seite, auch im bewerteten Test; die Texte der Anforderungen nur mit `feedback`, die Musterlösung nur mit `musterloesung`. Gegenproben bekommen Lernende nie. Das nimmt die Lehrkraft für Klausuren hin, die im Safe Exam Browser laufen; sag es ihr bei Übungstests nicht eigens, bei bewerteten Tests ohne Safe Exam Browser schon. Nach der Abgabe ist die Schaltung schreibgeschützt, das Simulieren geht weiter. Die Musterlösung steht zusätzlich im allgemeinen Feedback der Frage; wann Moodle sie zeigt, regeln die Überprüfungsoptionen des Tests (Entscheidung 3 im Skill).

### Testeinstellungen

Einstellungen setzt die Lehrkraft mit dir über `einstellungen.json` des Tests (Skill `moodle-fragen`, `references/tests.md`, „Testeinstellungen“); die Beschriftungen stehen dort, wie Moodle sie zeigt.

- **Übung** (Ergebnisse gespeichert, die Lernenden kommen wieder): Diese Werte setzt du ohne Nachfrage und nennst sie im Plan.
  - Erlaubte Versuche **unbegrenzt**, „Jeder Versuch baut auf dem letzten auf“ **ja**. Ohne das zweite beginnt jeder Versuch leer; ohne das erste ist der Stand irgendwann verbraucht.
  - Bewertung nach der einen Frage an die Lehrkraft: *unbewertet* heißt Bestwertung 0, der Test zählt nicht; *bester Versuch* heißt Bewertungsmethode **Bester Versuch** mit der Punktzahl der Frage.
  - Überprüfungsoptionen: „Der Versuch“, Punkte, Feedback und „Allgemeines Feedback“ in allen drei Spalten (direkt nach dem Versuch, später während der Test geöffnet ist, nach dem Schließen), damit Lernende ihre Lösungen jederzeit wieder aufrufen. Die Musterlösung sehen sie damit nach jedem abgegebenen Versuch; bei einer Übung ist das gewollt.
  - Kein Zeitfenster, keine Zeitbegrenzung, keine Browsersicherheit, außer die Lehrkraft will sie.
- **Prüfung**: ein Versuch, Zeitfenster und Browsersicherheit nach den Regeln von `moodle-fragen`. Überprüfungsoptionen: „Allgemeines Feedback“ erst nach dem Schließen des Tests, damit wer früh fertig ist die Musterlösung nicht sieht, bevor alle abgegeben haben; sag das im Plan.
  - Nachbewerten: Die Lehrkraft öffnet den Versuch in Moodle. Der Editor zeigt die Lösung nur lesend mit Punkten, den Anforderungen und gegebenenfalls „Nur ein Fehler“, auch wenn `feedback` aus ist; Teilpunkte für eine Lösung mit einem einzelnen Fehler trägt sie mit „Bewertung überschreiben“ ein. Dort findet sie auch Versuche mit 0 Punkten und der Meldung „Die Auswertung deiner Lösung konnte nicht bestätigt werden“. Die KI liest dafür keine Versuche; gibt die Lehrkraft eine Schaltung ohne Namen selbst in den Chat, bewertet `elektro_logik_bewerten` sie mit `abgabe: true`. Sag der Lehrkraft das, wenn sie einen Test mit Bewertung einrichtet.

## Element (Textseite, Textfeld, Aufgabe)

1. `elektro_logik_element(aufgabe, ordner?)` schreibt die HTML-Datei in `dateien/` des Ordners `ordner` (er muss im Arbeitsordner liegen) und gibt den Ausschnitt zurück: den `<iframe>` und die Papierfassung (ein Block, der nur im Druck der Seite erscheint). Neben der HTML-Datei liegen dort SVG-Bilder der Papierfassung; die Antwort nennt alle Dateien. Den Ordner bringst du so mit:
   - *bestehende Seite ändern*: der Ordner, den moocp beim Lesen angelegt hat (`aktivitaet_lesen`, `abschnitt_lesen`),
   - *neue Aktivität*: ein Ordner, den du für `aktivitaet_anlegen` vorbereitet hast (Textseite `page.html`, sonst `introeditor.html`).
   Ohne `ordner` liegt die Datei im eigenen Ordner des Plugins; dann nennst du moocp diesen Ordner als Ordner mit `dateien/`.
2. Den **Ausschnitt** (Rahmen und Papierfassung) nimmst du **unverändert** in den Text der Seite, ändere weder Klassen noch Bilder, mit einem Satz davor, der sagt, was man damit tut („Baue die Steuerung nach der Beschreibung und probiere sie mit Simulation aus.“). Rahmen und Datei folgen den Regeln von moocp für Elemente (Skill `moodle`, `references/elemente.md`); die Datei setzt keine eigene Policy, das tut moocp beim Schreiben.
3. **Einspielen** mit `aktivitaet_anlegen` oder `aendern`; die Datei wandert mit dem Ordner. Eine Datei gleichen Namens wird ersetzt. Ändert sich der Titel, ändert sich der Dateiname: Die alte Datei bleibt dann liegen, und der Verweis im Text muss auf die neue zeigen.
4. **Sag der Lehrkraft**, was Lernende sehen können: Die Datei lässt sich laden, auch Musterlösung und Anforderungen stehen darin, selbst bei ausgeschaltetem Knopf. Für Übungen ist das hingenommen; für Bewertungen gilt der Test.
5. **Druck im Notfall:** Fällt die Technik aus, druckt die Lehrkraft die Seite oder die Testvorschau (Strg+P). Dann erscheint statt des Editors die Papierfassung mit Bausteinen, Ein- und Ausgängen, Ausgangsstellung und Platz zum Zeichnen, nie die Lösung. Das setzt die Druckaufbereitung „Aufgabenblatt-Druck“ voraus; ohne sie druckt Moodles einfacher Druck die Papierfassung ebenfalls. Auch eine STACK-Frage enthält sie (die Bilder stehen als Dateien in der XML); ob sie den Import über moocp überstehen und die Testvorschau sie druckt, ist noch nicht geprüft: Bitte die Lehrkraft, die Vorschau einmal zu drucken oder die Druckvorschau anzusehen.
6. **Ansehen:** Auf einer Textseite nimmst du vor dem Sichtbarschalten ein `bildschirmfoto`; es zeigt den Ausgangszustand, nicht die Bedienung. Für ein Textfeld oder eine Beschreibung gibt es kein Bildschirmfoto; die Lehrkraft sieht nach, und du sagst ihr, worauf: bauen, simulieren, Feedback, Zwischenablage.

Was im Element geht, bestimmen die Schalter. Im Standardrahmen (`sandbox="allow-scripts"`) gibt es kein „Speichern“ als Datei und kein Vollbild; zum Sichern dient die Zwischenablage. „Öffnen …“ und „Speichern“ gehören beide zu `export` und kosten im Element die Codeausnahme. Ein Element merkt sich nichts und lädt nichts nach.

#### Herunterladen und Vollbild im Element

Beides schaltest du **nie von dir aus** ein; du berätst und fragst.

- **Herunterladen** (`anzeige.export`, Rahmen mit `allow-downloads`): „Speichern“ legt den Stand als JSON-Datei auf den Rechner der Lernenden, „Öffnen …“ liest sie wieder; beides hängt an `export`. Ohne `export` bleibt im Element nur die Zwischenablage. Sinnvoll, wenn sie ihren Stand sichern oder in einer Aufgabe als Datei abgeben sollen.
- **Vollbild** (`anzeige.vollbild`, Rahmen mit `allowfullscreen`): Der Editor füllt den Bildschirm. Lohnt bei großen Schaltungen und kleinen Bildschirmen; unkritisch, es gibt der Seite kein Recht über sich hinaus.
- **Preis:** Ein Rahmen mit mehr Rechten schreibt moocp nur mit der Codeausnahme: Die Lehrkraft sieht beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei die rote Codewarnung und entscheidet neu.
- **Im Test gibt es kein Vollbild:** STACK legt den Rahmen selbst an, ohne `allowfullscreen`, der Browser lehnt Vollbild ab, und das Plugin kann den Rahmen nicht ändern. Herunterladen geht dort mit `export` wie bisher. Setzt die Lehrkraft `vollbild` für eine Frage, sag ihr das; `elektro_logik_frage` weist in der Antwort darauf hin.
- **Ablauf:** Nenne die Rechte im Plan (welches Recht, wozu, dass moocp dafür die rote Codewarnung zeigt), hol das Ja der Lehrkraft, und schreib dann mit `code_ausnahme` (eine Begründung als Text, etwa „Lernende sollen ihren Stand als Datei speichern“) im schreibenden moocp-Werkzeug (`aktivitaet_anlegen`, `aendern` …). Ohne Ja bleibt es beim Standardrahmen: Schalter aus.

### Aufgabe

Eine **Aufgabe** mit dem Editor richtest du ohne Nachfrage so ein, dass nichts abgegeben und nichts bewertet wird (Schlüssel im Skill `moodle`, „Aufgabe (`assign`)“): Abgabetypen alle **nein**, Bewertung Typ **Keine**, Fälligkeitsdatum, letzte Abgabemöglichkeit und Erinnerung an die Bewertung **aus**. So landet die Aufgabe weder in der Bewertungsübersicht noch bei der Lehrkraft unter „Zu bewerten“. Nenn es im Plan in einem Satz.

Nur wenn die Lehrkraft ausdrücklich eine Abgabe will: Das Plugin gibt den Stand nicht selbst ab. Klär mit ihr, was Lernende abgeben (die Datei mit `export`, die der Rahmen dann herunterladen darf, siehe „Herunterladen und Vollbild im Element“, oder den kopierten Text mit `zwischenablage` als Online-Text), setz den passenden Abgabetyp und schreib es in den Text der Aktivität. Die beiden Häkchen setzt sie im Editor.
