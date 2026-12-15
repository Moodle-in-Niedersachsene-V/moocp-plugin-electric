# 04 STACK-Frage: Auswertung ohne „offen“, Warnleisten entfernen

Status: ready-for-agent
Blocked by: 02

Abschnitt 4 der [Spec](../spec.md). Seit Ticket 02 stehen die Punkte in Millisekunden fest; die Suche liefert nur noch eine Zeile der Rückmeldung. Eine Abgabe während der Suche darf deshalb nichts mehr kosten.

## Auftrag

**`web/logik/kern/logo-pruef.js`**

- `kennzeichen(schluessel, kennung, zahlen, punkte, text)` und `auswertungText(aufgabe, b, antwort, kennung, schluessel)`: Auswertung `punkte;z;text`, ohne `offen`.
- `auswerter(...).aendere(schaltung, schreibe)` mit `schreibe(antwortText, auswertung)`: Zu jeder Änderung geht sofort eine Auswertung mit den endgültigen Punkten hinaus. Wird die Suche im Budget fertig, ist es genau eine (mit der Zeile „Nur ein Fehler“, wenn es eine Korrektur gibt). Sonst zuerst die Auswertung ohne diese Zeile und nach dem Ende der Suche, wenn sie eine Korrektur gefunden hat, genau eine zweite mit ihr; findet sie keine, bleibt es bei der ersten. Eine neue Änderung verwirft die laufende Suche. Ohne `anzeige.feedback` bleibt der Text leer; dann wird nichts gesucht.

**`web/logik/kern/logo-abnahme.mac`**

- `lk_abnahme` liest `punkte;z;text` und prüft den Hash ohne `offen`. `lk_meldung_offen` entfällt. Weiterhin wird nichts aus dem Antwortfeld als Ausdruck ausgewertet.

**Dart**

- `lib/features/logik/data/kern_klebstoff.dart` (`auswertung`), `stack_vorlagen.dart` (Startcode: `schreibe` ohne `offen`, kein `warnleisten`, kein `auswertungLaeuft`), `stack_frage.dart` und `stack_bloecke.dart` (Testfälle, Rückmeldetexte, Kommentare) folgen dem neuen Format.

**`web/logik/editor/editor.js`, `editor.css`**

- Option `warnleisten`, `editor.auswertungLaeuft` und die beiden Leisten entfallen samt Stil und Kopfkommentar.

**Tests**

- `test/logik/abnahme_test.dart`, die Gruppe „Auswertung für die STACK-Frage“ in `korrektur_test.dart`, `stack_frage_test.dart`: neues Format; der Fall „Auswertung gehört nicht zur Schaltung“ bleibt (0 Punkte, „… konnte nicht bestätigt werden …“).
- Neu: Dauert die Suche länger als das Budget, tragen erste und zweite Auswertung dieselben Punkte; die erste hat einen gültigen Hash; nie geht eine Auswertung ohne Punkte hinaus.
- JS und Maxima rechnen denselben Hash (bestehender Vergleich, neues Format).

**Doku**

- `docs/adr/0008-bewertung-im-browser.md` beschreibt nach dem Ticket den geltenden Stand: Auswertung `punkte;z;text`, das Antwortfeld trägt zu jedem Zeitpunkt die endgültigen Punkte, keine offene Auswertung, keine Warnleisten. Gründe und Verworfenes bleiben nur, soweit sie noch gelten (die Bewertung allein ist in Maxima für große Aufgaben zu langsam; die Abgabe lässt sich nicht abfangen).
- `docs/design.md`, Abschnitt „Bewertung in der STACK-Frage“: neu nach diesem Ticket; der Absatz „Warnleisten“ entfällt. „Nachbewerten“ bleibt und nennt den Kasten „Nur ein Fehler“.
- `GLOSSARY.md`: **Auswertung** (Punkte, Rückmeldung, Hash) und **Nachbewerten** (nötig bei einer nicht bestätigten Auswertung; möglich immer, etwa für Teilpunkte bei einem Einzelfehler).
- `README.md`, Benutzerhandbuch: der Abschnitt, nach dem die Lehrkraft Versuche „an den 0 Punkten“ findet, beschreibt nur noch die nicht bestätigte Auswertung; Nachbewerten nennt den Kasten „Nur ein Fehler“ und „Bewertung überschreiben“ für Teilpunkte. `docs/requirements.md`: wo es die offene Auswertung nennt.
- `CHANGELOG.md`: eine Zeile.

## Akzeptanz

- `rg -i "offen = 1|lk_meldung_offen|warnleist|auswertungLaeuft"` findet außerhalb von `docs/adr/0009…` und `.scratch/` nichts.
- Formatter, Analyzer, Tests grün (mit `maxima`, sonst im Kommentar vermerken).
- Im Kommentar des Tickets steht, was sich nur in Moodle zeigt und offen ist: eine neu erzeugte Frage im Testkurs einspielen, `stack_testen`, eine Lösung abgeben, den Versuch als Lehrkraft öffnen. Das macht der Entwickler.
