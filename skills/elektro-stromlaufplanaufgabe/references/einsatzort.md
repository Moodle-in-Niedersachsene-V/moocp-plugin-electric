# Erzeugen und einspielen

Gilt nach dem Ja der Lehrkraft zu den Anforderungen und nach „in Ordnung“ von `elektro_stromlaufplan_pruefen`. Wie immer bei moocp steht vor dem Schreiben ein Plan mit Ja (Skill `moodle`, `moodle-fragen`); in den Plan gehören die Stelle in Moodle (Aktivität und Ort darin, in Moodle-Sprache wie in `SKILL.md`), Name, die Freigaben, Punkte und was die Lehrkraft in der Freigabe sieht.

Die Werkzeuge schreiben Dateien nur in den Arbeitsordner von moocp, in dem sie auch lesen; Pfade außerhalb weisen sie ab. Eine Stromlaufplanaufgabe steckt vollständig an ihrem Einsatzort; wer sie an zwei Orten einsetzt, hat zwei unabhängige Kopien.

## Test (STACK-Frage)

1. **Vorlage:** Für eine neue Frage baut `stack_xml` einmal je Sitzung eine kleine STACK-Frage mit einem Testfall und der STACK-Version der Instanz (Anleitung im Skill `moodle-fragen`, `references/stack.md`). Für eine neue Version einer bestehenden Frage ist die Vorlage die XML, die `frage_lesen` oder `fragen_lesen` von ihr gelesen hat: Daraus kommen STACK-Version, Kennung und Sachnummer. Ihr Pfad ist der Parameter `vorlage`; ihr übriger Inhalt geht nicht in die Frage.
2. `elektro_stromlaufplan_frage(aufgabe, vorlage, aufgabentext?)` schreibt die XML in den Ordner des Plugins im Arbeitsordner. Der `aufgabentext` ist HTML über dem Editor: die ausführliche Aufgabe, etwa mit einem Technologieschema als Bild (Bild und Regeln für HTML: Skill `moodle`, `references/html.md`). Ohne ihn steht bei einer neuen Frage das Feld `aufgabentext` in Absätzen dort; bei einer neuen Version bleibt der Text aus Moodle, wenn er vom Feld abweicht (die Antwort sagt es), sonst entsteht er neu aus dem Feld. Testfälle sind die Musterlösung, die leere Abgabe, jede Gegenprobe und eine Auswertung, die nicht zum abgegebenen Plan gehört (0 Punkte). Die Frage ist groß (rund 1,3 MB XML), weil der ganze Editor darin steckt; enthält die Aufgabe eine LOGO!, sind es rund 1,8 MB, weil auch der Editor der Logikaufgabe darin steckt. Eine so große Frage ist in Moodle noch nicht erprobt.
3. **Einspielen:** eine neue Frage mit `fragen_importieren(sammlung, kategorie, datei)`; eine bestehende als neue Version mit `fragen_version_importieren` (Verlauf, Sachnummer und Plätze in Tests bleiben; Einzelheiten und Fehlerfälle im Skill `moodle-fragen`). Die Antwort von `elektro_stromlaufplan_frage` sagt, welcher der beiden Wege gilt. Gibt es im Test schon Versuche, fragst du vor dem Einspielen nach (Skill `moodle-fragen`).
4. **Nachweis:** Alle Testfälle bestehen; `stack_testen` auf der neuen Version. Eine STACK-Frage ohne bestandene Testfälle wird nicht ausgeliefert.
5. **In den Test:** Die Frage kommt wie jede Frage in einen Test (`aktivitaet_anlegen`, `test_aendern`; Skill `moodle-fragen`).

Was Lernende im Browser bekommen: den Editor und, je nach Schalter, „Lösung prüfen“ und die Musterlösung. Der Editor bewertet im Browser der Lernenden, Moodle nimmt die Punkte nur ab, wenn die Auswertung zum abgegebenen Plan gehört. Deshalb stehen die Anforderungen (Ausdrücke, Formregeln und Punkte, ohne ihre Texte) und der Prüfkern immer im Quelltext der Seite, auch im bewerteten Test; die Texte der Anforderungen nur mit `feedback`, die Musterlösung nur mit `musterloesung`. Gegenproben bekommen Lernende nie. Das nimmt die Lehrkraft für Klausuren hin, die im Safe Exam Browser laufen; sag es ihr bei Übungstests nicht eigens, bei bewerteten Tests ohne Safe Exam Browser schon. Die Musterlösung steht zusätzlich im allgemeinen Feedback der Frage; wann Moodle sie zeigt, regeln die Überprüfungsoptionen des Tests (Entscheidung 3 im Skill).

### Testeinstellungen

Einstellungen setzt die Lehrkraft mit dir über `einstellungen.json` des Tests (Skill `moodle-fragen`, `references/tests.md`, „Testeinstellungen“); die Beschriftungen stehen dort, wie Moodle sie zeigt.

- **Übung** (Ergebnisse gespeichert, die Lernenden kommen wieder): Diese Werte setzt du ohne Nachfrage und nennst sie im Plan.
  - Erlaubte Versuche **unbegrenzt**, „Jeder Versuch baut auf dem letzten auf“ **ja**. Ohne das zweite beginnt jeder Versuch mit der Vorgabe; ohne das erste ist der Stand irgendwann verbraucht.
  - Bewertung nach der einen Frage an die Lehrkraft: *unbewertet* heißt Bestwertung 0, der Test zählt nicht; *bester Versuch* heißt Bewertungsmethode **Bester Versuch** mit der Punktzahl der Frage.
  - Überprüfungsoptionen: „Der Versuch“, Punkte, Feedback und „Allgemeines Feedback“ in allen drei Spalten, damit Lernende ihre Pläne jederzeit wieder aufrufen. Die Musterlösung sehen sie damit nach jedem abgegebenen Versuch; bei einer Übung ist das gewollt.
  - Kein Zeitfenster, keine Zeitbegrenzung, keine Browsersicherheit, außer die Lehrkraft will sie.
- **Prüfung**: ein Versuch, Zeitfenster und Browsersicherheit nach den Regeln von `moodle-fragen`. Überprüfungsoptionen: „Allgemeines Feedback“ erst nach dem Schließen des Tests, damit wer früh fertig ist die Musterlösung nicht sieht, bevor alle abgegeben haben; sag das im Plan.
  - Nachbewerten: Die Lehrkraft öffnet den Versuch in Moodle. Der Editor zeigt den Plan nur lesend mit Punkten und den Anforderungen, auch wenn `feedback` aus ist; Teilpunkte nach eigenem Urteil trägt sie mit „Bewertung überschreiben“ ein. Einen Einzelfehler nennt der Stromlaufplan nicht. Die KI liest dafür keine Versuche; gibt die Lehrkraft einen Plan ohne Namen selbst in den Chat, bewertet `elektro_stromlaufplan_bewerten` ihn. Sag der Lehrkraft das, wenn sie einen Test mit Bewertung einrichtet.

## Element (Textseite, Textfeld, Aufgabe)

1. `elektro_stromlaufplan_element(aufgabe, ordner?, aufgabentext?)` schreibt die HTML-Datei in `dateien/` des Ordners `ordner` (er muss im Arbeitsordner liegen) und gibt den Ausschnitt zurück: den `<iframe>` und die Papierfassung (ein Block, der nur im Druck der Seite erscheint). Neben der HTML-Datei liegen dort die SVG-Bilder der Papierfassung (Bauteilbogen und Vorgabe); die Antwort nennt alle Dateien. Den Ordner bringst du so mit:
   - *bestehende Seite ändern*: der Ordner, den moocp beim Lesen angelegt hat (`aktivitaet_lesen`, `abschnitt_lesen`),
   - *neue Aktivität*: ein Ordner, den du für `aktivitaet_anlegen` vorbereitet hast (Textseite `page.html`, sonst `introeditor.html`).
   In der Druckfassung steht das Feld `aufgabentext` in Absätzen, oder dein HTML aus dem Parameter `aufgabentext`; weicht sie in der gelesenen Seite vom Feld ab, bleibt sie ohne den Parameter unverändert.
   Ohne `ordner` liegt die Datei im eigenen Ordner des Plugins; dann nennst du moocp diesen Ordner als Ordner mit `dateien/`.
2. Den **Ausschnitt** (Rahmen und Papierfassung) nimmst du **unverändert** in den Text der Seite, mit einem Satz davor, der sagt, was man damit tut („Zeichne den Stromlaufplan nach der Beschreibung und probiere ihn in der Simulation aus.“). Rahmen und Datei folgen den Regeln von moocp für Elemente (Skill `moodle`, `references/elemente.md`).
3. **Einspielen** mit `aktivitaet_anlegen` oder `aendern`; die Datei wandert mit dem Ordner. Eine Datei gleichen Namens wird ersetzt; den Rahmen im Text ersetzt du jedes Mal durch den Ausschnitt der neuen Antwort, auch bei gleichem Namen, und änderst ihn nie von Hand. Trägt der neue Ausschnitt mehr Rechte als der alte Rahmen (`allow-downloads`, `allowfullscreen`), frag vorher die Lehrkraft (Codeausnahme oder `export`/`vollbild` aus). Ändert sich der Titel, ändert sich der Dateiname: Die alte Datei bleibt dann liegen, und der Verweis im Text muss auf die neue zeigen.
4. **Sag der Lehrkraft**, was Lernende sehen können: Die Datei trägt die vollständige Aufgabe und lässt sich laden, auch Musterlösung, Anforderungen und Gegenproben, selbst bei ausgeschaltetem Knopf. Für Übungen ist das hingenommen; für Bewertungen gilt der Test.
5. **Ansehen:** Auf einer Textseite nimmst du vor dem Sichtbarschalten ein `bildschirmfoto`; es zeigt den Ausgangszustand, nicht die Bedienung. Für ein Textfeld oder eine Beschreibung gibt es kein Bildschirmfoto; die Lehrkraft sieht nach, und du sagst ihr, worauf: zeichnen, beschriften, simulieren, „Lösung prüfen“, Zwischenablage.

Ein Element merkt sich nichts; beim Neuladen beginnt es mit der Vorgabe. Im Standardrahmen gibt es kein Speichern als Datei und kein Vollbild; zum Sichern dient die Zwischenablage (`zwischenablage`).

### Herunterladen und Vollbild im Element

Beides schaltest du **nie von dir aus** ein; du berätst und fragst. `export` („Speichern“ und „Öffnen …“ als Datei, mit LOGO! auch „Aus Datei laden …“ für ihr Programm; Rahmen mit `allow-downloads`) und `vollbild` (Rahmen mit `allowfullscreen`) kosten im Element die Codeausnahme von moocp: Die Lehrkraft sieht beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei die rote Codewarnung und entscheidet neu. Nenne die Rechte im Plan (welches Recht, wozu, dass moocp dafür die rote Codewarnung zeigt), hol das Ja der Lehrkraft und schreib dann mit `code_ausnahme` (eine Begründung als Text) im schreibenden moocp-Werkzeug. Ohne Ja erzeugst du das Element mit `export` und `vollbild` auf `false` neu und ersetzt den Rahmen im Text. Im Test gibt es kein Vollbild (STACK legt den Rahmen selbst an); setzt die Lehrkraft `vollbild` für eine Frage, sag ihr das.

### Aufgabe

Eine **Aufgabe** mit dem Editor richtest du ohne Nachfrage so ein, dass nichts abgegeben und nichts bewertet wird (Schlüssel im Skill `moodle`, „Aufgabe (`assign`)“): Abgabetypen alle **nein**, Bewertung Typ **Keine**, Fälligkeitsdatum, letzte Abgabemöglichkeit und Erinnerung an die Bewertung **aus**. Nenn es im Plan in einem Satz. Nur wenn die Lehrkraft ausdrücklich eine Abgabe will: Das Plugin gibt den Stand nicht selbst ab. Klär mit ihr, was Lernende abgeben (die Datei mit `export` oder den kopierten Text mit `zwischenablage` als Online-Text), setz den passenden Abgabetyp und schreib es in den Text der Aktivität.

## Papier

Element und Testfrage tragen eine Papierfassung. Druckt die Lehrkraft die Moodle-Seite oder die Testvorschau (Strg+P), erscheint statt des Editors der Aufgabentext, ein Bogen mit allen Bauteilen, eine Tabelle der Betriebsmittel, die Vorgabe (falls die Aufgabe eine hat) und Karofelder zum Zeichnen, nie die Lösung. Eine LOGO! erscheint nur als Symbol; Zuordnungsliste und Programm druckt die Fassung nicht. In Moodle ist das noch nicht erprobt (ebenso, ob die große Frage den Import übersteht und wie lange sie lädt): Bitte die Lehrkraft, nach dem ersten Einspielen die Vorschau einmal zu bedienen und die Druckvorschau anzusehen.
