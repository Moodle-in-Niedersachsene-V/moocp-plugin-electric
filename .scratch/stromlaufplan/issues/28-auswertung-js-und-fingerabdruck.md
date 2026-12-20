# 28 Gemeinsames auswertung.js, Plan-Auswerter, Fingerabdruck

Status: ready-for-agent
Meilenstein: 3
Blocked by: 24, 27
Merkmale: berührt die Logikaufgabe, riskant

## Ziel
Die Auswertungshilfen (Hash, Text, Punkte-Zeichenkette) sind gemeinsam, und der Plan bekommt seinen Fingerabdruck als `ans1`.

## Umfang
- Architektur, Abschnitt 6 (Verschieben und „What `ans1` is“).
- `web/gemeinsam/kern/auswertung.js` (global `ElektroAuswertung`): `kennzeichen`, `bereinigeText`, Formatierer `punkte;z;text`, `huelle`, `angerechnet`, unverändert aus `web/logik/kern/logo-pruef.js` verschoben; `LogoPruef.kennzeichen` usw. bleiben als Wiederausfuhren. UMD-Kopf wie in Ticket 24.
- `web/stromlaufplan/kern/plan-pruef.js`: Auswerter des Plans, `PlanPruef.fingerabdruck(schaltung)` = `[1, anzahlBauteile, anzahlLeitungen, h1, h2]` mit zwei 31-Bit-Hashes (Multiplikatoren 1000003 und 1299709) über die Prüfform: Bauteile nach `id` mit `typ`, `x`, `y`, `dreh`, getrimmtem `bmk`, `anschluesse`, `zeit`, `laenge`, `leiter`, `inneres`; Leitungen nach `id`; Strompfade nach `x`; ohne `text`, `lage`, `fest` und Textbauteile. `z` der Auswertung über die Fingerabdruckzahlen.
- Lader wie in Ticket 24 (`StackQuellen`, `JsPruefkern.laden`, `erstellen.html`, `szene.html`, Ladeliste in `test/support/kern_zugriff.dart`, `test/support/plan_kern_zugriff.dart`).

## Abnahme
- Der Logik-Hash bleibt identisch; Tests der Logikaufgabe laufen unverändert, vor allem `abnahme_test.dart` (Hash gegen `lk_abnahme`), `frage_abnahme_test.dart`, `pruefkern_test.dart`, `bedingung_test.dart`, `verhalten_test.dart`, `korrektur_test.dart`, `teilloesungen_test.dart`; Liste wie in Ticket 24. Läuft Maxima nicht, wird das gemeldet.
- Neuer Test `test/stromlaufplan/fingerabdruck_test.dart`: stabil gegen Feldreihenfolge und gegen Versatz von Beschriftungen, ändert sich bei geänderter Verdrahtung.
- `einbettung_test.dart` deckt die neuen Dateien ab; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- `logo-abnahme.mac` bleibt unverändert und an seinem Ort (`abnahme_test.dart` liest es per Pfad); eine zweite Maxima-Fassung ist nicht nötig (Architektur, Abschnitt 6, „Second Maxima core“).
- Hashkollisionen sind keine Sicherheitsfrage: das Geheimnis ist `lk_schluessel`.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
