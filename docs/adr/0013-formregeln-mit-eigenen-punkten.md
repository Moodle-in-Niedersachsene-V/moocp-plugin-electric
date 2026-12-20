# 0013 Formregeln mit eigenen Punkten

Status: Entwurf. Ergänzt [ADR 0009](0009-punkte-nur-nach-verhalten.md) für die Stromlaufplanaufgabe: Neben den Punkten nach Verhalten gibt es Punkte für Formregeln. Alles andere in ADR 0009 gilt weiter, auch für die Stromlaufplanaufgabe.

Ein Stromlaufplan wird nicht nur danach beurteilt, was er tut. Lehrkräfte bewerten auch, ob jeder Stromkreis abgesichert ist und ob Betriebsmittelkennzeichen, Anschlussbezeichnungen und Strompfadnummern der Norm folgen. Im Verhalten zeigt sich davon nichts: Ein Schütz mit falschen Anschlussbezeichnungen schaltet wie eines mit richtigen. Nach ADR 0009 allein bekäme diese Arbeit nie Punkte.

## Entscheidung

**Formregeln sind Anforderungen.** Eine Formregel ist eine Zeile der Anforderungen mit `art: "form"` und `regel` statt eines Ausdrucks. Es gibt fünf Regeln: Absicherung (jeder Verbraucher hat ein Schutzorgan zwischen sich und jedem Außenleiter), Betriebsmittelkennzeichen, Anschlussbezeichnungen, Strompfadnummern und Zeitrelais (verzögerte Kontakte gehören zu einem Zeitrelais derselben Art; nennt die Aufgabe einen Zeitwert, muss die Spule ihn tragen). Punkte, `setzt_voraus`, „nicht angerechnet“, die Zeile im Bericht, die Teillösungen und die Prüfung, dass der leere Plan und die unveränderte Vorgabe keine Punkte bekommen, gelten für Formzeilen genauso wie für Verhaltenszeilen.

**Ein Punkt Abzug je Verstoß.** Jede Regel liefert ihre Verstöße, je Verstoß die betroffenen Bauteile und einen Satz. Eine Formzeile bringt `max(0, punkte − Anzahl der Verstöße)`, und das nur, wenn ihre Regel im Plan etwas beurteilt hat (ein Plan ohne Bauteile, an denen die Regel etwas prüfen könnte, bekommt keine Formpunkte, auch wenn er nichts verletzt), wenn der Plan nicht schwingt (ein schwingender Plan bekommt keine Formpunkte, denn nichts an ihm ist sicher prüfbar) und wenn die Voraussetzungen erfüllt sind (dieselbe Hülle von `setzt_voraus` wie bei Verhaltenszeilen). Mit `punkte: 1` ist eine Formzeile alles oder nichts.

**Normregeln, nie ein Vergleich mit der Musterlösung.** Jede Formregel ist eine allgemeine Regel der Norm (DIN EN 81346-2, Funktionsziffern der Kontakte, Spule A1/A2, Hauptstrombahnen 1-2, 3-4, 5-6, Motorschutzrelais 95-96 und 97-98) und wird auf jeden Plan gleich angewandt. Keine Formregel liest die Musterlösung, keine kennt eine Ausnahme für eine Aufgabe oder für eine beobachtete Lösung. Wo die Praxis zwei Formen kennt, sind beide richtig: Q oder K für ein Hilfsschütz, 13-14 oder 23-24 für den ersten Schließer, eine Anlagenziffer vor dem Kennzeichen (`1Q1`), ein Taster ohne Ordnungsziffer (3-4). Welche Klemme die kleinere Zahl trägt, wird nicht geprüft. Schienen und freier Text werden nie beurteilt.

**Die Grenze.** Formregeln stellen fest, ob die Beschriftung einer Regel folgt, nicht, ob sie die gemeinte ist, und sie sehen über keinen Verstoß hinweg: Ein Plan, der eine Regel verletzt, verliert den Punkt, auch wenn ein Mensch den Fehler als Versehen durchgehen ließe. Strenger als die Lehrkraft ist hingenommen, großzügiger nicht ([ADR 0009](0009-punkte-nur-nach-verhalten.md), Leitsatz). Wer Punkte nach Augenmaß geben will, trägt sie beim Nachbewerten mit „Bewertung überschreiben“ ein. Ein Wunsch nach einer Formregel, die nur für eine Aufgabe gilt oder eine Lösung an der Musterlösung misst, wird nicht erfüllt; er gehört zur Lehrkraft beim Nachbewerten.

**Die Musterlösung ist normgerecht.** Die Prüfung der Aufgabe weist eine Musterlösung ab, die gegen eine der fünf Regeln verstößt, gleich ob die Aufgabe diese Regel bewertet. Ebenso abgewiesen werden eine Formzeile mit Punkten für eine Gruppe, die der Editor automatisch beschriftet (geschenkte Punkte), ein `setzt_voraus`, das auf eine Formzeile zeigt, und eine unbekannte Regel.

**Verhältnis zu ADR 0009.** Formregeln sind keine Ausnahme von „Punkte nur nach Verhalten“, sondern eine zweite Art von Tatsache: Ob ein Kennzeichen der Norm folgt, ist so eindeutig feststellbar wie ob eine Anforderung erfüllt ist. Was ADR 0009 ausschließt, bleibt ausgeschlossen: Keine Regel schreibt Punkte für eine verletzte Anforderung oder einen Verstoß gut, und kein Urteil über Aufbau oder Schwere eines Fehlers geht in die Punkte ein. Die Suche nach dem Einzelfehler gibt es für die Stromlaufplanaufgabe nicht; die Rückmeldung nennt Verstöße und Gegenbeispiele.

**Kategorien.** Verhaltenszeilen tragen die Kategorie Funktion oder Sicherheit; sie gliedert nur die Rückmeldung und ändert keine Punkte. Welche Kategorien und Formregeln zählen, fragt die KI beim Erstellen ab; Sicherheit ist vorausgewählt.

## Gründe

- Die Form eines Stromlaufplans ist Unterrichtsstoff und wird in Prüfungen bewertet. Eine Bewertung, die sie übergeht, sagt Lernenden nicht, ob sie auf dem richtigen Weg sind.
- Normregeln sind Tatsachen und keine Näherung an ein Urteil. Das war der Grund, aus dem ADR 0009 die Gutschrift über die Korrektur verwarf; er trifft auf Formregeln nicht zu.
- Ein Punkt je Verstoß ist ganzzahlig, wiederholbar und so, wie Lehrkräfte Beschriftungsfehler abziehen. Lernende sehen ihren Fortschritt, wenn von fünf Fehlern zwei übrig sind.
- Als Zeilen der Anforderungen brauchen Formregeln keinen zweiten Mechanismus für Punkte und Voraussetzungen. Ohne `setzt_voraus` bekäme ein leerer Plan alle Formpunkte, denn er hat keine falsche Beschriftung; die Prüfung der Aufgabe findet das wie bei jeder anderen Zeile.

## Verworfen

- **Ein eigener Abschnitt für Formregeln neben den Anforderungen:** braucht einen eigenen Weg für Voraussetzungen, Bericht und Teillösungen; ohne ihn bekäme ein leerer Plan die vollen Formpunkte.
- **Alles oder nichts je Regel:** Ein falsches Kennzeichen von dreißig kostete alles, und Lernende sähen keinen Fortschritt. Wer es will, gibt der Zeile einen Punkt.
- **Punkte im Verhältnis der richtigen Beschriftungen:** braucht Rundungsregeln, die niemand erklären kann.
- **Vergleich mit der Musterlösung** (gleiche Kennzeichen, gleiche Ordnungsziffern, gleiche Strompfadnummern): Ein anders gezählter, aber normgerechter Plan wäre falsch, und die Bewertung bräuchte die Musterlösung im Browser der Lernenden, wo sie im bewerteten Test nicht steht ([ADR 0008](0008-bewertung-im-browser.md)). Nicht wieder vorschlagen, auch nicht für einzelne Regeln.
- **Sonderfälle je Aufgabe** (eine Regel für diese Aufgabe ausschalten, eine bestimmte Bezeichnung zusätzlich erlauben): Jede Ausnahme behebt einen beobachteten Fall und öffnet den nächsten, wie in ADR 0009 begründet. Eine Aufgabe kann eine Regel nur ganz bewerten oder ganz weglassen.
