# 08 Skill und README: Punkte nach Verhalten, Einzelfehler, Nachbewerten

Status: resolved
Blocked by: 04, 05, 06, 07

Abschnitt 7 der [Spec](../spec.md); dort steht je Datei, was sich ändert. Der Skill ist die Arbeitsanweisung der KI und bleibt deutsch. Schreib für eine KI, die den Skill zum ersten Mal liest und die alte Regel nie kannte: nur der neue Stand, kein „nicht mehr“, kein Rückblick.

## Auftrag

**`skills/elektro-logikaufgabe/references/anforderungen.md`**

- Der Abschnitt „Ein einzelner Fehler: Taster je Anforderung“ wird durch „Ein einzelner Fehler“ ersetzt. Inhalt: Punkte gibt es für das Verhalten der abgegebenen Schaltung; ein einzelner Fehler kann deshalb viele oder alle Punkte kosten (Beispiel: fehlende Negation am Rücksetz-Eingang, die Anlage läuft nie an). Erreicht die Lösung nach einer einzigen Änderung die volle Punktzahl, nennt die Rückmeldung die Stelle unter „Nur ein Fehler“. Die Punkte ändert das nicht. In einer Übung beheben Lernende den Fehler; in einer Prüfung sieht die Lehrkraft ihn beim Nachbewerten und trägt Teilpunkte selbst ein.
- Abschnitt „Punkte“: Der Satz zur Gesamtbegrenzung wird ersetzt durch: Es gibt weder Mindestpunkte noch einen festen Abzug je Fehler.
- Abschnitt „setzt_voraus“: der letzte Absatz (`betrifft` für Hilfsanforderungen) entfällt.
- `betrifft` kommt in der Datei nicht mehr vor.

**`skills/elektro-logikaufgabe/SKILL.md`**

- Entscheidung 6, Schritt 3 und Schritt 4 beim Anlegen, „Eine Lösung bewerten“: nach Abschnitt 7 der Spec. Die Einordnung der Abweichungen in Schritt 4 (das Schema kann es ausdrücken oder nicht) steht dort als zwei klar getrennte Fälle mit je einem Beispiel; als Beispiel für „kann es nicht“: „Bei ‚Eingang 1 von B001 ist falsch angeschlossen‘ wolltest du 20 statt 0 Punkte: Die Mühle läuft in dieser Schaltung nie an, deshalb erfüllt sie keine Anforderung.“
- „Eine Logikaufgabe ändern“ und „Wenn eine Logikaufgabe nicht mehr geht“: Eine Frage, die vor der Umstellung erzeugt wurde, bewertet nach der alten Regel, bis sie neu erzeugt wird. Ein Satz an passender Stelle: Meldet die Lehrkraft Punkte „trotz Fehler“ oder eine Rückmeldung „Zählt trotzdem“, ist das eine solche Frage; neu erzeugen wie in „Wenn eine Logikaufgabe nicht mehr geht“, Schritt 2.
- Beratung („Anbieten“, Tabelle „Wissen für die Beratung“): wo es passt, ein Satz, dass in einer Prüfung die Punkte nach Verhalten gelten und die Lehrkraft Lösungen mit einem einzelnen Fehler beim Nachbewerten sieht.

**`skills/elektro-logikaufgabe/references/einsatzort.md`**

- Einstellungen „Prüfung“: ein kurzer Absatz „Nachbewerten“: Versuch in Moodle öffnen, der Editor zeigt Punkte, die Anforderungen und gegebenenfalls „Nur ein Fehler“; Teilpunkte trägt die Lehrkraft mit „Bewertung überschreiben“ ein. Die KI liest dafür keine Versuche; gibt die Lehrkraft eine Schaltung ohne Namen selbst in den Chat, bewertet `elektro_logik_bewerten` sie mit `abgabe: true`.
- Wo die Datei offene Auswertungen, Warnleisten oder „bitte kurz warten“ nennt: entfernen.

**`README.md`**

- Benutzerhandbuch einmal ganz lesen: wie bewertet wird (nach Verhalten), was „Nur ein Fehler“ bedeutet, Nachbewerten in einer Prüfung. Die einzelnen Stellen haben die Tickets 02 bis 07 schon angepasst; hier geht es um den Zusammenhang und um Reste der alten Regel. Bildschirmfotos mit der alten Rückmeldung werden neu erzeugt (`docs/images/quelle/`); geht das nicht, steht es im Kommentar des Tickets.

**Tests**

- `test/skills_test.dart` bleibt grün (Kopf, Verweise, genannte Werkzeuge).

## Akzeptanz

- `rg -i "betrifft|zählt trotzdem|vermutete|Gesamtbegrenzung" skills/ README.md` findet nichts.
- Lies den Skill einmal als KI ohne Vorwissen von Anfang bis Ende: Zu jeder Abweichung aus dem Modus „Bewertung prüfen“ ist klar, was als Nächstes zu tun ist, und an keiner Stelle verspricht der Skill der Lehrkraft Punkte, die die Bewertung nicht gibt.
- `CHANGELOG.md`: eine Zeile. Formatter, Analyzer, Tests grün.

## Comments

Umgesetzt wie im Auftrag: `anforderungen.md` (Abschnitt „Ein einzelner Fehler“, Satz zu Mindestpunkten und Abzug, letzter Absatz von „setzt_voraus“ entfällt), `SKILL.md` (Beratung, Entscheidung 6, Schritt 3, Schritt 4 mit den zwei getrennten Fällen, Satz zu älteren Fragen unter „Eine Logikaufgabe ändern“, „Eine Lösung bewerten“ mit `Einzelfehler:` und `abgabe: true`), `einsatzort.md` (Nachbewerten unter „Prüfung“, `betrifft` und der Abschnitt zur offenen Auswertung entfallen), README (Leisten „bitte kurz warten“ entfernt, Erproben mit Einzelfehler und `abgabe`), CHANGELOG (eine Zeile).

- Der Satz zu älteren Fragen steht nur einmal, unter „Eine Logikaufgabe ändern“, mit Verweis auf „Wenn eine Logikaufgabe nicht mehr geht“, Schritt 2. Der `rg` der Akzeptanz findet deshalb genau diese Zeile (wegen „Zählt trotzdem“, den der Auftrag verlangt); sonst nichts.
- Bildschirmfotos: `bilder.ps1` neu ausgeführt; `editor-simulation.png`, `editor-pruefen.png` und `editor-erstellen.png` sind bytegleich zu vorher (sie zeigen die alte Rückmeldung nicht), `editor-bewertung.png` ist das aus Ticket 06.
- CHANGELOG „Unveröffentlicht“ gelesen: keine Zeile widerspricht dem Stand.
- Das Soll über den Punkten behandelt der Skill im Fall „Das Schema kann es nicht ausdrücken“ wie in Abschnitt 7 der Spec und wie der Hinweis in `elektro_logik_editor_lesen` („siehe Skill“).
- `dart format`, `dart analyze` ohne Befunde; `dart test` (mit Maxima) 512 Tests grün.
