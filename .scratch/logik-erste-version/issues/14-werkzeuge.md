# 14 Werkzeuge der Logikaufgaben

Status: resolved
Blocked by: 05, 08, 12, 13

MCP-Werkzeuge unter `lib/features/logik/mcp/`. Vorschlag, vor dem Bau mit dem Entwickler abstimmen:
- `elektro_logik_editor`: öffnet den Editor leer, mit Entwurf der KI oder mit einer Logikaufgabe aus einer gelesenen Datei; gibt den Stand zurück.
- `elektro_logik_pruefen`: prüft eine Logikaufgabe (L2), Meldungen in Worten.
- `elektro_logik_bewerten`: bewertet eine Schaltung, Bericht mit Gegenbeispielen.
- `elektro_logik_frage`: erzeugt die STACK-Frage als Datei im Arbeitsordner (Vorlage, Aufgabentext).
- `elektro_logik_element`: erzeugt das Element als Datei im Arbeitsordner und gibt den `<iframe>`-Ausschnitt zurück.
- `elektro_logik_lesen`: gewinnt die Logikaufgabe aus einer von moocp gelesenen Frage oder Element-Datei zurück.

Arbeitsdateien im Unterordner des Plugins im Arbeitsordner (ADR 0006).

## Comments

Triage (2026-12-11, Entwickler: „mach mit Ticket 14 weiter“): Werkzeugliste wie oben. Festlegungen:

- **Logikaufgabe inline:** Jedes Werkzeug nimmt die Logikaufgabe als JSON-Objekt im Parameter `aufgabe` und gibt sie als JSON-Text zurück. Grund: In Claude Desktop hat die KI keine Dateiwerkzeuge; sie kann Dateien weder bearbeiten noch kopieren. Dateien gibt es nur, wo moocp sie braucht oder liefert.
- **Dateien:** `elektro_logik_frage` schreibt die STACK-XML in den Unterordner des Plugins im Arbeitsordner und nennt den Pfad und das nächste Werkzeug (`fragen_importieren`, für eine bestehende Frage `fragen_version_importieren`). `elektro_logik_element` schreibt die HTML-Datei in `dateien/` eines Ordners, den moocp gelesen oder die KI für `aktivitaet_anlegen` vorbereitet hat (Parameter `ordner`, muss im Arbeitsordner liegen), und gibt den `<iframe>`-Ausschnitt zurück; ohne `ordner` in den eigenen Unterordner. Das erweitert ADR 0006 (Schreiben in einen Ordner von moocp im Arbeitsordner), nachzutragen. `elektro_logik_lesen` nimmt den Pfad einer von moocp gelesenen Datei (Frage-XML aus `frage_lesen`/`fragen_lesen`, Element-HTML aus `dateien/`), nur innerhalb des Arbeitsordners.
- **Editor:** `elektro_logik_editor` nimmt optional `aufgabe` (bestehende Logikaufgabe) oder `entwurf` (Entwurf der KI), wartet auf „Fertig“ oder Abbruch und gibt die Logikaufgabe zurück. Was der Erstellmodus nicht bearbeitet (Anforderungen, Gegenproben, Anlaufschutz, unbekannte Felder), bleibt aus der Eingabe erhalten; haben sich Ein- oder Ausgänge geändert, sagt die Antwort, dass die Anforderungen neu durchzusehen sind.
- **Pfade:** Den Arbeitsordner nennt die App über ihre Adresse für Plugins (moocp ADR 0035); Pfade außerhalb werden abgewiesen.
- Antworten in Worten für die KI, Meldungen auf Deutsch; `Wirkung` je Werkzeug passend (`lesend` für pruefen, bewerten, lesen; `schreibend` für frage, element, editor).

Umsetzung (2026-12-11): Werkzeuge in `lib/features/logik/mcp/logik_werkzeuge.dart`, eingehängt in `lib/werkzeuge.dart`. Der Arbeitsordner kommt von moocp (`AppZugang` in `lib/core/mcp/app_zugang.dart`: Adresse aus dem `initialize`, Token des Aufrufs aus `_meta`, `POST /v1/arbeitsordner` liefert `plugin-elektro`, dessen Elternordner ist der Arbeitsordner); `Arbeitsordner` (`lib/core/mcp/arbeitsordner.dart`) weist Pfade außerhalb ab. Editor: Die Umwandlung Entwurf und Logikaufgabe macht die Klasse `Entwurf` der Seite (`editor.js` unverändert); `LogikEditor.bearbeite` ergänzt aus der Eingabe `anlaufschutz` und weitere Anzeige-Schalter und meldet geänderte Ein-/Ausgänge. `frage` braucht die XML von `stack_xml` als `vorlage` (STACK-Version). Tests: `test/logik/werkzeuge_test.dart`, `test/core/mcp/arbeitsordner_test.dart`, `test/core/mcp/app_zugang_test.dart`. Nicht geprüft: Lauf in moocp. Offen: `fragen_lesen` liefert eine Kategorie-XML mit mehreren Fragen; `lesen` nimmt die erste Frage mit Kommentar-Marke nicht gezielt, sondern die erste mit Fragenvariablen.

Prüfung (2026-12-11): format, analyze, `dart test -x maxima` grün (245). Nachgebessert: `aufgabeAusStackXml` wählt in einer Kategorie-XML die Frage mit der Marke des Plugins und meldet mehrere als Fehler. Offen für Ticket 17: Lauf in echtem moocp (Format von `/v1/arbeitsordner`, Abbruch per `notifications/cancelled`).
