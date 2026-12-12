# 01 Logikaufgabe ändern: Plugin ordnet die Änderung ein, ohne JSON durch die KI

Status: resolved
Blocked by: –

Die Lehrkraft sagt „ich möchte die Aufgabe unter (URL) ändern“. Heute geht die Logikaufgabe dabei fünfmal als vollständiges JSON durch die KI (`elektro_logik_lesen` → `elektro_logik_editor` → `elektro_logik_editor_lesen` → `elektro_logik_pruefen` → `elektro_logik_frage`/`_element`), und die KI muss selbst beurteilen, ob die Anforderungen noch passen. Das Plugin kennt den Stand beim Öffnen und den Stand bei „Fertig“ und kann beides algorithmisch erledigen.

## Lösung

1. **Öffnen aus der Datei.** `elektro_logik_editor` bekommt den optionalen Parameter `datei` (Pfad im Arbeitsordner, `.xml` einer STACK-Frage oder `.html` eines Elements, wie `elektro_logik_lesen`). Höchstens einer von `datei`, `aufgabe`, `entwurf`. Das Plugin liest die Logikaufgabe selbst (gleicher Code wie `elektro_logik_lesen`, nicht duplizieren) und öffnet den Editor damit. Die Antwort nennt Titel und Einsatzort, kein JSON. Das Plugin merkt sich Datei und Einsatzort bis zum nächsten Öffnen.

2. **Ausgangsstand merken.** Wird der Editor mit einer bestehenden Logikaufgabe geöffnet (`datei` oder `aufgabe`), merkt sich das Plugin diese als Ausgangsstand. Er bleibt auch nach `elektro_logik_editor_aendern` derselbe: Verglichen wird mit dem, was in Moodle steht. Bei `entwurf` oder leerem Editor gibt es keinen Ausgangsstand; das Verhalten bleibt dort wie heute.

3. **Änderung einordnen (Domain, reines Dart, mit Tests).** Vergleich Ausgangsstand ↔ fertige Logikaufgabe, Ergebnis eine von drei Stufen (sealed class):
   - **Nur Form:** geändert haben sich höchstens `titel`, `aufgabentext`, `text` der Ein- und Ausgänge, `anzeige`, Positionen (`x`, `y`) der Bausteine. Schaltungen werden ohne Positionen verglichen.
   - **Schaltung:** Musterlösung oder Ausgangsstellung haben sich ohne Positionen geändert; Ein- und Ausgänge (Nummer, Name, Schaltverhalten) sind gleich.
   - **Ein- und Ausgänge:** Nummer, Name oder Schaltverhalten eines Ein- oder Ausgangs hat sich geändert (Kriterium wie `einUndAusgaengeGeaendert`). Die Stufe nennt die Anforderungen, die einen geänderten oder entfernten Ein- oder Ausgang ansprechen (über `betrifft` oder in `ausdruck`, alter Name oder Id); wenn sich das nicht sicher bestimmen lässt, alle.
   - Haben sich Anforderungen oder Gegenproben selbst geändert (die KI kann sie über `elektro_logik_editor_aendern` mitgeben), ist das mindestens die Stufe „Schaltung“ (Prüfung nötig); die Gegenproben müssen dann neu bewertet werden: Das sagt die Antwort.

4. **Antwort von `elektro_logik_editor_lesen` nach „Fertig“, wenn es einen Ausgangsstand gibt.** Das Plugin prüft die fertige Logikaufgabe selbst (`Bewertung.pruefeAufgabe` und `hinweise`, wie `elektro_logik_pruefen`) und merkt sich das Ergebnis.
   - Nur Form oder Schaltung, Prüfung in Ordnung: kurze Antwort ohne JSON. Sie nennt die Stufe in Worten („Nur Aufgabentext und Anordnung geändert“ bzw. „Musterlösung geändert; sie erfüllt weiter alle N Anforderungen“), dass die Anforderungen und Gegenproben unverändert gelten, und den nächsten Schritt: `elektro_logik_frage` bzw. `elektro_logik_element` ohne `aufgabe` (und ohne `vorlage`/`ordner`, siehe 5), vorher die Zustimmung der Lehrkraft nach dem Skill.
   - Prüfung mit Meldungen oder Stufe „Ein- und Ausgänge“: Antwort mit Stufe, Meldungen bzw. den betroffenen Anforderungen und der Logikaufgabe als JSON, denn jetzt muss die KI Anforderungen anpassen. Weiter wie heute über `elektro_logik_pruefen` und `aufgabe`.
   - Ohne Ausgangsstand (neue Aufgabe): Antwort wie heute.

5. **Erzeugen aus dem fertigen Stand.** `aufgabe` wird bei `elektro_logik_frage` und `elektro_logik_element` optional. Fehlt sie, nimmt das Werkzeug die fertige Logikaufgabe aus dem Editor, aber nur, wenn „Fertig“ gedrückt ist und die Prüfung aus 4 in Ordnung war; sonst Fehler, der sagt, was zu tun ist (`aufgabe` angeben, vorher `elektro_logik_pruefen`). Ohne `aufgabe` gelten zusätzlich:
   - `elektro_logik_frage` ohne `vorlage`: Wurde der Editor mit `datei` aus einer STACK-Frage (`.xml`) geöffnet, ist diese Datei die Vorlage (neue Version). Sonst bleibt `vorlage` Pflicht, mit klarer Meldung.
   - `elektro_logik_element` ohne `ordner`: Wurde der Editor mit `datei` aus einem Element geöffnet (`<ordner>/dateien/<name>.html`), ist `<ordner>` das Ziel. Sonst wie heute.
   - Mit `aufgabe` verhalten sich beide Werkzeuge genau wie heute.

6. **Skill und Beschreibungen.** Der Ablauf „Eine Logikaufgabe ändern“ in `skills/elektro-logikaufgabe/SKILL.md` wird: moocp liest (URL → `frage_lesen`/`aktivitaet_lesen`) → `elektro_logik_editor` mit `datei` → Lehrkraft ändert → `elektro_logik_editor_lesen` nach „Fertig“ → je nach Antwort entweder direkt erzeugen (ohne `aufgabe`) oder Anforderungen anpassen wie bisher → einspielen (neue Version, Nachfrage bei Versuchen bleibt). Die Beschreibung des Skills nennt auch den Auslöser „eine Logikaufgabe unter einer Moodle-URL ändern“. Werkzeugbeschreibungen von `elektro_logik_editor`, `_editor_lesen`, `_frage`, `_element`, `_lesen` passen dazu; `elektro_logik_lesen` bleibt für Bewerten und Reparieren.

## Abnahme

- Domain-Tests für die Einordnung mit festen Beispielen (`test/logik/beispiele/`): nur Aufgabentext, nur Positionen, Musterlösung anders gebaut, Ausgangsstellung geändert, Eingang umbenannt (betroffene Anforderungen genannt), Ausgang entfernt, Anforderung geändert.
- Werkzeugtests (`test/logik/werkzeuge_test.dart`): Öffnen mit `datei` (XML und HTML), Fehler bei zwei Quellen; `editor_lesen` nach „Fertig“ liefert bei „Nur Form“ kein JSON, bei Ein- und Ausgängen JSON mit betroffenen Anforderungen; `elektro_logik_frage` ohne `aufgabe` und `vorlage` erzeugt nach Öffnen mit XML eine neue Version mit Kennung und Sachnummer der Vorlage; ohne „Fertig“ oder bei Meldungen ein Fehler mit Anleitung; `elektro_logik_element` ohne `aufgabe` und `ordner` schreibt nach `<ordner>/dateien/`.
- Bestehende Tests unverändert grün, `test/skills_test.dart` eingeschlossen.
- `dart format`, `dart analyze` ohne Befund, `dart test` grün.
- Doku: `docs/design.md` (Werkzeugtabelle, Hauptaufgabe „Logikaufgabe ändern“, Abschnitt zur Einordnung), `docs/requirements.md` falls L1 betroffen, `README.md` („Mit der KI anlegen und ändern“), `GLOSSARY.md` falls neue Begriffe (etwa Ausgangsstand), `CHANGELOG.md` eine Zeile.

## Nicht Teil dieses Tickets

- Vergleich, ob sich alte und neue Musterlösung gleich verhalten (Zeitbausteine machen ihn schwer); erst wenn die Prüfung gegen die Anforderungen nicht reicht.
- Auflösen der URL im Plugin: Das Plugin hat keinen Zugang zu Moodle (ADR 0006), das macht moocp.

## Umsetzung

Gebaut: `domain/aenderung.dart` (`ordneAenderungEin`, sealed `Aenderung` mit `NurForm`, `SchaltungGeaendert`, `EinUndAusgaengeGeaendert`); `LogikEditor` merkt den Ausgangsstand beim Öffnen (`datei` oder `aufgabe`) und `aendere` rührt ihn nicht an; `elektro_logik_editor` mit `datei` (gemeinsamer Helfer `_leseAufgabeDatei` mit `elektro_logik_lesen`); `elektro_logik_editor_lesen` prüft nach „Fertig“ und antwortet kurz oder mit JSON; `elektro_logik_frage` und `elektro_logik_element` ohne `aufgabe` nehmen die geprüfte fertige Logikaufgabe, `vorlage` bzw. `ordner` kommen aus der geöffneten Datei. Tests: `test/logik/aenderung_test.dart`, neue Gruppe in `test/logik/werkzeuge_test.dart`. Doku: design, requirements, README, GLOSSARY, CHANGELOG, Skill samt Beschreibung, Werkzeugbeschreibungen.

Entscheidungen, die das Ticket offen ließ: Anlaufschutz-Änderung zählt als Stufe „Schaltung“; ein Name mit Sonderzeichen betrifft alle Anforderungen; Schaltungen werden ohne Lage, ohne unbeschaltete Pins am Ende von `ein` und reihenfolgeunabhängig verglichen; ein von Hand geschriebener Ausgangsstand ohne Eingangsbausteine gilt gegenüber dem Editor-Export als „Schaltung“ (sicher, Prüfung entscheidet); vier bestehende Editor-Tests öffnen jetzt mit `entwurf` statt `aufgabe`, weil `aufgabe` nun einen Ausgangsstand setzt und die Antwort dann kurz ist.

Nicht verifiziert: echter Browser und echte Moodle-Instanz; Stufe „Schaltung“ mit tatsächlich geänderter Musterlösung nur in den Domain-Tests (die Test-Seite ändert Bausteine nicht); Maxima-Tests laufen nur, wo Maxima vorhanden ist.
