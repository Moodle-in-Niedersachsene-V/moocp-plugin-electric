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
- „Fertig“ im Editor gibt den Stand direkt an die KI zurück.
- Eine Logikaufgabe, die schon in Moodle steht, lässt sich auf demselben Weg wieder im Editor öffnen, ändern und neu einspielen.
- Die KI leitet die Anforderungen mit Punkten ab und legt sie der Lehrkraft in Worten vor. Die fachlichen Entscheidungen trifft die Lehrkraft (Abschnitt „Entscheidungen der Lehrkraft“ im Skill).

### L2 Logikaufgabe prüfen

- Vor dem Einspielen prüft das Plugin die Logikaufgabe: Eine leere Abgabe und die unveränderte Ausgangsstellung bekommen 0 Punkte, die Musterlösung die volle Punktzahl, jede Gegenprobe genau ihr erwartetes Ergebnis, jeder Ausgang hat eine Anlauf-Regel oder ausdrücklich keine.
- Eine Lösung lässt sich bewerten, mit Bericht und kürzestem Gegenbeispiel je verletzter Anforderung.
- Auf dem Rechner der Lehrkraft ist dafür weder Node.js noch Maxima nötig.

### L3 Einsatzorte

| Einsatzort | Bewertung | Gespeichert |
|---|---|---|
| Frage in der Aktivität Test (STACK) | auf dem Server (Maxima-Prüfkern) oder keine | ja, im Versuch |
| Textseite | keine, auf Wunsch Feedback im Browser | nein |
| Textfeld | keine, auf Wunsch Feedback im Browser | nein |
| Beschreibung der Aktivität Aufgabe | keine, auf Wunsch Feedback im Browser | nein; Lernende geben ihren Stand von Hand ab, wenn die Lehrkraft Export oder Zwischenablage freigibt |

- Ein Test kann bewertet sein oder nur der Übung dienen, etwa mit unbegrenzten Versuchen, „Jeder Versuch baut auf dem letzten auf“ und „Bester Versuch“.
- Weitere Textfelder (Abschnitt, Buchkapitel, Beschreibungen) sind nicht Teil der ersten Version.

### L4 Alles bleibt am Einsatzort

- Alles, was zu einer Logikaufgabe gehört (Ein- und Ausgänge, Ausgangsstellung, Musterlösung, Anforderungen, Gegenproben, Anzeige-Schalter), steckt dort, wo sie eingesetzt ist: in der STACK-Frage oder im Element der Textseite, des Textfelds oder der Aufgabe. Es gibt keine zweite Ablage, weder lokal noch in Moodle, und keine Verweise zwischen Einsatzorten.
- Aus jedem Einsatzort lässt sich die Logikaufgabe vollständig zurückgewinnen und bearbeiten.

### L5 Was Lernende sehen dürfen

- **Test:** Musterlösung und Anforderungen erreichen den Browser der Lernenden nur, wenn die Lehrkraft sie freigegeben hat (`anzeige.musterloesung`, `anzeige.feedback`), auch nicht versteckt im Quelltext. Die Musterlösung im allgemeinen Feedback zeigt Moodle nach den Überprüfungsoptionen des Tests.
- **Element:** Ein Element ist für Lernende lesbar, auch Teile ohne Knopf. Musterlösung und Anforderungen dürfen darin stehen. Die Lehrkraft wird darauf hingewiesen (L7).

### L6 Anzeige-Schalter

Je Logikaufgabe entscheidet die Lehrkraft einzeln, ohne Vorgabewert: Feedback („Lösung prüfen“), Musterlösung während der Bearbeitung, Export (Speichern als HTML-Datei und Öffnen), **Zwischenablage** (Stand als Text kopieren und laden; unabhängig vom Export).

### L7 Beratung

- Kommt im Gespräch Steuerungstechnik vor (SPS, LOGO!, Verknüpfungssteuerung, Selbsthaltung, Schütz, Not-Aus, Lernfeld …), bietet die KI Logikaufgaben von sich aus an, mit einem kurzen didaktischen Vorschlag. Die Lehrkraft muss die Funktion nicht kennen.
- Die KI berät zum Einsatzort: Ein Test speichert und kann bewerten; Textseite, Textfeld und Aufgabe speichern nichts, und in einer Aufgabe kann das Plugin den Stand nicht selbst abgeben. Für eine Bewertung nur der Test, weil ein Element die Musterlösung für geschickte Lernende lesbar enthält.

### L8 Weitere Funktionen

Das Plugin ist so aufgebaut, dass weitere Funktionen neben den Logikaufgaben entstehen können, ohne diese zu berühren. Gemeinsames (MCP-Server, Verbindung zu moocp, JavaScript-Maschine, lokaler Webserver) gehört keiner Funktion.

## Nicht-funktionale Anforderungen

- **Plattform:** Windows; Linux und macOS, soweit Dart und moocp es ohne Mehraufwand tragen.
- **Keine Laufzeit-Voraussetzungen** beim Lehrer außer moocp und einem Browser: kein Node.js, kein Maxima.
- **Wartbarkeit:** Dart mit wenigen, stabilen Paketen. Fremder C-Code (QuickJS) liegt als Quelltext im Repository und wird nur bewusst von Hand aktualisiert.
- **Datenschutz:** Das Plugin liest keine personenbezogenen Daten, keine Abgaben, keine Versuche.
- **Lernende:** Editor und Elemente laden nichts nach (kein CDN, keine fremde Adresse) und laufen in den abgeschotteten Rahmen von moocp und STACK.
- **Sprache:** Deutsch.
