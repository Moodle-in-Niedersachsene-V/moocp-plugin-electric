# 03 Probelösungen erzeugen

Status: resolved
Blocked by: 01

Abschnitt 2 der [Spec](../spec.md).

## Auftrag

- Reine Funktion (JS-Kern, damit Editor und Plugin sie nutzen können; im Plugin über QuickJS wie die übrige Bewertung): aus Logikaufgabe → höchstens 5 Probelösungen, je mit Schaltung (mit Positionen, damit der Editor sie zeigen kann), Beschreibung in Lehrkraft-Sprache, Punkten und Bewertungsbild.
- Kandidaten, Bewertungsbild, Auswahlregeln 1–5 und Tiebreak genau wie in der Spec. Einzelfehler aus demselben Vorrat wie die Korrektursuche (kein zweiter Fehlerkatalog).
- Beschreibung: Teillösung „Q2 Mühle fehlt, nur der Rest ist gebaut“ (Nummer, Name, Bedeutung des Ausgangs); Einzelfehler in der Form der Rückmeldung an Lernende (`berichtAus`), nur ohne „vermutlich“.
- Laufzeit messen für muehle-band und die große Aufgabe; ist sie im Browser zu lang (> etwa 2 s), Kandidaten ohne Korrektursuche vorauswählen und nur die Gewählten voll bewerten. Messwerte in `docs/design.md`.

## Akzeptanz

- Deterministisch getestet; für muehle-band enthält die Auswahl die Teillösung „Q2 Mühle fehlt“.
- `docs/design.md` beschreibt Kandidaten, Auswahl und Messung; GLOSSARY „Probelösung“; CHANGELOG.
- Formatter, Analyzer, Tests grün.

## Comments

- Umgesetzt: `LogoPruef.probeloesungen(aufgabe)` und `probeSucher(aufgabe)` (in Stücken) in `web/logik/kern/logo-pruef.js`, `Pruefkern.probeloesungen` → `List<Probeloesung>` (`domain/probeloesung.dart`, `JsPruefkern`, `kern_klebstoff.dart`). `korrekturText` hat den Parameter `sicher` (ohne „vermutlich“). Tests: `test/logik/probeloesungen_test.dart`; die Steinmühle liegt jetzt in `test/support/steinmuehle.dart` (von `bedingung_test.dart` mit benutzt).
- Entscheidungen: Gleichstand bei Teillösungen entscheidet die mit mehr Bausteinen (sonst käme in der Steinmühle „Band fehlt“ vor „Mühle fehlt“); Regel 5 nimmt die nächste Anforderung, wenn kein Kandidat die mit den meisten Punkten verletzt; Auswahl auf Untergrenzen ohne Korrektursuche, Gewählte werden genau bewertet und rücken nach (Messung und Begründung in `docs/design.md`). In QuickJS dauert die große Aufgabe rund eine Minute, im Browser einige Sekunden.
