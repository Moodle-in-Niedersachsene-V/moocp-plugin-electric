# 0005 Einsatzorte und Speichern

Status: gilt.

## Entscheidung

Erste Version: Frage in einem Test (STACK), Textseite, Textfeld, Beschreibung der Aktivität Aufgabe. Elemente folgen den Regeln von moocp für interaktive Elemente (moocp E22: eigene HTML-Datei, Rahmen `sandbox="allow-scripts"`).

Gespeichert wird nur im Test: STACK hält den Stand im Versuch. Für dauerhaftes Üben empfiehlt der Skill einen Test mit unbegrenzten Versuchen, „Jeder Versuch baut auf dem letzten auf“ und, wenn er zählen soll, „Bester Versuch“.

In einer Aufgabe gibt das Plugin den Stand nicht selbst ab: Der abgeschottete Rahmen kommt nicht an die Moodle-Sitzung, und moocp lässt keinen anderen Rahmen zu. Die Lehrkraft kann Export und Zwischenablage freigeben; die Lernenden geben ihren Stand dann von Hand als Datei oder Online-Text ab. Ein eigener Weg dafür wird nicht gebaut. Der Skill erklärt das bei der Beratung.

## Verworfen

Abgabe in der Aktivität Aufgabe per Skript (nur mit `allow-same-origin` oder einem Moodle-Plugin möglich; beides schließt moocp aus, E22 und E23). Ein eingebauter Ablauf „kopieren und als Online-Text abgeben“ (lohnt nicht; Zwischenablage und Export reichen der Lehrkraft). Wiki, Forum und Abschnitte in der ersten Version.
