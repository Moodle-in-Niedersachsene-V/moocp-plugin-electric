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
  kern/                       logo-sim.js, logo-pruef.js (Bewertung, Korrektursuche, Auswertung), logo-kern.mac (Maxima-Kern, nicht im Bewertungsweg der STACK-Frage), logo-abnahme.mac (Abnahme in der STACK-Frage)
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

Es gibt zwei Prüfkerne mit derselben Bedeutung: den JS-Kern (`logo-pruef.js`), der im Browser bewertet (auch in der STACK-Frage) und für die Prüfungen im Plugin, und den Maxima-Kern (`logo-kern.mac`). Seit der Bewertung im Browser ([ADR 0008](adr/0008-bewertung-im-browser.md)) ist der Maxima-Kern nicht mehr im Bewertungsweg der STACK-Frage; er bleibt mit denselben Regeln (Hinweis, Fehlerort, Suche) als gleichwertige zweite Umsetzung erhalten. Ein Test verlangt bitgleiche Ergebnisse, auch für Antworten mit Hinweis und für die Suche; er läuft nur auf dem Entwicklungsrechner, weil er Maxima braucht.

### Weg nach Moodle

Das Plugin greift nicht selbst auf Moodle zu und meldet keine Zusatzadressen an. Es erzeugt Dateien im Arbeitsordner von moocp (STACK-XML im eigenen Unterordner, Element-HTML in `dateien/` eines Ordners, den moocp gelesen oder die KI vorbereitet hat), und die KI bringt sie mit den eingebauten Werkzeugen von moocp nach Moodle (`fragen_importieren`, `fragen_version_importieren`, `aendern`). Zum Bearbeiten liest die KI den Einsatzort mit moocp, und das Plugin gewinnt die Logikaufgabe aus der gelesenen Datei zurück. So gelten Freigaben, Rücklesen und Protokoll von moocp ohne eigenen Code.

### Ablage

Die Logikaufgabe steckt vollständig am Einsatzort ([ADR 0004](adr/0004-alles-am-einsatzort.md)):

- **STACK-Frage:** vollständig in einem Teil, den nur Lehrkräfte sehen (Fragenvariablen); Gegenproben zusätzlich als Testfälle (die Punkte und die Auswertung rechnet der JS-Kern). Der Kommentar steht als erste Zeile und schreibt `/` als `\/` und `/*` als `\/\u002a`, weil Maxima Kommentare verschachtelt. Der Fragetext enthält nur, was der Editor braucht und die Anzeige-Schalter freigeben: den JS-Prüfkern und die Anforderungen immer (der Editor bewertet selbst; ohne `feedback` ohne ihre Texte), die Musterlösung nur mit `musterloesung`, Gegenproben nie.
- **Element:** eine HTML-Datei in `dateien/` der Seite, eingebunden mit `<iframe sandbox="allow-scripts" src="@@PLUGINFILE@@/<datei>.html" title="<Titel>" class="w-100 border-0" height="900">`. Sie hat keinen eigenen CSP-Kopf (den setzt moocp beim Schreiben) und lädt nichts nach. Sie enthält den Editor im Schülermodus (`fuellen`, ohne `dateiErzeugen`: Herunterladen geht im Rahmen nicht, „Speichern“ fehlt, „Öffnen …“ und die Zwischenablage bleiben), den JS-Prüfkern nur mit `feedback` und die vollständige Logikaufgabe als JSON im Block `<script type="application/json" id="elektro-logikaufgabe">`; der Editor liest seine Aufgabe aus diesem Block. Im JSON steht jedes `<` als `\u003c`, damit nichts im Text das Skriptelement beendet. Zurücklesen: `aufgabeAusElement` sucht den Block mit dieser Kennung, mit oder ohne den Kopf von moocp (`<!-- moocp: … -->` bis `<!-- /moocp -->`, den die Suche vorher entfernt). Vor der Ausgabe prüft der Erzeuger die Datei mit einer Kopie der Regeln von moocp (`elementFehler`: keine Adressen, kein Nachladen, kein Speichern im Browser, kein Zugriff auf `parent`), damit moocp sie nicht abweist.

Lokal liegen nur Arbeitsdateien einer Sitzung.

### Bewertung und Korrektur

**Regel.** Erreicht eine Schaltung nicht die volle Punktzahl, probiert der JS-Kern jede Ein-Schritt-Korrektur durch und wählt die mit den meisten Punkten, bei gleichen Punkten die mit dem größeren Fehlerort (die vorsichtigere Erklärung: Sie schließt mehr Eingänge von der Gutschrift aus), danach die erste in fester Reihenfolge: (1) eine Negation an einem Pin oder am Ausgang eines Bausteins umschalten, (2) den Typ eines Bausteins tauschen (AND, NAND, OR, NOR, XOR untereinander, beim XOR nur mit freien, nicht negierten Pins 3 und 4; beim RS S und R tauschen samt ihren Negationen), (3) die Quelle eines Pins ändern (anderes Signal, offener Pin angeschlossen, Verbindung entfernt). Die Reihenfolge ist: Negationen, Typtausch, Verbindungen; innerhalb je nach Baustein, Pin und neuer Quelle aufsteigend. Eine Korrektur heißt Hinweis `[art, baustein, pin, wert]`; derselbe Hinweis wird von beiden Kernen als dritter Eintrag der Antwort gelesen und auf Zulässigkeit geprüft.

**Fehlerort.** Die Eingänge, deren Signalweg durch den korrigierten Anschluss läuft (der Eingangskegel des Anschlusses). Bei einer Negation am Pin ist der Anschluss die Quelle des Pins, am Ausgang und beim Typtausch der ganze Baustein; bei einer Verbindung ist er die Quelle des Pins vor und nach der Korrektur, der Fehlerort also die Vereinigung beider Kegel. Der Grund: Die alte Quelle trägt ein Signal, das dort nicht hingehört, die neue eines, das fehlt. Beide Eingänge sind vom Fehler berührt; würde der Fehlerort nur den Kegel vor der Korrektur nehmen, zählten Anforderungen über den Eingang, der eigentlich dorthin gehört, obwohl sein Weg in der Schaltung des Schülers fehlt, und nähme er nur den Kegel nach der Korrektur, zählten Anforderungen über den falsch angeschlossenen Eingang.

**Leerer Fehlerort.** Eine Korrektur, in deren Fehlerort kein Eingang liegt (Kegel des Anschlusses vor und nach der Korrektur ohne Eingang), ist keine zulässige Korrektur: Beide Kerne verwerfen einen solchen Hinweis, die Suche übergeht sie. Sonst wäre jede Anforderung „frei“, und eine falsche Schaltung bekäme Punkte, indem die Korrektur einen offenen Pin negiert oder eine Verbindung zu einem Baustein ohne Eingänge ändert; die Rückmeldung nennte eine Ursache, die keine ist. Das trifft alle Arten gleich: die Negation eines offenen Pins, das Entfernen einer Verbindung, deren Quelle keinen Eingang erreicht, und einen Typtausch oder eine Negation am Ausgang eines Bausteins, in dessen Kegel kein Eingang liegt. Ein Anschluss, an dem ein Eingang hängt, hat dagegen immer einen nicht leeren Fehlerort; die Regel schließt also keine echte Korrektur aus.

**Punkte.** Eine Anforderung ist „frei“, wenn sie mit `betrifft` Eingänge nennt und keiner im Fehlerort liegt. Was ohne Korrektur zählte, zählt weiter. Dazu zählt eine freie Anforderung, die in der korrigierten Schaltung erfüllt ist und deren gesamte Hülle von `setzt_voraus` in der korrigierten Schaltung erfüllt ist und frei oder schon in der abgegebenen Schaltung erfüllt war. Alles wird an derselben, der korrigierten Schaltung geprüft: Eine Korrektur, die nur eine Schaltung erzeugt, in der nichts mehr läuft (ein Pin abgeklemmt), würde sonst Sicherheitsanforderungen leer erfüllen und deren Voraussetzung („läuft überhaupt einmal“) aus der abgegebenen Schaltung borgen. Die Punkte sind nie weniger als ohne Korrektur. Schwingt die abgegebene Schaltung, gibt es keine Korrektur; schwingt die korrigierte, ist der Kandidat ungültig. Eine Korrektur, die keine Punkte bringt, wird verworfen.

**Abkürzungen der Suche** (ändern das Ergebnis nicht, ein Test vergleicht mit und ohne): Nur eine bisher unerfüllte Anforderung mit `betrifft` kann Punkte bringen (jeder Gewinn läuft über eine solche, auch über die Hülle). Deshalb kommen nur Bausteine in Frage, die in den Kegel der Ausgänge einer solchen Anforderung hineinwirken (die Werte im Kegel hängen nur vom Kegel ab), nur Fehlerorte, die mindestens eine davon freigeben, und bei „immer“-Anforderungen nur Korrekturen, die das gespeicherte Gegenbeispiel der Anforderung überstehen (der Ablauf ist ein Weg im Zustandsraum der korrigierten Schaltung). Bei einer „erreichbar“-Anforderung gibt es kein Gegenbeispiel, dort wird jeder Kandidat gerechnet.

**Rückmeldung.** Der Bericht (`korrektur`) nennt die vermutete Stelle in der Sprache der Lernenden („Am Eingang R von B002 fehlt vermutlich eine Negation.“, „… ist vermutlich eine Negation zu viel.“, „B003 ist vermutlich kein UND, sondern ein ODER.“, „Bei B004 sind vermutlich die Eingänge S und R vertauscht.“, „Eingang 2 von B003 ist vermutlich falsch angeschlossen; vermutlich gehört S0 dorthin.“), die Punkte, die sie bringt, und welche Anforderungen deshalb zählen (`durch_korrektur`). `berichtAus` baut den Text für beide Kerne aus dem Ergebnis; Maxima liefert nur die Zahlen.

**Messung** (Rechner des Entwicklers, Node mit V8; die Zeiten im Browser liegen in derselben Größe, auf einem Schulrechner bis zum Dreifachen):

| Aufgabe | Bewertung ohne Korrektur | Suche im JS-Kern | Maxima mit Hinweis (ohne) |
|---|---|---|---|
| muehle-band (4 Eingänge, 10 Bausteine) | 0,7 ms | 13 ms im Median, 29 ms größte (20 Fehlerfälle) | 50 ms (17 bis 45 ms) |
| groß (8 Eingänge, 16 Bausteine) | 6 ms | 1,7 s im Median, 2,2 s größte (6 Fehlerfälle) | 2,3 s (1,0 s) |

Die Abkürzungen sparen 10 bis 30 Prozent; schwerer wiegt, dass eine Aufgabe ohne `betrifft` nie sucht. Maxima mit Hinweis kostet bei der großen Aufgabe also etwas mehr als das Doppelte der Bewertung ohne, weil die korrigierte Schaltung mehr Zustände haben kann. Von der Änderung bis zum Antwortfeld (nur die Rechnung des Auswerters, ohne `postMessage` an STACK, das sich nur in Moodle messen lässt) vergehen bei muehle-band und bei der großen Aufgabe mit kurzer Suche 20 bis 40 ms; läuft die Suche über das Budget von 150 ms hinaus (die große Aufgabe mit Korrektur: bis rund 2 s), steht nach etwa 150 ms die Bewertung ohne Korrektur mit Vermerk im Feld und nach dem Ende der Suche die vollständige.

Die volle Suche in Maxima (`lk_suche`, ohne Abkürzungen und ohne Gegenbeispiel-Vorfilter) braucht bei muehle-band Sekunden und bei der großen Aufgabe Stunden und läuft deshalb nur in Tests auf kleinen Aufgaben.

### Bewertung in der STACK-Frage

Die Frage trägt drei Eingaben, alle vom Editor beschrieben: `ans1` die Zahlenliste der Schaltung, `ans2` die Schaltung mit Positionen (damit der Editor beim Neuladen seinen Stand zurückbekommt), `ans3` die Auswertung `punkte;z;offen;text`. Maxima (`lk_abnahme`) liest `ans3` nur über Ziffern (nichts aus dem Antwortfeld wird als Ausdruck ausgewertet), prüft `z` und gibt Punkte und Text weiter; die Gründe stehen im [ADR 0008](adr/0008-bewertung-im-browser.md). `z` ist ein Hash über Schlüssel und Kennung der Frage (zwei Zufallszahlen, die jede erzeugte Frage neu bekommt und die nur in den Fragenvariablen und im Code des Editors stehen), die Zahlen von `ans1`, die Punkte, den Vermerk `offen` und den Text.

Der Editor hält das Antwortfeld zu jedem Zeitpunkt gültig, weil er die Abgabe nicht sieht (er läuft im abgeschotteten Rahmen von `stack_js`, die Testnavigation und die Abgabe am Zeitende rufen `form.submit()` ohne Ereignis): Bei jeder Änderung bewertet `LogoPruef.auswerter` und sucht die Korrektur zunächst in einem Zug mit einem festen Zeitbudget (150 ms). Wird die Suche fertig, gehen `ans1`, `ans2` und die vollständige Auswertung im selben Zug hinaus. Sonst steht zuerst die Bewertung ohne Korrektur mit `offen = 1` im Feld (Maxima gibt dafür 0 Punkte: „Deine Lösung konnte in der verfügbaren Zeit nicht vollständig ausgewertet werden. Deine Lehrkraft bewertet sie nach.“), die Suche läuft in Stücken weiter, schreibt jedes bessere Zwischenergebnis sofort (nie ein schlechteres) und am Ende die vollständige Auswertung ohne Vermerk. Eine neue Änderung verwirft die laufende Suche. Im ungünstigsten Fall, einer Abgabe während der Suche, zählt also das Zwischenergebnis mit Vermerk: 0 Punkte, die Lehrkraft bewertet nach. Eine Auswertung, die nicht zur Schaltung gehört, bekommt 0 Punkte und „Die Auswertung deiner Lösung konnte nicht bestätigt werden. Deine Lehrkraft sieht sie sich an.“ Die Testfälle der Frage tragen die vorberechneten Auswertungen (das Plugin berechnet sie mit dem JS-Kern in QuickJS), dazu ein Fall, dessen Auswertung nicht zur Schaltung gehört.

**Warnleisten.** Solange die Auswertung länger als etwa eine halbe Sekunde läuft, zeigen zwei Leisten, oben über der Werkzeugleiste und unten am Rand, mit Drehsymbol „Deine Lösung wird ausgewertet – bitte kurz warten, bevor du weitergehst.“ Sie haben immer ihren Platz und ihre Höhe und sind ohne laufende Auswertung leer und unsichtbar, damit das Bild nicht springt; sie halten nichts auf, und es gibt keine Erfolgsmeldung. Nur die STACK-Frage hat sie (Option `warnleisten` des Editors).

**Nachbewerten.** Öffnet die Lehrkraft einen Versuch (der Editor nur lesend), rechnet der Editor die vollständige Auswertung im Browser der Lehrkraft aus und zeigt Punkte und Rückmeldung rechts, auch ohne den Schalter `feedback`. Die Punkte trägt die Lehrkraft mit „Bewertung überschreiben“ ein.

### Skill

Der Skill `elektro-logikaufgabe` ist die Arbeitsanweisung der KI. moocp installiert ihn mit dem Plugin (Eintrag `skills` in `plugin.json`; `bauen.ps1` und `bauen.sh` kopieren `skills/` in den Plugin-Ordner). `SKILL.md` trägt die Beratung (Angebot, Wahl des Einsatzorts, Testeinstellungen für dauerhaftes Üben), die Entscheidungen der Lehrkraft und den Ablauf für Anlegen, Ändern und Bewerten; `references/` die Teile, die nur manche Wege brauchen: das JSON-Format, das Ableiten von Anforderungen und Gegenproben, das Erzeugen und Einspielen je Einsatzort. Was Moodle betrifft (Plan vor dem Schreiben, Freigaben, Datenschutz, Tests und Elemente), steht in den Skills von moocp; der Skill verweist darauf. `test/skills_test.dart` prüft Kopf, Verweise auf `references/` und die genannten Werkzeuge.

Ändert ein STACK-Update die JavaScript-Schnittstelle (`stack_js`, `divid`), bleibt der Kasten nicht leer: Der Startcode in der Frage fängt jeden Fehlschlag ab und zeigt Lernenden „Der Schaltungseditor konnte nicht starten. Bitte gib deiner Lehrkraft Bescheid.“ mit einer technischen Zeile für Lehrkraft und KI. Ohne `divid` gilt der Code als eigenständige Seite, mit `divid` aber ohne `stack_js` als Fehler. Der Reparaturweg steht im Skill (Abschnitt „Wenn eine Logikaufgabe nicht mehr geht“): die Logikaufgabe aus der Frage zurücklesen und mit dem aktuellen Plugin als neue Version erzeugen.

### Werkzeuge

Die Logikaufgabe geht als JSON-Objekt in den Parameter `aufgabe` hinein und als JSON-Text heraus: In Claude Desktop kann die KI keine Dateien bearbeiten oder kopieren. Dateien gibt es nur, wo moocp sie braucht oder liefert. Die Beschreibungen sind für die KI geschrieben (was das Werkzeug tut, wann man es nimmt, welches moocp-Werkzeug danach kommt).

| Werkzeug | Wirkung | Parameter | Antwort |
|---|---|---|---|
| `elektro_logik_editor` | schreibend | `aufgabe` oder `entwurf` (beide optional, nicht beide) | Öffnet den Editor und kehrt sofort zurück (Standnummer 0); der Editor bleibt offen. Ein offener Editor endet ohne Stand. |
| `elektro_logik_editor_lesen` | lesend | – | Editor offen: der Stand jetzt als Entwurf (JSON, mit `entwurf: true`) und die Standnummer, dazu der Hinweis, die Lehrkraft um „Fertig“ zu bitten, und ein Hinweis, wenn sich die Seite lange nicht gemeldet hat. „Fertig“ gedrückt: die Logikaufgabe als JSON-Text; hat sich ein Ein- oder Ausgang geändert (Nummer, Name, Schaltverhalten) und gibt es Anforderungen, sagt die Antwort, dass sie neu durchzusehen sind; gibt es keine, sagt sie das. „Abbrechen“ gedrückt: dass es keinen Stand gibt. Kein Editor seit dem Start: Fehler mit dem Weg, einen zu öffnen. |
| `elektro_logik_editor_aendern` | schreibend | `entwurf` (vollständig, Aufbau wie die Eingabe von `elektro_logik_editor`), `standnummer` | Neue Standnummer, wenn die Seite die Änderung übernommen hat. Fehler mit dem, was die KI tun soll: Stand veraltet (neu lesen), Seite antwortet nicht (lesen, Lehrkraft bitten, das Fenster nach vorn zu holen), „Fertig“ oder „Abbrechen“ schon gedrückt (lesen bzw. neuen Editor öffnen), kein Editor offen. |
| `elektro_logik_pruefen` | lesend | `aufgabe` | „in Ordnung“ oder die Meldungen der Prüfung (L2) in Worten; dazu Hinweise, die keine Fehler sind (Anforderungen ohne `betrifft`) |
| `elektro_logik_bewerten` | lesend | `aufgabe`, `schaltung` | Bericht mit Punkten und Gegenbeispielen (`berichtText`) |
| `elektro_logik_frage` | schreibend | `aufgabe`, `vorlage` (XML von `stack_xml`, nur für die STACK-Version), `aufgabentext` (HTML, optional) | Pfad der XML im Ordner des Plugins, nächster Schritt `fragen_importieren` oder `fragen_version_importieren` |
| `elektro_logik_element` | schreibend | `aufgabe`, `ordner` (optional) | Pfad der Datei in `<ordner>/dateien/` (ohne `ordner` im eigenen Ordner des Plugins) und der `<iframe>`-Ausschnitt; Hinweis, dass Lernende die Datei lesen können |
| `elektro_logik_lesen` | lesend | `datei` (`.xml` oder `.html` im Arbeitsordner) | Die Logikaufgabe als JSON-Text |

**Arbeitsordner.** Das Plugin erfährt ihn von moocp: Die App nennt beim `initialize` ihre Adresse für Plugins und gibt jedem Aufruf ein Token mit (`_meta`, `moocp/aufruf`). Mit beidem und dem Schlüssel fragt das Plugin `POST /v1/arbeitsordner` und bekommt den Unterordner `plugin-elektro` im Arbeitsordner; dessen Elternordner ist der Arbeitsordner. `Arbeitsordner` löst jeden Pfad der KI mit Verknüpfungen auf und weist ab, was nicht darin liegt oder nicht vorhanden ist; relative Pfade gelten ab dem Arbeitsordner. Fehlt die Adresse oder das Token, legt und liest kein Werkzeug Dateien. Antworten nennen Dateien relativ zum Arbeitsordner (moocp nimmt relative Pfade an): Ein absoluter Pfad enthielte den Windows-Benutzernamen, und moocp hält ihn beim Prüfen der Antwort für einen möglichen Personennamen.

**Editor und Entwurf.** Die Umwandlung zwischen Entwurf und Logikaufgabe macht die Seite: Ihre Klasse `Entwurf` (`editor.js`) nimmt eine Logikaufgabe oder einen Entwurf entgegen, hält alle Felder, die der Erstellmodus nicht bearbeitet (Anforderungen, Gegenproben, unbekannte Felder), und exportiert sie samt den Positionen der Bausteine. Das Werkzeug reicht die Eingabe unverändert als Entwurf durch und entfernt aus dem Stand nur die Kennung `entwurf`. Zusätzlich übernimmt es aus dem Entwurf, den die KI dem Editor zuletzt gegeben hat (beim Öffnen oder mit `elektro_logik_editor_aendern`), was der Editor je Ein- und Ausgang nicht kennt (etwa `anlaufschutz`) und weitere Anzeige-Schalter (`aufgabeAusStand`). „Fertig“ mit einem Stand, aus dem sich keine Logikaufgabe lesen lässt, lehnt der Server mit der Meldung ab; die Seite zeigt sie, und der Editor bleibt offen.

## Interaktionsdesign

### Hauptaufgaben der Lehrkraft (über die KI)

1. **Logikaufgabe anlegen:** KI berät zu Einsatzort und Schaltern → Editor öffnet sich im Browser (leer oder mit Entwurf der KI) → Lehrkraft baut und spricht dabei mit der KI, die auf Wunsch liest und ändert, dann „Fertig“ → KI holt den Stand ab und legt Anforderungen in Worten vor, Lehrkraft sagt Ja → Plugin prüft → Plugin erzeugt Frage oder Element → KI spielt es mit moocp ein → Lehrkraft probiert es in der Vorschau aus.
2. **Logikaufgabe ändern:** KI liest den Einsatzort → Editor öffnet sich mit dem Stand → weiter wie beim Anlegen; eine Frage wird als neue Version eingespielt.
3. **Lösung bewerten lassen** (zum Erproben, etwa mit einem gesammelten Schülerfehler): Bericht mit Gegenbeispiel.

### Editor für Lehrkräfte

- Das Plugin startet einen Webserver auf `127.0.0.1` und öffnet den Standardbrowser. Die Adresse trägt einen Zufallsschlüssel als erstes Pfadsegment (`http://127.0.0.1:<Port>/<Schlüssel>/logik/editor/erstellen.html`); Anfragen ohne den Schlüssel und mit fremdem Host-Kopf lehnt der Server ab, ausgeliefert wird nur aus `web/`, und die Seite darf nichts von außen laden. Jeder Aufruf bekommt einen eigenen Schlüssel. `elektro_logik_editor` kehrt zurück, sobald der Browser gestartet ist; der Editor bleibt offen, und die KI redet mit der Lehrkraft weiter. „Fertig – an die KI geben“ legt den Stand als fertig ab, und die Seite sagt, dass sich das Fenster schließen lässt; „Abbrechen“ in der Seite beendet den Editor ohne Stand. Die KI holt beides mit `elektro_logik_editor_lesen` ab.
- Es ist höchstens ein Editor offen. Ein neuer Aufruf beendet einen offenen ohne Stand, und dessen Seite sagt es. Die Seite fragt dazu einmal je Sekunde den Zustand ihrer Sitzung ab; ist das Plugin schon beendet, sagt sie auch das. Eine beendete Seite bleibt mit dem Stand der Lehrkraft sichtbar, nur geht nichts mehr an die KI.
- Der Server endet, sobald kein Editor mehr offen ist, also mit „Fertig“ oder „Abbrechen“. Das Ergebnis liegt dann im `EditorDienst` im Speicher des Plugins und bleibt lesbar (auch mehrfach), bis ein neuer Editor geöffnet wird oder das Plugin endet. So wartet kein Server auf die KI, und der fertige Stand geht nicht verloren, wenn die KI ihn erst später abholt. Ein offener Editor, dessen Fenster die Lehrkraft schließt, bleibt bis zum nächsten Editor offen; `lies` meldet dann, dass sich die Seite lange nicht gemeldet hat (zehn Sekunden), und liefert den letzten Stand, den sie gemeldet hat.
- Der Editor für eine Funktion ist `lib/features/<name>/data/` zugeordnet und nennt dem `EditorDienst` nur seine Seite und den Entwurf; die Sitzungen, Schlüssel und das Öffnen des Browsers sind Sache von `lib/core/web/`.

### KI ändert den offenen Editor

- **Standnummer.** Die Seite zählt jede Änderung der Lehrkraft am Entwurf hoch (sie vergleicht dazu den exportierten Stand, deshalb zählen auch Ziehen, Titel, Neu und Öffnen) und meldet Stand und Nummer mit `POST api/stand`, höchstens einmal je Sekunde mit ihrer Abfrage. Die Seite zählt, nicht das Plugin: Nur sie weiß, was in der Sekunde seit der letzten Meldung geschah. Bis sie sich meldet, gilt der Entwurf, mit dem der Editor geöffnet wurde, als Stand 0.
- **Ändern.** `elektro_logik_editor_aendern` nennt den vollständigen Entwurf und die Standnummer, auf der er beruht. Stimmt sie nicht mit der letzten gemeldeten überein, weist das Plugin sofort ab. Sonst bietet es die Änderung in der Antwort von `api/status` an; die Seite prüft die Nummer noch einmal selbst (gegen eine Änderung, die gerade erst geschah), übernimmt sie und antwortet mit der neuen Nummer. Das Werkzeug wartet auf diese Antwort, höchstens fünf Sekunden, und sagt sonst, dass die Seite nicht geantwortet hat. Eine neuere Änderung überholt eine, die die Seite noch nicht geholt hat; ein neuer Editor beendet sie.
- **Übernahme in der Seite** (`Entwurf.uebernimm`, `editor.uebernimmEntwurf`): Je Seite (Ausgangsstellung, Musterlösung) wird die Schaltung mit `Modell.lade` geladen, also als ein Rückgängig-Schritt; wo nichts zu ändern ist, entsteht keiner. Titel, Aufgabentext, Schalter, Namen und Beschreibungen der Ein- und Ausgänge und die übrigen Felder werden ersetzt; sie gehören wie sonst nicht zum Rückgängig-Verlauf. Bausteine, die der Entwurf ohne Position nennt, behalten die bisherige oder bekommen den Platz der automatischen Anordnung und rücken nach unten, bis sie nichts überdecken. Neue und geänderte (auch verschobene) Teile sind sechs Sekunden blau umrahmt, die Meldung im Kopfbereich sagt, was sich je Seite geändert hat. Die Auswahl bleibt, soweit es die Teile noch gibt; eine laufende Simulation endet, weil sich die Schaltung unter ihr ändert.
- **Während des Ziehens** (Baustein, Leitung, Rahmen, aus der Leiste) übernimmt die Seite nicht, sondern meldet „aufgeschoben“ und übernimmt danach; hat die Lehrkraft in der Zwischenzeit etwas geändert, verwirft sie die Änderung und sagt es ihr. Bei einem offenen Fenster (Eigenschaften) wartet sie nicht.
- **Rückgängig.** Ein Strg+Z pro betroffener Seite; hat die KI beide Seiten geändert, sind es zwei, und die Meldung sagt es.

### Lernende

Unverändert gegenüber dem Baukasten: Editor mit Simulationsmodus; je nach Schaltern „Lösung prüfen“ und „Musterlösung“ und neu die Zwischenablage. „Lösung prüfen“ zeigt zusätzlich, wenn ein einzelner Fehler vermutet wird, in einem blauen Kasten die Stelle in der Sprache der Lernenden und welche Anforderungen deshalb trotzdem zählen; diese Zeilen tragen den Zusatz „Zählt trotzdem“, bleiben aber anklickbar und zeigen ihr Gegenbeispiel.

Die Werkzeugleiste ist eine Zeile: links das Menü „Datei ▾“, dann feste Gruppen mit Trennstrich (Bearbeiten, Ansicht, im Erstellmodus die Seitenwahl, Prüfen), rechts die Simulation als einzige hervorgehobene Aktion. Ausgeschaltete Knöpfe fehlen, die übrigen bleiben an ihrem Platz. In einem schmalen Rahmen zeigen Bearbeiten und Ansicht nur Symbole mit Tooltip; reicht die Breite dann noch nicht, bricht die Leiste zwischen den Gruppen um. Eine waagerechte Bildlaufleiste gibt es nicht, weil sie niemand findet, und aus dem Moodle-Rahmen kann das Element nicht ausbrechen.

- **Beschriftung von Ein- und Ausgängen:** Im Kästchen steht die Nummer („I1“, „Q2“), das Kontaktsymbol zeigt das Schaltverhalten; darunter steht kein Text. Über dem Kästchen steht „Name Bedeutung“ („S1 Mühle Ein“, aus `name` und `text`; ohne `text` nur der Name). Ab 16 Zeichen wird mit „…“ gekürzt, damit die Kopfzeile im üblichen Raster keine Nachbarn überdeckt; der volle Text steht im Tooltip. Die Bedeutung kurz zu halten ist Sache des Skills; längere Erklärungen gehören in den Moodle-Text über dem Editor, der eingebettete Aufgabentext bleibt kurz.
- **Menü „Datei“ für Lernende:** „Öffnen …“ (Strg+O) und „Speichern“ (Strg+S) mit dem Schalter `export`; danach, durch einen Strich getrennt, „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“ mit dem Schalter `zwischenablage`. Ohne Einträge gibt es kein Menü. Wo Speichern nie gehen kann (Element im Moodle-Rahmen, STACK-Frage ohne lesbaren Quelltext), fehlt „Speichern“; ein ausgegrauter Punkt mit Begründung hilft Schülern mit wenig Computererfahrung nicht.
- **Menü „Datei“ im Erstellmodus:** „Neu“, „Öffnen …“ (Strg+O), „Beispiel öffnen ▸“ (nur, wenn die Seite Beispiele mitgibt; die Seite des Plugins tut es nicht) und „Speichern“ (Strg+S; mit Übergabe an die KI heißt der Eintrag „Fertig – an die KI geben“). Im Kopf bleiben Titel, Aufgabentext, die Schalter für Lernende und „Abbrechen“.
- **Einführung im Erstellmodus:** Öffnet die KI den Editor (`erstellen.html`, Option `einfuehrung`), steht zuerst ein Fenster mit drei Sätzen: zwischen „Ausgangsstellung“ und „Musterlösung“ umschalten; erst die Musterlösung bauen, sie als Ausgangsstellung übernehmen und dort kürzen, was die Schüler bauen sollen; mit den Häkchen festlegen, was die Schüler sehen. Es ist ein Fenster und keine Meldung im Kopf, weil es vor dem ersten Klick gelesen werden soll; „Verstanden“, × oder Esc schließen es. Neu und Öffnen zeigen es nicht noch einmal.
- **Zwischenablage:** Kopieren versucht `navigator.clipboard.writeText`, dann `execCommand('copy')` über ein verstecktes markiertes Feld und erst zuletzt ein Fenster mit markiertem Text für Strg+C. Laden öffnet immer ein Fenster mit einem Feld für Strg+V und lädt sofort nach dem Einfügen: `navigator.clipboard.readText` ist im Moodle-Rahmen in Chrome und Edge gesperrt und zeigt in Firefox ein zusätzliches Menü „Einfügen“, ein Weg für alle Browser ist für Schüler einfacher. Beim Kopieren ist der Rückweg über `execCommand` im Rahmen von Chrome und Edge der Normalfall und zeigt keine Fehlermeldung. Der Text ist derselbe Stand wie in der heruntergeladenen Datei; Laden lässt sich mit Strg+Z zurücknehmen.
- **Tastatur:** Das Menü öffnet mit Enter, Leertaste oder Pfeil runter, Pfeiltasten wählen, Esc schließt und gibt den Fokus an den Menüknopf zurück (ARIA `menu`/`menuitem`). Strg+O und Strg+S gelten nur, solange der Fokus im Editor ist.
