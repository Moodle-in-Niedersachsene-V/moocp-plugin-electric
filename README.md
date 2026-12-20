# moocp-plugin-electric

Ein Plugin für moocp mit besonderen Erweiterungen für Elektrotechnik und Mechatronik, für Lehrkräfte an berufsbildenden Schulen, die ihre Moodle-Kurse mit moocp und einer KI pflegen.

## Beschreibung

Das Plugin ergänzt moocp um Funktionen für den Unterricht in Elektrotechnik und Mechatronik. Jede Funktion steht für sich.

**Logikaufgaben**: Lernende bauen in einem Editor im Stil von LOGO!Soft Comfort eine Verknüpfungssteuerung, simulieren sie und bekommen Feedback oder eine Bewertung. Geprüft wird das Verhalten der Schaltung, nicht ihr Aufbau: Jede richtige Lösung bekommt die Punkte, und das Plugin findet auch Fehler, die man beim Ausprobieren leicht übersieht, etwa ein gesetzt gebliebenes Flipflop, das einen Antrieb später ohne Befehl anlaufen lässt. Die Lehrkraft beschreibt der KI die Aufgabe; die KI baut mit dem Plugin einen Entwurf, die Lehrkraft ändert ihn im Editor, und die KI bringt die fertige Aufgabe als Testfrage oder als Übung auf eine Kursseite nach Moodle.

**Stromlaufplanaufgaben**: Lernende zeichnen in einem Editor einen Stromlaufplan mit Last- und Steuerkreis, beschriften ihn nach Norm und simulieren ihn. Geprüft wird auch hier das Verhalten des Plans. Die KI baut mit der Lehrkraft Vorgabe und Musterlösung im Editor (Werkzeuge `elektro_stromlaufplan_…`).

## Lizenz

Dieses Projekt steht unter der MIT-Lizenz, siehe [LICENSE.md](LICENSE.md). Hinweise auf fremden Code stehen in [LIZENZEN.txt](LIZENZEN.txt); sie gehören auch zum installierten Plugin.

## Screenshots

So sieht die Mühle mit Zuführband aus, wenn Lernende S1 und S2 gedrückt halten (rote Rahmen und Leitungen haben Signal 1):

![Der Editor im Simulationsmodus: eine Mühle mit Zuführband, beide Antriebe laufen](docs/images/editor-simulation.png)

„Lösung prüfen“ bewertet das Verhalten der eigenen Schaltung und nennt zu jeder verletzten Anforderung ein Gegenbeispiel:

![Der Editor mit der Rückmeldung rechts: 10 von 12 Punkten, der Not-Aus fehlt](docs/images/editor-pruefen.png)

Im Erstellmodus baut die Lehrkraft Ausgangsstellung und Musterlösung und legt Ein- und Ausgänge sowie die Schalter für Lernende fest:

![Der Erstellmodus des Editors mit Titel, Aufgabentext, Schaltern und der Ausgangsstellung](docs/images/editor-erstellen.png)

## Quickstart

Für Lehrkräfte, die moocp schon benutzen (Windows, moocp ab Version 0.15):

1. moocp beenden.
2. `elektro_setup_<Version>.exe` ausführen. Der Installer braucht keine Administratorrechte und legt das Plugin in den Einstellungsordner von moocp (`%APPDATA%\moocp\plugins\elektro`). Ist moocp nie gestartet worden, bricht er ab; dann moocp einmal starten und beenden. Statt des Installers geht auch „Plugin aus Datei installieren“ in moocp mit dem Archiv `elektro_windows_x64_<Version>.zip` aus demselben Release.
3. moocp starten. moocp fragt, ob das Plugin „moocp-plugin-electric“ verwendet werden darf, und bietet an, seinen Skill „elektro-logikaufgabe“ in den KI-Werkzeugen einzurichten („KI-Werkzeuge einrichten“). Beidem zustimmen.
4. Mit der KI sprechen, zum Beispiel: „Ich möchte für meine Klasse eine Übung zur Selbsthaltung mit einer Mühle und einem Zuführband.“ Die KI fragt nach, was sie wissen muss, öffnet den Editor im Browser und bleibt mit dir im Gespräch, während du baust; sobald du dort „Fertig – an die KI geben“ gedrückt und ihr im Chat Bescheid gegeben hast, legt sie die Aufgabe in Moodle an.

Deinstalliert wird unter „Installierte Apps“ („moocp-Plugin Elektro“).

# Benutzerhandbuch

Das Handbuch beschreibt, was sich nicht von selbst erschließt. Wie moocp selbst bedient wird, steht in dessen README.

## Funktionen

Das Plugin bringt zwei Funktionen für Elektrotechnik und Mechatronik: Logikaufgaben (LOGO!) und Stromlaufplanaufgaben.

### Logikaufgaben (LOGO!)

#### Was das ist

Auf der Zeichenfläche zeigt das Kästchen jedes Ein- und Ausgangs die Nummer („I1“); darüber stehen Name und Bedeutung („S1 Mühle Ein“, lange Texte gekürzt, ganz im Tooltip). Eine Logikaufgabe besteht aus einem Aufgabentext, den Ein- und Ausgängen (Taster, Schalter, Motoren, Leuchten), einer Ausgangsstellung, mit der Lernende beginnen, und einer Musterlösung. Lernende bauen im Editor die Schaltung aus Verknüpfungen (UND, ODER, NICHT, RS-Flipflop und weiteren) und Merkern, verbinden sie mit den Ein- und Ausgängen und probieren sie in der Simulation aus: Taster werden mit gedrückter Maustaste betätigt (beim Loslassen springen sie zurück), Schalter angeklickt.

Die Bewertung prüft, was die Schaltung tut, in allen Zuständen, die sie erreichen kann, nicht wie sie gebaut ist. Die Anforderungen („S1 schaltet die Mühle ein“, „das Band läuft nie ohne die Mühle“) legt die KI zusammen mit der Lehrkraft fest und gibt jeder Punkte. Eine häufige Anforderung ist die Anlauf-Regel: Ein Antrieb läuft nur mit seinem Start-Befehl an, auch nicht nach einem Not-Aus von selbst wieder.

Der Aufbau der Logikaufgabe als Datei ist für die Lehrkraft nicht wichtig: Die KI schreibt und liest ihn. Er steht in [skills/elektro-logikaufgabe/references/format.md](skills/elektro-logikaufgabe/references/format.md).

#### Wo man sie einsetzt

Die Logikaufgabe steckt vollständig dort, wo sie eingesetzt ist. Wer sie an zwei Orten einsetzt, hat zwei unabhängige Kopien; aus jedem Einsatzort lässt sich die Aufgabe wieder bearbeiten.

| Einsatzort | Bewertung | Stand der Lernenden |
|---|---|---|
| Frage in einem Test (STACK) | ja, der Editor wertet im Browser der Lernenden aus, Moodle übernimmt die Punkte; oder ein Test nur zum Üben | wird im Versuch gespeichert |
| Textseite | keine, auf Wunsch Feedback im Browser | nicht gespeichert |
| Textfeld | keine, auf Wunsch Feedback im Browser | nicht gespeichert |
| Beschreibung einer Aktivität Aufgabe | keine, auf Wunsch Feedback im Browser | nicht gespeichert; das Plugin gibt den Stand nicht selbst ab, Lernende geben ihn von Hand ab |

Grenzen, die man kennen sollte:

- **Eine Bewertung gibt es nur im Test.** Textseite, Textfeld und Aufgabe zeigen die Aufgabe als Datei im Moodle-Rahmen; sie lässt sich laden, und eine geschickte Person findet darin die Musterlösung und die Anforderungen, auch wenn der Knopf aus ist. Für Übungen ist das hingenommen, für Prüfungen nicht.
- **Ein Element merkt sich nichts.** Beim Neuladen beginnen Lernende von vorn. Wer einen Stand sichern oder abgeben soll, nutzt die Zwischenablage (siehe unten). In einem Test dagegen steht der Stand im Versuch. Für dauerhaftes Üben im Test stellt die Lehrkraft unbegrenzte Versuche, „Jeder Versuch baut auf dem letzten auf“ und, wenn es zählen soll, „Bester Versuch“ ein; die KI kennt die Einstellungen.
- **Höchstens 8 Eingänge** je Logikaufgabe, sonst wird die Bewertung zu langsam.
- **Die Musterlösung nach der Abgabe** zeigt Moodle im Test nach den Überprüfungsoptionen („Allgemeines Feedback“). Bei Prüfungen „erst nach Testende“ wählen.
- Weitere Textfelder (Abschnitt, Buchkapitel) sind in der ersten Version nicht vorgesehen.

#### Was Lernende sehen dürfen: die Anzeige-Schalter

Je Logikaufgabe entscheidet die Lehrkraft einzeln über diese Schalter. Sie haben keinen Vorgabewert; die KI fragt nicht danach: Im Test steht alles aus, auf einer Textseite, in einem Textfeld und in einer Aufgabe nur `feedback` an; Sie ändern die Häkchen im Editor. `vollbild` ist freiwillig und sonst aus.

| Schalter | Wirkung |
|---|---|
| `feedback` | Der Knopf „Lösung prüfen“: Rückmeldung mit Punkten und Gegenbeispielen |
| `musterloesung` | Lernende können während der Bearbeitung zur Musterlösung umschalten |
| `export` | Menü „Datei“: Stand speichern und wieder öffnen (als Datei im Test als HTML-Seite, im Moodle-Element als JSON) |
| `zwischenablage` | Menü „Datei“: Stand als Text kopieren und wieder laden; unabhängig von `export` |
| `vollbild` | Knopf „Vollbild“ in der Gruppe „Ansicht“ (nur im Moodle-Element, nicht im Test) |

Im Test erreicht die Musterlösung den Browser der Lernenden nur, wenn der Schalter an ist, auch nicht versteckt im Quelltext. Die Anforderungen (Ausdrücke und Punkte, ohne ihre Texte) stehen dort immer, weil der Editor selbst bewertet; ihre Texte nur mit `feedback`. Das ist für Klausuren im Safe Exam Browser und für Übungstests gedacht ([ADR 0008](docs/adr/0008-bewertung-im-browser.md)). Im Moodle-Element sperrt der Rahmen Herunterladen und Vollbild, solange Sie sie nicht freischalten. Mit `export` bzw. `vollbild` trägt der Rahmen die Rechte `allow-downloads` bzw. `allowfullscreen`; dann schreibt moocp die Seite nur, wenn Sie in der roten Codewarnung zustimmen (beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei von Neuem). Das Herunterladen legt eine Datei auf den Rechner der Lernenden (ob „Speichern“ im Element klappt, hängt vom Browser ab; die Zwischenablage ist der sichere Weg): sinnvoll, wenn sie ihren Stand sichern oder als Datei abgeben sollen. Vollbild lohnt bei großen Schaltungen und kleinen Bildschirmen. Ohne `export` bleibt im Element nur die Zwischenablage; „Öffnen …“ und „Speichern“ gehören beide zu `export` und kosten die Codewarnung. Im Test gibt es kein Vollbild: Der Rahmen stammt von STACK, und der Browser lehnt Vollbild darin ab; Herunterladen geht dort mit `export`.

#### Mit der KI anlegen und ändern

Die Lehrkraft muss die Funktion nicht kennen: Kommt im Gespräch Steuerungstechnik vor (SPS, LOGO!, Selbsthaltung, Schütz, Not-Aus, Lernfeld Steuerungstechnik), bietet die KI Logikaufgaben von selbst an. Der Ablauf zum Anlegen:

1. Die KI klärt mit der Lehrkraft Einsatzort, Schalter, Ausgangsstellung, Anlauf-Regeln und die Ein- und Ausgänge, am besten mit dem Aufgabentext und der Anlage (oft ein Bildschirmfoto aus LOGO!Soft Comfort).
2. Der Editor öffnet sich im Browser, entweder leer oder mit dem Entwurf der KI. Die Lehrkraft baut oder ändert Ausgangsstellung und Musterlösung und legt Ein- und Ausgänge fest (Doppelklick auf einen Ein- oder Ausgang: Nummer, Name, Beschreibung, Schaltverhalten). Der Editor bleibt offen, während die Lehrkraft mit der KI spricht: Die KI sieht, was gebaut ist, und baut auf Wunsch selbst etwas ein („bau noch einen Eingang für die Leuchte ein“). Das erscheint nach etwa einer Sekunde, die neuen Teile sind ein paar Sekunden blau umrahmt, und Strg+Z nimmt es zurück (je Seite; Titel und Texte gehören nicht zum Verlauf). Hat die Lehrkraft gleichzeitig selbst etwas geändert, baut die KI nicht darüber, sondern liest neu; zieht sie gerade etwas, kommt die Änderung danach. „Fertig – an die KI geben“ im Menü „Datei“ gibt den fertigen Stand frei. Die KI holt ihn erst ab, wenn die Lehrkraft ihr im Chat schreibt, dass sie fertig ist; die Seite sagt das nach dem Drücken. „Abbrechen“ beendet den Editor ohne Stand. Die Lehrkraft öffnet und speichert dabei keine Datei.
3. Die KI leitet die Anforderungen mit Punkten selbst ab und prüft sie mit dem Plugin; offene fachliche Fragen stellt sie einzeln. Das Plugin bewertet dabei auch die leere Schaltung und je Ausgang die Musterlösung ohne diesen Ausgang: Bekommt eine solche unfertige Lösung Punkte für etwas, das sie gar nicht baut, behebt die KI das Schema selbst.
4. Die KI legt das Schema als Tabelle in Worten vor (je Anforderung Text und Punkte, die Summe, und was unfertige Lösungen bekommen, etwa „Ohne das Förderband gibt es 14 von 32 Punkten“) und fragt einmal: Passt die Gewichtung, und möchten Sie die Bewertung ausprobieren? Andere Gewichte ändert sie und zeigt die Tabelle noch einmal. Ausprobieren ist freiwillig (Abschnitt „Bewertung ausprobieren“ unten).
5. Das Plugin prüft die Aufgabe: Eine leere Abgabe und die unveränderte Ausgangsstellung bekommen 0 Punkte, die Musterlösung die volle Punktzahl. Dann erzeugt es die Frage oder das Element, und die KI spielt es mit moocp in Moodle ein (mit Plan und Freigabe, wie bei moocp üblich).
6. Die Lehrkraft probiert die Aufgabe in der Moodle-Vorschau aus: bauen, simulieren, Feedback, im Test auch absenden und neu laden.

Zum Ändern liest die KI den Einsatzort mit moocp, und der Editor öffnet sich mit dem Stand der Aufgabe; das Plugin liest sie selbst aus der Datei, sie geht nicht durch die KI. Nach „Fertig“ ordnet das Plugin die Änderung ein und prüft sie: Hat sich nur der Text, die Anordnung oder die Schaltung geändert und erfüllt die Musterlösung weiter alle Anforderungen, erzeugt es die neue Fassung gleich (nach Ihrem Ja); hat sich ein Ein- oder Ausgang geändert, sieht die KI die Anforderungen mit Ihnen neu durch. Eine Frage kommt als neue Version in den Test; gibt es schon Versuche, fragt die KI vorher nach. Mit einer gesammelten Schülerlösung lässt sich die Aufgabe auch erproben: Die KI bewertet sie und nennt Punkte und je verletzter Anforderung ein kürzestes Gegenbeispiel und, wenn eine einzige Änderung die volle Punktzahl brächte, den Einzelfehler. Gibt die Lehrkraft eine Schaltung aus einem Versuch selbst in den Chat (ohne Namen), bewertet die KI sie wie die Testfrage, auch mit Ein- und Ausgängen, die die Aufgabe nicht hat. Abgaben von Lernenden liest das Plugin nie.

#### Bewertung ausprobieren

Eine Tabelle in Worten zeigt nicht, was eine bestimmte Schaltung bekommt. Auf Wunsch öffnet die KI deshalb den Editor mit der fertigen Aufgabe; dort gibt es neben „Ausgangsstellung“ und „Musterlösung“ die Seite „Ausprobieren“.

![Die Seite „Ausprobieren“ im Erstellmodus: eine Lösung mit einem Einzelfehler, rechts die Rückmeldung mit dem Kasten „Nur ein Fehler“](docs/images/editor-ausprobieren.png)

- Die Seite beginnt als Kopie der Ausgangsstellung; „Von der Ausgangsstellung beginnen“ und „Von der Musterlösung beginnen“ setzen sie neu (Strg+Z nimmt es zurück). Darauf baut die Lehrkraft eine Lösung wie ein Schüler, etwa einen Fehler, den sie aus dem Unterricht kennt.
- „Lösung prüfen“ zeigt die Rückmeldung, die Schüler dafür bekämen: Punkte je Anforderung, klickbare Abläufe, bei genau einem Fehler den Kasten „Nur ein Fehler“. Darunter steht dann für die Lehrkraft, warum eine solche Lösung wenige Punkte haben kann (Abschnitt „Wofür die Punkte taugen und wofür nicht“). Ist „Lösung prüfen“ für Schüler nicht freigegeben, sagt eine Zeile über der Rückmeldung, dass Schüler sie nicht sehen.
- Die Seite gehört nicht zur Aufgabe: „Fertig“ gibt sie nicht weiter, und nach dem Schließen ist sie weg. Die Häkchen unter „Für Schüler freigeben“ lassen sich dabei noch ändern.

#### Ausgangsstellung sperren

Mit dem Häkchen „Ausgangsstellung sperren“ (Gruppe „Sperre“ im Kopf des Editors) können Lernende die vorbereiteten Teile nicht verändern: Die Bausteine, Eingänge und Ausgänge der Ausgangsstellung lassen sich nicht verschieben, löschen, negieren oder umbeschriften, und ihre Leitungen bleiben. Lernende ergänzen eigene Bausteine und schließen freie Anschlüsse an, auch an gesperrten Bausteinen. Jede abgelehnte Handlung sagt in der Statuszeile, warum. Eine geladene Datei oder ein Stand aus der Zwischenablage, der die Ausgangsstellung verändert, wird mit einer Meldung abgelehnt; der gespeicherte Stand einer Frage wird dagegen immer gezeigt, auch wenn Sie die Ausgangsstellung nach dem Speichern geändert haben, mit einem Hinweis, was sich unterscheidet. Im Erstellmodus bleibt alles änderbar. Die Punkte hängen nie von der Sperre ab, sie ist nur eine Hilfe für Lernende.
- Ohne Anforderungen (beim ersten Bauen einer neuen Aufgabe) ist die Seite abgeblendet; sie sagt, dass sie erst geht, wenn die KI die Anforderungen ergänzt hat.

#### Was Lernende tun

Lernende sehen nur Moodle, nie das Plugin. Der Editor hat links die Bausteinleiste, in der Mitte die Fläche und oben eine Werkzeugleiste:

- **Bauen:** Bausteine aus der Leiste auf die Fläche ziehen. Leitungen vom Ausgang (rechts) zu einem Eingang (links) ziehen oder umgekehrt; ein Leitungsende am Eingang lässt sich umhängen oder ins Leere ziehen (löscht). Doppelklick auf einen Pin negiert ihn, Rechtsklick öffnet das Menü mit Eigenschaften, Hilfe und Löschen. Ein- und Ausgänge bekommen wie in LOGO!Soft Comfort die kleinste freie Nummer (I1–I8, Q1–Q4, jede nur einmal); Doppelklick darauf öffnet Nummer (nur freie stehen zur Wahl), Name, Beschreibung und Schaltverhalten; das Teil behält diese Einstellungen, wenn die Nummer wechselt. Sie gelten nur für dich und die Simulation: Die Bewertung benutzt die Eingänge der Aufgabe mit ihrem Schaltverhalten. Eingänge und Ausgänge, die die Aufgabe nicht hat, sind erlaubt, bleiben aber ohne Wirkung auf die Bewertung (ein solcher Eingang wird nie betätigt). Wie in LOGO! läuft jede Rückführung über einen Ausgang oder einen Merker (Leiste „Ein- und Ausgänge, Merker“; M1–M7, die Nummer wählt man in den Eigenschaften wie bei Ausgängen): Eine Leitung, die einen Baustein direkt oder über andere Gatter auf sich selbst zurückführt, zeigt beim Ziehen rot „Rückführung braucht einen Merker oder Ausgang dazwischen“ und wird nicht verbunden; eine Datei oder ein Stand aus der Zwischenablage mit einer solchen Schleife wird nicht geladen. Rückgängig und Wiederholen stehen oben links; Strg+Mausrad zoomt.
- **Simulation:** „Simulation starten“ rechts oben. Taster hält man mit gedrückter Maustaste, Schalter klickt man an. Rote Rahmen und Leitungen haben Signal 1.
- **Lösung prüfen** (mit `feedback`): Die Rückmeldung rechts nennt die Punkte je Anforderung. Ein Klick auf eine verletzte Anforderung zeigt den Fehler und den Ablauf, der ihn zeigt, Schritt für Schritt. Punkte gibt es nur für das, was die Schaltung tut. Hat die Lösung genau einen Fehler, den eine einzige Änderung behebt (etwa fehlt an einem Eingang eine Negation), steht oben in einem blauen Kasten „Nur ein Fehler“, wo er liegt („Am Eingang R von B002 fehlt eine Negation.“, „Am Eingang S von B002 ist eine Negation zu viel.“, „B003 ist kein UND, sondern ein ODER.“, „Eingang 2 von B003 ist falsch angeschlossen; dorthin gehört S4.“), und dass die Schaltung mit dieser einen Änderung die volle Punktzahl bekommt. Die Punkte zeigen, was sie ohne die Änderung leistet; Teilpunkte dafür vergibt die Lehrkraft beim Nachbewerten.
- **Musterlösung** (mit `musterloesung`): schaltet zwischen der eigenen Lösung und der Musterlösung um.
- **Menü „Datei“:** „Öffnen …“ und „Speichern“ (mit `export`; im Moodle-Element trägt der Rahmen dann `allow-downloads`, und moocp schreibt ihn nur mit der Codeausnahme), „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“ (mit `zwischenablage`). Der kopierte Text ist derselbe Stand wie in der Datei. Beim Laden öffnet sich ein Feld, in das man mit Strg+V einfügt; Strg+Z nimmt das Laden zurück. Ohne freigegebene Einträge gibt es kein Menü.
- **Test:** Während der Arbeit rechnet der Editor im Hintergrund mit; die Punkte stehen jederzeit fest. Nach der Abgabe ist die Schaltung schreibgeschützt; Ansehen und Simulieren gehen weiter.

#### Drucken, wenn die Technik ausfällt

Jede Logikaufgabe trägt eine Papierfassung. Lehrkräfte drucken die Moodle-Seite (Element) oder die Testvorschau (STACK-Frage) mit Strg+P oder dem Druck-Icon; auf dem Blatt steht statt des Editors der Aufgabentext, eine Zeile mit den Bausteinen und ihren Namen, eine Tabelle der Ein- und Ausgänge (Nummer, Kennzeichen, Bedeutung, Schaltverhalten), die Vorgabe (die Ausgangsstellung, falls die Aufgabe eine hat) und Platz zum Zeichnen von Hand. Die Lösung steht nie darauf. Die Papierfassung setzt die Druckaufbereitung „Aufgabenblatt-Druck“ voraus; ohne sie erscheint sie in Moodles einfachem Druck. Am Bildschirm sieht man sie nicht.

Fragen und Elemente tragen Editor und Prüfkern in sich: Eine Aufgabe, die schon in Moodle steht, kennt Merker und die Rückführungsregel erst, wenn die KI sie neu erzeugt und einspielt. Hat ihre Ausgangsstellung oder Musterlösung eine Rückführung ohne Merker, meldet das Plugin sie beim erneuten Prüfen als ungültig; eine solche Aufgabe (auch mit einer solchen Gegenprobe) öffnet es nicht im Editor, sondern sagt der KI, welche Bausteine betroffen sind, und die KI setzt einen Merker dazwischen.

#### Wofür die Punkte taugen und wofür nicht

Die Punkte sagen, was die abgegebene Schaltung tut, nicht wie nah sie an der Musterlösung ist. Für eine Übung ist das richtig: Lernende sehen, welche Anforderung ihre Schaltung verletzt und in welchem Ablauf, beheben den Fehler und prüfen noch einmal. Als Note taugen die Punkte ohne Durchsicht nicht, weil sie im Einzelfall ungerecht sind. Zwei Beispiele aus der Aufgabe „Steuerung einer Steinmühle“ (32 Punkte):

- **Zu streng:** In einer sonst richtigen Lösung fehlt eine Leitung, der Taster „Mühle Ein“ ist nicht angeschlossen. Die Mühle läuft nie an, und weil das Förderband nur mit der Mühle läuft, steht auch das Band. Die Schaltung tut nichts und bekommt 0 Punkte, genau wie ein leeres Blatt. Eine Lehrkraft, die den Plan liest, gäbe dafür den größten Teil der Punkte.
- **Zu mild:** In einer anderen Lösung ist der Setzeingang der Mühle negiert. Die Mühle läuft beim Einschalten ohne Befehl an und nach dem Loslassen von „Mühle Aus“ sofort wieder. Verletzt sind nur zwei Anforderungen, die Lösung bekommt 24 Punkte. Wer einen selbsttätigen Wiederanlauf als Sicherheitsmangel wertet, gäbe weniger.

Wie schwer ein Fehler wiegt und was als Folgefehler gilt, ist ein Urteil, und das bleibt bei der Lehrkraft. In einem benoteten Test sind die Punkte deshalb eine Vorprüfung: Sie zeigen auf einen Blick, welche Versuche stimmen und welche auffallen. Die auffälligen sieht die Lehrkraft durch und trägt ihre Punkte ein (nächster Abschnitt); wie das Schema eine bestimmte Lösung bewertet, lässt sich vorher auf der Seite „Ausprobieren“ sehen (Abschnitt „Bewertung ausprobieren“). Beim Durchsehen zeigt der Kasten „Nur ein Fehler“, wo eine Lösung nur eine Änderung von der vollen Punktzahl entfernt ist. Lernenden sollte vor einem benoteten Test gesagt sein, dass die angezeigten Punkte vorläufig sind.

#### Bewerteter Test: was Lehrkräfte sehen und tun

Die Punkte rechnet der Editor im Browser der Lernenden aus und schreibt sie zusammen mit einer Kennzeichnung in ein verstecktes Antwortfeld; Moodle (STACK) prüft nur die Kennzeichnung und übernimmt Punkte und Rückmeldung. Eine Abgabe zu irgendeinem Zeitpunkt kostet keine Punkte, auch nicht mitten in der Suche nach einem Einzelfehler; nur die Zeile „Nur ein Fehler“ der Rückmeldung kann dann fehlen. Einen Fall gibt es, der 0 Punkte mit einer Meldung bringt, die keinen Vorwurf macht:

- „Die Auswertung deiner Lösung konnte nicht bestätigt werden. Deine Lehrkraft sieht sie sich an.“ Die Auswertung fehlt oder passt nicht zur abgegebenen Schaltung.

Die Lehrkraft findet einen solchen Versuch in der Ergebnisübersicht des Tests an den 0 Punkten. Nachbewerten: den Versuch öffnen; der Editor zeigt die Lösung nur lesend, rechnet die Auswertung im Browser der Lehrkraft aus und zeigt Punkte und Rückmeldung rechts (auch wenn `feedback` aus ist), bei einem Einzelfehler mit dem Kasten „Nur ein Fehler“. Die Punkte trägt die Lehrkraft mit „Bewertung überschreiben“ ein; mit ihr vergibt sie auch Teilpunkte für eine Lösung mit einem Einzelfehler.

#### Debug-Informationen kopieren

Wirkt etwas seltsam (eine unerwartete Bewertung, eine Schaltung, die sich anders verhält als gedacht), hilft der Knopf „Debug-Informationen kopieren“ rechts in der Statuszeile unter der Fläche. Im Erstellmodus ist er immer da. Überall, wo auch Schüler den Editor sehen (in der Vorschau in Moodle, auf der Textseite, im Rückblick auf einen Versuch), ist er versteckt: Er erscheint, wenn man fünfmal schnell hintereinander auf die Statuszeile unter der Fläche klickt (oder sie mit Tab wählt und fünfmal Enter drückt), und bleibt bis zum Neuladen der Seite. Er legt den ganzen Stand des Werkzeugs als Text in die Zwischenablage: Aufgabe, Schaltung, Simulation, Bewertung (mit Gegenbeispielen), dazu die letzten Fehler der Seite. Wo Schüler den Editor sehen, fehlen darin Musterlösung und Gegenproben, außer der Schalter „Musterlösung“ ist an; das Versteck ist kein Schutz, der Text enthält dort nur, was die Seite ohnehin zeigt. Der Text lässt sich ins Gespräch mit der KI einfügen, statt den Zustand zu beschreiben; Schlüssel des Plugins und Sitzungsparameter sind darin unkenntlich gemacht. Erlaubt der Browser das Kopieren nicht, zeigt der Editor den Text in einem Fenster zum Kopieren mit Strg+C.

### Stromlaufplanaufgaben

#### Was das ist

Lernende zeichnen einen Stromlaufplan mit Last- und Steuerkreis: Bauteile aus der Leiste auf die Fläche ziehen, mit Leitungen verbinden, nach Norm beschriften und in der Simulation ausprobieren. Taster hält man mit gedrückter Maustaste, Schalter und Schutzorgane klickt man an. Geprüft wird das Verhalten des Plans in allen Zuständen, die er erreichen kann, dazu die Form nach fünf Normregeln (Absicherung, Kennzeichen, Anschlussbezeichnungen, Strompfadnummern, Zeitrelais); jeder Verstoß kostet einen Punkt. Wie Lernende beschriften, legt die Lehrkraft je Aufgabe fest: Kennzeichen und Anschlüsse automatisch, aus einer Auswahlliste oder als Freitext, Strompfadnummern automatisch oder von Hand.

#### Mit der KI anlegen und ändern

Die Lehrkraft beschreibt der KI die Aufgabe. Der Editor öffnet sich im Browser, leer oder mit dem Entwurf der KI. Über der Werkzeugleiste stehen Titel, Aufgabentext, die Texte der Betriebsmittel, die Freigaben für Lernende und die Stufen der Beschriftung; darunter baut die Lehrkraft auf drei Seiten:

- **Vorgabe:** womit Lernende beginnen, leer oder mit einem vorbereiteten Hauptstromkreis.
- **Musterlösung:** der vollständige, richtige Plan. Rechts steht, gegen welche Formregeln er verstößt; ein Klick auf einen Verstoß zeigt die Bauteile. Die Musterlösung darf keinen Formverstoß haben.
- **Ausprobieren:** ein beliebiger Plan, zum Beispiel ein typischer Fehler von Lernenden. Die Seite gehört nicht zur Aufgabe und geht nicht an die KI.

Das Kästchen „Vorgabe sperren“ im Kopf legt fest, dass Lernende die Bauteile und Leitungen der Vorgabe nicht verschieben, drehen, löschen oder umbeschriften können (neue Leitungen schließen sie daran an); jede abgelehnte Handlung sagt in der Statuszeile, warum. Ein geladener Stand, der die Vorgabe verändert, wird abgelehnt; der gespeicherte Stand einer Frage wird immer gezeigt, auch wenn Sie die Vorgabe danach geändert haben, mit einem Hinweis, was sich unterscheidet. Auf den Seiten des Erstellmodus bleibt alles änderbar. Die Punkte hängen nie von der Sperre ab.

Hat die KI die Anforderungen ergänzt, geben „Lösung prüfen“ auf den Seiten Musterlösung und Ausprobieren die Rückmeldung, die Lernende bekämen: Punkte je Anforderung und je Formregel, bei einer verletzten Anforderung ein Gegenbeispiel. Bekommt die Musterlösung nicht alle Punkte, sagt die Spalte es. Vorher steht neben dem Knopf, warum er noch nicht geht. „Fertig – an die KI geben“ gibt den Entwurf frei; die KI holt ihn ab, sobald die Lehrkraft ihr im Chat Bescheid gibt, leitet Anforderungen ab und prüft die Aufgabe mit dem Plugin (Werkzeuge `elektro_stromlaufplan_…`, Übersicht in [docs/design.md](docs/design.md)). Die Hilfe im Editor erklärt die Seiten, das Setzen, Verdrahten, Beschriften und Simulieren.

Eine bestehende Stromlaufplanaufgabe (eine Frage oder ein Element im Arbeitsordner) liest `elektro_stromlaufplan_lesen`; zum Ändern öffnet `elektro_stromlaufplan_editor` mit `datei` sie im Editor. Nach „Fertig“ sagt das Plugin der KI, was sich geändert hat: nur Form, die Schaltung oder die Betriebsmittel. Hat sich die Musterlösung geändert, vergleicht es ihr Verhalten mit der bisherigen und nennt den kürzesten Ablauf, in dem sie sich unterscheiden; Anforderungen, die das neue Verhalten nicht prüfen, legt die KI Ihnen in Worten vor. Sind nur Form oder Lage geändert und die Prüfung in Ordnung, erzeugt die KI die neue Version der Frage oder des Elements ohne weitere Fragen an Sie.

#### Als Testfrage in Moodle

`elektro_stromlaufplan_frage` erzeugt aus der Aufgabe eine STACK-Frage mit Bewertung, wie bei der Logikaufgabe: Die Lernenden zeichnen im Editor in der Frage, die Punkte rechnet ihr Browser aus, Moodle nimmt sie nur ab, wenn die Auswertung zur Schaltung gehört. Die KI braucht dafür eine Vorlage (eine Frage, die `stack_xml` gebaut hat, im Arbeitsordner des Plugins) und legt die Datei dort ab; den Import in Moodle macht sie mit den Werkzeugen von moocp. Im Quelltext der Seite sehen Lernende nur, was die Anzeige-Schalter freigeben; Gegenproben nie. Die Musterlösung steht im allgemeinen Feedback der Frage, das Moodle nach den Überprüfungsoptionen des Tests zeigt. Die Frage ist groß (rund 0,9 MB XML, weil der ganze Editor darin steckt).

#### Als Übung auf einer Seite und auf Papier

`elektro_stromlaufplan_element` erzeugt aus der Aufgabe ein Element für eine Textseite, ein Textfeld oder eine Aufgabe, ohne Bewertung durch Moodle: Lernende zeichnen, simulieren und prüfen im Editor selbst, nichts wird gespeichert. Die KI legt die Dateien in `dateien/` des Ordners ab, den die Lehrkraft nennt, und setzt den Ausschnitt mit den Werkzeugen von moocp in die Seite. Mit `export` und `vollbild` braucht moocp die Codeausnahme, die Antwort des Werkzeugs sagt es. Die Datei trägt die vollständige Aufgabe, damit sie an ihrem Einsatzort gelesen und geändert werden kann. Lernende können sie lesen, auch Musterlösung und Gegenproben; für Übungen ist das hingenommen, für eine Bewertung nimmt die Lehrkraft die Testfrage.

Element und Testfrage tragen eine Papierfassung. Wer die Moodle-Seite oder die Testvorschau mit Strg+P oder dem Druck-Icon druckt, bekommt statt des Editors den Aufgabentext, einen Bogen mit allen Bauteilen, eine Tabelle der Betriebsmittel, die Vorgabe (falls die Aufgabe eine hat) und Karofelder zum Zeichnen. Die Zeichnungen sind schwarz auf weiß und passen auf eine Seite, auch bei breiten Plänen.

#### Was Lernende tun

- **Bauen:** Bauteile aus der Leiste auf die Fläche ziehen oder in der Leiste anklicken und dann in die Fläche klicken; R dreht, Entf löscht, Strg+Z nimmt zurück. Leitungen von Anschluss zu Anschluss ziehen. Doppelklick auf ein Bauteil öffnet Kennzeichen, Text und Anschlussbezeichnungen.
- **Simulation:** „Simulation starten“ rechts oben; Leitungen mit Spannung sind gefärbt.
- **Lösung prüfen** (mit `feedback`): Die Rückmeldung rechts nennt die Punkte je Anforderung, fehlende Betriebsmittel einmal oben und, wo eine Anforderung verletzt ist, das Gegenbeispiel Schritt für Schritt. Nach einer Änderung steht oben „Lösung geändert – neu prüfen“.
- **Musterlösung, Speichern und Öffnen, Zwischenablage** gibt es, wenn die Lehrkraft sie freigibt.

# Entwicklerhandbuch

## Voraussetzungen

- [Dart SDK](https://dart.dev/get-dart) 3.14 oder neuer; das Dart aus einer Flutter-Installation genügt.
- Unter Windows die Visual Studio Build Tools mit der Arbeitsauslastung „Desktopentwicklung mit C++“: Beim Bauen wird QuickJS aus dem C-Quelltext übersetzt ([ADR 0001](docs/adr/0001-dart-mit-quickjs.md)).

## Bauen und Starten

```
dart pub get
dart build cli
build/cli/<Plattform>/bundle/bin/elektro
```

`dart build cli` übersetzt dabei QuickJS aus dem C-Quelltext und legt die Bibliothek (`quickjs_wrapper.dll`, `.so`, `.dylib`) im Ordner `lib/` neben `bin/` ab; beide Ordner gehören zusammen. Zum Entwickeln genügt `dart run` bzw. `dart test`, das den Hook ebenfalls ausführt.

## Als Plugin bauen und mit moocp entwickeln

moocp startet das Plugin als eigenes Programm und spricht es über MCP an, nach der Plugin-Schnittstelle 2 ([Beschreibung im Repository von moocp](https://github.com/Moodle-in-Niedersachsene-V/moocp/blob/main/docs/plugins/schnittstelle-v2.md); was das Plugin davon nutzt: [docs/design.md](docs/design.md#schnittstelle-zu-moocp)). Den fertigen Plugin-Ordner (`bin/`, `lib/`, `web/`, `plugin.json`, `skills/`, `LICENSE.md`, `LIZENZEN.txt`) baut unter Windows

```
powershell -ExecutionPolicy Bypass -File bauen.ps1 [-Ziel <Ordner>]
```

nach `build/elektro` (auf dem Mac und unter Linux `bash bauen.sh`; `plugin.json` nennt bisher nur das Programm für Windows, `bin/elektro.exe`). Installiert ist das Plugin, wenn der Ordner als `plugins/elektro` im Einstellungsordner von moocp liegt (Windows: `%APPDATA%\moocp\plugins\elektro`).

Zum Entwickeln hängt sich die installierte moocp an das laufende Plugin an, ohne dass es installiert sein muss:

```
powershell -ExecutionPolicy Bypass -File starte_debug_plugin.ps1 [-Moocp <Pfad zur moocp.exe>]
bash starte_debug_plugin.sh [<Pfad zum Programm von moocp>]
```

Das Skript erzeugt einen Schlüssel, startet das Plugin aus dem Quelltext auf dem `entwicklungsPort` aus `plugin.json` (47902) und dann moocp mit `--plugin-entwicklung`. moocp muss vorher beendet sein; es fragt im Dialog „Entwicklungs-Plugin anhängen“. Danach stehen `elektro_info` und die Werkzeuge der Logikaufgaben (`elektro_logik_…`) und der Stromlaufplanaufgaben (`elektro_stromlaufplan_…`, Übersicht in [docs/design.md](docs/design.md)) zur Verfügung. Enter im Skript startet das Plugin nach einer Änderung mit demselben Schlüssel neu.

Die Version steht in `pubspec.yaml`, `plugin.json` und `lib/elektro.dart`; `test/plugin_json_test.dart` hält sie zusammen.

QuickJS aktualisiert man von Hand mit `./update_quickjs.sh` (lädt den neuesten Stand von quickjs-ng, ersetzt `third_party/quickjs/` und trägt die Version in `hook/build.dart` ein), danach `dart test`.

## Installer

```
create_installer.bat
```

baut das Plugin mit `bauen.ps1` neu nach `build\elektro`, liest Kurzname, Version und Programm aus `plugin.json` und legt `installer\elektro_setup_<Version>.exe` an (Windows mit Dart und NSIS 3; `makensis` im Suchpfad oder unter `%ProgramFiles(x86)%\NSIS`). Der Installer folgt dem Beispiel-Plugin von moocp (`installer/plugin.nsi` nennt in den Kommentaren, welche Regel von moocp jeder Abschnitt erfüllt): Er läuft ohne Administratorrechte für den angemeldeten Benutzer, bricht ab, wenn moocp fehlt, ersetzt `%APPDATA%\moocp\plugins\elektro` ganz und schreibt sonst nichts im Einstellungsordner von moocp. Danach packt `erstelle_archiv.ps1` den Plugin-Ordner zu `installer\elektro_windows_<x64|arm64>_<Version>.zip` mit `plugin.json` an der Wurzel und legt die Prüfsumme `….zip.sha256` daneben; aus diesem Archiv installiert moocp mit „Plugin aus Datei installieren“, und nur solche Archive findet seine Update-Suche in den Releases der Update-Quelle. In jedes Release gehören `elektro_setup_<Version>.exe`, das Archiv und seine `.sha256`; die Version steht nur in `plugin.json`, das Release trägt sie als Tag.

## Fremder Code

QuickJS-ng ist als Quelltext unter `third_party/quickjs/` eingebettet und steht unter der MIT-Lizenz ([third_party/quickjs/LICENSE](third_party/quickjs/LICENSE)). Die Dart-Abhängigkeiten stehen unter BSD-3-Clause bzw. MIT (siehe Kommentar in `pubspec.yaml`). [LIZENZEN.txt](LIZENZEN.txt) nennt beides für Anwender und wird mit `LICENSE.md` in den Plugin-Ordner und den Installer kopiert; wer eine Abhängigkeit oder QuickJS ändert, pflegt sie dort mit.

## Tests

```
dart format .
dart analyze
dart test
```

Die Tests mit Maxima (Tag `maxima`) vergleichen die Bewertung des JS-Prüfkerns bitgleich mit der des Maxima-Kerns und spielen Zufallsschaltungen und Bedienfolgen gegen die Simulation durch (`test/logik/kern_vergleich_test.dart`, `test/logik/orakel_test.dart`); `test/logik/abnahme_test.dart` prüft die Abnahme der Auswertung in Maxima. Die Punkte nach Verhalten, die Suche nach dem Einzelfehler und die Auswertung des JS-Kerns testet `test/logik/korrektur_test.dart` ohne Maxima; die Bibliothek `logik.dart` und die Abnahme einer Antwort `test/logik/frage_abnahme_test.dart` und `bibliothek_test.dart`; Netzliste und Aufbauvergleich `test/logik/aufbau_test.dart` (ohne Prüfkern) und `aufbau_punkte_test.dart` (gleicher Aufbau, gleiche Punkte). Maxima 5.50 wird als Prozess gestartet; gefunden wird es unter `C:\maxima-5.50.0\bin\maxima.bat` oder über die Umgebungsvariable `MAXIMA` (Pfad zu `maxima.bat` bzw. `maxima`). Ohne Maxima werden diese Tests mit Hinweis übersprungen, nicht rot. Mit Maxima läuft `dart test` rund eine Minute; nur die Maxima-Tests laufen mit `dart test -t maxima`, alle anderen mit `dart test -x maxima`. Die Zeiten der Suche nach dem Einzelfehler in QuickJS und Node misst `dart test --run-skipped -t messung` (Tag `messung`, sonst übersprungen; Messwerte in [docs/design.md](docs/design.md)). Die Zufallsschaltungen haben feste Startwerte, die Tests sind deterministisch.

## Projektstruktur

Die Ordner und ihre Aufgaben stehen im [Design](docs/design.md#ordner).

Neben dem Plugin gibt es die Bibliothek `package:elektro/logik.dart`: Ein anderes Dart-Programm kann damit aus den Fragenvariablen einer Frage dieses Plugins und den Antwortfeldern einer Abgabe die Tatsachen der Bewertung rechnen (Bericht mit verletzten Anforderungen und Einzelfehler, Abnahme der Auswertung), etwa um daraus einen Punktevorschlag für die Lehrkraft zu bauen. Dazu kommen zwei Funktionen ohne JS-Kern: `netzliste` schreibt eine Schaltung als kurzen Text mit einer Zeile je Baustein (`B004 = RS(S: I1, R: B003)`), ohne Positionen und ohne Freitext der Schaltung, und `vergleicheAufbau` sagt, ob zwei Schaltungen (etwa Abgabe und Musterlösung) im Aufbau gleich sind, und nennt sonst die Unterschiede in Worten. Gleich heißt derselbe Graph aus Bausteinen, unabhängig von Nummern, Reihenfolge und Lage; im Zweifel ist das Ergebnis „verschieden“. Ob zwei verschieden gebaute Lösungen gleichwertig sind, sagt das Verhalten (`Pruefkern.vergleiche`). Die Bibliothek bekommt nur Zeichenketten und lädt den JS-Kern aus einem `web/`-Ordner, den der Aufrufer nennt ([ADR 0012](docs/adr/0012-bewertung-als-bibliothek.md), Überblick im [Design](docs/design.md#bibliothek)).

## Aufgabenformat, Schaltungsformat und Ausdrücke

Das JSON der Logikaufgabe (Felder, Anzeige-Schalter), das Schaltungsformat der Lösungen, die Ausdruckssprache der Anforderungen (`immer`, `erreichbar`, `vorher(…)`, `steigt(…)`) und das Simulationsmodell stehen in [skills/elektro-logikaufgabe/references/format.md](skills/elektro-logikaufgabe/references/format.md), dem Format, das auch die KI liest. Das Ableiten von Anforderungen beschreibt [anforderungen.md](skills/elektro-logikaufgabe/references/anforderungen.md) im selben Ordner. Beispiele mit Musterlösung und Lösungen unterschiedlicher Güte liegen unter `test/logik/beispiele/`.

## Bildschirmfotos für die README

```
powershell -ExecutionPolicy Bypass -File docs\images\quelle\bilder.ps1 [-Chrome <Pfad zur chrome.exe>]
```

erzeugt `docs/images/editor-simulation.png`, `editor-pruefen.png`, `editor-erstellen.png` und `editor-ausprobieren.png` mit Chrome ohne Fenster. `docs/images/quelle/szene.html` lädt den Editor aus `web/`, `szene.js` bringt ihn mit der Aufgabe aus `test/logik/beispiele/muehle-band` in den Zustand der Szene. Nach Änderungen an der Oberfläche neu erzeugen und die Bilder ansehen.

Den Stromlaufplan-Editor zeigt die Entwicklerseite `docs/images/quelle/stromlaufplan-szene.html` (Aufruf mit `?aufgabe=selbsthaltung&loesung=muster&modus=loesen`, Beispiele und Lösungen als Links in der Leiste oben; sie braucht einen statischen Server am Wurzelordner des Projekts). `docs/images/quelle/plan-und-logik.html` zeigt einen Plan- und einen Logikeditor nebeneinander. Im Stromlaufplan-Editor startet „Simulation starten“ die Simulation: Taster hält man mit gedrückter Maustaste (oder Leertaste), Schalter und Schutzorgane klickt man an.

## Weitere Dokumentation

- [Anforderungen](docs/requirements.md)
- [Design](docs/design.md)
- [Entscheidungen](docs/adr/)
- [Fachsprache](GLOSSARY.md)
- [Changelog](CHANGELOG.md)
