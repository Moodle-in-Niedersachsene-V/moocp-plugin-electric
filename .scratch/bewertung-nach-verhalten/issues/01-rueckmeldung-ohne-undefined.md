# 01 Rückmeldung nennt „undefined“, wenn eine Anforderung keinen Text hat

Status: resolved
Blocked by: –

Unabhängig von der [Spec](../spec.md); steht hier vorn, weil Ticket 02 dieselbe Funktion umbaut.

## Befund

Hat eine Anforderung kein `text`, meldet `elektro_logik_bewerten` bei einer Anforderung, die wegen einer Voraussetzung nicht angerechnet wird: `nicht angerechnet: „undefined“ ist nicht erfüllt.` Ursache: `berichtAus` in `web/logik/kern/logo-pruef.js` setzt in `r.grund` den Text der fehlenden Voraussetzung ungeprüft ein (`anf[fehlend].text`, beide Zweige: „Die Situation, die „…“ prüft, kommt in dieser Schaltung nie vor.“ und „„…“ ist nicht erfüllt.“).

Nachstellen: die Aufgabe aus dem Prüfbeispiel der Spec (Anforderungen ohne `text`) mit der Schaltung „B001 Pin 1 an `B003`“; jede Zeile unter `muehle_laeuft` und `band_laeuft` zeigt den Fehler.

## Auftrag

- Überall, wo ein Bericht oder eine Rückmeldung eine Anforderung beim Namen nennt, steht ihr `text` und, wenn er fehlt oder leer ist, ihre `id`. Das gilt für `berichtAus` (Grund), für `berichtText` in `lib/features/logik/domain/bewertung.dart` (dort steht heute `r.text ?? ''`, die Zeile bleibt also ohne Namen) und für jede weitere Stelle, die du beim Durchsehen von `logo-pruef.js`, `web/logik/editor/editor.js` und `lib/features/logik/` findest. `rueckmeldungsText` und die Zeilen im Editor tun es schon (`r.text || r.id`).
- Kein neues Pflichtfeld: `text` bleibt optional.

## Akzeptanz

- Test: Aufgabe mit Anforderungen ohne `text`; der Bericht einer Schaltung mit fehlender Voraussetzung nennt in `grund` die Id, und `berichtText` nennt in jeder Zeile die Id. Nirgends „undefined“ oder ein leerer Name.
- Test mit Text: unverändert.
- CHANGELOG: eine Zeile. Formatter, Analyzer, Tests grün.

## Comments

Umgesetzt: Hilfsfunktion `anfName` (Text, sonst Id) in `logo-pruef.js` für `grund` (beide Zweige), `zaehlt_text` und `rueckmeldungsText`; `Anforderungsergebnis.name` in `bericht.dart` für `berichtText`; `logik_werkzeuge.dart` behandelt auch leeren Text. Tests in `test/logik/pruefkern_test.dart` (ohne Text, leerer Text, mit Text). `editor.js` nutzt bereits `r.text || r.id`, keine Änderung nötig. `dart format`, `dart analyze` und `dart test test/logik/pruefkern_test.dart` grün; Gesamtlauf siehe Bericht.
