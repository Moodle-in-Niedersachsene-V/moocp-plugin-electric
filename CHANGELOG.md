# Changelog

Eine Überschrift je nennenswerter Änderung, nach Versionen gruppiert. Details stehen in der Git-Historie.

## Unveröffentlicht

- Skill: Punkte nach Verhalten, „Nur ein Fehler“ und Nachbewerten in einer Prüfung; die KI ordnet jede Abweichung im Modus „Bewertung prüfen“ ein (das Schema kann es ausdrücken oder nicht), ändert die Soll-Punkte nie und bewertet eine Schaltung aus einem Versuch mit `abgabe`; Fragen aus älteren Versionen werden neu erzeugt
- `elektro_logik_bewerten`: Mit dem Parameter `abgabe` bewertet das Werkzeug auch eine Schaltung von Lernenden mit Ein- und Ausgängen, die die Aufgabe nicht hat, wie die Testfrage; die Antwort nennt Punkte, Gegenbeispiele und den Einzelfehler
- Modus „Bewertung prüfen“: Bei jeder Lösung mit genau einem Fehler erklärt ein fester Text unter dem Urteil, dass die Punkte zeigen, was die Schaltung noch leistet; die Hilfe nennt den Grundsatz „Punkte für das, was die Schaltung tut“, und die KI bekommt den Einzelfehler zu jeder abweichenden Lösung mit
- Format: `betrifft` gehört nicht mehr zur Anforderung; alte Logikaufgaben mit `betrifft` werden ohne Fehler gelesen und ohne das Feld geschrieben, `elektro_logik_pruefen` gibt keinen Hinweis dazu mehr, und eine Änderung an Ein- oder Ausgängen nennt die betroffenen Anforderungen nur noch über den Namen im Ausdruck
- STACK-Frage: Die Auswertung heißt `punkte;z;text` ohne Vermerk „offen“; sie trägt zu jedem Zeitpunkt die endgültigen Punkte, eine Abgabe während der Suche nach dem Einzelfehler kostet nichts mehr, und die Hinweisleisten „Deine Lösung wird ausgewertet“ entfallen
- Bewertung: Punkte gibt es nur für das Verhalten der Schaltung; hat eine Lösung genau einen Fehler, nennt die Rückmeldung ihn unter „Nur ein Fehler“ (Korrektur, die zur vollen Punktzahl führt), ohne die Punkte zu ändern; `betrifft` und die Gutschrift über eine Korrektur entfallen im JS-Kern, im Editor und bei den Probelösungen ([ADR 0009](docs/adr/0009-punkte-nur-nach-verhalten.md))
- Maxima-Kern: rechnet nur noch die Bewertung nach Verhalten, bitgleich mit dem JS-Kern; Korrektursuche, Hinweis und `betrifft` entfallen
- Rückmeldung: Eine Anforderung ohne Text wird in Bericht und Rückmeldung mit ihrer Id genannt statt als „undefined“ oder leer
- Skill: Anlegen und Ändern öffnen nach dem Prüfen den Modus „Bewertung prüfen“ statt eine Tabelle der Anforderungen vorzulegen; die KI bespricht jede Abweichung, ändert das Schema erst nach dem Ja und ändert nie die Soll-Punkte der Lehrkraft
- Bewertung prüfen: Das neue Werkzeug `elektro_logik_bewertung_pruefen` öffnet im Editor den Modus „Bewertung prüfen“: Die Lehrkraft blättert durch Probelösungen und eigene Lösungen, sieht ihre Bewertung, urteilt („Punkte passen“ oder „Sollte N Punkte bekommen“) und gibt alle Urteile als Gegenproben mit Soll-Punkten an die KI; nach einer Änderung des Schemas bleibt ein Urteil nur, wenn die Punkte gleich sind und zum Soll passen
- Probelösungen stehen in einer eigenen Datei (`logo-probe.js`), die nur das Plugin und der neue Modus laden; STACK-Frage und Element werden kleiner. „Q2 Mühle ist nicht angeschlossen“ beschreibt eine Teillösung, deren Flipflop ein anderer Ausgang weiter nutzt
- Probelösungen: Das Plugin erzeugt aus der Musterlösung höchstens fünf Teillösungen und Einzelfehler mit Beschreibung, Punkten und Bewertungsbild (`probeloesungen` im JS-Kern und in `JsPruefkern`)
- Gegenproben mit Soll-Punkten (`punkte`): `elektro_logik_pruefen` meldet jede Gegenprobe, die andere Punkte bekommt; in der STACK-Frage sind es die Punkte des Testfalls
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
- Installer, README mit Benutzer- und Entwicklerhandbuch und Bildschirmfotos des Editors, Lizenzhinweise im Plugin; Reste des alten Baukastens entfernt
- Skill: Kennzeichnung nach EN IEC 81346-2:2019, Motorschutzrelais als Schalter, Beratung zur Stelle in Moodle in Moodle-Sprache
- Werkzeuge nennen Dateien relativ zum Arbeitsordner von moocp, ohne den Benutzerordner von Windows
- STACK-Frage: Der Editor bewertet im Browser und schreibt die Auswertung ins Antwortfeld, Maxima prüft nur den Hash; Nachbewerten durch die Lehrkraft in der Versuchsansicht (ADR 0008)
- Erstellmodus: Beim Öffnen erklärt ein Fenster in drei Sätzen die Bedienung (Seiten umschalten, erst die Musterlösung, Häkchen für Schüler)
