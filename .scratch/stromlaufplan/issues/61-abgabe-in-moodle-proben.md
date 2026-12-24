# 61 Abgeben aus dem Editor in einem Moodle-Testkurs proben

Status: ready-for-human

## Ziel

Belegen, was sich ohne Moodle nicht prüfen lässt ([ADR 0026](../../../docs/adr/0026-abgabe-ueber-den-abgabebaustein.md)): dass der Ablauf mit einem Testlernenden trägt, für beide Editoren und beide Zwecke.

## Was zu tun ist

- **Einrichten** mit dem Skill, einmal als Übung, einmal als Bewertung: Fragt die KI nach dem Zweck statt nach Einstellungen? Element, `abgabebaustein_setzen`, rotes Fenster.
- **Als Testlernender:** „Abgeben“, speichern, Aufgabe neu öffnen: Steht der Stand im Editor? Weiterarbeiten, Streifen lesen, neu abgeben. „Abgabe bearbeiten“ ohne Speichern verlassen. Auch mit TinyMCE als Texteditor und einem großen Plan mit LOGO!.
- **Übung:** Sieht die Lehrkraft die gespeicherte Fassung, obwohl sie ein Entwurf ist? Bleibt der Entwurf beliebig oft bearbeitbar?
- **Bewertung:** „Aufgabe abgeben“: Knopf im Editor weg, Stand noch da? Verhalten nach Fälligkeit und letzter Abgabemöglichkeit. Zurücksetzen in den Entwurf und ein weiterer Versuch: Was davon behält den Stand?
- **Als Lehrkraft:** Text einer Abgabe kopieren und mit „Aus Zwischenablage laden“ in der Aufgabe und im Erstellmodus öffnen.
- Moodle-App und Firefox: Der Weg von Hand bleibt verständlich.

## Fertig wenn

- Die Beobachtungen stehen unter `## Comments`; Mängel haben eigene Tickets.
- Die Sätze „noch nicht ausprobiert“ in README, ADR 0026 und beiden Skills stimmen mit dem Ergebnis überein, ebenso die Tabelle der Einstellungen in den Skills.

## Hinweise

- Vorher trocken ansehen: `docs/images/quelle/abgabe.html` (README, „Entwicklerseiten“).
