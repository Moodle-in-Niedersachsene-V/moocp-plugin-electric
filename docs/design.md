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
  mcp/                        MCP-Server, Verbindung zu moocp (`AppZugang`: Arbeitsordner über die Adresse der App; `Arbeitsordner`: prüft, dass Pfade darin liegen)
  web/                        EditorDienst: lokaler Webserver (dart:io HttpServer), Sitzungen der Editoren, Browser öffnen
lib/features/logik/           Funktion „Logikaufgaben“
  domain/                     Logikaufgabe, Schaltung, Bericht, Bewertung; Schnittstelle Pruefkern (rein Dart, ohne Dateien)
  data/                       JsPruefkern (lädt web/logik/kern/ in eine JsEngine, findet web/); LogikEditor (öffnet den Erstellmodus über den EditorDienst); MaximaUebersetzung (Aufgabe und Antwort nach Maxima); STACK-Frage erzeugen (`stack_frage.dart`: `StackFrageErzeuger`, Blöcke in `stack_bloecke.dart`, Quellen aus `web/` in `stack_quellen.dart`) und die Logikaufgabe aus ihr zurücklesen (`stack_ablage.dart`); Element erzeugen (`element_datei.dart`: `ElementErzeuger`, `aufgabeAusElement`; die Prüfregeln von moocp für Elemente in `element_regeln.dart`)
  mcp/                        Werkzeuge elektro_logik_… (`logik_werkzeuge.dart`)
web/logik/                    JS und CSS für Browser und Prüfkern (neben dem Programm ausgeliefert)
  kern/                       logo-sim.js, logo-pruef.js, logo-kern.mac
  editor/                     editor.js, editor.css, hilfe.js, erstellen.html
skills/elektro-logikaufgabe/  Skill: Beratung, Entscheidungen der Lehrkraft und Ablauf (SKILL.md); references/ mit Format, Anforderungen, Einsatzorten
native/                       C-Wrapper für QuickJS
third_party/quickjs/          QuickJS-ng als Quelltext
hook/build.dart               übersetzt QuickJS beim Bauen
update_quickjs.sh             holt QuickJS neu, nur von Hand
bauen.ps1, bauen.sh           bauen den Plugin-Ordner (dart build cli: bin/ und lib/ gehören zusammen), dazu LICENSE.md und LIZENZEN.txt (Hinweise auf fremden Code)
create_installer.bat          baut den Plugin-Ordner und daraus mit installer/plugin.nsi (NSIS) den Installer elektro_setup_<Version>.exe
starte_debug_plugin.ps1, .sh  starten das Plugin zum Entwickeln und hängen moocp daran
test/                         Tests je Bereich, Beispiele unter test/logik/beispiele/
docs/images/                  Bilder der README; docs/images/quelle/ erzeugt sie mit Chrome (bilder.ps1)
```

Eine neue Funktion bekommt `lib/features/<name>/`, `web/<name>/` und eigene Skills; Werkzeuge heißen `elektro_<name>_…`.

### JavaScript und Dart

Was im Browser oder im Prüfkern rechnet, bleibt JavaScript und wird im Plugin über QuickJS ausgeführt: dieselben Dateien, die der Editor im Browser benutzt. Alles andere ist Dart: Ablauf, Dateien, MCP, Webserver, Übersetzung der Anforderungen nach Maxima, Erzeugen von STACK-XML und Element, Berichte ([ADR 0003](adr/0003-baukasten-zieht-ein.md)).

Die Domäne ruft den JS-Kern nur über die Schnittstelle `Pruefkern` auf; `JsPruefkern` in `data/` liest `web/logik/kern/` (neben `bin/` und `lib/` des Plugins, bei der Entwicklung im Paketordner), lädt die unveränderten Dateien in eine eigene `JsEngine` und tauscht Aufgabe, Schaltungen und Berichte als JSON aus. Wer einen `JsPruefkern` anlegt, gibt ihn wieder frei.

Es gibt zwei Prüfkerne mit derselben Bedeutung: den Maxima-Kern, der in STACK auf dem Server bewertet und dafür maßgeblich ist, und den JS-Kern für Feedback im Browser und für die Prüfungen im Plugin. Ein Test verlangt bitgleiche Ergebnisse; er läuft nur auf dem Entwicklungsrechner, weil er Maxima braucht.

### Weg nach Moodle

Das Plugin greift nicht selbst auf Moodle zu und meldet keine Zusatzadressen an. Es erzeugt Dateien im Arbeitsordner von moocp (STACK-XML im eigenen Unterordner, Element-HTML in `dateien/` eines Ordners, den moocp gelesen oder die KI vorbereitet hat), und die KI bringt sie mit den eingebauten Werkzeugen von moocp nach Moodle (`fragen_importieren`, `fragen_version_importieren`, `aendern`). Zum Bearbeiten liest die KI den Einsatzort mit moocp, und das Plugin gewinnt die Logikaufgabe aus der gelesenen Datei zurück. So gelten Freigaben, Rücklesen und Protokoll von moocp ohne eigenen Code.

### Ablage

Die Logikaufgabe steckt vollständig am Einsatzort ([ADR 0004](adr/0004-alles-am-einsatzort.md)):

- **STACK-Frage:** vollständig in einem Teil, den nur Lehrkräfte sehen (Fragenvariablen); Gegenproben zusätzlich als Testfälle (die Punkte rechnet der JS-Kern). Der Kommentar steht als erste Zeile und schreibt `/` als `\/` und `/*` als `\/\u002a`, weil Maxima Kommentare verschachtelt. Der Fragetext enthält nur, was die Anzeige-Schalter freigeben: Anforderungen und der JS-Prüfkern nur mit `feedback`, die Musterlösung nur mit `musterloesung`, Gegenproben nie.
- **Element:** eine HTML-Datei in `dateien/` der Seite, eingebunden mit `<iframe sandbox="allow-scripts" src="@@PLUGINFILE@@/<datei>.html" title="<Titel>" class="w-100 border-0" height="900">`. Sie hat keinen eigenen CSP-Kopf (den setzt moocp beim Schreiben) und lädt nichts nach. Sie enthält den Editor im Schülermodus (`fuellen`, ohne `dateiErzeugen`: Herunterladen geht im Rahmen nicht, „Speichern“ fehlt, „Öffnen …“ und die Zwischenablage bleiben), den JS-Prüfkern nur mit `feedback` und die vollständige Logikaufgabe als JSON im Block `<script type="application/json" id="elektro-logikaufgabe">`; der Editor liest seine Aufgabe aus diesem Block. Im JSON steht jedes `<` als `\u003c`, damit nichts im Text das Skriptelement beendet. Zurücklesen: `aufgabeAusElement` sucht den Block mit dieser Kennung, mit oder ohne den Kopf von moocp (`<!-- moocp: … -->` bis `<!-- /moocp -->`, den die Suche vorher entfernt). Vor der Ausgabe prüft der Erzeuger die Datei mit einer Kopie der Regeln von moocp (`elementFehler`: keine Adressen, kein Nachladen, kein Speichern im Browser, kein Zugriff auf `parent`), damit moocp sie nicht abweist.

Lokal liegen nur Arbeitsdateien einer Sitzung.

### Skill

Der Skill `elektro-logikaufgabe` ist die Arbeitsanweisung der KI. moocp installiert ihn mit dem Plugin (Eintrag `skills` in `plugin.json`; `bauen.ps1` und `bauen.sh` kopieren `skills/` in den Plugin-Ordner). `SKILL.md` trägt die Beratung (Angebot, Wahl des Einsatzorts, Testeinstellungen für dauerhaftes Üben), die Entscheidungen der Lehrkraft und den Ablauf für Anlegen, Ändern und Bewerten; `references/` die Teile, die nur manche Wege brauchen: das JSON-Format, das Ableiten von Anforderungen und Gegenproben, das Erzeugen und Einspielen je Einsatzort. Was Moodle betrifft (Plan vor dem Schreiben, Freigaben, Datenschutz, Tests und Elemente), steht in den Skills von moocp; der Skill verweist darauf. `test/skills_test.dart` prüft Kopf, Verweise auf `references/` und die genannten Werkzeuge.

Ändert ein STACK-Update die JavaScript-Schnittstelle (`stack_js`, `divid`), bleibt der Kasten nicht leer: Der Startcode in der Frage fängt jeden Fehlschlag ab und zeigt Lernenden „Der Schaltungseditor konnte nicht starten. Bitte gib deiner Lehrkraft Bescheid.“ mit einer technischen Zeile für Lehrkraft und KI. Ohne `divid` gilt der Code als eigenständige Seite, mit `divid` aber ohne `stack_js` als Fehler. Der Reparaturweg steht im Skill (Abschnitt „Wenn eine Logikaufgabe nicht mehr geht“): die Logikaufgabe aus der Frage zurücklesen und mit dem aktuellen Plugin als neue Version erzeugen.

### Werkzeuge

Die Logikaufgabe geht als JSON-Objekt in den Parameter `aufgabe` hinein und als JSON-Text heraus: In Claude Desktop kann die KI keine Dateien bearbeiten oder kopieren. Dateien gibt es nur, wo moocp sie braucht oder liefert. Die Beschreibungen sind für die KI geschrieben (was das Werkzeug tut, wann man es nimmt, welches moocp-Werkzeug danach kommt).

| Werkzeug | Wirkung | Parameter | Antwort |
|---|---|---|---|
| `elektro_logik_editor` | schreibend | `aufgabe` oder `entwurf` (beide optional, nicht beide) | Die Logikaufgabe als JSON-Text, wenn die Lehrkraft „Fertig“ drückt; sonst der Grund, warum es keinen Stand gibt. Hat sich ein Ein- oder Ausgang geändert (Nummer, Name, Schaltverhalten) und gibt es Anforderungen, sagt die Antwort, dass sie neu durchzusehen sind; gibt es keine, sagt sie das. |
| `elektro_logik_pruefen` | lesend | `aufgabe` | „in Ordnung“ oder die Meldungen der Prüfung (L2) in Worten |
| `elektro_logik_bewerten` | lesend | `aufgabe`, `schaltung` | Bericht mit Punkten und Gegenbeispielen (`berichtText`) |
| `elektro_logik_frage` | schreibend | `aufgabe`, `vorlage` (XML von `stack_xml`, nur für die STACK-Version), `aufgabentext` (HTML, optional) | Pfad der XML im Ordner des Plugins, nächster Schritt `fragen_importieren` oder `fragen_version_importieren` |
| `elektro_logik_element` | schreibend | `aufgabe`, `ordner` (optional) | Pfad der Datei in `<ordner>/dateien/` (ohne `ordner` im eigenen Ordner des Plugins) und der `<iframe>`-Ausschnitt; Hinweis, dass Lernende die Datei lesen können |
| `elektro_logik_lesen` | lesend | `datei` (`.xml` oder `.html` im Arbeitsordner) | Die Logikaufgabe als JSON-Text |

**Arbeitsordner.** Das Plugin erfährt ihn von moocp: Die App nennt beim `initialize` ihre Adresse für Plugins und gibt jedem Aufruf ein Token mit (`_meta`, `moocp/aufruf`). Mit beidem und dem Schlüssel fragt das Plugin `POST /v1/arbeitsordner` und bekommt den Unterordner `plugin-elektro` im Arbeitsordner; dessen Elternordner ist der Arbeitsordner. `Arbeitsordner` löst jeden Pfad der KI mit Verknüpfungen auf und weist ab, was nicht darin liegt oder nicht vorhanden ist; relative Pfade gelten ab dem Arbeitsordner. Fehlt die Adresse oder das Token, legt und liest kein Werkzeug Dateien.

**Editor und Entwurf.** Die Umwandlung zwischen Entwurf und Logikaufgabe macht die Seite: Ihre Klasse `Entwurf` (`editor.js`) nimmt eine Logikaufgabe oder einen Entwurf entgegen, hält alle Felder, die der Erstellmodus nicht bearbeitet (Anforderungen, Gegenproben, unbekannte Felder), und exportiert sie samt den Positionen der Bausteine. Das Werkzeug reicht die Eingabe unverändert als Entwurf durch und entfernt aus dem Stand nur die Kennung `entwurf`. Zusätzlich übernimmt es aus der Eingabe, was der Editor je Ein- und Ausgang nicht kennt (etwa `anlaufschutz`) und weitere Anzeige-Schalter (`aufgabeAusStand`). Die KI bricht den Aufruf ab: dann endet der Editor ohne Stand.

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

Unverändert gegenüber dem Baukasten: Editor mit Simulationsmodus; je nach Schaltern „Lösung prüfen“ und „Musterlösung“ und neu die Zwischenablage.

Die Werkzeugleiste ist eine Zeile: links das Menü „Datei ▾“, dann feste Gruppen mit Trennstrich (Bearbeiten, Ansicht, im Erstellmodus die Seitenwahl, Prüfen), rechts die Simulation als einzige hervorgehobene Aktion. Ausgeschaltete Knöpfe fehlen, die übrigen bleiben an ihrem Platz. In einem schmalen Rahmen zeigen Bearbeiten und Ansicht nur Symbole mit Tooltip; reicht die Breite dann noch nicht, bricht die Leiste zwischen den Gruppen um. Eine waagerechte Bildlaufleiste gibt es nicht, weil sie niemand findet, und aus dem Moodle-Rahmen kann das Element nicht ausbrechen.

- **Menü „Datei“ für Lernende:** „Öffnen …“ (Strg+O) und „Speichern“ (Strg+S) mit dem Schalter `export`; danach, durch einen Strich getrennt, „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“ mit dem Schalter `zwischenablage`. Ohne Einträge gibt es kein Menü. Wo Speichern nie gehen kann (Element im Moodle-Rahmen, STACK-Frage ohne lesbaren Quelltext), fehlt „Speichern“; ein ausgegrauter Punkt mit Begründung hilft Schülern mit wenig Computererfahrung nicht.
- **Menü „Datei“ im Erstellmodus:** „Neu“, „Öffnen …“ (Strg+O), „Beispiel öffnen ▸“ (nur, wenn die Seite Beispiele mitgibt; die Seite des Plugins tut es nicht) und „Speichern“ (Strg+S; mit Übergabe an die KI heißt der Eintrag „Fertig – an die KI geben“). Im Kopf bleiben Titel, Aufgabentext, die Schalter für Lernende und „Abbrechen“.
- **Zwischenablage:** Kopieren versucht `navigator.clipboard.writeText`, dann `execCommand('copy')` über ein verstecktes markiertes Feld und erst zuletzt ein Fenster mit markiertem Text für Strg+C. Laden öffnet immer ein Fenster mit einem Feld für Strg+V und lädt sofort nach dem Einfügen: `navigator.clipboard.readText` ist im Moodle-Rahmen in Chrome und Edge gesperrt und zeigt in Firefox ein zusätzliches Menü „Einfügen“, ein Weg für alle Browser ist für Schüler einfacher. Beim Kopieren ist der Rückweg über `execCommand` im Rahmen von Chrome und Edge der Normalfall und zeigt keine Fehlermeldung. Der Text ist derselbe Stand wie in der heruntergeladenen Datei; Laden lässt sich mit Strg+Z zurücknehmen.
- **Tastatur:** Das Menü öffnet mit Enter, Leertaste oder Pfeil runter, Pfeiltasten wählen, Esc schließt und gibt den Fokus an den Menüknopf zurück (ARIA `menu`/`menuitem`). Strg+O und Strg+S gelten nur, solange der Fokus im Editor ist.
