# Erzeugen und einspielen

Das Erzeugen und Einspielen gilt nach dem Ja der Lehrkraft zu den Anforderungen und nach „in Ordnung“ von `elektro_logik_pruefen`. Wie immer bei moocp steht vor dem Schreiben ein Plan mit Ja (Skill `moodle`, `moodle-fragen`); in den Plan gehören die Stelle in Moodle (Aktivität und Ort darin, in Moodle-Sprache wie in `references/planungsgespraech.md`), Name, die Schalter, Punkte und was die Lehrkraft in der Freigabe sieht.

Die Werkzeuge schreiben Dateien nur in den Arbeitsordner von moocp, in dem sie auch lesen; Pfade außerhalb weisen sie ab.

## Test (STACK-Frage)

1. **Vorlage:** Für eine neue Frage baut `stack_xml` einmal je Sitzung eine kleine STACK-Frage mit einem Testfall und der STACK-Version der Instanz (Anleitung im Skill `moodle-fragen`, `references/stack.md`). Für eine neue Version einer bestehenden Frage ist die Vorlage die XML, die `frage_lesen` oder `fragen_lesen` von ihr gelesen hat: Daraus kommen STACK-Version, Kennung und Sachnummer. Ihr Pfad ist der Parameter `vorlage`; ihr übriger Inhalt geht nicht in die Frage.
2. `elektro_logik_frage(aufgabe, vorlage, aufgabentext?)` schreibt die XML in den Ordner des Plugins im Arbeitsordner. Der `aufgabentext` ist HTML über dem Editor: die ausführliche Aufgabe, meist mit dem Technologieschema als Bild (Bild und Regeln für HTML: Skill `moodle`, `references/html.md`). Ohne ihn steht bei einer neuen Frage das Feld `aufgabentext` in Absätzen dort; bei einer neuen Version bleibt der Text aus Moodle, wenn er vom Feld abweicht (die Antwort sagt es), sonst entsteht er neu aus dem Feld. Die Antwort nennt Pfad, Sachnummer, Punkte und Testfälle (Musterlösung, leere Abgabe, jede Gegenprobe).
3. **Einspielen:** eine neue Frage mit `fragen_importieren(sammlung, kategorie, datei)`; eine bestehende als neue Version mit `fragen_version_importieren` (Verlauf, Sachnummer und Plätze in Tests bleiben; Einzelheiten und Fehlerfälle im Skill `moodle-fragen`). Die Antwort von `elektro_logik_frage` sagt, welcher der beiden Wege gilt. Eine neue Frage bekommt ihre Sachnummer aus dem Titel der Logikaufgabe.
4. **Nachweis:** Alle Testfälle bestehen; `stack_testen` auf der neuen Version. Eine STACK-Frage ohne bestandene Testfälle wird nicht ausgeliefert. Weist ein Schutzdienst der Instanz das Formular ab, gibt es die Frage nur per Import; Änderungen laufen deshalb immer über eine neue Version.
5. **In den Test:** die Frage kommt wie jede Frage in einen Test (`aktivitaet_anlegen`, `test_aendern`; Skill `moodle-fragen`).

Was Lernende im Browser bekommen: den Editor und, je nach Schalter, „Lösung prüfen“ und die Musterlösung. Der Editor bewertet im Browser der Lernenden, Maxima prüft nur, dass die Auswertung zur Abgabe gehört. Deshalb stehen die Anforderungen (Ausdrücke und Punkte, ohne ihre Texte) und der Prüfkern immer im Quelltext der Seite, auch im bewerteten Test; die Texte der Anforderungen nur mit `feedback`, die Musterlösung nur mit `musterloesung`. Gegenproben bekommen Lernende nie. Das nimmt die Lehrkraft für Klausuren hin, die im Safe Exam Browser laufen; sag es ihr bei Übungstests nicht eigens, bei bewerteten Tests ohne Safe Exam Browser schon. Nach der Abgabe ist die Schaltung schreibgeschützt, das Simulieren geht weiter. Die Musterlösung steht zusätzlich im allgemeinen Feedback der Frage; wann Moodle sie zeigt, regeln die Überprüfungsoptionen des Tests (`references/planungsgespraech.md`, „Freigaben für Schüler“).

### Testeinstellungen

Einstellungen setzt die Lehrkraft mit dir über `einstellungen.json` des Tests (Skill `moodle-fragen`, `references/tests.md`, „Testeinstellungen“); die Beschriftungen stehen dort, wie Moodle sie zeigt.

- **Übung** (Ergebnisse gespeichert, die Lernenden kommen wieder): Diese Werte hast du im Planungsgespräch als Folge des Zwecks genannt; setz sie so, außer die Lehrkraft wollte es anders, und führ sie im Plan auf.
  - Erlaubte Versuche **unbegrenzt**, „Jeder Versuch baut auf dem letzten auf“ **ja**. Ohne das zweite beginnt jeder Versuch leer; ohne das erste ist der Stand irgendwann verbraucht.
  - Bewertung nach der einen Frage an die Lehrkraft: *unbewertet* heißt Bestwertung 0, der Test zählt nicht; *bester Versuch* heißt Bewertungsmethode **Bester Versuch** mit der Punktzahl der Frage.
  - Überprüfungsoptionen: „Der Versuch“, Punkte, Feedback und „Allgemeines Feedback“ in allen drei Spalten (direkt nach dem Versuch, später während der Test geöffnet ist, nach dem Schließen), damit Lernende ihre Lösungen jederzeit wieder aufrufen. Die Musterlösung sehen sie damit nach jedem abgegebenen Versuch; bei einer Übung ist das gewollt.
  - Kein Zeitfenster, keine Zeitbegrenzung, keine Browsersicherheit, außer die Lehrkraft will sie.
- **Prüfung**: ein Versuch, Zeitfenster und Browsersicherheit nach den Regeln von `moodle-fragen`. Überprüfungsoptionen: „Allgemeines Feedback“ erst nach dem Schließen des Tests, damit wer früh fertig ist die Musterlösung nicht sieht, bevor alle abgegeben haben, außer im Planungsgespräch ist es anders entschieden.
  - Nachbewerten: Die Lehrkraft öffnet den Versuch in Moodle. Der Editor zeigt die Lösung nur lesend mit Punkten, den Anforderungen und gegebenenfalls „Nur ein Fehler“, auch wenn `feedback` aus ist; Teilpunkte für eine Lösung mit einem einzelnen Fehler trägt sie mit „Bewertung überschreiben“ ein. Dort findet sie auch Versuche mit 0 Punkten und der Meldung „Die Auswertung deiner Lösung konnte nicht bestätigt werden“. Die KI liest dafür keine Versuche; gibt die Lehrkraft eine Schaltung ohne Namen selbst in den Chat, bewertet `elektro_logik_bewerten` sie mit `abgabe: true`. Sag der Lehrkraft das, wenn sie einen Test mit Bewertung einrichtet.

## Element (Textseite, Textfeld, Aufgabe)

1. `elektro_logik_element(aufgabe, ordner?, aufgabentext?, mit_abgabe?)` schreibt die HTML-Datei in `dateien/` des Ordners `ordner` (er muss im Arbeitsordner liegen) und gibt den Ausschnitt zurück: den `<iframe>` und die Papierfassung (ein Block, der nur im Druck der Seite erscheint). Neben der HTML-Datei liegen dort SVG-Bilder der Papierfassung; die Antwort nennt alle Dateien. Den Ordner bringst du so mit:
   - *bestehende Seite ändern*: der Ordner, den moocp beim Lesen angelegt hat (`aktivitaet_lesen`, `abschnitt_lesen`),
   - *neue Aktivität*: ein Ordner, den du für `aktivitaet_anlegen` vorbereitet hast (Textseite `page.html`, sonst `introeditor.html`).
   In der Druckfassung steht das Feld `aufgabentext` in Absätzen, oder dein HTML aus dem Parameter `aufgabentext`; weicht sie in der gelesenen Seite vom Feld ab, bleibt sie ohne den Parameter unverändert.
   Ohne `ordner` liegt die Datei im eigenen Ordner des Plugins; dann nennst du moocp diesen Ordner als Ordner mit `dateien/`.
2. Den **Ausschnitt** (Rahmen und Papierfassung) nimmst du **unverändert** in den Text der Seite, ändere weder Klassen noch Bilder, mit einem Satz davor, der sagt, was man damit tut („Baue die Steuerung nach der Beschreibung und probiere sie mit Simulation aus.“). Rahmen und Datei folgen den Regeln von moocp für Elemente (Skill `moodle`, `references/elemente.md`); die Datei setzt keine eigene Policy, das tut moocp beim Schreiben.
3. **Einspielen** mit `aktivitaet_anlegen` oder `aendern`; die Datei wandert mit dem Ordner. Eine Datei gleichen Namens wird ersetzt; den Rahmen im Text ersetzt du jedes Mal durch den Ausschnitt der neuen Antwort, auch bei gleichem Namen, und änderst ihn nie von Hand. Trägt der neue Ausschnitt mehr Rechte als der alte Rahmen, frag vorher die Lehrkraft (Codeausnahme oder `export`/`vollbild` aus). Ändert sich der Titel, ändert sich der Dateiname: Die alte Datei bleibt dann liegen, und der Verweis im Text muss auf die neue zeigen.
4. **Sag der Lehrkraft**, was Lernende sehen können: Die Datei lässt sich laden, auch Musterlösung und Anforderungen stehen darin, selbst bei ausgeschaltetem Knopf. Für Übungen ist das hingenommen; für Bewertungen gilt der Test.
5. **Druck im Notfall:** Fällt die Technik aus, druckt die Lehrkraft die Seite oder die Testvorschau (Strg+P). Dann erscheint statt des Editors die Papierfassung mit Bausteinen, Ein- und Ausgängen, Ausgangsstellung und Platz zum Zeichnen, nie die Lösung. Das setzt die Druckaufbereitung „Aufgabenblatt-Druck“ voraus; ohne sie druckt Moodles einfacher Druck die Papierfassung ebenfalls. Auch eine STACK-Frage enthält sie (die Bilder stehen als Dateien in der XML); ob sie den Import über moocp überstehen und die Testvorschau sie druckt, ist noch nicht geprüft: Bitte die Lehrkraft, die Vorschau einmal zu drucken oder die Druckvorschau anzusehen.
6. **Ansehen:** Auf einer Textseite nimmst du vor dem Sichtbarschalten ein `bildschirmfoto`; es zeigt den Ausgangszustand, nicht die Bedienung. Für ein Textfeld oder eine Beschreibung gibt es kein Bildschirmfoto; die Lehrkraft sieht nach, und du sagst ihr, worauf: bauen, simulieren, Feedback, Zwischenablage.

Was im Element geht, bestimmen die Schalter. Im Standardrahmen (`sandbox="allow-scripts"`) gibt es kein „Speichern“ als Datei und kein Vollbild; zum Sichern dient die Zwischenablage. „Öffnen …“ und „Speichern“ gehören beide zu `export` und kosten im Element die Codeausnahme. Ein Element merkt sich selbst nichts und lädt nichts nach; nur in einer Aktivität Aufgabe mit Abgabe aus dem Editor kommt der gespeicherte Stand zurück („Aufgabe“).

#### Herunterladen und Vollbild im Element

Beides schaltest du **nie von dir aus** ein; du berätst und fragst.

- **Herunterladen** (`anzeige.export`, Rahmen mit `allow-downloads`): „Speichern“ legt den Stand als JSON-Datei auf den Rechner der Lernenden, „Öffnen …“ liest sie wieder; beides hängt an `export`. Ohne `export` bleibt im Element nur die Zwischenablage. Ob „Speichern“ im Element klappt, hängt vom Browser ab; die Zwischenablage ist der sichere Weg (sag das der Lehrkraft nicht als Zusage für jeden Browser). Sinnvoll, wenn sie ihren Stand auf dem eigenen Rechner sichern sollen; mit dem Abgeben aus dem Editor in einer Aktivität Aufgabe geht es nicht zusammen („Aufgabe“).
- **Vollbild** (`anzeige.vollbild`, Rahmen mit `allowfullscreen`): Der Editor füllt den Bildschirm. Lohnt bei großen Schaltungen und kleinen Bildschirmen; unkritisch, es gibt der Seite kein Recht über sich hinaus.
- **Preis:** Ein Rahmen mit mehr Rechten schreibt moocp nur mit der Codeausnahme: Die Lehrkraft sieht beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei die rote Codewarnung und entscheidet neu.
- **Im Test gibt es kein Vollbild:** STACK legt den Rahmen selbst an, ohne `allowfullscreen`, der Browser lehnt Vollbild ab, und das Plugin kann den Rahmen nicht ändern. Herunterladen geht dort mit `export` wie bisher. Setzt die Lehrkraft `vollbild` für eine Frage, sag ihr das; `elektro_logik_frage` weist in der Antwort darauf hin.
- **Ablauf:** Nenne die Rechte im Plan (welches Recht, wozu, dass moocp dafür die rote Codewarnung zeigt), hol das Ja der Lehrkraft, und schreib dann mit `code_ausnahme` (eine Begründung als Text, etwa „Lernende sollen ihren Stand als Datei speichern“) im schreibenden moocp-Werkzeug (`aktivitaet_anlegen`, `aendern` …). Ohne Ja bleibt es beim Standardrahmen: Schalter aus; dann erzeugst du das Element mit `export` und `vollbild` auf `false` neu und ersetzt den Rahmen im Text, statt ihn zurückzustutzen. Liest moocp später die Aktivität, meldet es einen Rahmen mit `allow-downloads` oder `allowfullscreen` als „nicht abgeschottet“; bei einem Element, für das die Lehrkraft die Rechte freigeschaltet hat, ist das kein Fehler, und du stutzt den Rahmen nicht zurück.

### Aufgabe

In einer **Aktivität Aufgabe** geben Lernende ihren Stand mit „Abgeben“ direkt aus dem Editor ab und finden ihn beim nächsten Öffnen wieder. Dafür braucht es zweierlei: das Element mit `mit_abgabe: true` und den Abgabebaustein von moocp, ein festes Skript in der Beschreibung, das den Stand ins Abgabefeld einträgt. Durchgespielt ist der Ablauf an Moodle 5.1 mit dem Theme Boost, bisher nur mit dem Stromlaufplan-Editor; die Lehrkraft soll ihn vor dem Einsatz einmal mit einem Testlernenden durchspielen.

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
| Bewertung (`grade`) | Typ **Keine** | Punkte oder Notenstufen nach Wunsch |
| Termine | alle **aus** | Fälligkeit und, wenn danach nichts mehr kommen soll, letzte Abgabemöglichkeit; Erinnerung an die Bewertung **aus** oder nach der Fälligkeit |
| Eigenständigkeitserklärung (`requiresubmissionstatement`) | **nein** | auf Wunsch **ja** |
| Weitere Versuche (`maxattempts`, `attemptreopenmethod`) | nicht nötig: Der Entwurf bleibt offen | nicht von selbst; die Lehrkraft öffnet im Einzelfall |
| „Lösung prüfen“ (`feedback`) | **an** | mit der Lehrkraft klären; Vorschlag **aus** |
| Zwischenablage (`zwischenablage`) | **an** | **an** |

Die Zwischenablage ist in beiden Fällen der Weg von Hand, falls das Abgeben einmal nicht geht, und der Weg, auf dem die Lehrkraft einen abgegebenen Stand öffnet. `export` und `vollbild` bleiben **aus**: Der Abgabebaustein nimmt nur einen Rahmen ohne zusätzliche Rechte an, und das Werkzeug lehnt die Verbindung ab. Will die Lehrkraft eines von beiden, sag ihr, dass sie sich zwischen ihm und dem Abgeben aus dem Editor entscheidet. Mehr Platz haben Lernende hier trotzdem: Über dem Editor setzt der Abgabebaustein den Knopf „Großansicht“, mit dem er das Browserfenster füllt; „Abgeben“ beendet sie. Einzustellen ist dafür nichts.

In den Arbeitsauftrag schreibst du den Weg in zwei Sätzen, passend zum Zweck. Beim Üben: „Drücke im Editor „Abgeben“ und speichere dann mit dem Knopf von Moodle. Du kannst jederzeit wiederkommen, weiterarbeiten und neu abgeben.“ Beim Bewerten: „Drücke im Editor „Abgeben“ und speichere; bis zum Abgabetermin kannst du weiterarbeiten. Bist du fertig, drücke „Aufgabe abgeben“; danach kannst du nichts mehr ändern.“

#### Einrichten

1. Element mit `elektro_logik_element` und `mit_abgabe: true` erzeugen, den Ausschnitt in die Beschreibung (`introeditor.html`) und die Aufgabe mit den Einstellungen oben schreiben. In der Beschreibung steht höchstens ein Element, das abgibt.
2. Dann `abgabebaustein_setzen` (Skill `moodle`) mit Nummer und genauem Namen der Aufgabe, aktion `einfuegen`. Sag der Lehrkraft vorher im Plan, dass dafür ein Skript von moocp auf der Aufgabenseite läuft, was es tut (den Stand eintragen und den eigenen gespeicherten Stand zurückgeben) und dass moocp dafür das rote Fenster zeigt. Lehnt sie ab, bleibt der Weg von Hand: In „Datei“ kopieren die Lernenden ihren Stand in die Zwischenablage und fügen ihn als Online-Text ein.
3. Den Baustein schreibst und änderst du nie selbst und lässt ihn bei jeder späteren Änderung der Beschreibung stehen. Geht das Abgeben nicht mehr, rufst du `abgabebaustein_setzen` mit aktion `tauschen` auf.
4. **Probe:** Bitte die Lehrkraft, vor dem Einsatz alles einmal mit einem Testlernenden durchzuspielen: abgeben, speichern, die Aufgabe neu öffnen (steht der Stand da?), weiterarbeiten und neu abgeben. Beim Üben: ob sie die gespeicherte Fassung sieht, obwohl Moodle sie als Entwurf führt. Beim Bewerten: „Aufgabe abgeben“, ob danach nichts mehr änderbar ist, und wie sie die Abgabe wieder öffnet (Zurücksetzen in den Entwurf behält den Stand; bei einem neuen Versuch prüft sie, ob er leer beginnt). Als Lehrkraft sieht sie im Editor keinen Knopf „Abgeben“; das ist kein Fehler.

Rechne damit, dass die Abgabetaste feststeht, sobald es Abgaben gibt: Wird aus einer vorhandenen Aufgabe mit Abgaben eine mit Abgabebaustein und passt sie nicht, lehnt moocp ab; dann legst du eine neue Aufgabe an.

#### Was die Lehrkraft sieht

In der Abgabe steht als Online-Text ein Satz, dass dies der Stand des Elements ist, und darunter eine lange Zeichenfolge ab `MOOCP-STAND`. Sie enthält die Schaltung, lesen kann man sie so nicht. Zum Ansehen kopiert die Lehrkraft den Text, öffnet die Aufgabe (oder die Seite „Ausprobieren“ im Editor, den du ihr öffnest) und wählt „Datei“ → „Aus Zwischenablage laden“; der Satz davor darf mitkopiert sein. Ist die Zeichenfolge unvollständig oder verändert, sagt der Editor es und lädt nichts. moocp und du lesen keine Abgaben. In der Moodle-App erscheint der Knopf „Abgeben“ nicht; Lernende öffnen die Aufgabe im Browser.

Änderst du die Aufgabe, nachdem Lernende abgegeben haben, lädt ein alter Stand nicht mehr, sobald Titel, Ein- oder Ausgänge oder eine gesperrte Ausgangsstellung anders sind. Dann sagt der Editor es, und die Abgabe bleibt unverändert in Moodle. Sag das der Lehrkraft vorher.

#### Ohne Abgabe

Will die Lehrkraft nichts einsammeln, erzeugst du das Element ohne `mit_abgabe` und richtest die Aufgabe so ein, dass nichts abgegeben und nichts bewertet wird: Abgabetypen alle **nein**, Bewertung Typ **Keine**, Fälligkeitsdatum, letzte Abgabemöglichkeit und Erinnerung an die Bewertung **aus**. So landet sie weder in der Bewertungsübersicht noch bei der Lehrkraft unter „Zu bewerten“. Nenn es im Plan in einem Satz.
