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

Du fragst nach dem Zweck, nicht nach der Technik, und leitest Einsatzort und Einstellungen selbst ab. Was du von dir aus setzt, nennst du im Plan in einem Satz je Punkt; die Lehrkraft kann dort widersprechen.

**Sprich mit der Lehrkraft in Moodle-Sprache.** „Einsatzort“ und „Element“ sind Begriffe dieses Skills und von moocp; der Lehrkraft gegenüber benutzt du sie nicht. Du nennst die Moodle-Aktivität und die Stelle darin: „als Frage in einem Test“, „auf einer Textseite“, „in einem Textfeld auf der Kursseite“, „in der Beschreibung einer Aufgabe“. Statt „Element“ sagst du „der Editor steht direkt auf der Seite“. „Aufgabe“ allein ist mehrdeutig (die Moodle-Aktivität, der Arbeitsauftrag an die Schüler, die Logikaufgabe): Meinst du die Moodle-Aktivität, schreibst du immer „Aktivität Aufgabe“ („Neue Aktivität Aufgabe im selben Abschnitt, direkt hinter der alten“), sonst „Arbeitsauftrag“ oder „Aufgabentext“. Folgen sagst du als Folgen für Schüler und Lehrkraft, nicht als Eigenschaften der Technik.

**So leitest du ab:**

- **Prüfung oder Klassenarbeit** → Frage in einem bewerteten Test; Einstellungen „Prüfung“ in `references/einsatzort.md`.
- **Übung** → frag genau eins: „Sollen die Ergebnisse der Schüler gespeichert werden, sodass sie später weitermachen und ihre Lösung wieder aufrufen können, und Sie sehen, wer geübt hat?“
  - *Ja* → Frage in einem Test als Übung. Frag nur noch, ob die Übung unbewertet bleibt oder der beste Versuch in die Bewertung eingeht; alles andere setzt du (`references/einsatzort.md`, „Übung“).
  - *Nein* → der Editor direkt auf einer Textseite (oder im Textfeld auf der Kursseite, wenn die Lehrkraft das will).
- **Die Lehrkraft nennt die Aktivität selbst** → nimm sie und stell sie für den Zweck ein, ohne nachzufragen. Eine **Aufgabe** richtest du ohne Abgabe und ohne Bewertung ein (`references/einsatzort.md`, „Aufgabe“); nur wenn die Lehrkraft eine Abgabe ausdrücklich will, klärst du mit ihr, was abgegeben wird.
- **Bewertung heißt Test.** Will die Lehrkraft eine bewertete Arbeit auf einer Textseite oder in einer Aufgabe, sag ihr in einem Satz, dass Schüler dort die Musterlösung aus der Seite auslesen können und Moodle nichts speichert, und empfiehl den Test.

Wissen für die Beratung:

| Einsatzort | Bewerten | Speichern | Lernende können lesen |
|---|---|---|---|
| Frage in einem **Test** (STACK) | ja, der Editor wertet im Browser der Lernenden aus; oder nur üben | ja, im Versuch | die Musterlösung nur mit Schalter; die Anforderungen (Ausdrücke und Punkte, ohne ihre Texte) stehen immer im Quelltext der Frage |
| **Textseite**, **Textfeld** | nein, auf Wunsch Feedback im Browser | nein | alles, auch Musterlösung und Anforderungen |
| Beschreibung einer **Aktivität Aufgabe** | nein, auf Wunsch Feedback im Browser | nein | alles, auch Musterlösung und Anforderungen |

In einer Prüfung gelten die Punkte nach Verhalten: Lösungen mit einem einzelnen Fehler sieht die Lehrkraft beim Nachbewerten und trägt Teilpunkte selbst ein (`references/einsatzort.md`).

Ein Element merkt sich nichts; beim Neuladen beginnt es von vorn. Die Logikaufgabe steckt vollständig am Einsatzort; wer sie an zwei Orten einsetzt, hat zwei unabhängige Kopien.

## Entscheidungen der Lehrkraft

Was die Lehrkraft nicht gesagt hat und du nicht aus dem Zweck ableiten kannst, erfragst du **gebündelt in einer Nachricht**, mit einem Vorschlag je Punkt.

**Fehler sprichst du immer an.** Fällt dir in Vorgaben, Aufgabentext, Schema oder Schaltung der Lehrkraft ein fachlicher Fehler auf (falsche Kennzeichnung, falsche Kontaktart, eine Steuerung, die gegen eine Sicherheitsregel verstößt, ein Widerspruch zwischen Text und Schema), übernimmst du ihn nicht still. Du nennst ihn in der gebündelten Nachricht mit der richtigen Fassung und einem Satz Begründung und schlägst die Korrektur vor. War es Absicht, bleibt es so; sonst korrigierst du.

1. **Zweck** (Prüfung, Übung mit oder ohne gespeicherte Ergebnisse, oder eine genannte Aktivität); daraus folgt der Einsatzort wie oben.
2. **Freigaben für Schüler** (die vier Anzeige-Schalter `feedback` „Lösung prüfen“, `musterloesung` Umschalten zur Musterlösung, `export` Speichern als Datei und Öffnen, `zwischenablage` Stand kopieren und laden): Du fragst nicht danach. Im Test setzt der Entwurf alle vier auf `false`. Auf einer Textseite, in einem Textfeld und in einer Aufgabe setzt er `feedback` auf `true` und die übrigen drei auf `false`: Dort ist „Lösung prüfen“ die einzige Rückmeldung, die Schüler bekommen. Die Lehrkraft sieht die Häkchen im Editor unter „Für Schüler freigeben“ und ändert sie dort, wenn sie will. Sag das im Plan in einem Satz. Wissen für die Beratung: Im Element gibt es kein Speichern als Datei; zum Sichern dient die Zwischenablage, Öffnen geht. Im Test steht der Stand ohnehin im Versuch.
3. **Musterlösung nach der Abgabe**: Im Test steht sie im allgemeinen Feedback; wann Lernende sie sehen, regeln die Überprüfungsoptionen des Tests. Du setzt sie nach dem Zweck (`references/einsatzort.md`) und nennst es im Plan.
4. **Ausgangsstellung**: leer, nur Ein- und Ausgänge oder ein vorbereiteter Teil der Schaltung.
5. **Anlauf-Regel je Ausgang** („Der Antrieb läuft nur mit seinem Start-Befehl an“). Sie ist die einzige Regel, die ein gesetzt gebliebenes Flipflop findet. Steht sie nicht im Aufgabentext, frag, ob sie gelten soll oder absichtlich fehlt, und nenne das Unfallrisiko in einem Satz. Fehlt sie absichtlich, trägt der Ausgang `"anlaufschutz": false`.
6. **Anforderungen mit Punkten**: leitest du selbst ab; du legst der Lehrkraft weder eine Tabelle noch Ausdrücke vor. Wie viele Punkte eine Lösung verdient, entscheidet sie im Modus „Bewertung prüfen“ an konkreten Lösungen (Schritt 4 beim Anlegen). Sicherheit bekommt mehr Punkte. Ein einzelner Fehler kann alle Punkte kosten, wenn danach nichts mehr läuft; die Rückmeldung nennt ihn (`references/anforderungen.md`, „Ein einzelner Fehler“).
7. **Eingänge und Ausgänge**: Name, Art (Schließer, Öffner, Schalter) und ein kurzes `text` mit der Bedeutung (höchstens etwa 15 Zeichen, z. B. „Mühle Ein“, „Not-Halt“, „Mühle“) laut Anlage. Du trägst `text` im Entwurf ein, wenn du die Bedeutung aus Aufgabentext, Schema oder Gespräch kennst, damit die Lehrkraft es nicht nachtragen muss; nichts erfinden, bei Unklarem bleibt es leer oder du fragst im Plan nach. Der Editor zeigt Name und `text` über dem Baustein. Namen und Kennbuchstaben nach **EN IEC 81346-2** (Ausgabe 2019, Übersicht: https://de.wikipedia.org/wiki/EN_IEC_81346), siehe „Kennzeichnung und Art der Eingänge“ unten.
8. **Aufgabentext und Moodle-Text**: Der im Editor eingebettete `aufgabentext` bleibt kurz (ein bis drei Sätze: was die Anlage tun soll). Die ausführliche Aufgabe, vor allem ein Technologieschema als Bild, gehört in den Moodle-Text über dem Editor (Fragetext bzw. Seitentext). Schlage das im Plan der Lehrkraft vor.
9. **Erreicht die Musterlösung nicht die volle Punktzahl**, fragst du die Lehrkraft; die Anforderungen biegst du nicht passend.

### Kennzeichnung und Art der Eingänge

Betriebsmittel kennzeichnest du nach **EN IEC 81346-2:2019** (Übersicht: https://de.wikipedia.org/wiki/EN_IEC_81346). **Prüf jede Kennzeichnung gegen die Tabelle, auch die, die die Lehrkraft vorgibt** (im Gespräch, im Aufgabentext oder im Schema). Weicht eine ab, übernimmst du sie nicht still, sondern fragst, bevor du den Entwurf schreibst, mit in der gebündelten Nachricht: welches Betriebsmittel, welcher Kennbuchstabe nach 2019 richtig ist und warum, und ob du korrigieren sollst („Motorschutzrelais tragen nach EN IEC 81346-2:2019 F, nicht B; B galt nach der Ausgabe 2009. Soll ich F2 nehmen?“). Sie entscheidet; bleibt sie bei ihrer Kennzeichnung, übernimmst du sie ohne weitere Hinweise. Die Ausgabe 2009 ordnete manches anders (etwa das Überlastrelais unter B); maßgeblich ist 2019.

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

1. **Klären.** Aufgabentext und Anlage (oft ein Bildschirmfoto aus LOGO!Soft Comfort) lesen; die offenen Entscheidungen 1, 3 bis 5, 7 und 8 stellen. Fertig, wenn Einsatzort, Ausgangsstellung, Anlauf-Regeln und alle Ein- und Ausgänge benannt sind. Höchstens 8 Eingänge je Logikaufgabe, sonst wird die Bewertung im Browser zu langsam.
2. **Editor.** `elektro_logik_editor` öffnet den Editor im Browser der Lehrkraft und kehrt sofort zurück; der Editor bleibt offen, und du sprichst weiter mit der Lehrkraft.
   - *Die Lehrkraft beschreibt*: du schreibst einen `entwurf` (Ein- und Ausgänge, Ausgangsstellung, Musterlösung und `anzeige` nach Entscheidung 2; Format in `references/format.md`), die Lehrkraft sieht ihn im Editor, die Schalter als Häkchen unter „Für Schüler freigeben“, und ändert ihn.
   - *Die Lehrkraft baut selbst*: Aufruf ohne Parameter, sie legt Ein- und Ausgänge und beide Schaltungen im Erstellmodus an.
   Solange der Editor offen ist:
   - `elektro_logik_editor_lesen` zeigt dir den Stand jetzt (auch, was die Lehrkraft inzwischen geändert hat) als Entwurf mit Standnummer. Lies, bevor du etwas ändern willst oder die Lehrkraft dir etwas zeigen will.
   - `elektro_logik_editor_aendern` baut auf Wunsch der Lehrkraft etwas ein („bau noch einen Eingang für die Leuchte ein“). Du gibst den vollständigen Entwurf (am besten den gelesenen, den du änderst) und seine Standnummer. Die Lehrkraft sieht es nach etwa einer Sekunde, die neuen Teile sind kurz blau umrahmt, und Strg+Z nimmt es zurück (je Seite). Positionen neuer Bausteine kannst du weglassen. Ändere nur auf ihren Wunsch: Sie baut im Editor selbst weiter.
   - Weist `elektro_logik_editor_aendern` ab, weil die Lehrkraft inzwischen etwas geändert hat, lies neu und wende deine Änderung auf den neuen Stand an; überschreib nie, was sie gebaut hat.
   Sagt die Lehrkraft, sie sei fertig, lies mit `elektro_logik_editor_lesen`. Steht in der Antwort, dass der Editor noch offen ist, bitte sie, „Fertig – an die KI geben“ zu drücken (Menü „Datei“, Strg+S), und lies danach noch einmal. Das ist erst dann der fertige Stand. Fertig, wenn die Antwort die Logikaufgabe als JSON enthält. Hat die Lehrkraft abgebrochen, sagt die Antwort es; die Logikaufgabe ist dann unverändert. Die fertige Logikaufgabe bleibt lesbar, bis du einen neuen Editor öffnest, der den alten ohne Stand beendet.
3. **Anforderungen und Gegenproben ableiten und prüfen** nach `references/anforderungen.md`; `anlaufschutz` aus Schritt 1 trägst du ein. Die Anzeige-Schalter übernimmst du unverändert aus dem fertigen Stand des Editors: Die Häkchen dort hat die Lehrkraft zuletzt gesehen und gesetzt. Du legst keine Tabelle der Anforderungen vor; offene fachliche Entscheidungen fragst du mit Vorschlag. Dann `elektro_logik_pruefen` mit der vollständigen Logikaufgabe, bis die Antwort „in Ordnung“ lautet. Die Meldungen behebst du; bei fachlichen Fragen fragst du die Lehrkraft. Jede Gegenprobe lässt du mit `elektro_logik_bewerten` bewerten und gleichst das Ergebnis mit dem ab, was sie zeigen soll. Fertig, wenn die Prüfung „in Ordnung“ meldet und alle Gegenproben das Gewollte zeigen.
4. **Bewertung prüfen.** `elektro_logik_bewertung_pruefen` öffnet den Modus mit der geprüften Logikaufgabe (ohne `aufgabe` die fertige des Editors) und kehrt sofort zurück. Das Plugin, nicht du, baut Probelösungen aus der Musterlösung und bewertet sie. Sag der Lehrkraft in zwei Sätzen, was sie dort tut: Sie klickt durch die Lösungen, sieht je Lösung die Bewertung und urteilt, ob die Punkte passen oder wie viele die Lösung bekommen sollte; sie kann eigene Lösungen ausprobieren und gibt mit „Fertig – an die KI geben“ alles an dich zurück. Sagt sie, sie sei fertig, lies mit `elektro_logik_editor_lesen`; fehlen Urteile, nennt die Antwort wie viele, und du bittest sie, weiterzumachen.
   - *Kurze Antwort ohne JSON* (jedes Urteil passt): weiter mit Schritt 5, erzeugen ohne `aufgabe`.
   - *Antwort mit Abweichungen* (je abweichender Lösung Beschreibung, Punkte, Soll, angerechnete Anforderungen, Grund; dazu die Logikaufgabe als JSON mit den Urteilen als Gegenproben mit `punkte`): Gehe jede Abweichung einzeln durch. Nenne die Lösung in Worten, die angerechneten Anforderungen und die Soll-Punkte, und ordne sie ein, bevor du etwas vorschlägst. Zwei Fälle:
     - *Das Schema kann es ausdrücken*: Das Soll liegt unter den Punkten der Lösung, oder die Lehrkraft will andere Gewichte, andere Voraussetzungen oder eine Anforderung, die das Schema nicht hat. Frag, was der Lehrkraft dort wichtig ist („Bei ‚Q2 Mühle fehlt‘ wolltest du 1 statt 7 Punkte. Soll das Band nur zählen, wenn es mit der Mühle zusammen läuft?“). Schlag die Änderung am Schema in Worten vor (Punkte einer Anforderung, `setzt_voraus`, neue Anforderung oder Hilfsanforderung) und **warte auf das Ja**. Dann änderst du das Schema, prüfst mit `elektro_logik_pruefen`, bewertest die Gegenproben neu und öffnest den Modus mit `elektro_logik_bewertung_pruefen` und der geänderten Logikaufgabe samt ihren Gegenproben mit `punkte` noch einmal. Das wiederholst du, bis keine Abweichung bleibt.
     - *Das Schema kann es nicht ausdrücken*: Das Soll liegt über den Punkten, und die Lösung zeigt das Verhalten nicht, für das die Lehrkraft Punkte geben will (richtig gebaute Teile, die wegen eines Fehlers an anderer Stelle nichts bewirken; „nur ein kleiner Fehler“). Die Antwort nennt dann oft den `Einzelfehler:` der Lösung. Ändere nichts am Schema. Sag der Lehrkraft in zwei Sätzen, dass die Bewertung nur zählt, was die Schaltung tut („Bei ‚Eingang 1 von B001 ist falsch angeschlossen‘ wolltest du 20 statt 0 Punkte: Die Mühle läuft in dieser Schaltung nie an, deshalb erfüllt sie keine Anforderung.“), was Lernende in der Übung davon haben (die Rückmeldung nennt den Fehler, mit der einen Änderung bekommen sie die Punkte) und was in der Prüfung geschieht (die Lehrkraft sieht den Fehler beim Nachbewerten und trägt Teilpunkte selbst ein). Öffne danach den Modus mit derselben Logikaufgabe noch einmal; die Lehrkraft wählt dort „Punkte passen“ oder bleibt bei ihrem Soll und bespricht es weiter.
   - Du biegst das Schema nie ohne Rückfrage passend, und du änderst nie die Soll-Punkte der Lehrkraft (`punkte` der Gegenproben) und nicht ihre Schaltungen.
5. **Erzeugen und einspielen** nach `references/einsatzort.md`: Plan mit Ja (Skill `moodle`/`moodle-fragen`), dann `elektro_logik_frage` oder `elektro_logik_element`, dann moocp. Fertig, wenn die Frage ihre Testfälle bestanden hat (`stack_testen`) bzw. das Element im Text steht.
6. **Vorschau.** Bitte die Lehrkraft, die Logikaufgabe in der Vorschau zu bedienen: bauen, simulieren, Feedback; im Test auch absenden und neu laden. Das Bildschirmfoto von moocp zeigt nur den Ausgangszustand. Sag der Lehrkraft, worauf sie achten soll.

## Eine Logikaufgabe ändern

1. **Lesen** mit moocp: eine Frage mit `fragen_lesen` oder `frage_lesen`, ein Element mit `aktivitaet_lesen`. Der Einsatzort liefert die XML-Datei bzw. die HTML-Datei aus `dateien/` im Arbeitsordner.
2. `elektro_logik_editor` mit `datei` (Pfad der gelesenen Datei): Das Plugin liest die Logikaufgabe selbst und öffnet den Editor damit; sie geht nicht durch dich, und du brauchst sie nicht zu kennen. Dann wie beim Anlegen (Schritt 2): auf Wunsch lesen und ändern, am Ende den fertigen Stand mit `elektro_logik_editor_lesen` holen.
3. Die Antwort von `elektro_logik_editor_lesen` nach „Fertig“ sagt, wie weit die Änderung reicht; das Plugin hat sie schon gegen die Anforderungen geprüft.
   Den Modus „Bewertung prüfen“ öffnest du, sobald sich Anforderungen, Punkte oder das Verhalten der Musterlösung ändern; bei „nur Form“ nicht.
   - **Nur Form oder Schaltung, Prüfung in Ordnung, Musterlösung verhält sich gleich** (kurze Antwort ohne JSON; das Plugin vergleicht das Verhalten der alten und neuen Musterlösung selbst): Die Anforderungen und Gegenproben gelten weiter. Sag der Lehrkraft in einem Satz, was sich geändert hat, hole ihr Ja zum Einspielen ein und erzeuge dann `elektro_logik_frage` bzw. `elektro_logik_element` **ohne** `aufgabe` (bei einer gelesenen Frage auch ohne `vorlage`, bei einem gelesenen Element auch ohne `ordner`). Hat sich auch etwas an den Gegenproben geändert, bewertest du sie vorher neu (`elektro_logik_bewerten`).
   - **Neues Verhalten der Musterlösung** (Antwort mit JSON und der kürzesten Folge, nach der sich die Ausgänge unterscheiden): Die bisherigen Anforderungen prüfen es nicht. Lege der Lehrkraft die Folge in Worten vor (was die alte und die neue Musterlösung danach zeigen), frag, ob das Verhalten gewollt ist, und ergänze dann die Anforderungen, die es prüfen (`references/anforderungen.md`); sonst baut sie die Musterlösung zurück. Weiter wie beim Anlegen ab Schritt 3: Die Punkte entscheidet die Lehrkraft im Modus.
   - **Ein- oder Ausgänge geändert oder Meldungen der Prüfung** (Antwort mit JSON): Gehe die genannten Anforderungen durch, passe sie an, ohne der Lehrkraft eine Tabelle vorzulegen. Weiter wie beim Anlegen ab Schritt 3: `elektro_logik_pruefen`, Modus, erzeugen mit `aufgabe`.
4. Eine Frage kommt als **neue Version**: Ohne `aufgabe` ist die gelesene XML die Vorlage; mit `aufgabe` gibst du sie als `vorlage` an. Das Werkzeug übernimmt daraus Kennung und Sachnummer, auch bei geändertem Titel; eingespielt wird mit `fragen_version_importieren`. Ein Element ersetzt die Datei im gelesenen Ordner und geht mit `aendern` ein. Gibt es im Test schon Versuche, fragst du vor dem Einspielen nach (Skill `moodle-fragen`). `elektro_logik_lesen` brauchst du nur zum Bewerten und Reparieren.

Eine Frage, die vor der Umstellung auf Bewertung nach Verhalten erzeugt wurde, bewertet nach der alten Regel, bis sie neu erzeugt wird. Meldet die Lehrkraft Punkte „trotz Fehler“ oder eine Rückmeldung „Zählt trotzdem“, ist es eine solche Frage: Erzeuge sie neu wie in „Wenn eine Logikaufgabe nicht mehr geht“, Schritt 2.

### Nur die Freigaben für Schüler ändern

Will die Lehrkraft nur Häkchen ändern („Schalte Lösung prüfen frei“), gehst du den kurzen Weg und liest dafür nichts weiter, weder Anforderungen noch Logikaufgabe: lesen mit moocp (Schritt 1 oben), `elektro_logik_editor` mit `datei`, die Lehrkraft setzt die Häkchen unter „Für Schüler freigeben“ und drückt „Fertig – an die KI geben“, `elektro_logik_editor_lesen` meldet kurz „nur Form“. Dann erzeugen ohne `aufgabe` (Schritt 3, erster Fall) und nach einem Satz mit Ja einspielen. Kein `elektro_logik_pruefen`, keine Gegenproben, keine Tabelle der Anforderungen.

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

Zum Erproben, etwa mit einem gesammelten Schülerfehler: `elektro_logik_bewerten` mit Logikaufgabe und Schaltung. Der Bericht nennt Punkte und je verletzter Anforderung ein kürzestes Gegenbeispiel. Erreicht die Schaltung nach einer einzigen Änderung die volle Punktzahl, nennt der Bericht den Einzelfehler in der Sprache der Lernenden („Einzelfehler: Am Eingang R von B002 fehlt eine Negation. …“); die Punkte ändert das nicht. Gibt die Lehrkraft eine Schaltung aus einem Versuch selbst in den Chat (ohne Namen der Lernenden), bewertest du sie mit `abgabe: true`: Ein- und Ausgänge, die die Aufgabe nicht hat, sind dann erlaubt und werden bewertet wie in der Frage. Abgaben liest du nie aus Moodle.
