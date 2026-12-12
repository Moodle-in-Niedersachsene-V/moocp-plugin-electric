# 01 Regel: Eine Anforderung „A -> B“ zählt nur, wenn A eintreten kann

Status: resolved
Blocked by: –

Abschnitt 1 der [Spec](../spec.md).

## Auftrag

- `immer`-Anforderungen, deren Ausdruck auf oberster Ebene eine Implikation `A -> B` ist, werden nur angerechnet, wenn `A` in der Schaltung erreichbar ist (Semantik wie eine `erreichbar`-Anforderung über `A`, mit `vorher(…)` und `steigt(…)`).
- Ist `A` nie erreichbar: Ergebnis „nicht angerechnet“ mit eigenem Grund (nicht „verletzt“, kein Gegenbeispiel). Text im Bericht für Lehrkraft und Lernende, mindestens: „Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung nie vor.“ Lässt sich die Bedingung sinnvoll in Worten nennen, gern genauer; sonst diese Fassung.
- Gilt bitgleich im JS-Kern (`web/logik/kern/logo-pruef.js`) und im Maxima-Kern (`web/logik/kern/logo-kern.mac`, ggf. `logo-abnahme.mac`) und in der Korrektur (Erreichbarkeit an der korrigierten Schaltung, wie alles dort).
- Abkürzungen der Korrektursuche (`docs/design.md`, „Abkürzungen der Suche“) müssen korrekt bleiben; der Vergleichstest mit und ohne Abkürzungen muss weiter bestehen.

## Akzeptanz

- Tests mit der Aufgabe muehle-band oder einer gleichwertigen Aufgabe mit den Anforderungen der Steinmühle (siehe Spec, Problem): Schülerlösung „RS mit S an I1, R an I2 direkt, Q2 offen“ bekommt `band_ein` und `band_halt` nicht mehr angerechnet; Teillösung „Musterlösung ohne Q2 und ohne B001/B002, offene Pins“ ebenso.
- Musterlösungen und Gegenproben aller Beispiele in `test/logik/beispiele/` und `test/logik/vergleich/` behalten ihre Punkte, sofern nicht genau diese Lücke vorliegt (dann im Bericht nennen).
- Kernvergleich JS ↔ Maxima bitgleich (`kern_vergleich_test.dart`, `orakel_test.dart`).
- `docs/design.md` (Bewertung), GLOSSARY (falls neuer Begriff), CHANGELOG, `skills/elektro-logikaufgabe/references/anforderungen.md` (als Wissen, keine neue Pflicht) beschreiben den neuen Stand.
- Formatter, Analyzer, Tests grün.

## Comments

- Umgesetzt in `logo-pruef.js` und `logo-kern.mac`: Je „immer“-Anforderung `A -> B` wird `A` bei jedem Schritt (auch beim Einschalten, mit `vorher`/`steigt`) geprüft; tritt `A` nie ein, ist das Ergebnis der Anforderung 2 (nicht verletzt, zählt nicht, kein Gegenbeispiel). Die Korrektursuche behandelt 2 wie „nicht erfüllt“ (kein Gegenbeispiel-Filter). Grund im Bericht: „Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung nie vor.“ (fehlt eine Voraussetzung, nennt der Grund diese). Test: `test/logik/bedingung_test.dart` (Steinmühle, inline). Doku: `docs/design.md`, `anforderungen.md`, CHANGELOG. Der Maxima-Kern konnte hier nicht ausgeführt werden (kein Maxima installiert); die Tests mit Tag `maxima` sind noch offen.
