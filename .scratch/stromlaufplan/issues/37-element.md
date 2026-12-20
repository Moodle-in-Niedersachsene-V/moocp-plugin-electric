# 37 Element für Textseite, Textfeld und Aufgabe

Status: resolved
Meilenstein: 4
Blocked by: 36
Merkmale: parallel möglich

## Ziel
Eine Stromlaufplanaufgabe lässt sich als unbewertetes Element in Moodle einbetten.

## Umfang
- Architektur, Abschnitt 8.4 („Element“), Abschnitt 7.3 und Abschnitt 8.1.
- `lib/features/stromlaufplan/data/plan_element_datei.dart`: JSON-Block `<script type="application/json" id="elektro-stromlaufplanaufgabe">`, Rahmenregeln wie bei der Logikaufgabe (`allow-downloads` mit Export, `allowfullscreen` mit `vollbild`), nutzt `lib/core/moodle/element_rahmen.dart` und `element_regeln.dart`.
- Werkzeug `elektro_stromlaufplan_element` in `lib/features/stromlaufplan/mcp/stromlaufplan_werkzeuge.dart`.

## Abnahme
- Neuer Test `test/stromlaufplan/plan_element_datei_test.dart` einschließlich `elementFehler` auf dem erzeugten Element.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Parallel zu 36 nur in der Sache; wegen der gemeinsamen Werkzeugdatei läuft es nach Ticket 36.
- Alle JS-Dateien im Element halten Architektur, Abschnitt 7.3 ein.

## Comments

- Stand: Das Element trägt nach ADR 0004 die vollständige Aufgabe; das Zurücklesen ist verlustfrei (Rundlauftest je Beispiel). Element, Papierfassung und das Ablegen teilen sich `lib/core/moodle/element_datei.dart`, `druck_fassung.dart` und `lib/core/mcp/element_ablegen.dart` mit der Logikaufgabe. Größe: etwa 500 KB mit Rückmeldung. Gesehen im Browser: Editor im Element startet, Simulation, „Lösung prüfen“, zwei Plan-Elemente und ein Logik-Element auf einer Seite (vor der Umstellung auf die vollständige Aufgabe; danach nur Tests). Nicht geprüft: echtes Moodle; der Rahmen mit `sandbox="allow-scripts"` blieb im Vorschaufenster leer (auch beim Logik-Element), geprüft wurde mit `allow-same-origin`.
