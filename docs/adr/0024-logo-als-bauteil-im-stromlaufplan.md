# 0024 LOGO! als Bauteil im Stromlaufplan

Status: gilt.

Schützsteuerungen werden auch mit einer Kleinsteuerung gebaut: Taster und Sensoren liegen an ihren Eingängen, ihre Relaisausgänge schalten die Schütze, und was zwischen beiden gilt, steht in einem Programm. Ein solcher Aufbau ist zugleich Verdrahtung und Programm; ein Fehler kann in beidem liegen und zeigt sich erst im Zusammenspiel.

## Entscheidung

**Die LOGO! 230RCE ist ein Bauteil mit Innenleben.** Sie steht hinter der Naht aus [ADR 0020](0020-editoren-sind-komponenten.md): Versorgung an L1 und N, acht Eingänge, vier Relaisausgänge mit je zwei Klemmen. Ihr Programm ist eine Schaltung der Logikaufgabe und wird mit deren Simulation gerechnet. Jeder Eingang ist dort ein Schließer: 1, wenn an der Klemme Spannung liegt; ein Öffner im Plan kehrt das Signal durch die Verdrahtung um. Ohne Versorgung sind alle Ausgänge 0 und der Zustand des Programms ist verloren. Das Programm kann Zeitbausteine enthalten, wenn die Aufgabe sie anbietet ([ADR 0029](0029-zeitbausteine-und-zeitablauf.md)); Plan und Programm laufen auf einer Zeitbasis ([ADR 0030](0030-eine-zeitbasis.md)).

**Plan und Programm werden zusammen simuliert und gemeinsam nach Verhalten bewertet.** Es gibt keine eigenen Punkte für das Programm. Eine Anforderung spricht von den Betriebsmitteln der Anlage (Taster, Schütze, Leuchten, Motoren) und kann die Ausgänge der LOGO! nicht lesen; wer sie nennt, bekommt einen Fehler der Aufgabe. Unter `betriebsmittel` darf sie trotzdem stehen (Kennbuchstabe K oder A), denn so sagt die Aufgabe, wie sie heißen soll.

**Eine Verriegelung nur im Programm gilt als unsicher.** Die Relaiskontakte schalten mit den Spulen im selben Durchlauf, und beim Umschalten prüft die Überlappungsprobe den Augenblick, in dem das neue Schütz schon zu und das alte noch nicht auf ist ([ADR 0021](0021-wettlauf.md)). Die Schütze der Anlage brauchen die Verriegelung deshalb in der Verdrahtung; ein Programm, das Q1 und Q2 nie zugleich setzt, ersetzt sie nicht.

**Bearbeitet wird das Programm im Editor der Logikaufgabe, an der Stelle des Plans.** Die Programmansicht tauscht die Zeichenfläche gegen eine unveränderte Instanz des Logikeditors. Jede Änderung steht sofort im Plan und damit in Antwort und Entwurf, damit eine Abgabe bei offener Ansicht nichts verliert; im Plan sind alle Änderungen einer Sitzung ein Rückgängig-Schritt.

**In der Simulation zeigt der Plan das laufende Programm.** Derselbe Editor zeigt, nur zum Ansehen, das Programm mit den Signalen, die die Simulation des Plans rechnet (Option `fremdeWerte` des Logikeditors, ohne sie bleibt er unverändert). Er rechnet nichts selbst, damit Plan und Programm nie Verschiedenes zeigen. Der Plan bleibt dabei bedienbar.

**Nur Aufgaben mit LOGO! tragen ihren Code.** STACK-Frage und Element bekommen die Dateien der LOGO! und den Editor der Logikaufgabe nur, wenn Vorgabe, Musterlösung oder eine Gegenprobe eine enthält. Eine solche Frage ist rund 1,5 MB groß, eine ohne wächst um nichts. Ebenso bekommen Frage und Element den Zeitkern nur, wenn die Aufgabe Zeitbausteine anbietet.

**Der Editor lässt eine LOGO! je Plan zu.** Der Kern rechnet auch mehrere; ein geladener Plan mit zweien bleibt, wie er ist. Gedreht wird sie nicht: Ihre Klemmen sind aufgedruckt. In einer gesperrten Vorgabe sind Lage und Beschriftung fest, das Programm nicht.

## Gründe

- Eine Steuerung aus Verdrahtung und Programm ist richtig, wenn die Anlage tut, was sie soll. Das lässt sich nur am Zusammenspiel feststellen, und so bleibt [ADR 0009](0009-punkte-nur-nach-verhalten.md) unverändert.
- Liest eine Anforderung Ausgänge, schreibt sie Belegung und Aufbau des Programms vor: Eine richtige Lösung mit anders belegten Ausgängen verlöre Punkte.
- Was das Modell als Überlappung findet, ist an einer wirklichen Anlage ein Kurzschluss, wenn das abfallende Schütz langsamer ist als das anziehende. Ein Programm, das sich allein darauf verlässt, ist nicht sicher.
- Der vorhandene Editor ist den Lernenden aus Logikaufgaben vertraut und deckt Bearbeiten und Ausprobieren ab. Im Rahmen einer Testfrage gibt es kein Vollbild ([ADR 0005](0005-einsatzorte.md)), und nur an der Stelle des Plans bekommt er genug Platz: bei 800 Pixel Breite und 760 Pixel Höhe eine Zeichenfläche von 622 × 600 Pixel.
- Ein eigener Code je Aufgabe mit LOGO! hält die übrigen Fragen klein.

## Verworfen

- **Ein eigener Programmeditor im Plan-Editor** (auch ein zweiter Zeichner nur für die Anzeige): verdoppelt Bausteine, Leitungen und Bedienung und läuft vom Editor der Logikaufgabe weg.
- **Plan und Programm nebeneinander oder übereinander:** Bei angenommenen 1000 Pixel nebeneinander bleiben nach den Bauteilleisten 268 Pixel Fläche für den Plan und 324 für das Programm; übereinander bleiben je rund 300 Pixel Höhe. Beides reicht für keinen der beiden.
- **Das Programm für sich bewerten** (eigene Anforderungen an die Ausgänge, Vergleich mit dem Programm der Musterlösung): verlangt eine bestimmte Belegung und bewertet nicht, was die Anlage tut.
- **Eine Verriegelung nur im Programm als sicher werten:** Das Modell unterschiede Programm und Verdrahtung, und die Bewertung wäre großzügiger als die Anlage.
- **Eine zweite Simulation für die Anzeige** (die des Logikeditors mit den Eingängen des Plans): zwei Zustände des Programms, die auseinanderlaufen.
- **Das Programm in das Symbol der LOGO! zeichnen** als Ort für Lernende: Dort stehen bei 100 % Zoom 214 × 59 Pixel zur Verfügung; ein ganzes Programm ist darin nicht lesbar. Nur die Entwicklerseite zeigt diesen Ort noch zum Vergleich (Option `programmAnzeige`).
- **Die Programmdateien immer in Frage und Element:** jede Aufgabe ohne LOGO! trüge rund ein halbes Megabyte, das sie nie benutzt.
