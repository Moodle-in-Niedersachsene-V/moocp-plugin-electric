---
name: elektro-stromlaufplanaufgabe
description: "Stromlaufplanaufgaben für Elektrotechnik und Mechatronik, in denen Lernende einen Stromlaufplan mit Hauptstromkreis und Steuerstromkreis zeichnen, nach Norm beschriften und simulieren, anbieten, entwerfen, ändern (auch unter einer Moodle-URL) und nach Moodle bringen: als Testfrage mit Bewertung, als Übung auf Textseite, Textfeld oder in einer Aufgabe. Diesen Skill von dir aus verwenden, sobald im Gespräch Stromlaufplan, Schützschaltung, verbindungsprogrammierte Steuerung (VPS), Hauptstromkreis, Steuerstromkreis, Wendeschützschaltung, Stern-Dreieck-Anlauf, Selbsthaltung mit Schütz, Motorschutzrelais, Betriebsmittelkennzeichen, Anschlussbezeichnungen, Strompfade oder eine Lernsituation dazu vorkommt, auch ohne dass die Lehrkraft Stromlaufplanaufgaben kennt, ebenso bei Elementen (elektro_stromlaufplan_…). Für LOGO! und SPS der Skill elektro-logikaufgabe; nicht für Lernsituationen allgemein (Skill lernsituation), für Testergebnisse oder Abgaben."
---

# Stromlaufplanaufgaben: Schützsteuerung zeichnen lassen

Lernende zeichnen in einem Editor einen Stromlaufplan mit Hauptstromkreis und Steuerstromkreis, beschriften ihn nach Norm, simulieren ihn und bekommen Feedback oder eine Bewertung. Bewertet wird, was der Plan **tut** (in jeder Reihenfolge der Betätigungen), dazu seine Form nach allgemeinen Normregeln (Absicherung, Kennzeichen, Anschlussbezeichnungen, Strompfade, Zeitrelais). Ein anders gezeichneter richtiger Plan verliert keine Punkte; die Musterlösung ist kein Vergleichsmaßstab. Die Werkzeuge `elektro_stromlaufplan_…` kommen vom Plugin elektro; Moodle erreichst du nur über die Werkzeuge von moocp.

Für alles an Moodle gelten die Skills `moodle` und `moodle-fragen`: Plan und Ja vor dem Schreiben, Freigaben, Datenschutz, `stack_xml`, Importieren, Einstellungen des Tests. Hier steht nur, was Stromlaufplanaufgaben dazu beitragen.

| Datei | Wann lesen |
|---|---|
| `references/format.md` | bevor du eine Stromlaufplanaufgabe, einen Entwurf oder einen Plan als JSON schreibst (Felder, Bauteile, Anschlüsse, Spaltenkonvention, Simulationsmodell) |
| `references/anforderungen.md` | bevor du Anforderungen, Formregeln, Punkte oder Gegenproben schreibst |
| `references/einsatzort.md` | bevor du eine Frage oder ein Element erzeugst und einspielst, und bei der Beratung zu Testeinstellungen und Papier |

## Anbieten

Kommt im Gespräch eine Schützsteuerung vor, die Lernende als Stromlaufplan zeichnen sollen (verbindungsprogrammiert: Taster, Schütze, Zeitrelais, Motorschutz, Motor), biete eine Stromlaufplanaufgabe an, auch wenn die Lehrkraft die Funktion nicht kennt. Der Vorschlag besteht aus drei Sätzen: was Lernende tun (einen Stromlaufplan zeichnen, beschriften und in der Simulation selbst ausprobieren), was die Lehrkraft davon hat (das Plugin prüft jedes erreichbare Verhalten, etwa einen Kurzschluss, der nur bei einer bestimmten Folge von Betätigungen entsteht, und die Beschriftung nach Norm), und eine Stelle in der Lernsituation, an der es passt (Erarbeitung der Selbsthaltung, Üben der Verriegelung, Prüfung zur Steuerung eines Antriebs). Die Lehrkraft kann mit einem Satz Nein sagen. Gehört die Aufgabe in eine Lernsituation, bleibt deren Entwurf beim Skill `lernsituation`.

**Stromlaufplan oder Logikaufgabe:** Soll die Steuerung programmiert werden (LOGO!, SPS, Funktionsplan), ist es eine Logikaufgabe (Skill `elektro-logikaufgabe`). Soll sie verdrahtet werden (Stromlaufplan, Schütze, Hauptstromkreis), ist es eine Stromlaufplanaufgabe. Ist es aus dem Gespräch nicht klar („eine Selbsthaltung mit Schütz“), frag in einem Satz, ob die Lernenden den Stromlaufplan zeichnen oder die Steuerung programmieren sollen. Eine LOGO! als Bauteil im Plan gibt es nicht.

## Wo die Stromlaufplanaufgabe in Moodle steht (Einsatzort)

Du fragst nach dem Zweck, nicht nach der Technik, und leitest Einsatzort und Einstellungen selbst ab. Was du von dir aus setzt, nennst du im Plan in einem Satz je Punkt; die Lehrkraft kann dort widersprechen.

**Sprich mit der Lehrkraft in Moodle-Sprache.** „Einsatzort“ und „Element“ sind Begriffe dieses Skills und von moocp; der Lehrkraft gegenüber benutzt du sie nicht. Du nennst die Moodle-Aktivität und die Stelle darin: „als Frage in einem Test“, „auf einer Textseite“, „in einem Textfeld auf der Kursseite“, „in der Beschreibung einer Aufgabe“. Statt „Element“ sagst du „der Editor steht direkt auf der Seite“. „Aufgabe“ allein ist mehrdeutig: Meinst du die Moodle-Aktivität, schreibst du „Aktivität Aufgabe“, sonst „Arbeitsauftrag“ oder „Aufgabentext“. Folgen sagst du als Folgen für Schüler und Lehrkraft, nicht als Eigenschaften der Technik.

**So leitest du ab:**

- **Prüfung oder Klassenarbeit** → Frage in einem bewerteten Test; Einstellungen „Prüfung“ in `references/einsatzort.md`.
- **Übung** → frag genau eins: „Sollen die Ergebnisse der Schüler gespeichert werden, sodass sie später weitermachen und ihren Plan wieder aufrufen können, und Sie sehen, wer geübt hat?“
  - *Ja* → Frage in einem Test als Übung. Frag nur noch, ob die Übung unbewertet bleibt oder der beste Versuch in die Bewertung eingeht; alles andere setzt du (`references/einsatzort.md`, „Übung“).
  - *Nein* → der Editor direkt auf einer Textseite (oder im Textfeld auf der Kursseite, wenn die Lehrkraft das will).
- **Die Lehrkraft nennt die Aktivität selbst** → nimm sie und stell sie für den Zweck ein, ohne nachzufragen. Eine **Aktivität Aufgabe** richtest du ohne Abgabe und ohne Bewertung ein (`references/einsatzort.md`, „Aufgabe“).
- **Bewertung heißt Test.** Will die Lehrkraft eine bewertete Arbeit auf einer Textseite oder in einer Aktivität Aufgabe, sag ihr in einem Satz, dass Schüler dort die Musterlösung aus der Seite auslesen können und Moodle nichts speichert, und empfiehl den Test.

Wissen für die Beratung:

| Einsatzort | Bewerten | Speichern | Lernende können lesen |
|---|---|---|---|
| Frage in einem **Test** (STACK) | ja, der Editor wertet im Browser der Lernenden aus; oder nur üben | ja, im Versuch | die Musterlösung nur mit Schalter; die Anforderungen (Ausdrücke, Formregeln und Punkte, ohne ihre Texte) stehen immer im Quelltext der Frage |
| **Textseite**, **Textfeld** | nein, auf Wunsch Feedback im Browser | nein | alles, auch Musterlösung, Anforderungen und Gegenproben |
| Beschreibung einer **Aktivität Aufgabe** | nein, auf Wunsch Feedback im Browser | nein | alles, auch Musterlösung, Anforderungen und Gegenproben |

Frage und Seite haben eine **Papierfassung**: Druckt die Lehrkraft die Seite, erscheinen statt des Editors Aufgabentext, Bauteilbogen, Tabelle der Betriebsmittel, Vorgabe und Karofelder, nie die Lösung (`references/einsatzort.md`, „Papier“).

## Entscheidungen der Lehrkraft

Was die Lehrkraft nicht gesagt hat und du nicht aus dem Zweck ableiten kannst, erfragst du **gebündelt in einer Nachricht**, mit einem Vorschlag je Punkt, sodass sie mit „passt“ antworten kann.

**Fehler sprichst du immer an.** Fällt dir in Aufgabentext, Skizze oder Plan der Lehrkraft ein fachlicher Fehler auf (falsches Kennzeichen, falsche Anschlussbezeichnung, ein Aus-Taster als Schließer, eine fehlende Verriegelung von Schützen, die zusammen einen Kurzschluss machen, ein Widerspruch zwischen Text und Plan), übernimmst du ihn nicht still. Du nennst ihn mit der richtigen Fassung und einem Satz Begründung und schlägst die Berichtigung vor. War es Absicht, bleibt es so; sonst korrigierst du. Die Musterlösung muss ohnehin normgerecht sein: `elektro_stromlaufplan_pruefen` weist jede Musterlösung mit einem Formverstoß ab.

1. **Zweck** (Prüfung, Übung mit oder ohne gespeicherte Ergebnisse, oder eine genannte Aktivität); daraus folgt der Einsatzort wie oben.
2. **Was Schüler sehen und tun dürfen** (die vier Schalter `feedback` „Lösung prüfen“, `musterloesung` Umschalten zur Musterlösung, `export` Speichern und Öffnen als Datei, `zwischenablage` Stand kopieren und laden): Du schlägst sie nach dem Einsatzort vor. Im Test alle vier `false`. Auf einer Textseite, in einem Textfeld und in einer Aufgabe `feedback` `true` und die übrigen drei `false`: Dort ist „Lösung prüfen“ die einzige Rückmeldung, die Schüler bekommen. Die Lehrkraft sieht die Häkchen im Editor unter „Für Lernende freigeben“ und ändert sie dort, wenn sie will. `export` und `vollbild` im Element kosten die Codeausnahme von moocp; du schlägst sie nie von dir aus vor (`references/einsatzort.md`).
3. **Musterlösung nach der Abgabe**: Im Test steht sie im allgemeinen Feedback; wann Lernende sie sehen, regeln die Überprüfungsoptionen. Dasselbe gilt für die Auswertung: Lernende sehen sie beim Ansehen ihres abgegebenen Versuchs, wenn die Überprüfungsoptionen des Tests die Rückmeldung zeigen. Du setzt sie nach dem Zweck (`references/einsatzort.md`) und nennst es im Plan.
4. **Vorgabe und Sperre**: womit Lernende beginnen. Vorschlag: nur die Schienen (L1, L2, L3, N; PE nur, wenn die Aufgabe es braucht). Andere Möglichkeiten: leer, oder ein vorbereiteter Hauptstromkreis, wenn es um den Steuerstromkreis geht. Bei einer Vorgabe mit Bauteilen frag, ob sie gesperrt werden soll (Vorschlag: nein): Gesperrte Teile können Lernende nicht verschieben, drehen, löschen oder umbeschriften, aber neue Leitungen daran anschließen (Feld `vorgabe_gesperrt`, im Editor „Vorgabe sperren“). Die Punkte hängen nie davon ab.
5. **Was bewertet wird (Kategorien)**: Nenne jede Kategorie mit diesen zwei Sätzen und schlage eine Auswahl vor; **Sicherheit ist immer vorausgewählt**.
   - **Funktion**: Ob der Plan tut, was der Aufgabentext verlangt, etwa einschalten, sich selbst halten, umschalten und den Motor in der richtigen Richtung laufen lassen. Geprüft wird in jeder Reihenfolge der Betätigungen, nicht nur im gewöhnlichen Ablauf.
   - **Sicherheit**: Ob in jeder Lage der Anlage abschaltet, was abschalten soll, nie zugleich eingeschaltet ist, was es nicht sein darf, kein Kurzschluss entsteht und ein Drahtbruch im Aus-Kreis abschaltet, je nachdem, was davon die Aufgabe verlangt. Diese Punkte gewichte ich höher als die Funktion.
   - **Absicherung**: Ob zwischen jedem Verbraucher und jedem Außenleiter eine Sicherung, ein Leitungsschutzschalter oder ein Motorschutzschalter liegt. Ein Motorschutzrelais zählt dafür nicht, und jeder ungeschützte Verbraucher kostet einen Punkt.
   - **Kennzeichen**: Ob jedes Bauteil ein Betriebsmittelkennzeichen nach DIN EN 81346-2 mit dem richtigen Kennbuchstaben trägt (S1, Q1, F2) und jeder Kontakt zu einem Betriebsmittel im Plan gehört. Das geht nur, wenn die Schüler die Kennzeichen selbst setzen, und jeder Fehler kostet einen Punkt. Die Regel nimmt an, dass jedes Hauptsymbol (Spule, Taster, Leuchte, Motorschutzrelais …) das Kennzeichen seines Betriebsmittels trägt und jeder Kontakt zu einem solchen Hauptsymbol gehört; was ein Kontakt für Anschlüsse haben muss, hängt von der Art des Hauptsymbols ab. Fehlt das Hauptsymbol, sagt die Rückmeldung das und beurteilt die Anschlüsse des Kontakts nicht.
   - **Anschlüsse**: Ob die Anschlussbezeichnungen der Norm folgen (A1-A2 an der Spule, 13-14 am Schließer, 21-22 am Öffner, 95-96 am Motorschutzrelais, keine Ordnungsziffer doppelt). Das geht nur, wenn die Schüler sie selbst setzen, und jeder Fehler kostet einen Punkt.
   - **Strompfade**: Ob über jedem senkrechten Zweig genau eine Strompfadnummer steht und die Nummern von links nach rechts steigen. Das geht nur, wenn die Schüler die Nummern von Hand eintragen.
   - Hat die Aufgabe ein Zeitrelais, nenne dazu **Zeitrelais**: Ob die verzögerten Kontakte zum passenden Zeitrelais gehören und die Spule die geforderte Zeit trägt. Die Sekunden selbst spielen sonst für die Bewertung keine Rolle.
   Nicht gewählte Kategorien bekommen keine Punkte; Funktionszeilen bleiben trotzdem als Voraussetzungen ohne Punkte im Schema (`references/anforderungen.md`).
6. **Wie die Schüler beschriften (Stufen)**: Kennzeichen „automatisch“ (der Editor schlägt sie vor), „Auswahlliste“ (richtige und falsche Buchstaben zur Wahl) oder „Freitext“; Anschlüsse „automatisch“ oder „Freitext“ (ein Eingabefeld je Anschluss an einem Bild des Symbols); Strompfadnummern „automatisch“ oder „von Hand“. Vorschlag aus den Kategorien: Für die bewertete Kategorie Kennzeichen „Auswahlliste“ (Übung, Einstieg) oder „Freitext“ (Prüfung), für die bewertete Kategorie Anschlüsse „Freitext“, sonst „automatisch“; Strompfade „von Hand“ nur, wenn sie bewertet werden. Ohne Angabe gelten Freitext, Freitext und automatisch. Die Lehrkraft kann die Stufen auch im Editor setzen. Sag ihr bei „Freitext“, dass die Kennzeichen genau stimmen müssen (Groß- und Kleinschreibung, keine Leerzeichen): „q1“ oder „Q 1“ ist nicht „Q1“. Der freie Text eines Bauteils darf höchstens 500 Zeichen lang sein.
7. **Betriebsmittel**: jedes Betriebsmittel, das eine Anforderung nennt, mit Kennzeichen, Art und kurzem Text (höchstens etwa 15 Zeichen, „Aus“, „Rechtslauf“) aus Aufgabentext, Skizze oder Gespräch; nichts erfinden. Schutzorgane nennst du nur, wenn eine Anforderung von ihrem Auslösen spricht (`references/anforderungen.md`, „Schutzorgane in der Aufgabe“). Zeitrelais mit Sollzeit, wenn der Text sie nennt. Höchstens 10 Taster, Schalter, Not-Halt, Sensoren, genannte Schutzorgane und Zeitrelais zusammen, sonst wird die Prüfung zu langsam. Ab 8 Quellen nennt `elektro_stromlaufplan_pruefen` unter den Tatsachen, wie viele die Aufgabe belegt und wie wenig Reserve Lernenden für eigene Betätigungen bleibt; ein Plan über der Grenze bekommt 0 Punkte. Frag in dem Fall, welche Betätigungen die Aufgabe wirklich braucht. Kennzeichnung nach der Tabelle unten.
8. **Anlauf-Regel je Leuchte und Motor** („läuft nur mit Befehl an“): Steht sie nicht im Aufgabentext, frag, ob sie gelten soll, und nenne das Unfallrisiko in einem Satz (ein Motor, der nach dem Abschalten oder Netzausfall ohne Befehl wieder anläuft). Der übliche Weg ist am Schütz: „Q1 zieht nur auf Befehl an“ und „der Motor hat nur mit Q1 Spannung“; dann trägt der Motor `"anlaufschutz": false` (`references/anforderungen.md`, „Anlauf-Regel“).
9. **Aufgabentext und Moodle-Text**: Lernende lesen den Text in Moodle über dem Editor (Fragetext bzw. Seitentext). Das Feld `aufgabentext` ist die Notiz dazu, aus der das Plugin den Fragetext erzeugt; der Editor zeigt Lernenden das Feld nicht. Es ist reiner Text, ohne HTML und Markdown: eine Leerzeile trennt Absätze, ein einzelner Umbruch beginnt eine neue Zeile. Reicht das, gib nichts weiter an. Braucht die Aufgabe mehr (ein Technologieschema als Bild, Tabellen, Listen), gibst du eigenes HTML als Parameter `aufgabentext` an das Werkzeug; dann sagen Feld und HTML dasselbe (das Feld in Worten, ohne das Bild), und du änderst beide im selben Schritt. Schlage das im Plan vor.
10. **Erreicht die Musterlösung nicht die volle Punktzahl**, fragst du die Lehrkraft; die Anforderungen biegst du nicht passend.

Alles andere an Moodle (Sichtbarkeit, Zeitfenster, Abschnitt, Punkte des Tests) entscheidet sie nach den Regeln der Skills `moodle` und `moodle-fragen`.

### Kennzeichnung nach DIN EN 81346-2

Betriebsmittel kennzeichnest du nach DIN EN 81346-2, ohne alte Kennbuchstaben. Die Zählnummer ist beliebig, eine Anlagenziffer davor ist erlaubt (`Q1`, `1Q1`). Wo die Praxis zwei Buchstaben kennt, sind beide richtig. **Prüf jede Kennzeichnung gegen die Tabelle, auch die der Lehrkraft**; weicht eine ab, fragst du mit in der gebündelten Nachricht („Ein Motorschutzrelais trägt F, nicht B; B galt nach der alten Ausgabe. Soll ich F2 nehmen?“). Die Formregel Kennzeichen prüft genau diese Buchstaben.

| Betriebsmittel | Kennbuchstabe | `art` |
|---|---|---|
| Schütz (Spule und Kontakte) | Q, als Hilfsschütz auch K | `schuetz` |
| Zeitrelais | K | `zeitrelais_anzug`, `zeitrelais_abfall` |
| Taster, Schalter, Not-Halt | S | `taster`, `schalter`, `not_halt` |
| Grenztaster, Näherungsschalter | B | `grenztaster`, `naeherungsschalter` |
| Sicherung, Leitungsschutzschalter, Motorschutzrelais | F | `sicherung`, `leitungsschutzschalter`, `motorschutzrelais` |
| Motorschutzschalter | Q, auch F | `motorschutzschalter` |
| Meldeleuchte / Beleuchtung | P / E | `leuchte` |
| Motor | M | `motor3`, `motor6` |

**Motorschutzrelais im reinen Steuerstromkreis:** Soll eine Aufgabe nur den Steuerstromkreis zeichnen lassen und enthält sie den Öffner 95-96 des Motorschutzrelais F2, braucht der Plan auch das Hauptsymbol F2 (`motorschutzrelais`, mit der Kennzeichnung F2), sonst kann die Bewertung die Bezeichnung 95-96 nicht beurteilen und meldet, dass das Hauptsymbol fehlt. Lege es in die Vorgabe (gesperrt, wenn Lernende es nicht zeichnen sollen) und nenne F2 als Betriebsmittel.

**Motorschutzrelais oder Motorschutzschalter:** Beide schützen den Motor vor Überlast, sind aber verschiedene Bauteile. Das **Motorschutzrelais** wirkt über die **Steuerung**: Seine Strombahnen im Hauptstromkreis leiten immer, und erst sein Öffner 95-96 im Steuerstromkreis lässt das Schütz abfallen. Es schützt nicht vor Kurzschluss; davor braucht der Hauptstromkreis Sicherungen oder einen Motorschutzschalter. Der **Motorschutzschalter** trennt **ohne Steuerung** selbst im Hauptstromkreis und schützt auch bei Kurzschluss. Sagt die Lehrkraft „Motorschutz“, frag, welches der beiden gemeint ist, wenn es aus Text oder Skizze nicht hervorgeht. Wie beide im Plan aussehen: `references/format.md`.

## Eine Stromlaufplanaufgabe anlegen

Jeder Schritt endet, wenn sein Kriterium erfüllt ist.

1. **Klären.** Aufgabentext und Skizze lesen; die offenen Entscheidungen 1 und 3 bis 9 stellen, gebündelt. Fertig, wenn Einsatzort, Vorgabe, Kategorien, Stufen, Anlauf-Regeln und alle Betriebsmittel benannt sind.
2. **Editor.** `elektro_stromlaufplan_editor` öffnet den Editor im Browser der Lehrkraft und kehrt sofort zurück; der Editor bleibt offen. Gib immer einen `entwurf` mit `titel`, `aufgabentext`, `betriebsmittel`, `beschriftung` und `anzeige` nach Entscheidung 2: Der Editor legt keine Betriebsmittel an, die Lehrkraft ändert dort nur ihre Texte. Format in `references/format.md`.
   **Nach dem Öffnen beendest du deine Antwort.** Sag der Lehrkraft in ein, zwei Sätzen, was sie im Editor sieht (oben Titel, Aufgabentext, Freigaben, Stufen und Betriebsmittel; darunter die Seiten Vorgabe, Musterlösung und Ausprobieren) und dass sie dir im Chat schreibt, wenn sie fertig ist oder du etwas ändern sollst. Du wartest nicht auf „Fertig“: kein wiederholtes `elektro_stromlaufplan_editor_lesen`, kein Warte-Befehl. Solange deine Antwort läuft, erreichen dich ihre Nachrichten nicht. Dasselbe gilt, wenn du den Editor zum Ausprobieren öffnest (Schritt 4).
   - *Die Lehrkraft beschreibt*: Du schreibst Vorgabe und Musterlösung mit in den Entwurf, Positionen nach der Spaltenkonvention, Leitungen mit `von`/`nach` (`references/format.md`). Die Lehrkraft sieht den Plan im Editor und korrigiert ihn dort.
   - *Die Lehrkraft zeichnet selbst*: Der Entwurf hat nur Titel, Text, Betriebsmittel, Stufen und Freigaben; sie zeichnet Vorgabe und Musterlösung. Der Editor beschriftet in ihrem Erstellmodus automatisch vor; sie korrigiert die Kennzeichen über die Auswahlliste und die Anschlüsse in ihren Feldern.
   Solange der Editor offen ist:
   - `elektro_stromlaufplan_editor_lesen` zeigt dir den Stand jetzt als Entwurf mit Standnummer. Lies, bevor du etwas ändern willst oder die Lehrkraft dir etwas zeigen will.
   - `elektro_stromlaufplan_editor_aendern` baut auf Wunsch der Lehrkraft etwas ein („zeichne noch die Meldeleuchte ein“, „trag S3 als Betriebsmittel ein“). Du gibst den vollständigen Entwurf (den gelesenen, den du änderst) und seine Standnummer. Die Lehrkraft sieht es nach etwa einer Sekunde; Strg+Z nimmt nur Änderungen an den Plänen zurück, nicht an Titel, Texten und Einstellungen. Ändere nur auf ihren Wunsch.
   - Weist `elektro_stromlaufplan_editor_aendern` ab, weil die Lehrkraft inzwischen etwas geändert hat, lies neu und wende deine Änderung auf den neuen Stand an; überschreib nie, was sie gezeichnet hat.
   Sagt die Lehrkraft, sie sei fertig, lies mit `elektro_stromlaufplan_editor_lesen`. Steht in der Antwort, dass der Editor noch offen ist, bitte sie, „Fertig – an die KI geben“ zu drücken (Menü „Datei“, Strg+S), und lies danach noch einmal. Fertig, wenn die Antwort die Stromlaufplanaufgabe als JSON enthält. Hat die Lehrkraft abgebrochen, sagt die Antwort es.
3. **Anforderungen und Gegenproben ableiten und prüfen** nach `references/anforderungen.md`, für die gewählten Kategorien. Freigaben, Stufen, Sperre und Texte übernimmst du unverändert aus dem fertigen Stand: Die hat die Lehrkraft zuletzt gesehen. Dann `elektro_stromlaufplan_pruefen` mit der vollständigen Aufgabe, bis die Antwort „in Ordnung“ lautet. **Jede Meldung behebst du** (auch die, dass die Musterlösung eine gesperrte Vorgabe nicht unverändert enthält); `elektro_stromlaufplan_frage` und `elektro_stromlaufplan_element` erzeugen nichts aus einer Aufgabe mit Mängeln; bei fachlichen Fragen fragst du die Lehrkraft, und du prüfst erneut. Bekommt der leere Plan, die Vorgabe oder die Musterlösung ohne Leitungen Punkte, fehlt den genannten Anforderungen eine Voraussetzung. Lies die **Teillösungen** und die übrigen Tatsachen der Antwort: Bekommt die Musterlösung ohne ein zentrales Schütz viele Punkte, fehlt dessen Anforderungen eine Voraussetzung; fehlt jede Anforderung der Kategorie Sicherheit, frag die Lehrkraft. Jede Gegenprobe lässt du mit `elektro_stromlaufplan_bewerten` bewerten und gleichst das Ergebnis mit dem ab, was sie zeigen soll. Fertig, wenn die Prüfung „in Ordnung“ meldet, keine Teillösung unerklärlich viele Punkte bekommt und alle Gegenproben das Gewollte zeigen.
4. **Schema vorlegen, auf Wunsch ausprobieren.** Du legst in einer Nachricht vor:
   - das Schema als Tabelle in Worten, nach Kategorien gruppiert: je Anforderung ihr Text und ihre Punkte, Hilfsanforderungen ohne Punkte lässt du weg, die Summe steht darunter; keine Ausdrücke, keine Ids;
   - einen Satz dazu, was unfertige Pläne bekommen, aus den Teillösungen („Ohne das Schütz Q2 gibt es 1 von 29 Punkten.“); die Teillösungen baut das Plugin aus der Musterlösung so, wie der Editor sie schreibt, und nennt die Betriebsmittel, deren Fehlen kaum Punkte kostet (eine Leuchte mit 23 von 24 Punkten ist normal, ein Schütz mit vielen Punkten ein Mangel der Voraussetzungen);
   - den Satz, dass ein einzelner Fehler viele Punkte kosten kann, wenn danach nichts mehr läuft, und dass die Rückmeldung je verletzter Anforderung einen Ablauf zeigt, aber keinen „einzigen Fehler“ benennt.
   Dann fragst du einmal: Passt die Gewichtung, und möchte die Lehrkraft die Bewertung selbst ausprobieren? Will sie andere Gewichte, änderst du die Punkte, prüfst mit `elektro_stromlaufplan_pruefen` und zeigst die Tabelle noch einmal.
   - *Ausprobieren* (freiwillig): `elektro_stromlaufplan_editor` mit der geprüften Aufgabe als `aufgabe`. Sag ihr in zwei Sätzen, dass sie auf der Seite „Ausprobieren“ einen beliebigen Plan zeichnet (auch „Von der Musterlösung beginnen“) und mit „Lösung prüfen“ die Rückmeldung sieht, die Schüler bekämen, und dass die Seite nicht zur Aufgabe gehört. Dann beendest du deine Antwort wie in Schritt 2. Nach „Fertig“ liest du mit `elektro_stromlaufplan_editor_lesen` und gehst nach der Einordnung weiter wie in „Eine Stromlaufplanaufgabe ändern“, Schritt 3.
   - *Kein Ausprobieren*: weiter mit Schritt 5.
   - Will die Lehrkraft für einen Plan andere Punkte, als die Bewertung gibt: siehe „Was die Bewertung nicht beurteilt“.
5. **Erzeugen und einspielen** nach `references/einsatzort.md`: Plan mit Ja (Skill `moodle`/`moodle-fragen`), dann `elektro_stromlaufplan_frage` oder `elektro_stromlaufplan_element`, dann moocp. Fertig, wenn die Frage ihre Testfälle bestanden hat (`stack_testen`) bzw. das Element im Text steht.
6. **Vorschau.** Bitte die Lehrkraft, die Aufgabe in der Vorschau zu bedienen: zeichnen, beschriften, simulieren, „Lösung prüfen“; im Test auch absenden und neu laden; einmal die Druckvorschau. Das Bildschirmfoto von moocp zeigt nur den Ausgangszustand. Sag der Lehrkraft, worauf sie achten soll.

## Eine Stromlaufplanaufgabe ändern

1. **Lesen** mit moocp: eine Frage mit `fragen_lesen` oder `frage_lesen`, ein Element mit `aktivitaet_lesen`. Der Einsatzort liefert die XML-Datei bzw. die HTML-Datei aus `dateien/` im Arbeitsordner.
2. `elektro_stromlaufplan_editor` mit `datei` (Pfad der gelesenen Datei): Das Plugin liest die Aufgabe selbst und öffnet den Editor damit; sie geht nicht durch dich. Dann wie beim Anlegen (Schritt 2): auf Wunsch lesen und ändern, am Ende den fertigen Stand mit `elektro_stromlaufplan_editor_lesen` holen.
3. Die Antwort von `elektro_stromlaufplan_editor_lesen` nach „Fertig“ sagt, wie weit die Änderung reicht; das Plugin hat sie schon gegen die Anforderungen geprüft. Die Tabelle des Schemas legst du nur vor, wenn sich Anforderungen oder Punkte geändert haben.
   - **Kurze Antwort ohne JSON, Prüfung in Ordnung**: Es haben sich nur Form (Titel, Texte, Freigaben, freie Texte, Lage von Beschriftungen), eine anders gezeichnete Musterlösung mit gleichem Verhalten oder Vorgabe, Stufen, Sperre und Anlaufschutz bei gleicher Musterlösung und gleichen Betriebsmitteln geändert. Bei „nur Form“ bekäme kein Plan andere Punkte; bei geänderter Vorgabe oder Stufen beginnen oder beschriften Lernende anders, und ein abgegebener Plan kann andere Punkte bekommen. Die Antwort sagt, ob die Anforderungen geändert sind; dann legst du die Änderung in Worten vor. Sag der Lehrkraft in einem Satz, was sich geändert hat, hol ihr Ja zum Einspielen und erzeuge `elektro_stromlaufplan_frage` bzw. `elektro_stromlaufplan_element` **ohne** `aufgabe` (bei einer gelesenen Frage auch ohne `vorlage`, bei einem gelesenen Element auch ohne `ordner`). Nennt die Antwort geänderte Gegenproben, bewertest du sie vorher neu (`elektro_stromlaufplan_bewerten`).
   - **Neues Verhalten der Musterlösung** (Antwort mit JSON und dem kürzesten Ablauf, nach dem sich die Pläne unterscheiden): Die bisherigen Anforderungen prüfen es nicht; Lernende ohne dieses Verhalten bekämen weiter volle Punkte. Lege der Lehrkraft den Ablauf in Worten vor (was die alte und die neue Musterlösung danach zeigen), frag, ob das Verhalten gewollt ist, und ergänze dann die Anforderungen (`references/anforderungen.md`); sonst zeichnet sie die Musterlösung zurück. Weiter wie beim Anlegen ab Schritt 3.
   - **Ob sich die Musterlösung gleich verhält, ließ sich nicht entscheiden** (Antwort mit JSON und Grund): Geh die Änderung mit der Lehrkraft durch und prüf, ob die Anforderungen noch genügen; weiter wie beim Anlegen ab Schritt 3.
   - **Betriebsmittel geändert oder Meldungen der Prüfung** (Antwort mit JSON): Gehe die genannten Anforderungen durch und passe sie an. Weiter wie beim Anlegen ab Schritt 3, erzeugen mit `aufgabe`.
4. Eine Frage kommt als **neue Version**: Ohne `aufgabe` ist die gelesene XML die Vorlage; mit `aufgabe` gibst du sie als `vorlage` an. Kennung und Sachnummer bleiben, auch bei geändertem Titel; eingespielt wird mit `fragen_version_importieren`. Haben sich Anforderungen, Stufen oder Betriebsmittel geändert, kann derselbe Plan in der neuen Version andere Punkte bekommen als in der alten; gibt es im Test schon Versuche, sag das der Lehrkraft und frag vor dem Einspielen nach (Skill `moodle-fragen`). Ein Element ersetzt die Datei im gelesenen Ordner und geht mit `aendern` ein; den Rahmen im Text ersetzt du dabei immer durch den neuen Ausschnitt. `elektro_stromlaufplan_lesen` brauchst du nur zum Bewerten und Reparieren.

**Text über dem Editor.** Schon beim Öffnen mit `datei` (und mit `elektro_stromlaufplan_lesen`) sagt das Plugin, ob der Text in Moodle noch dem Feld `aufgabentext` entspricht, und zeigt ihn, wenn er abweicht; dasselbe sagt die Antwort beim Erzeugen. Ein abweichender Text wurde in Moodle geändert oder war dein eigenes HTML. Dann klärst du vor dem Schreiben mit der Lehrkraft, was gilt: Du bringst das Feld auf den Stand des Moodle-Texts, oder du gibst den neuen Text als Parameter `aufgabentext` an. Ohne den Parameter bleibt der Moodle-Text, auch wenn sich das Feld geändert hat. Ändert sich der Inhalt der Aufgabe, ändern sich Feld und Moodle-Text im selben Schritt. Bei einer Seite schreibt das Plugin den Text der Seite nie: Du änderst ihn mit `aendern` selbst, zusammen mit dem Ausschnitt. Meldet das Plugin, dass es den Text nicht sieht, liest du ihn mit moocp und vergleichst selbst.

### Nur die Freigaben für Schüler ändern

Will die Lehrkraft nur Häkchen ändern („Schalte Lösung prüfen frei“), gehst du den kurzen Weg: lesen mit moocp, `elektro_stromlaufplan_editor` mit `datei`, die Lehrkraft setzt die Häkchen unter „Für Lernende freigeben“ und drückt „Fertig – an die KI geben“, `elektro_stromlaufplan_editor_lesen` meldet „nur Form“. Dann erzeugen ohne `aufgabe` und nach einem Satz mit Ja einspielen. Kein `elektro_stromlaufplan_pruefen`, keine Gegenproben, keine Tabelle.

## Was die Bewertung nicht beurteilt

Die Bewertung ist ein Algorithmus, der für jede Aufgabe gleich arbeitet: Sie zählt, was der Plan in jeder erreichbaren Lage tut, und die fünf Formregeln. Sie beurteilt nicht, wie übersichtlich der Plan gezeichnet ist, wie die Leitungen geführt sind, wo Bauteile liegen (außer für die Strompfade), welcher Anschluss oben steht, ob die Sekunden eines Zeitrelais stimmen (außer mit der Formregel Zeitrelais), welcher Fehler ein Folgefehler ist oder wie schwer ein Fehler wiegt. Sie ist an manchen Stellen **strenger als ein Mensch**, nie großzügiger:

- Ein falsches Kennzeichen am Hauptsymbol (die Leuchte H1 statt P1) kostet die Verhaltenspunkte von P1 und den Punkt der Formregel.
- Ein Betriebsmittel mit anderer Art als in der Aufgabe (ein Schalter, wo ein Taster verlangt ist) zählt als fehlend.
- Ein Taster oder Schalter, den die Aufgabe nicht nennt, betätigt die Bewertung in jeder Reihenfolge mit.
- Zwei zugleich gestartete Zeitrelais laufen in beiden Reihenfolgen ab, auch bei verschiedenen Zeiten.
- Hängt das Ergebnis eines Schritts davon ab, welches Gerät zuerst schaltet (Wettlauf), muss eine `immer`-Anforderung in jedem Fall gelten; für `erreichbar` genügt einer (die ganze Regel steht in `references/format.md`, „Simulationsmodell“).
- Ein Plan, der flattert oder in irgendeiner Schaltreihenfolge flattern kann, bekommt 0 Punkte, auch für die Form.

Will die Lehrkraft für einen Plan mehr Punkte, als die Bewertung gibt („er hat doch nur die Leuchte falsch beschriftet“), oder eine Regel, die einen bestimmten Plan anders behandelt, ändere dafür kein Schema und erfinde keine Sonderregel. Sag ihr früh und deutlich, dass das eine Grenze der Bewertung ist: Sie wertet nach Verhalten und allgemeinen Normregeln, damit jede Aufgabe gleich und nachvollziehbar bewertet wird; eine Ausnahme für diesen Plan gäbe dem nächsten, anderen Plan zu viele Punkte, und zu viele Punkte bemerkt niemand. Strenger als ein Mensch ist hingenommen, großzügiger nicht. Der Ausweg: In der Übung zeigt die Rückmeldung den Fehler, und mit dem berichtigten Plan gibt es die Punkte; in der Prüfung trägt die Lehrkraft beim Nachbewerten des Versuchs Teilpunkte selbst ein („Bewertung überschreiben“). Will sie weniger Punkte, andere Gewichte, Voraussetzungen, Kategorien oder Anforderungen, schlägst du die Änderung am Schema in Worten vor und wartest auf ihr Ja.

## Wenn eine Stromlaufplanaufgabe nicht mehr geht

Auslöser: Die Lehrkraft meldet, dass der Editor nicht startet, leer bleibt, falsch bewertet oder sich seltsam verhält. Ursache kann ein Update von STACK auf dem Server sein. Du verlangst keine Routineprüfung, du handelst auf die Meldung.

1. **Befund.** `frage_lesen` liest die Frage (bei einem Element `aktivitaet_lesen`), `stack_testen` lässt die Testfälle laufen. Bitte die Lehrkraft um die Vorschau und ein Bildschirmfoto (`bildschirmfoto` von moocp) oder den Text der Meldung im Editor. Fertig, wenn du weißt, ob der Editor nicht startet, die Bewertung abweicht oder beides.
2. **Neu erzeugen.** `elektro_stromlaufplan_lesen` mit dem Pfad der gelesenen Datei gibt die Aufgabe zurück, `elektro_stromlaufplan_pruefen` prüft sie. Dann `elektro_stromlaufplan_frage` mit der gelesenen XML als `vorlage`, einspielen mit `fragen_version_importieren` (Plan und Ja wie in `references/einsatzort.md`; bei Versuchen im Test fragst du vorher nach) und `stack_testen`. Ein Element: `elektro_stromlaufplan_element` mit dem gelesenen Ordner als `ordner`, einspielen mit `aendern`, den Rahmen im Text durch den neuen Ausschnitt ersetzen. Fertig, wenn alle Testfälle bestehen und die Lehrkraft die Vorschau bedient hat.
3. **Hilft das nicht**, schreibe am Ende der Antwort einen Block für den Entwickler des Plugins, ohne Namen, Kurse oder Adressen:

```
PLANBEFUND
Beobachtung: <was die Lehrkraft sah, mit dem Text der Meldung>
Stand: <STACK-Version der Frage, Datum, Plugin-Version>
Versucht: <neu erzeugt, Ergebnis von stack_testen>
```

## Einen Plan bewerten

Zum Erproben, etwa mit einem gesammelten Schülerfehler: `elektro_stromlaufplan_bewerten` mit Aufgabe und Plan. Der Bericht nennt Punkte, je verletzter Verhaltensanforderung einen kürzesten Ablauf in Worten („S1 drücken → Q1 zieht an …“), je Formregel die Verstöße am Bauteil und Betriebsmittel, die im Plan fehlen. Gibt die Lehrkraft einen Plan aus einem Versuch selbst in den Chat (ohne Namen der Lernenden), bewertest du ihn ebenso. Abgaben liest du nie aus Moodle.
