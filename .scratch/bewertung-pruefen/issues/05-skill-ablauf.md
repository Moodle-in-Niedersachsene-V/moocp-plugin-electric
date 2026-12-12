# 05 Skill: Ablauf mit „Bewertung prüfen“

Status: resolved
Blocked by: 04

Abschnitt 5 der [Spec](../spec.md).

## Auftrag

- `skills/elektro-logikaufgabe/SKILL.md`: Schritt 3 ohne Tabelle in Worten; nach `elektro_logik_pruefen` den Modus öffnen; Gespräch über Abweichungen wie in Spec Abschnitt 4 (nachfragen, was gemeint ist, Änderung in Worten vorschlagen, auf Ja warten, Modus erneut). Entscheidung 6 anpassen. Beim Ändern: Modus, sobald sich Anforderungen, Punkte oder Verhalten der Musterlösung ändern.
- `references/anforderungen.md`: Tabelle für die Lehrkraft entfällt; Regel aus Ticket 01 als Wissen.
- `test/skills_test.dart` grün; Hauptaufgaben in `docs/design.md` und README aktualisiert; CHANGELOG.

## Comments

- Umgesetzt in `SKILL.md`: Schritt 3 (ableiten, `elektro_logik_pruefen`, Gegenproben bewerten, keine Tabelle für die Lehrkraft) und Schritt 4 (Modus öffnen, zwei Sätze an die Lehrkraft, Gespräch je Abweichung mit Ja vor der Änderung, Modus erneut bis keine Abweichung bleibt; Schema nie ohne Rückfrage passend biegen, Soll-Punkte nie ändern). Entscheidung 6 neu gefasst: die Spalte „Kein Punkt, wenn …“ entfällt für die Lehrkraft, `betrifft` bleibt Pflicht der KI (Regel in `anforderungen.md`, Abschnitt „Ein einzelner Fehler“). Ändern: Modus bei geänderten Anforderungen, Punkten oder Verhalten der Musterlösung, nicht bei „nur Form“.
- `anforderungen.md`: Tabelle entfällt; die Regel „Bedingung muss eintreten“ stand als Wissen schon da (Ticket 01). Verweis auf die Entscheidung der Musterlösung korrigiert (9 statt 8).
- `docs/design.md` (Hauptaufgaben 1 und 2), README (Schritte 3 und 4) und CHANGELOG angepasst.
