# 35 Kernverschiebungen für STACK- und Elementcode

Status: resolved
Meilenstein: 4
Blocked by: 29
Merkmale: berührt die Logikaufgabe, riskant

## Ziel
Der gemeinsame STACK- und Elementcode liegt in `lib/core/`, und die erzeugten Ausgaben der Logikaufgabe bleiben Byte für Byte gleich.

## Umfang
- Architektur, Abschnitt 8.6 (Tabelle, ohne die Zeile `json_lesen`, die Ticket 29 erledigt hat).
- `lib/core/moodle/element_regeln.dart` (`ohneMoocpKopf`, `elementFehler`) aus `lib/features/logik/data/element_regeln.dart`.
- `lib/core/moodle/element_rahmen.dart` (`rahmenFuer`, JSON-Block-Schreiber und -Leser mit Block-Kennung als Parameter) aus `lib/features/logik/data/element_datei.dart`.
- `lib/core/stack/stack_text.dart` (`ohneKommentareUndEinzug`, `fuerStack`, `pruefeCode`, `dateinamenStammZu`, `dateinameZu`) aus `stack_bloecke.dart`.
- `lib/core/stack/stack_xml.dart` (`StackFrage`, `StackTestfall`, `alsXml`, Kommentarspeicher mit Marker als Parameter, `stackVersionAusVorlage`, `Vorgaenger`, XML-Texthilfen) aus `stack_frage.dart` und `stack_ablage.dart`.
- `lib/core/stack/stack_vorlagen.dart` (`editorStart`/`musterStart` mit Namen des Editors und des Auswerters als Parameter) aus `stack_vorlagen.dart`.
- `lib/core/stack/auswertung_text.dart` (Parsen von `punkte;z;text`, Anführungszeichen entfernen) aus `lib/features/logik/domain/abnahme.dart`.
- `lib/core/web/web_ordner.dart` (`findeWebOrdner`) aus `web_ordner.dart`, und `lib/core/web/gemeinsame_quellen.dart` (die eine Liste der gemeinsamen Kern- und Editordateien in Ladereihenfolge).
- Jede Verschiebung lässt in der Logikdatei eine Wiederausfuhr, damit kein Import in Logikcode oder Tests angepasst wird.

## Abnahme
- Die Ausgabe der Logikaufgabe bleibt Byte für Byte identisch: `test/logik/stack_frage_test.dart`, `element_datei_test.dart`, `frage_abnahme_test.dart` laufen unverändert grün; dazu `druck_fassung_test.dart`, `abnahme_test.dart`.
- Läuft Maxima nicht, wird die Auslassung gemeldet.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Je Verschiebung ein getrennter Schritt mit grüner Suite dazwischen; keine Umbenennung öffentlicher Namen.
- Es bleibt je Feature getrennt, auch wenn ähnlich: `Bericht`, `Abnahme`, `Verhaltensvergleich`, `Anzeige` (Architektur, Abschnitt 8.6, Ende).

## Comments

- Stand: Alle Verschiebungen sind gemacht. `stack_vorlagen.dart` und `web_ordner.dart` der Logikaufgabe sind dünne Hüllen statt Wiederausfuhren (Namen des Editors als Parameter; eigener Fehlertyp `WebOrdnerFehler` im Kern). Der Funktionsname `logoHaupt` steht fest in der gemeinsamen Startvorlage; die Frage des Stromlaufplans benutzt denselben Namen oder Ticket 36 macht ihn zum Parameter. Das Gerüst der Werkzeuge bleibt doppelt (Ticket 48, Punkt 17). Befund an der Logikaufgabe, nicht behoben: `kuerzeAuswertung` im Klebstoff der Logikaufgabe kann ein Byte zu lang liefern, wenn das neue Kennzeichen eine Stelle mehr hat (Eingabe: `kennung` 1234, `schluessel` 5678, `maxBytes` 253, Antwort `[[1,2],[3]]`, Auswertung `5;610358884;Fall 11: ` gefolgt von 30-mal `abcdefghij `; Ergebnis 254 Bytes). Entscheidung des Entwicklers.
