# 18 PlanModell

Status: ready-for-agent
Meilenstein: 2
Blocked by: 02, 12
Merkmale: parallel möglich

## Ziel
Das Editormodell des Plans hält Bauteile, Leitungen und Strompfade mit Rückgängig und kennt das Dateiformat.

## Umfang
- Architektur, Abschnitt 7.2 (`modell.js`).
- `web/stromlaufplan/editor/modell.js`: `class PlanModell` mit `bauteile`, `leitungen`, `strompfade` und einem `Verlauf` (aus Ticket 12). Bearbeiten: `legeAn`, `verschiebe`, `drehe`, `loesche`, `beschrifte`, `verschiebeMarke`, `zieheLeitung`, `verschiebeAbschnitt`. Abfragen: `anschlussBei`, `leitungBei`, `bauteilBei`, `imRahmen`, `ausdehnung`. Format: `schaltung()`, `lade`, `ladeFehler`, `strukturSchluessel`. Gleiche Schnittstelle gegenüber `Seiten` wie das `Modell` der Logik. Kein DOM.
- Der Editor verweigert beim Eintragen sofort ein zweites Hauptsymbol unter einem Kennzeichen (Architektur, Abschnitt 2.3).
- Unbekannte Felder bleiben erhalten.
- Der Bereich der Leitungsbearbeitung (Verlegen, Aufschneiden) kommt aus Ticket 19; `zieheLeitung` und `verschiebeAbschnitt` rufen es auf.

## Abnahme
- Neuer Test `test/stromlaufplan/modell_test.dart` (QuickJS): Bearbeiten, Rückgängig, Hin-und-zurück des Formats, `strukturSchluessel`.
- `einbettung_test.dart` deckt die Datei ab; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.
- Der Strukturschlüssel bildet Netzliste, Kennzeichen, Anschlüsse, Zeiten und Strompfadreihenfolge ab (Architektur, Abschnitt 8.4, Änderungseinordnung); Positionen, die ihn gleich lassen, ändern ihn nicht.

## Comments
