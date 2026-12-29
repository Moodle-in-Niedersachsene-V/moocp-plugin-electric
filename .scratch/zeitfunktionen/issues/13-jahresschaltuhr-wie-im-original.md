# 13: Jahresschaltuhr wie im Original

Status: resolved

„monatlich“ schließt „jährlich“ ein und hält es fest; monatlich zählen von den Daten nur Tag und Jahr, geschaltet wird in jedem Monat vom Ein- bis zum Aus-Jahr. Ein Zeitraum über Neujahr beginnt nur, wenn er noch im Aus-Jahr endet. Mit Impulsausgabe zählt vom Aus-Datum nur das Jahr. Verhalten: [ADR 0029](../../../docs/adr/0029-zeitbausteine-und-zeitablauf.md).

## Comments

- Am Original beobachtet, alles wie umgesetzt: Am Aus-Datum ist der Ausgang ab 00:00 aus; fehlt der Ausschalttag 31, schaltet sie am 1. des Folgemonats aus; monatlich vom 20. bis 10. beginnt im Dezember des Aus-Jahres nichts mehr.
- Offen: Fehlt der Einschalttag in einem Monat, entfällt bei uns das Einschalten (Annahme im ADR).
