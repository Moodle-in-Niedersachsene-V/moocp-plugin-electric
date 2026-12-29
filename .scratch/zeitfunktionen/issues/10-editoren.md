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
