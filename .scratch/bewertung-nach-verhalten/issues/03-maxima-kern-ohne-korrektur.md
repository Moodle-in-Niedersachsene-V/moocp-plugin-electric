# 03 Maxima-Kern und Übersetzung: Korrektur und `betrifft` entfernen

Status: ready-for-agent
Blocked by: 02

Abschnitte 1 und 2 (letzter Punkt) der [Spec](../spec.md). Der Maxima-Kern rechnet danach nur noch die Bewertung nach Verhalten, bitgleich mit dem JS-Kern.

## Auftrag

**`web/logik/kern/logo-kern.mac`**

- `lk_bewerte(aufgabe, antwort)` nimmt genau `[bl, aus]`. Es entfallen: `lk_anwende`, `lk_kegel`, `lk_ort`, `lk_korrektur`, `lk_mit_hinweis`, `lk_hinweise`, `lk_suche` und der vierte Eintrag des Ergebnisses.
- Eine Anforderung ist `[typ, f, punkte, voraus, bed]`; der Eintrag `betrifft` entfällt.
- Kopfkommentar und Abschnittskommentare beschreiben den neuen Stand.

**`lib/features/logik/data/maxima_uebersetzung.dart`**

- Die Anforderungsliste ohne `betrifft`; die Meldung „betrifft nennt … kein Eingang“ entfällt.
- Die Antwort ohne den Parameter `hinweis`.

**Tests und Vergleichsdaten**

- `test/logik/kern_vergleich_test.dart`, `orakel_test.dart`, `maxima_uebersetzung_test.dart`, `test/support/` (Aufruf von Maxima, Bericht aus Maxima, Zufallsaufgaben) und die Dateien unter `test/logik/vergleich/` (`*.maxima.txt`, `aufgabe.stack.xml`, Berichte) folgen dem neuen Aufbau. Wie die Vergleichsdaten entstehen, steht im Test, der sie liest; erzeuge sie auf demselben Weg neu, statt sie von Hand zu ändern.
- Der Vergleich „JS-Kern und Maxima-Kern liefern bitgleich dasselbe“ gilt weiter für jede Aufgabe und jede Antwort ohne Einschränkung.

**Doku**

- `docs/design.md`, Abschnitt „JavaScript und Dart“: Die beiden Kerne teilen die Bewertung nach Verhalten; die Suche nach dem Einzelfehler gibt es nur im JS-Kern. Der Absatz zur vollen Suche in Maxima (`lk_suche`) entfällt.
- `GLOSSARY.md`, **Prüfkern**: passt dazu.
- `README.md`, Entwicklerhandbuch: der Satz zu den Tests mit Maxima (kein Vergleich von Hinweis und Korrektursuche mehr).
- `CHANGELOG.md`: eine Zeile.

## Akzeptanz

- `rg "betrifft|hinweis|kegel|lk_suche|lk_anwende" web/logik/kern/logo-kern.mac lib/features/logik/data/maxima_uebersetzung.dart` findet nichts.
- Tests mit dem Tag `maxima` grün auf einem Rechner mit Maxima; läuft Maxima bei dir nicht, steht das im Kommentar des Tickets, und das Ticket bleibt offen für den Lauf.
- Formatter, Analyzer, übrige Tests grün.
