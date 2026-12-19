# 01 Öffentliche Bibliothek `logik.dart`

Status: resolved

Teil der [Spec](../spec.md).

## Auftrag

`lib/logik.dart` exportiert Domänentypen, `JsPruefkern`, das Lesen der Aufgabe und neu das der Frage-Daten (Kennung, Schlüssel, Höchstpunkte) aus den Fragenvariablen sowie `rechneAbnahmeNach`: für `ans1`, `ans2`, `ans3` einer Antwort, ob `ans1` zur Schaltung aus `ans2` passt, ob `ans3` bestätigt ist (Kennzeichen vom JS-Kern, keine zweite Umsetzung) und der neu gerechnete Bericht. Unlesbares `ans1` oder `ans2` ist ein eigener Ausgang.

## Akzeptanz

- Rundlauf: erzeugte Frage, Fragenvariablen, Frage-Daten mit gleicher Aufgabe, Kennung, Schlüssel, Höchstpunkten.
- Die Antworten der Testfälle sind bestätigt und passen zu ihrer Schaltung; veränderter Hash, ein fremdes `ans1`, kaputtes JSON haben ihren eigenen Ausgang.
- Ein Test erreicht alles über `package:elektro/logik.dart` allein.
- Die Werkzeuge und `elektro_logik_bewerten` verhalten sich unverändert.
