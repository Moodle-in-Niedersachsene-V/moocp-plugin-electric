# Erzeugen und einspielen

Das Erzeugen und Einspielen gilt nach dem Ja der Lehrkraft zu den Anforderungen und nach „in Ordnung“ von `elektro_stromlaufplan_pruefen`. Wie immer bei moocp steht vor dem Schreiben ein Plan mit Ja (Skill `moodle`, `moodle-fragen`); in den Plan gehören die Stelle in Moodle (Aktivität und Ort darin, in Moodle-Sprache wie in `references/planungsgespraech.md`), Name, die Freigaben, Punkte und was die Lehrkraft in der Freigabe sieht.

Die Werkzeuge schreiben Dateien nur in den Arbeitsordner von moocp, in dem sie auch lesen; Pfade außerhalb weisen sie ab. Eine Stromlaufplanaufgabe steckt vollständig an ihrem Einsatzort; wer sie an zwei Orten einsetzt, hat zwei unabhängige Kopien.

## Test (STACK-Frage)

1. **Vorlage:** Für eine neue Frage baut `stack_xml` einmal je Sitzung eine kleine STACK-Frage mit einem Testfall und der STACK-Version der Instanz (Anleitung im Skill `moodle-fragen`, `references/stack.md`). Für eine neue Version einer bestehenden Frage ist die Vorlage die XML, die `frage_lesen` oder `fragen_lesen` von ihr gelesen hat: Daraus kommen STACK-Version, Kennung und Sachnummer. Ihr Pfad ist der Parameter `vorlage`; ihr übriger Inhalt geht nicht in die Frage.
2. `elektro_stromlaufplan_frage(aufgabe, vorlage, aufgabentext?)` schreibt die XML in den Ordner des Plugins im Arbeitsordner. Der `aufgabentext` ist HTML über dem Editor: die ausführliche Aufgabe, etwa mit einem Technologieschema als Bild (Bild und Regeln für HTML: Skill `moodle`, `references/html.md`). Ohne ihn steht bei einer neuen Frage das Feld `aufgabentext` in Absätzen dort; bei einer neuen Version bleibt der Text aus Moodle, wenn er vom Feld abweicht (die Antwort sagt es), sonst entsteht er neu aus dem Feld. Testfälle sind die Musterlösung, die leere Abgabe, jede Gegenprobe und eine Auswertung, die nicht zum abgegebenen Plan gehört (0 Punkte). Die Frage ist groß (rund 0,5 MB XML), weil der ganze Editor darin steckt; enthält die Aufgabe eine LOGO!, sind es rund 0,7 MB, weil auch der Editor der Logikaufgabe darin steckt. Moodle nimmt so große Fragen an, auch mit LOGO!.
3. **Einspielen:** eine neue Frage mit `fragen_importieren(sammlung, kategorie, datei)`; eine bestehende als neue Version mit `fragen_version_importieren` (Verlauf, Sachnummer und Plätze in Tests bleiben; Einzelheiten und Fehlerfälle im Skill `moodle-fragen`). Die Antwort von `elektro_stromlaufplan_frage` sagt, welcher der beiden Wege gilt. Gibt es im Test schon Versuche, fragst du vor dem Einspielen nach (Skill `moodle-fragen`).
4. **Nachweis:** Alle Testfälle bestehen; `stack_testen` auf der neuen Version. Eine STACK-Frage ohne bestandene Testfälle wird nicht ausgeliefert. Meldet moocp beim Einspielen „Rundlaufprobe NICHT bestanden“ mit dem einzigen Befund „Speichern des Bearbeitungsformulars abgelehnt: Der Schutzdienst vor Moodle hat das Formular angehalten …“, steht die neue Frage in Moodle; nur dieses Speichern zur Probe ging nicht. Spiel sie nicht noch einmal ein, und ruf `stack_testen` auf der neuen Version selbst auf: Beim Einspielen als neue Version lässt moocp die Testfälle nach einem solchen Befund aus. Bei jedem anderen oder zusätzlichen Befund gilt die Frage nicht als eingespielt, bis er geklärt ist.
5. **In den Test:** Die Frage kommt wie jede Frage in einen Test (`aktivitaet_anlegen`, `test_aendern`; Skill `moodle-fragen`).

**Eine Frage änderst du immer über diese Schritte, nie im Frageformular von Moodle**; rate das auch der Lehrkraft. Hat jemand sie dort trotzdem gespeichert: Mit Engine 2 oder neuer läuft sie weiter. Bei einer älteren zerstört Moodles Texteditor den Code des Editors und der Musterlösung ohne Meldung, der Kasten bleibt leer. Dann prüfst du mit `elektro_engine_pruefen` und reparierst nach dem Ja der Lehrkraft mit `elektro_engine_aktualisieren`; der Text um den Editor bleibt.

Was Lernende im Browser bekommen: den Editor und, je nach Schalter, „Lösung prüfen“ und die Musterlösung. Der Editor bewertet im Browser der Lernenden, Moodle nimmt die Punkte nur ab, wenn die Auswertung zum abgegebenen Plan gehört. Deshalb stehen die Anforderungen (Ausdrücke, Formregeln und Punkte, ohne ihre Texte) und der Prüfkern immer im Quelltext der Seite, auch im bewerteten Test; die Texte der Anforderungen nur mit `feedback`, die Musterlösung nur mit `musterloesung`. Gegenproben bekommen Lernende nie. Das nimmt die Lehrkraft für Klausuren hin, die im Safe Exam Browser laufen; sag es ihr bei Übungstests nicht eigens, bei bewerteten Tests ohne Safe Exam Browser schon. Die Musterlösung steht zusätzlich im allgemeinen Feedback der Frage; wann Moodle sie zeigt, regeln die Überprüfungsoptionen des Tests (`references/planungsgespraech.md`, „Freigaben für Schüler“).

### Testeinstellungen

Einstellungen setzt die Lehrkraft mit dir über `einstellungen.json` des Tests (Skill `moodle-fragen`, `references/tests.md`, „Testeinstellungen“); die Beschriftungen stehen dort, wie Moodle sie zeigt.

- **Übung** (Ergebnisse gespeichert, die Lernenden kommen wieder): Diese Werte hast du im Planungsgespräch als Folge des Zwecks genannt; setz sie so, außer die Lehrkraft wollte es anders, und führ sie im Plan auf.
  - Erlaubte Versuche **unbegrenzt**, „Jeder Versuch baut auf dem letzten auf“ **ja**. Ohne das zweite beginnt jeder Versuch mit der Vorgabe; ohne das erste ist der Stand irgendwann verbraucht.
  - Bewertung nach der einen Frage an die Lehrkraft: *unbewertet* heißt Bestwertung 0, der Test zählt nicht; *bester Versuch* heißt Bewertungsmethode **Bester Versuch** mit der Punktzahl der Frage.
  - Überprüfungsoptionen: „Der Versuch“, Punkte, Feedback und „Allgemeines Feedback“ in allen drei Spalten, damit Lernende ihre Pläne jederzeit wieder aufrufen. Die Musterlösung sehen sie damit nach jedem abgegebenen Versuch; bei einer Übung ist das gewollt.
  - Kein Zeitfenster, keine Zeitbegrenzung, keine Browsersicherheit, außer die Lehrkraft will sie.
- **Prüfung**: ein Versuch, Zeitfenster und Browsersicherheit nach den Regeln von `moodle-fragen`. Überprüfungsoptionen: „Allgemeines Feedback“ erst nach dem Schließen des Tests, damit wer früh fertig ist die Musterlösung nicht sieht, bevor alle abgegeben haben, außer im Planungsgespräch ist es anders entschieden.
  - Nachbewerten: Die Lehrkraft öffnet den Versuch in Moodle. Der Editor zeigt den Plan nur lesend mit Punkten und den Anforderungen, auch wenn `feedback` aus ist; Teilpunkte nach eigenem Urteil trägt sie mit „Bewertung überschreiben“ ein. Einen Einzelfehler nennt der Stromlaufplan nicht. Die KI liest dafür keine Versuche; gibt die Lehrkraft einen Plan ohne Namen selbst in den Chat, bewertet `elektro_stromlaufplan_bewerten` ihn. Sag der Lehrkraft das, wenn sie einen Test mit Bewertung einrichtet.

## Element (Textseite, Textfeld, Aufgabe)

1. `elektro_stromlaufplan_element(aufgabe, ordner?, aufgabentext?, mit_abgabe?)` schreibt die HTML-Datei in `dateien/` des Ordners `ordner` (er muss im Arbeitsordner liegen) und gibt den Ausschnitt zurück: den `<iframe>` und die Papierfassung (ein Block, der nur im Druck der Seite erscheint). Neben der HTML-Datei liegen dort die SVG-Bilder der Papierfassung (Bauteilbogen und Vorgabe, mit LOGO! auch Bausteine und ein vorgegebenes Programm); die Antwort nennt alle Dateien. Den Ordner bringst du so mit:
   - *bestehende Seite ändern*: der Ordner, den moocp beim Lesen angelegt hat (`aktivitaet_lesen`, `abschnitt_lesen`),
   - *neue Aktivität*: ein Ordner, den du für `aktivitaet_anlegen` vorbereitet hast (Textseite `page.html`, sonst `introeditor.html`).
   In der Druckfassung steht das Feld `aufgabentext` in Absätzen, oder dein HTML aus dem Parameter `aufgabentext`; weicht sie in der gelesenen Seite vom Feld ab, bleibt sie ohne den Parameter unverändert.
   Ohne `ordner` liegt die Datei im eigenen Ordner des Plugins; dann nennst du moocp diesen Ordner als Ordner mit `dateien/`.
2. Den **Ausschnitt** (Rahmen und Papierfassung) nimmst du **unverändert** in den Text der Seite, mit einem Satz davor, der sagt, was man damit tut („Zeichne den Stromlaufplan nach der Beschreibung und probiere ihn in der Simulation aus.“). Rahmen und Datei folgen den Regeln von moocp für Elemente (Skill `moodle`, `references/elemente.md`). Der **Aufgabentext** steht genau einmal: über dem Rahmen, als Text der Seite; von dort lesen ihn Lernende, und von dort wird er gedruckt. Die Papierfassung enthält ihn nicht. Die Antwort nennt das HTML dafür; setz es vor den Rahmen, wenn es dort fehlt. Steht der Text einer älteren Seite nur in der Papierfassung, sagt die Antwort es: Kläre mit der Lehrkraft, ob er über den Rahmen soll.
3. **Einspielen** mit `aktivitaet_anlegen` oder `aendern`; die Datei wandert mit dem Ordner. Eine Datei gleichen Namens wird ersetzt; den Rahmen im Text ersetzt du jedes Mal durch den Ausschnitt der neuen Antwort, auch bei gleichem Namen, und änderst ihn nie von Hand. Trägt der neue Ausschnitt mehr Rechte als der alte Rahmen (`allow-downloads`, `allowfullscreen`), frag vorher die Lehrkraft (Codeausnahme oder `export`/`vollbild` aus). Ändert sich der Titel, ändert sich der Dateiname: Die alte Datei bleibt dann liegen, und der Verweis im Text muss auf die neue zeigen.
4. **Sag der Lehrkraft**, was Lernende sehen können: Die Datei trägt die vollständige Aufgabe und lässt sich laden, auch Musterlösung, Anforderungen und Gegenproben, selbst bei ausgeschaltetem Knopf. Für Übungen ist das hingenommen; für Bewertungen gilt der Test.
5. **Ansehen:** Auf einer Textseite nimmst du vor dem Sichtbarschalten ein `bildschirmfoto`; es zeigt den Ausgangszustand, nicht die Bedienung. Für ein Textfeld oder eine Beschreibung gibt es kein Bildschirmfoto; die Lehrkraft sieht nach, und du sagst ihr, worauf: zeichnen, beschriften, simulieren, „Lösung prüfen“, Zwischenablage.

Ein Element merkt sich selbst nichts; beim Neuladen beginnt es mit der Vorgabe. Nur in einer Aktivität Aufgabe mit Abgabe aus dem Editor kommt der gespeicherte Stand zurück („Aufgabe“). Im Standardrahmen gibt es kein Speichern als Datei und kein Vollbild; zum Sichern dient die Zwischenablage (`zwischenablage`).

### Herunterladen und Vollbild im Element

Beides schaltest du **nie von dir aus** ein; du berätst und fragst. `export` („Speichern“ und „Öffnen …“ als Datei, mit LOGO! auch „Aus Datei laden …“ für ihr Programm; Rahmen mit `allow-downloads`) und `vollbild` (Rahmen mit `allowfullscreen`) kosten im Element die Codeausnahme von moocp: Die Lehrkraft sieht beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei die rote Codewarnung und entscheidet neu. Nenne die Rechte im Plan (welches Recht, wozu, dass moocp dafür die rote Codewarnung zeigt), hol das Ja der Lehrkraft und schreib dann mit `code_ausnahme` (eine Begründung als Text) im schreibenden moocp-Werkzeug. Ohne Ja erzeugst du das Element mit `export` und `vollbild` auf `false` neu und ersetzt den Rahmen im Text. Im Test gibt es kein Vollbild (STACK legt den Rahmen selbst an); setzt die Lehrkraft `vollbild` für eine Frage, sag ihr das. Mit dem Abgeben aus dem Editor in einer Aktivität Aufgabe geht keines von beiden zusammen („Aufgabe“).

### Aufgabe

In einer **Aktivität Aufgabe** geben Lernende ihren Stand mit „Abgeben“ direkt aus dem Editor ab und finden ihn beim nächsten Öffnen wieder. Dafür braucht es zweierlei: das Element mit `mit_abgabe: true` und den Abgabebaustein von moocp, ein festes Skript in der Beschreibung, das den Stand ins Abgabefeld einträgt. Durchgespielt ist der Ablauf an Moodle 5.1 mit dem Theme Boost; an einer anderen Instanz soll die Lehrkraft ihn vor dem Einsatz einmal mit einem Testlernenden durchspielen.

#### Beraten: Wozu ist die Aufgabe da?

Klär mit der Lehrkraft, **was sie mit der Aufgabe erreichen will**, nicht, wie Moodle eingestellt sein soll. Hat sie es schon gesagt, frag nicht noch einmal. Sonst etwa: „Wozu ist die Aufgabe da? Sollen die Schüler damit üben und daran weiterarbeiten, so oft sie mögen? Oder ist es eine Arbeit, die Sie am Ende bewerten?“ Fragen wie „Sollen mehrere Abgaben möglich sein?“ oder „Entwurf oder endgültig?“ stellst du nicht: Die Antwort leitest du ab, nennst sie im Planungsgespräch als Folge für Schüler und Lehrkraft und fragst nur nach, was offen bleibt.

- **Üben.** Die Schüler kommen wieder, so oft sie mögen, arbeiten an ihrem letzten Stand weiter und geben eine neue Fassung ab. Jede neue Fassung ersetzt die vorige; die Lehrkraft sieht also immer die letzte, und auf die kommt es beim Üben an. Sollen Punkte von selbst entstehen oder frühere Fassungen erhalten bleiben, ist die Übung im Test besser aufgehoben (oben, „Übung“).
- **Bewerten.** Die Schüler arbeiten, solange sie brauchen, und geben einmal verbindlich ab; das bestätigen sie eigens, danach ändert sich nichts mehr. Offen und mit der Lehrkraft zu klären: Bis wann? Wie viele Punkte? Und was geschieht, wenn jemand zu früh abgegeben hat oder nachbessern soll? Vorschlag: Die Lehrkraft öffnet die Abgabe im Einzelfall wieder. Sag dazu, was diese Form nicht leistet: Die Lehrkraft beurteilt selbst, Moodle bekommt keine Punkte aus dem Editor; und in der Seite können Schüler die Musterlösung und die Anforderungen auslesen, auch wenn der Knopf aus ist. Für eine Klassenarbeit empfiehlst du deshalb den Test.
- **Nur zeigen und ausprobieren.** Die Lehrkraft will nichts sehen und nichts einsammeln: ohne Abgabe, siehe unten.

#### Einstellungen

Die Schlüssel stehen im Skill `moodle` („Aufgabe (`assign`)“). `abgabebaustein_setzen` stellt selbst ein oder verlangt: Abgabetaste muss gedrückt werden (`submissiondrafts`) **ja**, Texteingabe online **ja** ohne Wortbegrenzung, Beschreibung immer anzeigen, keine Zeitbegrenzung. Eine Gruppenabgabe ist erlaubt und bleibt, wie die Lehrkraft sie will: Die Gruppe hat eine gemeinsame Abgabe und bekommt ihren Stand zurück; arbeiten mehrere gleichzeitig, gilt der zuletzt gespeicherte, sag ihr das. Mit der Abgabetaste ist jedes Speichern zuerst ein Entwurf, den Lernende weiter bearbeiten; verbindlich wird er erst mit „Aufgabe abgeben“. Auf der Seite „Abgabe bearbeiten“ rollt der Baustein nach „Abgeben“ zu Moodles Speichern-Knopf und zeigt dort seinen Hinweis; wer die Seite mit Änderungen verlässt, die nicht abgegeben sind, wird vom Browser gefragt. Daraus folgt für die beiden Zwecke:

| | Üben | Bewerten |
|---|---|---|
| Weg der Lernenden | „Abgeben“ im Editor, dann in Moodle speichern; fertig, beliebig oft. „Aufgabe abgeben“ brauchen sie nicht | „Abgeben“ im Editor, in Moodle speichern, beliebig oft; am Ende einmal „Aufgabe abgeben“ und bestätigen |
| Bewertung (`grade`) | Typ **Kein** | Punkte oder Notenstufen nach Wunsch |
| Termine | alle **aus** | Fälligkeit und, wenn danach nichts mehr kommen soll, letzte Abgabemöglichkeit; Erinnerung an die Bewertung **aus** oder nach der Fälligkeit |
| Eigenständigkeitserklärung (`requiresubmissionstatement`) | **nein** | auf Wunsch **ja** |
| Weitere Versuche (`maxattempts`, `attemptreopenmethod`) | nicht nötig: Der Entwurf bleibt offen | nicht von selbst; die Lehrkraft öffnet im Einzelfall |
| „Lösung prüfen“ (`feedback`) | **an** | mit der Lehrkraft klären; Vorschlag **aus** |
| Zwischenablage (`zwischenablage`) | **an** | **an** |

Die Zwischenablage ist in beiden Fällen der Weg von Hand, falls das Abgeben einmal nicht geht, und der Weg, auf dem die Lehrkraft einen abgegebenen Stand öffnet. `export` und `vollbild` bleiben **aus**: Der Abgabebaustein nimmt nur einen Rahmen ohne zusätzliche Rechte an, und das Werkzeug lehnt die Verbindung ab. Will die Lehrkraft eines von beiden, sag ihr, dass sie sich zwischen ihm und dem Abgeben aus dem Editor entscheidet. Mehr Platz haben Lernende hier trotzdem: Über dem Editor setzt der Abgabebaustein den Knopf „Großansicht“, mit dem er das Browserfenster füllt; „Abgeben“ beendet sie. Einzustellen ist dafür nichts.

In den Arbeitsauftrag schreibst du den Weg in zwei Sätzen, passend zum Zweck. Beim Üben: „Drücke im Editor „Abgeben“ und speichere dann mit dem Knopf von Moodle. Du kannst jederzeit wiederkommen, weiterarbeiten und neu abgeben.“ Beim Bewerten: „Drücke im Editor „Abgeben“ und speichere; bis zum Abgabetermin kannst du weiterarbeiten. Bist du fertig, drücke „Aufgabe abgeben“; danach kannst du nichts mehr ändern.“

#### Einrichten

1. Element mit `elektro_stromlaufplan_element` und `mit_abgabe: true` erzeugen, den Ausschnitt in die Beschreibung (`introeditor.html`) und die Aufgabe mit den Einstellungen oben schreiben. In der Beschreibung steht höchstens ein Element, das abgibt.
2. Dann `abgabebaustein_setzen` (Skill `moodle`) mit Nummer und genauem Namen der Aufgabe, aktion `einfuegen`. Sag der Lehrkraft vorher im Plan, dass dafür ein Skript von moocp auf der Aufgabenseite läuft, was es tut (den Stand eintragen und den eigenen gespeicherten Stand zurückgeben) und dass moocp dafür das rote Fenster zeigt. Lehnt sie ab, bleibt der Weg von Hand: In „Datei“ kopieren die Lernenden ihren Stand in die Zwischenablage und fügen ihn als Online-Text ein.
3. Den Baustein schreibst und änderst du nie selbst und lässt ihn bei jeder späteren Änderung der Beschreibung stehen. Geht das Abgeben nicht mehr, rufst du `abgabebaustein_setzen` mit aktion `tauschen` auf.
4. **Probe:** Bitte die Lehrkraft, vor dem Einsatz alles einmal mit einem Testlernenden durchzuspielen: abgeben, speichern, die Aufgabe neu öffnen (steht der Stand da?), weiterarbeiten und neu abgeben. Beim Üben: ob sie die gespeicherte Fassung sieht, obwohl Moodle sie als Entwurf führt. Beim Bewerten: „Aufgabe abgeben“, ob danach nichts mehr änderbar ist, und wie sie die Abgabe wieder öffnet (Zurücksetzen in den Entwurf behält den Stand; bei einem neuen Versuch prüft sie, ob er leer beginnt). Als Lehrkraft sieht sie im Editor keinen Knopf „Abgeben“; das ist kein Fehler.

Rechne damit, dass die Abgabetaste feststeht, sobald es Abgaben gibt: Wird aus einer vorhandenen Aufgabe mit Abgaben eine mit Abgabebaustein und passt sie nicht, lehnt moocp ab; dann legst du eine neue Aufgabe an.

#### Was die Lehrkraft sieht

In der Abgabe steht als Online-Text ein Satz, dass dies der Stand des Elements ist, und darunter eine lange Zeichenfolge ab `MOOCP-STAND`. Sie enthält den Plan, lesen kann man sie so nicht. Zum Ansehen kopiert die Lehrkraft den Text, öffnet die Aufgabe (oder die Seite „Ausprobieren“ im Editor, den du ihr öffnest) und wählt „Datei“ → „Aus Zwischenablage laden“; der Satz davor darf mitkopiert sein. Ist die Zeichenfolge unvollständig oder verändert, sagt der Editor es und lädt nichts. moocp und du lesen keine Abgaben. In der Moodle-App erscheint der Knopf „Abgeben“ nicht; Lernende öffnen die Aufgabe im Browser.

Änderst du die Aufgabe, nachdem Lernende abgegeben haben, lädt ein alter Stand nicht mehr, sobald eine gesperrte Vorgabe anders ist. Dann sagt der Editor es, und die Abgabe bleibt unverändert in Moodle. Sag das der Lehrkraft vorher.

#### Ohne Abgabe

Will die Lehrkraft nichts einsammeln, erzeugst du das Element ohne `mit_abgabe` und richtest die Aufgabe so ein, dass nichts abgegeben und nichts bewertet wird: Abgabetypen alle **nein**, Bewertung Typ **Kein**, Fälligkeitsdatum, letzte Abgabemöglichkeit und Erinnerung an die Bewertung **aus**. So landet sie weder in der Bewertungsübersicht noch bei der Lehrkraft unter „Zu bewerten“. Nenn es im Plan in einem Satz.

## Papier

Element und Testfrage tragen eine Papierfassung. Druckt die Lehrkraft die Moodle-Seite oder die Testvorschau (Strg+P), erscheint statt des Editors der Aufgabentext, ein Bogen mit allen Bauteilen, eine Tabelle der Betriebsmittel, die Vorgabe (falls die Aufgabe eine hat) und Karofelder zum Zeichnen, nie die Lösung. Mit LOGO! folgen die Zuordnungsliste (ausgefüllt nur, was die Vorgabe einträgt), die Bausteine, ein vorgegebenes Programm und eigene Karofelder dafür. In Moodle ist der Druck einer Textseite erprobt, der Druck der Testvorschau noch nicht: Bitte die Lehrkraft, nach dem ersten Einspielen die Vorschau einmal zu bedienen und die Druckvorschau anzusehen.
