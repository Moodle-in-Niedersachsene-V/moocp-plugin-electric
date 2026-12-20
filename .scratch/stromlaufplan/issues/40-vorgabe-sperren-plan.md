# 40 „Vorgabe sperren“ im Plan-Editor

Status: ready-for-agent
Meilenstein: 4
Blocked by: 38, 33

## Ziel
Eine Aufgabe kann Teile der Vorgabe gegen Verschieben, Löschen und Umbeschriften sperren.

## Umfang
- Architektur, Abschnitt 7.5 (Plan-Editor); Spezifikation, Entscheidung 16; Format aus Abschnitt 1.2 (`vorgabe_gesperrt`) und Abschnitt 1.1 (`fest`).
- `web/stromlaufplan/editor/editor.js`, `web/stromlaufplan/editor/modell.js`: Startet eine Lernendenseite aus der Vorgabe und ist `vorgabe_gesperrt` wahr, erhält jedes Bauteil und jede Leitung der Vorgabe `fest: true`, im Stand gespeichert. Ein festes Teil lässt sich nicht verschieben, löschen, drehen oder umbeschriften; Leitungen dürfen an seinen Anschlüssen und auf einer festen Leitung enden. Beim Laden eines Stands (Datei, Zwischenablage) mit gesetzter Option: fehlt oder ändert sich ein gesperrtes Teil der Vorgabe, lehnt der Editor den Stand mit Meldung ab.
- `web/stromlaufplan/editor/erstellen.html`: Auswahlkästchen „Vorgabe sperren“ neben den `anzeige`-Schaltern.
- Die Bewertung liest `fest` nie (Sperren ist Hilfe für Lernende, kein Bewertungskriterium); `PlanPruef.fingerabdruck` ignoriert `fest`.

## Abnahme
- Browser-Checkliste (Planeditor): gesperrte Teile lassen sich nicht ändern, Anschließen geht, Laden eines veränderten Stands wird abgelehnt.
- Test in `test/stromlaufplan/modell_test.dart` ergänzt (`fest` beim Start, Verweigerung der Änderung).
- `einbettung_test.dart` bleibt grün; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
