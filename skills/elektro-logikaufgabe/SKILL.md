---
name: elektro-logikaufgabe
description: "Steuerungstechnik-Aufgaben für Elektrotechnik und Mechatronik, in denen Lernende eine Verknüpfungssteuerung im Stil von LOGO!Soft Comfort selbst bauen und simulieren (Logikaufgaben), anbieten, entwerfen, ändern und nach Moodle bringen: als Testfrage mit Bewertung, als Übung auf Textseite, Textfeld oder in einer Aufgabe. Diesen Skill von dir aus verwenden, sobald im Gespräch SPS, LOGO!, Verknüpfungssteuerung, Funktionsplan oder FUP, Selbsthaltung, Schütz, Schützsteuerung, Not-Aus, Verriegelung, Grundverknüpfungen (UND, ODER, NICHT, RS-Flipflop), das Lernfeld Steuerungstechnik oder eine Lernsituation dazu vorkommt, auch ohne dass die Lehrkraft Logikaufgaben kennt, ebenso bei Elementen (elektro_logik_…). Nicht für Lernsituationen allgemein (Skill lernsituation), für Testergebnisse oder Abgaben."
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

## Einsatzort wählen

Die Lehrkraft entscheidet mit deiner Beratung, wo die Logikaufgabe steht. Die Logikaufgabe steckt vollständig am Einsatzort; wer sie an zwei Orten einsetzt, hat zwei unabhängige Kopien.

| Einsatzort | Bewerten | Speichern | Lernende können lesen |
|---|---|---|---|
| Frage in einem **Test** (STACK) | ja, auf dem Server; oder nur üben | ja, im Versuch | nur, was die Schalter freigeben |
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
6. **Anforderungen mit Punkten**: in Worten als Tabelle vorlegen, nie als Ausdrücke. Sicherheit bekommt mehr Punkte. Eine Gesamtbegrenzung bei einem einzelnen Fehler gibt es nicht: ein Fehler setzt nicht die ganze Aufgabe auf 0.
7. **Eingänge und Ausgänge**: Namen, Art (Schließer, Öffner, Schalter) und Text laut Anlage.
8. **Erreicht die Musterlösung nicht die volle Punktzahl**, fragst du die Lehrkraft; die Anforderungen biegst du nicht passend.

Alles andere an Moodle (Sichtbarkeit, Zeitfenster, Abschnitt, Punkte des Tests) entscheidet sie nach den Regeln der Skills `moodle` und `moodle-fragen`.

## Eine Logikaufgabe anlegen

Jeder Schritt endet, wenn sein Kriterium erfüllt ist.

1. **Klären.** Aufgabentext und Anlage (oft ein Bildschirmfoto aus LOGO!Soft Comfort) lesen; die Entscheidungen 1 bis 7 stellen. Fertig, wenn Einsatzort, Schalter, Ausgangsstellung, Anlauf-Regeln und alle Ein- und Ausgänge benannt sind. Höchstens 8 Eingänge je Logikaufgabe, sonst wird die Bewertung in STACK zu langsam.
2. **Editor.** `elektro_logik_editor` öffnet den Editor im Browser der Lehrkraft und wartet auf „Fertig“.
   - *Die Lehrkraft beschreibt*: du schreibst einen `entwurf` (Ein- und Ausgänge, Ausgangsstellung, Musterlösung; Format in `references/format.md`), die Lehrkraft sieht ihn im Editor und ändert ihn.
   - *Die Lehrkraft baut selbst*: Aufruf ohne Parameter, sie legt Ein- und Ausgänge und beide Schaltungen im Erstellmodus an.
   Fertig, wenn die Antwort die Logikaufgabe als JSON enthält. Kommt kein Stand zurück, sagt die Antwort den Grund; die Logikaufgabe ist dann unverändert.
3. **Anforderungen und Gegenproben ableiten** nach `references/anforderungen.md`; die Anzeige-Schalter und `anlaufschutz` aus Schritt 1 trägst du ein. Lege der Lehrkraft die Anforderungen in Worten mit Punkten vor, dazu offene Entscheidungen mit Vorschlag, und **warte auf das Ja**. Fertig, wenn die Lehrkraft die Tabelle bestätigt hat.
4. **Prüfen.** `elektro_logik_pruefen` mit der vollständigen Logikaufgabe, bis die Antwort „in Ordnung“ lautet. Die Meldungen behebst du; bei fachlichen Fragen fragst du die Lehrkraft. Jede Gegenprobe lässt du mit `elektro_logik_bewerten` bewerten und gleichst das Ergebnis mit dem ab, was sie zeigen soll (`references/anforderungen.md`).
5. **Erzeugen und einspielen** nach `references/einsatzort.md`: Plan mit Ja (Skill `moodle`/`moodle-fragen`), dann `elektro_logik_frage` oder `elektro_logik_element`, dann moocp. Fertig, wenn die Frage ihre Testfälle bestanden hat (`stack_testen`) bzw. das Element im Text steht.
6. **Vorschau.** Bitte die Lehrkraft, die Logikaufgabe in der Vorschau zu bedienen: bauen, simulieren, Feedback; im Test auch absenden und neu laden. Das Bildschirmfoto von moocp zeigt nur den Ausgangszustand. Sag der Lehrkraft, worauf sie achten soll.

## Eine Logikaufgabe ändern

1. **Lesen** mit moocp: eine Frage mit `fragen_lesen` oder `frage_lesen`, ein Element mit `aktivitaet_lesen`. Der Einsatzort liefert die XML-Datei bzw. die HTML-Datei aus `dateien/` im Arbeitsordner.
2. `elektro_logik_lesen` mit dem Pfad der Datei gibt die Logikaufgabe zurück.
3. `elektro_logik_editor` mit dieser Logikaufgabe als `aufgabe`. Haben sich Ein- oder Ausgänge geändert, sagt die Antwort es: Gehe die Anforderungen durch und lege sie der Lehrkraft vor.
4. Weiter wie beim Anlegen ab Schritt 3: Ja, `elektro_logik_pruefen`, erzeugen. Eine Frage kommt als **neue Version**: `elektro_logik_frage` bekommt als `vorlage` die XML, aus der du die Frage gelesen hast, und übernimmt daraus Kennung und Sachnummer, auch bei geändertem Titel; eingespielt wird mit `fragen_version_importieren`. Ein Element ersetzt die Datei im gelesenen Ordner und geht mit `aendern` ein. Gibt es im Test schon Versuche, fragst du vor dem Einspielen nach (Skill `moodle-fragen`).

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

Zum Erproben, etwa mit einem gesammelten Schülerfehler: `elektro_logik_bewerten` mit Logikaufgabe und Schaltung. Der Bericht nennt Punkte und je verletzter Anforderung ein kürzestes Gegenbeispiel. Abgaben von Lernenden liest du nie aus Moodle.
