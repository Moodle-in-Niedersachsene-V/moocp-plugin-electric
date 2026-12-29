# 0004 Alles bleibt am Einsatzort

Status: gilt.

## Entscheidung

Eine Logikaufgabe (ebenso eine Stromlaufplanaufgabe) steckt vollständig dort, wo sie eingesetzt ist, und nirgends sonst: in der STACK-Frage oder im Element einer Textseite, eines Textfelds oder der Beschreibung einer Aufgabe. Vollständig heißt: Ein- und Ausgänge, Ausgangsstellung, Musterlösung, Anforderungen, Gegenproben und Anzeige-Schalter. Lokal hält das Plugin nur Arbeitsdateien einer Sitzung. Wer eine Logikaufgabe an zwei Orten einsetzt, hat zwei unabhängige Kopien.

- **STACK-Frage:** Die vollständige Logikaufgabe steht als JSON in einem Kommentar `/* … */` in den Fragenvariablen. Damit kein `*/` im JSON den Kommentar beendet, schreibt das Plugin jedes `/` in Zeichenketten als `\/` und das `*` nach einem solchen `\/` als `\u002a` (beides gültiges JSON); Maxima verschachtelt Kommentare, ein `/*` im Text öffnete sonst einen zweiten. Der Fragetext, den der Browser der Lernenden bekommt, enthält Musterlösung und Anforderungen nur, wenn `anzeige.musterloesung` bzw. `anzeige.feedback` sie freigeben. Die Musterlösung im allgemeinen Feedback zeigt Moodle nach den Überprüfungsoptionen.
- **Element:** Die vollständige Logikaufgabe steht als JSON in der HTML-Datei des Elements. Lernende können sie lesen, auch die Musterlösung bei ausgeschaltetem Knopf; Dateien im Dateibereich lassen sich auch ohne Verweis laden. Für Übungen ist das hingenommen. Der Skill sagt es der Lehrkraft und empfiehlt für Bewertungen den Test.

Daneben trägt jede Aufgabe die Nummer ihrer Engine und „Abgaben ab“, getrennt vom JSON der Aufgabe ([ADR 0031](0031-engine-nummer-und-austausch.md)).

Gründe: Was zusammengehört, bleibt zusammen; niemand muss später zusammensuchen, welche Teile zu welcher Seite gehören. Moodle sichert und versioniert den Einsatzort ohnehin.

Gründe für den Kommentar in den Fragenvariablen (gemessen): Er übersteht Import, Export, neue Version und Kurssicherung zeichengleich, und moocp liefert ihn beim Lesen der Frage. Fragenvariablen rechnet STACK nur auf dem Server, sie erreichen den Browser nicht. Maxima überliest den Kommentar, er kostet also keine Rechenzeit, und er wird nicht zu jedem Versuch gespeichert.

## Verworfen

Die Fragensammlung als einzige Ablage, aus der Elemente erzeugt werden (Teile einer Logikaufgabe lägen an zwei Stellen, und der Zusammenhang wäre nicht zu sehen). Eine Ablage im Arbeitsordner (nicht gesichert, nicht auf anderen Rechnern). Die Musterlösung bei ausgeschaltetem Knopf aus dem Element weglassen (sie fehlte beim späteren Bearbeiten). Eine versteckte Kopie der vollständigen Logikaufgabe im Fragetext (Lernende könnten im Test die Musterlösung lesen) Eine Zeichenkettenvariable in den Fragenvariablen (Maxima wertet sie bei jedem Versuch aus). Die Fragennotiz (STACK speichert sie zu jedem Versuch; sie ist für eine kurze Unterscheidung der Varianten gedacht). Die Beschreibung eines Testfalls (Moodle kürzt sie, gemessen auf 231 Zeichen).
