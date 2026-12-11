# 12 Element erzeugen und zurücklesen

Status: resolved
Blocked by: 05, 10, 11

Unter `lib/features/logik/data/`: aus einer Logikaufgabe eine Element-HTML-Datei erzeugen (Editor im Schülermodus, JS-Kern bei Feedback, Anzeige-Schalter, vollständige Logikaufgabe als JSON-Block) nach den Regeln von moocp für Elemente (keine fremden Adressen, kein Nachladen, Kopf setzt moocp). Dazu der passende `<iframe>`-Ausschnitt mit `title` und Höhe. Umgekehrt: aus einer von moocp gelesenen Element-Datei die Logikaufgabe zurückgewinnen.

Akzeptanz: Hin und zurück ergibt dieselbe Logikaufgabe; Test gegen die Prüfregeln von moocp für Elemente (`elementFehler` als Vorbild).

## Comments

Umsetzung (2026-12-11, Status unverändert): `lib/features/logik/data/element_datei.dart` (`ElementErzeuger(StackQuellen).erzeuge(Logikaufgabe)` liefert `ElementDatei` mit `dateiname`, `html`, `rahmen`; `aufgabeAusElement(html)`; `rahmenFuer`; `ElementFehler`) und `element_regeln.dart` (Kopie von `elementFehler` aus moocp, prüft ohne den Kopf von moocp). JSON-Block: `<script type="application/json" id="elektro-logikaufgabe">` mit `Logikaufgabe.alsJson()`, jedes `<` als `\u003c`; der Editor liest seine Aufgabe daraus (`JSON.parse`), `editor.js` und `web/logik/kern/` unverändert. Rahmen wie in Ticket 11 gemessen, Höhe 900. `dateinamenStammZu` aus `dateinameZu` herausgelöst (Dateiname `<stamm>.html`). Tests: `test/logik/element_datei_test.dart`, Testdaten `test/logik/element/moocp-kopf.html` (Kopf von moocp mit Beispieladresse). Offen: Ausprobieren der Beispieldatei in Moodle.

Rundweg über moocp (2026-12-11): Element aus muehle-band (feedback, musterloesung, export, zwischenablage) mit `aendern` in die Probeseite cmid 18161 geschrieben (verified), mit `aktivitaet_lesen` zurückgelesen (mit moocp-Kopf, Befunde keine); `aufgabeAusElement` ergibt dieselbe Logikaufgabe wie die Quelle. Im Browser: siehe Rückmeldung des Entwicklers.
