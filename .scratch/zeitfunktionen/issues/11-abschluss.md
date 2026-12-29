# 11 Werkzeuge, Doku, Vergleichsdaten

Status: ready-for-agent
Blocked by: 01 bis 10

Grundlage: [Spezifikation](../spec.md)

## Ziel
Alles, was das Verhalten beschreibt, passt zum neuen Stand.

## Umfang
- MCP-Beschreibungen beider Aufgabenarten, Druckfassung, beide Skills samt `references/`, `docs/requirements.md`, `docs/design.md`, `GLOSSARY.md` (Zeitbaustein, Zeitbasis, Laufzeit, Kalenderzeit, Zeitablauf), `README.md`, `CHANGELOG.md`, `docs/browser-pruefung.md`, Bilder.
- Vergleichsdaten: `VERGLEICH_NEU=1` nur für `plan_stack_frage_test`, `plan_element_datei_test`, `plan_druck_fassung_test`; nie für `beispiele_berichte_test`. In `test/logik/vergleich/*/aufgabe.stack.xml` nur den Codeblock ersetzen.

## Abnahme
- Im Diff der Vergleichsdaten steht nur eingebetteter Code; Punkte und Prüfsummen sind gleich. Ganze Testsuite, Analyzer und Formatter sauber. Beide Editoren im Browser nach der Checkliste geprüft.

## Comments
- Der Skill sagt der Lehrkraft: Eine Formregel zum Zeitwert und ein `zeitablauf` zum selben Relais können beide Punkte kosten.
- Formatbeschreibungen in beiden Werkzeugdateien (`logik_werkzeuge.dart`, `stromlaufplan_werkzeuge.dart`) ergänzen.

- Aus Ticket 08/10: Der Editor einer Stromlaufplanaufgabe spielt Gegenbeispiele nicht ab (nur Textliste), das bleibt so. `web/gemeinsam/editor/debug-abschnitte.js` (Schlüssel der Anforderungen) kennt `beginn`, `ablauf`, `erwartet` noch nicht: prüfen, ob die Debug-Ansicht sie zeigen muss. Der CHANGELOG-Eintrag aus Ticket 08 wird mit den übrigen Zeilen zu einer Überschrift je nennenswerter Änderung zusammengefasst.
- Aus Ticket 09: Die Regeln der Zeitänderungen (Faktoren, Nocken ±60 min, Datum ±7 Tage) stehen doppelt in `web/stromlaufplan/kern/plan-logo.js` und `web/logik/kern/logo-zeitpruef.js`; sie gehören an eine Stelle (`logo-zeit.js`). Vor dem Erneuern der Vergleichsdaten den Unterschied ansehen: Es darf sich nur der eingebettete Code ändern.
