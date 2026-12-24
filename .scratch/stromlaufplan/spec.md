# Stromlaufplanaufgabe

Status: ready-for-agent (Entscheidungen getroffen; Architektur und Tickets folgen)

## Anlass

Die Logikaufgabe deckt die speicherprogrammierte Steuerung ab. Für die verbindungsprogrammierte Steuerung (VPS) fehlt das Gegenstück: Lernende zeichnen einen Stromlaufplan mit Last- und Steuerkreis, beschriften ihn normgerecht, simulieren ihn und bekommen eine Rückmeldung. Die neue Funktion soll in Bedienung und Arbeitsweise der Logikaufgabe entsprechen, vom Erstellen im Editor über Musterlösung, automatische Rückmeldung, bewertete und unbewertete Einsatzorte bis zur Papierfassung.

## Entscheidungen (mit dem Entwickler getroffen)

### Name und Rahmen

1. **Name:** „Stromlaufplanaufgabe“. Ordner `lib/features/stromlaufplan/` und `web/stromlaufplan/`, Werkzeuge `elektro_stromlaufplan_…`, Skill `elektro-stromlaufplanaufgabe`, Kennung in der STACK-Frage `ELEKTRO_STROMLAUFPLANAUFGABE`.
2. **Derselbe Umfang wie die Logikaufgabe:** Erstellmodus im Browser mit den Seiten für Vorgabe (Ausgangsstellung), Musterlösung und Ausprobieren; die KI liest und ändert den offenen Editor; Prüfung der Aufgabe; STACK-Frage (bewertet, speichert im Versuch); Element für Textseite, Textfeld und Aufgabe (unbewertet, optional mit Rückmeldung); Papierfassung; öffentliche Dart-Bibliothek zum Lesen und Nachrechnen für andere Dart-Programme.
3. **moocp bleibt unberührt.** Die Funktion nutzt dieselben eingebauten Werkzeuge und Regeln wie die Logikaufgabe. Zeigt sich eine Lücke in der Plugin-Schnittstelle, wird angehalten und der Entwickler gefragt.

### Blatt und Bauteile

4. **Ein Blatt:** Last- und Steuerkreis liegen auf demselben Blatt und dürfen sich die Schienen teilen (ein L1 für beide).
5. **Schienen sind Bauteile:** L1, L2, L3, N und PE werden wie jedes Bauteil hineingezogen und verschoben. Welche es gibt und wo sie liegen (N darf oben liegen, PE darf fehlen), ergibt sich aus der Aufgabe; meist stehen sie in der Vorgabe.
6. **Bauteile der ersten Fassung** (die Bibliothek ist nach Sensoren und Aktoren erweiterbar, ohne Umbau):

   | Gruppe | Bauteile |
   |---|---|
   | Versorgung | L1, L2, L3, N, PE |
   | Schutz | Schmelzsicherung und Leitungsschutzschalter, je ein- und dreipolig; Motorschutzschalter (dreipolig, trennt im Lastkreis); Motorschutzrelais (dreipolig im Lastkreis, Hilfskontakte 95-96 und 97-98 für den Steuerkreis) |
   | Kontakte | Schließer und Öffner, einzeln; dreipoliger Hauptkontakt (Schließer); verzögerte Schließer und Öffner mit eigenem Symbol (anzug- und abfallverzögert) |
   | Betätigung von Hand | Taster (ohne Raste), Schalter (mit Raste), Not-Halt (Pilz mit Raste), je als Schließer und Öffner |
   | Sensoren | Grenztaster (Endlage), Näherungsschalter, je als Schließer und Öffner |
   | Spulen | Schützspule; Spule anzugverzögert (Kästchen mit Kreuz); Spule abfallverzögert (Kästchen ausgefüllt) |
   | Verbraucher | Leuchte (als Meldeleuchte P oder Beleuchtung E, dasselbe Symbol); Drehstrommotor mit drei Klemmen (Rechts- und Linkslauf); Drehstrommotor mit sechs Klemmen (Stern, Dreieck) |
   | Sonstiges | Freier Text |

7. **Ein Kennzeichen, ein Betriebsmittel:** Alles mit demselben Betriebsmittelkennzeichen gehört zusammen und schaltet gemeinsam: die Kontakte eines Schützes mit seiner Spule, mehrere Kontakte eines Tasters (Tasterverriegelung), der Hilfskontakt eines Motorschutzrelais mit seinen Hauptstrombahnen. Wirklinien zwischen getrennten Symbolen werden nicht gezeichnet; innerhalb eines dreipoligen Symbols gehören sie zum Symbol.
8. **Kein Kontaktspiegel** in der ersten Fassung.

### Beschriftung und Norm

9. **Norm:** DIN EN 81346-2, kein Umschalter auf alte Kennbuchstaben. Zählnummer beliebig, eine Anlagenziffer davor ist erlaubt (`Q1` und `1Q1`). Wo die Praxis zwei Buchstaben kennt, sind beide richtig.

   | Bauteil | Buchstabe |
   |---|---|
   | Schützspule und ihre Kontakte | Q, als Hilfsschütz auch K |
   | Zeitrelais | K |
   | Taster, Schalter, Not-Halt | S |
   | Grenztaster, Näherungsschalter | B |
   | Sicherung, Leitungsschutzschalter, Motorschutzrelais | F |
   | Motorschutzschalter | Q, auch F |
   | Meldeleuchte | P |
   | Beleuchtung | E |
   | Motor | M |

10. **Anschlussbezeichnungen nach Normregeln**, nie nach Vergleich mit der Musterlösung: Funktionsziffer 1-2 Öffner, 3-4 Schließer, 5-6 Öffner mit besonderer Funktion (verzögert, Überlast), 7-8 Schließer mit besonderer Funktion; bei Hilfskontakten davor die Ordnungsziffer, je Betriebsmittel eindeutig (13-14 und 23-24 sind beide richtig, zweimal 13-14 am selben Betriebsmittel ist ein Fehler). Spule A1/A2, Hauptstrombahnen 1-2, 3-4, 5-6, Motorschutzrelais 95-96 und 97-98.
11. **Strompfade:** Jeder senkrechte Zweig mit mindestens einem Bauteil ist ein Strompfad, von links nach rechts gezählt; ein dreipoliger Zweig zählt einmal, ein paralleler Zweig (Selbsthaltung) bekommt eine eigene Nummer. Kein festes Spaltenraster. Von Hand eingetragen wird die Nummer über dem Zweig; geprüft wird, dass jeder Zweig eine Nummer hat, keine doppelt vorkommt und die Folge von links nach rechts steigt.
12. **Stufen der Beschriftung, je Aufgabe und je Gruppe getrennt:** Betriebsmittelkennzeichen „automatisch“, „Auswahlliste“ oder „Freitext“; Anschlussbezeichnungen „automatisch“ oder „Freitext“; Strompfadnummern „automatisch“ oder „von Hand“. Die Auswahlliste der Kennzeichen enthält auch falsche Buchstaben. Ohne Angabe gilt Freitext für Kennzeichen und Anschlüsse und „automatisch“ für Strompfade. Die Symbole der Leiste zeigen nie Anschlussbezeichnungen.
13. **Beschriftung am Bauteil:** Jedes Bauteil hat sein Kennzeichen und zusätzlich einen freien Text („S1 Not-Halt“). Alle Beschriftungen lassen sich verschieben, damit sie nicht im Weg stehen. Dazu das freie Textbauteil für Hinweise („Rechtslauf“, „Schützverriegelung“); freier Text wird nie bewertet.
14. **Die Musterlösung ist normgerecht.** Im Erstellmodus beschriftet der Editor automatisch, die Lehrkraft korrigiert über die Auswahlliste der Kennzeichen und die Felder der Anschlüsse (aus 23-24 wird 33-34). Verstöße gegen die Formregeln werden gemeldet, bevor aus der Musterlösung eine Aufgabe entsteht.

### Zeichnen

15. **Leitungen:** von Anschluss zu Anschluss, zur Schiene oder auf eine vorhandene Leitung ziehen; der Editor führt rechtwinklig und setzt den Verbindungspunkt selbst. Ein eigenes Bauteil „Verbindungspunkt“ gibt es nicht.
16. **Vorgabe sperren:** Option je Aufgabe, standardmäßig aus. Gesperrte Teile der Vorgabe lassen sich nicht verschieben, löschen oder umbeschriften, aber anschließen. Die Option kommt in beide Editoren, also auch in die Logikaufgabe.
17. **Gemeinsame Editor-Teile:** Rückgängig, Zoom, Auswahl, Datei und Zwischenablage, Werkzeugleiste und die SVG-Ausgabe ohne Browser werden aus dem Logikeditor herausgelöst und von beiden Editoren benutzt. Das Verhalten des Logikeditors bleibt unverändert; seine Tests sichern das. Modell, Leitungen und Symbole des Stromlaufplans entstehen neu.

### Simulation und Bewertung

18. **Elektrische Simulation:** Ein Verbraucher ist aktiv, wenn von einer Phase über geschlossene Kontakte ein Pfad durch ihn nach N führt; Ströme und Spannungen werden nicht berechnet. Erkannt werden Kurzschluss (das Schutzorgan im Pfad löst aus), Verbraucher in Reihe (ziehen nicht an), fehlender Rückleiter. Der Motor läuft mit allen drei Phasen, die Drehrichtung folgt der Phasenfolge; der Motor mit sechs Klemmen kennt Stern, Dreieck und den Kurzschluss bei beiden Schützen zugleich. Motorschutzrelais, Motorschutzschalter und Sicherungen lassen sich in der Simulation per Klick auslösen.
19. **Zeit:** In der Simulation läuft die eingestellte Verzögerung sichtbar ab. In der Prüfung ist der Ablauf einer Verzögerung ein Ereignis wie ein Tastendruck; geprüft wird, was davor und danach gilt, nicht die Sekundenzahl. Der Mechanismus ist so allgemein, dass spätere Zeitbausteine der Logikaufgabe ihn nutzen können; diese Bausteine gehören nicht zu dieser Funktion. Der eingetragene Zeitwert kann als Formregel geprüft werden, wenn die Aufgabe einen Sollwert nennt.
20. **Zwei Arten von Kriterien:** (a) Verhaltensanforderungen wie bei der Logikaufgabe, über alle erreichbaren Zustände; dazu gehört die Sicherheit („löst F2 aus, fällt Q1 ab“, „Q1 und Q2 sind nie zugleich angezogen“, Aus-Taster als Öffner). (b) fünf Formregeln mit eigenen Punkten: Absicherung (jeder Stromkreis hat sein Schutzorgan), Betriebsmittelkennzeichen, Anschlussbezeichnungen, Strompfadnummern und Zeitrelais (verzögerte Kontakte an einem Zeitrelais, eingestellte Zeit gleich der Sollzeit der Aufgabe). Formregeln sind allgemeingültig und algorithmisch; sie vergleichen nie mit der Musterlösung und kennen keine Sonderfälle für eine Aufgabe. Das ist für diese Funktion eine bewusste Ergänzung zu „Punkte nur nach Verhalten“ ([ADR 0009](../../docs/adr/0009-punkte-nur-nach-verhalten.md)) und wird als eigener ADR festgehalten.
21. **Die Bewertung bleibt algorithmisch** und darf strenger sein als ein Mensch, nie großzügiger. Sie sagt Lernenden, ob sie auf dem richtigen Weg sind; Teilpunkte nach Augenmaß vergibt die Lehrkraft beim Nachbewerten eines Versuchs.
22. **Welche Kategorien zählen**, fragt die KI beim Erstellen im Gespräch ab, jede mit einer kurzen Erklärung in zwei Sätzen (Funktion, Sicherheit, Absicherung, Kennzeichen, Anschlüsse, Strompfade); Sicherheit ist vorausgewählt. Dasselbe gilt für die Stufen der Beschriftung (Entscheidung 12).

### LOGO! im Plan (nach dem Gleichstand mit der Logikaufgabe)

23. Eine LOGO! 230RCE (acht Eingänge oben, vier Relaisausgänge unten, Display als festes Bild) wird als Bauteil in den Plan gezogen und verdrahtet. Ein Knopf öffnet den Logikeditor für ihr Programm; „Fertig“ lädt das Programm in die LOGO! und führt zum Plan zurück. Ein Programm lässt sich auch aus einer Exportdatei laden. Plan und Programm werden zusammen simuliert. Die LOGO! kann, was der Logikeditor kann (keine Zeitbausteine).
24. **Geteilte Ansicht:** Plan und Programm sind gleichzeitig sichtbar, umschaltbar zwischen „Plan“, „Plan + Programm“ und „Programm“. In der Simulation treibt eine Uhr beide Teile; Signale leuchten im Plan und im Programm zugleich. Beim Bearbeiten des Programms bleibt der Plan daneben sichtbar; bearbeitet wird der Teil, der den Fokus hat. Die Ein- und Ausgänge im Programm zeigen, was im Plan an ihnen hängt („I1 S1 Start“). Das Display der LOGO! im Plan zeigt den Zustand der Ein- und Ausgänge, auch ohne geteilte Ansicht. Die Teilung muss im festen Rahmen einer STACK-Frage funktionieren (dort gibt es kein Vollbild): übereinander oder nebeneinander, Trennlinie verschiebbar, jeder Teil mit eigenem Zoom. Vorleistung dafür: Beide Editoren lassen sich mehrfach in eine Seite setzen, ohne gemeinsamen Zustand.
25. Ob und wie das gebaut wird, wird erst bewertet, wenn der Stromlaufplan-Editor den Stand der Logikaufgabe hat. Einzige Vorleistung: Ein Bauteil kann ein eigenes inneres Verhalten mitbringen.

### Proben

26. **Trocken, ohne Moodle:** Editor, Simulation und Bewertung werden über den lokalen Erstellmodus im Browser angesehen. **Mit Moodle** erst, wenn Frage und Element erzeugt werden, in dem Testkurs, den der Entwickler genannt hat, nur mit erfundenen Daten.

## Offen für die Architektur

- Schaltungsformat (Bauteile, Anschlüsse, Leitungen, Netze, Beschriftungen mit Lage) und Aufgabenformat, angelehnt an die Logikaufgabe.
- Simulationskern: Netzbildung, Bestimmen aktiver Verbraucher, Kurzschluss, Reihenschaltung, Drehrichtung, Stern und Dreieck; Einschwingen und Schwingen (Flatterschaltung).
- Prüfkern: was ein „Eingang“ des Zustandsraums ist (Betätigungen, Auslösungen, Zeitabläufe), Größe des Zustandsraums und Grenzen, Sprache der Anforderungen (was sie beobachten kann), Formregeln mit Punkten, Auswertung und Kennzeichen wie bei der Logikaufgabe ([ADR 0008](../../docs/adr/0008-bewertung-im-browser.md)).
- Was aus `web/logik/editor/editor.js` und den Kernen in gemeinsame Dateien wandert und wie der Logikeditor dabei unverändert bleibt.
- Ob es einen zweiten Kern in Maxima braucht (die Abnahme in der STACK-Frage prüft nur das Kennzeichen).
- Näherungsschalter: Darstellung und Anschlüsse.
- Schnitt der Bibliothek für andere Dart-Programme (Gegenstück zu `lib/logik.dart`).

## Reihenfolge

1. Datenmodell und Simulationskern, ohne Oberfläche getestet.
2. Gemeinsame Editor-Teile herauslösen; Stromlaufplan-Editor (zeichnen, beschriften, simulieren). Erste gemeinsame Ansicht mit dem Entwickler.
3. Prüfkern (Verhalten, Formregeln), Werkzeuge für Erstellen, Musterlösung und Ausprobieren. Zweite gemeinsame Ansicht.
4. STACK-Frage, Element, Papierfassung, Skill, „Vorgabe sperren“ in beiden Editoren. Vollständige Tests, Probe im Testkurs.
5. Bibliothek für andere Dart-Programme.
6. LOGO! im Plan: bewerten, dann gegebenenfalls bauen.

## Abnahme

- Alle Tests laufen (die mit Maxima, soweit Maxima vorhanden ist; sonst ausdrücklich melden), Analyzer sauber, Formatter angewandt.
- Die Tests der Logikaufgabe laufen unverändert; der Logikeditor verhält sich wie zuvor.
- Eine Stromlaufplanaufgabe lässt sich im Erstellmodus anlegen, mit Musterlösung prüfen, als STACK-Frage und als Element erzeugen und drucken.
- README, docs/requirements.md, docs/design.md, ADRs, GLOSSARY.md, CHANGELOG.md und der Skill beschreiben den neuen Stand.

## Comments
