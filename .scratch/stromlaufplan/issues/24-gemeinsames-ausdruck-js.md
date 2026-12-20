# 24 Gemeinsames ausdruck.js

Status: ready-for-agent
Meilenstein: 3
Blocked by: 16
Merkmale: berührt die Logikaufgabe, riskant

## Ziel
Die Anforderungssprache liegt in einer gemeinsamen Datei, die Logik- und Stromlaufplankern benutzen, und die Ergebnisse der Logikaufgabe bleiben Bit für Bit gleich.

## Umfang
- Architektur, Abschnitt 6 (Verschieben) und Abschnitt 5.1 („Language“).
- `web/gemeinsam/kern/ausdruck.js` (global `ElektroAusdruck`): `zerlege`, `parse`, `wert`, `werte` unverändert aus `web/logik/kern/logo-sim.js` verschoben; `parse(text, namen, optionen)` mit optionalem dritten Argument `optionen.funktionen` (Name → Auflöser des Arguments zu einem Eintrag des Namensraums, beim Parsen zu einer gewöhnlichen Variablen aufgelöst) und `optionen.muster` (Bezeichnermuster; Anlagenziffer wie `1Q1`). `LogoSim` übergibt weder das eine noch das andere.
- `web/logik/kern/logo-sim.js`: `LogoSim.parse` und `LogoSim.werte` bleiben als Wiederausfuhren; `namensraum` bleibt hier. Der UMD-Kopf holt das gemeinsame Modul über `require('../../gemeinsam/kern/…')` unter Node und aus dem Global sonst.
- Lader, die die gemeinsame Datei zuerst laden müssen: `StackQuellen` (die Felder `logoSim` und `logoPruef` liefern gemeinsame Datei plus Logikdatei), `JsPruefkern.laden`, `web/logik/editor/erstellen.html`, `docs/images/quelle/szene.html`, die Ladeliste in `test/support/kern_zugriff.dart` (nur diese Ladeliste), und `test/support/plan_kern_zugriff.dart`.

## Abnahme
- Die Tests der Logikaufgabe laufen unverändert, ohne Änderung einer Datei unter `test/logik/` (Architektur, Abschnitt 6, „Honest note“): `kern_vergleich_test.dart`, `orakel_test.dart` (Tag `maxima`), `pruefkern_test.dart`, `bedingung_test.dart`, `verhalten_test.dart`, `korrektur_test.dart`, `rueckfuehrung_test.dart`, `freie_pins_test.dart`, `fremde_ein_ausgaenge_test.dart`, `teilloesungen_test.dart`, `gegenproben_punkte_test.dart`, `frage_abnahme_test.dart`, `abnahme_test.dart`, `stack_frage_test.dart`, `element_datei_test.dart`, `bibliothek_test.dart`.
- Läuft Maxima auf dem Rechner nicht, werden `kern_vergleich_test.dart`, `orakel_test.dart` und `abnahme_test.dart` nicht ausgeführt; das wird ausdrücklich gemeldet, nicht angenommen.
- Neue Tests für die Erweiterung: `test/stromlaufplan/ausdruck_test.dart` (Funktionsnamen, Muster mit Anlagenziffer, `LogoSim` unverändert).
- `einbettung_test.dart` deckt `ausdruck.js` ab; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Rückfall, falls selbst die Ladeliste nicht angefasst werden soll: nicht herauslösen, sondern in der Stromlaufplan-Kern `logo-sim.js` laden (Architektur, Abschnitt 6, Ende); nur nach Rücksprache mit dem Entwickler.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.
- Das Prüfkern-Verhalten der Logikaufgabe darf sich nicht ändern; Spezialfälle sind verboten (`.claude/rules/project.md`).

## Comments
