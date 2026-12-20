# 43 Dokumentation und Abschluss der Entscheidungen

Status: resolved
Meilenstein: 4
Blocked by: 41, 42
Merkmale: parallel möglich

## Ziel
README, Anforderungen, Entwurf, ADRs, Glossar und Änderungsprotokoll beschreiben den neuen Stand, und die ADR-Entwürfe sind endgültig.

## Umfang
- `README.md` (Nutzerteil und Entwicklerteil nach `.claude/rules/core.md`), `docs/requirements.md`, `docs/design.md` (Architektur und Bedienabläufe der Stromlaufplanaufgabe, nur Ist-Stand), `docs/adr/0013-…` bis `0020-…` endgültig, `GLOSSARY.md`, `CHANGELOG.md` (eine Überschrift je nennenswerter Änderung), Bilder in `docs/images/` falls Bildschirmfotos nötig sind.
- `.claude/rules/project.md`: die Regel zum Bewertungskern nennt beide Kernordner (`web/logik/kern/` und `web/stromlaufplan/kern/`).
- Die Arbeitsunterlage `architektur.md` dient als Quelle; was sie als Entwurf beschreibt, wird in `docs/design.md` als Stand beschrieben.

## Abnahme
- Die Dokumente stimmen mit dem Code überein; jede Information hat genau eine Heimat.
- Markdown ohne harte Zeilenumbrüche, Deutsch mit Umlauten; Dateien in `.claude/` auf Englisch.
- Alle ADRs sind keine Entwürfe mehr und nennen die verworfenen Optionen.

## Hinweise
- Der Abschnitt zur Bibliothek in README wird mit Ticket 45 ergänzt.
- Ticket 44 kann Größen messen, die die ADRs berühren (`ans2`, Fragetext); gegebenenfalls später nachziehen.

## Comments

- Stand: README, Anforderungen, Entwurf, ADRs 0013 bis 0020 (gelten), Glossar und Änderungsprotokoll beschreiben den gebauten Stand; vier Bildschirmfotos der Planaufgabe mit `docs/images/quelle/bilder.ps1` (nur die Planszenen gelaufen, die Logikbilder sind unverändert). Die ganze Testsuite lief danach grün (2139 Tests).
