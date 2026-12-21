# 45 Öffentliche Bibliothek für andere Dart-Programme

Status: resolved
Meilenstein: 5
Blocked by: 44, 39

## Ziel
Andere Dart-Programme können Stromlaufplanaufgaben aus Fragenvariablen lesen und Abgaben nachrechnen, ohne dass das Plugin läuft.

## Umfang
- Architektur, Abschnitt 8.5; Spezifikation, Entscheidung 2 (Bibliothek für andere Dart-Programme).
- `lib/stromlaufplan.dart`: exportiert `JsStromlaufplanPruefkern`, `aufgabeAusFragenvariablen`, `frageDatenAusFragenvariablen`, `rechneAbnahmeNach` (`ans1` Fingerabdruck, `ans2` Plan, `ans3` Auswertung; Ergebnis `AbnahmeUnlesbar` oder `AbnahmeGerechnet{antwortPasst, bestaetigt, auswertung, bericht}`), `netzliste`, `vergleicheAufbau` („im Zweifel verschieden“) und die Domänentypen. Nur Zeichenketten hinein (ADR 0012). Die Funktionsnamen entsprechen denen in `lib/logik.dart`; wer beide benutzt, importiert mit Präfix. Jeder Leser liefert null für den Marker der anderen Funktion.
- README um den Abschnitt zur Bibliothek ergänzt.

## Abnahme
- Neuer Test `test/stromlaufplan/bibliothek_test.dart` (nur Zeichenketten, läuft ohne laufendes Plugin).
- `rechneAbnahmeNach` erkennt eine zu `ans1` nicht passende `ans2`.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- `docs/adr/0012-*` vor dem Anfassen der öffentlichen Schnittstelle lesen.
- Der Name der Testdatei ist gleich dem der Logik-Bibliothekstests unter `test/logik/`, liegt aber unter `test/stromlaufplan/`.
- Falls Ticket 44 das Format von `ans2` oder des Fragetexts geändert hat, gilt das geänderte Format.

## Comments

- Stand: `lib/stromlaufplan.dart` mit den Namen der Logikbibliothek; `netzliste` und `vergleicheAufbau` nehmen zusätzlich den Prüfkern, weil die Netze aus der Lage der Leitungen kommen. `AbnahmeGerechnet` trägt zusätzlich `neueAuswertung` (frisch aus `ans2` gerechnet). Ein Plan, den der Kern nicht vollständig lesen kann, gilt im Aufbauvergleich immer als verschieden. Die Testdatei heißt `oeffentliche_bibliothek_test.dart`, weil `bibliothek_test.dart` die Bauteiltabelle prüft. Die Leser der Logikbibliothek bleiben unverändert (nicht null für die andere Art). Nicht geprüft: ein echter Plan an der Zustandsgrenze.
