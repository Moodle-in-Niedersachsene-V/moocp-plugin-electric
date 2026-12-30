# Prüfung im Browser

Was die automatischen Tests nicht abdecken: Kein Test startet den Logikeditor mit einem DOM, und das Zusammenspiel beider Editoren mit dem Browser (Fokus, Tastatur, Vollbild, Dateiauswahl) sieht nur ein Mensch. Nach Änderungen an den Editoren, vor allem an `web/gemeinsam/editor/`, die betroffenen Punkte durchgehen. Die Seiten dafür sind die [Entwicklerseiten](../README.md#entwicklerseiten); `element` bedeutet ein erzeugtes Element (`abgabe.html`).

Vollbild und Dateiauswahl brauchen eine echte Eingabe (Klick oder Taste von Hand); ein vom Skript ausgelöstes Ereignis lehnt der Browser ab.

## Für jeden Editor

- Zoom: „+“, „−“, der Prozentknopf (100 %) und „Einpassen“; die Anzeige folgt, an den Grenzen ist „+“ bzw. „−“ ausgegraut. Strg+Mausrad zoomt auf den Mauszeiger, das Mausrad allein scrollt.
- Vollbild (wo der Knopf erscheint): Knopf und Esc beenden es; Beschriftung, Symbol und Tooltip des Knopfs wechseln mit.
- Menü „Datei“: Klick öffnet, zweiter Klick schließt; Pfeil nach unten auf dem Knopf öffnet; Pfeiltasten wandern, Esc schließt und gibt den Fokus an den Knopf zurück; Klick daneben schließt.
- Strg+O und Strg+S, solange der Fokus im Editor ist (auch in einem Eingabefeld): tun dasselbe wie der Menüeintrag; der Browser öffnet nicht „Seite speichern“. Bei offenem Menü oder Fenster tun sie nichts.
- Esc schließt ein offenes Fenster (Eigenschaften, Einfügen, Frage) und den Fokus behält der Editor.
- Verschieben mit dem Zeiger: Ein Teil bewegt sich erst, wenn man es ein Stück zieht (4 Pixel); Esc während des Ziehens stellt die alte Lage her; ebenso zählt ein Auswahlrahmen erst ab 4 Pixeln. „Nicht erlaubt“ zeigt der Zeiger an gesperrten Teilen erst beim Ziehen. Im Lesemodus schiebt Ziehen die Ansicht.
- Bearbeitungstasten: Strg+Z, Strg+Umschalt+Z, Strg+Y, Strg+A, Entf und Rücktaste; Pfeiltasten verschieben die Auswahl (ein Rückgängig-Schritt je Tastendruck), Enter öffnet die Eigenschaften; Pfeiltasten und Enter auf einem Knopf tun, was der Knopf tut.
- „Lösung prüfen“: Die Spalte klappt ein und aus, ein Grund einer nicht angerechneten Zeile springt zur genannten und lässt sie aufleuchten, nach einer Änderung steht „Lösung geändert – neu prüfen“.

## Logikeditor allein (`szene.html`, `erstellen.html`)

- Lernende: Bausteine aus der Leiste holen, verbinden, löschen, Rückgängig und Wiederholen; Simulation starten, Taster drücken, beenden.
- Gesperrte Vorgabe: feste Teile lassen sich nicht verschieben, löschen oder umbeschriften, aber anschließen.
- Nur Ansicht: keine Bearbeitung, kein Kontextmenü, Schieben, Zoom und Simulation gehen.
- Erstellmodus: Seiten wechseln, Titel und Aufgabentext ändern, Schalter setzen, Entwurf speichern und öffnen.

## Stromlaufplan-Editor (`stromlaufplan-szene.html`)

- Bauteile holen, verdrahten, drehen, Eigenschaften (Enter und Doppelklick), Rückgängig; Simulation; „Lösung prüfen“ (`modus=loesen`); Lesemodus; Erstellmodus mit seinen Seiten.

## Stromlaufplan mit LOGO! (`stromlaufplan-szene.html?aufgabe=wendeschuetz-logo&loesung=muster`)

- Knopf „Programm“: der Logikeditor erscheint im Plan-Editor; dort gelten Zoom, Rückgängig, Esc und die übrigen Bearbeitungstasten für ihn allein, zurück führt „Fertig“ oder „Abbrechen“.
- Simulation: Die Programmanzeige zeigt die Zustände und lässt sich ein- und ausblenden.
- Zwei Editoren auf einer Seite (`zwei-editoren.html`, `plan-und-logik.html`): Menü, Vollbild und Tasten wirken nur im Editor mit dem Fokus; der Zähler der Hörer ist nach dem Abbauen wieder 0.

## Zeitfunktionen und Uhr

Mit dem Häkchen „Zeitfunktionen“ im Erstellmodus oder einer Aufgabe mit Zeitbausteinen (`web/beispiele/logik/treppenhaus.json`); für den Plan eine Aufgabe mit LOGO! und Zeitbausteinen.

- Häkchen: Die Gruppe „Zeitfunktionen“ erscheint in der Leiste; solange ein Zeitbaustein liegt, lässt sich das Häkchen nicht abschalten, und die Meldung nennt die Bausteine. Ein Entwurf mit Zeitbausteinen gibt sie beim Laden frei.
- Eigenschaften (Doppelklick, Enter, Kontextmenü): Zeiten mit jeder Einheit, Wochentage, Schaltzeiten mit „aktiv“, Daten; ein Fehler steht am Feld; „Abbrechen“ und Esc ändern nichts, Rückgängig nimmt „OK“ zurück; die Beschriftung unter dem Baustein folgt.
- Uhr: Sie läuft in der Simulation; „Uhr stellen“ (Enter bestätigt, Esc bricht ab, nur 2000 bis 2099) schaltet Schaltuhren sofort, laufende Verzögerungen behalten ihre Restzeit, „Zurücksetzen“ behält die gestellte Uhr. Ein Impuls kommt beim Erreichen und beim genauen Stellen, nicht beim Überspringen.
- Restzeiten: Sie zählen in Echtzeit herunter, auch nach einem Wechsel des Tabs oder nach Minuten im Hintergrund stimmt der Stand.
- Gegenbeispiel aus einem `zeitablauf` (Logikeditor, „Lösung prüfen“): Die Wiedergabe zeigt Zeitpunkte, Uhr und Zustände jedes Schritts; „Uhr stellen“ fehlt dabei.
- Stromlaufplan mit LOGO! und Zeitbausteinen: Die Uhr steht im Band der Simulation, Relaiszeiten und Zeitbausteine laufen zusammen; das Programm lässt sich während der Simulation ansehen; die Simulation im Programmeditor hat ihre eigene Uhr.

## Seite „Ausprobieren ohne Moodle“ (`elektro_ausprobieren`)

- Beispiel jeder Art wählen, bauen, simulieren, prüfen; „Musterlösung“ und „Vorgabe“, danach Strg+Z im Editor; Aufgabe wechseln und zurück: Das Gebaute steht noch da. Die LOGO! steht nur in Aufgaben mit LOGO! in der Leiste.
- „Lösung öffnen …“: Text einfügen und Datei wählen, auch während der Simulation; passend zur Aufgabe, fremd (öffnet ohne Aufgabe), beschädigt (Meldung, das Offene bleibt); Esc schließt das Feld.
- Die KI öffnet eine neue Seite: Die alte zeigt das Band und bleibt bedienbar.
- Mehrmals ändern, F5, ein anderes Beispiel wählen: Die KI liest das neue. Dasselbe mit zwei Tabs und mit zwei Fenstern nebeneinander: Es gilt das zuletzt benutzte.
- Erstellmodus beider Arten: ändern, dann F5, ebenso Absturz (`chrome://crash`) und Adresse neu laden: Der Stand ist wieder da und die Meldung sagt es; Strg+Z führt zum Anfang; „Neu“, „Abbrechen“ und Schließen fragen nach. Zweiter Tab mit derselben Adresse: beginnt mit diesem Stand, beide behalten danach ihre eigene Arbeit, auch über F5 und Absturz.
- Dasselbe in Edge und Chrome in dieser Reihenfolge: in A und B Verschiedenes ändern, B abstürzen lassen (`chrome://crash`), in A weiterarbeiten, B neu laden: B zeigt die Arbeit aus B. Auch mit „Tab duplizieren“.
- F5 oder Schließen fragt nach, sobald etwas gebaut ist, sonst nicht (auch nicht nach „Musterlösung“ oder „Lösung öffnen …“).
- Während ein Editor lädt, zurück zur Übersicht: kein leerer Platz darunter.
