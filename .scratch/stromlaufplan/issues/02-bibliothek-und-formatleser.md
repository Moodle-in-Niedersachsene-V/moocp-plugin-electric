# 02 Bauteilbibliothek und Formatleser

Status: resolved
Meilenstein: 1

## Ziel
Die Bauteiltabelle und der Leser für das Schaltungsformat existieren als reiner Kern ohne DOM, samt Testzugriff aus Dart über QuickJS; ungültige Pläne werden mit Meldung abgelehnt.

## Umfang
- `web/stromlaufplan/kern/plan-bibliothek.js` (`PlanBibliothek`): deklarative Tabelle mit allen Typen aus Architektur, Abschnitt 2.1, Eintragsform aus Abschnitt 2, Anschlussschlüssel (`o`/`u`, `o1…u3`, `u1,v1,w1`, `w2,u2,v2`, `s`), Anschlussregeln und `auswahl`-Listen aus 2.2, Näherungsschalter nach 2.4. Anschlusspositionen für alle vier Drehungen (0/90/180/270).
- `web/stromlaufplan/kern/plan-sim.js` (`PlanSim`): nur `PlanSim.lies(schaltung)` mit `fehler[]` nach Architektur, Abschnitt 1.1 (unbekannter `typ`, doppelte `id`, nicht rechtwinklige oder rasterfremde `punkte`, fehlende Ziele von `von`/`nach`) und den Betriebsmittel-Konflikten aus Abschnitt 2.3. Unbekannte Felder bleiben unverändert erhalten.
- `test/support/plan_kern_zugriff.dart`: Ladehilfe für die Kerndateien in QuickJS, nach dem Muster von `test/support/kern_zugriff.dart`.

## Abnahme
- Jeder Typ aus Abschnitt 2.1 ist vorhanden; die Anschlusspositionen stimmen für alle vier Drehungen.
- Alle Gültigkeitsfehler aus 1.1 und 2.3 werden gemeldet; ein ungültiger Plan liefert die Meldung.
- Neue Tests: `test/stromlaufplan/bibliothek_test.dart`, `test/stromlaufplan/format_test.dart`, `test/stromlaufplan/einbettung_test.dart`.
- `einbettung_test.dart` führt `pruefeCode(ohneKommentareUndEinzug(…))` und `elementFehler` über jede neue JS-Datei aus (Architektur, Abschnitt 7.3); Ticket 02 legt ihn an, spätere Tickets erweitern die Dateiliste.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- Jede neue JS-Datei hält Architektur, Abschnitt 7.3 ein (keine mehrzeiligen Strings oder Template-Literale, keine verbotenen Wörter, SVG-Namensraum nie ausgeschrieben).
- Kern ist rein und deterministisch: keine Uhr, kein Zufall, keine Abhängigkeit von der Reihenfolge der Eingabefelder.
- Die Dateien `ausdruck.js` und `erkundung.js` sind hier noch nicht nötig.

## Comments
