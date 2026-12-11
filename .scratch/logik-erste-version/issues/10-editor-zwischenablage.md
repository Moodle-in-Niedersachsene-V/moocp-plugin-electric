# 10 Editor: Werkzeugleiste mit Menü „Datei“ und Zwischenablage

Status: resolved
Blocked by: 04, 11

Neuer Anzeige-Schalter `anzeige.zwischenablage`, unabhängig von `anzeige.export`: Knöpfe „In die Zwischenablage“ und „Aus der Zwischenablage“. Wo die Zwischenablage gesperrt ist (Ergebnis von Ticket 11), zeigt der Editor den Stand markiert in einem Textfeld zum Kopieren mit Strg+C bzw. nimmt Text zum Einfügen an. Erstellmodus: Kästchen für den Schalter neben den anderen. Prüfkern unberührt.

Akzeptanz: Editortests für beide Wege; Hin- und Rückweg ergibt denselben Stand.

## Comments

Bedienung nach Rückmeldung des Entwicklers zur Probe aus Ticket 11 (2026-12-11): Der Knopf „Als Text …“ entfällt, weil er als einziger Knopf Speichern und Laden zugleich macht. Stattdessen ein Menü „Datei“ mit „Öffnen …“ und „Speichern“ (bisher „Laden“ und „Herunterladen“, Schalter `anzeige.export`) und zwei Knöpfe „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“ (Schalter `anzeige.zwischenablage`). Je Richtung ein Befehl, gleiche Wortwahl in Menü, Tooltip und Meldungen. Im Element ist Herunterladen gesperrt (Ticket 11): Dort fehlt „Speichern“ im Menü oder ist mit Grund ausgegraut, das entscheidet Ticket 12 mit.

Entscheidung des Entwicklers (2026-12-11): Auch die Zwischenablage gehört ins Menü „Datei“, die Leiste wird insgesamt geordnet. Umzusetzen:

- Eine Leiste, links ein Menüknopf „Datei ▾“. Danach feste Gruppen mit Trennstrich: Bearbeiten (Rückgängig, Wiederholen, Löschen), Ansicht (−, 100 %, +, Einpassen), im Erstellmodus Seitenwahl, Prüfen (Lösung prüfen, Musterlösung), rechts die Simulation als einzige hervorgehobene Hauptaktion. Ausgeschaltete Knöpfe fehlen, die übrigen bleiben an ihrem Platz.
- Menü im Lösungsmodus: „Öffnen …“ (Strg+O) und „Speichern“ (Strg+S) mit `anzeige.export`; Trennstrich; „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“ mit `anzeige.zwischenablage`. Ohne Einträge kein Menü. Ist Herunterladen gesperrt (`dateiErzeugen === null`), ist „Speichern“ ausgegraut und nennt den Grund samt Hinweis auf „In Zwischenablage kopieren“. Der Dialog „Als Text …“ entfällt.
- Menü im Erstellmodus: Neu, Öffnen …, Beispiel öffnen ▸, Speichern; die bisherige Knopfreihe im Kopf entfällt, Titel, Aufgabentext und Schalter bleiben dort.
- Zwischenablage: Kopieren über `navigator.clipboard.writeText`, sonst `execCommand('copy')`, sonst ein Fenster mit dem markierten Stand zum Kopieren mit Strg+C. Laden über `navigator.clipboard.readText`, schlägt es fehl, ein Fenster mit einem Feld zum Einfügen mit Strg+V. Jede Richtung meldet Erfolg oder Fehler in der Statuszeile; Laden ist mit Strg+Z rückgängig zu machen wie „Öffnen“.
- Tastatur: Menü mit Enter/Leertaste/Pfeil runter öffnen, Pfeiltasten wählen, Esc schließt, Fokus zurück auf den Menüknopf; ARIA `menu`/`menuitem`. Strg+O/Strg+S nur, solange der Fokus im Editor ist. Kürzel im Menü angezeigt.
- Schmaler Rahmen: zuerst werden die Beschriftungen von Bearbeiten und Ansicht zu Symbolen mit Tooltip; die Leiste bricht nicht um.
- Erstellmodus: Kästchen für `anzeige.zwischenablage` neben `export`.

Umsetzung (2026-12-11, Stand zur Prüfung durch den Entwickler im Browser, Status unverändert): `web/logik/editor/editor.js` und `editor.css`. Leiste in einer Zeile ohne Umbruch: Menü „Datei ▾“, Gruppen Bearbeiten, Ansicht, (Erstellmodus: Seite), Prüfen, rechts die Simulation; im schmalen Rahmen (Container-Abfrage unter 1150 px Editorbreite) nur Symbole mit Tooltip bei Bearbeiten und Ansicht. Menü mit ARIA `menu`/`menuitem`, Pfeiltasten, Home/End, Esc mit Fokus zurück auf den Menüknopf, Untermenü „Beispiel öffnen ▸“, Strg+O/Strg+S nur bei Fokus im Editor. Zwischenablage: `writeText`, dann `execCommand('copy')` über verstecktes Feld, zuletzt Fenster mit markiertem Text; Laden mit `readText`, bei Ablehnung ohne Fehlermeldung das Fenster zum Einfügen (lädt sofort nach Strg+V). „Als Text …“ entfällt. Der Entwurf kennt `anzeige.zwischenablage` (Kästchen neben Export); Dart reicht den Schalter über `Anzeige.weitere` durch. Tests: `test/logik/editor_stand_test.dart` (Hin- und Rückweg über Text und HTML-Datei, Entwurf); die Vergleichsdaten-Probe in `stack_frage_test.dart` nutzt jetzt auch `vergleich/editor-alt.css`. Offen: Bedienung im Browser (siehe Prüfliste in der Rückmeldung), „Fertig – an die KI geben“ liegt jetzt im Menü „Datei“ statt als Knopf im Kopf.

Nachbesserung nach Probe im Rahmen (2026-12-11): Knopf „Fertig – an die KI geben“ zusätzlich sichtbar im Kopf des Erstellmodus (Hauptaktion der Lehrkraft). Entscheidung des Entwicklers, mit Blick auf Schüler mit wenig Computererfahrung: Wo Speichern nie gehen kann (`dateiErzeugen === null`), fehlt der Menüpunkt ganz; `dateiHinweis` entfällt. „Aus Zwischenablage laden“ öffnet immer das Feld für Strg+V, weil Firefox bei `readText` ein zusätzliches Menü „Einfügen“ zeigt. Fehlt `anzeige.zwischenablage`, ist die Zwischenablage aus.
