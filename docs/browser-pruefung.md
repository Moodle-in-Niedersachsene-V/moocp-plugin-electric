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
