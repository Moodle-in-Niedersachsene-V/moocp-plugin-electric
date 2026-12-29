# 10 Beide Editoren

Status: ready-for-agent
Blocked by: 02, 03, 04, 05

Grundlage: [Spezifikation](../spec.md)

## Ziel
Zeitbausteine lassen sich platzieren, einstellen und simulieren; beide Simulationen zeigen die Uhr.

## Umfang
- 10a Logikeditor: `web/logik/editor/editor.js`, neu `zeit-steuerung.js` und `zeit-eigenschaften.js`, `hilfe.js`, `editor.css`, `erstellen.js` (Schalter „Zeitfunktionen“; Zeile, die `x.ausdruck` jeder Anforderung parst, muss `zeitablauf` vertragen).
- 10b Plan-Editor: `sim-modus.js`, `sim-anzeige.js`, `programm-anzeige.js`, `programm.js`, `aufgabenkopf.js` und `erstellen.js` (Schalter).

## Abnahme
- Parameter überstehen Speichern, Laden, Rückgängig und Kopieren; Umrechnung 90 s ↔ 1,5 min; Fehlersätze; Vorgaben der Vorwarnung je Einheit; Schalter lässt sich mit liegendem Zeitbaustein nicht ausschalten.
- `fremdeWerte` startet keinen Takt. Im Plan mit LOGO! gibt es genau eine Uhr und einen Takt, und Stellen wirkt auf das Programm.

## Comments
- Aus Ticket 03: `SimSteuerung` reicht `'takt'` nur weiter, solange eine Zeit läuft. Die Uhr muss auch laufen, wenn nichts aussteht oder die Schaltung steht; hier lösen.
- Aus Ticket 04: Der Stil der Uhr steht in `web/gemeinsam/editor/uhr.css` (nicht in `teile.css`), damit Fragen der Logikaufgabe ohne Zeitbausteine unverändert bleiben.
- Aus Ticket 06: `ENTWURF_FELDER` in beiden `erstellen.js` kennt `zeitbausteine` noch nicht.
- Aus Ticket 05 (10b): `SimSteuerung` hat `kalender()`, `stelleUhr(ms)`, Optionen `beginn` und `keim`, `restzeiten().innen` und `anzeige().innenZeiten`; ob eine Anlage Zeit hat, sagt `anlage.inneres.some(c => c.zeit)`. Offen: Zwischen `holeNach()` und der Bedienung kann die echte Uhr um 1 ms weiterlaufen; beide müssen denselben Zeitpunkt benutzen (mit Test).
