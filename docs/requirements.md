# Anforderungen

Was die Software leisten muss, im aktuellen Stand. Änderungen über die Zeit stehen in der Git-Historie, nicht hier.

## Ziel

moocp um besondere Funktionen für Elektrotechnik und Mechatronik erweitern. Jede Funktion steht für sich; weitere kommen später hinzu. Die erste Funktion sind **Logikaufgaben**: Lernende bauen in einem Editor im Stil von LOGO!Soft Comfort eine Verknüpfungssteuerung, simulieren sie und bekommen eine Bewertung oder Feedback, das das Verhalten der Schaltung prüft, nicht ihren Aufbau.

## Nutzer

- **Lehrkräfte** an berufsbildenden Schulen (Elektrotechnik, Mechatronik, Steuerungstechnik), die mit moocp und einem KI-Werkzeug ihre Moodle-Kurse pflegen. Sie kennen LOGO!Soft Comfort, aber nicht unbedingt diese Funktion.
- **Lernende**, die die Logikaufgaben in Moodle bearbeiten. Sie sehen nur Moodle, nie das Plugin.

## Funktionale Anforderungen

### L1 Logikaufgabe entwerfen und bearbeiten

- Die Lehrkraft baut Ausgangsstellung und Musterlösung und legt Ein- und Ausgänge fest, im Erstellmodus des Editors im Browser. Das Plugin öffnet den Editor selbst; die Lehrkraft öffnet keine Datei von Hand und speichert nichts auf der Festplatte.
- Alternativ beschreibt die Lehrkraft die Aufgabe, die KI baut einen Entwurf, und das Plugin zeigt ihn im Editor.
- Der Editor bleibt offen, während die Lehrkraft mit der KI spricht. Die KI kann lesen, was gebaut ist, und auf Wunsch der Lehrkraft etwas einbauen; die Lehrkraft sieht es sofort, kann es mit einem Schritt zurücknehmen, und die KI überschreibt nie, was die Lehrkraft gerade gebaut hat.
- „Fertig“ im Editor gibt den Stand frei, den die KI abholt.
- Eine Logikaufgabe, die schon in Moodle steht, lässt sich auf demselben Weg wieder im Editor öffnen, ändern und neu einspielen. Das Plugin liest sie selbst aus der von moocp gelesenen Datei, ordnet die Änderung ein (nur Form, Schaltung, Ein- und Ausgänge) und prüft sie; die Logikaufgabe geht dabei nicht als JSON durch die KI, solange die Anforderungen unverändert gelten.
- Die KI leitet die Anforderungen mit Punkten ab und legt sie der Lehrkraft in Worten vor. Die fachlichen Entscheidungen trifft die Lehrkraft (Abschnitt „Entscheidungen der Lehrkraft“ im Skill).

### L2 Logikaufgabe prüfen

- Vor dem Einspielen prüft das Plugin die Logikaufgabe: Eine leere Abgabe und die unveränderte Ausgangsstellung bekommen 0 Punkte, die Musterlösung die volle Punktzahl, jede Gegenprobe genau ihr erwartetes Ergebnis, jeder Ausgang hat eine Anlauf-Regel oder ausdrücklich keine.
- Eine Lösung lässt sich bewerten, mit Bericht und kürzestem Gegenbeispiel je verletzter Anforderung.
- Punkte gibt es nur für das Verhalten der abgegebenen Schaltung. Hat eine Lösung genau einen Fehler (eine fehlende oder überzählige Negation, ein falscher Bausteintyp, ein falsch angeschlossener Eingang), nach dessen Behebung sie die volle Punktzahl erreicht, nennt die Rückmeldung die Stelle; die Punkte ändert das nicht. Teilpunkte dafür vergibt die Lehrkraft beim Nachbewerten ([ADR 0009](adr/0009-punkte-nur-nach-verhalten.md)).
- Die Prüfung der Logikaufgabe bewertet auch die leere Schaltung (bekommt sie Punkte, ist das eine Meldung) und je Ausgang die Musterlösung ohne diesen Ausgang (Teillösung); die Punkte der Teillösungen nennt sie als Tatsachen, ohne das Erzeugen zu sperren. Daran erkennt die KI Anforderungen, denen eine Voraussetzung fehlt ([ADR 0011](adr/0011-bewertung-ausprobieren-statt-beurteilen.md)).
- Die KI legt der Lehrkraft das Schema als Tabelle in Worten vor, mit dem, was unfertige Lösungen bekommen, und fragt einmal nach der Gewichtung. Auf Wunsch probiert die Lehrkraft die Bewertung im Erstellmodus auf der Seite „Ausprobieren“ an eigenen Lösungen aus; sie sieht dort die Rückmeldung, die Lernende bekämen. Das ist freiwillig, und die Seite gehört nicht zur Aufgabe.
- Auf dem Rechner der Lehrkraft ist dafür weder Node.js noch Maxima nötig.
- Ein anderes Dart-Programm kann aus den Fragenvariablen einer Frage des Plugins und den drei Antwortfeldern einer Abgabe die Tatsachen der Bewertung rechnen (Bericht, Abnahme der Auswertung), ohne das Plugin zu starten ([ADR 0012](adr/0012-bewertung-als-bibliothek.md)).
- Wie in LOGO! läuft jede Rückführung über einen Ausgang oder einen Merker (M1–M7, je einmal): Eine Schaltung mit einer Schleife ohne beides ist ungültig und bekommt keine Punkte, die Meldung nennt die Bausteine. Der Editor lässt eine solche Verbindung gar nicht erst zu und lädt keine solche Schaltung; die Suche nach dem Einzelfehler schlägt keine vor ([ADR 0010](adr/0010-rueckfuehrung-nur-ueber-merker-oder-ausgang.md)).
- Wie in LOGO!Soft Comfort dürfen Lernende Ein- und Ausgänge legen, die die Aufgabe nicht hat (I1–I8, Q1–Q4), und Nummern ändern; das stört die Bewertung nicht: Ein Eingang, den die Aufgabe nicht hat, wird nie betätigt, ein solcher Ausgang zählt bei keiner Anforderung, ein Ausgang der Aufgabe, den die Lösung nicht hat, bleibt 0.

### L3 Einsatzorte

| Einsatzort | Bewertung | Gespeichert |
|---|---|---|
| Frage in der Aktivität Test (STACK) | im Browser der Lernenden (JS-Prüfkern); Maxima prüft nur, dass die Auswertung zur Abgabe gehört | ja, im Versuch |
| Textseite | keine, auf Wunsch Feedback im Browser | nein |
| Textfeld | keine, auf Wunsch Feedback im Browser | nein |
| Beschreibung der Aktivität Aufgabe | keine, auf Wunsch Feedback im Browser | nein; Lernende speichern ihren Stand mit Export als Datei und geben ihn von Hand ab, oder sie kopieren ihn (Zwischenablage), wenn die Lehrkraft das freigibt |

- Ein Test kann bewertet sein oder nur der Übung dienen, etwa mit unbegrenzten Versuchen, „Jeder Versuch baut auf dem letzten auf“ und „Bester Versuch“.
- Weitere Textfelder (Abschnitt, Buchkapitel, Beschreibungen) sind nicht Teil der ersten Version.

### L4 Alles bleibt am Einsatzort

- Alles, was zu einer Logikaufgabe gehört (Ein- und Ausgänge, Ausgangsstellung, Musterlösung, Anforderungen, Gegenproben, Anzeige-Schalter), steckt dort, wo sie eingesetzt ist: in der STACK-Frage oder im Element der Textseite, des Textfelds oder der Aufgabe. Es gibt keine zweite Ablage, weder lokal noch in Moodle, und keine Verweise zwischen Einsatzorten.
- Aus jedem Einsatzort lässt sich die Logikaufgabe vollständig zurückgewinnen und bearbeiten.
- Jeder Einsatzort trägt eine Papierfassung, die nur im Druck erscheint: die Bausteine, die Ein- und Ausgänge, die Ausgangsstellung und Platz zum Zeichnen von Hand, nie die Lösung. So lässt sich die Aufgabe drucken, wenn die Technik ausfällt (siehe `docs/design.md`, Papierfassung).

### L5 Was Lernende sehen dürfen

- **Test:** Die Musterlösung erreicht den Browser der Lernenden nur, wenn die Lehrkraft sie freigegeben hat (`anzeige.musterloesung`), auch nicht versteckt im Quelltext. Die Anforderungen (Ausdrücke und Punkte, nicht ihre Texte) stehen immer im Quelltext, weil der Editor in der Frage selbst bewertet ([ADR 0008](adr/0008-bewertung-im-browser.md)); ihre Texte erscheinen nur mit `anzeige.feedback`. Die Musterlösung im allgemeinen Feedback zeigt Moodle nach den Überprüfungsoptionen des Tests.
- **Element:** Ein Element ist für Lernende lesbar, auch Teile ohne Knopf. Musterlösung und Anforderungen dürfen darin stehen. Die Lehrkraft wird darauf hingewiesen (L7).

### L6 Anzeige-Schalter

Je Logikaufgabe entscheidet die Lehrkraft einzeln, ohne Vorgabewert: Feedback („Lösung prüfen“), Musterlösung während der Bearbeitung, Export (Speichern und Öffnen; als Datei, im Test als HTML-Seite, im Element als JSON; im Element trägt der Rahmen dann `allow-downloads`, ohne Export bleibt dort nur die Zwischenablage), **Zwischenablage** (Stand als Text kopieren und laden; unabhängig vom Export) und freiwillig **Vollbild** (nur im Element, Rahmen mit `allowfullscreen`; im Test nicht möglich). Ein Rahmen mit mehr Rechten schreibt moocp nur mit Codeausnahme und der Zustimmung der Lehrkraft.

### L7 Beratung

- Kommt im Gespräch Steuerungstechnik vor (SPS, LOGO!, Verknüpfungssteuerung, Selbsthaltung, Schütz, Not-Aus, Lernfeld …), bietet die KI Logikaufgaben von sich aus an, mit einem kurzen didaktischen Vorschlag. Die Lehrkraft muss die Funktion nicht kennen.
- Die KI berät zum Einsatzort: Ein Test speichert und kann bewerten; Textseite, Textfeld und Aufgabe speichern nichts, und in einer Aufgabe kann das Plugin den Stand nicht selbst abgeben. Für eine Bewertung nur der Test, weil ein Element die Musterlösung für geschickte Lernende lesbar enthält. Herunterladen und Vollbild im Element rät sie nur, wenn die Lehrkraft es will, und nennt den Preis: die rote Codewarnung von moocp beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei.

### L8 Weitere Funktionen

Das Plugin ist so aufgebaut, dass weitere Funktionen neben den Logikaufgaben entstehen können, ohne diese zu berühren. Gemeinsames (MCP-Server, Verbindung zu moocp, JavaScript-Maschine, lokaler Webserver) gehört keiner Funktion.

## Nicht-funktionale Anforderungen

- **Plattform:** Windows; Linux und macOS, soweit Dart und moocp es ohne Mehraufwand tragen.
- **Keine Laufzeit-Voraussetzungen** beim Lehrer außer moocp und einem Browser: kein Node.js, kein Maxima.
- **Wartbarkeit:** Dart mit wenigen, stabilen Paketen. Fremder C-Code (QuickJS) liegt als Quelltext im Repository und wird nur bewusst von Hand aktualisiert.
- **Datenschutz:** Das Plugin liest keine personenbezogenen Daten, keine Abgaben, keine Versuche.
- **Lernende:** Editor und Elemente laden nichts nach (kein CDN, keine fremde Adresse) und laufen in den abgeschotteten Rahmen von moocp und STACK.
- **Sprache:** Deutsch.
