# 04 Uhr als Gleichteil

Status: ready-for-agent
Blocked by: 02 (nur kalender.js)

Grundlage: [Spezifikation](../spec.md)

## Ziel
Anzeige, Knopf und Fenster der Uhr gibt es einmal für beide Editoren.

## Umfang
- Neu: `web/gemeinsam/editor/uhr.js`; Stil in `web/gemeinsam/editor/teile.css`. Das Teil verzweigt nicht nach Editor.

## Abnahme
- `test/gemeinsam/uhr_test.dart` mit `fake_dom.js`: Anzeige mit Sekunden; Öffnen zeigt die aktuelle Zeit; OK ruft `stelle` genau einmal; Esc und Abbrechen nicht; 31.02. und 1999 zeigen einen Fehler am Feld und lassen das Fenster offen.

## Comments
