# 0019 ans1 ist ein Fingerabdruck; keine zweite Abnahme in Maxima

Status: Entwurf.

Die STACK-Frage der Logikaufgabe hat drei Antwortfelder: `ans1` ist die Antwortliste der Schaltung als Liste ganzer Zahlen, `ans2` die Schaltung, `ans3` die Auswertung `punkte;z;text`. Maxima rechnet nicht nach, sondern prüft nur die Prüfsumme `z` ([ADR 0008](0008-bewertung-im-browser.md)). Ein Stromlaufplan ist viel größer als eine Logikschaltung, und die Eingaben der STACK-Testfälle sind auf 255 Zeichen begrenzt.

## Entscheidung

**Dieselbe Abnahme.** Die Frage der Stromlaufplanaufgabe bewertet im Browser wie die Logikaufgabe und bindet die Abnahme in Maxima (`logo-abnahme.mac`, `lk_abnahme`) unverändert ein, mit denselben Namen der Fragenvariablen. Maxima prüft die Prüfsumme und übernimmt Punkte und Rückmeldung; einen Prüfkern in Maxima für den Stromlaufplan gibt es nicht.

**`ans1` ist der Fingerabdruck.** `ans1` ist die Liste `[1, Anzahl der Bauteile, Anzahl der Leitungen, h1, h2]`: Version des Formats, zwei Zählwerte und zwei voneinander unabhängige Prüfsummen zu je 31 Bit über die Prüfform des Plans. Die Prüfform ist ein fester Text aus allem, was die Bewertung liest: Bauteile nach Kennung geordnet mit Typ, Lage, Drehung, Kennzeichen ohne Leerraum am Rand, Anschlussbezeichnungen, Zeitwert, Länge und Leiter der Schienen und den Daten eines Innenlebens; Leitungen nach Kennung; Strompfadnummern von links nach rechts. Freier Text, die Lage verschobener Beschriftungen, die Sperre der Vorgabe und Textbauteile gehören nicht dazu. `z` in `ans3` läuft über die Zahlen des Fingerabdrucks, so wie bei der Logikaufgabe über die Antwortliste.

**Nachrechnen.** Die öffentliche Bibliothek für andere Dart-Programme rechnet beim Nachrechnen einer Antwort den Fingerabdruck aus `ans2` neu und sagt, ob `ans1` zum Plan passt; das ist die Rolle, die bei der Logikaufgabe die Antwortliste hat.

**Kollisionen.** Dass zwei Pläne denselben Fingerabdruck haben, ist keine Frage der Sicherheit. Das Geheimnis ist der Schlüssel der Frage, wie bei der Logikaufgabe.

## Gründe

- Eine vollständige Darstellung des Plans in ganzen Zahlen passt nie in 255 Zeichen; STACK ließe dann jeden Testfall fallen. Der Fingerabdruck ist rund 40 Zeichen lang und passt immer.
- `lk_abnahme` verlangt eine Liste ganzer Zahlen in `ans1` und prüft die Prüfsumme über diese Zahlen, die Punkte und den Text. Mit dem Fingerabdruck läuft sie ohne Änderung; die Frage der Logikaufgabe bleibt unberührt.
- Ein zweiter Prüfkern in Maxima läge nicht im Bewertungsweg, so wenig wie der Maxima-Kern der Logikaufgabe seit ADR 0008, und wäre eine weitere Umsetzung, die man mit jedem Kern mitpflegen müsste.
- Was die Bewertung nicht liest, ändert den Fingerabdruck nicht: Wer eine Beschriftung zur Seite schiebt, hat dieselbe Antwort.

## Verworfen

- **Den Plan vollständig als Zahlenliste in `ans1`:** zu lang für die Testfälle von STACK.
- **Die Prüfsumme über den Text von `ans2`:** bricht, sobald jemand den Plan neu schreibt, etwa mit anderer Reihenfolge der Felder.
- **Eine zweite Abnahme oder ein Prüfkern für den Stromlaufplan in Maxima:** nicht nötig, weil Maxima nur die Prüfsumme prüft; sie verdoppelte die Bewertung ohne Nutzen.
