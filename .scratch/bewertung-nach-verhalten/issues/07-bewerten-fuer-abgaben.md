# 07 `elektro_logik_bewerten` bewertet auch eine Abgabe von Lernenden

Status: resolved
Blocked by: 02

Abschnitt 8 der [Spec](../spec.md). Teilpunkte für einen Einzelfehler vergibt die Lehrkraft ([ADR 0009](../../../docs/adr/0009-punkte-nur-nach-verhalten.md)). Dafür muss sich jede Schaltung, die Lernende abgeben können, mit demselben Ergebnis wie in der STACK-Frage bewerten lassen, auch außerhalb des Editors. Heute weist das Werkzeug eine Schaltung mit Ein- oder Ausgängen ab, die die Aufgabe nicht hat, obwohl die Frage sie bewertet.

## Auftrag

- `elektro_logik_bewerten` (`lib/features/logik/mcp/logik_werkzeuge.dart`) bekommt den optionalen Parameter `abgabe` (Wahrheitswert, Vorgabe `false`). Beschreibung für die KI: „`true`, wenn die Schaltung die Lösung einer oder eines Lernenden ist: Ein- und Ausgänge, die die Aufgabe nicht hat, sind dann erlaubt und werden wie in der Testfrage bewertet. Ohne den Parameter ist so eine Schaltung ein Fehler.“
- Der Weg bis zum Kern: `Bewertung.bewerte` und `Pruefkern.bewerte` (`lib/features/logik/domain/`), `JsPruefkern` und `kern_klebstoff.dart` (`lib/features/logik/data/`) reichen den Schalter an `LogoPruef.bericht(…, fremde)` durch. Alle anderen Aufrufer (Prüfung der Aufgabe, Gegenproben, Probelösungen) bleiben bei `false`.
- Die Schaltung darf alles tragen, was der Editor der Lernenden ablegt: Positionen (`x`, `y`), `einstellungen`, Eingangsbausteine. Prüfe `Schaltung.ausJson` und den Weg in den Kern darauf; was die Bewertung nicht braucht, wird überlesen.
- Die Beschreibung des Werkzeugs nennt, was der Bericht enthält: Punkte, je Anforderung erfüllt oder nicht mit kürzestem Gegenbeispiel, und einen Einzelfehler, wenn die Schaltung nach einer einzigen Änderung die volle Punktzahl erreicht. Der Satz „Ändert nichts und liest nichts aus Moodle.“ bleibt.
- Das Werkzeug liest weiterhin keine Datei und nichts aus Moodle; die Schaltung kommt nur als Parameter.

## Tests

- `test/logik/werkzeuge_test.dart`: eine Schaltung mit einem Eingang und einem Ausgang, die die Aufgabe nicht hat, ohne `abgabe` (Fehler mit Grund wie bisher) und mit `abgabe: true` (Bericht; dieselben Punkte wie `LogoPruef.auswerter` für diese Schaltung, vgl. `fremde_ein_ausgaenge_test.dart`).
- Ein Stand, wie ihn der Schülereditor exportiert (mit Positionen und `einstellungen`), wird mit `abgabe: true` bewertet.
- Mit `abgabe: true` und einem Einzelfehler nennt die Antwort die Zeile „Einzelfehler: …“.

## Doku

- `docs/design.md`: Zeile `elektro_logik_bewerten` in der Tabelle der Werkzeuge; ein Satz unter „Fremde Ein- und Ausgänge“.
- `CHANGELOG.md`: eine Zeile.
- Den Skill ändert Ticket 08.

## Akzeptanz

- Formatter, Analyzer, Tests grün.
- `docs/requirements.md` bleibt wahr: Das Plugin liest keine Abgaben und keine Versuche.

## Comments

Umgesetzt wie im Auftrag. `abgabe` geht als benannter Parameter durch `Bewertung.bewerte`, `Pruefkern.bewerte`, `JsPruefkern` und `kern_klebstoff.dart` (dort `fremde`) bis `LogoPruef.bericht`; alle anderen Aufrufer bleiben bei `false`. `Schaltung.ausJson` liest nur bekannte Felder, `x`, `y` und `einstellungen` waren schon unkritisch, der Test mit Positionen, Eingangsbausteinen und `einstellungen` belegt das. Tests in `test/logik/werkzeuge_test.dart` (Gruppe „Abgabe von Lernenden“): ohne `abgabe` Fehler, mit `abgabe` dieselben Punkte wie `bewerteListe` der Frage, Editorstand, Einzelfehler-Zeile. Doku: `docs/design.md` (Tabelle, ein Satz), CHANGELOG. Skill und README: Ticket 08.
