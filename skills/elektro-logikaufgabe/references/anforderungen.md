# Anforderungen und Gegenproben

Eine **Anforderung** ist eine Regel über das Verhalten mit Punkten. Die Lehrkraft denkt in Tastern und Antrieben, nicht in Öffnerlogik; deshalb sprechen Anforderungen von „betätigt“ und Ausgangswerten (Ausdruckssprache und Modell: `format.md`). Bewertet wird das Verhalten: Eine andere richtige Lösung verliert keine Punkte.

## Ableiten

Leite die Anforderungen aus Aufgabentext und Musterlösung ab, jede gestützt auf einen Satz des Textes. Ein Satz, der keine Anforderung ergibt, ist entweder keine (reiner Hinweis) oder fehlt dir noch. Fertig, wenn jeder Satz des Textes mit einer Anforderung oder dem Vermerk „keine“ zugeordnet ist.

Muster, die sich bewährt haben:

| Anforderung | Ausdruck |
|---|---|
| Not-Aus oder Aus wirkt sofort | `S0 -> nicht M1 und nicht M2` |
| Kein Anlauf ohne Befehl, auch nicht beim Einschalten | `steigt(M1) -> S1` |
| Verriegelung | `nicht (M1 und M2)` |
| Folge (M2 nur mit M1) | `M2 -> M1` |
| Freigabe durch Hauptschalter | `nicht S1 -> nicht M1` |
| Einschalten | `S1 und nicht S3 und nicht S0 -> M1` |
| Selbsthaltung | `vorher(M1) und nicht S3 und nicht S0 -> M1` |

## Punkte

Jede Anforderung zählt für sich. Sicherheit (Not-Aus, Verriegelung, Anlauf-Regel) bekommt mehr Punkte als Funktion. Eine Gesamtbegrenzung bei einem einzelnen Fehler gibt es nicht. Die Lehrkraft prüft die Punkte im Modus „Bewertung prüfen“ an konkreten Lösungen (Schritt 4 im Skill); ihre Soll-Punkte gelten, du änderst sie nie.

## Ein einzelner Fehler: Taster je Anforderung

Ein einziger Fehler in der Schaltung kippt oft mehrere Anforderungen auf einmal: Fehlt am Rücksetz-Eingang des Flipflops die Negation für den Aus-Taster (Öffner), läuft die Anlage nie an, und Einschalten, Halten und Ausschalten scheitern zusammen, obwohl der Weg vom Ein-Taster richtig ist. Das Plugin sucht deshalb bei jeder Lösung, die nicht die volle Punktzahl hat, die eine Korrektur (Negation setzen oder entfernen, Bausteintyp tauschen, einen Eingang anders verbinden) mit den meisten Punkten. Ein Taster ist „vom Fehler betroffen“, wenn sein Signalweg durch die korrigierte Stelle läuft. Eine Anforderung zählt trotz des Fehlers, wenn die Korrektur sie erfüllt und keiner der Taster, die sie prüft, vom Fehler betroffen ist. Welche Taster eine Anforderung prüft, schreibst du je Anforderung in `betrifft` (Namen der Eingänge). Ohne `betrifft` zählt eine Anforderung nie auf diesem Weg; `elektro_logik_pruefen` weist darauf hin.

Regel für `betrifft`: die Taster, deren Wirkung die Anforderung prüft.

- Einschalten: der Ein-Taster. Die Aus-Taster stehen im Ausdruck nur als „nicht betätigt“ und gehören nicht dazu.
- Selbsthaltung: Ein-Taster und Aus-Taster, weil die Schaltung bis zum Ausschalten halten muss.
- Ausschalten, Not-Aus: der jeweilige Aus-Taster.
- Verriegelung, „Antrieb B nur mit Antrieb A“, „kein Anlauf ohne Befehl“: alle Taster, die den Antrieb beeinflussen können (der Fehler kann überall liegen).
- Hilfsanforderungen („läuft überhaupt einmal“): der Taster, der den Antrieb einschaltet.

Im Zweifel nimmst du lieber einen Taster zu viel: Dann zählt die Anforderung seltener auf diesem Weg, aber nie zu Unrecht.

Das Wissen ist Sache der KI: Die Lehrkraft bekommt weder eine Tabelle noch das Wort „betrifft“ zu sehen; sie sieht im Modus „Bewertung prüfen“, was eine Lösung mit einem einzelnen Fehler bekommt.

## Anlauf-Regel

Jeder Ausgang braucht eine `immer`-Anforderung der Form `steigt(Ausgang) -> Befehl`, es sei denn die Lehrkraft hat entschieden, dass sie fehlt (`anlaufschutz: false`). Nur sie findet ein gesetzt gebliebenes Flipflop, das einen Antrieb nach Abschaltung, Verriegelung oder Not-Aus ohne Befehl wieder anlaufen lässt. `elektro_logik_pruefen` meldet jeden Ausgang ohne sie.

## setzt_voraus: Pflicht in zwei Fällen

`setzt_voraus` nennt Anforderungen, die erfüllt sein müssen, damit die Punkte zählen; Kreise sind erlaubt. Ist eine Anforderung erfüllt, aber nicht angerechnet, nennt der Bericht die Voraussetzung, an der es scheitert. Ohne diese Kopplungen bekommt eine untätige Schaltung Punkte, und `elektro_logik_pruefen` meldet es.

1. **Sicherheitsanforderungen setzen nur eine Hilfsanforderung voraus**, nicht die volle Funktion: „Antrieb läuft überhaupt einmal“, Art `erreichbar`, 0 Punkte (`{ "id": "band_laeuft", "art": "erreichbar", "ausdruck": "M2", "punkte": 0, "text": "Das Band läuft überhaupt einmal (Hilfsanforderung)." }`). Sonst gilt „Not-Aus schaltet ab“ auch, wenn nie etwas läuft; setzt sie dagegen die volle Funktion voraus, kosten Punktverluste der Funktion auch richtige Sicherheitspunkte (Kaskade).
2. **Funktionsanforderungen „X schaltet Y ein“ setzen „Y läuft nur mit X an“ voraus** (`steigt(Y) -> X`). Sonst bekommt eine Schaltung, in der Y immer läuft, Punkte für „X schaltet Y ein“. Gekoppelt wird nur innerhalb desselben Antriebs: „S2 schaltet das Band ein“ setzt „Band läuft nur mit S2 an“ voraus, nicht „S1 schaltet die Mühle ein“.

Die Id `stabil` ist für die eingebaute Anforderung reserviert (Schwingen).

`betrifft` gilt auch für Hilfsanforderungen: Sie müssen auf diesem Weg zählen können, sonst zählt keine Anforderung, die sie voraussetzt.

## Bedingung muss eintreten (Wissen, keine Pflicht)

Eine `immer`-Anforderung der Form `A -> B` zählt nur, wenn `A` in der Schaltung irgendwann eintritt. Läuft die Mühle in einer Lösung nie, tritt „S1 und Q2 und … -> Q1“ nie ein, und die Anforderung ist „nicht angerechnet“: Die Situation, die sie prüft, kommt in dieser Schaltung nie vor. Eine Schaltung, in der ein Teil fehlt, bekommt so keine Punkte für Anforderungen, die diesen Teil in der Bedingung haben. Die Musterlösung muss jede Bedingung herbeiführen können, sonst bekommt sie nicht die volle Punktzahl, und `elektro_logik_pruefen` meldet es. Hilfsanforderungen „läuft überhaupt einmal“ bleiben nötig, weil Bedingungen wie „S2 betätigt“ auch in einer untätigen Schaltung eintreten.

## Gegenproben

Eine **Gegenprobe** ist eine gespeicherte Schaltung, die die Logikaufgabe richtig beurteilen muss. Sie dient als Nachweis, dass die Anforderungen das Gewünschte finden, und ist in der STACK-Frage zugleich ein Testfall. Der Editor bearbeitet sie nicht; du schreibst sie in `gegenproben` (`{ "name": "…", "schaltung": { "bloecke": [ … ] } }`, Format in `format.md`). Hat die Lehrkraft für eine Gegenprobe Punkte festgelegt, trägst du sie als `punkte` ein; die STACK-Frage nimmt sie als Punkte des Testfalls, und `elektro_logik_pruefen` meldet jede Gegenprobe, die andere Punkte bekommt. Ohne `punkte` zeigt der Testfall, was die Bewertung ergibt. Erfinde keine Soll-Punkte.

Lege an:

- mindestens **eine zweite richtige Lösung** mit anderem Aufbau als die Musterlösung; sie muss die volle Punktzahl bekommen,
- je Sicherheitsanforderung **eine gefährliche Lösung**, die genau diese Anforderung verletzt (Not-Aus am Ausgang statt im Flipflop, Band ohne Mühle, ein Flipflop, das nach dem Abschalten gesetzt bleibt),
- zu jeder Funktionsanforderung „X schaltet Y ein“ eine Lösung, in der Y ohne X läuft; bei ihr muss die Funktionsanforderung als „nicht angerechnet“ erscheinen.

Fertig, wenn `elektro_logik_bewerten` für jede Gegenprobe genau das meldet, was sie zeigen soll: die zweite richtige Lösung mit voller Punktzahl, jede gefährliche mit der einen verletzten Anforderung. Ein anderes Ergebnis heißt, die Anforderung oder die Gegenprobe ist falsch; behebe das, bevor du die Logikaufgabe prüfst. Erreicht die Musterlösung nicht die volle Punktzahl, fragst du die Lehrkraft (Entscheidung 9 im Skill).
