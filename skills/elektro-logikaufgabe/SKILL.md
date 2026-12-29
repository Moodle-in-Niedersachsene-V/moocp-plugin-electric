---
name: elektro-logikaufgabe
description: "Steuerungstechnik-Aufgaben für Elektrotechnik und Mechatronik, in denen Lernende eine Verknüpfungssteuerung im Stil von LOGO!Soft Comfort selbst bauen und simulieren (Logikaufgaben), anbieten, entwerfen, ändern (auch eine Logikaufgabe unter einer Moodle-URL ändern), auf den neuen Stand bringen und nach Moodle bringen: als Testfrage mit Bewertung, als Übung auf Textseite, Textfeld oder in einer Aufgabe. Diesen Skill von dir aus verwenden, sobald im Gespräch SPS, LOGO!, Verknüpfungssteuerung, Funktionsplan oder FUP, Selbsthaltung, Schütz, Schützsteuerung, Not-Aus, Verriegelung, Grundverknüpfungen (UND, ODER, NICHT, RS-Flipflop), das Lernfeld Steuerungstechnik oder eine Lernsituation dazu vorkommt, auch ohne dass die Lehrkraft Logikaufgaben kennt, ebenso bei Elementen (elektro_logik_…). Soll ein Stromlaufplan gezeichnet werden, der Skill elektro-stromlaufplanaufgabe. Nicht für Lernsituationen allgemein (Skill lernsituation), für Testergebnisse oder Abgaben."
---

# Logikaufgaben: Verknüpfungssteuerung bauen lassen

Lernende bauen in einem Editor im Stil von LOGO!Soft Comfort eine Verknüpfungssteuerung, simulieren sie und bekommen Feedback oder eine Bewertung, die das **Verhalten** der Schaltung prüft, nicht ihren Aufbau. Andere richtige Lösungswege verlieren keine Punkte. Die Werkzeuge `elektro_logik_…` kommen vom Plugin elektro; Moodle erreichst du nur über die Werkzeuge von moocp.

Für alles an Moodle gelten die Skills `moodle` und `moodle-fragen`: Plan und Ja vor dem Schreiben, Freigaben, Datenschutz, `stack_xml`, Importieren, Einstellungen des Tests. Hier steht nur, was Logikaufgaben dazu beitragen.

| Datei | Wann lesen |
|---|---|
| `references/planungsgespraech.md` | **sobald eine neue Aufgabe entstehen soll, vor der ersten Frage**, wenn eine Änderung etwas offen lässt, und wenn die Lehrkraft wissen will, was sich einstellen lässt |
| `references/anforderungen.md` | bevor du Anforderungen, Punkte oder Gegenproben schreibst |
| `references/format.md` | bevor du eine Logikaufgabe, einen Entwurf oder eine Schaltung als JSON schreibst |
| `references/zeit.md` | sobald eine Dauer, Uhrzeit oder ein Datum zur Aufgabe gehört, vor dem Planungsgespräch darüber und vor jedem Zeitbaustein und `zeitablauf` |
| `references/einsatzort.md` | bevor du eine Frage oder ein Element erzeugst und einspielst, und beim Thema Zweck und Ort des Planungsgesprächs (Testeinstellungen, „Aufgabe“) |
| `references/engine.md` | wenn vorhandene Aufgaben geprüft oder aktualisiert werden sollen oder ein Werkzeug beim Lesen eine ältere Engine nennt |

## Anbieten

Kommt im Gespräch Steuerungstechnik vor, biete eine Logikaufgabe an, auch wenn die Lehrkraft die Funktion nicht kennt. Der Vorschlag besteht aus drei Sätzen: was Lernende tun (eine Steuerung bauen und selbst ausprobieren), was die Lehrkraft davon hat (das Plugin prüft jedes erreichbare Verhalten, auch ein gesetzt gebliebenes Flipflop, das einen Antrieb später ohne Befehl anlaufen lässt), und eine Stelle in der Lernsituation, an der es passt (Erarbeitung einer Selbsthaltung, Üben der Verriegelung, Prüfung zur Steuerung einer Anlage). Die Lehrkraft kann mit einem Satz Nein sagen. Gehört die Aufgabe in eine Lernsituation, bleibt der Entwurf der Lernsituation beim Skill `lernsituation`.

## Erst klären, dann bauen

**Bevor du etwas baust, muss alles entschieden sein, was sich an der Aufgabe einstellen lässt.** Ist auch nur ein Punkt offen, beginnst du von selbst das Planungsgespräch („Grilling“) nach `references/planungsgespraech.md`: ein Thema je Nachricht, mit Möglichkeiten, Folgen und Empfehlung. Die Lehrkraft muss nicht darum bitten und nicht wissen, was es gibt. Bis zu ihrem Ja zur Zusammenfassung öffnest du keinen Editor und schreibst keinen Entwurf.

Dort stehen auch die Themen, die für jede Aufgabe gelten: Zweck und Ort in Moodle (Einsatzort) und die Freigaben für Schüler. Die Fachthemen stehen hier unter „Entscheidungen der Lehrkraft“.

Die Logikaufgabe steckt vollständig an ihrem Einsatzort; wer sie an zwei Orten einsetzt, hat zwei unabhängige Kopien.

## Entscheidungen der Lehrkraft

Die Fachthemen des Planungsgesprächs, in dieser Reihenfolge, ein Thema nach dem anderen:

- **Anlage und Aufgabentext:** was die Steuerung tun soll, Ein- und Ausgänge mit Art und Kennzeichnung (6), der Text für die Schüler und ob ein Technologieschema dazugehört (7); geht es um Dauern, Uhrzeiten oder Daten, ob mit Zeitfunktionen (`references/zeit.md`)
- **Womit Schüler beginnen:** Ausgangsstellung und Sperre (3), und wer die Musterlösung baut: du als Entwurf, den die Lehrkraft im Editor prüft (Empfehlung), oder sie selbst
- **Was geprüft wird:** Funktion, Sicherheit und Anlauf-Regel (4, 5)

Zweck, Ort und Freigaben (1, 2) rahmen sie ein; `references/planungsgespraech.md` sagt, wie.

**Fehler sprichst du immer an.** Fällt dir in Vorgaben, Aufgabentext, Schema oder Schaltung der Lehrkraft ein fachlicher Fehler auf (falsche Kennzeichnung, falsche Kontaktart, eine Steuerung, die gegen eine Sicherheitsregel verstößt, ein Widerspruch zwischen Text und Schema), übernimmst du ihn nicht still. Du nennst ihn beim Thema, zu dem er gehört, mit der richtigen Fassung und einem Satz Begründung und schlägst die Korrektur vor. War es Absicht, bleibt es so; sonst korrigierst du.

1. **Zweck und Ort in Moodle**, mit den Einstellungen, die daraus folgen (`references/planungsgespraech.md`).
2. **Freigaben für Schüler** (`feedback`, `musterloesung`, `export`, `zwischenablage`, `vollbild`) und wann Schüler im Test die Musterlösung sehen (`references/planungsgespraech.md`). Die entschiedenen Werte trägst du in `anzeige` des Entwurfs ein; die Lehrkraft sieht sie im Editor als Häkchen unter „Für Schüler freigeben“ und kann sie dort noch ändern, außer `vollbild`, das kein Häkchen hat. Die Musterlösung nach der Abgabe steht im allgemeinen Feedback; wann es erscheint, regeln die Überprüfungsoptionen des Tests.
3. **Ausgangsstellung und Sperre**: leer (Schüler legen auch die Ein- und Ausgänge selbst an, am anspruchsvollsten), nur Ein- und Ausgänge (Empfehlung: Die Schüler kümmern sich um die Verknüpfung) oder ein vorbereiteter Teil der Schaltung (zum Einstieg, zum Ergänzen oder zur Fehlersuche). Außer bei einer leeren Ausgangsstellung fragst du, ob sie gesperrt werden soll (Feld `vorgabe_gesperrt`, im Editor das Häkchen „Ausgangsstellung sperren“): Lernende können ihre Teile dann nicht verschieben, löschen oder umbeschriften, aber anschließen. Empfehlung: nein, außer die Vorgabe soll sicher erhalten bleiben. Die Bewertung ändert sich dadurch nicht.
4. **Anlauf-Regel je Ausgang** („Der Antrieb läuft nur mit seinem Start-Befehl an“). Sie ist die einzige Regel, die ein gesetzt gebliebenes Flipflop findet. Steht sie nicht im Aufgabentext, frag, ob sie gelten soll oder absichtlich fehlt, und nenne das Unfallrisiko in einem Satz. Fehlt sie absichtlich, trägt der Ausgang `"anlaufschutz": false`.
5. **Was geprüft wird**: Sag, dass die Bewertung zählt, was die Schaltung tut, in jeder Reihenfolge der Betätigungen, und nicht, wie sie gebaut ist. Dann nennst du in Worten, was du aus dem Aufgabentext prüfen würdest, getrennt nach Funktion (einschalten, halten, ausschalten, Meldungen) und Sicherheit (Aus hat Vorrang, wenn Ein und Aus zugleich betätigt sind, Not-Halt, Verriegelung, Motorschutz, Anlauf), und fragst, ob etwas fehlt oder wegfällt und was am meisten zählen soll. Empfehlung: Sicherheit bekommt mehr Punkte als Funktion. Das gilt auch ohne Punkte in Moodle, denn „Lösung prüfen“ meldet dieselben Anforderungen. Die Ausdrücke und einzelnen Punkte leitest du später selbst ab und legst sie der Lehrkraft als Tabelle in Worten vor (Schritt 4 beim Anlegen); Ausdrücke zeigst du ihr nie. Ein einzelner Fehler kann alle Punkte kosten, wenn danach nichts mehr läuft; die Rückmeldung nennt ihn, außer bei Zeitfunktionen (`references/anforderungen.md`, „Ein einzelner Fehler“).
6. **Eingänge und Ausgänge**: Name, Art (Schließer, Öffner, Schalter) und ein kurzes `text` mit der Bedeutung (höchstens etwa 15 Zeichen, z. B. „Mühle Ein“, „Not-Halt“, „Mühle“) laut Anlage. Du trägst `text` im Entwurf ein, wenn du die Bedeutung aus Aufgabentext, Schema oder Gespräch kennst, damit die Lehrkraft es nicht nachtragen muss; nichts erfinden, bei Unklarem bleibt es leer oder du fragst nach. Empfiehl Ein-Taster als Schließer, Aus- und Not-Halt-Taster als Öffner, weil die Anlage dann auch bei einem Drahtbruch abschaltet; am Ausgang liegt in der Regel das Schütz. Der Editor zeigt Name und `text` über dem Baustein. Namen und Kennbuchstaben nach **EN IEC 81346-2** (Ausgabe 2019, Übersicht: https://de.wikipedia.org/wiki/EN_IEC_81346), siehe „Kennzeichnung und Art der Eingänge“ unten.
7. **Aufgabentext und Moodle-Text**: Lernende lesen den Text in Moodle über dem Editor (Fragetext bzw. Seitentext). Das Feld `aufgabentext` ist die Notiz dazu, aus der das Plugin den Fragetext erzeugt; der Editor zeigt Lernenden das Feld nicht. Es ist reiner Text, ohne HTML und Markdown: eine Leerzeile trennt Absätze, ein einzelner Umbruch beginnt eine neue Zeile. Reicht das, gib nichts weiter an. Braucht die Aufgabe mehr (ein Technologieschema als Bild, Tabellen, Listen), gibst du eigenes HTML als Parameter `aufgabentext` an das Werkzeug; dann sagen Feld und HTML dasselbe (das Feld in Worten, ohne das Bild), und du änderst beide im selben Schritt. Fehlt der Text, schlägst du beim Thema Anlage seinen Inhalt vor. Frag dort auch, ob ein Bild oder eine Tabelle dazugehört.
8. **Erreicht die Musterlösung nicht die volle Punktzahl**, fragst du die Lehrkraft; die Anforderungen biegst du nicht passend.

### Kennzeichnung und Art der Eingänge

Betriebsmittel kennzeichnest du nach **EN IEC 81346-2:2019** (Übersicht: https://de.wikipedia.org/wiki/EN_IEC_81346). **Prüf jede Kennzeichnung gegen die Tabelle, auch die, die die Lehrkraft vorgibt** (im Gespräch, im Aufgabentext oder im Schema). Weicht eine ab, übernimmst du sie nicht still, sondern fragst, bevor du den Entwurf schreibst, beim Thema Anlage: welches Betriebsmittel, welcher Kennbuchstabe nach 2019 richtig ist und warum, und ob du korrigieren sollst („Motorschutzrelais tragen nach EN IEC 81346-2:2019 F, nicht B; B galt nach der Ausgabe 2009. Soll ich F2 nehmen?“). Sie entscheidet; bleibt sie bei ihrer Kennzeichnung, übernimmst du sie ohne weitere Hinweise. Die Ausgabe 2009 ordnete manches anders (etwa das Überlastrelais unter B); maßgeblich ist 2019.

| Betriebsmittel | Kennbuchstabe | `art` im Editor |
|---|---|---|
| Taster, Wahl- und Steuerschalter, Not-Halt-Taster | S | Taster Schließer/Öffner nach Kontakt; rastender Not-Halt und Wahlschalter: `schalter` |
| Motorschutzrelais, thermisches Überlastrelais, Motorschutzschalter, Sicherung | F | `schalter` |
| Positionsschalter, Endschalter, Sensoren, Näherungsschalter | B | Taster nach Kontakt (sie springen zurück, wenn das Teil weg ist) |
| Schütz (Leistungsschütz) | Q | Ausgang |
| Relais, Hilfsschütz | K | Ausgang |
| Motor | M | Ausgang |
| Meldeleuchte | P | Ausgang |

**Motorschutzrelais sind `schalter`.** Ein ausgelöstes Motorschutzrelais bleibt ausgelöst, bis jemand es zurücksetzt; ein Taster würde beim Loslassen zurückspringen und die Störung in der Simulation sofort wieder aufheben. Ein `schalter` bedeutet „eingeschaltet = Signal 1“. Frag beim Thema Anlage, welcher Kontakt an der LOGO! liegt, und schreib die Bedeutung so in `text`, dass „eingeschaltet“ eindeutig ist: Öffner 95-96 (üblich) liefert 1, solange alles in Ordnung ist, also `text` „Motorschutz ok“ und in Anforderungen „F2 aus“ für „ausgelöst“; die Schüler schalten F2 in der Simulation zuerst ein. Schließer 97-98 liefert 1 bei Auslösung, also `text` „Motorschutz ausgel.“.

Alles andere an Moodle (Sichtbarkeit, Zeitfenster, Abschnitt, Punkte des Tests) entscheidet sie nach den Regeln der Skills `moodle` und `moodle-fragen`.

## Eine Logikaufgabe anlegen

Jeder Schritt endet, wenn sein Kriterium erfüllt ist.

1. **Klären.** Aufgabentext und Anlage (oft ein Bildschirmfoto aus LOGO!Soft Comfort) lesen; dann das Planungsgespräch nach `references/planungsgespraech.md` über alles, was offen ist (Entscheidungen 1 bis 7). Fertig, wenn jede davon geklärt ist und die Lehrkraft der Zusammenfassung zugestimmt hat. Höchstens 8 Eingänge je Logikaufgabe, sonst wird die Bewertung im Browser zu langsam.
2. **Editor.** `elektro_logik_editor` öffnet den Editor im Browser der Lehrkraft und kehrt sofort zurück; der Editor bleibt offen.
   **Nach dem Öffnen beendest du deine Antwort.** Sag der Lehrkraft in ein, zwei Sätzen, was sie im Editor sieht und dass sie dir im Chat schreibt, wenn sie fertig ist oder du etwas ändern sollst. Du wartest nicht auf „Fertig“: kein wiederholtes `elektro_logik_editor_lesen`, kein Warte-Befehl, keine offene Aufgabe „Lehrkraft ansehen lassen“. Solange deine Antwort läuft, erreichen dich ihre Nachrichten nicht, und sie muss dich erst unterbrechen. Der Editor sagt dir nicht von selbst Bescheid; du liest erst, wenn die Lehrkraft sich meldet. Dasselbe gilt, wenn du den Editor zum Ausprobieren öffnest (Schritt 4).
   - *Die Lehrkraft beschreibt*: du schreibst einen `entwurf` (Ein- und Ausgänge, Ausgangsstellung, Musterlösung, `anzeige` nach Entscheidung 2 und die Sperre nach Entscheidung 3; Format in `references/format.md`; jede Rückführung über einen Ausgang oder Merker M1–M7, sonst weisen Editor und Werkzeuge den Entwurf ab), die Lehrkraft sieht ihn im Editor, die Schalter als Häkchen unter „Für Schüler freigeben“, und ändert ihn.
   - *Die Lehrkraft baut selbst*: der `entwurf` trägt nur, was im Planungsgespräch entschieden ist (Titel, Aufgabentext, Ein- und Ausgänge, `anzeige`, Sperre); beide Schaltungen baut sie im Erstellmodus.
   Solange der Editor offen ist:
   - `elektro_logik_editor_lesen` zeigt dir den Stand jetzt (auch, was die Lehrkraft inzwischen geändert hat) als Entwurf mit Standnummer. Lies, bevor du etwas ändern willst oder die Lehrkraft dir etwas zeigen will.
   - `elektro_logik_editor_aendern` baut auf Wunsch der Lehrkraft etwas ein („bau noch einen Eingang für die Leuchte ein“). Du gibst den vollständigen Entwurf (am besten den gelesenen, den du änderst) und seine Standnummer. Die Lehrkraft sieht es nach etwa einer Sekunde, die neuen Teile sind kurz blau umrahmt, und Strg+Z nimmt es zurück (je Seite). Positionen neuer Bausteine kannst du weglassen. Ändere nur auf ihren Wunsch: Sie baut im Editor selbst weiter.
   - Weist `elektro_logik_editor_aendern` ab, weil die Lehrkraft inzwischen etwas geändert hat, lies neu und wende deine Änderung auf den neuen Stand an; überschreib nie, was sie gebaut hat.
   Sagt die Lehrkraft, sie sei fertig, lies mit `elektro_logik_editor_lesen`. Steht in der Antwort, dass der Editor noch offen ist, bitte sie, „Fertig – an die KI geben“ zu drücken (Menü „Datei“, Strg+S), und lies danach noch einmal. Das ist erst dann der fertige Stand. Fertig, wenn die Antwort die Logikaufgabe als JSON enthält. Hat die Lehrkraft abgebrochen, sagt die Antwort es; die Logikaufgabe ist dann unverändert. Die fertige Logikaufgabe bleibt lesbar, bis du einen neuen Editor öffnest, der den alten ohne Stand beendet.
3. **Anforderungen und Gegenproben ableiten und prüfen** nach `references/anforderungen.md`; `anlaufschutz` aus Schritt 1 trägst du ein. Die Anzeige-Schalter übernimmst du unverändert aus dem fertigen Stand des Editors: Die Häkchen dort hat die Lehrkraft zuletzt gesehen und gesetzt. Offene fachliche Entscheidungen fragst du mit Vorschlag. Dann `elektro_logik_pruefen` mit der vollständigen Logikaufgabe, bis die Antwort „in Ordnung“ lautet. Die Meldungen behebst du; bei fachlichen Fragen fragst du die Lehrkraft. Bekommt die leere Schaltung Punkte, fehlt den genannten Anforderungen eine Voraussetzung (eine Hilfsanforderung „läuft überhaupt einmal“ ohne Punkte, `setzt_voraus` darauf). Dann liest du die **Teillösungen** in der Antwort (die Musterlösung ohne je einen Ausgang, mit Punkten und angerechneten Anforderungen): Bekommt eine Teillösung Punkte für Anforderungen des fehlenden Ausgangs, fehlt diesen eine Voraussetzung; du behebst das Schema selbst und prüfst erneut. Jede Gegenprobe lässt du mit `elektro_logik_bewerten` bewerten und gleichst das Ergebnis mit dem ab, was sie zeigen soll. Fertig, wenn die Prüfung „in Ordnung“ meldet, keine Teillösung Punkte für ihren fehlenden Ausgang bekommt und alle Gegenproben das Gewollte zeigen.
4. **Schema vorlegen, auf Wunsch ausprobieren.** Du legst in einer Nachricht vor:
   - das Schema als Tabelle in Worten: je Anforderung ihr Text und ihre Punkte, Hilfsanforderungen ohne Punkte lässt du weg, die Summe steht darunter; keine Ausdrücke, keine Ids;
   - einen Satz dazu, was unfertige Lösungen bekommen, aus den Teillösungen (etwa „Ohne das Förderband gibt es 14 von 32 Punkten.“);
   - den Satz, dass ein einzelner Fehler alle Punkte kosten kann, wenn danach nichts mehr läuft; die Rückmeldung nennt ihn (bei Zeitfunktionen nicht).
   Dann fragst du einmal: Passt die Gewichtung, und möchte die Lehrkraft die Bewertung selbst ausprobieren? Will sie andere Gewichte, änderst du die Punkte, prüfst mit `elektro_logik_pruefen` und zeigst die Tabelle noch einmal.
   - *Ausprobieren* (freiwillig): `elektro_logik_editor` mit der geprüften Logikaufgabe als `aufgabe`. Sag ihr in zwei Sätzen, dass sie auf der Seite „Ausprobieren“ eine beliebige Lösung baut (auch von der Musterlösung aus) und mit „Lösung prüfen“ die Rückmeldung sieht, die Schüler bekämen, und dass die Seite nicht zur Aufgabe gehört. Dann beendest du deine Antwort wie in Schritt 2. Nach „Fertig“ liest du mit `elektro_logik_editor_lesen` und gehst nach der Einordnung der Änderung weiter wie in „Eine Logikaufgabe ändern“, Schritt 3.
   - *Kein Ausprobieren*: weiter mit Schritt 5.
   - Will die Lehrkraft für eine Lösung mehr Punkte, als die Schaltung an Verhalten zeigt (richtig gebaute Teile, die wegen eines Fehlers an anderer Stelle nichts bewirken; „nur ein kleiner Fehler“), änderst du dafür kein Schema. Sag ihr in zwei Sätzen, dass die Bewertung nur zählt, was die Schaltung tut, was Lernende in der Übung davon haben (die Rückmeldung nennt den Fehler, mit der einen Änderung bekommen sie die Punkte) und was in der Prüfung geschieht (sie sieht den Fehler beim Nachbewerten und trägt Teilpunkte selbst ein). Will sie weniger Punkte oder andere Gewichte, Voraussetzungen oder Anforderungen, schlägst du die Änderung am Schema in Worten vor und wartest auf das Ja.
5. **Erzeugen und einspielen** nach `references/einsatzort.md`: Plan mit Ja (Skill `moodle`/`moodle-fragen`), dann `elektro_logik_frage` oder `elektro_logik_element`, dann moocp. Fertig, wenn die Frage ihre Testfälle bestanden hat (`stack_testen`) bzw. das Element im Text steht.
6. **Vorschau.** Bitte die Lehrkraft, die Logikaufgabe in der Vorschau zu bedienen: bauen, simulieren, Feedback; im Test auch absenden und neu laden. Das Bildschirmfoto von moocp zeigt nur den Ausgangszustand. Sag der Lehrkraft, worauf sie achten soll.

## Eine Logikaufgabe ändern

Lässt der Wunsch der Lehrkraft etwas offen, klärst du es zuerst nach `references/planungsgespraech.md`, „Beim Ändern einer vorhandenen Aufgabe“.

1. **Lesen** mit moocp: eine Frage mit `fragen_lesen` oder `frage_lesen`, ein Element mit `aktivitaet_lesen`. Der Einsatzort liefert die XML-Datei bzw. die HTML-Datei aus `dateien/` im Arbeitsordner.
2. `elektro_logik_editor` mit `datei` (Pfad der gelesenen Datei): Das Plugin liest die Logikaufgabe selbst und öffnet den Editor damit; sie geht nicht durch dich, und du brauchst sie nicht zu kennen. Dann wie beim Anlegen (Schritt 2): auf Wunsch lesen und ändern, am Ende den fertigen Stand mit `elektro_logik_editor_lesen` holen.
3. Die Antwort von `elektro_logik_editor_lesen` nach „Fertig“ sagt, wie weit die Änderung reicht; das Plugin hat sie schon gegen die Anforderungen geprüft.
   Die Tabelle des Schemas (Schritt 4 beim Anlegen) legst du nur vor, wenn sich Anforderungen oder Punkte geändert haben.
   - **Nur Form oder Schaltung, Prüfung in Ordnung, Musterlösung verhält sich gleich** (kurze Antwort ohne JSON; das Plugin vergleicht das Verhalten der alten und neuen Musterlösung selbst): Die Anforderungen und Gegenproben gelten weiter. Sag der Lehrkraft in einem Satz, was sich geändert hat, hole ihr Ja zum Einspielen ein und erzeuge dann `elektro_logik_frage` bzw. `elektro_logik_element` **ohne** `aufgabe` (bei einer gelesenen Frage auch ohne `vorlage`, bei einem gelesenen Element auch ohne `ordner`). Hat sich auch etwas an den Gegenproben geändert, bewertest du sie vorher neu (`elektro_logik_bewerten`).
   - **Neues Verhalten der Musterlösung** (Antwort mit JSON und der kürzesten Folge, nach der sich die Ausgänge unterscheiden): Die bisherigen Anforderungen prüfen es nicht. Lege der Lehrkraft die Folge in Worten vor (was die alte und die neue Musterlösung danach zeigen), frag, ob das Verhalten gewollt ist, und ergänze dann die Anforderungen, die es prüfen (`references/anforderungen.md`); sonst baut sie die Musterlösung zurück. Weiter wie beim Anlegen ab Schritt 3.
   - **Ob sich die Musterlösung gleich verhält, ließ sich nicht entscheiden** (Antwort mit JSON und Grund; so bei jeder geänderten Schaltung mit Zeitfunktionen): Geh die Änderung mit der Lehrkraft durch und prüf, ob die Anforderungen noch genügen; weiter wie beim Anlegen ab Schritt 3.
   - **Ein- oder Ausgänge geändert oder Meldungen der Prüfung** (Antwort mit JSON): Gehe die genannten Anforderungen durch und passe sie an. Weiter wie beim Anlegen ab Schritt 3: `elektro_logik_pruefen`, Tabelle, wenn sich Anforderungen oder Punkte geändert haben, erzeugen mit `aufgabe`.
4. Eine Frage kommt als **neue Version**: Ohne `aufgabe` ist die gelesene XML die Vorlage; mit `aufgabe` gibst du sie als `vorlage` an. Das Werkzeug übernimmt daraus Kennung und Sachnummer, auch bei geändertem Titel; eingespielt wird mit `fragen_version_importieren`. Ein Element ersetzt die Datei im gelesenen Ordner und geht mit `aendern` ein; den Rahmen im Text der Seite ersetzt du dabei immer durch den neuen Ausschnitt, auch bei gleichem Dateinamen. Trägt der neue Ausschnitt mehr Rechte als der alte Rahmen (`allow-downloads`, `allowfullscreen`), fragst du vorher die Lehrkraft: Codeausnahme oder `export`/`vollbild` aus. Gibt es im Test schon Versuche, fragst du vor dem Einspielen nach (Skill `moodle-fragen`). `elektro_logik_lesen` brauchst du nur zum Bewerten und Reparieren.

Eine Frage, die vor der Umstellung auf Bewertung nach Verhalten erzeugt wurde, bewertet nach der alten Regel, bis sie neu erzeugt wird. Meldet die Lehrkraft Punkte „trotz Fehler“ oder eine Rückmeldung „Zählt trotzdem“, ist es eine solche Frage: Erzeuge sie neu wie in „Wenn eine Logikaufgabe nicht mehr geht“, Schritt 2.

**Text über dem Editor.** Schon beim Öffnen mit `datei` (und mit `elektro_logik_lesen`) sagt das Plugin, ob der Text in Moodle noch dem Feld `aufgabentext` entspricht, und zeigt ihn, wenn er abweicht; dasselbe sagt die Antwort beim Erzeugen. Ein abweichender Text wurde in Moodle geändert oder war dein eigenes HTML. Dann klärst du vor dem Schreiben mit der Lehrkraft, was gilt: Du bringst das Feld auf den Stand des Moodle-Texts, oder du gibst den neuen Text als Parameter `aufgabentext` an. Ohne den Parameter bleibt der Moodle-Text, auch wenn sich das Feld geändert hat. Ändert sich der Inhalt der Aufgabe, ändern sich Feld und Moodle-Text im selben Schritt. Bei einer Seite schreibt das Plugin den Text der Seite nie: Du änderst ihn mit `aendern` selbst, zusammen mit dem Ausschnitt. Meldet das Plugin, dass es den Text nicht sieht, liest du ihn mit moocp und vergleichst selbst.

### Nur die Freigaben für Schüler ändern

Will die Lehrkraft nur Häkchen ändern („Schalte Lösung prüfen frei“), gehst du den kurzen Weg und liest dafür nichts weiter, weder Anforderungen noch Logikaufgabe: lesen mit moocp (Schritt 1 oben), `elektro_logik_editor` mit `datei`, die Lehrkraft setzt die Häkchen unter „Für Schüler freigeben“ und drückt „Fertig – an die KI geben“, `elektro_logik_editor_lesen` meldet kurz „nur Form“. Dann erzeugen ohne `aufgabe` (Schritt 3, erster Fall) und nach einem Satz mit Ja einspielen. Kein `elektro_logik_pruefen`, keine Gegenproben, keine Tabelle der Anforderungen.

## Aufgaben auf den neuen Stand bringen

Aufgaben in Moodle behalten den Stand, mit dem sie erzeugt wurden. Will die Lehrkraft sie aktualisieren oder prüfen, oder nennt ein Werkzeug beim Lesen eine ältere Engine, lies zuerst `references/engine.md`. Bittet sie um das Aktualisieren, rufst du `elektro_engine_aktualisieren` ohne Rückfrage auf, bittet sie um das Prüfen, `elektro_engine_pruefen`; was du selbst vorschlägst, wartet auf ihr Ja.

## Wenn eine Logikaufgabe nicht mehr geht

Auslöser: Die Lehrkraft meldet, dass der Editor nicht startet („Der Schaltungseditor konnte nicht starten“), leer bleibt, falsch bewertet oder sich seltsam verhält. Ursache kann ein Update von STACK auf dem Server sein, das die Schnittstelle zum Editor ändert. Lehrkräfte prüfen nach Updates nichts; du verlangst auch keine Routineprüfung, du handelst auf die Meldung.

1. **Befund.** `frage_lesen` liest die Frage (bei einem Element `aktivitaet_lesen`), `stack_testen` lässt die Testfälle laufen. Bitte die Lehrkraft um die Vorschau und um das Bildschirmfoto (`bildschirmfoto` von moocp) oder um den Text der technischen Zeile im Kasten („Technische Angabe: …“). Startet der Editor, aber verhält er sich seltsam, bitte sie um die Debug-Informationen: Im Erstellmodus steht der Knopf „Debug-Informationen kopieren“ rechts in der Statuszeile unter der Fläche; in der Vorschau in Moodle (und überall, wo Schüler den Editor sehen) erscheint er erst, wenn sie fünfmal schnell hintereinander auf die Statuszeile unter der Fläche klickt (oder sie mit Tab wählt und fünfmal Enter drückt). Den kopierten Text fügt sie in den Chat ein. Fertig, wenn du weißt, ob der Editor nicht startet, die Bewertung abweicht oder beides.
2. **Neu erzeugen.** Trägt die vorhandene Logikaufgabe schon `export: true` und wird sie als Element erzeugt, trägt der Rahmen das Download-Recht (`allow-downloads`, rote Codewarnung von moocp): Sag das der Lehrkraft vor dem Schreiben und frag, ob sie das Herunterladen will (dann mit `code_ausnahme`) oder ob du `export` für das Element ausschaltest (dann bleibt die Zwischenablage). `elektro_logik_lesen` mit dem Pfad der gelesenen XML gibt die Logikaufgabe zurück, `elektro_logik_pruefen` prüft sie. Dann `elektro_logik_frage` mit der gelesenen XML als `vorlage`, einspielen mit `fragen_version_importieren` (Plan und Ja wie in `references/einsatzort.md`; bei Versuchen im Test fragst du vorher nach) und `stack_testen`. Ein Element: `elektro_logik_element` mit dem gelesenen Ordner als `ordner`, einspielen mit `aendern`, den Rahmen im Text durch den neuen Ausschnitt ersetzen (trägt er mehr Rechte als der alte, vorher die Lehrkraft fragen). Fertig, wenn alle Testfälle bestehen und die Lehrkraft die Vorschau bedient hat.
3. **Hilft das nicht**, schreibe am Ende der Antwort einen Block für den Entwickler des Plugins, ohne Namen, Kurse oder Adressen:

```
LOGIKBEFUND
Beobachtung: <was die Lehrkraft sah, inklusive technischer Zeile>
Stand: <STACK-Version der Frage, Datum, Plugin-Version>
Versucht: <neu erzeugt, Ergebnis von stack_testen>
```

## Eine Lösung bewerten

Zum Erproben, etwa mit einem gesammelten Schülerfehler: `elektro_logik_bewerten` mit Logikaufgabe und Schaltung. Der Bericht nennt Punkte und je verletzter Anforderung ein kürzestes Gegenbeispiel. Erreicht die Schaltung nach einer einzigen Änderung die volle Punktzahl, nennt der Bericht den Einzelfehler in der Sprache der Lernenden („Einzelfehler: Am Eingang R von B002 fehlt eine Negation. …“); die Punkte ändert das nicht. Gibt die Lehrkraft eine Schaltung aus einem Versuch selbst in den Chat (ohne Namen der Lernenden), bewertest du sie mit `abgabe: true`: Ein- und Ausgänge, die die Aufgabe nicht hat, sind dann erlaubt und werden bewertet wie in der Frage. Abgaben liest du nie aus Moodle.
