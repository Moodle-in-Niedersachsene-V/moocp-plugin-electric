# 15 Skill „logikaufgabe“

Status: resolved
Blocked by: 14

`skills/logikaufgabe/SKILL.md` mit `references/`. Inhalt aus der CLAUDE.md des Baukastens (Entscheidungen der Lehrkraft, Arbeitsanweisung, fachliche Regeln, Muster), angepasst an die Werkzeuge. Dazu die Beratung (L7): Beschreibung, die auf die Fachwörter der Lehrkräfte reagiert, ohne dass „Logikaufgabe“ fällt; Angebot mit didaktischem Vorschlag; Wahl des Einsatzorts mit den Grenzen aus ADR 0004 und 0005; Testeinstellungen für dauerhaftes Üben. Skill `mattpocock-skills:writing-for-agents` beachten.

Akzeptanz: Durchspielen zweier Gespräche (Lehrkraft fragt nach einer Lernsituation Steuerungstechnik ohne die Funktion zu kennen; Lehrkraft will eine bewertete Prüfung) mit dem Entwickler.

## Comments

Umsetzung (2026-12-11): `skills/logikaufgabe/SKILL.md` (Beschreibung mit Fachwörtern der Lehrkraft; Abschnitte Anbieten, Einsatzort wählen, Entscheidungen der Lehrkraft, Anlegen, Ändern, Bewerten) mit `references/format.md`, `anforderungen.md`, `einsatzort.md`. Ausgeliefert über `skills` in `plugin.json` und das Kopieren von `skills/` in `bauen.ps1`/`bauen.sh` (schon vorhanden). `test/skills_test.dart` prüft Kopf, Verweise, Werkzeugnamen und fehlende Verweise auf den Baukasten. Moodle-Regeln stehen nicht im Skill, er verweist auf `moodle` und `moodle-fragen`. Offen: das Durchspielen der zwei Gespräche mit dem Entwickler (Akzeptanz); fachliche Rückfragen siehe Bericht.

Prüfung (2026-12-11): Tests grün. Offene Frage 1 (neue Version) gelöst: `elektro_logik_frage` nimmt als `vorlage` auch die von moocp gelesene XML der bestehenden Frage und übernimmt Kennung (`<!-- question: id -->`) und Sachnummer (`vorgaengerAusStackXml`); `stackVersionAusVorlage` liest auch das mehrzeilige Exportformat. Antwort zu 5: Gegenproben ohne „erwartet“ sind so gewollt, der Testfall hält fest, was der Prüfkern liefert, und sichert die Gleichheit von JS- und Maxima-Kern. Akzeptanz (zwei Gespräche) steht aus.
