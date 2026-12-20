# 27 Formregeln

Status: ready-for-agent
Meilenstein: 3
Blocked by: 26, 21
Merkmale: parallel möglich

## Ziel
Die fünf Formregeln (Kennzeichen, Anschlüsse, Strompfade, Absicherung, Zeitrelais) werden als Zeilen von `anforderungen` mit `art: "form"` bewertet.

## Umfang
- Architektur, Abschnitt 5.2 (alle fünf Regeln, Meldungen, Punkteregel), Abschnitt 1.2 (Zeilen mit `art: "form"` und `regel`), Abschnitt 2.2 (Anschlussregeln), Spezifikation, Entscheidungen 9 bis 14.
- `web/stromlaufplan/kern/plan-pruef.js`: jede Regel liefert `verstoesse: [{ bauteile: [ids], text }]`; Punkte einer Formzeile `max(0, punkte − Anzahl Verstöße)`, nur angerechnet bei erfüllter Hülle von `setzt_voraus`; Schienen und Text werden nie beurteilt. Strompfade nutzen `PlanSim.zweige` aus Ticket 21 und doppeln die Zweigbildung nicht.
- Aufgabenprüfung ergänzt (`pruefen`): Formzeile mit Punkten bei Stufe `automatisch` (geschenkte Punkte), `setzt_voraus` auf eine Formzeile, unbekannte `regel`, Musterlösung ohne Verstoß gegen alle fünf Regeln (egal ob die Aufgabe sie bewertet).
- Berichtszeile je Zeile mit `art`, `kategorie`, `regel`, `verstoesse`.

## Abnahme
- Neuer Test `test/stromlaufplan/formregeln_test.dart`: je Verstoßart ein Fall, dazu ein sauberer Plan; leerer Plan erhält keine Formpunkte.
- Der Musterlösungs-Verstoßtest findet gezielt eingebaute Fehler in den Beispielen (Anschlüsse 23-24 statt 33-34, doppelte Ordnungsziffer, falscher Kennbuchstabe).
- `einbettung_test.dart` bleibt grün; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Die Formregeln lesen nie die Musterlösung (Spezifikation, Entscheidung 10).
- Architektur, Abschnitt 10, Punkte 4, 5 und 7: Reihenfolge der Anschlussnummern nicht prüfen, führendes „-“ im Kennzeichen annehmen und ignorieren, Lampenklemmen nicht prüfen; falls das Review 1 (Ticket 23) anders entschieden hat, dessen Kommentar zuerst lesen.
- Formzeilen sind eine bewusste Ergänzung zu ADR 0009 (ADR-Entwurf 0013).
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments

- Aus dem Bau des Planmodells (Ticket 18): `strukturSchluessel()` des Modells enthält keine Lagen (wie beim Logikeditor und nach Architektur, Abschnitt 8.4). Die Formregel `strompfade` liest aber Lagen: Wer ein Bauteil in einen anderen Zweig schiebt, ändert das Ergebnis dieser Regel, ohne dass sich der Schlüssel ändert. Beim Bau der Formregeln und der Einordnung von Änderungen (`NurForm`) entscheiden, ob das so bleiben darf oder ob die Zweigfolge in den Schlüssel gehört.
