# 09 Idee: Lösungen mit Einzelfehler im Bericht des Tests finden, ohne jeden Versuch zu öffnen

Status: needs-triage
Blocked by: 04

Nach der [Spec](../spec.md) sieht die Lehrkraft einen Einzelfehler, wenn sie den Versuch öffnet. In einer Prüfung mit einer Klasse muss sie dafür jeden Versuch unter der vollen Punktzahl öffnen. Schöner wäre, wenn der Bericht des Tests in Moodle die Versuche mit Einzelfehler kenntlich macht.

## Möglicher Weg

- Die Auswertung trägt ein weiteres Feld (0 kein Einzelfehler, 1 Einzelfehler, 2 Suche bei der Abgabe noch nicht fertig), das in den Hash eingeht. Die Frage sucht dann auch ohne `anzeige.feedback` (heute bleibt der Text dort leer, und es wird nichts gesucht).
- Der Rückmeldebaum der STACK-Frage bekommt dafür eigene Antwortnotizen (etwa `prt1-2-T` für „Einzelfehler“). Antwortnotizen sehen nur Lehrkräfte; sie stehen in der Antwortzusammenfassung der Testberichte und in der Auswertung von STACK.

## Offen, vor einer Umsetzung zu klären

- Ob die Antwortnotiz in den Berichten des Tests so erscheint, dass die Lehrkraft danach filtern oder sortieren kann. Das lässt sich nur in Moodle prüfen.
- Ob die Suche im Browser der Lernenden während einer Prüfung stört (Laufzeit bei großen Aufgaben, Messwerte aus Ticket 02).
- Ob der Entwickler das will: Es ist eine Erweiterung über den beschlossenen Stand hinaus.
