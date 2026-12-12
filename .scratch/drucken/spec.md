# Papierfassung einer Logikaufgabe

Status: ready-for-agent

## Ziel

Fällt die Technik aus, druckt die Lehrkraft die Moodle-Seite (Element auf einer Textseite) oder die Testvorschau (STACK-Frage) mit Strg+P oder dem Druck-Icon. Die Druckaufbereitung „Aufgabenblatt-Druck“ ersetzt den Editor-Rahmen heute durch „[Eingebetteter Inhalt – nur online verfügbar]“. Künftig steht auf dem Blatt eine Papierfassung, mit der Lernende die Schaltung von Hand zeichnen: die Bausteine als Symbolzeile mit Namen darunter, die Ein- und Ausgänge der Aufgabe, die Vorlage (Ausgangsstellung) und Platz zum Zeichnen. Am Bildschirm und im Editor ändert sich nichts.

## Was die Druckaufbereitung bereitstellt (bereits umgesetzt, extern)

- `class="ab-nur-drucken d-none d-print-block"`: am Bildschirm unsichtbar, im Aufgabenblatt sichtbar; ohne Druckaufbereitung erscheint der Block in Moodles einfachem Druck.
- `ab-nicht-drucken` an einem Block oder `iframe` (auch auf oberster Ebene): fällt aus dem Druck, ohne Hinweis „nur online“.
- `<div class="ab-loesungsplatz-2"></div>`: Karofeld 2 cm, mehrere hintereinander laufen zusammen.
- Bilder und SVG werden auf die Blattbreite verkleinert und nicht zerteilt.

## Papierfassung

Ein HTML-Block, in dieser Reihenfolge:

```html
<div class="ab-nur-drucken d-none d-print-block">
<p>{aufgabentext}</p>                                   <!-- nur beim Element; die STACK-Frage hat ihn schon im Fragetext -->
<p><strong>Bausteine</strong></p>
<p><img src="@@PLUGINFILE@@/{stamm}-bausteine.svg" alt="…" class="img-fluid"></p>
<table class="table table-sm">…Ein- und Ausgänge…</table>
<p><strong>Vorgabe</strong></p>                          <!-- nur wenn die Ausgangsstellung Bausteine hat -->
<p><img src="@@PLUGINFILE@@/{stamm}-vorlage.svg" alt="…" class="img-fluid"></p>
<div class="ab-loesungsplatz-2"></div> × 6             <!-- 12 cm Platz zum Zeichnen -->
</div>
```

- **Bausteine:** alle Typen der Leiste des Schülermodus in deren Reihenfolge (I, Q, AND, OR, NOT, NAND, NOR, XOR, RS), nebeneinander in einer Zeile, darunter jeweils der Name aus `TYPNAMEN` (bei Bedarf in Kurzform, die auf das Blatt passt). Die Symbole kommen aus denselben Zeichenfunktionen wie in der Leiste (`vorlage(typ)`, `bausteinFigur`, `eingangKoerper`, `ausgangKoerper`), damit Papier und Bildschirm gleich aussehen.
- **Ein- und Ausgänge:** Tabelle mit Nummer (I1, Q1), Kennzeichen (`name`), Bedeutung (`text`) und bei Eingängen dem Schaltverhalten (Taster Schließer, Taster Öffner, Schalter). Text HTML-escaped.
- **Vorlage:** die Ausgangsstellung, wie der Editor sie beim Start zeigt (Positionen, automatische Anordnung, wenn sie fehlen, Leitungen aus der Wegfindung des Modells, Kopfzeilen über I und Q), ohne Signale, Auswahl, Raster und Bedienelemente. Hat die Ausgangsstellung keine Bausteine, entfallen Überschrift und Bild.
- **SVG-Dateien:** eigenständig für `<img>` (der Seite fehlt editor.css): `xmlns`, `viewBox` und `width`/`height` aus der Ausdehnung, `role="img"`, `<title>`, ein eingebetteter `<style>` mit Schwarz auf Weiß (Kontur und Schrift dunkel, Füllung weiß, keine Signalfarben), eigene weiße Grundfläche, generische Schriftfamilie (kein Webfont), keine Adressen, kein Skript.
- Die Lösung (Musterlösung, Anforderungen) steht nie in der Papierfassung.

## Erzeugung

- **SVG im JS, ohne Browser.** Die Papierfassung entsteht im Plugin, ohne Editor im Browser (die KI erzeugt Frage und Element auch ohne geöffneten Editor). editor.js läuft bereits in QuickJS (`test/logik/editor_stand_test.dart`). Neue reine Funktionen, etwa `LogoEditor.druckBausteine()` und `LogoEditor.druckVorlage(aufgabe)`, geben SVG als Text zurück (null bei leerer Ausgangsstellung). Damit die vorhandenen Figurfunktionen ohne DOM laufen, braucht `bauen`/`s` einen Weg ohne `document` (etwa ein kleiner Knotenbaum mit `append`, `setAttribute`, `textContent`, der sich als Text ausgibt). Der Editor im Browser verhält sich unverändert.
- **Dart:** ein Erzeuger der Papierfassung in `lib/features/logik/data/` (Name nach Wahl, etwa `druck_fassung.dart`), der über eine `JsEngine` mit logo-sim.js und editor.js die SVG holt und den HTML-Block baut. Ergebnis: der Block und die Dateien (Name → Inhalt).
- **Element (`elektro_logik_element`):** schreibt die SVG-Dateien neben die HTML-Datei in `dateien/`. Der Rahmen bekommt die Klasse `ab-nicht-drucken` (`class="w-100 border-0 ab-nicht-drucken"`, sonst unverändert), und der Ausschnitt für die Seite ist Rahmen und Papierfassung. Die Antwort des Werkzeugs nennt alle geschriebenen Dateien.
- **STACK-Frage (`elektro_logik_frage`):** Die Papierfassung steht im Fragetext zwischen Aufgabentext und Editor, ohne Absatz mit dem Aufgabentext. Der `[[jsxgraph]]…[[/jsxgraph]]`-Block des Editors steht in `<div class="ab-nicht-drucken">…</div>`. Die SVG-Dateien kommen als `<file name="…" path="/" encoding="base64">` in `<questiontext>` (Moodle-XML), referenziert mit `@@PLUGINFILE@@/…`. Die Musterlösung im allgemeinen Feedback bleibt unverändert.
- Dateinamen aus `dateinamenStammZu(titel)`: `{stamm}-bausteine.svg`, `{stamm}-vorlage.svg`.

## Akzeptanzkriterien

1. Tests: SVG der Bausteine enthält alle neun Typen mit Namen; SVG der Vorlage für ein Beispiel unter `test/logik/beispiele/` enthält die Bausteine der Ausgangsstellung und ihre Leitungen; leere Ausgangsstellung ergibt kein Vorlagenbild; jede SVG ist wohlgeformtes XML ohne `<script`, ohne `http`-Adresse außer dem SVG-Namensraum.
2. Tests: Element-Ausschnitt enthält Rahmen mit `ab-nicht-drucken` und die Papierfassung; `elementFehler` bleibt leer; die Dateien werden geschrieben.
3. Tests: STACK-XML enthält die Papierfassung im Fragetext, den Editor in `ab-nicht-drucken`, die `<file>`-Einträge base64; die Frage lässt sich weiterhin zurücklesen (`stack_ablage.dart`), vorhandene Tests bleiben grün.
4. Keine Lösung in der Papierfassung (Test mit einer Aufgabe, deren Musterlösung andere Bausteine hat als die Ausgangsstellung).
5. Sichtprüfung: Die SVG-Dateien eines Beispiels als PNG mit Chrome headless gerendert und angesehen (Symbole wie im Editor, lesbar in Schwarzweiß).
6. `dart format`, `dart analyze` ohne Befund, `dart test` grün (Tests, die Maxima brauchen, laufen nur auf dem Entwicklungsrechner).
7. Doku: docs/design.md (Ablage beider Einsatzorte, Papierfassung), docs/requirements.md falls dort Einsatzorte beschrieben sind, README (Benutzerhandbuch: Drucken im Notfall, setzt die Druckaufbereitung voraus), CHANGELOG, Skill `skills/elektro-logikaufgabe` (Werkzeugantworten, Ausschnitt nicht ändern, Hinweis auf Druck), GLOSSARY falls „Papierfassung“ als Begriff aufgenommen wird.

## Offen, prüft die Lehrkraft in Moodle

- Testvorschau mit Strg+P: Greift die Druckaufbereitung auf der Testseite (`/mod/quiz/attempt.php`, ohne Druck-Icon), und kommt der Fragetext mit der Papierfassung aufs Blatt?
- Überleben die `<file>`-Einträge den Import über moocp (`fragen_importieren`), und zeigt die Frage die Bilder?
