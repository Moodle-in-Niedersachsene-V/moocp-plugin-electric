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

Jede Anforderung zählt für sich. Sicherheit (Not-Aus, Verriegelung, Anlauf-Regel) bekommt mehr Punkte als Funktion. Es gibt weder Mindestpunkte noch einen festen Abzug je Fehler. Die Lehrkraft sieht die Punkte als Tabelle in Worten und kann die Bewertung im Editor auf der Seite „Ausprobieren“ an eigenen Lösungen ausprobieren (Schritt 4 im Skill); die Gewichte, die sie festlegt, gelten. Gegenproben mit `punkte` in bestehenden Aufgaben änderst du nur mit ihrem Ja.

## Ein einzelner Fehler

Punkte gibt es für das Verhalten der abgegebenen Schaltung. Ein einzelner Fehler kann deshalb viele oder alle Punkte kosten: Fehlt am Rücksetz-Eingang des Flipflops die Negation für den Aus-Taster (Öffner), läuft die Anlage nie an, und Einschalten, Halten und Ausschalten scheitern zusammen, obwohl der Weg vom Ein-Taster richtig ist. Erreicht die Lösung nach einer einzigen Änderung (Negation umschalten, Bausteintyp tauschen, Quelle eines Eingangs ändern) die volle Punktzahl, nennt die Rückmeldung die Stelle unter „Nur ein Fehler“. Die Punkte ändert das nicht. Bei Aufgaben mit Zeitbausteinen sucht die Bewertung keinen Einzelfehler.

In einer Übung beheben Lernende den Fehler und bekommen die Punkte. In einer Prüfung sieht die Lehrkraft den Fehler beim Nachbewerten und trägt Teilpunkte selbst ein. Anforderungen und `setzt_voraus` beschreiben Verhalten; wie schwer ein Fehler wiegt, urteilt die Lehrkraft.

## Anlauf-Regel

Jeder Ausgang braucht eine `immer`-Anforderung der Form `steigt(Ausgang) -> Befehl`, es sei denn die Lehrkraft hat entschieden, dass sie fehlt (`anlaufschutz: false`). Nur sie findet ein gesetzt gebliebenes Flipflop, das einen Antrieb nach Abschaltung, Verriegelung oder Not-Aus ohne Befehl wieder anlaufen lässt. `elektro_logik_pruefen` meldet jeden Ausgang ohne sie.

## setzt_voraus: Pflicht in zwei Fällen

`setzt_voraus` nennt Anforderungen, die erfüllt sein müssen, damit die Punkte zählen; Kreise sind erlaubt. Ist eine Anforderung erfüllt, aber nicht angerechnet, nennt der Bericht die Voraussetzung, an der es scheitert. Ohne diese Kopplungen bekommt eine untätige Schaltung Punkte, und `elektro_logik_pruefen` meldet es.

1. **Sicherheitsanforderungen setzen nur eine Hilfsanforderung voraus**, nicht die volle Funktion: „Antrieb läuft überhaupt einmal“, Art `erreichbar`, 0 Punkte (`{ "id": "band_laeuft", "art": "erreichbar", "ausdruck": "M2", "punkte": 0, "text": "Das Band läuft überhaupt einmal (Hilfsanforderung)." }`). Mit Zeitbausteinen gibt es `erreichbar` nicht; dann ist die Hilfsanforderung ein `zeitablauf` mit 0 Punkten (`zeit.md`). Sonst gilt „Not-Aus schaltet ab“ auch, wenn nie etwas läuft; setzt sie dagegen die volle Funktion voraus, kosten Punktverluste der Funktion auch richtige Sicherheitspunkte (Kaskade).
2. **Funktionsanforderungen „X schaltet Y ein“ setzen „Y läuft nur mit X an“ voraus** (`steigt(Y) -> X`). Sonst bekommt eine Schaltung, in der Y immer läuft, Punkte für „X schaltet Y ein“. Gekoppelt wird nur innerhalb desselben Antriebs: „S2 schaltet das Band ein“ setzt „Band läuft nur mit S2 an“ voraus, nicht „S1 schaltet die Mühle ein“.

Die Id `stabil` ist für die eingebaute Anforderung reserviert (Schwingen).

## Bedingung muss eintreten (Wissen, keine Pflicht)

Eine `immer`-Anforderung der Form `A -> B` zählt nur, wenn `A` in der Schaltung irgendwann eintritt. Läuft die Mühle in einer Lösung nie, tritt „S1 und Q2 und … -> Q1“ nie ein, und die Anforderung ist „nicht angerechnet“: Die Situation, die sie prüft, kommt in dieser Schaltung nie vor. Eine Schaltung, in der ein Teil fehlt, bekommt so keine Punkte für Anforderungen, die diesen Teil in der Bedingung haben. Die Musterlösung muss jede Bedingung herbeiführen können, sonst bekommt sie nicht die volle Punktzahl, und `elektro_logik_pruefen` meldet es. Hilfsanforderungen „läuft überhaupt einmal“ bleiben nötig, weil Bedingungen wie „S2 betätigt“ auch in einer untätigen Schaltung eintreten.

## Gegenproben

Eine **Gegenprobe** ist eine gespeicherte Schaltung, die die Logikaufgabe richtig beurteilen muss. Sie dient als Nachweis, dass die Anforderungen das Gewünschte finden, und ist in der STACK-Frage zugleich ein Testfall. Der Editor bearbeitet sie nicht; du schreibst sie in `gegenproben` (`{ "name": "…", "schaltung": { "bloecke": [ … ] } }`, Format in `format.md`). Hat die Lehrkraft für eine Gegenprobe Punkte festgelegt, trägst du sie als `punkte` ein; die STACK-Frage nimmt sie als Punkte des Testfalls, und `elektro_logik_pruefen` meldet jede Gegenprobe, die andere Punkte bekommt. Ohne `punkte` zeigt der Testfall, was die Bewertung ergibt. Erfinde keine Soll-Punkte.

Lege an:

- mindestens **eine zweite richtige Lösung** mit anderem Aufbau als die Musterlösung; sie muss die volle Punktzahl bekommen,
- je Sicherheitsanforderung **eine gefährliche Lösung**, die genau diese Anforderung verletzt (Not-Aus am Ausgang statt im Flipflop, Band ohne Mühle, ein Flipflop, das nach dem Abschalten gesetzt bleibt),
- zu jeder Funktionsanforderung „X schaltet Y ein“ eine Lösung, in der Y ohne X läuft; bei ihr muss die Funktionsanforderung als „nicht angerechnet“ erscheinen.

Fertig, wenn `elektro_logik_bewerten` für jede Gegenprobe genau das meldet, was sie zeigen soll: die zweite richtige Lösung mit voller Punktzahl, jede gefährliche mit der einen verletzten Anforderung. Ein anderes Ergebnis heißt, die Anforderung oder die Gegenprobe ist falsch; behebe das, bevor du die Logikaufgabe prüfst. Erreicht die Musterlösung nicht die volle Punktzahl, fragst du die Lehrkraft (Entscheidung 8 im Skill).
