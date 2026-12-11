# 0006 Kein eigener Zugang zu Moodle

Status: gilt.

## Entscheidung

Das Plugin liest und schreibt Moodle nicht selbst und meldet keine Zusatzadressen an (moocp E36). Es erzeugt Dateien im eigenen Unterordner des Arbeitsordners von moocp (STACK-XML, Element-HTML) und liest Dateien, die moocp beim Lesen eines Einsatzorts dort abgelegt hat. Element-Dateien schreibt es in `dateien/` eines Ordners im Arbeitsordner, den moocp gelesen oder die KI vorbereitet hat, weil die KI in Claude Desktop keine Dateien kopieren kann; Pfade außerhalb des Arbeitsordners weist es ab. In Moodle bringt sie die KI mit den eingebauten Werkzeugen von moocp (`fragen_importieren`, `fragen_version_importieren`, `stack_testen`, `aendern`).

Gründe: Freigabe, Rücklesen, Schutzdienst-Behandlung und Protokoll von moocp gelten ohne eigenen Code; die Zustimmung zum Plugin enthält keine Zusatzadressen; das Plugin berührt keine personenbezogenen Daten.

## Verworfen

Eingebaute Werkzeuge von moocp aus dem Plugin heraus aufrufen (möglich nach E35, aber ohne Gewinn, solange die KI die Schritte ohnehin plant und die Lehrkraft sie freigibt). Zusatzadressen für eigene Formulare (STACK-Fragen mit Code lassen sich auf geschützten Instanzen ohnehin nur importieren).
