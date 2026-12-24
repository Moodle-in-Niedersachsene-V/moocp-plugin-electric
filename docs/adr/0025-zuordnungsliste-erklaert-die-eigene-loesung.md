# 0025 Zuordnungsliste als Erklärung der eigenen Lösung

Status: gilt.

Zu einer Steuerung mit Kleinsteuerung gehört die Zuordnungsliste: je Ein- und Ausgang das Betriebsmittel, sein Schaltverhalten und ein Kommentar. Sie ist Unterrichtsstoff und soll bewertet werden können. Lernende belegen die Klemmen frei; keine Belegung ist die einzig richtige.

## Entscheidung

**Die Liste ist eine Erklärung der eigenen Lösung.** Die Formregel `zuordnung` ([ADR 0013](0013-formregeln-mit-eigenen-punkten.md)) prüft sie nur gegen Verdrahtung und Programm desselben Plans, nie gegen die Musterlösung, die Vorgabe oder eine andere Liste. Ob die Belegung zum Ziel führt, entscheiden die Anforderungen nach Verhalten.

**Was mit der Verdrahtung übereinstimmt.** Zu jeder Klemme betrachtet der Kern die Kontakte, Schutzorgane und Ausgänge, die auf einem einfachen Weg zwischen der Klemme und irgendeiner Schiene liegen (gleich welcher Leiter; ein Weg nutzt keine Stelle zweimal).

- **Eingang:** angeschlossen ist er, wenn er selbst an einer Schiene liegt oder ein solcher Weg zu ihm führt. **Pflicht** in der Liste sind die Geräte mit einem Kontakt am Ende des Wegs an der Klemme; weiter vorn in einer Reihe liegende dürfen dazu genannt werden. Liegt an der Klemme selbst kein nennbares Gerät, muss eines der weiter vorn liegenden genannt sein.
- **Ausgang:** Er schaltet die Verbraucher (Spulen, Leuchten, Motoren, Versorgung eines Bauteils mit Innenleben), deren Netz nur über den Ausgang und nicht dauernd an einer Schiene liegt. Pflicht sind die Verbraucher direkt an einer Klemme des Ausgangs; hinter einem weiteren Kontakt, etwa dem Öffner einer Verriegelung, dürfen sie genannt werden, und liegt keiner direkt an, muss einer davon genannt sein.
- **Geräte ohne Kennzeichen** lassen sich nicht nennen und zählen nicht.

**Schaltverhalten nur bei Eingängen.** Sind alle Kontakte des Geräts an diesem Eingang Schließer oder alle Öffner, muss die Liste das sagen. Gemischte Kontakte und Hauptpole eines Schutzorgans lassen sich nicht entscheiden; dann zählt jede Angabe. Ein Ausgang hat kein Schaltverhalten: Ein Relaisausgang ist ein Schließer, und kein Plan könnte der Angabe widersprechen.

**Was ein Verstoß ist.** Ein Gerät, das an der Klemme nicht angeschlossen ist, das es im Plan nicht gibt oder das doppelt steht; ein Pflichtgerät, das fehlt; ein falsches oder fehlendes Schaltverhalten; eine Klemme, die das Programm verwendet, aber nicht verdrahtet ist. Angeschlossen und genannt, im Programm aber unbenutzt, ist kein Verstoß. Zeilen ohne Betriebsmittel werden nie beurteilt.

**Der Kommentar wird nie gelesen.** Er ist freier Text, steht in keinem Satz der Rückmeldung und ändert den Fingerabdruck nicht ([ADR 0019](0019-ans1-ist-ein-fingerabdruck.md)).

**Vorgegebene Zeilen sind gesperrt, soweit ausgefüllt.** Mit „Vorgabe sperren“ lassen sich die Zeilen der Vorgabe nicht löschen und ihre ausgefüllten Felder nicht ändern; leere Felder füllen Lernende aus, und eigene Zeilen kommen dazu. So kann die Lehrkraft die Liste leer lassen, teilweise vorbelegen oder ganz vorgeben, ohne ein eigenes Feld der Aufgabe. Durchgesetzt wird das vom Editor; die Bewertung liest die Sperre nie.

**Die Musterlösung braucht eine stimmige Liste nur, wenn die Aufgabe sie bewertet.**

## Gründe

- Lernende belegen die Klemmen frei. Ein Vergleich mit einer Musterliste bestrafte jede andere, ebenso richtige Belegung.
- Ob die Liste zu Verdrahtung und Programm passt, ist eine Tatsache des Plans, so eindeutig wie jede andere Formregel.
- Freier Text lässt sich nicht nach Regeln beurteilen; er bleibt außerhalb der Punkte und der Sätze, die die KI oder andere Lernende lesen.

## Verworfen

- **Vergleich mit der Liste der Musterlösung** (gleiche Adresse, gleicher Kommentar): verwirft jede andere Belegung; dieselbe Begründung wie in ADR 0013.
- **Die Liste in den Daten des Programms** (`inneres`): Das Feld ist genau die Schaltung der Logikaufgabe, der Editor der Logikaufgabe schreibt es als Ganzes.
- **Eine Tabelle des Plans, nach Bauteilkennung geschlüsselt, mehrere Geräte in einer Zelle, Bauteilkennungen statt Kennzeichen:** Das Feld am Bauteil mit einer Zeile je Adresse und Gerät übersteht Kopieren und Laden, und Lernende denken in Kennzeichen.
- **Die ganze Reihe vor einem Eingang zur Pflicht machen:** Ein vorgeschalteter Schutzkontakt oder ein gemeinsamer Aus-Taster wäre in jeder Zeile nachzutragen.
- **Ein Schaltverhalten für Ausgänge:** nicht widerlegbar.

## Grenzen

- Geprüft wird, dass die Liste zum eigenen Plan passt, nicht, dass die Belegung sinnvoll ist.
- Nur das Gerät zählt, nicht welcher seiner Kontakte an der Klemme liegt.
- Ein Fehler kann zwei Punkte kosten (falsches Gerät genannt, verdrahtetes fehlt). Strenger als eine Lehrkraft ist hingenommen, großzügiger nicht ([ADR 0009](0009-punkte-nur-nach-verhalten.md)).
- Die Namen im Programm kommen aus der Liste; Lernende können sie im Editor der Logikaufgabe überschreiben, und die Bewertung liest sie nicht.
