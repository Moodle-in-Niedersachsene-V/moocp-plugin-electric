# 0004 Alles bleibt am Einsatzort

Status: gilt.

## Entscheidung

Eine Logikaufgabe steckt vollständig dort, wo sie eingesetzt ist, und nirgends sonst: in der STACK-Frage oder im Element einer Textseite, eines Textfelds oder der Beschreibung einer Aufgabe. Vollständig heißt: Ein- und Ausgänge, Ausgangsstellung, Musterlösung, Anforderungen, Gegenproben und Anzeige-Schalter. Lokal hält das Plugin nur Arbeitsdateien einer Sitzung. Wer eine Logikaufgabe an zwei Orten einsetzt, hat zwei unabhängige Kopien.

- **STACK-Frage:** Die vollständige Logikaufgabe steht in einem Teil, den nur Lehrkräfte sehen (Fragenvariablen; genaue Stelle per Messung, Ticket). Der Fragetext, den der Browser der Lernenden bekommt, enthält Musterlösung und Anforderungen nur, wenn `anzeige.musterloesung` bzw. `anzeige.feedback` sie freigeben. Die Musterlösung im allgemeinen Feedback zeigt Moodle nach den Überprüfungsoptionen.
- **Element:** Die vollständige Logikaufgabe steht als JSON in der HTML-Datei des Elements. Lernende können sie lesen, auch die Musterlösung bei ausgeschaltetem Knopf; Dateien im Dateibereich lassen sich auch ohne Verweis laden. Für Übungen ist das hingenommen. Der Skill sagt es der Lehrkraft und empfiehlt für Bewertungen den Test.

Gründe: Was zusammengehört, bleibt zusammen; niemand muss später zusammensuchen, welche Teile zu welcher Seite gehören. Moodle sichert und versioniert den Einsatzort ohnehin.

## Verworfen

Die Fragensammlung als einzige Ablage, aus der Elemente erzeugt werden (Teile einer Logikaufgabe lägen an zwei Stellen, und der Zusammenhang wäre nicht zu sehen). Eine Ablage im Arbeitsordner (nicht gesichert, nicht auf anderen Rechnern). Die Musterlösung bei ausgeschaltetem Knopf aus dem Element weglassen (sie fehlte beim späteren Bearbeiten). Eine versteckte Kopie der vollständigen Logikaufgabe im Fragetext (Lernende könnten im Test die Musterlösung lesen).
