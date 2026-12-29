# 0018 Gemeinsame Kern- und Editorteile

Status: gilt.

Die Stromlaufplanaufgabe braucht vieles, was die Logikaufgabe schon hat: die Sprache der Anforderungen, die Prüfsumme der Auswertung, die Hülle von `setzt_voraus`, und im Editor Rückgängig, Zoom, Auswahl, Menü, Dialog, Datei und Zwischenablage, Werkzeugleiste, Seiten, Debug-Informationen und die SVG-Ausgabe ohne Browser. Der Logikeditor und die Ergebnisse der Logikaufgabe dürfen sich dabei nicht ändern.

## Entscheidung

**Ein gemeinsamer Ordner.** Was beide Funktionen brauchen, liegt unter `web/gemeinsam/`, getrennt nach Kern (läuft im Browser und in QuickJS) und Editor. Zum Kern gehören die Sprache der Anforderungen, die Hilfen der Auswertung (Prüfsumme, Bereinigen des Texts, `punkte;z;text`, Hülle und Anrechnung von `setzt_voraus`), die allgemeine Suche über den Zustandsraum, die nur die Stromlaufplanaufgabe benutzt, der Kalender (`kalender.js`) und der Prüfer für `zeitablauf` (`zeitablauf.js`), der weder LOGO! noch Relais kennt ([ADR 0029](0029-zeitbausteine-und-zeitablauf.md)). Zum Editor gehören die Zeitbasis der Simulation und die Uhr mit Stellfenster ([ADR 0030](0030-eine-zeitbasis.md)), die Grundhilfen samt dem einen Zähler für Kennungen je Seite, DOM- und Druckknoten, Verlauf, Seiten, Debug-Informationen, Datei und Zwischenablage samt dem Ablauf beim Speichern, Öffnen und Einfügen (`dateiablauf.js`), Menü samt Knopf „Datei“ und seinen Tasten, Dialog, Ansicht samt Raster und Größe der Zeichenfläche, die Blattstile von Leiste, Fläche und Rückmeldespalte, Auswahl, Werkzeugleiste samt Zoom und Vollbild und das Holen aus der Leiste mit blasser Vorschau (`leistenzug.js`) sowie das Gerüst der Zeigeraktionen auf der Fläche mit Schieben, Auswahlrahmen und Verschieben der gewählten Teile (`zeigerzug.js`), die Bearbeitungstasten (`tasten.js`) und der Rahmen von „Lösung prüfen“ (`pruefrahmen.js`: Spalte, Zeile einer Anforderung, Sprung zur genannten, Klicks, Zeitgeber).

**Unverändert verschoben, unter den alten Namen erreichbar.** Code zieht wörtlich in die gemeinsame Datei; die Logikdateien beziehen ihn von dort und stellen ihn unter den bisherigen Namen weiter bereit, sodass kein Aufrufer der Logikaufgabe sich ändert. Wer Kern- oder Editorcode lädt, lädt die gemeinsamen Dateien zuerst. Ihre Reihenfolge steht an einer Stelle in Dart; die beiden Seiten des Erstellmodus nennen sie als Skript-Tags.

**Ausnahme: Verschieben mit dem Zeiger und Bearbeitungstasten.** Hier haben beide Editoren dasselbe Verhalten, und zwar das des Stromlaufplan-Editors, auch wo sich der Logikeditor dafür ändert: Ein Druck wird erst ab 4 Pixeln zum Ziehen (ebenso der Auswahlrahmen), Esc und ein verlorener Zeiger stellen die alte Lage wieder her, und „nicht erlaubt“ zeigt der Zeiger an gesperrten Teilen erst, wenn jemand sie zu ziehen versucht. Ob Teile sich überlappen dürfen, der Doppelklick und das Schieben in der Simulation bleiben je Editor. Ebenso die Tasten: Strg+A wählt alles, die Pfeiltasten verschieben die Auswahl um einen Rasterschritt (ein Rückgängig-Schritt je Tastendruck, Gesperrtes bleibt stehen), Enter öffnet die Eigenschaften des einen gewählten Teils, und während eines Ziehens wirkt nur Esc. Eigene Tasten (R dreht im Stromlaufplan) und den Satz zu abgelehntem Löschen gibt jeder Editor hinein.

**Bitgleiche Ergebnisse der Logikaufgabe.** Die vorhandenen Tests der Logikaufgabe beweisen es und werden dafür nicht geändert; nur die Ladeliste der Testhilfe für den Kern wächst um die neuen Dateinamen. Dazu gehören der Vergleich mit dem Maxima-Kern und der Test der Prüfsumme gegen die Abnahme in Maxima; ohne Maxima laufen sie nicht, und das wird gemeldet.

**Was je Funktion bleibt.** Leitungsführung, Modell, Figuren und das Lesen eines Stands bleiben je Editor; Leitungen, Modell und Symbole des Stromlaufplans entstehen neu ([ADR 0014](0014-leitungen-sind-geometrie.md)). Was ein Teil eines gemeinsamen Ablaufs je Editor anders macht (beim Holen aus der Leiste: Eintrag, gültige Stelle, Symbol, Raster), gibt der Editor hinein; der gemeinsame Teil verzweigt nicht nach Editor. Simulation, Suche und Einzelfehler der Logikaufgabe und ihr Maxima-Kern bleiben bei ihr. Auf der Dart-Seite liegen nur allgemeine Teile (JSON lesen, STACK-Text, -XML und Startvorlagen, Abnahme in Maxima, Element, Rahmen und Regeln für Elemente, Grundgerüst der Papierfassung, Ablegen von Frage und Element) im gemeinsamen Kern des Plugins; Bericht, Abnahme, Verhaltensvergleich und Anzeige bleiben je Funktion.

## Gründe

- Eine Prüfsumme und eine Sprache der Anforderungen: zwei Fassungen liefen auseinander, und die Prüfsumme muss die sein, die die Abnahme in Maxima nachrechnet.
- Ohne gemeinsame Dateien brächte jede Stromlaufplan-Frage rund 14 kB Code der Logikaufgabe mit, den sie nicht braucht, und die neue Funktion hinge am Ordner der alten.
- Das Verhalten des Logikeditors bleibt, wie es ist (bis auf die genannte Ausnahme), weil jeder Schritt nur Code verschiebt und unter denselben lokalen Namen wieder einbindet.
- Zwei Arten, ein Teil zu verschieben, hielten das Gerüst auseinander und wären für Lernende, die beide Editoren benutzen (auch das LOGO!-Programm im Stromlaufplan), ein Unterschied ohne Grund.
- Die Leitungsführung der Logikaufgabe ist fest auf „rechts heraus, links hinein“ gebaut und passt nicht zu Leitungen, die gespeicherte Geometrie sind.
- Bericht und Abnahme sind klein; teilten sich beide Funktionen ihre Typen, wären zwei öffentliche Bibliotheken aneinander gebunden.

## Verworfen

- **Der Stromlaufplan lädt die Dateien der Logikaufgabe** für Sprache und Prüfsumme: unnötiger Code in jeder Frage und eine Abhängigkeit zwischen zwei Funktionen.
- **Den Code verdoppeln:** zwei Fassungen derselben Sprache und derselben Prüfsumme, die man getrennt pflegen und absichern müsste.
- **Leitungsführung und Modell teilen:** Die beiden Editoren verbinden auf grundverschiedene Weise; ein gemeinsames Modell trüge beide Arten in sich.
