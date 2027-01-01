# Changelog

Eine Überschrift je nennenswerter Änderung, nach Versionen gruppiert. Details stehen in der Git-Historie.

## 0.12.3

- Neu: Das Plugin gibt es jetzt auch als Paket für Linux (x64) und macOS (Apple Silicon); unter macOS ist es bisher nur automatisch geprüft, nicht auf einem Mac erprobt
- Releases entstehen automatisch: Ein Versionstag baut, prüft und veröffentlicht die Pakete für alle drei Systeme ([ADR 0023](docs/adr/0023-auslieferung-als-paket.md))

## 0.12.2

- Neu: `elektro_ausprobieren` öffnet beide Editoren in der Ansicht der Lernenden ohne Moodle, mit bewerteten Beispielaufgaben, einer eigenen Aufgabe oder einer gespeicherten Lösung; `elektro_ausprobieren_lesen` zeigt der KI, was offen ist ([ADR 0033](docs/adr/0033-ausprobieren-ohne-moodle.md))
- Behoben: Im Erstellmodus zeigt die Seite nach F5 oder einem Absturz wieder den letzten Stand der Lehrkraft, und die KI liest auch bei zwei Tabs, was die zuletzt benutzte Seite zeigt
- Behoben: Ändert sich an einer Frage nichts, was zur Bewertung gehört (etwa nur der Titel oder die Freigabe der Musterlösung), nimmt die neue Version alte Auswertungen an; alte Versuche sollten beim Neubewerten ihre Punkte behalten (in Moodle noch nicht erprobt)
- Ein in Moodle geänderter Abzug bleibt beim Ändern einer Frage erhalten
- Behoben: Ändert die KI den offenen Logik- oder Stromlaufplaneditor, geht die Entscheidung zum Anlaufschutz nicht mehr verloren
- Beim Aktualisieren bleibt eine Frage unverändert, deren Editor eine andere Aufgabe enthält als ihre Fragenvariablen; die KI klärt sie mit der Lehrkraft
- Bei allen anderen Änderungen sagt die KI vor dem Einspielen, dass alte Versuche beim Neubewerten 0 Punkte bekämen, und was zu tun ist
- Behoben: Eine Kategorie mit einer Logik- und einer Stromlaufplanaufgabe lässt sich mit den Werkzeugen beider Aufgabenarten lesen und ändern
- Skills: Angaben zum Aufgabentext in der Papierfassung und zur Anforderungsart `zeitablauf` berichtigt

## 0.12.0

- Engine 2: Der Code von Testfragen ist verpackt, damit ihn das Speichern im Frageformular von Moodle nicht beschädigt; die Fragen sind weniger als halb so groß ([ADR 0032](docs/adr/0032-code-der-frage-verpackt.md))
- Neu: `elektro_engine_pruefen` und `elektro_engine_aktualisieren` erkennen Fragen, deren Editor oder Musterlösung durch das Speichern im Frageformular beschädigt ist, und reparieren sie
- Behoben: Im Druck steht keine Überschrift der Papierfassung mehr allein am Seitenende
- Behoben: Der Aufgabentext eines Elements steht im Druck nur noch einmal, über dem Editor
- Behoben: Beim Aktualisieren zählt eine Frage als aktualisiert, wenn nur ein Schutzdienst vor Moodle das Speichern zur Probe angehalten hat; der Bericht nennt, was ungeprüft ist
- Skills: Ob eine Testfrage „Lösung prüfen“ anbietet, wird ausdrücklich mit der Lehrkraft geklärt
- Skills: Bewertungstyp „Kein“ und der Stand der Erprobung in Moodle berichtigt

## 0.11.0

- Logikaufgaben: Aus einer Aufgabe mit Mängeln erzeugt das Plugin keine Frage und kein Element mehr; ein Element darf weiter ohne Musterlösung oder ohne Anforderungen sein, was es enthält, wird geprüft
- Behoben: Eigene Blöcke der Lehrkraft über dem Editor bleiben beim Neuerzeugen einer Frage erhalten; was sich nicht übernehmen lässt, wird genannt
- Stromlaufplan: Den Not-Halt gibt es nur noch als Öffner; vorhandene Pläne mit Not-Halt-Schließer bleiben wie bisher

## 0.10.2

- Jede erzeugte Aufgabe trägt die Nummer ihrer Engine; mit dieser Version beginnt Engine 1 ([ADR 0031](docs/adr/0031-engine-nummer-und-austausch.md))
- Neu: Zwei Werkzeuge prüfen und aktualisieren die Engine vorhandener Aufgaben in einem Kurs, einer Aktivität oder einer Fragensammlung (`elektro_engine_pruefen`, `elektro_engine_aktualisieren`)
- Lösungen aus Aufgaben ohne Engine-Nummer öffnen sich weiter
- Behoben: Den Text und die Druckfassung einer Seite, die moocp gelesen hat, findet das Plugin jetzt

## 0.10.0

- Zeitfunktionen der LOGO! (sieben Zeitbausteine) in Logikaufgabe und Programm der LOGO!, mit Bewertung der Zeit (`immer` und die Anforderungsart `zeitablauf`) und Hinweisen auf unbemerkte Zeiten in der Aufgabenprüfung ([ADR 0029](docs/adr/0029-zeitbausteine-und-zeitablauf.md))
- Uhr in der Simulation, die man stellen kann, und eine Zeitbasis für Zeitrelais und Zeitbausteine ([ADR 0030](docs/adr/0030-eine-zeitbasis.md))
- Behoben: Eine Betätigung kurz vor dem Ablauf eines Zeitrelais konnte sein Schalten in der Simulation verschlucken
- Hilfe zu den Bausteinen der LOGO! in einfacher Sprache, mit beschriftetem Bild und Zeitdiagrammen, auch in der Leiste, in der Simulation und in den Eigenschaften
- Taster und Schalter haben im Logikeditor dieselben Zeichen wie im Stromlaufplan

## 0.9.4

- Skills: Vor einer neuen Logik- oder Stromlaufplanaufgabe führt die KI die Lehrkraft von selbst durch alles, was noch offen ist, ein Thema je Nachricht mit Möglichkeiten, Folgen und Empfehlung, und baut erst nach ihrem Ja zur Zusammenfassung ([ADR 0028](docs/adr/0028-planungsgespraech-vor-dem-bauen.md))

## 0.9.2

- Abgeben aus dem Editor: an Moodle 5.1 mit dem Theme Boost durchgespielt; Skills und Handbuch beschreiben die „Großansicht“, die der Abgabebaustein von moocp über dem Editor anbietet

## 0.9.0

- Logikaufgaben: Neue Tasten im Editor: Strg+A wählt alles, die Pfeiltasten verschieben die Auswahl, Enter öffnet die Eigenschaften
- Logikaufgaben: Ein Teil bewegt sich erst, wenn man ihn ein Stück zieht; Esc bricht das Verschieben ab, und „nicht erlaubt“ zeigt der Zeiger an gesperrten Teilen erst beim Ziehen
- Neu: Stromlaufplanaufgaben: Lernende zeichnen, beschriften und simulieren den Stromlaufplan einer Schützsteuerung, auch mit einer LOGO!, ihrem Programm und der Zuordnungsliste, und bekommen Punkte nach Verhalten und acht Formregeln; mit Skill `elektro-stromlaufplanaufgabe`, Editor mit Vorgabe, Musterlösung und Ausprobieren, sperrbarer Vorgabe, STACK-Frage, Element (in einer Aktivität Aufgabe mit „Abgeben“ aus dem Editor) und Papierfassung, dazu die Bibliothek `package:elektro/stromlaufplan.dart` zum Nachrechnen von Abgaben in anderen Dart-Programmen
- Neu: Logikaufgaben können die Ausgangsstellung sperren („Ausgangsstellung sperren“ im Editor): Lernende können ihre Teile nicht verschieben, löschen oder umbeschriften, aber anschließen; die Punkte ändern sich nie
- Neu: Logikaufgaben: In einer Aktivität Aufgabe geben Lernende ihren Stand mit „Abgeben“ direkt aus dem Editor ab und finden ihn beim nächsten Öffnen wieder; der Skill fragt dafür nach dem Zweck der Aufgabe und leitet die Einstellungen ab ([ADR 0026](docs/adr/0026-abgabe-ueber-den-abgabebaustein.md))
- Neu: Logikaufgaben als Element: Lernende können ihren Stand als Datei speichern und den Editor im Vollbild öffnen, wenn Sie es freischalten.
- Neu: Bibliothek `package:elektro/logik.dart`, mit der andere Dart-Programme aus einer Frage des Plugins und einer Antwort die Tatsachen der Bewertung rechnen, die Abnahme der Auswertung nachprüfen, eine Schaltung als kurzen Text (Netzliste) lesen und zwei Schaltungen im Aufbau vergleichen ([ADR 0012](docs/adr/0012-bewertung-als-bibliothek.md))
- Logikaufgaben: Beim Holen eines Bausteins aus der Leiste zeigt eine blasse Vorschau, wo er landet
- STACK-Fragen und Elemente beider Aufgabenarten sind rund ein Zehntel kleiner
- STACK-Fragen und Elemente tragen den Code des Erstellmodus nicht mehr und sind dadurch nochmals kleiner
- Logikaufgaben: Die Statuszeile verspricht Lernenden keinen Doppelklick mehr, der Ein- und Ausgänge ändert
- Logikaufgaben: „Speichern“ fragt nach dem Dateinamen, und wo der Browser es erlaubt auch nach dem Ordner
- Logikaufgaben: Im Erstellmodus kopiert und lädt das Menü „Datei“ die Schaltung jeder Seite über die Zwischenablage
- Logikaufgaben: Ein in Moodle geänderter Text über dem Editor bleibt beim Ändern der Aufgabe erhalten; Absätze im Aufgabentext erscheinen in Frage, Seite und Druck.
- STACK-Frage: Ein Testfall mit langem Rückmeldetext macht den Import nicht mehr unmöglich: Sein Text wird für Moodle gekürzt, ein Testfall mit zu großer Schaltung fällt weg und wird in der Antwort von `elektro_logik_frage` genannt
- STACK-Frage: Der Import scheitert nicht mehr an Moodle-Instanzen, die die Auswertung von Zeichenketten in Fragenvariablen verbieten
- Merker M1–M7 und die Rückführungsregel wie bei LOGO!: Jede Schleife muss über einen Ausgang oder Merker laufen, sonst ist die Schaltung ungültig; Editor und Suche lassen keine solche Schleife mehr zu ([ADR 0010](docs/adr/0010-rueckfuehrung-nur-ueber-merker-oder-ausgang.md))
- Editor offen: Die KI beendet nach dem Öffnen ihre Antwort, statt auf „Fertig“ zu warten, und bleibt so für Nachrichten erreichbar; nach „Fertig – an die KI geben“ sagt die Seite, dass die Lehrkraft der KI im Chat Bescheid geben muss

- Ein nicht angeschlossener Eingang wirkt nicht mit, auch wenn er negiert ist (wie bei LOGO!): Die Negation an einem freien Pin zählt erst, wenn der Pin angeschlossen wird; ein fremder Eingang steht im Antwortformat jetzt als Quelle -(n+1)
- Editor: Knopf „Debug-Informationen kopieren“ legt den ganzen Stand des Werkzeugs als Text in die Zwischenablage; im Erstellmodus sichtbar, wo Schüler den Editor sehen erst nach fünfmal Statuszeile, dort ohne Musterlösung und Gegenproben
- Plugin-Schnittstelle 3 (moocp ab 0.16): Das Plugin endet mit moocp, und ein offener Editor endet, wenn sein Instanzprofil abgemeldet oder das Plugin dort ausgeschaltet wird
- Auslieferung als Paket `elektro_windows_x64_<Version>.moocp` mit Prüfsumme für „Plugin aus Datei installieren“ und die Update-Suche von moocp, ohne eigenen Installer ([ADR 0023](docs/adr/0023-auslieferung-als-paket.md))
- Bewertung nur nach Verhalten: Hat eine Lösung genau einen Fehler, nennt die Rückmeldung ihn unter „Nur ein Fehler“, ohne die Punkte zu ändern; `betrifft` entfällt ([ADR 0009](docs/adr/0009-punkte-nur-nach-verhalten.md))
- `elektro_logik_bewerten` bewertet mit `abgabe` auch Schaltungen von Lernenden
- Editor: „Lösung prüfen“ zeigt die Punkte sofort und bleibt bei großen Aufgaben bedienbar; der Kasten „Nur ein Fehler“ kommt nach
- Eine Anforderung ohne Text wird mit ihrer Id genannt statt als „undefined“
- Skill: Nach dem Prüfen legt die KI das Schema als Tabelle in Worten vor, sagt, was unfertige Lösungen bekommen, und fragt einmal nach Gewichtung und Ausprobieren ([ADR 0011](docs/adr/0011-bewertung-ausprobieren-statt-beurteilen.md))
- Erstellmodus: Seite „Ausprobieren“, auf der die Lehrkraft eine beliebige Lösung baut und mit „Lösung prüfen“ die Rückmeldung der Schüler sieht; sie gehört nicht zur Aufgabe
- `elektro_logik_pruefen` prüft das Schema an unfertigen Lösungen: Punkte für die leere Schaltung sind eine Meldung, die Punkte der Teillösungen (Musterlösung ohne je einen Ausgang, aus `logo-teil.js`, das nur das Plugin lädt) stehen als Tatsachen in der Antwort
- Gegenproben mit Soll-Punkten (`punkte`): `elektro_logik_pruefen` meldet jede Gegenprobe, die andere Punkte bekommt, und sagt, wie es weitergeht; in der STACK-Frage sind es die Punkte des Testfalls
- Bewertung: Eine „immer“-Anforderung `A -> B` zählt nur, wenn `A` in der Schaltung eintreten kann, sonst „nicht angerechnet“ (beide Kerne)
- Antworten und Fehlermeldungen an die KI nennen Pfade nur relativ zum Arbeitsordner, also ohne den Windows-Benutzernamen
- Editor: Ein- und Ausgänge bekommen wie in LOGO!Soft Comfort die kleinste freie Nummer, Lernende stellen Nummer, Name, Beschreibung und Schaltverhalten in den Eigenschaften ein und dürfen Teile legen, die die Aufgabe nicht hat
- Erstellmodus: Schalter für Lernende gruppiert unter „Für Schüler freigeben“, benannt wie die Knöpfe der Schüler, mit Erklärung hinter „?“
- Skill: Die Häkchen der Lehrkraft im Editor gelten; die KI setzt die Anzeige-Schalter danach nicht mehr aus dem Gespräch neu
- Skill: Fragt nach dem Zweck statt nach der Technik und stellt Aufgabe (ohne Abgabe und Bewertung) und Übungstest (unbegrenzte Versuche, Ergebnisse jederzeit abrufbar) selbst ein; der Editor öffnet ohne Häkchen, auf Textseite, Textfeld und Aufgabe nur mit „Lösung prüfen“; kurzer Weg, um nur die Häkchen zu ändern
- Editor: Ausgänge stehen bei automatischer Anordnung mit Abstand rechts, auch in einer Ausgangsstellung ohne Bausteine, damit Platz für die Lösung bleibt
- Skill: Spricht fachliche Fehler in den Vorgaben der Lehrkraft an (etwa Kennzeichnung abweichend von EN IEC 81346-2:2019), statt sie still zu übernehmen; korrigiert, wenn sie keine Absicht waren
- Papierfassung für den Druck: Element und STACK-Frage tragen Bausteine, Ein- und Ausgänge, Ausgangsstellung und Platz zum Zeichnen als SVG und Tabelle, die nur im Druck erscheinen; der Editor fällt aus dem Druck
- Logikaufgabe ändern: Verhalten der alten und neuen Musterlösung vergleichen (kürzeste Folge mit abweichenden Ausgängen)
- Logikaufgabe ändern: Das Plugin öffnet den Editor aus der gelesenen Datei, ordnet die Änderung selbst ein (nur Form, Schaltung, Ein- und Ausgänge) und erzeugt die neue Fassung ohne JSON durch die KI
- Dart-Projekt angelegt
- QuickJS eingebunden (JsEngine)
- Plugin-Gerüst: `plugin.json`, MCP-Server für moocp, Werkzeug `elektro_info`, Skripte zum Bauen und Entwickeln
- Baukasten für Logikaufgaben übernommen (Prüfkerne, Editor, Beispiele, Vergleichsdaten)
- Prüfkern über QuickJS: Aufgaben prüfen und Lösungen bewerten, Bericht mit Gegenbeispielen
- Logikaufgabe und Antwort nach Maxima übersetzen (ohne Maxima-Prozess), dazu Testhilfe zum Aufruf von Maxima
- Lokaler Webserver und Editor im Browser: Entwurf vom Plugin holen, „Fertig – an die KI geben“ oder „Abbrechen“ zurücksenden
- Kerntests: JS-Kern gegen Maxima-Kern bitgleich, Orakeltests mit Zufallsschaltungen (Tag `maxima`, ohne Maxima übersprungen)
- STACK-Frage erzeugen und die Logikaufgabe aus ihr zurücklesen; der Fragetext enthält nur, was die Anzeige-Schalter freigeben
- STACK-Frage zeigt eine Meldung, wenn der Editor nicht startet (etwa nach einem STACK-Update); der Skill kennt den Reparaturweg
- Element erzeugen (Editor im Schülermodus mit der Logikaufgabe als JSON-Block, `<iframe>`-Ausschnitt) und die Logikaufgabe aus der von moocp gelesenen Datei zurückgewinnen; Prüfregeln von moocp für Elemente als Test
- Werkzeuge der Logikaufgaben: `elektro_logik_editor`, `_pruefen`, `_bewerten`, `_frage`, `_element`, `_lesen` (Logikaufgabe als JSON, Dateien nur im Arbeitsordner von moocp)
- Editor: Werkzeugleiste mit Menü „Datei“, neuer Anzeige-Schalter `zwischenablage` (kopieren und laden mit Rückfallwegen)
- Editor bleibt offen, die KI liest und ändert ihn mit (`elektro_logik_editor_lesen`, `elektro_logik_editor_aendern`): Änderung als ein Rückgängig-Schritt je Seite, kurz hervorgehoben, auf veraltetem Stand abgewiesen
- Skill `elektro-logikaufgabe`: Beratung zu Einsatzort und Schaltern, Entscheidungen der Lehrkraft, Ablauf zum Anlegen, Ändern und Bewerten
- Editor: Ein- und Ausgänge zeigen die Nummer im Kästchen und Name mit Bedeutung darüber (Schaltverhalten nur noch im Symbol); der Skill gibt Ein- und Ausgängen ein kurzes `text` und hält den Aufgabentext kurz
- README mit Benutzer- und Entwicklerhandbuch und Bildschirmfotos des Editors, Lizenzhinweise im Plugin; Reste des alten Baukastens entfernt
- Skill: Kennzeichnung nach EN IEC 81346-2:2019, Motorschutzrelais als Schalter, Beratung zur Stelle in Moodle in Moodle-Sprache
- Werkzeuge nennen Dateien relativ zum Arbeitsordner von moocp, ohne den Benutzerordner von Windows
- STACK-Frage: Der Editor bewertet im Browser und schreibt die Auswertung ins Antwortfeld, Maxima prüft nur den Hash; Nachbewerten durch die Lehrkraft in der Versuchsansicht (ADR 0008)
- Erstellmodus: Beim Öffnen erklärt ein Fenster in drei Sätzen die Bedienung (Seiten umschalten, erst die Musterlösung, Häkchen für Schüler)
