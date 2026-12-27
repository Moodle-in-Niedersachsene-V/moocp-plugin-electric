# 0028 Planungsgespräch vor dem Bauen

Status: gilt.

Eine Aufgabe hat viele Einstellungen: Ort in Moodle, Vorgabe und Sperre, was bewertet wird, Beschriftung, Schalter für Schüler. Lehrkräfte wissen meist nicht, dass es sie gibt und was sie bewirken.

## Entscheidung

**Die KI beginnt das Gespräch von selbst**, sobald bei einer neuen Aufgabe etwas nicht entschieden ist. Entschieden ist, was die Lehrkraft gesagt, bestätigt oder der KI überlassen hat; eine Ableitung der KI ist nur eine Empfehlung. Vorher entsteht nichts, auch kein Entwurf im Editor.

**Ein Thema je Nachricht**, mit Möglichkeiten, Folgen und Empfehlung. Am Ende stimmt die Lehrkraft einer Zusammenfassung zu. „Mach du“ kürzt jederzeit ab.

**Einzelne Moodle-Einstellungen fragt sie nicht ab.** Sie folgen weiter aus dem Zweck ([ADR 0026](0026-abgabe-ueber-den-abgabebaustein.md)) und werden als Folge für Schüler und Lehrkraft genannt.

**Der gemeinsame Teil steht einmal im Repository** (`skills/gemeinsam/`), und der Bau kopiert ihn in jeden Skill.

## Verworfen

- **Alle Fragen gebündelt in einer Nachricht mit Vorschlägen:** Wer die Möglichkeiten nicht kennt, nickt eine solche Liste ab.
- **Schalter still nach dem Zweck setzen und auf die Häkchen im Editor verweisen:** Die Lehrkraft erfährt dann nicht, was sie bewirken.
- **Das Gespräch nur anbieten:** Wer nicht weiß, dass es etwas zu entscheiden gibt, lehnt ab.
- **Auf einen fremden Grilling-Skill verweisen:** Er ist bei Lehrkräften nicht installiert.
- **Ein eigener dritter Skill oder ein Verweis in den Ordner des anderen Skills:** Skills werden einzeln installiert; ob einer den anderen findet, ist nicht gesichert.
