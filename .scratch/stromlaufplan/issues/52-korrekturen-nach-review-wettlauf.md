# 52 Korrekturen nach dem Review des Wettlaufs

Status: resolved

Teil der [Spec](../spec.md).

## Was zu tun ist

Drei Reviews haben [Ticket 51](51-wettlauf-statt-schwingen.md) geprüft. Die Regeln stehen in [ADR 0021](../../../docs/adr/0021-wettlauf.md).

1. Schwingen auch dann finden, wenn es daran hängt, dass immer nur eine Einheit schaltet (Beispiel: K1 = S1·¬K2·¬K3, K2 = S1·(¬K2 ∨ ¬K3), K3 = S1·K1). Die Endstände bleiben, wie sie sind.
2. Ein Wettlauf ist es auch, wenn erst alle anderen gemeinsam einer Einheit den Grund nehmen.
3. Grenze für die Zustände eines Schritts; darüber ist der Plan zu groß zum Prüfen, auch in `bewerteBegrenzt` und in der Simulation des Editors.
4. „Schwingt“ und „kann schwingen“ unterscheiden und die Reihenfolge nennen, auf die es ankommt; ebenso im Band des Editors.
5. Einen Endstand mit dem Weg der wenigsten Gleichstände beschreiben.
6. Die Änderungen einer Schrittzeile in der Reihenfolge des Geschehens.
7. Spulen ohne Kennzeichen nach ihrem Platz ordnen und überall mit dem lesbaren Namen nennen.
8. Fehlt der Rückmeldung Platz, das Gegenbeispiel in der Mitte kürzen.
9. `vergleiche`: Zustände, in denen es ein Ereignis nicht gibt, bleiben stehen; „immer“ und „kann“ schwingen sind verschieden; lesbare Liste der Möglichkeiten.
10. Der Begriff „Endstand“ für das Ende eines Wettlaufs; doppelte Benennung in Editor und Prüfkern entfernen; `einschwingen` teilen.
11. Fehlende Tests, darunter Aufzeichnungen der Berichte aller Beispiele.
12. Öffentliche Bibliothek: Netzliste mit Kennzeichen und Anschlussbezeichnungen, wie der Plan sie schreibt.
13. Akten, Glossar und Skill berichtigen.

## Akzeptanz

- Jeder Punkt hat einen Test, der ohne die Regel scheitert.
- Zu groß heißt nie bestanden, nie gleich und nie ein Urteil aus einem Teil der Suche.
- 17 Lehrbuchschaltungen und 250 zufällige Schaltungen: Der Kern findet jedes Schwingen, das eine unabhängige Rechnung über alle Reihenfolgen findet, und keines, das es nicht gibt.
- Die Beispielaufgaben geben dieselben Punkte; ihre Berichte ändern sich höchstens in der Reihenfolge innerhalb einer Zeile.

## Comments

1. Die Grenze ist 1000 Zustände je Schritt (`MAX_ZUSTAENDE`). Ein Schalter, an dem Paare gegenseitig gesperrter Relais liegen, braucht für 1 bis 5 Paare in QuickJS 2, 6, 21, 80 und 305 ms (2 bis 32 Endstände); ab 6 Paaren ist der Plan nach etwa 0,65 s zu groß. In Node: 5 Paare 41 ms, ab 6 Paaren 40 bis 65 ms bis zur Grenze.
2. 4, 6 und 8 Relais, die sich alle gegenseitig sperren: 9, 70 und 461 ms in QuickJS. Bei 10 und 16 wird die Grenze erst nach 2,7 und 5,8 s erreicht, weil jeder Zustand teurer ist; das ist über der angestrebten Sekunde und hingenommen, solche Pläne kommen kaum vor.
3. Die Grenze gilt je Schritt, nicht für die ganze Suche. Viele Schritte knapp darunter summieren sich; dort greift die Grenze der ganzen Suche.
4. Zufällige Schaltungen gegen den Stand von Ticket 51 (je 3000): mit 3, 4, 5 und 7 Relais können 20, 39, 35 und 45 mehr schwingen. Kein Schwingen und kein Endstand ging verloren; 0, 2, 6 und 1 Schaltungen haben mehr Endstände.
5. 14 der 63 Berichte der Beispiele unterscheiden sich von denen aus Ticket 51, nur in der Reihenfolge innerhalb einer Zeile.
6. Die Anzeige im Editor ist nur ohne Browser geprüft.
