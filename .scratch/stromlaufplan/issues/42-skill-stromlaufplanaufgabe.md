# 42 Skill elektro-stromlaufplanaufgabe

Status: resolved
Meilenstein: 4
Blocked by: 39, 40
Merkmale: parallel möglich

## Ziel
Eine Anleitung für die KI zum Erstellen und Ändern von Stromlaufplanaufgaben steht als Skill bereit.

## Umfang
- Architektur, Abschnitt 8.3 (Werkzeuge), Abschnitt 1 (Formate), Abschnitt 10 Punkt 8 (Zeitreihenfolge); Spezifikation, Entscheidungen 1, 12, 14, 21, 22.
- Skill `elektro-stromlaufplanaufgabe`: `SKILL.md`, `references/format.md`, `references/anforderungen.md`, `references/einsatzort.md` (Pfad nach der Struktur des Skills der Logikaufgabe, vorher dort nachsehen), Eintrag in `plugin.json`.
- Inhalt: Format der Aufgabe und des Plans, Spaltenkonvention für Bauteilpositionen, Gegenproben, Fragen an die Lehrkraft im Gespräch (Kategorien Funktion, Sicherheit, Absicherung, Kennzeichen, Anschlüsse, Strompfade, je mit zwei Sätzen Erklärung, Sicherheit vorausgewählt; Beschriftungsstufen), Hinweis „Anforderungen dürfen nicht davon abhängen, welches von zwei gleichzeitig gestarteten Zeitrelais zuerst abläuft“, `vorgabe_gesperrt`, Motorschutzrelais für Steuerung und Motorschutzschalter ohne Steuerung als Bauteile.
- `test/skills_test.dart` erweitert.

## Abnahme
- `test/skills_test.dart` grün und deckt den neuen Skill ab.
- Die Texte nennen die Werkzeuge mit ihren genauen Namen (`elektro_stromlaufplan_…`).
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Die Texte erwähnen keine anderen Projekte oder Programme.
- Keine Anforderungen erfinden, die weder in der Spezifikation noch in der Architektur stehen.

## Comments

- Stand: Skill mit `SKILL.md` und drei Referenzen; das Beispiel der Formatreferenz läuft ohne Meldung durch die Aufgabenprüfung (24 von 24). Wo Spezifikation und Code abweichen, folgt der Skill dem Code: fünfte Formregel `zeitrelais`; Punkte für Kennzeichen, Anschlüsse und Strompfade nur bei passender Beschriftungsstufe; Betriebsmittel schreibt immer die KI; keine Suche „nur ein Fehler“; ein Schutzorgan nennt die Aufgabe nur, wenn eine Anforderung von seinem Auslösen spricht. Nicht geprüft: die Gesprächsführung mit einer echten KI.
