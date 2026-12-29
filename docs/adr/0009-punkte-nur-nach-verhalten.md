# 0009 Punkte nur nach Verhalten, ein Einzelfehler wird genannt, nicht verrechnet

Status: gilt.

## Entscheidung

**Punkte.** Eine Lösung bekommt Punkte allein für das, was die abgegebene Schaltung tut: Jede Anforderung, die sie erfüllt (und deren Voraussetzungen und Bedingung erfüllt sind), zählt, sonst nichts. Keine Regel schreibt einer Lösung Punkte für eine Anforderung gut, die sie verletzt. Das Feld `betrifft` der Anforderungen, der Fehlerort und die Gutschrift über eine Korrektur entfallen.

**Einzelfehler.** Eine Lösung hat einen Einzelfehler, wenn eine einzige Ein-Schritt-Änderung (eine Negation umschalten, einen Bausteintyp tauschen, die Quelle eines Pins ändern) sie zu einer Schaltung macht, die die volle Punktzahl erreicht. Diese Änderung heißt Korrektur. Der JS-Kern sucht sie für jede Lösung unter der vollen Punktzahl und nennt die erste in fester Reihenfolge. Gibt es keine solche Änderung, nennt er nichts. Die Korrektur ändert nie die Punkte; sie steht im Bericht und in der Rückmeldung („Nur ein Fehler: …“). In Aufgaben mit Zeitbausteinen entfällt die Suche ([ADR 0029](0029-zeitbausteine-und-zeitablauf.md)).

**Urteil über Teilpunkte.** Ob eine Lösung mit einem Einzelfehler mehr Punkte verdient, als ihr Verhalten hergibt, ist ein Urteil über den Aufbau und die Schwere des Fehlers. Es liegt bei der Lehrkraft:

- In einer Übung braucht es das Urteil nicht: Lernende sehen die Korrektur in der Rückmeldung, beheben den Fehler und bekommen die Punkte.
- In einer Prüfung gelten die Punkte nach Verhalten. Die Lehrkraft sieht beim Nachbewerten eines Versuchs die Korrektur und trägt Teilpunkte mit „Bewertung überschreiben“ ein, wenn sie welche geben will.
- Das Plugin liefert dafür die Tatsachen: `elektro_logik_bewerten` bewertet jede Schaltung, auch eine Abgabe mit Ein- und Ausgängen, die die Aufgabe nicht hat, und nennt Punkte, verletzte Anforderungen mit Gegenbeispiel und den Einzelfehler. Wer daraus einen Punktevorschlag macht (die Lehrkraft selbst oder eine KI, deren Vorschlag die Lehrkraft bestätigt), ist nicht Sache dieses Plugins. Abgaben und Versuche liest das Plugin weiterhin nicht.

**Leitsatz.** Die Bewertung darf strenger sein als die Lehrkraft, aber nie großzügiger. Zu wenig Punkte fallen auf (Lernende fragen nach, die Korrektur steht im Bericht) und lassen sich nachtragen; zu viele Punkte bemerkt niemand.

**Schema an konkreten Lösungen.** Wie die Lehrkraft sieht, was das Schema konkreten Lösungen gibt, regelt [ADR 0011](0011-bewertung-ausprobieren-statt-beurteilen.md). Ein Wunsch der Lehrkraft, der mehr Punkte verlangt, als die Schaltung an Verhalten zeigt, kann kein Schema erfüllen; der Skill ändert dafür kein Schema.

**Zwei Prüfkerne.** Der Maxima-Kern rechnet weiter dieselbe Bewertung nach Verhalten wie der JS-Kern, bitgleich. Die Suche nach dem Einzelfehler gibt es nur im JS-Kern, wie den Vergleich zweier Schaltungen und alles, was Zeit rechnet ([ADR 0029](0029-zeitbausteine-und-zeitablauf.md)).

[ADR 0008](0008-bewertung-im-browser.md) gilt weiter: Schon die Bewertung allein ist in Maxima für große Aufgaben zu langsam. Die Punkte stehen jetzt aber sofort fest; es gibt keine Auswertung mehr, die wegen einer laufenden Suche 0 Punkte bekommt.

## Gründe

Gemessen an der Aufgabe „Steuerung einer Steinmühle“ (6 Eingänge, 2 RS-Flipflops, 13 Anforderungen, 25 Punkte) mit allen 216 Ein-Schritt-Änderungen der Musterlösung, die Punkte kosten:

- Die Gutschrift über die Korrektur traf das Urteil der Lehrkraft nicht. In einem Durchgang mit fünf unfertigen Lösungen passten die Punkte genau dort, wo die Korrektur keine Rolle spielte (23 und 20 Punkte, mit und ohne Korrektur gleich), und wichen dort ab, wo sie im Spiel war.
- Sie gab zu viel: 9 der 216 Lösungen bekamen die volle Punktzahl, obwohl sie eine Anforderung verletzen (das Band startet nur, wenn S1 und S3 zugleich gedrückt sind). Eine Lösung, in der ein Ausgang ganz fehlt, bekam Punkte für „das Band läuft weiter“, weil die Korrektur „Q1 an B002 anschließen“ eine Schaltung erzeugt, die niemand gebaut hat.
- Sie gab zu wenig: 11 Lösungen mit einem einzigen falschen Anschluss blieben bei 0 Punkten, weil die falsche Quelle über eine Rückführung läuft und der Fehlerort dann fast alle Eingänge umfasst.
- Sie ergab kein „Abzug je Fehler“: Bei 113 der 216 änderte sie nichts, bei 103 gab sie 2 bis 8 Punkte dazu, die Punkte streuten weiter von 0 bis 25.

Das sind keine Fehler der Umsetzung. Die Regel entschied über `betrifft` und den Eingangskegel, welche verletzte Anforderung „direkter Schaden“ und welche „Folgefehler“ ist; das ist eine Näherung an ein Urteil, das die Lehrkraft über den Aufbau fällt und das auch bei ihr schwankt (dieselbe Lösung erst 24, nach Rücksprache 20 Punkte). Jede Nachbesserung (mehr Eingänge in `betrifft`, größerer Fehlerort, leerer Fehlerort unzulässig) schob das Ergebnis zurück zur Bewertung nach Verhalten, die am Ende dieser Reihe steht. `betrifft` musste die KI nach Regeln setzen, die die Lehrkraft nie sah.

Die neue Bestimmung des Einzelfehlers ist dagegen eine Tatsache und braucht keine Näherung: Die korrigierte Schaltung erreicht die volle Punktzahl oder nicht. An der Steinmühle findet sie für alle 221 Ein-Schritt-Änderungen der Musterlösung mit Punktverlust eine Korrektur und für die Lösung ohne Band keine.

## Verworfen

- **Punkte über die Korrektur (Fehlerort und `betrifft`)**, der Stand vor dieser Entscheidung: siehe Gründe. Nicht wieder vorschlagen, auch nicht mit weiteren Ausnahmen (fehlende Ausgänge ausnehmen, Rückführungen im Kegel abschneiden): Jede Ausnahme behebt einen beobachteten Fall und öffnet den nächsten.
- **Fester Abzug je Einzelfehler** („wer genau einen Fehler hat, bekommt mindestens 80 %“): einfach und nah am Denken „Abzug je Fehler“, hebt aber auch gefährliche Fehler an (die Mühle läuft beim Einschalten ohne Befehl an), die nach Urteil der Lehrkraft viele Punkte kosten sollen. Eine Ausnahme für Sicherheitsanforderungen wäre wieder eine Näherung an ein Urteil.
- **Die Korrektur mit den meisten Punkten nennen**, auch wenn sie nicht zur vollen Punktzahl führt: Die Rückmeldung nennt dann Stellen, die keine Fehler sind. Bei der Lösung ohne Band wäre es „Eingang von Q1 ist nicht angeschlossen; dorthin gehört S1“ (16 statt 11 Punkte), eine Schaltung, in der das Band nur läuft, solange S1 gedrückt ist.
- **Die KI bewertet Prüfungen allein:** Ihr Urteil ist nicht wiederholbar, und für eine Note steht die Lehrkraft ein. Als Vorschlag, den die Lehrkraft bestätigt, ist es außerhalb dieses Plugins möglich (siehe Entscheidung).
- Ob es einen eigenen Schritt gibt, in dem die Lehrkraft die Bewertung konkreter Lösungen beurteilt: entschieden in [ADR 0011](0011-bewertung-ausprobieren-statt-beurteilen.md).
