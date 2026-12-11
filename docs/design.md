# Design

Aktuelle Architektur und Interaktionsgestaltung. Nur der aktuelle Stand. Entscheidungen mit ihren Gründen stehen in [adr/](adr/).

## Architektur

Das Plugin ist ein Kommandozeilenprogramm in Dart ohne Flutter ([ADR 0001](adr/0001-dart-mit-quickjs.md)). moocp startet es und spricht es als MCP-Server auf `127.0.0.1` an (moocp E35). Eine eigene Oberfläche hat es nicht; der Editor läuft im Standardbrowser ([ADR 0002](adr/0002-editor-im-browser.md)).

### Ordner

```
plugin.json                   Beschreibungsdatei für moocp (Kurzname „elektro“)
bin/elektro.dart              Einstieg
lib/elektro.dart              Name, Kurzname, Version
lib/plugin_start.dart         Start wie moocp ihn verlangt (Port, Schlüssel, Ende mit der Standardeingabe)
lib/werkzeuge.dart            führt die Werkzeuge der Funktionen zusammen, dazu elektro_info
lib/core/                     gemeinsam für alle Funktionen
  js/                         JsEngine: QuickJS über FFI
  mcp/                        MCP-Server, Verbindung zu moocp
  web/                        EditorDienst: lokaler Webserver (dart:io HttpServer), Sitzungen der Editoren, Browser öffnen
lib/features/logik/           Funktion „Logikaufgaben“
  domain/                     Logikaufgabe, Schaltung, Bericht, Bewertung; Schnittstelle Pruefkern (rein Dart, ohne Dateien)
  data/                       JsPruefkern (lädt web/logik/kern/ in eine JsEngine, findet web/); LogikEditor (öffnet den Erstellmodus über den EditorDienst); MaximaUebersetzung (Aufgabe und Antwort nach Maxima); STACK-Frage und Element erzeugen und zurücklesen
  mcp/                        Werkzeuge elektro_logik_…
web/logik/                    JS und CSS für Browser und Prüfkern (neben dem Programm ausgeliefert)
  kern/                       logo-sim.js, logo-pruef.js, logo-kern.mac
  editor/                     editor.js, editor.css, hilfe.js, erstellen.html, index.html
skills/logikaufgabe/          Skill: Beratung und Arbeitsanweisung
native/                       C-Wrapper für QuickJS
third_party/quickjs/          QuickJS-ng als Quelltext
hook/build.dart               übersetzt QuickJS beim Bauen
update_quickjs.sh             holt QuickJS neu, nur von Hand
bauen.ps1, bauen.sh           bauen den Plugin-Ordner (dart build cli: bin/ und lib/ gehören zusammen)
starte_debug_plugin.ps1, .sh  starten das Plugin zum Entwickeln und hängen moocp daran
test/                         Tests je Bereich, Beispiele unter test/logik/beispiele/
```

Eine neue Funktion bekommt `lib/features/<name>/`, `web/<name>/` und eigene Skills; Werkzeuge heißen `elektro_<name>_…`.

### JavaScript und Dart

Was im Browser oder im Prüfkern rechnet, bleibt JavaScript und wird im Plugin über QuickJS ausgeführt: dieselben Dateien, die der Editor im Browser benutzt. Alles andere ist Dart: Ablauf, Dateien, MCP, Webserver, Übersetzung der Anforderungen nach Maxima, Erzeugen von STACK-XML und Element, Berichte ([ADR 0003](adr/0003-baukasten-zieht-ein.md)).

Die Domäne ruft den JS-Kern nur über die Schnittstelle `Pruefkern` auf; `JsPruefkern` in `data/` liest `web/logik/kern/` (neben `bin/` und `lib/` des Plugins, bei der Entwicklung im Paketordner), lädt die unveränderten Dateien in eine eigene `JsEngine` und tauscht Aufgabe, Schaltungen und Berichte als JSON aus. Wer einen `JsPruefkern` anlegt, gibt ihn wieder frei.

Es gibt zwei Prüfkerne mit derselben Bedeutung: den Maxima-Kern, der in STACK auf dem Server bewertet und dafür maßgeblich ist, und den JS-Kern für Feedback im Browser und für die Prüfungen im Plugin. Ein Test verlangt bitgleiche Ergebnisse; er läuft nur auf dem Entwicklungsrechner, weil er Maxima braucht.

### Weg nach Moodle

Das Plugin greift nicht selbst auf Moodle zu und meldet keine Zusatzadressen an. Es erzeugt Dateien im Arbeitsordner von moocp (STACK-XML, Element-HTML), und die KI bringt sie mit den eingebauten Werkzeugen von moocp nach Moodle (`fragen_importieren`, `fragen_version_importieren`, `aendern`). Zum Bearbeiten liest die KI den Einsatzort mit moocp, und das Plugin gewinnt die Logikaufgabe aus der gelesenen Datei zurück. So gelten Freigaben, Rücklesen und Protokoll von moocp ohne eigenen Code.

### Ablage

Die Logikaufgabe steckt vollständig am Einsatzort ([ADR 0004](adr/0004-alles-am-einsatzort.md)):

- **STACK-Frage:** vollständig in einem Teil, den nur Lehrkräfte sehen (Fragenvariablen); Gegenproben zusätzlich als Testfälle. Der Fragetext enthält nur, was die Anzeige-Schalter freigeben.
- **Element:** eine HTML-Datei mit Editor, JS-Kern und der vollständigen Logikaufgabe als JSON.

Lokal liegen nur Arbeitsdateien einer Sitzung.

## Interaktionsdesign

### Hauptaufgaben der Lehrkraft (über die KI)

1. **Logikaufgabe anlegen:** KI berät zu Einsatzort und Schaltern → Editor öffnet sich im Browser (leer oder mit Entwurf der KI) → Lehrkraft baut, „Fertig“ → KI legt Anforderungen in Worten vor, Lehrkraft sagt Ja → Plugin prüft → Plugin erzeugt Frage oder Element → KI spielt es mit moocp ein → Lehrkraft probiert es in der Vorschau aus.
2. **Logikaufgabe ändern:** KI liest den Einsatzort → Editor öffnet sich mit dem Stand → weiter wie beim Anlegen; eine Frage wird als neue Version eingespielt.
3. **Lösung bewerten lassen** (zum Erproben, etwa mit einem gesammelten Schülerfehler): Bericht mit Gegenbeispiel.

### Editor für Lehrkräfte

- Das Plugin startet einen Webserver auf `127.0.0.1` und öffnet den Standardbrowser. Die Adresse trägt einen Zufallsschlüssel als erstes Pfadsegment (`http://127.0.0.1:<Port>/<Schlüssel>/logik/editor/erstellen.html`); Anfragen ohne den Schlüssel und mit fremdem Host-Kopf lehnt der Server ab, ausgeliefert wird nur aus `web/`, und die Seite darf nichts von außen laden. Jeder Aufruf bekommt einen eigenen Schlüssel. Der Werkzeugaufruf bleibt offen, bis die Lehrkraft „Fertig – an die KI geben“ drückt; dann bekommt die KI den Stand, und die Seite sagt, dass sich das Fenster schließen lässt.
- „Abbrechen“ in der Seite oder ein Abbruch durch die KI beendet den Aufruf ohne Stand; die Seite sagt es.
- Es ist höchstens ein Editor offen. Ein neuer Aufruf beendet einen offenen ohne Stand, und dessen Seite sagt es. Die Seite fragt dazu einmal je Sekunde den Zustand ihrer Sitzung ab; ist das Plugin schon beendet, sagt sie auch das. Eine beendete Seite bleibt mit dem Stand der Lehrkraft sichtbar, nur geht nichts mehr an die KI.
- Der Server endet, sobald kein Editor mehr offen ist. Der Editor für eine Funktion ist `lib/features/<name>/data/` zugeordnet und nennt dem `EditorDienst` nur seine Seite und den Entwurf; die Sitzungen, Schlüssel und das Öffnen des Browsers sind Sache von `lib/core/web/`.

### Lernende

Unverändert gegenüber dem Baukasten: Editor mit Simulationsmodus; je nach Schaltern „Lösung prüfen“, „Musterlösung“, „Herunterladen“/„Laden“ und neu „In die Zwischenablage“/„Aus der Zwischenablage“.
