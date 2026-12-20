# 29 Dart-Domäne und JsStromlaufplanPruefkern

Status: resolved
Meilenstein: 3
Blocked by: 28
Merkmale: berührt die Logikaufgabe

## Ziel
Aufgabe, Plan und Bericht sind als unveränderliche Dart-Modelle vorhanden, und der JS-Kern ist über QuickJS erreichbar.

## Umfang
- Architektur, Abschnitt 8.1 (Struktur), 8.2 (Schnittstelle) und 8.6 (erste Zeile: `json_lesen`).
- `lib/features/stromlaufplan/domain/`: `stromlaufplanaufgabe.dart` (`Stromlaufplanaufgabe`, `Betriebsmittel`, `PlanAnforderung`, `Beschriftung`, `PlanGegenprobe`), `stromlaufplan.dart` (hält unbekannte Felder), `plan_bericht.dart`, `plan_pruefkern.dart` (Schnittstelle `StromlaufplanPruefkern`).
- `lib/features/stromlaufplan/data/`: `plan_quellen.dart`, `js_plan_pruefkern.dart` (`JsStromlaufplanPruefkern`: `bewerte`, `schaltungsfehler`, `aufgabeFehler`, `steigende`, `formverstoesse`, `fingerabdruck`, `auswertung`, `kuerzeAuswertung`, `kennzeichen`, `vergleiche`, `teilloesungen`, `netzliste`, `strukturSchluessel`, `freigeben`), `plan_klebstoff.dart` (JS-Klebstoff `ElektroPlanKern`). Aufrufe laufen wie `JsPruefkern._rufe` über JSON hin und zurück. Lädt `ausdruck.js`, `auswertung.js`, `erkundung.js`, `plan-bibliothek.js`, `plan-sim.js`, `plan-pruef.js`.
- Kern-Verschiebung nach `lib/core/json/json_lesen.dart`: `JsonObjekt`, `jsonDecodeOderFehler`, `FormatFehler` aus `lib/features/logik/domain/json_lesen.dart`; die Logikdatei behält eine Wiederausfuhr und `typedef LogikFormatFehler = FormatFehler`, die öffentliche API ändert sich nicht, kein Import in Logikcode oder Tests wird angepasst.
- Funktionen von `vergleiche`, `teilloesungen`, `netzliste`, `strukturSchluessel` werden im Klebstoff angelegt, soweit der JS-Kern sie hat; fehlt Logik (z. B. `vergleiche` in `PlanPruef`), baut Ticket 39 sie dort.

## Abnahme
- JSON-Hin-und-zurück ohne Verlust unbekannter Felder.
- Neue Tests `test/stromlaufplan/stromlaufplanaufgabe_test.dart` und `test/stromlaufplan/plan_pruefkern_test.dart` (Beispiele aus Ticket 03 treffen ihr erwartetes Ergebnis über QuickJS).
- Die Tests der Logikaufgabe laufen unverändert.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Domäne ist rein (keine Abhängigkeit von Lieferweg oder Infrastruktur), Pfeile zeigen nach innen (`.claude/rules/core.md`).
- Der öffentliche Rückgabetyp der Logikbibliothek darf sich durch die Verschiebung nicht ändern.

## Comments

- Stand: `vergleiche`, `teilloesungen` und `strukturSchluessel` sind nicht angelegt, weil der JS-Kern sie nicht hat (Tickets 30 und 39). `formverstoesse` nimmt zusätzlich die Aufgabe; `aufgabeFehler` gibt eine Liste von Sätzen zurück. `bewerte` rechnet in einem Zug; die Suche in Scheiben mit Abbruch gehört zu Ticket 30. Offen für Ticket 35: `findeWebOrdner` liegt noch in der Datenschicht der Logikaufgabe und wird von der Plan-Datenschicht benutzt; die Kürzung der Auswertung steht in beiden Klebstoffen fast gleich und gehört nach `auswertung.js`.
