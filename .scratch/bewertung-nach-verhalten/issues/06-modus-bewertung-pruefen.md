# 06 Modus „Bewertung prüfen“: Einzelfehler erklären, bevor die Lehrkraft urteilt

Status: ready-for-agent
Blocked by: 02

Abschnitt 6 der [Spec](../spec.md), ab dem dritten Punkt. Die Lehrkraft denkt beim Korrigieren oft in „Abzug je Fehler“ und setzt für eine Lösung mit einem einzigen Fehler ein Soll, das kein Schema erfüllen kann. Der Modus sagt ihr deshalb an der Lösung, was die Punkte bedeuten, und gibt der KI mit, um welche Lösungen es geht.

## Auftrag

**`web/logik/editor/editor.js`, `editor.css`**

- Unter dem Urteil (`zeichneUrteil`) steht bei jeder Lösung, deren Bericht eine Korrektur hat (`seite.rueckmeldung.bericht.korrektur`; Probelösung oder eigene Lösung), dieser Text, fest und ohne Klick, optisch als Erklärung und nicht als Fehler:

  „Diese Lösung hat genau einen Fehler. Die Punkte zeigen, was die Schaltung damit noch leistet, nicht wie nah sie an der Musterlösung ist. Mehr Punkte kann die Bewertung dafür nicht geben. In einer Prüfung siehst du den Fehler beim Nachbewerten und kannst Teilpunkte selbst eintragen.“

  Solange die Bewertung läuft oder die Lösung keine Korrektur hat, steht dort nichts, und nichts springt (fester Platz oder Platz unterhalb der Felder).
- Die Felder des Urteils und ihre Regeln (`web/logik/editor/bewertung-pruefen.js`: „Punkte passen“, „Sollte N Punkte bekommen“, Grund, Gültigkeit, Gedächtnis über Gegenproben mit `punkte`) bleiben unverändert.
- Der Kasten „Nur ein Fehler“ rechts kommt aus Ticket 02; hier ist nur zu prüfen, dass er im Modus erscheint.

**`web/logik/editor/bewertung.html`**

- Die Hilfe „So geht es“ bekommt nach dem ersten Absatz: „Punkte gibt es für das, was eine Schaltung tut. Ein kleiner Fehler kann deshalb viele Punkte kosten, wenn danach wenig läuft; die Bewertung nennt ihn dann unter ‚Nur ein Fehler‘.“

**Ergebnis an die KI**

- Mit „Fertig“ trägt jede Lösung im Ergebnis zusätzlich `korrektur` (der Text aus dem Bericht) oder nichts (`ergebnis` in `bewertung-pruefen.js`, `BewertungPruefenErgebnis` in `lib/features/logik/domain/bewertung_pruefen.dart`).
- `elektro_logik_editor_lesen` nennt bei einer abweichenden Lösung mit Korrektur eine Zeile mehr: „Einzelfehler: <Text>. Liegt das Soll über den Punkten, kann das Schema es nicht erfüllen (siehe Skill).“ (`lib/features/logik/mcp/logik_werkzeuge.dart`).

**Tests**

- `test/logik/bewertung_pruefen_test.dart`: Ergebnis mit und ohne `korrektur` wird gelesen; die Antwort des Werkzeugs nennt die Zeile nur bei abweichenden Lösungen mit Korrektur.
- Editor ohne Browser (wie die bestehenden Editor-Tests): Der Erklärtext steht bei einer Lösung mit Korrektur und fehlt bei einer Teillösung ohne.

**Doku**

- `docs/design.md`, Abschnitt „Modus „Bewertung prüfen““ (Aufbau der Seite: Urteil; Ergebnis) und die Zeile zu `elektro_logik_editor_lesen` in der Tabelle der Werkzeuge.
- `README.md`, wo es den Modus beschreibt; ein Bildschirmfoto, das den Bereich des Urteils zeigt, wird neu erzeugt (`docs/images/quelle/`), sonst im Kommentar vermerken, dass es fehlt.
- `CHANGELOG.md`: eine Zeile.

## Akzeptanz

- Durchgang als Lehrkraft mit dem Prüfbeispiel der Spec (`elektro_logik_bewertung_pruefen`): Die Einzelfehler-Probelösungen zeigen rechts „Nur ein Fehler“ und unter dem Urteil den Erklärtext, die Teillösung nicht; Tastatur und Tab-Reihenfolge unverändert. Kannst du den Browser nicht bedienen, steht im Kommentar des Tickets, was ungeprüft ist.
- Formatter, Analyzer, Tests grün.
