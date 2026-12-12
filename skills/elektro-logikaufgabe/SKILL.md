---
name: elektro-logikaufgabe
description: "Steuerungstechnik-Aufgaben für Elektrotechnik und Mechatronik, in denen Lernende eine Verknüpfungssteuerung im Stil von LOGO!Soft Comfort selbst bauen und simulieren (Logikaufgaben), anbieten, entwerfen, ändern (auch eine Logikaufgabe unter einer Moodle-URL ändern) und nach Moodle bringen: als Testfrage mit Bewertung, als Übung auf Textseite, Textfeld oder in einer Aufgabe. Diesen Skill von dir aus verwenden, sobald im Gespräch SPS, LOGO!, Verknüpfungssteuerung, Funktionsplan oder FUP, Selbsthaltung, Schütz, Schützsteuerung, Not-Aus, Verriegelung, Grundverknüpfungen (UND, ODER, NICHT, RS-Flipflop), das Lernfeld Steuerungstechnik oder eine Lernsituation dazu vorkommt, auch ohne dass die Lehrkraft Logikaufgaben kennt, ebenso bei Elementen (elektro_logik_…). Nicht für Lernsituationen allgemein (Skill lernsituation), für Testergebnisse oder Abgaben."
---

# Logikaufgaben: Verknüpfungssteuerung bauen lassen

Lernende bauen in einem Editor im Stil von LOGO!Soft Comfort eine Verknüpfungssteuerung, simulieren sie und bekommen Feedback oder eine Bewertung, die das **Verhalten** der Schaltung prüft, nicht ihren Aufbau. Andere richtige Lösungswege verlieren keine Punkte. Die Werkzeuge `elektro_logik_…` kommen vom Plugin elektro; Moodle erreichst du nur über die Werkzeuge von moocp.

Für alles an Moodle gelten die Skills `moodle` und `moodle-fragen`: Plan und Ja vor dem Schreiben, Freigaben, Datenschutz, `stack_xml`, Importieren, Einstellungen des Tests. Hier steht nur, was Logikaufgaben dazu beitragen.

| Datei | Wann lesen |
|---|---|
| `references/anforderungen.md` | bevor du Anforderungen, Punkte oder Gegenproben schreibst |
| `references/format.md` | bevor du eine Logikaufgabe, einen Entwurf oder eine Schaltung als JSON schreibst |
| `references/einsatzort.md` | bevor du eine Frage oder ein Element erzeugst und einspielst, und bei der Beratung zu Testeinstellungen |

## Anbieten

Kommt im Gespräch Steuerungstechnik vor, biete eine Logikaufgabe an, auch wenn die Lehrkraft die Funktion nicht kennt. Der Vorschlag besteht aus drei Sätzen: was Lernende tun (eine Steuerung bauen und selbst ausprobieren), was die Lehrkraft davon hat (das Plugin prüft jedes erreichbare Verhalten, auch ein gesetzt gebliebenes Flipflop, das einen Antrieb später ohne Befehl anlaufen lässt), und eine Stelle in der Lernsituation, an der es passt (Erarbeitung einer Selbsthaltung, Üben der Verriegelung, Prüfung zur Steuerung einer Anlage). Die Lehrkraft kann mit einem Satz Nein sagen. Gehört die Aufgabe in eine Lernsituation, bleibt der Entwurf der Lernsituation beim Skill `lernsituation`.

## Wo die Logikaufgabe in Moodle steht (Einsatzort)

Die Lehrkraft entscheidet mit deiner Beratung, wo die Logikaufgabe steht.

**Sprich mit der Lehrkraft in Moodle-Sprache.** „Einsatzort“ und „Element“ sind Begriffe dieses Skills und von moocp; der Lehrkraft gegenüber benutzt du sie nicht. Du nennst die Moodle-Aktivität und die Stelle darin: „als Frage in einem Test“, „auf einer Textseite“, „in einem Textfeld auf der Kursseite“, „in der Beschreibung einer Aufgabe (Aktivität Aufgabe, in der die Schüler etwas abgeben)“. Statt „Element“ sagst du „der Editor steht direkt auf der Seite“. Folgen sagst du als Folgen für Schüler und Lehrkraft, nicht als Eigenschaften der Technik. So, nicht anders:

> Ich schlage die Aktivität Aufgabe vor, weil die Schüler ihre Lösung dort abgeben können. Der Editor steht direkt in der Beschreibung der Aufgabe; die Schüler bauen dort, simulieren und drücken „Lösung prüfen“. Moodle speichert ihren Stand aber nicht und bewertet nichts: Wer die Seite neu lädt, fängt von vorn an, und abgeben müssen sie von Hand (Stand kopieren und als Online-Text einfügen). Außerdem steht die Musterlösung in der Seite; wer sich mit dem Browser auskennt, kann sie auslesen. Soll die Arbeit bewertet werden, nehmen wir besser eine Frage in einem Moodle-Test: Dort speichert Moodle jeden Versuch und bewertet automatisch. Die Logikaufgabe steckt vollständig am Einsatzort; wer sie an zwei Orten einsetzt, hat zwei unabhängige Kopien.

| Einsatzort | Bewerten | Speichern | Lernende können lesen |
|---|---|---|---|
| Frage in einem **Test** (STACK) | ja, der Editor wertet im Browser der Lernenden aus; oder nur üben | ja, im Versuch | die Musterlösung nur mit Schalter; die Anforderungen (Ausdrücke und Punkte, ohne ihre Texte) stehen immer im Quelltext der Frage |
| **Textseite**, **Textfeld** | nein, auf Wunsch Feedback im Browser | nein | alles, auch Musterlösung und Anforderungen |
| Beschreibung einer **Aktivität Aufgabe** | nein, auf Wunsch Feedback im Browser | nein; Lernende geben von Hand ab | alles, auch Musterlösung und Anforderungen |

- **Bewertung heißt Test.** Ein Element liegt als Datei im Moodle und lässt sich auch ohne Knopf lesen; eine geschickte Person findet darin die Musterlösung. Sag das, bevor die Lehrkraft ein Element für eine Bewertung wählt, und empfiehl den Test.
- **Dauerhaftes Üben heißt Test** mit unbegrenzten Versuchen, „Jeder Versuch baut auf dem letzten auf“ und, wenn es zählen soll, „Bester Versuch“ (`references/einsatzort.md`).
- **Element reicht für**: Ausprobieren und Feedback ohne Stand. Es merkt sich nichts; beim Neuladen beginnt es von vorn. In einer Aufgabe gibt das Plugin den Stand nicht selbst ab: Lernende geben ihn von Hand als Datei oder Online-Text ab, wenn die Lehrkraft Export oder Zwischenablage freigibt.

## Entscheidungen der Lehrkraft

Diese Punkte entscheidet die Lehrkraft in jeder Logikaufgabe. Du schlägst vor und begründest; was sie nicht gesagt hat, erfragst du, **gebündelt in einer Nachricht**, mit einem Vorschlag je Punkt. Ein Schalter oder eine Regel, die du still setzt, steht danach vor der Klasse.

1. **Einsatzort** und, im Test, **Prüfung oder Übung** (bewerteter Test oder Test ohne Gewicht).
2. **Die vier Anzeige-Schalter**, je ohne Vorgabewert: `feedback` („Lösung prüfen“ im Editor), `musterloesung` (Umschalten zur Musterlösung während der Bearbeitung), `export` (Speichern als HTML-Datei und Öffnen), `zwischenablage` (Stand kopieren und laden, unabhängig vom Export). Vorschlag: bei Übungen an, bei Bewertungen aus. Wissen für die Beratung: Im Element, im Moodle-Rahmen, gibt es kein Speichern als Datei; zum Sichern dient die Zwischenablage, Öffnen geht. Im Test steht der Stand ohnehin im Versuch.
3. **Musterlösung nach der Abgabe**: Im Test steht sie im allgemeinen Feedback; wann Lernende sie sehen, stellt die Lehrkraft am Test unter „Überprüfungsoptionen“ („Allgemeines Feedback“) ein. Bei Prüfungen weise darauf hin und schlage „erst nach Testende“ vor.
4. **Ausgangsstellung**: leer, nur Ein- und Ausgänge oder ein vorbereiteter Teil der Schaltung.
5. **Anlauf-Regel je Ausgang** („Der Antrieb läuft nur mit seinem Start-Befehl an“). Sie ist die einzige Regel, die ein gesetzt gebliebenes Flipflop findet. Steht sie nicht im Aufgabentext, frag, ob sie gelten soll oder absichtlich fehlt, und nenne das Unfallrisiko in einem Satz. Fehlt sie absichtlich, trägt der Ausgang `"anlaufschutz": false`.
6. **Anforderungen mit Punkten**: in Worten als Tabelle vorlegen, nie als Ausdrücke. Sicherheit bekommt mehr Punkte. Eine Gesamtbegrenzung bei einem einzelnen Fehler gibt es nicht: ein Fehler setzt nicht die ganze Aufgabe auf 0. Dazu gehört je Anforderung, welche Taster sie prüft (Regel und Spalte der Tabelle in `references/anforderungen.md`): Danach bemisst sich, welche Punkte bei einem einzelnen Fehler in der Schaltung trotzdem zählen.
7. **Eingänge und Ausgänge**: Name, Art (Schließer, Öffner, Schalter) und ein kurzes `text` mit der Bedeutung (höchstens etwa 15 Zeichen, z. B. „Mühle Ein“, „Not-Halt“, „Mühle“) laut Anlage. Du trägst `text` im Entwurf ein, wenn du die Bedeutung aus Aufgabentext, Schema oder Gespräch kennst, damit die Lehrkraft es nicht nachtragen muss; nichts erfinden, bei Unklarem bleibt es leer oder du fragst im Plan nach. Der Editor zeigt Name und `text` über dem Baustein. Namen und Kennbuchstaben nach **EN IEC 81346-2** (Ausgabe 2019, Übersicht: https://de.wikipedia.org/wiki/EN_IEC_81346), siehe „Kennzeichnung und Art der Eingänge“ unten.
8. **Aufgabentext und Moodle-Text**: Der im Editor eingebettete `aufgabentext` bleibt kurz (ein bis drei Sätze: was die Anlage tun soll). Die ausführliche Aufgabe, vor allem ein Technologieschema als Bild, gehört in den Moodle-Text über dem Editor (Fragetext bzw. Seitentext). Schlage das im Plan der Lehrkraft vor.
9. **Erreicht die Musterlösung nicht die volle Punktzahl**, fragst du die Lehrkraft; die Anforderungen biegst du nicht passend.

### Kennzeichnung und Art der Eingänge

Betriebsmittel kennzeichnest du nach **EN IEC 81346-2:2019** (Übersicht: https://de.wikipedia.org/wiki/EN_IEC_81346). Steht im Aufgabentext oder Schema der Lehrkraft eine andere Kennzeichnung, übernimmst du ihre und weist im Plan in einem Satz auf die Abweichung hin. Die Ausgabe 2009 ordnete manches anders (etwa das Überlastrelais unter B); maßgeblich ist 2019.

| Betriebsmittel | Kennbuchstabe | `art` im Editor |
|---|---|---|
| Taster, Wahl- und Steuerschalter, Not-Halt-Taster | S | Taster Schließer/Öffner nach Kontakt; rastender Not-Halt und Wahlschalter: `schalter` |
| Motorschutzrelais, thermisches Überlastrelais, Motorschutzschalter, Sicherung | F | `schalter` |
| Positionsschalter, Endschalter, Sensoren, Näherungsschalter | B | Taster nach Kontakt (sie springen zurück, wenn das Teil weg ist) |
| Schütz (Leistungsschütz) | Q | Ausgang |
| Relais, Hilfsschütz | K | Ausgang |
| Motor | M | Ausgang |
| Meldeleuchte | P | Ausgang |

**Motorschutzrelais sind `schalter`.** Ein ausgelöstes Motorschutzrelais bleibt ausgelöst, bis jemand es zurücksetzt; ein Taster würde beim Loslassen zurückspringen und die Störung in der Simulation sofort wieder aufheben. Ein `schalter` bedeutet „eingeschaltet = Signal 1“. Frag im Plan, welcher Kontakt an der LOGO! liegt, und schreib die Bedeutung so in `text`, dass „eingeschaltet“ eindeutig ist: Öffner 95-96 (üblich) liefert 1, solange alles in Ordnung ist, also `text` „Motorschutz ok“ und in Anforderungen „F2 aus“ für „ausgelöst“; die Schüler schalten F2 in der Simulation zuerst ein. Schließer 97-98 liefert 1 bei Auslösung, also `text` „Motorschutz ausgel.“.

Alles andere an Moodle (Sichtbarkeit, Zeitfenster, Abschnitt, Punkte des Tests) entscheidet sie nach den Regeln der Skills `moodle` und `moodle-fragen`.

## Eine Logikaufgabe anlegen

Jeder Schritt endet, wenn sein Kriterium erfüllt ist.

1. **Klären.** Aufgabentext und Anlage (oft ein Bildschirmfoto aus LOGO!Soft Comfort) lesen; die Entscheidungen 1 bis 8 stellen. Fertig, wenn Einsatzort, Schalter, Ausgangsstellung, Anlauf-Regeln und alle Ein- und Ausgänge benannt sind. Höchstens 8 Eingänge je Logikaufgabe, sonst wird die Bewertung im Browser zu langsam.
2. **Editor.** `elektro_logik_editor` öffnet den Editor im Browser der Lehrkraft und kehrt sofort zurück; der Editor bleibt offen, und du sprichst weiter mit der Lehrkraft.
   - *Die Lehrkraft beschreibt*: du schreibst einen `entwurf` (Ein- und Ausgänge, Ausgangsstellung, Musterlösung und die Anzeige-Schalter aus Schritt 1 als `anzeige`; Format in `references/format.md`), die Lehrkraft sieht ihn im Editor, die Schalter als Häkchen unter „Für Schüler freigeben“, und ändert ihn.
   - *Die Lehrkraft baut selbst*: Aufruf ohne Parameter, sie legt Ein- und Ausgänge und beide Schaltungen im Erstellmodus an.
   Solange der Editor offen ist:
   - `elektro_logik_editor_lesen` zeigt dir den Stand jetzt (auch, was die Lehrkraft inzwischen geändert hat) als Entwurf mit Standnummer. Lies, bevor du etwas ändern willst oder die Lehrkraft dir etwas zeigen will.
   - `elektro_logik_editor_aendern` baut auf Wunsch der Lehrkraft etwas ein („bau noch einen Eingang für die Leuchte ein“). Du gibst den vollständigen Entwurf (am besten den gelesenen, den du änderst) und seine Standnummer. Die Lehrkraft sieht es nach etwa einer Sekunde, die neuen Teile sind kurz blau umrahmt, und Strg+Z nimmt es zurück (je Seite). Positionen neuer Bausteine kannst du weglassen. Ändere nur auf ihren Wunsch: Sie baut im Editor selbst weiter.
   - Weist `elektro_logik_editor_aendern` ab, weil die Lehrkraft inzwischen etwas geändert hat, lies neu und wende deine Änderung auf den neuen Stand an; überschreib nie, was sie gebaut hat.
   Sagt die Lehrkraft, sie sei fertig, lies mit `elektro_logik_editor_lesen`. Steht in der Antwort, dass der Editor noch offen ist, bitte sie, „Fertig – an die KI geben“ zu drücken (Menü „Datei“, Strg+S), und lies danach noch einmal. Das ist erst dann der fertige Stand. Fertig, wenn die Antwort die Logikaufgabe als JSON enthält. Hat die Lehrkraft abgebrochen, sagt die Antwort es; die Logikaufgabe ist dann unverändert. Die fertige Logikaufgabe bleibt lesbar, bis du einen neuen Editor öffnest, der den alten ohne Stand beendet.
3. **Anforderungen und Gegenproben ableiten** nach `references/anforderungen.md`; `anlaufschutz` aus Schritt 1 trägst du ein. Die Anzeige-Schalter übernimmst du unverändert aus dem fertigen Stand des Editors: Die Häkchen dort hat die Lehrkraft zuletzt gesehen und gesetzt. Weichen sie von Schritt 1 ab, nennst du das bei der Vorlage der Anforderungen in einem Satz, setzt sie aber nicht zurück. Lege der Lehrkraft die Anforderungen in Worten mit Punkten und der Spalte zu den Tastern vor, dazu offene Entscheidungen mit Vorschlag, und **warte auf das Ja**. Fertig, wenn die Lehrkraft die Tabelle bestätigt hat.
4. **Prüfen.** `elektro_logik_pruefen` mit der vollständigen Logikaufgabe, bis die Antwort „in Ordnung“ lautet. Die Meldungen behebst du; bei fachlichen Fragen fragst du die Lehrkraft. Ein Hinweis zu Anforderungen ohne Taster ist keine Meldung, aber ein Auftrag: Trag sie nach (`references/anforderungen.md`). Jede Gegenprobe lässt du mit `elektro_logik_bewerten` bewerten und gleichst das Ergebnis mit dem ab, was sie zeigen soll (`references/anforderungen.md`).
5. **Erzeugen und einspielen** nach `references/einsatzort.md`: Plan mit Ja (Skill `moodle`/`moodle-fragen`), dann `elektro_logik_frage` oder `elektro_logik_element`, dann moocp. Fertig, wenn die Frage ihre Testfälle bestanden hat (`stack_testen`) bzw. das Element im Text steht.
6. **Vorschau.** Bitte die Lehrkraft, die Logikaufgabe in der Vorschau zu bedienen: bauen, simulieren, Feedback; im Test auch absenden und neu laden. Das Bildschirmfoto von moocp zeigt nur den Ausgangszustand. Sag der Lehrkraft, worauf sie achten soll.

## Eine Logikaufgabe ändern

1. **Lesen** mit moocp: eine Frage mit `fragen_lesen` oder `frage_lesen`, ein Element mit `aktivitaet_lesen`. Der Einsatzort liefert die XML-Datei bzw. die HTML-Datei aus `dateien/` im Arbeitsordner.
2. `elektro_logik_editor` mit `datei` (Pfad der gelesenen Datei): Das Plugin liest die Logikaufgabe selbst und öffnet den Editor damit; sie geht nicht durch dich, und du brauchst sie nicht zu kennen. Dann wie beim Anlegen (Schritt 2): auf Wunsch lesen und ändern, am Ende den fertigen Stand mit `elektro_logik_editor_lesen` holen.
3. Die Antwort von `elektro_logik_editor_lesen` nach „Fertig“ sagt, wie weit die Änderung reicht; das Plugin hat sie schon gegen die Anforderungen geprüft.
   - **Nur Form oder Schaltung, Prüfung in Ordnung, Musterlösung verhält sich gleich** (kurze Antwort ohne JSON; das Plugin vergleicht das Verhalten der alten und neuen Musterlösung selbst): Die Anforderungen und Gegenproben gelten weiter. Sag der Lehrkraft in einem Satz, was sich geändert hat, hole ihr Ja zum Einspielen ein und erzeuge dann `elektro_logik_frage` bzw. `elektro_logik_element` **ohne** `aufgabe` (bei einer gelesenen Frage auch ohne `vorlage`, bei einem gelesenen Element auch ohne `ordner`). Hat sich auch etwas an den Gegenproben geändert, bewertest du sie vorher neu (`elektro_logik_bewerten`).
   - **Neues Verhalten der Musterlösung** (Antwort mit JSON und der kürzesten Folge, nach der sich die Ausgänge unterscheiden): Die bisherigen Anforderungen prüfen es nicht. Lege der Lehrkraft die Folge in Worten vor (was die alte und die neue Musterlösung danach zeigen), frag, ob das Verhalten gewollt ist, und ergänze dann mit ihr die Anforderungen und Punkte, die es prüfen (`references/anforderungen.md`); sonst baut sie die Musterlösung zurück. Weiter wie unten mit `elektro_logik_pruefen`.
   - **Ein- oder Ausgänge geändert oder Meldungen der Prüfung** (Antwort mit JSON): Gehe die genannten Anforderungen durch, passe sie an, lege sie der Lehrkraft in Worten vor und warte auf ihr Ja. Dann weiter wie beim Anlegen ab Schritt 4: `elektro_logik_pruefen`, erzeugen mit `aufgabe`.
4. Eine Frage kommt als **neue Version**: Ohne `aufgabe` ist die gelesene XML die Vorlage; mit `aufgabe` gibst du sie als `vorlage` an. Das Werkzeug übernimmt daraus Kennung und Sachnummer, auch bei geändertem Titel; eingespielt wird mit `fragen_version_importieren`. Ein Element ersetzt die Datei im gelesenen Ordner und geht mit `aendern` ein. Gibt es im Test schon Versuche, fragst du vor dem Einspielen nach (Skill `moodle-fragen`). `elektro_logik_lesen` brauchst du nur zum Bewerten und Reparieren.

## Wenn eine Logikaufgabe nicht mehr geht

Auslöser: Die Lehrkraft meldet, dass der Editor nicht startet („Der Schaltungseditor konnte nicht starten“), leer bleibt, falsch bewertet oder sich seltsam verhält. Ursache kann ein Update von STACK auf dem Server sein, das die Schnittstelle zum Editor ändert. Lehrkräfte prüfen nach Updates nichts; du verlangst auch keine Routineprüfung, du handelst auf die Meldung.

1. **Befund.** `frage_lesen` liest die Frage (bei einem Element `aktivitaet_lesen`), `stack_testen` lässt die Testfälle laufen. Bitte die Lehrkraft um die Vorschau und um das Bildschirmfoto (`bildschirmfoto` von moocp) oder um den Text der technischen Zeile im Kasten („Technische Angabe: …“). Fertig, wenn du weißt, ob der Editor nicht startet, die Bewertung abweicht oder beides.
2. **Neu erzeugen.** `elektro_logik_lesen` mit dem Pfad der gelesenen XML gibt die Logikaufgabe zurück, `elektro_logik_pruefen` prüft sie. Dann `elektro_logik_frage` mit der gelesenen XML als `vorlage`, einspielen mit `fragen_version_importieren` (Plan und Ja wie in `references/einsatzort.md`; bei Versuchen im Test fragst du vorher nach) und `stack_testen`. Ein Element: `elektro_logik_element` mit dem gelesenen Ordner als `ordner`, einspielen mit `aendern`. Fertig, wenn alle Testfälle bestehen und die Lehrkraft die Vorschau bedient hat.
3. **Hilft das nicht**, schreibe am Ende der Antwort einen Block für den Entwickler des Plugins, ohne Namen, Kurse oder Adressen:

```
LOGIKBEFUND
Beobachtung: <was die Lehrkraft sah, inklusive technischer Zeile>
Stand: <STACK-Version der Frage, Datum, Plugin-Version>
Versucht: <neu erzeugt, Ergebnis von stack_testen>
```

## Eine Lösung bewerten

Zum Erproben, etwa mit einem gesammelten Schülerfehler: `elektro_logik_bewerten` mit Logikaufgabe und Schaltung. Der Bericht nennt Punkte und je verletzter Anforderung ein kürzestes Gegenbeispiel. Liegt ein einzelner Fehler in der Schaltung, nennt er ihn in der Sprache der Lernenden („Am Eingang R von B002 fehlt vermutlich eine Negation“) und sagt, welche Anforderungen deshalb trotzdem zählen. Abgaben von Lernenden liest du nie aus Moodle.
