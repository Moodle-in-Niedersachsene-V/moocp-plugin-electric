# Browser-Checkliste: Logikeditor

Für die Herauslösung gemeinsamer Editor-Teile (Architektur, Abschnitt 7.1, Schritte E0 bis E8). Nach jedem Schritt durchspielen, im Erstellmodus und in einem erzeugten Element. Das Verhalten muss vor und nach dem Schritt gleich sein; ein Unterschied ist ein Fehler des Schritts.

Stand: geschrieben, noch nicht ausgeführt. Ein Ausgangslauf (vor E1) steht aus; das Ergebnis je Teil unten in die Spalte „Lauf“ eintragen (Datum, Schritt, ok oder Abweichung).

## Öffnen

**Erstellmodus (echtes Plugin).**
1. moocp beenden, dann `powershell -ExecutionPolicy Bypass -File starte_debug_plugin.ps1` starten; im Dialog „Entwicklungs-Plugin anhängen“ zustimmen.
2. In moocp die KI bitten, den Editor zu öffnen (Werkzeug `elektro_logik_editor`, am besten mit der Aufgabe aus `test/logik/beispiele/muehle-band`). Es öffnet sich `erstellen.html` im Browser, die Adresse hat die Form `http://127.0.0.1:<Port>/<Schlüssel>/logik/editor/erstellen.html`. Erwartet: Seite „LOGO-Editor – Erstellmodus“ mit Editor, kein Fehlerband. Mit F12 prüfen, dass die Konsole keinen Fehler zeigt und `gemeinsam/editor/grund.js` mit Status 200 geladen wurde.

**Erzeugtes Element.**
3. Mit dem Werkzeug `elektro_logik_element` aus derselben Aufgabe eine Elementdatei (HTML) erzeugen lassen und in einem Moodle-Kurs (Testkurs) als Textfeld oder Textseite einbinden, oder die Datei lokal in einem Browser öffnen. Erwartet: der Editor erscheint im Schülermodus (Bausteinleiste, Fläche, Statuszeile), die Konsole bleibt ohne Fehler.
4. Alternativ für die Oberfläche ohne Plugin: `docs/images/quelle/bilder.ps1` einmal ausführen (erzeugt `build/bilder/daten.js`), dann `docs/images/quelle/szene.html?szene=simulation` im Browser öffnen (ein Webserver ist nicht nötig, `file:` genügt). Das ersetzt Schritt 3 nicht.

## Schritte

Jeder Schritt gilt für beide Öffnungsarten, sofern nichts anderes steht.

1. Baustein setzen. Aus der Bausteinleiste einen Eingang, einen Baustein (AND) und einen Ausgang auf die Fläche ziehen. Erwartet: die Bausteine liegen auf dem Raster, Eingang und Ausgang bekommen Nummern (I1, Q1), nichts überlappt.
2. Verdrahten. Vom Ausgangspin des Eingangs zum Eingangspin des Bausteins ziehen, ebenso vom Baustein zum Ausgang. Erwartet: Leitungen laufen rechtwinklig auf Rasterlinien; ein Leitungsende auf einen belegten Pin ziehen hängt es um; ins Leere ziehen löscht die Leitung.
3. Negieren. Doppelklick auf einen Eingangspin des Bausteins. Erwartet: Negationskreis erscheint, ein zweiter Doppelklick nimmt ihn weg. An I und Q gibt es keine Negation.
4. Rückgängig und Wiederholen. Strg+Z mehrfach, dann Strg+Y (oder Umschalt+Strg+Z) und die Knöpfe der Werkzeugleiste. Erwartet: jeder Schritt von 1 bis 3 wird einzeln zurückgenommen und wiederhergestellt; Knöpfe sind ausgegraut, wenn nichts mehr geht. Im Erstellmodus hat jede Seite (Ausgangsstellung, Musterlösung, Ausprobieren) ihren eigenen Verlauf.
5. Zoom. Mausrad, die Zoomknöpfe und „Einpassen“. Erwartet: zoomt auf den Mauszeiger, Grenzen etwa 40 % bis 300 %, „Einpassen“ zeigt die ganze Schaltung (höchstens 150 %); die Leitungen bleiben anklickbar. Fläche mit gedrückter Maustaste auf leerer Fläche verschieben.
6. Auswahl. Rahmen um mehrere Bausteine aufziehen, mit Umschalt oder Strg einzeln dazunehmen, verschieben, Entf. Erwartet: die ganze Auswahl bewegt sich, wird in einem Schritt gelöscht und mit Strg+Z zurückgeholt.
7. Menü mit der Maus. „Datei“ anklicken, außerhalb klicken. Erwartet: Menü öffnet und schließt; Einträge im Erstellmodus: Neu, Öffnen …, Beispiel öffnen, Speichern, „Fertig – an die KI geben“; im Element: Öffnen …, Speichern, „In Zwischenablage kopieren“, „Aus Zwischenablage laden“ (soweit freigeschaltet).
8. Menü mit der Tastatur. Mit Tab zum Menüknopf, Enter oder Pfeil nach unten öffnet, Pfeiltasten wählen, Enter löst aus, Esc schließt und gibt den Fokus zurück. Erwartet: sichtbarer Fokus, kein Verlust des Fokus nach dem Schließen.
9. Kontextmenü. Rechtsklick auf einen Baustein, auf eine Leitung und auf leere Fläche (nur Erstellmodus und Bearbeitungsmodus). Erwartet: passende Einträge; Esc schließt.
10. Dialog. Doppelklick auf einen Eingang (Erstellmodus: Nummer, Name, Beschreibung, Schaltverhalten) und „Neu“ bei ungespeicherter Änderung. Erwartet: Dialog liegt über dem Editor, Tab bleibt im Dialog, Esc bricht ab, Enter bestätigt; die Änderung lässt sich mit Strg+Z zurücknehmen.
11. Datei speichern und öffnen. „Speichern“, die Datei im Download-Ordner prüfen (Name aus dem Titel, etwa `muehle-mit-band.entwurf.json`, bei Lösungen mit Endung nach `dateiname`), danach „Öffnen …“ mit dieser Datei. Erwartet: derselbe Stand erscheint wieder; eine fremde oder kaputte Datei zeigt eine Meldung im Editor, keinen Absturz.
12. Zwischenablage. „In Zwischenablage kopieren“, die Fläche leeren (Auswahl, Entf.), „Aus Zwischenablage laden“ und den Text einfügen. Erwartet: die Schaltung kommt zurück. Ist das Kopieren gesperrt (Moodle-Richtlinie), erscheint der Hinweis mit dem Text zum Markieren statt eines Fehlers.
13. Simulation. „Simulation“ einschalten, Eingänge (Taster halten, Schalter umlegen) bedienen. Erwartet: Ausgänge leuchten entsprechend der Schaltung, Leitungen zeigen den Pegel, der Verlauf der Zeitdiagramme (falls vorhanden) läuft mit; beim Beenden stehen Schalter wieder wie vorher.
14. Lösung prüfen. Mit der Aufgabe `muehle-band` die Lösung „gefaehrlich_notaus_fehlt“ (`test/logik/beispiele/muehle-band/loesungen/`) laden, „Lösung prüfen“. Erwartet: Rückmeldung nennt die verletzte Anforderung mit Gegenbeispiel (Bild `docs/images/editor-pruefen.png`); mit `richtig_selbsthaltung` volle Punktzahl. Das Gegenbeispiel lässt sich in der Simulation abspielen.
15. Seitenwechsel (nur Erstellmodus). Zwischen „Ausgangsstellung“, „Musterlösung“ und „Ausprobieren“ wechseln. Erwartet: jede Seite behält ihre Schaltung, ihren Verlauf und Zoom; die KI-Änderungen (blau umrahmt) erscheinen auf der richtigen Seite; „Ausprobieren“ gehört nicht zur Aufgabe.
16. Fertig (nur Erstellmodus). Menü „Datei“, „Fertig – an die KI geben“ (Strg+S). Erwartet: Bestätigung, danach lässt sich der Stand von der KI abholen (`elektro_logik_editor_lesen`); „Abbrechen“ beendet den Editor, ohne dass die KI etwas bekommt.
17. Debug-Informationen. Die Statuszeile fünfmal anklicken (Element) beziehungsweise im Erstellmodus den Knopf in der Statuszeile. Erwartet: Knopf „Debug-Informationen kopieren“ erscheint; der kopierte Text enthält keinen Schlüssel des Plugins.
18. Zwei Editoren auf einer Seite (ab E7). Eine Entwicklungsseite mit zwei Editoren öffnen. Erwartet: beide arbeiten unabhängig; Tastenkürzel gelten nur im Editor mit Fokus; es erscheinen keine doppelten Ids (`document.querySelectorAll('[id]')` auf Doppelte prüfen).
19. Kennungen (E0). In der Konsole für einen Editor `[...document.querySelectorAll('[id^=le-]')].map(e => e.id)` ausführen. Erwartet: Ids der Form `le-raster-1`, `le-menue-1` und so weiter, bei einem Editor je Seite nur mit der Nummer 1.

## Lauf

| Datum | Stand (Schritt, Commit) | Öffnung | Schritte ohne Abweichung | Abweichungen |
|---|---|---|---|---|
| noch nicht ausgeführt | | | | |

## Durchlauf nach E5

Stand: Menü und Fenster als `EditorTeile.Menue` und `EditorTeile.Dialog` (`menue.js`, `dialog.js`). Geprüft in `docs/images/quelle/szene.html` (Szene `erstellen`, Browser-Fläche von Claude, Maus und Tastatur über die Werkzeuge der Fläche); das echte Plugin und ein Moodle-Element wurden nicht geöffnet. Die Konsole zeigte in allen vier Szenen keine Meldung (die Fläche protokolliert nur, was nach dem Laden geschieht; Fehler beim Laden der Skripte hätten die Szene aber nicht aufgebaut).

- Schritt 7, Menü mit der Maus (Szene `erstellen`): geprüft und in Ordnung. „Datei“ öffnet das Menü mit Neu, Öffnen …, „Fertig – an die KI geben“; der Knopf steht auf `aria-expanded`, das Menü hat die Id `le-menue-1`, der erste Eintrag hat den Fokus; ein Klick außerhalb schließt es. Die Einträge des Elements (Zwischenablage) sind nicht geprüft, weil die Szene `erstellen` sie nicht zeigt.
- Schritt 8, Menü mit der Tastatur: geprüft und in Ordnung. Pfeil nach unten auf dem Knopf öffnet das Menü, Pfeil nach unten wandert durch die Einträge, Esc schließt und der Fokus liegt wieder auf „Datei“ (`aria-expanded` false). Home, End, Tab, Untermenü: nicht geprüft, weil die Menüs dieser Szene kein Untermenü haben und die Tasten nicht einzeln gespielt wurden.
- Schritt 9, Kontextmenü: Rechtsklick auf einen Eingang zeigt Eigenschaften, Hilfe, Löschen, Esc schließt; „Löschen“ entfernt den Baustein. Geprüft und in Ordnung. Rechtsklick auf eine Leitung und auf leere Fläche: nicht geprüft, weil die Szene keine Leitung enthält.
- Schritt 10, Dialog: Doppelklick auf einen Eingang öffnet „Eigenschaften – Eingang“ über dem Editor; Namen ändern und Enter übernimmt (die Beschriftung zeigt den neuen Namen) und gibt den Fokus an die Wurzel zurück; „Abbrechen“ und Esc schließen ohne Änderung. Die Fragefenster „Ungespeicherte Änderungen“ (Datei, Neu) erscheint, der Fokus liegt auf „Abbrechen“, Esc schließt es. Geprüft und in Ordnung. Tab im Dialog gefangen halten, Klick neben das Fenster, Hilfe-Fenster und Strg+Z auf die Namensänderung: nicht geprüft.
- Szenen `simulation`, `pruefen`, `ausprobieren`: laden, Editor ist aufgebaut, keine Konsolenmeldung. Weitere Schritte der Szenen nicht gespielt.
- Alle übrigen Schritte der Checkliste (1 bis 6, 11 bis 19): für E5 nicht geprüft, weil sie Menü und Fenster nicht berühren (Fenster für Kopieren, Einfügen und Speichern ausgenommen: nicht geprüft, weil in der Szene nicht erreichbar).

## Durchlauf nach E6

Stand: Ansicht, Auswahl, Leiste, Oberflächenteil der Ablage als `EditorTeile.Ansicht`, `Auswahl`, `leiste`, `AblageOberflaeche` und `ablage.dateiEintraegeLoesung`, dazu `teile.css`. Geprüft in `docs/images/quelle/szene.html` (Browser-Fläche von Claude); für die Lösungsmodi (Datei-Menü mit Speichern und Zwischenablage, Lesemodus) wurde in der Seite zusätzlich ein Editor mit `LogoEditor.starte` und freigeschalteten Optionen gestartet. Das echte Plugin und ein Moodle-Element wurden nicht geöffnet. Das Herunterladen wurde nicht ausgeführt: der Verweis mit `download` wurde durch einen Platzhalter ersetzt, der nur Name und Art der Adresse festhält.

Aussehen (Beweis statt Augenmaß): Von allen Elementen im Editor wurden vor und nach E6 die berechneten Stile (alle Eigenschaften) verglichen, in den Szenen `erstellen`, `simulation`, `pruefen`, `ausprobieren` sowie in `erstellen` mit offenem Datei-Menü, offenem Eigenschaften-Fenster, Fragefenster „Ungespeicherte Änderungen“, laufender Simulation und schmalem Rahmen (760 px, Symbolknöpfe). Ergebnis: 9 von 9 Zuständen ohne Unterschied (je 293 bis 437 Elemente). Ein Vergleich der Bildpunkte mit `docs/images/editor-*.png` wurde nicht gemacht, weil die Bilder von einer anderen Fensterbreite stammen können.

- Schritt 5, Zoom: geprüft und in Ordnung. „+“ 94 % → 118 %, „−“ zurück auf 94 %, Klick auf die Stufe setzt 100 %, Strg+Mausrad zoomt bis 300 % und bis 40 % (die Knöpfe „+“ und „−“ sind dort ausgegraut), Mausrad ohne Strg wird nicht abgefangen, „Einpassen“ ergibt 96 % und Ausschnitt links oben. Verschieben der Fläche mit gedrückter Maustaste im Lesemodus (dort ist es die Aufgabe der leeren Fläche): ok, Einpassen und Zoom im Lesemodus ok. Verschieben mit der Maus im Bearbeitungsmodus gibt es nicht: ein Ziehen auf leerer Fläche zieht dort den Auswahlrahmen auf (auch vor E6).
- Schritt 6, Auswahl: Rahmen um zwei Bausteine wählt zwei (Rahmen sichtbar, „Löschen“ wird bedienbar), Umschalt+Klick fügt einen dritten hinzu und nimmt ihn beim zweiten Klick wieder heraus, Entf löscht die zwei gewählten (16 auf 14 Kästen, „Rückgängig“ wird bedienbar, „Ungespeicherte Änderungen“ erscheint), Strg+Z holt sie zurück. Geprüft und in Ordnung. Abweichung zur Beschreibung der Checkliste, die es schon vor E6 gab: Strg+Klick nimmt nicht dazu, er wählt den Baustein allein (der Code kennt nur die Umschalt-Taste); die Checkliste sagt „mit Umschalt oder Strg“.
- Werkzeugleiste und Sperrzustände: Rückgängig, Wiederholen und Löschen sind am Anfang ausgegraut und werden nach Auswahl, Löschen und Strg+Z richtig frei und wieder gesperrt; geprüft und in Ordnung. Knopf „Vollbild“: nicht geprüft, weil er in dieser Szene nicht angeboten wird (sein Code ist nicht verschoben).
- Statuszeile: der Standardtext je Modus (Bearbeiten, Lesemodus, Simulation) erscheint; Hinweis („wird heruntergeladen“, „In die Zwischenablage kopiert“, „Der Stand aus der Zwischenablage ist geladen“) mit der Hinweisfarbe, der Fehler der Inhaltsrichtlinie („Speichern ist in diesem Browser hier nicht möglich …“, ausgelöst durch ein künstliches Ereignis) mit der Fehlerfarbe. Geprüft und in Ordnung.
- Seitenwechsel (Erstellmodus): Ausgangsstellung, Musterlösung (anderes Band, anderer Rahmen, eigener Zoom 89 %), Ausprobieren und zurück; jede Seite behält ihre Schaltung. Geprüft und in Ordnung. Band der Musterlösung im Schülermodus und Meldungsband des Erstellmodus: nicht geprüft, weil in den Szenen nicht erreichbar; das Band im Lesemodus („Abgegeben – nur Ansicht und Simulation“) erscheint.
- Datei und Zwischenablage (Lösungsmodus): Menü zeigt Öffnen …, Speichern, In Zwischenablage kopieren, Aus Zwischenablage laden; Speichern meldet den Dateinamen; Kopieren meldet Erfolg, ohne Schnittstelle erscheint das Fenster mit dem markierten Text, und ein Kopierereignis schließt es mit der Erfolgsmeldung; „Aus Zwischenablage laden“ öffnet das Fenster mit Fokus im Feld, ein ungültiger Text zeigt die Fehlermeldung im Fenster, ein gültiger lädt, schließt das Fenster und meldet es. Geprüft und in Ordnung. „Öffnen …“ (Dateiauswahl des Betriebssystems) und das echte Herunterladen: nicht geprüft, weil ihr Ergebnis außerhalb der Seite liegt. Datei-Menü im Erstellmodus (Neu, Öffnen, Speichern, Fertig): Menü und „Neu“ mit Frage geprüft, Speichern und Öffnen nicht.
- Simulation: Start im Erstellmodus (Schalter rot, Statuszeile wechselt, „Zurücksetzen“ erscheint). Taster halten und Wiedergabeband: nicht geprüft.
- Konsole: keine Meldung in den vier Szenen und während der Schritte.
- Nicht geprüft: Schritte 1 bis 4 (Setzen, Verdrahten, Negieren, Verlauf per Knopf) außer Löschen und Strg+Z, 14 (Lösung prüfen), 16 (Fertig), 17 (Debug-Knopf), erzeugtes Element in Moodle und das echte Plugin.
