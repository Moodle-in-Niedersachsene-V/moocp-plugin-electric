# Anforderungen und Gegenproben

Eine **Anforderung** ist eine Zeile mit Punkten: entweder eine Regel über das Verhalten des Plans (`immer`, `erreichbar`) oder eine Formregel (`form`). Die Lehrkraft denkt in Tastern, Schützen und Motoren; deshalb sprechen Verhaltensanforderungen von „gedrückt“, „angezogen“ und „läuft“, nicht von Kontakten und Leitungen. Bewertet wird, was der Plan tut: Ein anders gezeichneter richtiger Plan verliert keine Punkte. Format der Aufgabe und Simulationsmodell: `format.md`.

## Ableiten

Leite die Anforderungen aus Aufgabentext und Musterlösung ab, jede gestützt auf einen Satz des Textes. Ein Satz, der keine Anforderung ergibt, ist ein Hinweis oder fehlt dir noch. Fertig, wenn jeder Satz des Textes einer Anforderung oder dem Vermerk „keine“ zugeordnet ist und jede Kategorie, die die Lehrkraft gewählt hat (Skill, „Entscheidungen der Lehrkraft“), mindestens eine Zeile mit Punkten hat.

## Ausdrücke

Namen sind die Kennzeichen der Betriebsmittel der Aufgabe (`S1`, `Q1`, `1Q1`). Was ein Name bedeutet, hängt von der Art ab: Taster, Schalter, Not-Halt und Sensoren „betätigt“, Schutzorgane „ausgelöst“, Schütze und Zeitrelais „angezogen“, Leuchten „leuchtet“, Motoren „läuft“ (Tabelle in `format.md`). Ein Öffner-Taster heißt in Anforderungen trotzdem „gedrückt“, wenn sein Name dasteht.

- Operatoren nach fallender Bindung: `nicht`, `und`, `oder`, `->`. Klammern und die Werte `0`, `1`, `wahr`, `falsch` sind erlaubt.
- `vorher(X)` (Wert vor dem Schritt), `steigt(X)` (war 0, ist 1), `faellt(X)`.
- `rechts(M1)`, `links(M1)`: der Motor läuft in dieser Richtung; `stern(M1)`, `dreieck(M1)` nur beim Motor `motor6`.
- `spannung(M1)`: an mindestens einer Klemme des Motors liegt ein Außenleiter. Damit fällt ein überbrückter Pol an einem abgefallenen Schütz auf.
- `oeffner(S0)`, `schliesser(S0)` (nur Taster, Schalter, Not-Halt, Sensoren): Das Betriebsmittel ist im Plan angeschlossen und als Öffner bzw. Schließer gezeichnet. Das ist eine Frage der Zeichnung, die kein Verhalten zeigt; der Bericht nennt dafür keinen Ablauf, sondern einen Satz („S0 ist im Plan als Schließer gezeichnet.“).
- `kurzschluss`: In diesem Schritt trat ein Kurzschluss auf oder er besteht.
- `art`: `immer` (gilt beim Einschalten und nach jedem Schritt), `erreichbar` (mindestens ein erreichbarer Zustand erfüllt den Ausdruck) oder `zeitablauf` (beschriebener Ablauf mit Zeitpunkten, `zeit.md`). `erreichbar` gibt es mit `zeitbausteine` nicht.

Beispiele, wie ein Satz als Ausdruck aussieht. Sie zeigen nur die Schreibweise; welche Anforderungen eine Aufgabe hat, ergibt ihr Text:

| Anforderung | Ausdruck | Kategorie |
|---|---|---|
| Motor kann überhaupt laufen (Hilfsanforderung, 0 Punkte, `erreichbar`) | `rechts(M1)` | funktion |
| Einschalten | `S1 und nicht S0 und nicht F2 -> Q1` | funktion |
| Selbsthaltung | `vorher(Q1) und nicht S0 und nicht F2 -> Q1` | funktion |
| Schütz schaltet den Motor | `Q1 -> rechts(M1)` | funktion |
| Richtung je Schütz | `(nicht Q1 oder rechts(M1)) und (nicht Q2 oder links(M1))` | funktion |
| Meldeleuchte genau mit dem Schütz | `(nicht Q1 oder P1) und (nicht P1 oder Q1)` | funktion |
| Anlauf in Stern | `S1 und nicht vorher(Q1) und nicht S0 und nicht F2 -> Q1 und Q2 und stern(M1)` | funktion |
| Umschalten nach Ablauf der Zeit | `steigt(K1) -> Q3 und nicht Q2 und dreieck(M1)` | funktion |
| Aus und Überlast schalten ab | `(S0 oder F2) -> nicht Q1 und nicht Q2` | sicherheit |
| Schützverriegelung | `nicht (Q1 und Q2) und nicht kurzschluss` | sicherheit |
| Kein Kurzschluss | `nicht kurzschluss` | sicherheit |
| Aus-Taster als Öffner (Drahtbruchsicherheit) | `oeffner(S0)` | sicherheit |
| Motor nur mit Schütz an Spannung | `spannung(M1) -> Q1` | sicherheit |
| Schütz zieht nur auf Befehl an | `nicht Q1 oder S1 oder vorher(Q1)` | sicherheit |

## Formregeln

Eine Formzeile hat `"art": "form"` und `regel` statt `ausdruck`:

| `regel` | prüft | Kategorie im Gespräch |
|---|---|---|
| `absicherung` | Zwischen jedem Verbraucher (Spule, Leuchte, Motor) und jedem Außenleiter liegt ein Schutzorgan mit Kurzschlussschutz (Sicherung, Leitungsschutzschalter, Motorschutzschalter; das Motorschutzrelais zählt nicht). | Absicherung |
| `motorschutz` | In der Zuleitung jedes Motors liegt in jedem Außenleiter ein Gerät mit Überlastauslösung (Motorschutzrelais oder Motorschutzschalter), gleich mit welchem Kennzeichen; je ungeschütztem Motor ein Verstoß. Bei `motor6` genügt es im Wicklungsstrang. Ohne Motor im Plan beurteilt die Regel nichts und gibt keine Punkte. | Motorschutz, bei Aufgaben mit Motor |
| `kennzeichen` | Jedes Symbol hat ein Kennzeichen der Form Buchstabe mit Ziffern (Anlagenziffer davor erlaubt) mit dem richtigen Kennbuchstaben; jeder Kontakt gehört zu einem Hauptsymbol im Plan. | Kennzeichen |
| `anschluesse` | Anschlussbezeichnungen nach den Regeln in `format.md`, je Betriebsmittel jede Ordnungsziffer einmal. | Anschlüsse |
| `strompfade` | Jeder Zweig hat genau eine Strompfadnummer, keine steht über keinem Zweig, die Nummern steigen von links nach rechts. Nur bei `strompfade: "von_hand"`. | Strompfade |
| `zeitrelais` | Verzögerte Kontakte gehören zu einem Zeitrelais derselben Art (anzug/abfall), kein einfacher Kontakt an einem Zeitrelais; nennt die Aufgabe `zeit`, trägt die Spule diese Zeit. | bei Aufgaben mit Zeitrelais, siehe Skill |
| `zuordnung` | Die Zuordnungsliste jeder LOGO! stimmt mit Verdrahtung und Programm desselben Plans überein und ist vollständig: je Eingang die direkt an der Klemme angeschlossenen Betriebsmittel mit Schließer oder Öffner (Geräte weiter vorn in einer Reihe dürfen dazu), je Ausgang, was er direkt schaltet; kein Eintrag für nicht Angeschlossenes; keine Klemme, die das Programm benutzt, ohne Verdrahtung. Der Kommentar wird nie gelesen, die Musterlösung nie verglichen. Ohne LOGO! oder ohne alles an ihren Klemmen beurteilt die Regel nichts und gibt keine Punkte. | Zuordnungsliste, bei Aufgaben mit LOGO! |
| `geraeteart` | Die Schutzorgane der Aufgabe sind im Plan die geforderten Geräte (`art` oder `auch_zulaessig`); jedes andere Gerät ist ein Verstoß, auch eines, das als vorhanden gilt („Schutzorgane in der Aufgabe“ unten). Andere Betriebsmittel beurteilt die Regel nicht. | siehe Skill, „Schutz im Aufgabentext und in der Bewertung“ |

- Punkte einer Formzeile: `punkte` minus ein Punkt je Verstoß, nicht unter 0. Mit `punkte: 1` ist es alles oder nichts.
- Eine Formzeile zählt nur, wenn ihre Regel im Plan etwas beurteilt hat (ein leerer Plan bekommt keine Formpunkte) und ihre Voraussetzungen erfüllt sind. Gib jeder Formzeile `setzt_voraus` auf eine Funktionsanforderung, die nur ein arbeitender Plan erfüllt (im Beispiel in `format.md` „einschalten“), sonst bekommt die unveränderte Vorgabe oder die Musterlösung ohne Leitungen Formpunkte, und die Prüfung meldet es.
- Eine Formzeile kann nicht Voraussetzung einer anderen Zeile sein.
- Auf der Beschriftungsstufe `automatisch` erfüllt der Editor `kennzeichen`, `anschluesse` bzw. `strompfade` selbst; eine Formzeile mit Punkten dafür weist die Prüfung ab. Wählt die Lehrkraft eine dieser Kategorien, braucht die Gruppe `auswahlliste` oder `freitext` (Anschlüsse: `freitext`, Strompfade: `von_hand`).
- Die Formregeln sind allgemein und vergleichen nie mit der Musterlösung. Die Musterlösung muss sie alle erfüllen, auch die, die die Aufgabe nicht bewertet; nur `motorschutz`, `geraeteart` und `zuordnung` gelten für sie erst, wenn die Aufgabe sie bewertet. Eine Formzeile `zuordnung` braucht wie jede andere `setzt_voraus`; meldet die Prüfung, dass die Vorgabe die Regel schon erfüllt, bringt eine vorgegebene Liste allein die Punkte.

## LOGO! im Plan

- Anforderungen nennen Betriebsmittel, nie die LOGO! oder ihre Ein- und Ausgänge; ein solcher Name ist ein Fehler der Aufgabe. Unter `betriebsmittel` darf sie stehen (`art: "logo"`), wenn sie ein bestimmtes Kennzeichen tragen soll; eine LOGO! braucht keine Anlauf-Regel.
- Ein Verhalten, das nur das Programm erzeugt (Speichern, Verknüpfen), beschreibst du wie jedes andere an den Betriebsmitteln.
- Dürfen Schütze nie zugleich angezogen sein, schreib das als Sicherheitsanforderung; eine Verriegelung nur im Programm verletzt sie und, mit Hauptstromkreis, `nicht kurzschluss`. Die Musterlösung verriegelt auch in der Verdrahtung, und eine Gegenprobe ohne diese Verriegelung zeigt, dass die Zeile greift.
- Gegenproben: die Musterlösung mit leerem Programm (sie darf kaum Punkte bekommen), die Musterlösung mit vertauschten Klemmen in Verdrahtung und Programm (ein anderer richtiger Plan mit voller Punktzahl; die Zuordnungsliste passt du mit an) und, wenn die Liste bewertet wird, eine mit falscher Zeile.

## Punkte

Jede Zeile zählt für sich. Sicherheit bekommt mehr Punkte als Funktion. Es gibt weder Mindestpunkte noch einen festen Abzug je Fehler, außer dem einen Punkt je Formverstoß. Die Lehrkraft sieht die Punkte als Tabelle in Worten und kann die Bewertung im Editor auf der Seite „Ausprobieren“ an eigenen Plänen ausprobieren (Schritt 4 im Skill); die Gewichte, die sie festlegt, gelten. Gegenproben mit `punkte` in bestehenden Aufgaben änderst du nur mit ihrem Ja.

## Was ein Fehler kostet

Punkte gibt es für das Verhalten und die Form des abgegebenen Plans. Ein einzelner Fehler kann viele oder alle Punkte kosten: Ist der Aus-Taster S0 als Schließer in Reihe gezeichnet, zieht Q1 nie an, und Einschalten, Halten und Ausschalten scheitern zusammen. Ein falsches Kennzeichen am Hauptsymbol kostet doppelt: Heißt die Leuchte H1 statt P1, fehlt P1 im Plan, jede Anforderung an P1 ist verletzt, und die Formregel Kennzeichen zieht zusätzlich ab. Einen Einzelfehler sucht der Stromlaufplan nicht: Die Rückmeldung nennt je verletzter Anforderung einen kürzesten Ablauf und je Formverstoß das Bauteil, aber keine „eine Änderung, dann stimmt alles“.

In einer Übung beheben Lernende den Fehler mit Hilfe der Rückmeldung und bekommen die Punkte. In einer Prüfung sieht die Lehrkraft den Plan beim Nachbewerten und trägt Teilpunkte selbst ein. Anforderungen und `setzt_voraus` beschreiben Verhalten; wie schwer ein Fehler wiegt, urteilt die Lehrkraft.

## Anlauf-Regel

Jede Leuchte und jeder Motor der Aufgabe braucht eine `immer`-Anforderung mit `steigt(Kennzeichen)` („läuft nur mit Befehl an“, etwa `steigt(M1) -> S1`), es sei denn, die Lehrkraft hat entschieden, dass sie fehlt (`"anlaufschutz": false` am Betriebsmittel). `elektro_stromlaufplan_pruefen` meldet jede Leuchte und jeden Motor ohne beides. Der Anlauf lässt sich auch am Schütz sichern, das den Verbraucher schaltet; so macht es das Beispiel in `format.md` (`nicht Q1 oder S1 oder vorher(Q1)`, dazu `spannung(M1) -> Q1`) und trägt deshalb `anlaufschutz: false`. Die Prüfung erkennt diese gleichwertige Absicherung nicht. Schlägst du diesen Weg vor, sag der Lehrkraft, warum, und trag `anlaufschutz: false` erst nach ihrem Ja ein.

## setzt_voraus: Pflicht in zwei Fällen

`setzt_voraus` nennt Anforderungen, die erfüllt sein müssen, damit die Punkte zählen; Kreise sind erlaubt. Ohne diese Kopplungen bekommt ein untätiger Plan Punkte, und `elektro_stromlaufplan_pruefen` meldet es (leerer Plan, unveränderte Vorgabe, Musterlösung ohne Leitungen bekommen Punkte).

1. **Sicherheitsanforderungen setzen nur eine Hilfsanforderung voraus**, nicht die volle Funktion: „Motor kann laufen“, Art `erreichbar`, 0 Punkte (`{ "id": "laeuft", "art": "erreichbar", "ausdruck": "rechts(M1)", "punkte": 0, "kategorie": "funktion", "text": "Der Motor M1 kann laufen." }`). Sonst gilt „S0 schaltet ab“ auch, wenn nie etwas läuft; setzt sie dagegen die volle Funktion voraus, kosten Punktverluste der Funktion auch richtige Sicherheitspunkte.
2. **Funktionsanforderungen „X schaltet Y ein“ setzen eine Anforderung voraus, die ein dauernd eingeschaltetes Y verletzt**; im Beispiel in `format.md` setzt „einschalten“ „ausschalten“ voraus. Sonst bekommt ein Plan, in dem Q1 dauernd erregt ist, Punkte für „S1 schaltet Q1 ein“.

Die Id `stabil` ist für die eingebaute Anforderung reserviert (Schwingen).

## Bedingung muss eintreten (Wissen, keine Pflicht)

Eine `immer`-Anforderung der Form `A -> B` zählt nur, wenn `A` im Plan irgendwann eintritt; sonst ist sie „nicht angerechnet“ („Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung nie vor.“). Die Musterlösung muss jede Bedingung herbeiführen können, sonst bekommt sie nicht die volle Punktzahl, und `elektro_stromlaufplan_pruefen` meldet es. Hilfsanforderungen bleiben nötig, weil Bedingungen wie „S0 gedrückt“ auch in einem untätigen Plan eintreten.

## Zeitrelais

Der Ablauf einer Verzögerung ist ein Ereignis; `steigt(K1)` ist der Augenblick, in dem ein anzugverzögertes Relais umschaltet, `faellt(K1)` der, in dem ein abfallverzögertes abfällt. **Anforderungen dürfen nicht davon abhängen, welches von zwei gleichzeitig gestarteten Zeitrelais zuerst abläuft**: Die Bewertung lässt sie in beiden Reihenfolgen ablaufen, auch wenn K1 3 s und K2 5 s hat. Ein Plan, der nur richtig ist, weil 3 s vor 5 s ablaufen, verliert Punkte, auch die Musterlösung; dann meldet die Prüfung, dass sie nicht die volle Punktzahl erreicht. Formuliere solche Abläufe so, dass jede Reihenfolge stimmt, oder lass die Zeitfolge nach einem Zeitrelais eine Folge von Schützen auslösen. Die Sekunden prüfen die Formregel `zeitrelais`, wenn die Aufgabe `zeit` nennt, und `zeitablauf` (`zeit.md`). Bewertet die Aufgabe beides für dasselbe Relais, kann eine falsche Zeit an der Spule beide Punkte kosten, die der Formregel und die des Ablaufs; sag das der Lehrkraft.

## Wettlauf

Schalten mehrere Geräte im selben Schritt und nimmt das Schalten des einen einem anderen den Grund, steht nicht fest, was geschieht (`format.md`, „Simulationsmodell“). Eine Anforderung der Art `immer` kann dann an einem einzelnen der möglichen Verläufe scheitern. Verliert die Musterlösung dadurch Punkte, meldet es die Prüfung der Aufgabe, und `elektro_stromlaufplan_bewerten` zeigt den Ablauf mit der Reihenfolge, an der es liegt. Leg der Lehrkraft dieses Gegenbeispiel in Worten vor; sie entscheidet, ob die Musterlösung geändert wird, die Anforderung, oder ob der Punktverlust für Pläne dieser Art so bleiben soll (dann braucht die Aufgabe eine Musterlösung ohne ihn).

## Schutzorgane in der Aufgabe

Die Bewertung löst nur Schutzorgane der Aufgabe von Hand aus. **Nenne in `betriebsmittel` jedes Schutzorgan, von dessen Auslösen eine Anforderung spricht**, meist das Motorschutzrelais („löst F2 aus, fällt Q1 ab“), auch ein Schutzorgan, dessen Hilfskontakt etwas schaltet (eine Störmeldeleuchte an 97-98). Ein Schutzorgan, das die Aufgabe nicht nennt (im Beispiel in `format.md` die Steuersicherung F1), wird mitsimuliert und löst nur bei einem Kurzschluss aus; was sein Auslösen von Hand bewirken würde, prüft keine Anforderung. Jedes genannte Schutzorgan ist eine Quelle der Suche (höchstens 10 zusammen), und Lernende müssen es mit genau diesem Kennzeichen zeichnen; nenne deshalb keines, von dem keine Anforderung spricht. Ob überhaupt ein Schutz da ist, prüfen `absicherung` und `motorschutz` ohne Eintrag in `betriebsmittel`.

Ein anderes Schutzorgan unter diesem Kennzeichen gilt als vorhanden, wenn es mit dem geforderten mindestens eine Schutzfunktion teilt (Kurzschluss oder Überlast): Motorschutzrelais und Motorschutzschalter entsprechen einander, ebenso Sicherung, Leitungsschutzschalter und Motorschutzschalter. Motorschutzrelais und Sicherung haben nichts gemeinsam: Die Sicherung statt des Relais fehlt, und jede Anforderung, die es nennt, ist verletzt. Bei allen anderen Arten gibt es keine Entsprechung; ein Schalter statt des Tasters fehlt immer.

**Die Aufgabe muss sagen, was ein entsprechendes Gerät wert ist**, sonst weist die Prüfung sie ab. Was du vorschlägst, steht im Skill, „Schutz im Aufgabentext und in der Bewertung“:

| Entscheidung der Lehrkraft | Aufgabe |
|---|---|
| gleich richtig, volle Punkte | jede entsprechende Art in `auch_zulaessig` am Betriebsmittel, etwa `["motorschutzschalter"]` beim Motorschutzrelais |
| mit Abzug | eine Formzeile mit `"regel": "geraeteart"` und mindestens 1 Punkt, `setzt_voraus` wie bei den anderen Formzeilen |

- **Beurteilt wird das gezeichnete Gerät.** „Löst F2 aus, fällt Q1 ab“ ist mit einem Motorschutzschalter nur erfüllt, wenn sein Hilfskontakt im Steuerstromkreis liegt, und zwar ein **Schließer** (13-14): Er ist zu, solange der Schalter eingeschaltet ist. Wer nur das Symbol tauscht und den Öffner 95-96 des Relais stehen lässt, dessen Schütz zieht nie an. „Löst F2 aus, steht M1“ erfüllt der Motorschutzschalter dagegen von selbst. Verlangt der Text nur, dass der Motor steht, schreib die Anforderung am Motor, nicht am Schütz. Eine Schutzfunktion, die dem gezeichneten Gerät fehlt, bewerten `absicherung` und `motorschutz`.
- **Wie viel der Abzug ausmacht:** Ein anderes Gerät ist ein Verstoß und kostet einen Punkt, auch wenn die Zeile mehr Punkte hat. Soll die Verwechslung leichter wiegen, bekommen die übrigen Zeilen mehr Punkte; schwerer wiegen als ein Punkt kann sie nicht, denn eine Formzeile kann nicht Voraussetzung anderer Zeilen sein.
- Zusammen mit `auch_zulaessig` sind die dort genannten Geräte kein Verstoß.

## Gegenproben

Eine **Gegenprobe** ist ein gespeicherter Plan, den die Aufgabe richtig beurteilen muss. Sie ist der Nachweis, dass die Anforderungen das Gewünschte finden, und in der STACK-Frage zugleich ein Testfall. Du schreibst sie in `gegenproben` (`{ "name": "ohne Selbsthaltung", "schaltung": { "bauteile": [ … ], "leitungen": [ … ] } }`); der Editor bearbeitet sie nicht. Hat die Lehrkraft für eine Gegenprobe Punkte festgelegt, trägst du sie als `punkte` ein; `elektro_stromlaufplan_pruefen` meldet jede, die andere Punkte bekommt. Erfinde keine Soll-Punkte.

Eine gute Gegenprobe ist die Musterlösung mit **genau einem** typischen Fehler von Lernenden: Kopiere die Musterlösung (mit denselben Ids) und nimm ein Bauteil, eine Leitung oder eine Bezeichnung weg oder ändere sie. Dann verletzt sie die Zeile, die den Fehler finden soll, und sonst nur, was daraus folgt. Beispiel „ohne Selbsthaltung“ zur Aufgabe in `format.md`: die Musterlösung ohne den Schließer B13 und ohne die Leitungen W18 und W20; sie bekommt 22 von 25 Punkten, nur „Q1 bleibt eingeschaltet“ ist verletzt (Ablauf: S1 drücken, S1 loslassen, Q1 fällt ab). Viele Fehler verletzen mehrere Zeilen zugleich: In derselben Aufgabe kostet der Aus-Taster als Schließer Einschalten, Halten, Ausschalten und „Aus als Öffner“ (6 von 25), ein dauernd erregtes Schütz Ausschalten, „nur auf Befehl“ und die Absicherung (5 von 25).

Lege an:

- mindestens **einen zweiten richtigen Plan** mit anderem Aufbau als die Musterlösung (andere Spalten, die Selbsthaltung über einen anderen Hilfskontakt, die Meldeleuchte an anderer Stelle); er muss die volle Punktzahl bekommen,
- je Sicherheitsanforderung **einen gefährlichen Plan**, der sie verletzt: Bewertet `elektro_stromlaufplan_bewerten` einen gefährlichen Plan mit vielen Punkten, ist das ein Befund über das Schema, kein Grund, die Gegenprobe zu ändern: Der Sicherheitsanforderung fehlt Gewicht oder eine Voraussetzung. Zeig der Lehrkraft den Plan mit den Punkten als Gegenprobe, bevor du Gewichte änderst. Beispiele: Aus-Taster als Schließer, eine fehlende Verriegelung, ein überbrückter Pol am Hauptkontakt, ein Schütz, das dauernd erregt ist, der Motor direkt am Netz,
- lässt der Aufgabentext richtige Pläne zu, die sich **verschieden verhalten**, je einen davon; keine Anforderung darf mehr verlangen als der Text,
- je Formregel mit Punkten einen Plan mit einem Verstoß (Steuerstromkreis ohne Sicherung, 13-14 am Öffner, ein falscher Kennbuchstabe),
- auf Wunsch einen **flatternden Plan** (ein Schütz schaltet sich über seinen eigenen Öffner ab); er bekommt 0 Punkte.

Fertig, wenn `elektro_stromlaufplan_bewerten` für jede Gegenprobe die Zeile verletzt meldet, die sie zeigen soll, jede weitere verletzte Zeile eine Folge desselben Fehlers ist, die du der Lehrkraft in einem Satz erklären kannst, und der zweite richtige Plan die volle Punktzahl bekommt. Ein anderes Ergebnis heißt, die Anforderung oder die Gegenprobe ist falsch; behebe das, bevor du die Aufgabe prüfst. Erreicht die Musterlösung nicht die volle Punktzahl, fragst du die Lehrkraft (Entscheidung 9 im Skill).
