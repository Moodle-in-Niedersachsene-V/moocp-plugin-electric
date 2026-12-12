# Bewertung prüfen: Probelösungen im Editor durchklicken

Status: resolved

## Problem

Ein Bewertungsschema kann eine unfertige Lösung massiv überbewerten, ohne dass Lehrkraft oder KI es merken. Beispiel „Steuerung einer Steinmühle“ (Aufgabe 2 im Kurs 47): Eine Schülerlösung, in der die Mühle gar nicht angeschlossen ist und das Band nur läuft, solange S1 und S2 zugleich gedrückt sind, bekam 4 von 17 Punkten; angemessen wäre etwa 1 Punkt. Die Musterlösung ohne die Mühle („nur das Band gebaut“) bekäme 7 von 17, obwohl der Kern der Aufgabe (Band nur mit Mühle) fehlt.

Ursache: „S1 schaltet das Band ein, wenn die Mühle läuft“ (`S1 und Q2 und nicht S2 und F1 -> Q1`) und „Das Band läuft nach dem Loslassen von S1 weiter“ (`vorher(Q1) und Q2 und … -> Q1`) haben einen anderen Ausgang in der Bedingung. Läuft die Mühle nie, tritt die Bedingung nie ein, die Anforderung ist nie verletzt und gilt als erfüllt. Die KI hat das Schema regelgerecht nach `skills/elektro-logikaufgabe/references/anforderungen.md` erstellt; es fehlte keine Information, sondern die Regeln decken den Fall nicht ab. Die Lehrkraft hatte keine Chance, das zu bemerken: Die Anforderungstabelle in Worten zeigt nicht, wie eine konkrete unfertige Lösung bewertet wird. Wie viele Punkte eine unfertige Lösung verdient, ist eine Entscheidung der Lehrkraft, die bisher nie gestellt wird.

Eine Warnung in `elektro_logik_pruefen` ist keine Lösung: Sie wird weggeklickt, und niemand kann etwas mit ihr anfangen.

## Lösung im Überblick

1. **Regel im Prüfkern:** Eine `immer`-Anforderung der Form `A -> B` zählt nur, wenn ihre Bedingung `A` in der Schaltung eintreten kann. Das fängt den logischen Fehler ohne Gespräch ab.
2. **Modus „Bewertung prüfen“ im Editor:** Das Plugin erzeugt aus der Musterlösung höchstens 5 Probelösungen nach festen Regeln. Die Lehrkraft klickt sie durch, sieht Schaltung, Simulation und Bewertung und hakt jede ab („Punkte passen“ oder „Sollte … Punkte bekommen“). Sie kann eigene Lösungen hinzufügen und ausprobieren.
3. **Gespräch danach:** Weicht ein Urteil der Lehrkraft von den Punkten ab, bespricht die KI mit ihr, was gemeint ist, und passt das Schema an. Alle Urteile werden als Gegenproben mit Soll-Punkten gespeichert und sind damit Testfälle der STACK-Frage.

## 1. Regel: Bedingung muss eintreten können

- Betroffen sind `immer`-Anforderungen, deren Ausdruck auf oberster Ebene eine Implikation `A -> B` ist. Sie zählen nur, wenn `A` in der Schaltung erreichbar ist (wie eine `erreichbar`-Anforderung über `A`, mit `vorher(…)` und `steigt(…)` wie im Ausdruck). Andere Anforderungen bleiben unverändert.
- Ist `A` nie erreichbar, erscheint die Anforderung als „nicht angerechnet“ mit dem Grund in Worten, etwa: „Die Situation ‚S1 betätigt, während die Mühle läuft …' kommt in dieser Schaltung nie vor.“ Der Text der Situation entsteht aus der Bedingung; wie er lesbar wird, ist im Ticket zu klären (notfalls nur „Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung nie vor.“).
- Gilt in beiden Prüfkernen bitgleich (JS-Kern und Maxima-Kern, `docs/design.md` „Bewertung in der STACK-Frage“) und in der Korrektur: Wie alles andere wird die Erreichbarkeit an der korrigierten Schaltung geprüft.
- `elektro_logik_pruefen` verlangt weiter die volle Punktzahl für die Musterlösung; eine Anforderung, deren Bedingung selbst dort nie eintritt, fällt dadurch auf und ist falsch formuliert.
- Die Hilfsanforderungen „läuft überhaupt einmal“ (Regel 1 in `anforderungen.md`) bleiben nötig: „S2 schaltet das Band aus“ hat die Bedingung „S2 betätigt“, die auch in einer untätigen Schaltung eintritt.
- Ergebnis für das Beispiel: Die Schülerlösung bekommt 2 statt 4 Punkte (nur noch die Anlauf-Regel des Bandes), die Teillösung „nur das Band“ entsprechend weniger. Ob das passt, entscheidet die Lehrkraft im Modus „Bewertung prüfen“.

## 2. Probelösungen

Das Plugin erzeugt sie aus Musterlösung und Anforderungen, nie die KI. Ziel ist nicht Vollständigkeit, sondern die Ränder: die schlimmste Überbewertung und die schlimmste Unterbewertung.

Kandidaten:

- **Teillösungen:** je Ausgang die Musterlösung ohne diesen Ausgang und ohne die Bausteine, die nur zu ihm führen. Pins anderer Bausteine, die auf Entferntes zeigten, bleiben unbeschaltet (bei UND und NAND also 1). Das ist der Schüler, der nur einen Teil gebaut hat.
- **Einzelfehler:** jede Ein-Schritt-Änderung an der Musterlösung aus demselben Vorrat wie die Korrektursuche (Negation umschalten, Bausteintyp tauschen, Quelle eines Pins ändern; `docs/design.md` „Bewertung und Korrektur“), ohne Änderungen mit leerem Fehlerort und ohne die, die die volle Punktzahl behalten oder schwingen.

Jeder Kandidat wird so bewertet, wie eine Abgabe bewertet würde (mit Korrektursuche). Das **Bewertungsbild** eines Kandidaten ist die Menge der angerechneten Anforderungen. Ausgewählt werden in dieser Reihenfolge, ohne Doppelungen im Bewertungsbild, höchstens 5:

1. die am höchsten bewertete Teillösung,
2. der am höchsten bewertete Einzelfehler,
3. der nächsthöher bewertete Einzelfehler mit anderem Bewertungsbild,
4. der am niedrigsten bewertete Einzelfehler,
5. die am höchsten bewertete Lösung unter allen Kandidaten, die die Anforderung mit den meisten Punkten verletzt.

Bei gleichen Punkten entscheidet eine feste Reihenfolge (wie in der Korrektursuche), damit die Auswahl deterministisch ist. Fallen Kandidaten zusammen, werden es weniger.

Jede Probelösung trägt eine Beschreibung in der Sprache der Lehrkraft: bei Teillösungen „Q2 Mühle fehlt, nur der Rest ist gebaut“, bei Einzelfehlern in der Form der Rückmeldung an Lernende („Am Eingang R von B002 fehlt eine Negation.“).

Die Gegenproben der KI werden nicht durchgeklickt; was sie zeigen sollen, prüft das Plugin selbst wie bisher.

## 3. Modus „Bewertung prüfen“ im Editor

Die KI öffnet den Editor in diesem Modus mit der fertigen Logikaufgabe (Anforderungen nach `anforderungen.md` abgeleitet, `elektro_logik_pruefen` in Ordnung). Die Seite:

- **Kopf:** „Probelösung 2 von 5 ◀ ▶“ (Tastatur: Bild auf/ab oder Alt+←/→, im Ticket festlegen) und die Beschreibung der Lösung als Überschrift. Eine Übersicht der Lösungen mit ihrem Zustand (offen, passt, Soll-Punkte, eigene) ist von dort aus erreichbar.
- **Fläche:** die Schaltung der Probelösung, gesperrt; die Simulation geht.
- **Rechts:** die Bewertung wie bei „Lösung prüfen“ (alle Anforderungen mit Punkten, klickbare Abläufe, Korrektur im blauen Kasten).
- **Urteil** unter der Bewertung: „Punkte passen“ oder „Sollte ☐ Punkte bekommen“ mit einem optionalen Feld „Warum?“. Erst ein Urteil macht die Lösung „geprüft“.
- **„Eigene Lösung hinzufügen“** öffnet einen Dialog: leer, von der Musterlösung oder von der gerade gezeigten Probelösung. Eigene Lösungen sind frei bearbeitbar (mit Rückgängig), werden bei jeder Änderung neu bewertet und lassen sich entfernen. Auch sie brauchen ein Urteil.
- **„Fertig – an die KI geben“** geht erst, wenn jede Lösung ein Urteil hat; bis dahin steht daneben, wie viele noch fehlen („Noch 3 Lösungen ohne Urteil“), und der Knopf führt zur ersten davon.
- „Abbrechen“ wie im Erstellmodus.
- Lernende sehen diesen Modus nie.

## 4. Gespräch danach und Gegenproben mit Soll-Punkten

- `elektro_logik_editor_lesen` liefert nach „Fertig“ je Lösung Beschreibung, Schaltung, Punkte, Urteil und Begründung.
- Hat die Lehrkraft überall „Punkte passen“ gewählt, geht es weiter mit dem Erzeugen.
- Sonst bespricht die KI jede Abweichung: Sie nennt die Lösung, die angerechneten Anforderungen und die Soll-Punkte und fragt, was gemeint ist („Bei ‚Q2 Mühle fehlt' wolltest du 1 statt 7 Punkte. Soll das Band nur zählen, wenn es mit der Mühle zusammen läuft?“). Dann schlägt sie die Änderung am Schema in Worten vor (Punkte, Voraussetzungen, neue Hilfsanforderung) und wartet auf das Ja.
- Danach bewertet das Plugin alle Lösungen mit dem geänderten Schema neu. Jede Lösung, deren Punkte sich geändert haben oder deren Punkte nicht ihren Soll-Punkten entsprechen, verliert ihr Urteil; der Modus öffnet sich wieder mit genau diesen Lösungen offen. Das wiederholt sich, bis alle Lösungen ein passendes Urteil haben.
- Alle Lösungen mit Urteil werden als Gegenproben gespeichert, mit neuem Feld `punkte` (Soll-Punkte) und dem Urteil als `name`. `elektro_logik_pruefen` meldet jede Gegenprobe mit `punkte`, die andere Punkte bekommt. In STACK sind sie Testfälle mit genau diesen Punkten; eine spätere Änderung am Schema kann ein Urteil der Lehrkraft also nicht still kippen.

## 5. Ablauf im Skill

- Schritt 3 „Anforderungen und Gegenproben ableiten“: Die Tabelle in Worten entfällt. An ihre Stelle tritt nach `elektro_logik_pruefen` der Modus „Bewertung prüfen“; die Lehrkraft sieht dort alle Anforderungen mit Punkten an konkreten Lösungen.
- Beim Ändern einer Logikaufgabe öffnet die KI den Modus, sobald sich Anforderungen, Punkte oder das Verhalten der Musterlösung ändern; bei „nur Form“ nicht.
- Entscheidung 6 in `SKILL.md` und `anforderungen.md` werden angepasst; die Regel aus Abschnitt 1 steht dort als Wissen, nicht als Pflicht für die KI.

## Abgrenzung

- Schülermodus, Element und STACK-Frage ändern sich nur durch die Regel aus Abschnitt 1 und die zusätzlichen Testfälle.
- Keine Bewertung durch die KI selbst: Die Auswahl der Probelösungen ist reiner Code mit Tests.

## Offen, im Ticket zu klären

- Werkzeugschnitt: eigener Parameter für `elektro_logik_editor` (etwa `modus`) oder eigenes Werkzeug; Inhalt der Antwort von `elektro_logik_editor_lesen` im neuen Modus.
- Laufzeit: Bewertung aller Einzelfehler einer großen Aufgabe (8 Eingänge, 16 Bausteine) mit Korrektursuche; gegebenenfalls ohne Korrektursuche vorauswählen und nur die Gewählten voll bewerten.
- Lesbarer Text der Situation in Abschnitt 1.
- Begriff für GLOSSARY.md: „Probelösung“ und „Urteil“.

## Fertig, wenn

- Die Regel aus Abschnitt 1 gilt in beiden Prüfkernen bitgleich, mit Tests (u. a. die Schülerlösung und die Teillösung aus dem Beispiel).
- Die Auswahl der Probelösungen ist deterministisch und getestet; für muehle-band enthält sie die Teillösung „Mühle fehlt“.
- Der Modus ist im Editor bedienbar (Maus und Tastatur), mit allen Zuständen: offen, geprüft, eigene Lösung, Fertig gesperrt mit Grund.
- Gegenproben mit Soll-Punkten werden geprüft und als STACK-Testfälle erzeugt.
- Skill, `docs/design.md` (Bewertung, Werkzeuge, Interaktionsdesign), README, GLOSSARY und CHANGELOG beschreiben den neuen Stand.
