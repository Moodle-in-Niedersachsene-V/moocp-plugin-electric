# 01 ADR-Entwürfe und Glossar

Status: ready-for-agent
Meilenstein: 1
Merkmale: parallel möglich

## Ziel
Die Begriffe und Entscheidungen der Stromlaufplanaufgabe stehen einmal definiert in `GLOSSARY.md` und als ADR-Entwürfe in `docs/adr/`, damit alle folgenden Tickets dieselbe Sprache benutzen.

## Umfang
- `docs/adr/0013-…` bis `docs/adr/0020-…`: acht Entwürfe mit Kontext, Entscheidung, verworfenen Alternativen und Gründen. Titel, Inhalt und verworfene Optionen stehen in Architektur, Abschnitt 11; die Gründe stehen in den Abschnitten 1.1, 2.3, 3.3, 3.4, 4, 5.2, 6 und 7.0. Namen nach dem Muster der vorhandenen ADRs (`docs/adr/`), Dateinamen ohne Umlaute.
- 0013 ergänzt ADR 0009 ausdrücklich für diese Funktion (Formregeln mit eigenen Punkten); `docs/adr/0009-punkte-nur-nach-verhalten.md` vorher lesen und nicht ändern.
- `GLOSSARY.md`: Einträge Stromlaufplanaufgabe, Betriebsmittel, Hauptsymbol, Vorgabe, Formregel, Strompfad, Prüfform, Fingerabdruck. Bestehende Einträge (z. B. Vorgabe) nicht doppeln, sondern ergänzen, falls es sie schon gibt.

## Abnahme
- Die in den Tickets 02 bis 46 benutzten Begriffe sind genau einmal definiert.
- Jeder ADR nennt die verworfenen Optionen mit Gründen wie in Architektur, Abschnitt 11.
- ADRs sind als Entwurf gekennzeichnet; sie werden in Ticket 43 endgültig.
- Kein Code geändert; Markdown ohne harte Zeilenumbrüche, Deutsch mit Umlauten.

## Hinweise
- Die Entscheidungsnummern der Spezifikation sind die aktuellen: Probe ohne Moodle ist 26, geteilte Ansicht 24, Naht für inneres Verhalten 25 (`.scratch/stromlaufplan/spec.md`).

## Comments
