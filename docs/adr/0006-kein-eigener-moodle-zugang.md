# 0006 Kein eigener Zugang zu Moodle

Status: gilt.

## Entscheidung

Das Plugin hat keinen eigenen Zugang zu Moodle und meldet keine Zusatzadressen an (moocp E36). Alles läuft über die eingebauten Werkzeuge von moocp, auf zwei Wegen:

- **Die KI ruft sie auf**, wenn eine Aufgabe entsteht oder sich ihr Inhalt ändert. Das Plugin erzeugt Dateien im eigenen Unterordner des Arbeitsordners (STACK-XML, Element-HTML) und liest Dateien, die moocp beim Lesen eines Einsatzorts dort abgelegt hat. Element-Dateien schreibt es in `dateien/` eines Ordners im Arbeitsordner, den moocp gelesen oder die KI vorbereitet hat, weil die KI in Claude Desktop keine Dateien kopieren kann; Pfade außerhalb des Arbeitsordners weist es ab. Nach Moodle bringt sie die KI (`fragen_importieren`, `fragen_version_importieren`, `stack_testen`, `aendern`).
- **Das Plugin ruft sie selbst auf** (`POST /v1/werkzeug`, moocp E35), wenn es die Engine vorhandener Aufgaben prüft oder austauscht ([ADR 0031](0031-engine-nummer-und-austausch.md)), und nur dort. Es sind viele gleiche Schritte ohne inhaltliche Entscheidung; über die KI kosteten sie je Aufgabe mehrere Aufrufe, und jeder wäre eine Gelegenheit für Fehler. Erlaubt ist eine feste Liste: Kurs, Aktivitäten, Fragen und Aufbau von Tests lesen, Aktivitäten ändern, neue Frageversionen einspielen.

**Das Plugin liest keine Abgaben, keine Versuche und keine Daten von Teilnehmenden**, auf keinem der Wege.

Gründe: Freigabe, Prüfung auf Namen, Rücklesen, Schutzdienst-Behandlung und Protokoll von moocp gelten auf beiden Wegen ohne eigenen Code; im Protokoll steht das Plugin als Aufrufer; die Zustimmung zum Plugin enthält keine Zusatzadressen.

## Verworfen

- **Zusatzadressen für eigene Formulare oder schnelleres Lesen:** STACK-Fragen mit Code lassen sich auf geschützten Instanzen ohnehin nur importieren, und das Rücklesen und Prüfen müsste das Plugin nachbauen.
- **Auch das Anlegen und Ändern einer Aufgabe über eigene Aufrufe:** Dort plant die KI die Schritte ohnehin mit der Lehrkraft, wählt den Ort und schreibt den Text darum; das Plugin gewönne nichts.
- **Den Erfolg eines Schreibvorgangs aus den Antworttexten von moocp lesen:** Sie sind für die KI geschrieben und können sich ändern. Ob etwas geschrieben ist, liest das Plugin an der Aufgabe selbst nach.
