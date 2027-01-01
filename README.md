# moocp-plugin-electric

Ein Plugin für moocp mit besonderen Erweiterungen für Elektrotechnik und Mechatronik, für Lehrkräfte an berufsbildenden Schulen, die ihre Moodle-Kurse mit moocp und einer KI pflegen.

## Beschreibung

Das Plugin ergänzt moocp um Funktionen für den Unterricht in Elektrotechnik und Mechatronik. Jede Funktion steht für sich.

**Logikaufgaben**: Lernende bauen in einem Editor im Stil von LOGO!Soft Comfort eine Verknüpfungssteuerung, simulieren sie und bekommen Feedback oder eine Bewertung. Geprüft wird das Verhalten der Schaltung, nicht ihr Aufbau: Jede richtige Lösung bekommt die Punkte, und das Plugin findet auch Fehler, die man beim Ausprobieren leicht übersieht, etwa ein gesetzt gebliebenes Flipflop, das einen Antrieb später ohne Befehl anlaufen lässt. Auf Wunsch gehören die Zeitfunktionen der LOGO! dazu (Verzögerungen, Schaltuhren, Treppenlicht und andere), mit Uhr in der Simulation. Die Lehrkraft beschreibt der KI die Aufgabe; die KI baut mit dem Plugin einen Entwurf, die Lehrkraft ändert ihn im Editor, und die KI bringt die fertige Aufgabe als Testfrage oder als Übung auf eine Kursseite nach Moodle.

**Stromlaufplanaufgaben**: Lernende zeichnen in einem Editor den Stromlaufplan einer Schützsteuerung mit Haupt- und Steuerstromkreis, auf Wunsch mit einer LOGO! 230RCE und ihrem Programm, beschriften ihn nach DIN EN 81346-2 und simulieren ihn: Schütze ziehen an, der Motor läuft rechts oder links herum, ein Kurzschluss löst das Schutzorgan aus. Bewertet wird, was der Plan in allen Zuständen tut, die er erreichen kann, und seine Form nach acht Formregeln (Absicherung, Motorschutz, Kennzeichen, Anschlussbezeichnungen, Strompfadnummern, Zeitrelais, geforderte Geräte, Zuordnungsliste). Wie bei den Logikaufgaben baut die Lehrkraft mit der KI Vorgabe und Musterlösung im Editor, und die KI bringt die fertige Aufgabe als Testfrage oder als Übung auf eine Kursseite nach Moodle, beides mit einer Fassung zum Drucken.

## Lizenz

Dieses Projekt steht unter der MIT-Lizenz, siehe [LICENSE.md](LICENSE.md). Hinweise auf fremden Code stehen in [LIZENZEN.txt](LIZENZEN.txt); sie gehören auch zum installierten Plugin.

## Screenshots

So sieht die Mühle mit Zuführband aus, wenn Lernende S1 und S2 gedrückt halten (rote Rahmen und Leitungen haben Signal 1):

![Der Editor im Simulationsmodus: eine Mühle mit Zuführband, beide Antriebe laufen](docs/images/editor-simulation.png)

„Lösung prüfen“ bewertet das Verhalten der eigenen Schaltung und nennt zu jeder verletzten Anforderung ein Gegenbeispiel:

![Der Editor mit der Rückmeldung rechts: 10 von 12 Punkten, der Not-Aus fehlt](docs/images/editor-pruefen.png)

Im Erstellmodus baut die Lehrkraft Ausgangsstellung und Musterlösung und legt Ein- und Ausgänge sowie die Schalter für Lernende fest:

![Der Erstellmodus des Editors mit Titel, Aufgabentext, Schaltern und der Ausgangsstellung](docs/images/editor-erstellen.png)

Eine Motorsteuerung mit Selbsthaltung in der Simulation, nachdem S1 einmal gedrückt wurde: Q1 hält sich selbst, der Motor läuft, P1 leuchtet (rote Leitungen führen einen Außenleiter, blaue N):

![Der Stromlaufplan-Editor im Simulationsmodus: Selbsthaltung mit angezogenem Schütz, laufendem Motor und leuchtender Meldeleuchte](docs/images/stromlaufplan-simulation.png)

„Lösung prüfen“ zeigt Punkte je Anforderung und je Formregel; hier heißt die Meldeleuchte H1 statt P1:

![Der Stromlaufplan-Editor mit der Rückmeldung rechts: 26 von 31 Punkten, die Leuchte P1 fehlt im Plan](docs/images/stromlaufplan-pruefen.png)

Im Erstellmodus legt die Lehrkraft im Kopf Titel, Aufgabentext, Freigaben und die Stufen der Beschriftung fest und baut Vorgabe und Musterlösung; rechts steht, ob die Musterlösung gegen eine Formregel verstößt:

![Der Erstellmodus des Stromlaufplan-Editors mit dem Kopf der Aufgabe und der Musterlösung](docs/images/stromlaufplan-erstellen.png)

## Quickstart

Für Lehrkräfte, die moocp schon benutzen (moocp ab Version 0.16):

1. Aus dem Release das Paket für den eigenen Rechner und seine Prüfsumme in denselben Ordner herunterladen:

   | System | Paket | Prüfsumme |
   |---|---|---|
   | Windows (x64) | `elektro_windows_x64_<Version>.moocp` | `elektro_windows_x64_<Version>.moocp.sha256` |
   | Linux (x64) | `elektro_linux_x64_<Version>.moocp` | `elektro_linux_x64_<Version>.moocp.sha256` |
   | macOS (Apple Silicon) | `elektro_macos_arm64_<Version>.moocp` | `elektro_macos_arm64_<Version>.moocp.sha256` |

   Für Macs mit Intel-Prozessor gibt es kein Paket. Die Linux-Fassung wird unter Ubuntu 24.04 gebaut. Die macOS-Fassung ist bisher nur automatisch geprüft, nicht auf einem Mac erprobt.
2. In moocp in den Einstellungen unter „Plugins“ „Plugin aus Datei installieren“ wählen und die `.moocp`-Datei angeben.
3. moocp fragt, ob das Plugin „moocp-plugin-electric“ verwendet werden darf, und bietet an, seine Skills „elektro-logikaufgabe“ und „elektro-stromlaufplanaufgabe“ in den KI-Werkzeugen einzurichten („KI-Werkzeuge einrichten“). Beidem zustimmen.
4. Mit der KI sprechen, zum Beispiel: „Ich möchte für meine Klasse eine Übung zur Selbsthaltung mit einer Mühle und einem Zuführband.“ oder „Meine Klasse soll den Stromlaufplan einer Wendeschützschaltung zeichnen.“ Die KI fragt nach, was sie wissen muss, öffnet den Editor im Browser und bleibt mit dir im Gespräch, während du baust; sobald du dort „Fertig – an die KI geben“ gedrückt und ihr im Chat Bescheid gegeben hast, legt sie die Aufgabe in Moodle an.

Deinstalliert wird in moocp in den Einstellungen unter „Plugins“.

# Benutzerhandbuch

Das Handbuch beschreibt, was sich nicht von selbst erschließt. Wie moocp selbst bedient wird, steht in dessen README.

## Funktionen

Das Plugin bringt zwei Funktionen für Elektrotechnik und Mechatronik: Logikaufgaben (LOGO!) und Stromlaufplanaufgaben.

### Ausprobieren ohne Moodle

Zum Kennenlernen braucht es keinen Kurs. Sagen Sie der KI „Zeig mir die Editoren zum Ausprobieren“: Im Browser öffnet sich eine Seite mit Beispielaufgaben beider Arten, in der Ansicht der Lernenden, mit Simulation, Punkten und Rückmeldung. Auch eine eigene Aufgabe lässt sich dort ansehen, bevor sie in Moodle steht („Zeig mir die Aufgabe so, wie die Lernenden sie sehen“).

![Die Seite „Ausprobieren ohne Moodle“ mit der Auswahl der Beispielaufgaben](docs/images/ausprobieren.png)

- **Lösung öffnen:** Mit „Lösung öffnen …“ sehen Sie eine Lösung an, die im Editor gespeichert oder kopiert wurde, oder den Text einer Abgabe. Punkte gibt es nur zusammen mit der Aufgabe: Wählen Sie sie zuerst, oder bitten Sie die KI, sie zu öffnen. Ohne Aufgabe können Sie die Lösung ansehen, simulieren und weiterbauen.
- **Mit der KI besprechen:** Auf Ihren Wunsch liest die KI, was auf der Seite offen ist. Öffnen Sie deshalb nichts, worin ein Name steht. Ist die Seite in zwei Tabs offen, liest sie den, den Sie zuletzt benutzt haben.
- **Kein Ersatz für die Vorschau in Moodle:** Moodle und STACK laufen hier nicht, und gespeichert wird nichts (nach einem Neuladen ist die Seite leer; haben Sie etwas gebaut, fragt der Browser vorher); dafür gibt es im Editor das Menü „Datei“, wenn die Aufgabe es freigibt.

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
| Beschreibung einer Aktivität Aufgabe | keine, auf Wunsch Feedback im Browser | als Abgabe gespeichert, wenn Lernende aus dem Editor abgeben (siehe [Abgeben aus dem Editor](#abgeben-aus-dem-editor)); sonst nicht |

Grenzen, die man kennen sollte:

- **Punkte aus dem Editor gibt es nur im Test.** In einer Aktivität Aufgabe beurteilt die Lehrkraft die Abgabe selbst. Textseite, Textfeld und Aufgabe zeigen die Aufgabe als Datei im Moodle-Rahmen; sie lässt sich laden, und eine geschickte Person findet darin die Musterlösung und die Anforderungen, auch wenn der Knopf aus ist. Für Übungen ist das hingenommen, für Prüfungen nicht.
- **Der Editor auf einer Textseite oder in einem Textfeld merkt sich nichts.** Beim Neuladen beginnen Lernende von vorn; wer einen Stand sichern soll, nutzt die Zwischenablage (siehe unten). In einem Test dagegen steht der Stand im Versuch. Für dauerhaftes Üben im Test stellt die Lehrkraft unbegrenzte Versuche, „Jeder Versuch baut auf dem letzten auf“ und, wenn es zählen soll, „Bester Versuch“ ein; die KI kennt die Einstellungen.
- **Höchstens 8 Eingänge** je Logikaufgabe, sonst wird die Bewertung zu langsam.
- **Die Musterlösung nach der Abgabe** zeigt Moodle im Test nach den Überprüfungsoptionen („Allgemeines Feedback“). Bei Prüfungen „erst nach Testende“ wählen.
- Weitere Textfelder (Abschnitt, Buchkapitel) sind in der ersten Version nicht vorgesehen.

#### Abgeben aus dem Editor

In der Beschreibung einer Aktivität Aufgabe geben Lernende ihre Lösung mit „Abgeben“ rechts oben direkt aus dem Editor ab, bei Logikaufgaben und Stromlaufplanaufgaben gleich. Der Editor übergibt den Stand an Moodles Seite „Abgabe bearbeiten“; die Seite rollt dort zu Moodles Speichern-Knopf und sagt, dass er zu drücken ist. Wer die Aufgabe später wieder öffnet, findet seinen gespeicherten Stand vor, arbeitet weiter und gibt neu ab. Hat jemand nach dem Abgeben noch etwas geändert, erinnert ein Streifen unter der Zeichenfläche daran, noch einmal „Abgeben“ zu drücken. Wer die Seite mit Änderungen verlässt, die nicht abgegeben sind, wird vorher vom Browser gefragt. Auch eine Gruppenabgabe geht: Die Gruppe hat eine gemeinsame Abgabe, und es gilt der zuletzt gespeicherte Stand.

Sagen Sie der KI, wozu die Aufgabe da ist; die Einstellungen leitet sie daraus ab:

- **Üben:** Lernende kommen beliebig oft wieder und geben neue Fassungen ab. In Moodle steht für Sie immer die letzte. „Aufgabe abgeben“ in Moodle ist dafür nicht nötig.
- **Bewerten:** Lernende arbeiten bis zum Termin an ihrem Entwurf und geben ihn mit „Aufgabe abgeben“ einmal verbindlich ab; danach ändert sich nichts mehr, außer Sie öffnen die Abgabe wieder. Die Punkte vergeben Sie. Weil Musterlösung und Anforderungen in der Seite lesbar sind, ist für eine Klassenarbeit der Test der richtige Ort.

Beim Einrichten zeigt moocp ein rotes Fenster: In der Beschreibung der Aufgabe läuft dann ein festes Skript von moocp, der Abgabebaustein, der den Stand ins Abgabefeld einträgt. Speichern als Datei und Vollbild (`export`, `vollbild`) gehen in einer solchen Aufgabe nicht; die Zwischenablage bleibt als Weg von Hand. Mehr Platz gibt der Knopf „Großansicht“ über dem Editor: Er füllt das Browserfenster und endet beim Abgeben.

**Eine Abgabe ansehen:** In Moodle steht ein Satz und darunter eine lange Zeichenfolge ab `MOOCP-STAND`. Kopieren Sie beides, öffnen Sie die Aufgabe (oder eine Seite des Editors, den die KI Ihnen öffnet) und wählen Sie „Datei“ → „Aus Zwischenablage laden“. In der Aufgabe braucht das den Schalter `zwischenablage`.

Durchgespielt ist das mit dem Stromlaufplan-Editor an Moodle 5.1 mit dem Theme Boost; mit der Logikaufgabe ist das Abgeben aus dem Editor erprobt, der Rest noch nicht. Spielen Sie es an Ihrer Instanz vor dem ersten Einsatz einmal mit einem Testlernenden durch, vom Abgeben bis zum Wiederkommen. In der Moodle-App erscheint der Knopf nicht.

#### Was Lernende sehen dürfen: die Anzeige-Schalter

Je Logikaufgabe entscheidet die Lehrkraft einzeln über diese Schalter. Sie haben keinen Vorgabewert; die KI bespricht sie mit Ihnen und empfiehlt je nach Zweck und Ort eine Einstellung; ändern können Sie die Häkchen danach noch im Editor. `vollbild` ist freiwillig und sonst aus.

| Schalter | Wirkung |
|---|---|
| `feedback` | Der Knopf „Lösung prüfen“: Rückmeldung mit Punkten und Gegenbeispielen |
| `musterloesung` | Lernende können während der Bearbeitung zur Musterlösung umschalten |
| `export` | Menü „Datei“: Stand unter selbst gewähltem Namen speichern und wieder öffnen (als Datei im Test als HTML-Seite, im Moodle-Element als JSON) |
| `zwischenablage` | Menü „Datei“: Stand als Text kopieren und wieder laden; unabhängig von `export` |
| `vollbild` | Knopf „Vollbild“ in der Gruppe „Ansicht“ (nur im Moodle-Element, nicht im Test) |

Im Test erreicht die Musterlösung den Browser der Lernenden nur, wenn der Schalter an ist, auch nicht versteckt im Quelltext. Die Anforderungen (Ausdrücke und Punkte, ohne ihre Texte) stehen dort immer, weil der Editor selbst bewertet; ihre Texte nur mit `feedback`. Das ist für Klausuren im Safe Exam Browser und für Übungstests gedacht ([ADR 0008](docs/adr/0008-bewertung-im-browser.md)). Im Moodle-Element sperrt der Rahmen Herunterladen und Vollbild, solange Sie sie nicht freischalten. Mit `export` bzw. `vollbild` trägt der Rahmen die Rechte `allow-downloads` bzw. `allowfullscreen`; dann schreibt moocp die Seite nur, wenn Sie in der roten Codewarnung zustimmen (beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei von Neuem). Das Herunterladen legt eine Datei auf den Rechner der Lernenden (ob „Speichern“ im Element klappt, hängt vom Browser ab; die Zwischenablage ist der sichere Weg): sinnvoll, wenn sie ihren Stand auf dem eigenen Rechner sichern sollen. Vollbild lohnt bei großen Schaltungen und kleinen Bildschirmen. Ohne `export` bleibt im Element nur die Zwischenablage; „Öffnen …“ und „Speichern“ gehören beide zu `export` und kosten die Codewarnung. Im Test gibt es kein Vollbild: Der Rahmen stammt von STACK, und der Browser lehnt Vollbild darin ab; Herunterladen geht dort mit `export`.

#### Mit der KI anlegen und ändern

Die Lehrkraft muss die Funktion nicht kennen: Kommt im Gespräch Steuerungstechnik vor (SPS, LOGO!, Selbsthaltung, Schütz, Not-Aus, Lernfeld Steuerungstechnik), bietet die KI Logikaufgaben von selbst an. Der Ablauf zum Anlegen:

1. **Planungsgespräch:** Ist noch etwas offen, führt die KI die Lehrkraft von selbst durch die Entscheidungen, ein Thema je Nachricht: Zweck und Ort in Moodle, Anlage mit Ein- und Ausgängen und Aufgabentext, womit Schüler beginnen, was geprüft wird (mit den Anlauf-Regeln) und was Schüler sehen und tun dürfen. Zu jedem Thema nennt sie die Möglichkeiten, ihre Folgen und eine Empfehlung. Was schon gesagt ist, etwa im Aufgabentext oder auf einem Bildschirmfoto aus LOGO!Soft Comfort, fragt sie nicht noch einmal; mit „mach du“ überlässt man ihr ein Thema oder den Rest. Am Ende fasst sie alles zusammen, und erst nach dem Ja baut sie.
2. Der Editor öffnet sich im Browser, entweder leer oder mit dem Entwurf der KI. Die Lehrkraft baut oder ändert Ausgangsstellung und Musterlösung und legt Ein- und Ausgänge fest (Doppelklick auf einen Ein- oder Ausgang: Nummer, Name, Beschreibung, Schaltverhalten). Der Editor bleibt offen, während die Lehrkraft mit der KI spricht: Die KI sieht, was gebaut ist, und baut auf Wunsch selbst etwas ein („bau noch einen Eingang für die Leuchte ein“). Das erscheint nach etwa einer Sekunde, die neuen Teile sind ein paar Sekunden blau umrahmt, und Strg+Z nimmt es zurück (je Seite; Titel und Texte gehören nicht zum Verlauf). Hat die Lehrkraft gleichzeitig selbst etwas geändert, baut die KI nicht darüber, sondern liest neu; zieht sie gerade etwas, kommt die Änderung danach. „Fertig – an die KI geben“ im Menü „Datei“ gibt den fertigen Stand frei. Die KI holt ihn erst ab, wenn die Lehrkraft ihr im Chat schreibt, dass sie fertig ist; die Seite sagt das nach dem Drücken. „Abbrechen“ beendet den Editor ohne Stand. Lädt der Browser die Seite neu, solange der Editor offen ist, ist der letzte Stand wieder da. Die Lehrkraft öffnet und speichert dabei keine Datei.
3. Die KI leitet die Anforderungen mit Punkten selbst ab und prüft sie mit dem Plugin; offene fachliche Fragen stellt sie einzeln. Das Plugin bewertet dabei auch die leere Schaltung und je Ausgang die Musterlösung ohne diesen Ausgang: Bekommt eine solche unfertige Lösung Punkte für etwas, das sie gar nicht baut, behebt die KI das Schema selbst.
4. Die KI legt das Schema als Tabelle in Worten vor (je Anforderung Text und Punkte, die Summe, und was unfertige Lösungen bekommen, etwa „Ohne das Förderband gibt es 14 von 32 Punkten“) und fragt einmal: Passt die Gewichtung, und möchten Sie die Bewertung ausprobieren? Andere Gewichte ändert sie und zeigt die Tabelle noch einmal. Ausprobieren ist freiwillig (Abschnitt „Bewertung ausprobieren“ unten).
5. Das Plugin prüft die Aufgabe: Eine leere Abgabe und die unveränderte Ausgangsstellung bekommen 0 Punkte, die Musterlösung die volle Punktzahl. Dann erzeugt es die Frage oder das Element, und die KI spielt es mit moocp in Moodle ein (mit Plan und Freigabe, wie bei moocp üblich).
6. Die Lehrkraft probiert die Aufgabe in der Moodle-Vorschau aus: bauen, simulieren, Feedback, im Test auch absenden und neu laden.

Zum Ändern liest die KI den Einsatzort mit moocp, und der Editor öffnet sich mit dem Stand der Aufgabe; das Plugin liest sie selbst aus der Datei, sie geht nicht durch die KI. Nach „Fertig“ ordnet das Plugin die Änderung ein und prüft sie: Hat sich nur der Text, die Anordnung oder die Schaltung geändert und erfüllt die Musterlösung weiter alle Anforderungen, erzeugt es die neue Fassung gleich (nach Ihrem Ja); hat sich ein Ein- oder Ausgang geändert, sieht die KI die Anforderungen mit Ihnen neu durch. Eine Frage kommt als neue Version in den Test; gibt es schon Versuche, fragt die KI vorher nach (siehe unten). Mit einer gesammelten Schülerlösung lässt sich die Aufgabe auch erproben: Die KI bewertet sie und nennt Punkte und je verletzter Anforderung ein kürzestes Gegenbeispiel und, wenn eine einzige Änderung die volle Punktzahl brächte, den Einzelfehler. Gibt die Lehrkraft eine Schaltung aus einem Versuch selbst in den Chat (ohne Namen), bewertet die KI sie wie die Testfrage, auch mit Ein- und Ausgängen, die die Aufgabe nicht hat. Abgaben von Lernenden liest das Plugin nie.

**Der Text über dem Editor.** Was Lernende als Aufgabe lesen, ist der Text in Moodle: der Fragetext der Testfrage oder der Text der Seite. Der Aufgabentext, den Sie im Erstellmodus eintragen, ist die Notiz dazu und reiner Text; bei einer Testfrage erzeugt das Plugin daraus den Fragetext (eine Leerzeile trennt Absätze, ein Umbruch beginnt eine neue Zeile). Bilder, Tabellen und Listen schreibt die KI als eigenen Text nach Moodle. Ändern Sie den Text in Moodle selbst, bleibt Ihre Fassung: Beim nächsten Ändern der Aufgabe merkt das Plugin, dass er vom Aufgabentext abweicht, übernimmt ihn unverändert, und die KI fragt Sie, was gelten soll. Auf einer Seite steht der Text einmal, über dem Rahmen des Editors; von dort wird er auch gedruckt. Gilt für Logik- und Stromlaufplanaufgaben.

**Alte Versuche nach einer Änderung.** Begonnene und abgegebene Versuche behalten ihre Punkte, auch wenn eine neue Version der Frage dazukommt. Drücken Sie danach im Test aber „Neu bewerten“, nimmt Moodle auch für alte Versuche die neueste Version. Was dann geschieht, hängt von der Änderung ab, und die KI sagt es Ihnen vor dem Einspielen; das gilt für beide Aufgabenarten:

- **Nichts an der Bewertung geändert**, etwa nur Titel, Aufgabentext, Musterlösung oder die Freigaben für Musterlösung, Datei, Zwischenablage und Vollbild: Die neue Version nimmt die gespeicherten Auswertungen der bisherigen an, alte Versuche sollten Punkte und Rückmeldung behalten. Das ist nachgerechnet, in Moodle selbst aber noch nicht erprobt.
- **Alles andere**, etwa Anforderungen und ihre Texte, Punkte, Vorgabe, Ein- und Ausgänge, Betriebsmittel oder die Freigabe „Lösung prüfen“: Alte Versuche bekommen beim Neubewerten für diese Frage 0 Punkte, auch mit richtiger Lösung. Bewerten Sie sie nicht neu. Müssen Sie es doch, stellen Sie vorher am Platz im Test die bisherige Version fest ein; solange sie dort steht, bekommen auch neue Versuche die bisherige.

Das Plugin ist dabei streng: Im Zweifel gilt der zweite Fall, auch wenn jemand die Frage im Frageformular von Moodle bearbeitet hat. Beim [Aktualisieren](#aufgaben-auf-den-neuen-stand-bringen) nimmt die neue Version die alten Auswertungen an.

**Fragen ändern Sie über die KI, nicht im Frageformular von Moodle.** Dort sehen Sie nur einen langen, unlesbaren Text, denn der ganze Editor steckt in der Frage. Wer eine ältere Frage dort trotzdem speichert, zerstört ihren Editor und ihre Musterlösung, ohne dass Moodle es meldet: Der Kasten bleibt leer. Ab Engine 2 ist der Code so verpackt, dass ihn Moodles Texteditor nicht verändern soll. Bleibt ein Kasten leer, lassen Sie die KI die Aufgaben [auf den neuen Stand bringen](#aufgaben-auf-den-neuen-stand-bringen); das repariert sie, und Ihr Text bleibt.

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

- **Bauen:** Bausteine aus der Leiste auf die Fläche ziehen (oder anklicken und dann klicken); schon vorher zeigt eine blasse Vorschau, wo sie landen. Leitungen vom Ausgang (rechts) zu einem Eingang (links) ziehen oder umgekehrt; ein Leitungsende am Eingang lässt sich umhängen oder ins Leere ziehen (löscht). Doppelklick auf einen Pin negiert ihn, Rechtsklick öffnet das Menü mit Eigenschaften, Hilfe und Löschen. Die Hilfe erklärt jeden Baustein in kurzen Sätzen, mit einem Bild seiner Anschlüsse; es gibt sie auch per Rechtsklick in der Leiste und in der Simulation (dort nicht an Eingängen). Ein- und Ausgänge bekommen wie in LOGO!Soft Comfort die kleinste freie Nummer (I1–I8, Q1–Q4, jede nur einmal); Rechtsklick → Eigenschaften öffnet Nummer (nur freie stehen zur Wahl), Name, Beschreibung und Schaltverhalten; das Teil behält diese Einstellungen, wenn die Nummer wechselt. Sie gelten nur für dich und die Simulation: Die Bewertung benutzt die Eingänge der Aufgabe mit ihrem Schaltverhalten. Eingänge und Ausgänge, die die Aufgabe nicht hat, sind erlaubt, bleiben aber ohne Wirkung auf die Bewertung (ein solcher Eingang wird nie betätigt). Wie in LOGO! läuft jede Rückführung über einen Ausgang oder einen Merker (Leiste „Ein- und Ausgänge, Merker“; M1–M7, die Nummer wählt man in den Eigenschaften wie bei Ausgängen): Eine Leitung, die einen Baustein direkt oder über andere Gatter auf sich selbst zurückführt, zeigt beim Ziehen rot „Rückführung braucht einen Merker oder Ausgang dazwischen“ und wird nicht verbunden; eine Datei oder ein Stand aus der Zwischenablage mit einer solchen Schleife wird nicht geladen. Ein Teil bewegt sich erst, wenn man ihn ein Stück zieht; Esc bricht das Verschieben ab. Ein Rahmen, Umschalt+Klick oder Strg+A wählt mehrere Teile; die Pfeiltasten verschieben die Auswahl um einen Rasterschritt, Enter öffnet die Eigenschaften eines gewählten Ein- oder Ausgangs oder Merkers, Entf löscht. Rückgängig und Wiederholen stehen oben links (Strg+Z, Strg+Y); Strg+Mausrad zoomt.
- **Simulation:** „Simulation starten“ rechts oben. Taster hält man mit gedrückter Maustaste, Schalter klickt man an. Rote Rahmen und Leitungen haben Signal 1.
- **Lösung prüfen** (mit `feedback`): Die Rückmeldung rechts nennt die Punkte je Anforderung. Ein Klick auf eine verletzte Anforderung zeigt den Fehler und den Ablauf, der ihn zeigt, Schritt für Schritt. Punkte gibt es nur für das, was die Schaltung tut. Außer bei Aufgaben mit Zeitfunktionen: Hat die Lösung genau einen Fehler, den eine einzige Änderung behebt (etwa fehlt an einem Eingang eine Negation), steht oben in einem blauen Kasten „Nur ein Fehler“, wo er liegt („Am Eingang R von B002 fehlt eine Negation.“, „Am Eingang S von B002 ist eine Negation zu viel.“, „B003 ist kein UND, sondern ein ODER.“, „Eingang 2 von B003 ist falsch angeschlossen; dorthin gehört S4.“), und dass die Schaltung mit dieser einen Änderung die volle Punktzahl bekommt. Die Punkte zeigen, was sie ohne die Änderung leistet; Teilpunkte dafür vergibt die Lehrkraft beim Nachbewerten.
- **Musterlösung** (mit `musterloesung`): schaltet zwischen der eigenen Lösung und der Musterlösung um.
- **Menü „Datei“:** „Öffnen …“ und „Speichern“ (mit `export`; im Moodle-Element trägt der Rahmen dann `allow-downloads`, und moocp schreibt ihn nur mit der Codeausnahme), „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“ (mit `zwischenablage`). Der kopierte Text ist derselbe Stand wie in der Datei. Beim Laden öffnet sich ein Feld, in das man mit Strg+V einfügt; Strg+Z nimmt das Laden zurück. Ohne freigegebene Einträge gibt es kein Menü. Im Erstellmodus stehen die beiden Einträge der Zwischenablage immer im Menü, unabhängig vom Schalter, und gelten für die gezeigte Seite: So kopieren Sie eine Schaltung von einer Seite auf eine andere oder laden die kopierte Lösung eines Schülers auf „Ausprobieren“. Titel, Texte, Namen und Anforderungen der Aufgabe ändert das Laden nicht. „Speichern“ fragt zuerst nach dem Dateinamen, damit Lernende ihre Dateien selbst benennen: Beim ersten Mal ist das Feld leer, danach steht der zuletzt gewählte Name darin (im Erstellmodus beim ersten Mal der Titel der Aufgabe). Die Endung setzt der Editor. Chrome und Edge zeigen danach ihren Speicherdialog, in dem auch der Ordner gewählt wird; in Firefox und im Rahmen einer Moodle-Seite wird die Datei unter dem gewählten Namen heruntergeladen.
- **Test:** Während der Arbeit rechnet der Editor im Hintergrund mit; die Punkte stehen jederzeit fest. Nach der Abgabe ist die Schaltung schreibgeschützt; Ansehen und Simulieren gehen weiter.

#### Drucken, wenn die Technik ausfällt

Jede Logikaufgabe trägt eine Papierfassung. Lehrkräfte drucken die Moodle-Seite (Element) oder die Testvorschau (STACK-Frage) mit Strg+P oder dem Druck-Icon; auf dem Blatt steht unter dem Aufgabentext statt des Editors eine Zeile mit den Bausteinen und ihren Namen, eine Tabelle der Ein- und Ausgänge (Nummer, Kennzeichen, Bedeutung, Schaltverhalten), die Vorgabe (die Ausgangsstellung, falls die Aufgabe eine hat) und Platz zum Zeichnen von Hand. Die Lösung steht nie darauf. Die Papierfassung setzt die Druckaufbereitung „Aufgabenblatt-Druck“ voraus; ohne sie erscheint sie in Moodles einfachem Druck. Am Bildschirm sieht man sie nicht.

Fragen und Elemente tragen Editor und Prüfkern in sich: Eine Aufgabe, die schon in Moodle steht, kennt Merker und die Rückführungsregel erst, wenn sie [auf den neuen Stand gebracht](#aufgaben-auf-den-neuen-stand-bringen) oder von der KI neu erzeugt und eingespielt ist. Hat ihre Ausgangsstellung oder Musterlösung eine Rückführung ohne Merker, meldet das Plugin sie beim erneuten Prüfen als ungültig; eine solche Aufgabe (auch mit einer solchen Gegenprobe) öffnet es nicht im Editor, sondern sagt der KI, welche Bausteine betroffen sind, und die KI setzt einen Merker dazwischen.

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

Der Knopf ist in beiden Editoren derselbe, für Logikaufgaben und Stromlaufplanaufgaben. Wirkt etwas seltsam (eine unerwartete Bewertung, eine Schaltung, die sich anders verhält als gedacht), hilft der Knopf „Debug-Informationen kopieren“ rechts in der Statuszeile unter der Fläche. Im Erstellmodus ist er immer da. Überall, wo auch Schüler den Editor sehen (in der Vorschau in Moodle, auf der Textseite, im Rückblick auf einen Versuch), ist er versteckt: Er erscheint, wenn man fünfmal schnell hintereinander auf die Statuszeile unter der Fläche klickt (oder sie mit Tab wählt und fünfmal Enter drückt), und bleibt bis zum Neuladen der Seite. Er legt den ganzen Stand des Werkzeugs als Text in die Zwischenablage: Aufgabe, Schaltung, Simulation, Bewertung (mit Gegenbeispielen), dazu die letzten Fehler der Seite. Wo Schüler den Editor sehen, fehlen darin Musterlösung und Gegenproben, außer der Schalter „Musterlösung“ ist an; das Versteck ist kein Schutz, der Text enthält dort nur, was die Seite ohnehin zeigt. Der Text lässt sich ins Gespräch mit der KI einfügen, statt den Zustand zu beschreiben; Schlüssel des Plugins und Sitzungsparameter sind darin unkenntlich gemacht. Erlaubt der Browser das Kopieren nicht, zeigt der Editor den Text in einem Fenster zum Kopieren mit Strg+C.

### Stromlaufplanaufgaben

#### Was das ist

Eine Stromlaufplanaufgabe besteht aus einem Aufgabentext, den Betriebsmitteln, von denen die Anforderungen sprechen (je Kennzeichen und Art, etwa „S1 Taster“, „Q1 Schütz“, „M1 Drehstrommotor“), einer Vorgabe, mit der Lernende beginnen (leer oder etwa mit dem fertigen Hauptstromkreis), und einer Musterlösung. Lernende zeichnen im Editor den Plan auf einem Blatt: Schienen (L1, L2, L3, N, PE), Schutzorgane, Kontakte, Taster und Schalter, Sensoren, Spulen und Zeitrelais, Leuchten, Motoren und freien Text. Haupt- und Steuerstromkreis dürfen sich eine Schiene teilen. Alle Symbole mit demselben Kennzeichen gehören zu einem Betriebsmittel und schalten gemeinsam, etwa die Spule Q1 mit ihren Kontakten; Wirklinien zwischen getrennten Symbolen werden nicht gezeichnet. Wer auf ein Symbol zeigt oder es wählt, sieht die übrigen desselben Betriebsmittels gestrichelt gerahmt.

![Der Stromlaufplan-Editor mit der Musterlösung einer Motorsteuerung mit Selbsthaltung](docs/images/stromlaufplan-editor.png)

Die Bewertung prüft zweierlei:

- **Verhalten:** Anforderungen wie bei der Logikaufgabe („Mit S1 zieht Q1 an“, „Q1 und Q2 sind nie zugleich angezogen“, „Löst F2 aus, fällt Q1 ab“), in allen Zuständen, die der Plan erreichen kann. Die Simulation dahinter kennt Kurzschluss (das Schutzorgan im Kreis löst aus), Verbraucher in Reihe, fehlenden Rückleiter, die Drehrichtung (im Simulationsmodus dreht sich der Motor entsprechend) und Stern und Dreieck des Motors. Der Ablauf einer Zeit ist für die Bewertung ein Schritt wie ein Tastendruck: Geprüft wird, was vor und nach ihm gilt, nicht die Sekundenzahl. Starten zwei Zeitrelais im selben Augenblick, wird jede Reihenfolge ihres Ablaufs geprüft, auch wenn ihre Zeiten verschieden sind. Ebenso, wenn mehrere Schütze im selben Augenblick schalten sollen und eines dem anderen den Weg nimmt: Geprüft wird jeder Ausgang, auch der, dass sie gleichzeitig schalten; das Gegenbeispiel nennt ihn („Q2 zieht zuerst an“).
- **Form:** acht Formregeln mit eigenen Punkten, jeder Verstoß kostet einen Punkt ([ADR 0013](docs/adr/0013-formregeln-mit-eigenen-punkten.md)): Absicherung (zwischen jedem Verbraucher und jedem Außenleiter liegt ein Schutz gegen Kurzschluss), Motorschutz (in der Zuleitung jedes Motors liegt ein Motorschutzrelais oder ein Motorschutzschalter), Betriebsmittelkennzeichen nach DIN EN 81346-2, Anschlussbezeichnungen, Strompfadnummern und Zeitrelais (verzögerte Kontakte gehören zu einem Zeitrelais derselben Art; nennt die Aufgabe eine Zeit, muss die Spule sie tragen) geforderte Geräte (siehe unten) und Zuordnungsliste (nur mit LOGO!, siehe [LOGO! im Plan](#logo-im-plan)). Absicherung und Motorschutz fragen nicht nach dem Kennzeichen: Sie lassen sich auch bewerten, wenn der Aufgabentext keinen Schutz erwähnt. Eine Formregel vergleicht nie mit der Musterlösung: Jede normgerechte Beschriftung ist richtig.

Nennt eine Anforderung ein Schutzorgan („Löst F2 aus, fällt Q1 ab“), müssen Lernende genau dieses Kennzeichen verwenden. Bauen sie dort ein anderes Schutzorgan ein, das vor demselben schützt (einen Motorschutzschalter statt des Motorschutzrelais oder umgekehrt), gilt es als vorhanden, und bewertet wird, was es tut: Ein Motorschutzschalter trennt den Motor selbst, das Schütz fällt aber nur ab, wenn sein Hilfskontakt im Steuerstromkreis liegt. Eine Sicherung statt des Motorschutzrelais fehlt, sie schützt nicht vor Überlast. Was das andere Gerät wert ist, legen Sie fest; ohne diese Entscheidung nimmt das Plugin die Aufgabe nicht an ([ADR 0017](docs/adr/0017-ein-kennzeichen-ein-betriebsmittel.md)):

- **Gleich richtig:** Im Erstellmodus kreuzen Sie beim Betriebsmittel unter „auch zulässig“ die Geräte an, die volle Punkte bekommen.
- **Mit Abzug:** Die Formregel „geforderte Geräte“ steht mit Punkten in den Anforderungen; das andere Gerät kostet einen davon.

Die Anforderungen gliedern sich in der Rückmeldung nach Kategorien: Funktion und Sicherheit, dazu je Formregel eine. Welche Kategorien zählen und wie viele Punkte sie bringen, klärt die KI mit Ihnen. Ebenso, wie Lernende beschriften (je Aufgabe und getrennt nach Gruppe):

| Gruppe | Stufen |
|---|---|
| Kennzeichen | automatisch (der Editor beschriftet), Auswahlliste (mit richtigen und falschen Einträgen), Freitext |
| Anschlüsse | automatisch, Freitext |
| Strompfade | automatisch, von Hand |

Für eine Gruppe, die der Editor automatisch beschriftet, gibt es keine Formpunkte; die Prüfung der Aufgabe weist sie ab. Der Aufbau der Stromlaufplanaufgabe als Datei ist für die Lehrkraft nicht wichtig; er steht in [skills/elektro-stromlaufplanaufgabe/references/format.md](skills/elektro-stromlaufplanaufgabe/references/format.md).

#### Wo man sie einsetzt

Wie die Logikaufgabe: als Frage in einem Test (STACK) mit Bewertung und gespeichertem Stand, oder als Element auf einer Textseite, in einem Textfeld oder in der Beschreibung einer Aktivität Aufgabe, ohne Punkte aus dem Editor; in der Aktivität Aufgabe können Lernende aus dem Editor abgeben ([Abgeben aus dem Editor](#abgeben-aus-dem-editor)), sonst bleibt der Stand nicht gespeichert. Die Tabelle und die Grenzen dort (Abschnitt [Wo man sie einsetzt](#wo-man-sie-einsetzt)) gelten ebenso, auch die Anzeige-Schalter (Abschnitt [Was Lernende sehen dürfen](#was-lernende-sehen-dürfen-die-anzeige-schalter)); im Kopf des Editors heißt der Kasten „Für Lernende freigeben:“. Was anders ist:

- **Höchstens 10 Betätigungen, Schutzorgane der Aufgabe und Zeitrelais** zusammen, auch solche, die Lernende zusätzlich zeichnen; mehr lassen sich nicht in vernünftiger Zeit prüfen. Ein Plan mit mehr bekommt 0 Punkte, und die Rückmeldung sagt, was zu entfernen ist. Eine Aufgabe, deren Prüfung zu lange dauert, meldet das Plugin beim Prüfen, mit dem, was zu verkleinern ist.
- **Die Testfrage ist groß** (rund 0,5 MB XML, mit einer LOGO! rund 0,7 MB), weil der ganze Editor darin steckt.
- **Das Element enthält die vollständige Aufgabe** samt Anforderungen und Gegenproben, damit sie sich an ihrem Einsatzort wieder lesen und ändern lässt. Lernende können sie lesen, auch die Musterlösung bei ausgeschaltetem Schalter; für Übungen ist das hingenommen, für eine Bewertung nimmt die Lehrkraft die Testfrage.
- **Kein „Nur ein Fehler“:** Die Rückmeldung nennt verletzte Anforderungen mit Gegenbeispiel und Formverstöße am Bauteil, aber keinen Einzelfehler. „Debug-Informationen kopieren“ gibt es wie bei der Logikaufgabe ([Debug-Informationen kopieren](#debug-informationen-kopieren)).

#### Mit der KI anlegen und ändern

Der Ablauf ist derselbe wie bei der Logikaufgabe (Abschnitt [Mit der KI anlegen und ändern](#mit-der-ki-anlegen-und-ändern)): Die KI klärt im Planungsgespräch Zweck und Ort, Betriebsmittel und Aufgabentext, Schutz, Vorgabe, Kategorien, Stufen der Beschriftung und Freigaben, öffnet den Editor (leer oder mit ihrem Entwurf), bleibt im Gespräch, während die Lehrkraft baut, holt nach „Fertig – an die KI geben“ den Stand ab, leitet die Anforderungen mit Punkten ab, prüft die Aufgabe und legt das Schema in Worten vor. Dann erzeugt das Plugin Frage oder Element, und die KI spielt es mit moocp ein.

Im Erstellmodus stehen über der Werkzeugleiste Titel, Aufgabentext, die Freigaben für Lernende, die Stufen der Beschriftung („Beschriftung der Lernenden“), das Häkchen „Vorgabe sperren“ und, aufklappbar, die Texte der Betriebsmittel (bei Schutzorganen mit der Wahl, welche anderen ebenso richtig sind); die Betriebsmittel selbst legt die KI mit der Lehrkraft fest. Darunter baut die Lehrkraft auf drei Seiten:

- **Vorgabe:** womit Lernende beginnen, leer oder mit einem vorbereiteten Teil, etwa dem Hauptstromkreis.
- **Musterlösung:** der vollständige, richtige Plan. Rechts steht laufend, gegen welche Formregeln er verstößt; ein Klick auf einen Verstoß zeigt die Bauteile. Die Musterlösung darf keinen Formverstoß haben, gleich ob die Aufgabe die Regel bewertet; nur Motorschutz, geforderte Geräte und Zuordnungsliste gelten für sie erst, wenn die Aufgabe sie bewertet. Hier sind die Kennzeichen eine Auswahlliste und die Anschlüsse Eingabefelder, beide vorbelegt, gleich welche Stufe die Lernenden haben.
- **Ausprobieren:** ein beliebiger Plan, zum Beispiel ein typischer Fehler von Lernenden. Die Seite gehört nicht zur Aufgabe und geht nicht an die KI.

Hat die KI die Anforderungen ergänzt, zeigt „Lösung prüfen“ auf den Seiten Musterlösung und Ausprobieren die Rückmeldung, die Lernende bekämen; auf der Musterlösung steht dazu, wie viele Punkte sie bekommt (sie soll alle bekommen). Vorher steht neben dem Knopf, warum er noch nicht geht. Der Knopf „Hilfe“ erklärt die Seiten, das Setzen, Verdrahten, Beschriften und Simulieren und, wenn eine LOGO! im Plan steht, auch sie.

Beim Prüfen bewertet das Plugin neben Musterlösung, Vorgabe und Gegenproben den leeren Plan, die Musterlösung ohne Leitungen und je Schütz, Zeitrelais, Leuchte und Motor der Aufgabe die Musterlösung ohne dessen Hauptsymbol (Teillösungen), mit LOGO! auch die Musterlösung mit leerem Programm; die KI sagt, was solche unfertigen Lösungen bekommen.

Zum Ändern liest die KI den Einsatzort mit moocp, und der Editor öffnet sich mit der Aufgabe; das Plugin liest sie selbst aus der Datei. Nach „Fertig“ ordnet das Plugin die Änderung ein (nur Form, Schaltung, Betriebsmittel) und prüft sie. Hat sich die Musterlösung geändert, vergleicht es ihr Verhalten mit der bisherigen und nennt sonst den kürzesten Ablauf, in dem sie sich unterscheiden: Neues Verhalten, das keine Anforderung prüft, legt die KI Ihnen in Worten vor. Sind nur Form oder Lage geändert, verhält sich die Musterlösung gleich und ist die Prüfung in Ordnung, erzeugt die KI nach Ihrem Ja die neue Version der Frage oder des Elements. Gibt es im Test schon Versuche, sagt Ihnen die KI vorher, ob Sie sie danach neu bewerten können (Abschnitt [Mit der KI anlegen und ändern](#mit-der-ki-anlegen-und-ändern) der Logikaufgabe).

#### LOGO! im Plan

Eine Stromlaufplanaufgabe kann eine LOGO! 230RCE enthalten (in der Leiste unter „Steuergeräte“, eine je Plan): Taster und Sensoren liegen an I1–I8, die Relaisausgänge Q1–Q4 schalten die Schütze, und das Programm bearbeiten Sie und die Lernenden im Editor der Logikaufgabe. Was Sie dazu wissen sollten:

- **Bewertet wird, was die Anlage tut.** Anforderungen nennen Taster, Schütze, Leuchten und Motoren, nicht die Ausgänge der LOGO!. Wie Lernende die Klemmen belegen und programmieren, ist ihnen überlassen.
- **Eine Verriegelung nur im Programm gilt als unsicher.** Beim Umschalten kann das neue Schütz schon zu sein, bevor das alte offen ist; die Verriegelung gehört auch in die Verdrahtung. Sagen Sie das im Aufgabentext, wenn Sie es bewerten.
- **Zuordnungsliste** (unter dem Plan, Knopf „Zuordnungsliste“): je Ein- und Ausgang das Betriebsmittel, bei Eingängen Schließer oder Öffner, und ein Kommentar. Mit der Formregel Zuordnungsliste gibt es dafür Punkte; geprüft wird nur, ob die Liste zum eigenen Plan passt, der Kommentar nie. Die Liste kann leer sein (Lernende füllen sie aus), vorbelegt (Zeilen in der Vorgabe) oder vorgegeben (Zeilen in der Vorgabe und „Vorgabe sperren“; leer gelassene Felder füllen Lernende aus). Im Erstellmodus füllt „Aus der Verdrahtung füllen“ sie aus dem Plan.
- **Drucken:** Die Papierfassung zeigt die LOGO! im Plan, dazu die Zuordnungsliste und Platz für das Programm (Abschnitt [Drucken](#drucken)).
- **Beispiel:** In der Aufgabe „Wendeschaltung mit LOGO!“ (30 Punkte) kostet eine Verriegelung nur im Programm 6 Punkte, eine fehlende Selbsthaltung 4 und ein falsches Schaltverhalten in der Zuordnungsliste 1. Verwendet das Programm einen Eingang, an dem nichts angeschlossen ist, läuft der Motor nie: 0 Punkte.

#### Vorgabe sperren

Mit dem Häkchen „Vorgabe sperren“ können Lernende die Bauteile und Leitungen der Vorgabe nicht verschieben, drehen, löschen oder umbeschriften; sie schließen neue Leitungen daran an, und die Beschriftungen lassen sich zur Seite schieben. Es verhält sich wie „Ausgangsstellung sperren“ der Logikaufgabe (Abschnitt [Ausgangsstellung sperren](#ausgangsstellung-sperren)): Jede abgelehnte Handlung sagt in der Statuszeile, warum; ein geladener Stand, der die Vorgabe verändert, wird abgelehnt; der gespeicherte Stand einer Frage wird immer gezeigt, mit einem Hinweis, was sich unterscheidet; im Erstellmodus bleibt alles änderbar, und die Punkte hängen nie von der Sperre ab. In der Zuordnungsliste einer LOGO! ist nur fest, was Sie ausgefüllt haben: Geben Sie etwa das Betriebsmittel vor und lassen das Schaltverhalten leer, tragen Lernende es ein.

#### Was Lernende tun

- **Zeichnen:** Bauteile aus der Leiste auf die Fläche ziehen oder in der Leiste anklicken und dann in die Fläche klicken; ein Bauteil rastet auf das Raster und auf die Achse eines Bauteils darüber oder darunter ein. R dreht, Entf löscht, Strg+Z und Strg+Y nehmen zurück und wiederholen, Strg+Mausrad zoomt. Leitungen zieht man von einem Anschluss, einer Schiene oder einer Leitung zum nächsten; der Editor führt sie rechtwinklig und setzt den Verbindungspunkt selbst. Leitungen, die sich nur kreuzen, sind nicht verbunden. Schienen beginnen untereinander: Eine neue übernimmt das linke Ende der vorhandenen, und beim Ziehen rastet das linke Ende dort ein (Alt hebt das auf). Eine Schiene hat, wenn sie gewählt ist, an den Enden Griffe zum Verlängern.
- **Beschriften:** Doppelklick auf ein Bauteil öffnet Kennzeichen, freien Text und Anschlussbezeichnungen, je nach Stufe als Eingabefeld, Auswahlliste (nur Kennzeichen) oder fest. Die Anschlussbezeichnungen tippt man in Felder an einem kleinen Bild des Symbols; das Freitextfeld des Kennzeichens schlägt die Kennzeichen vor, die im Plan schon vorkommen. Jede Beschriftung lässt sich an eine bessere Stelle ziehen. Die Strompfadnummer steht dort, wo der Strompfad oben beginnt; verlangt die Aufgabe sie von Hand, liegt an jeder dieser Stellen ein Eingabefeld.
- **Zuordnungsliste:** Mit LOGO! öffnet der Knopf „Zuordnungsliste“ die Liste unter dem Plan; „+“ legt für eine Klemme eine weitere Zeile an (etwa zwei parallele Taster). In der Simulation zeigt jede Zeile das Signal ihrer Klemme.
- **LOGO! programmieren:** Ein Doppelklick auf die LOGO! im Plan (oder der Knopf „Programm“) öffnet ihr Programm im Editor der Logikaufgabe. „Fertig“ übernimmt es und führt zurück zum Plan, „Abbrechen“ lässt das vorige stehen. „Aus Datei laden …“ holt ein Programm, das in einer Logikaufgabe gespeichert wurde, wenn die Lehrkraft Speichern und Öffnen freigibt.
- **Simulation:** „Simulation starten“ rechts oben. Taster hält man mit gedrückter Maustaste (oder Leertaste), Schalter, Not-Halt, Grenztaster und Näherungsschalter klickt man um, Schutzorgane löst man mit einem Klick aus und setzt sie zurück; neben einem ausgelösten steht „✕ ausgelöst“. Alle Symbole eines Betriebsmittels schalten gemeinsam: Zeigt man auf eines oder wählt es mit Tab, sind sie alle gerahmt, und solange es betätigt oder ausgelöst ist, sind sie blau hinterlegt. Leitungen mit einem Außenleiter sind rot, mit N blau, mit PE grün, ohne Spannung schwarz; ein Kurzschluss ist gestrichelt. Die Zeit eines Zeitrelais läuft sichtbar ab (ohne eingetragene Zeit 5 s). Hat ein Verbraucher keine Spannung, obwohl er angeschlossen ist, nennt der Editor den Grund („in Reihe mit …“, „Rückleiter fehlt“). Hat ein Motor Spannung und läuft nicht, ist er orange gestrichelt umrandet, und der Editor nennt den Grund (etwa zweimal derselbe Außenleiter); fließt dabei Strom durch ihn, sodass er heiß wird, pulsiert der Rand. Ein Plan, der flattert oder flattern kann, bleibt stehen, und der Editor nennt, was dabei schaltet und worauf es ankommt; „Zurücksetzen“ beginnt von vorn. Mit LOGO! steht beim Start unter dem Plan ihr Programm mit den Signalen, rot für 1 und blau für 0; Taster im Plan wirken sofort darin. Wer es schließt, holt es mit einem Doppelklick auf die LOGO! (oder dem Knopf „Programm“) zurück. An der LOGO! ist eine 1 rot, der Kontakt eines gesetzten Ausgangs schließt, und ohne L1 und N sagt sie, dass die Versorgung fehlt. Hängt das Ergebnis davon ab, welches Schütz zuerst schaltet, zeigt die Simulation eine der Möglichkeiten und sagt es.
- **Lösung prüfen** (mit `feedback`): Die Rückmeldung rechts nennt die Punkte, je Anforderung nach Kategorien ✓ oder ✗ und, bei einer verletzten Anforderung, das Gegenbeispiel Schritt für Schritt; ein Betriebsmittel, das im Plan fehlt oder ein Gerät anderer Art ist, steht einmal oben. Eine Formzeile listet ihre Verstöße, ein Klick darauf zeigt die Bauteile. Dauert die Prüfung länger, zeigt die Spalte den Fortschritt und „Prüfung abbrechen“. Nach einer Änderung steht oben „Lösung geändert – neu prüfen“.
- **Musterlösung, Menü „Datei“, Vollbild:** wie bei der Logikaufgabe, wenn die Lehrkraft sie freigibt. Im Erstellmodus stehen „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“ wie dort immer im Menü und gelten für die gezeigte Seite.
- **Test:** Der Editor schreibt den Fingerabdruck des Plans, den Plan und die Auswertung in die Antwortfelder; die Punkte stehen jederzeit fest. Nach der Abgabe ist der Plan schreibgeschützt, Ansehen und Simulieren gehen weiter. Nachbewerten geht wie bei der Logikaufgabe (Abschnitt [Bewerteter Test](#bewerteter-test-was-lehrkräfte-sehen-und-tun)).

#### Drucken

Element und Testfrage tragen eine Papierfassung wie bei der Logikaufgabe (Abschnitt [Drucken, wenn die Technik ausfällt](#drucken-wenn-die-technik-ausfällt)): unter dem Aufgabentext ein Bogen mit allen Bauteilen der Leiste, eine Tabelle der Betriebsmittel, die Vorgabe (falls sie Bauteile hat) und Karofelder zum Zeichnen. Mit LOGO! folgen die Zuordnungsliste, ausgefüllt mit dem, was die Vorgabe einträgt (der Rest ist frei zum Ausfüllen), die Bausteine, ein vorgegebenes Programm und eigene Karofelder dafür. Die Zeichnungen sind schwarz auf weiß; ein breiter Plan wird als Ganzes verkleinert, nie abgeschnitten. Die Musterlösung steht nie darauf.

#### Wofür die Punkte taugen

Es gilt, was für die Logikaufgabe steht (Abschnitt [Wofür die Punkte taugen und wofür nicht](#wofür-die-punkte-taugen-und-wofür-nicht)): Die Punkte sagen, was der Plan tut und ob seine Form den Normregeln folgt, nicht wie nah er an der Musterlösung ist. Zwei Beispiele aus der Beispielaufgabe „Motorsteuerung mit Selbsthaltung“ (31 Punkte):

- **Zu mild:** Ein Plan, in dem der Motor ohne Schütz direkt am Netz hängt, bekommt noch 22 Punkte, obwohl „Der Motor hat nur bei angezogenem Q1 Spannung“ mit 8 Punkten die schwerste Anforderung ist; einer ohne Selbsthaltung bekommt 28. Wie schwer ein Mangel wiegt, steckt nur in den Gewichten der Anforderungen.
- **Doppelt gezählt:** Heißt die Meldeleuchte H1 statt P1, fehlt P1 im Plan: Die Anforderung an die Leuchte ist verletzt, und die Formregel Kennzeichen zieht zusätzlich ab (26 Punkte).

Wer nach Augenmaß bewerten will, trägt die Punkte beim Nachbewerten ein.

### Zeitfunktionen und Uhr

Beide Aufgabenarten können die Zeitfunktionen der LOGO! anbieten: Ein-/Ausschaltverzögerung, Wochenschaltuhr, Jahresschaltuhr, Komfortschalter, asynchroner Impulsgeber, Zufallsgenerator und Treppenlichtschalter. Im Erstellmodus gibt das Häkchen „Zeitfunktionen“ sie frei (im Stromlaufplan, sobald die Aufgabe eine LOGO! anbietet); solange ein Zeitbaustein liegt, lässt es sich nicht abschalten. Ohne das Häkchen ändert sich für die Aufgabe nichts.

![Der Editor in der Simulation mit Zeitfunktionen: oben Datum und Uhrzeit mit „Uhr stellen“, über den Bausteinen die Restzeiten](docs/images/editor-zeit.png)

- **Bauen:** Die Bausteine stehen in der Leiste unter „Zeitfunktionen“. Doppelklick, Enter oder Rechtsklick öffnet die Eigenschaften mit Zeiten, Wochentagen, Schaltzeiten oder Daten; unter dem Baustein steht, was eingestellt ist. Oben im Fenster lässt sich die Hilfe aufklappen; sie erklärt jede Einstellung und zeigt an Beispielen, wie die Zeiten ablaufen.
- **Simulieren:** Die Zeiten laufen in Echtzeit, über dem Baustein steht die Restzeit („noch 4,2 s“). Die Uhr zeigt Wochentag, Datum und Uhrzeit; mit „Uhr stellen“ springt man zu einer Schaltzeit, laufende Zeiten laufen davon ungestört weiter. „Zurücksetzen“ behält die gestellte Uhr. Zeitrelais im Stromlaufplan laufen auf derselben Zeit.
- **Bewertung:** Anforderungen können beschreiben, was wann betätigt wird und in welchen Zeitfenstern was gelten muss („leuchtet nach dem Loslassen noch 60 Sekunden“). Alle anderen Anforderungen prüfen jede Reihenfolge, in der Zeiten ablaufen können, ohne die Dauern zu kennen. Die KI formuliert beides mit Ihnen; bei der Prüfung der Aufgabe meldet das Plugin Zeiten der Musterlösung, die keine Anforderung bemerkt. Das Gegenbeispiel zu einer verletzten Zeitanforderung lässt sich im Logikeditor nachspielen; der Stromlaufplan zeigt es als Liste.
- **Was fehlt:** Das Verhalten ist nach Handbuch und Hilfe nachgebaut; am Original geprüft sind **nur einzelne Grenzfälle**. **Remanenz** und **Parameterschutz** werden nicht simuliert, und der **Zufallsgenerator** ist nicht vorhersagbar. Bei Aufgaben mit Zeitfunktionen nennt die Rückmeldung keinen „einzigen Fehler“.

### Aufgaben auf den neuen Stand bringen

Jede Aufgabe in Moodle bringt Editor, Simulation und Bewertung selbst mit, und zwar so, wie sie beim Erzeugen waren. Ein neueres Plugin ändert daran zunächst nichts. Gilt für Logik- und Stromlaufplanaufgaben.

Sagen Sie der KI zum Beispiel:

- „Prüfe in meinem Kurs, welche Aufgaben veraltet sind.“ Dabei wird in Moodle nichts geändert.
- „Bring die Aufgaben im Kurs auf den neuen Stand.“ Die KI fängt ohne Rückfrage an. moocp fragt Sie nach den Freigaben (bei Seiten etwa eine je Abschnitt, bei Fragen eine je Kategorie); lehnen Sie eine ab, wird nichts Weiteres mehr zur Freigabe vorgelegt. Bei Elementen mit Herunterladen oder Vollbild erscheint die rote Codewarnung, neue Rechte kommen nicht dazu.

Statt eines Kurses geht auch eine einzelne Aktivität (Textseite, Textfeld, Aufgabe, Test) oder eine Fragensammlung. Die KI schlägt das auch selbst vor, wenn sie beim Lesen eine ältere Aufgabe sieht, und wartet dann auf Ihr Ja.

Ausgetauscht wird nur, was zum Plugin gehört. Anforderungen, Punkte, Musterlösung, Freigaben für Schüler, Ihr Text und Ihre Einstellungen bleiben. Eine Ausnahme sind Einstellungen von STACK, mit denen das Plugin rechnet (etwa das Dezimaltrennzeichen): Haben Sie sie in einer Frage geändert, setzt der Austausch sie zurück, und der Bericht nennt sie. Vorher rechnet das Plugin jede Aufgabe mit dem neuen Stand nach; Fragen bekommen eine neue Version, begonnene Versuche behalten die alte. Bewerten Sie einen Test in Moodle neu, nimmt Moodle auch für alte Versuche die neueste Version, außer am Platz im Test ist eine feste eingestellt; die Punkte sollten dabei bleiben, weil die neue Version die gespeicherten Auswertungen der alten annimmt (nachgerechnet, in Moodle selbst noch nicht erprobt). Der Bericht sagt je Aufgabe, was geschehen ist:

- **aktualisiert** (beim Prüfen: lässt sich aktualisieren) oder **schon aktuell**. War der Code einer Frage durch Speichern im Frageformular beschädigt, steht „Repariert“ dabei und dass das Plugin ihn nicht mit der Aufgabe in den Fragenvariablen vergleichen konnte. Hält ein Schutzdienst vor Ihrem Moodle das Speichern einer Frage zur Probe an, steht dabei, dass dieses Speichern und die Testfälle in Moodle ungeprüft sind.
- **braucht die KI:** etwa weil jemand sie in Moodle stark verändert hat, weil der Editor einer Frage eine andere Aufgabe enthält als ihre Fragenvariablen, oder weil sie mit dem neuen Stand andere Punkte gäbe. Die KI fragt Sie, ob sie sie umschreiben soll. Bei einer umgeschriebenen Frage bekämen alte Versuche beim Neubewerten meist 0 Punkte; die KI sagt es vorher (Abschnitt [Mit der KI anlegen und ändern](#mit-der-ki-anlegen-und-ändern)).
- **wartet wegen Abgaben:** Ein Element, in das Lernende schon abgegeben haben könnten, deren Lösungen sich danach eventuell nicht mehr öffnen. Besser erst nach Kursende; ordnen Sie es trotzdem an, geschieht es je Aktivität.
- **nicht möglich:** mit Grund, zum Beispiel weil eine Frage keine Sachnummer hat.

STACK-Fragen in Tests, die nicht aus diesem Kurs stammen oder deren Platz eine feste ältere Version hält, werden genannt und nie geändert. Fragen lassen sich nur mit dem Moodle-Plugin „Import question as new version“ aktualisieren. Ein großer Kurs dauert viele Minuten; reicht die Zeit eines Aufrufs nicht, sagt der Bericht es, und ein zweiter macht weiter. Das Nachrechnen kennt nur Musterlösung, Gegenproben und Testfälle: Eine andere Lösung eines Schülers kann mit dem neuen Stand andere Punkte bekommen.

# Entwicklerhandbuch

## Datenschutz und Datenwege

- **Keine eigenen Server.** Das Plugin erreicht keinen Rechner im Netz. Es spricht nur mit moocp auf demselben Rechner (um seinen Unterordner im Arbeitsordner zu erfahren) und öffnet den Editor für die Lehrkraft auf einer Adresse des eigenen Rechners (`localhost`). Es hat keine Zusatzadressen und keinen eigenen Zugang zu Moodle: Alles läuft über die Werkzeuge von moocp, mit dessen Freigaben. Meist ruft die KI sie auf; nur beim Prüfen und Aktualisieren vorhandener Aufgaben ([ADR 0031](docs/adr/0031-engine-nummer-und-austausch.md)) ruft das Plugin selbst Werkzeuge von moocp auf: Kursübersicht, Aktivitäten, Fragensammlungen, Fragen und Tests lesen, Aktivitäten ändern und neue Frageversionen einspielen ([ADR 0006](docs/adr/0006-kein-eigener-moodle-zugang.md)).
- **Keine Daten von Lernenden aus Moodle.** Das Plugin verarbeitet Aufgaben, Musterlösungen und die Lösungen, die die Lehrkraft selbst zum Ausprobieren baut oder [öffnet](#ausprobieren-ohne-moodle). Aus Moodle liest es keine Abgaben, Versuche, Bewertungen und Namen von Lernenden. Eine geöffnete Lösung geht nur an das Plugin auf demselben Rechner, ohne Dateinamen; steht in ihr selbst ein Name, kann das Plugin das nicht erkennen.
- **Im Browser der Lernenden.** Editor, Simulation und Rückmeldung laufen ganz im Browser; der eingebettete Code stellt keine Netzanfragen. Was Lernende bauen, bleibt dort, bis sie es abgeben: in einem Test als Antwort der Frage, in einer Aufgabe mit „Abgeben“ als Text ihrer Abgabe, beides in Moodle und nirgends sonst. Speichern Lernende ihren Stand als Datei, liegt sie auf ihrem Gerät.
- **An die KI** gehen Aufgabe, Musterlösung und die Prüfergebnisse dazu, die die Lehrkraft mit ihr erarbeitet, und eine beim Ausprobieren geöffnete Lösung, wenn die KI sie auf Wunsch liest. Was offen ist, kann die KI lesen: Die Seite bittet, nichts mit Namen zu öffnen; prüfen kann sie das nicht.

## Voraussetzungen

- [Dart SDK](https://dart.dev/get-dart) 3.14 oder neuer; das Dart aus einer Flutter-Installation genügt.
- Ein C-Compiler, weil beim Bauen QuickJS aus dem C-Quelltext übersetzt wird ([ADR 0001](docs/adr/0001-dart-mit-quickjs.md)): unter Windows Visual Studio 2022 oder die Build Tools mit der Arbeitsauslastung „Desktopentwicklung mit C++“, unter Linux clang, auf dem Mac die Command Line Tools von Xcode.
- Zum Packen unter Linux und auf dem Mac `zip` und `unzip`; `dart test` braucht sie dort auch.

## Bauen und Starten

```
dart pub get
dart build cli
build/cli/<Plattform>/bundle/bin/elektro
```

`dart build cli` übersetzt dabei QuickJS aus dem C-Quelltext und legt die Bibliothek (`quickjs_wrapper.dll`, `.so`, `.dylib`) im Ordner `lib/` neben `bin/` ab; beide Ordner gehören zusammen. Zum Entwickeln genügt `dart run` bzw. `dart test`, das den Hook ebenfalls ausführt.

## Als Plugin bauen und mit moocp entwickeln

moocp startet das Plugin als eigenes Programm und spricht es über MCP an, nach der Plugin-Schnittstelle 3, also mit moocp ab Version 0.16 ([Beschreibung im Repository von moocp](https://github.com/Moodle-in-Niedersachsene-V/moocp/blob/main/docs/plugins/schnittstelle-v2.md); was das Plugin davon nutzt: [docs/design.md](docs/design.md#schnittstelle-zu-moocp)). Den fertigen Plugin-Ordner (`bin/`, `lib/`, `web/`, `plugin.json`, `skills/`, `LICENSE.md`, `LIZENZEN.txt`) baut unter Windows

```
powershell -ExecutionPolicy Bypass -File bauen.ps1 [-Ziel <Ordner>]
```

nach `build/elektro` (auf dem Mac und unter Linux `bash bauen.sh`). Das Programm heißt unter Windows `bin/elektro.exe`, sonst `bin/elektro`; `bauen.sh` passt `program` in der `plugin.json` des Plugin-Ordners entsprechend an ([ADR 0023](docs/adr/0023-auslieferung-als-paket.md)). Beide Skripte holen die Pakete mit `--enforce-lockfile`: Nach einer Änderung an `pubspec.yaml` zuerst `dart pub get` ausführen. Installiert wird nicht der Ordner, sondern das daraus gepackte [Paket](#paket-und-release).

Zum Entwickeln hängt sich die installierte moocp (ab 0.16; ohne `-Moocp` die unter `%LOCALAPPDATA%\Programs\moocp\moocp.exe`) an das laufende Plugin an, ohne dass es installiert sein muss:

```
powershell -ExecutionPolicy Bypass -File starte_debug_plugin.ps1 [-Moocp <Pfad zur moocp.exe>]
bash starte_debug_plugin.sh [<Pfad zum Programm von moocp>]
```

Das Skript erzeugt einen Schlüssel, startet das Plugin aus dem Quelltext auf dem `developmentPort` aus `plugin.json` (47902) und dann moocp mit `--plugin-entwicklung`. moocp muss vorher beendet sein; es fragt im Dialog „Entwicklungs-Plugin anhängen“. Danach stehen `elektro_info` und die Werkzeuge der Logikaufgaben (`elektro_logik_…`), der Stromlaufplanaufgaben (`elektro_stromlaufplan_…`) und zum Ausprobieren (`elektro_ausprobieren`, Übersicht in [docs/design.md](docs/design.md)) zur Verfügung. Enter im Skript startet das Plugin nach einer Änderung mit demselben Schlüssel neu.

Die Version steht in `pubspec.yaml`, `plugin.json` und `lib/elektro.dart`; `test/plugin_json_test.dart` hält sie zusammen.

QuickJS aktualisiert man von Hand mit `./update_quickjs.sh` (lädt den neuesten Stand von quickjs-ng, ersetzt `third_party/quickjs/` und trägt die Version in `hook/build.dart` ein), danach `dart test`.

## Paket und Release

Ein Release entsteht automatisch: Ein Tag `v<Version>` startet in GitHub Actions den Workflow [release.yml](.github/workflows/release.yml). Er prüft, dass `plugin.json`, `pubspec.yaml`, `lib/elektro.dart`, der Abschnitt in `CHANGELOG.md` und der Tag dieselbe Version nennen, baut unter Linux x64, Windows x64 und macOS arm64, führt auf allen drei Systemen `dart test` aus, packt, prüft jedes entpackte Paket mit [tool/smoke.dart](tool/smoke.dart) und veröffentlicht erst, wenn alle drei durchgelaufen sind. Das Release enthält sieben Dateien: je System `elektro_<System>_<Arch>_<Version>.moocp` (ein Zip mit `plugin.json` an der Wurzel) und seine Prüfsumme `….moocp.sha256`, dazu einmal `plugin.json`. Ein eigener Installer wird nicht gebaut ([ADR 0023](docs/adr/0023-auslieferung-als-paket.md)).

So entsteht eine neue Version:

1. Die Version in `plugin.json`, `pubspec.yaml` und `lib/elektro.dart` erhöhen.
2. In `CHANGELOG.md` den Abschnitt `## <Version>` schreiben.
3. Bei der letzten Engine in `test/engine/fingerabdruecke.json` `freigegeben: true` eintragen ([Engine-Nummer](#engine-nummer)).
4. Committen, pushen und den Tag pushen:

   ```
   git tag v<Version>
   git push origin main v<Version>
   ```

Der Text des Releases ist der Abschnitt der Version aus `CHANGELOG.md`; relative Links darin zeigen dann auf die Dateien beim Tag. Er lässt sich nach der Veröffentlichung auf GitHub ändern. Wer ihn vorher selbst schreiben will, legt vor dem Push des Tags einen Entwurf (Draft) mit diesem Tag an: Der Workflow lädt die Dateien hinein, lässt den Text, wie er ist, und veröffentlicht ihn. „Publish release“ auf GitHub selbst nicht drücken: Ein veröffentlichtes Release ändert der Workflow nicht, er bricht ab, und die Pakete fehlen.

Zum Probelauf ohne Veröffentlichung den Workflow „Release“ auf GitHub unter „Actions“ mit „Run workflow“ starten (oder `gh workflow run release.yml --ref <Branch>`): Er baut und prüft alle drei Systeme und hängt die Pakete als Artefakte an den Lauf.

Von Hand packen lässt sich für das System, auf dem man arbeitet:

```
powershell -ExecutionPolicy Bypass -File erstelle_archiv.ps1
bash erstelle_archiv.sh
```

Beide bauen das Plugin neu nach `build/elektro` und legen Paket, Prüfsumme und `plugin.json` in `release/` ab.

## Engine-Nummer

Jede erzeugte Aufgabe trägt die Nummer ihrer Engine, also des Codes, der in ihr nach Moodle geht, und „Abgaben ab“; warum, steht in [ADR 0031](docs/adr/0031-engine-nummer-und-austausch.md). Die Liste der Engines ist `lib/core/engine/engine_liste.dart`. `test/engine/engine_fingerabdruck_test.dart` bildet eine Prüfsumme über alles, was nach Moodle geht (Quellen ohne Kommentare und die fertigen Ausgaben für die Aufgaben unter `test/engine/beispiele/`, der Code der Fragen darin ausgepackt, weil das Komprimieren je nach Dart-Version andere Bytes ergeben darf), und vergleicht sie mit dem Eintrag der aktuellen Engine in `test/engine/fingerabdruecke.json`. Weicht sie ab, nennt der Test den neuen Wert:

- Die Engine ist noch in keinem Release (`freigegeben: false`): den neuen Wert eintragen, die Nummer bleibt.
- Die Engine ist freigegeben (`freigegeben: true`): Eine neue Engine entsteht.

Eine neue Engine:

1. In `lib/core/engine/engine_liste.dart` den Eintrag mit der nächsten Nummer anhängen: ob die Aufgabendaten unverträglich sind (im Zweifel ja), ab welcher Engine sie gespeicherte Lösungen öffnet und was je Aufgabenart neu ist. Ob die Unterstützung alter Lösungen wegfallen darf, entscheidet der Entwickler; ohne ausdrückliches Ja bleibt sie. Alte Stände werden beim Laden umgewandelt, nie mit einer alten Simulation geöffnet.
2. Prüfen, ob die neue Engine gespeicherte Antworten von STACK-Fragen noch annimmt: Beim Neubewerten eines Tests misst Moodle sie an der neuesten Version ([ADR 0031](docs/adr/0031-engine-nummer-und-austausch.md), Grenzen). Haben sich das Format von `ans1` oder `ans3`, die Prüfsumme (`kennzeichen`, `lk_summe`) oder `lk_abnahme` geändert, bekämen alte Versuche 0 Punkte; dann zuerst klären, wie die Abnahme auch die alte Form annimmt oder wovor der Bericht warnt.
3. In `test/engine/fingerabdruecke.json` den Eintrag mit `freigegeben: false` anhängen und den Wert aus dem Test eintragen. Alle Einträge davor sind freigegeben.
4. Musterlösungen der neuen Engine unter `test/engine/loesungen/<nummer>/logik/<name>/` und `.../stromlaufplan/<name>/` anlegen: `aufgabe.json`, `stand.json` (die Musterlösung als Stand des Editors) und `abgabe.txt` (derselbe Stand als Text einer Abgabe, `MOOCP-STAND:1:…`). Jede Engine hat mindestens die Namen der vorigen, darunter je Aufgabenart eine Lösung mit Zeit (`treppenhaus`, `zeitrelais-logo-zeit`); kommt ein Format dazu (ein neues Bauteil, ein neuer Baustein mit eigenen Daten), kommt ein Name dazu. `test/engine/loesungen_test.dart` verlangt das für jede Nummer, deren Lösungen die aktuelle Engine öffnet, und bewertet jede Lösung mit voller Punktzahl. Die Ordner freigegebener Engines ändert niemand.

Beim Release wird bei der letzten Engine `freigegeben: true` eingetragen, wenn `dart test` grün ist. Vorher brechen `erstelle_archiv.ps1` und `erstelle_archiv.sh` ab, damit keine Engine ausgeliefert wird, die sich danach noch ohne neue Nummer ändern ließe.

## Fremder Code

QuickJS-ng ist als Quelltext unter `third_party/quickjs/` eingebettet und steht unter der MIT-Lizenz ([third_party/quickjs/LICENSE](third_party/quickjs/LICENSE)). Die Dart-Abhängigkeiten stehen unter BSD-3-Clause bzw. MIT (siehe Kommentar in `pubspec.yaml`). [LIZENZEN.txt](LIZENZEN.txt) nennt beides für Anwender und wird mit `LICENSE.md` in den Plugin-Ordner und damit in das Paket kopiert; wer eine Abhängigkeit oder QuickJS ändert, pflegt sie dort mit.

## Tests

```
dart format .
dart analyze
dart test
```

Die Tests mit Maxima (Tag `maxima`) vergleichen die Bewertung des JS-Prüfkerns bitgleich mit der des Maxima-Kerns und spielen Zufallsschaltungen und Bedienfolgen gegen die Simulation durch (`test/logik/kern_vergleich_test.dart`, `test/logik/orakel_test.dart`); `test/logik/abnahme_test.dart` prüft die Abnahme der Auswertung in Maxima. Die Punkte nach Verhalten, die Suche nach dem Einzelfehler und die Auswertung des JS-Kerns testet `test/logik/korrektur_test.dart` ohne Maxima; die Bibliothek `logik.dart` und die Abnahme einer Antwort `test/logik/frage_abnahme_test.dart` und `bibliothek_test.dart`; Netzliste und Aufbauvergleich `test/logik/aufbau_test.dart` (ohne Prüfkern) und `aufbau_punkte_test.dart` (gleicher Aufbau, gleiche Punkte). Maxima 5.50 wird als Prozess gestartet; gefunden wird es unter `C:\maxima-5.50.0\bin\maxima.bat` oder über die Umgebungsvariable `MAXIMA` (Pfad zu `maxima.bat` bzw. `maxima`). Ohne Maxima werden diese Tests mit Hinweis übersprungen, nicht rot. Mit Maxima läuft `dart test` rund eine Minute; nur die Maxima-Tests laufen mit `dart test -t maxima`, alle anderen mit `dart test -x maxima`. Die Zeiten der Suche nach dem Einzelfehler in QuickJS und Node misst `dart test --run-skipped -t messung` (Tag `messung`, sonst übersprungen; Messwerte in [docs/design.md](docs/design.md)). Die Zufallsschaltungen haben feste Startwerte, die Tests sind deterministisch.

Die Tests der Stromlaufplanaufgabe stehen unter `test/stromlaufplan/`: Simulationskern (Netze, Verbraucher, Kurzschluss, Motor, Einschwingen, Wettlauf, Zeit), Prüfkern (Verhalten, Formregeln, Fingerabdruck, Vergleich), die Teile des Editors ohne Oberfläche, die in QuickJS laufen (Modell, Leitungen, Beschriftung, Entwurf, Simulationsanzeige und -steuerung, Rückmeldung), Dart-Domäne, STACK-Frage, Element, Papierfassung und Werkzeuge. Die Beispielaufgaben Selbsthaltung, Wendeschütz, Stern-Dreieck und Wendeschaltung mit LOGO! (`wendeschuetz-logo`) liegen unter `web/beispiele/stromlaufplan/`, fehlerhafte Lösungen dazu unter `test/stromlaufplan/beispiele/`, die erzeugten Fragen, Elemente, Papierfassungen und Berichte zum Vergleich unter `test/stromlaufplan/vergleich/`. `test/stromlaufplan/plan_frage_abnahme_test.dart` prüft die Abnahme der Auswertung in Maxima (Tag `maxima`), `test/stromlaufplan/beispiele_berichte_test.dart` vergleicht die Berichte der Beispiele mit der Aufzeichnung, `test/stromlaufplan/messung_suche_test.dart` misst die Suche (Tag `messung`). Der gemeinsame Suchlauf hat `test/gemeinsam/erkundung_test.dart`.

Was kein Test abdeckt, prüft man von Hand im Browser: [docs/browser-pruefung.md](docs/browser-pruefung.md).

## Projektstruktur

Die Ordner und ihre Aufgaben stehen im [Design](docs/design.md#ordner).

Neben dem Plugin gibt es die Bibliothek `package:elektro/logik.dart`: Ein anderes Dart-Programm kann damit aus den Fragenvariablen einer Frage dieses Plugins und den Antwortfeldern einer Abgabe die Tatsachen der Bewertung rechnen (Bericht mit verletzten Anforderungen und Einzelfehler, Abnahme der Auswertung), etwa um daraus einen Punktevorschlag für die Lehrkraft zu bauen. Dazu kommen zwei Funktionen ohne JS-Kern: `netzliste` schreibt eine Schaltung als kurzen Text mit einer Zeile je Baustein (`B004 = RS(S: I1, R: B003)`), ohne Positionen und ohne Freitext der Schaltung, und `vergleicheAufbau` sagt, ob zwei Schaltungen (etwa Abgabe und Musterlösung) im Aufbau gleich sind, und nennt sonst die Unterschiede in Worten. Gleich heißt derselbe Graph aus Bausteinen, unabhängig von Nummern, Reihenfolge und Lage; im Zweifel ist das Ergebnis „verschieden“. Ob zwei verschieden gebaute Lösungen gleichwertig sind, sagt das Verhalten (`Pruefkern.vergleiche`). Die Bibliothek bekommt nur Zeichenketten und lädt den JS-Kern aus einem `web/`-Ordner, den der Aufrufer nennt ([ADR 0012](docs/adr/0012-bewertung-als-bibliothek.md), Überblick im [Design](docs/design.md#bibliothek)).

Für Stromlaufplanaufgaben gibt es `package:elektro/stromlaufplan.dart` mit denselben Funktionsnamen: `frageDatenAusFragenvariablen` liest Aufgabe, Kennung, Schlüssel und Höchstpunkte aus den Fragenvariablen (und liefert `null` für die Frage einer Logikaufgabe; sie wirft einen `FormatFehler`, wenn der Text keine Frage dieses Plugins ist oder Aufgabe, Kennung, Schlüssel oder Höchstpunkte fehlen oder nicht zu lesen sind), `rechneAbnahmeNach` rechnet zu `ans1` (Fingerabdruck), `ans2` (Plan) und `ans3` (Auswertung) einer Abgabe nach, ob die Antwort zusammenpasst (`antwortPasst`: `ans1` ist der Fingerabdruck von `ans2`; Maxima prüft das nicht), ob die Frage die Auswertung annimmt (`bestaetigt`: Form, Höchstpunkte und Kennzeichen von `ans3` stimmen zu `ans1`; sonst gibt die Frage 0 Punkte) und was der Plan wirklich bekommt (`bericht`); unlesbare Antworten sind ein `AbnahmeUnlesbar`, kein Fehler, und `netzliste` und `vergleicheAufbau` lesen und vergleichen Pläne im Aufbau; ein „verschieden“ nennt getrennt Symbole nur auf einer Seite, andere Kennzeichen, andere Anschlussbezeichnungen und andere Verbindungen. Die Netzliste nennt auch Programm und Zuordnungsliste einer LOGO!, und `kern.zuordnung(plan)` liefert je Adresse, was verdrahtet, programmiert und in der Liste erklärt ist; die Kommentare der Liste sind freier Text von Lernenden und stehen in der Netzliste nur mit `woertlich: true`. In der Netzliste ersetzt ein `?` jedes Kennzeichen und jede Anschlussbezeichnung, die nicht die übliche Form haben (`Q1`, `13`), damit kein freier Text einer Abgabe in eine Antwort gerät. Mit `netzliste(kern, plan, woertlich: true)` stehen beide so darin, wie der Plan sie schreibt (ein Kennzeichen ohne Leerraum am Rand und ohne führendes „-“): ein Wort aus Buchstaben, Ziffern und `. _ + / -` unverändert, alles andere als Zeichenkette in JSON-Schreibweise. Ein Zeilenumbruch wird zu `\n`, jedes andere Steuer- oder unsichtbare Zeichen zu `\uXXXX`; es bleibt bei einer Zeile je Netz. Das ist Text von Lernenden: Wer ihn an ein Sprachmodell weitergibt, muss ihn dort als Daten kennzeichnen. Wer beide Bibliotheken benutzt, importiert sie mit Präfix. Ein Programm, das das Plugin als Paket einbindet (`path:`-Abhängigkeit) oder neben das gebaute Plugin legt, findet den Ordner `web/` selbst; sonst nennt es ihn.

```dart
import 'package:elektro/stromlaufplan.dart';

final kern = await JsStromlaufplanPruefkern.laden(); // oder webOrdner: Directory('…/web')
final frage = frageDatenAusFragenvariablen(fragenvariablen)!;
final abnahme = rechneAbnahmeNach(kern, frage, ans1: ans1, ans2: ans2, ans3: ans3);
if (abnahme case AbnahmeGerechnet(:final antwortPasst, :final bestaetigt, :final bericht)) {
  print('${bericht.punkte}/${bericht.hoechstpunkte}, passt: $antwortPasst, bestätigt: $bestaetigt');
}
kern.freigeben();
```

## Aufgabenformat, Schaltungsformat und Ausdrücke

Das JSON der Logikaufgabe (Felder, Anzeige-Schalter), das Schaltungsformat der Lösungen, die Ausdruckssprache der Anforderungen (`immer`, `erreichbar`, `vorher(…)`, `steigt(…)`) und das Simulationsmodell (Zeitbausteine und `zeitablauf` in [zeit.md](skills/gemeinsam/zeit.md)) stehen in [skills/elektro-logikaufgabe/references/format.md](skills/elektro-logikaufgabe/references/format.md), dem Format, das auch die KI liest. Das Ableiten von Anforderungen beschreibt [anforderungen.md](skills/elektro-logikaufgabe/references/anforderungen.md) im selben Ordner. Die Beispielaufgaben mit Musterlösung liegen unter `web/beispiele/`, Lösungen unterschiedlicher Güte dazu unter `test/logik/beispiele/`.

Für die Stromlaufplanaufgabe stehen Aufgaben- und Planformat, die Sprache der Anforderungen mit den Formregeln und die Bauteile in [skills/elektro-stromlaufplanaufgabe/references/format.md](skills/elektro-stromlaufplanaufgabe/references/format.md), das Ableiten der Anforderungen in [anforderungen.md](skills/elektro-stromlaufplanaufgabe/references/anforderungen.md) im selben Ordner.

## Bildschirmfotos für die README

```
powershell -ExecutionPolicy Bypass -File docs\images\quelle\bilder.ps1 [-Chrome <Pfad zur chrome.exe>]
```

erzeugt die Bilder der README mit Chrome ohne Fenster: `docs/images/editor-simulation.png`, `editor-pruefen.png`, `editor-erstellen.png`, `editor-ausprobieren.png` und `editor-zeit.png` aus `docs/images/quelle/szene.html` (Logikeditor, Aufgaben `muehle-band` und `treppenhaus` aus `web/beispiele/logik/`), `stromlaufplan-editor.png`, `stromlaufplan-simulation.png`, `stromlaufplan-pruefen.png` und `stromlaufplan-erstellen.png` aus `plan-szene.html` (Stromlaufplan-Editor, Aufgabe `selbsthaltung` aus `web/beispiele/stromlaufplan/`) und `ausprobieren.png` von der laufenden Seite (`ausprobieren.dart` startet sie wie das Plugin). `szene.js` und `plan-szene.js` bringen den Editor in den Zustand der Szene. Nach Änderungen an der Oberfläche neu erzeugen und die Bilder ansehen.

## Entwicklerseiten

Die Seiten unter `docs/images/quelle/` laden die Editoren unverändert aus `web/` und gehören nicht zum Plugin. Sie brauchen einen statischen Server am Wurzelordner des Projekts (etwa `python -m http.server 8123`, dann `http://localhost:8123/docs/images/quelle/…`); `zwei-editoren.html` und `plan-und-logik.html` brauchen zusätzlich `build/bilder/daten.js`, das `bilder.ps1` schreibt.

- `stromlaufplan-szene.html`: der Stromlaufplan-Editor mit einer Beispielaufgabe, im Lösungs- oder Erstellmodus (`?aufgabe=selbsthaltung&loesung=muster&modus=loesen`, mit LOGO! `?aufgabe=wendeschuetz-logo`); im Lösungsmodus steht wie in Moodle der Aufgabentext über dem Editor; die Leiste oben wählt Aufgabe, Lösung, Stufen der Beschriftung, Rückmeldung und Lesemodus, die Parameter stehen im Kopf von `stromlaufplan-szene.js`.
- `stromlaufplan-szene.html?logo=1`: dieselbe Seite mit einer verdrahteten Steuerung mit LOGO!; `&programm=klein|gross` gibt ihr ein Programm, `&liste=1` drei Zeilen der Zuordnungsliste, `&live=feld|symbol` wählt, wo die Simulation das Programm zeigt.
- `logo-im-plan.html`: Platzprobe der Programmansicht in einem 760 Pixel hohen Kasten (`?breite=800|1000|1200&ansicht=programm|neben|ueber&leisten=0|1`).
- `abgabe.html`: das Abgeben aus dem Editor ohne Moodle, mit dem erzeugten Element beider Editoren (Stromlaufplan auch mit LOGO!) und dem echten Abgabebaustein aus einem Checkout von moocp. Vorher `dart run docs/images/quelle/abgabe.dart <Pfad zum Checkout von moocp>` ausführen; das legt Elemente und Baustein nach `build/abgabe/` (nach jeder Änderung an den Editoren wiederholen). Die Seite ahmt die Aufgabenseite und „Abgabe bearbeiten“ nach, samt Speichern und „Aufgabe abgeben“, auch mit dem Rollen zum Speichern-Knopf und der Rückfrage beim Verlassen: `?aufgabe=stromlaufplan|logo|logik&stand=leer|gespeichert|abgegeben&seite=aufgabe|bearbeiten`, dazu `&feld=fremd|beschaedigt` (anderer Text im Abgabefeld, beschädigter Stand), `&baustein=aus` (ohne Baustein) oder `&baustein=<Adresse>` und `&element=<Adresse>` für andere Dateien. Ob ein echtes Moodle sich ebenso verhält, zeigt sie nicht.
- `symbole.html`: alle Schaltzeichen der Bauteilbibliothek.
- `zwei-editoren.html` und `plan-und-logik.html`: zwei Editoren auf einer Seite (zwei Logikeditoren bzw. ein Plan- und ein Logikeditor), mit einem Zähler der Hörer an Dokument und Fenster, der zeigt, dass jeder Editor beim Abbauen alles abnimmt.

## Weitere Dokumentation

- [Anforderungen](docs/requirements.md)
- [Design](docs/design.md)
- [Entscheidungen](docs/adr/)
- [Fachsprache](GLOSSARY.md)
- [Changelog](CHANGELOG.md)
