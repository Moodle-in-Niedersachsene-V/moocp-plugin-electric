# Bewertung ausprobieren statt beurteilen

Status: ready-for-human (umgesetzt; offen: Abnahme im Browser und Abschlussreview, siehe Comments)

Entscheidung und Gründe: [ADR 0011](../../docs/adr/0011-bewertung-ausprobieren-statt-beurteilen.md).

## Anlass

Der Modus „Bewertung prüfen“ verlangt vor jedem Erzeugen bis zu fünf Urteile der Lehrkraft. Die Urteile ändern selten etwas: Wo die Lehrkraft mehr Punkte will, als die Schaltung an Verhalten zeigt, kann kein Schema das erfüllen (ADR 0009). Geholfen hat dagegen, eine bestimmte Lösung zu sehen, ihre Bewertung auszuprobieren und bei einem seltsamen Ergebnis die Debug-Informationen an die KI zu geben.

## Entscheidungen (mit dem Entwickler getroffen)

1. Der Modus „Bewertung prüfen“ entfällt ganz: Seite, Werkzeug, Urteile, Probelösungen zum Durchsehen, Pflichtschritt im Ablauf.
2. Die Bewertung nach Verhalten bleibt überall, wie sie ist (STACK-Frage und Element, ADR 0009). In einer benoteten Prüfung sind ihre Punkte eine Vorprüfung, die die Lehrkraft durchsieht. Die Prüfkerne ändern ihre Punkte nicht.
3. Im Erstellmodus gibt es eine dritte Seite „Ausprobieren“, auf der die Lehrkraft eine beliebige Lösung baut und ihre Bewertung sieht. Sie ist freiwillig; die KI bietet sie nach dem Ableiten der Anforderungen einmal an.
4. Ob unfertige Lösungen zu viele Punkte bekommen, prüft die KI mit `elektro_logik_pruefen`, nicht die Lehrkraft.
5. Der Knopf „Debug-Informationen kopieren“ ist in jeder Ansicht erreichbar, auf Seiten für Lernende aber versteckt (fünfmal betätigen).
6. Keine eigene Vorschau der Schüleransicht vor dem Einspielen; die Vorschau in Moodle reicht.
7. Bekommt die leere Schaltung Punkte, ist das eine Meldung der Prüfung (sie sperrt das Erzeugen, bis das Schema repariert ist), keine bloße Tatsache.
8. Im Erstellmodus ist der Debug-Knopf sichtbar; versteckt ist er nur auf Seiten, die auch Lernende sehen. Auslöser ist dort die Statuszeile (fünfmal in drei Sekunden, Klick oder Tastatur).
9. Die KI legt der Lehrkraft das Bewertungsschema wieder als Tabelle in Worten vor (Anforderung, Punkte), nie als Ausdrücke. Die Gewichte sind das, was die Lehrkraft am Schema entscheiden kann; ohne den Modus sähe sie sie sonst nirgends.
10. Umgesetzt wird auf dem heutigen Stand, nicht durch Zurückgehen auf einen Stand vor dem Modus: Bewertung nach Verhalten, Einzelfehler, Merker und Rückführungsregel und alle Fehlerbehebungen seither bleiben.

## Umfang

### Entfernen

- `web/logik/editor/bewertung.html`, `web/logik/editor/bewertung-pruefen.js` und in `editor.js`, `editor.css`, `hilfe.js` alles, was nur `modus: 'bewertung'` dient (Kopf mit ◀ ▶, Übersicht, eigene Lösungen, Urteil, Fortschritt, gesperrte Probelösungen).
- Das Werkzeug `elektro_logik_bewertung_pruefen`, `lib/features/logik/domain/bewertung_pruefen.dart`, der Modus in `LogikEditor` (`lib/features/logik/data/logik_editor.dart`) und die Zweige dazu in `elektro_logik_editor_lesen` und `elektro_logik_editor_aendern` (`logik_werkzeuge.dart`).
- Aus `web/logik/kern/logo-probe.js` die Kandidaten mit Einzelfehler und ihre Auswahl (`waehleProben`, `probeSucher`, `umkehrung`, `mitAenderung`) und was sonst nur ihnen dient, ebenso in `Pruefkern`, `JsPruefkern`, `kern_klebstoff.dart` und `domain/probeloesung.dart`. Was die Teillösungen brauchen (`ohneAusgang`, `bleibtAngeschlossen`), bleibt. Kein toter Code; wo die Reste am besten liegen (eigene Datei oder nicht), entscheidet die Umsetzung und hält es in `docs/design.md` fest.
- Tests des entfernten Verhaltens (`test/logik/bewertung_pruefen_test.dart`, die Einzelfehler-Proben in `test/logik/probeloesungen_test.dart`, die Prüfung „keine Probelösung verletzt die Rückführungsregel“). Tests für Verhalten, das bleibt (Teillösungen, `korrekturText`, `anwende`, Suche nach dem Einzelfehler), bleiben unverändert.
- Gegenproben mit `punkte` bleiben als Format und als Prüfung gültig (bestehende Aufgaben tragen sie); nur ihre Rolle als Gedächtnis des Modus entfällt. Prüfen, wie `elektro_logik_pruefen` eine gespeicherte Gegenprobe behandelt, deren Name „… – sollte N Punkte bekommen“ lautet und die diese Punkte nicht bekommt: Sie darf das Ändern einer bestehenden Aufgabe nicht blockieren, ohne dass die Meldung sagt, was zu tun ist (Gegenprobe entfernen oder ihre Punkte anpassen). Ergebnis im Kommentar festhalten.

### Seite „Ausprobieren“ im Erstellmodus (`web/logik/editor/editor.js`)

- Die Seitenwahl zeigt „Ausgangsstellung“, „Musterlösung“, „Ausprobieren“. Ohne Anforderungen ist „Ausprobieren“ nicht wählbar und sagt warum (derselbe Grund wie der vorhandene Hinweis „Prüfen möglich, sobald die KI die Anforderungen ergänzt hat“).
- Die Seite ist eine freie Schaltung, bearbeitbar wie im Schülermodus, mit eigenem Rückgängig-Verlauf wie die anderen Seiten. Sie beginnt als Kopie der Ausgangsstellung. Zwei Befehle setzen sie neu: „Von der Ausgangsstellung beginnen“ und „Von der Musterlösung beginnen“; beide sind ein Rückgängig-Schritt und fragen nicht nach.
- Sie gehört nicht zur Aufgabe: Sie steht weder im Stand noch im Entwurf, zählt die Standnummer nicht hoch, und „Fertig“ gibt sie nicht weiter. Ein Band über der Fläche sagt das („Ausprobieren – gehört nicht zur Aufgabe“). Sie bleibt beim Seitenwechsel erhalten, solange die Seite offen ist; nach dem Schließen ist sie weg.
- „Lösung prüfen“ bewertet auf dieser Seite diese Schaltung gegen die Anforderungen der Aufgabe und zeigt die Rückmeldung so, wie Lernende sie bekommen (Punkte je Anforderung, klickbare Abläufe, Kasten „Nur ein Fehler“). Auf den beiden anderen Seiten bleibt alles wie bisher.
- Unter der Rückmeldung steht bei einem Einzelfehler der Erklärtext aus dem bisherigen Modus („Diese Lösung hat genau einen Fehler. Die Punkte zeigen, was die Schaltung damit noch leistet, …“); er erklärt der Lehrkraft die niedrigen Punkte, Lernende sehen ihn nicht.
- Ist „Lösung prüfen“ für Schüler nicht freigegeben, sagt eine Zeile über der Rückmeldung, dass Schüler diese Rückmeldung nicht sehen.
- Ändert die KI die Aufgabe am offenen Editor (`elektro_logik_editor_aendern`) oder die Lehrkraft die Musterlösung oder die Ein- und Ausgänge, bleibt die Schaltung der Seite stehen; eine gezeigte Rückmeldung gilt als veraltet, wie bei jeder Änderung der geprüften Schaltung.
- Tastatur und Zeiger wie auf den anderen Seiten; die Seitenwahl ist mit Tab erreichbar.

### Schema-Prüfung in `elektro_logik_pruefen`

- Die Prüfung bewertet zusätzlich die leere Schaltung (kein Baustein, alle Ausgänge offen) und je Ausgang die Teillösung (Musterlösung ohne diesen Ausgang und ohne die Bausteine, die nur zu ihm führen; die vorhandene Funktion).
- Bekommt die leere Schaltung Punkte, ist das eine Meldung der Prüfung, mit den angerechneten Anforderungen und dem Hinweis, dass ihnen eine Voraussetzung fehlt („läuft überhaupt einmal“).
- Die Teillösungen stehen als Tatsachen in der Antwort, auch wenn die Prüfung sonst „in Ordnung“ ist: je Teillösung Beschreibung, Punkte, Höchstpunkte und die angerechneten Anforderungen. Sie sind keine Meldungen und sperren das Erzeugen nicht.
- Das ist eine Prüfung der Aufgabe und liegt außerhalb der Punkteberechnung; die Prüfkerne (`web/logik/kern/logo-pruef.js`, `logo-kern.mac`) rechnen unverändert.
- Dieselbe Prüfung läuft, wo `elektro_logik_editor_lesen` eine fertige Logikaufgabe wie `elektro_logik_pruefen` prüft.

### Debug-Informationen (`editor.js`)

- `debugKnopfSichtbar`: im Erstellmodus immer. Im Schülermodus und beim Rückblick auf einen Versuch erst, nachdem die Statuszeile fünfmal innerhalb von drei Sekunden betätigt wurde (Klick, oder mit Fokus Enter oder Leertaste); danach bleibt der Knopf, bis die Seite neu geladen wird. Die Statuszeile ist dafür fokussierbar, zeigt aber keinen Hinweis auf die Funktion.
- Auf Seiten für Lernende enthält der Text Musterlösung und Gegenproben nur, wenn `anzeige.musterloesung` gesetzt ist; sonst fehlen die Felder mit dem Vermerk, dass sie ausgelassen sind. Anforderungen, die eigene Schaltung, Simulation und Bericht stehen immer darin (sie stehen ohnehin in der Seite, ADR 0008).
- Die Abschnitte zu „Bewertung prüfen“ entfallen; die Seite „Ausprobieren“ erscheint wie jede Seite unter „Angezeigte Seite“ bzw. „Weitere Seiten“ mit ihrer Bewertung.
- `test/logik/editor_debug_test.dart` deckt die neue Sichtbarkeit und das Auslassen ab.

### Skill (`skills/elektro-logikaufgabe/`)

- Schritt „Bewertung prüfen“ und die Besprechung der Abweichungen entfallen, ebenso die Regel, wann der Modus zu öffnen ist.
- Nach dem Ableiten und `elektro_logik_pruefen` liest die KI die Punkte der Teillösungen. Auffällig ist, wenn eine Teillösung Punkte für Anforderungen des fehlenden Ausgangs bekommt; dann fehlt eine Voraussetzung, und die KI behebt das Schema selbst, bevor sie weitermacht. 
- Danach legt die KI in einer Nachricht vor: das Schema als Tabelle in Worten (je Anforderung Text und Punkte, Hilfsanforderungen ohne Punkte weggelassen, Summe darunter; keine Ausdrücke, keine Ids), einen Satz dazu, was unfertige Lösungen bekommen (etwa „Ohne das Förderband gibt es 14 von 32 Punkten“), und den Satz, dass ein einzelner Fehler alle Punkte kosten kann, wenn danach nichts mehr läuft. Sie fragt einmal: passt die Gewichtung, und soll die Bewertung ausprobiert werden? Will die Lehrkraft andere Gewichte, ändert die KI die Punkte, prüft neu und zeigt die Tabelle noch einmal.
- Ausprobieren ist freiwillig. Bei Ja öffnet die KI `elektro_logik_editor` mit der Aufgabe, nennt die Seite „Ausprobieren“ und beendet ihre Antwort; nach „Fertig“ geht es über die vorhandene Einordnung der Änderung weiter. Bei Nein erzeugt sie.
- Beim Ändern einer bestehenden Aufgabe zeigt die KI die Tabelle nur, wenn sich Anforderungen oder Punkte geändert haben.
- Die Leitsätze zu Punkten bleiben (ADR 0009): Will die Lehrkraft mehr Punkte, als die Schaltung an Verhalten zeigt, ändert die KI dafür kein Schema und nennt den Weg über das Nachbewerten.
- Der Skill erklärt, wie die Lehrkraft die Debug-Informationen bekommt (auch in der Vorschau in Moodle).

### Beispielaufgabe „Steinmühle“

- Die Aufgabe aus dem Anlass liegt mit fünf Lösungen unter `.scratch/bewertung-ausprobieren/steinmuehle/` (`aufgabe.json`, `loesungen/*.json` mit `erwartet`; die Punkte sind mit dem JS-Kern nachgerechnet: leer 0, ohne Band 14, Bandstart mit S3 30, Setzeingang offen 0, Setzeingang negiert 24, Musterlösung 32 von 32). Sie zieht als drittes Beispiel nach `test/logik/beispiele/steinmuehle/` um; die Vergleichsdaten unter `test/logik/vergleich/steinmuehle/` werden auf dem Weg erzeugt, auf dem die der anderen Beispiele entstanden sind. Die Abnahme unten und die neuen Tests der Schema-Prüfung nutzen sie.

### Dokumentation

- `docs/adr/0011-…md`: Status auf „gilt“. `docs/adr/0009-…md`: den Absatz „Modus ‚Bewertung prüfen‘“ und den verworfenen Punkt „Den Modus ‚Bewertung prüfen‘ streichen“ durch einen Verweis auf ADR 0011 ersetzen.
- `docs/requirements.md` (die Anforderung zum Modus ersetzen), `docs/design.md` (Projektstruktur, Tabelle der Werkzeuge, Hauptaufgaben, Abschnitt „Modus ‚Bewertung prüfen‘“ durch „Seite ‚Ausprobieren‘“ ersetzen, Debug-Informationen, Messung der Probelösungen), `README.md` (Ablauf, Abschnitt „Bewertung prüfen“, Debug-Informationen mit dem versteckten Weg; der Abschnitt „Wofür die Punkte taugen und wofür nicht“ steht schon und bleibt, dort nur den Verweis auf die Seite „Ausprobieren“ ergänzen), `GLOSSARY.md` (Probelösung, Bewertung prüfen, Eigene Lösung; neu: Ausprobieren, Teillösung), `CHANGELOG.md` (je eine Überschrift).
- Bildschirmfotos: `docs/images/editor-bewertung.png` und seine Szene in `docs/images/quelle/szene.js` entfallen; ein Bild der Seite „Ausprobieren“ kommt dazu. Was sich nicht neu erzeugen lässt, melden.

## Bestehende Fragen in Moodle

Fragen und Elemente tragen Editor und Prüfkern in sich (ADR 0004, 0008) und haben den Modus nie geladen. Sie arbeiten unverändert weiter; den versteckten Debug-Knopf haben sie erst nach dem erneuten Erzeugen.

## Abnahme

- Alle Tests laufen (auch die mit Maxima, soweit vorhanden; sonst ausdrücklich melden), Analyzer sauber, Formatter angewandt.
- An der Aufgabe „Steuerung einer Steinmühle“: `elektro_logik_pruefen` nennt die Teillösung ohne Förderband mit 14 von 32 Punkten und meldet nichts zur leeren Schaltung. Dieselbe Aufgabe ohne die Hilfsanforderungen `muehle_laeuft` und `band_laeuft` (und ohne `setzt_voraus` darauf) ergibt die Meldung zur leeren Schaltung.
- Im Erstellmodus mit dieser Aufgabe: Seite „Ausprobieren“, „Von der Musterlösung beginnen“, den Eingang S von B001 lösen, „Lösung prüfen“ zeigt 0 von 32 Punkten, den Einzelfehler und den Erklärtext. „Fertig“ gibt die Aufgabe unverändert weiter.
- Im Schülermodus ist der Debug-Knopf nicht zu sehen und erscheint nach fünfmal Enter auf der Statuszeile; der kopierte Text enthält ohne den Schalter „Musterlösung“ keine Musterlösung.
- `elektro_logik_bewertung_pruefen` gibt es nicht mehr; kein Text (Werkzeugbeschreibungen, Skill, Doku, Hilfe) nennt den Modus noch.

## Abschlussreview

Vor dem Modus (bis Commit `fb27763^`) gab es schon einen Ablauf ohne Pflichtschritt: Die KI legte die Tabelle vor und erzeugte. Der neue Ablauf ist ihm ähnlich, aber nicht derselbe. Nach der Umsetzung vergleicht die Hauptsitzung beide (Skill und `docs/design.md` von `fb27763^` gegen den neuen Stand) und prüft:

- Ist der neue Ablauf von der Idee her stimmig, und fehlt nichts, was der alte hatte und das noch gebraucht wird?
- Ist nichts aus dem alten zurückgekommen, das inzwischen überholt ist: die Spalte zu den Tastern (`betrifft`), die Gutschrift über die Korrektur, der Satz „ein Fehler setzt nicht die ganze Aufgabe auf 0“ (seit ADR 0009 falsch)?
- Sind die Fehlerbehebungen seit dem Modus noch da (Bewertung nach Verhalten, Einzelfehler, Merker und Rückführungsregel, Eingänge ohne Beschaltung)?
- Passen Skill, Werkzeugbeschreibungen, README, `docs/` und GLOSSARY zueinander und zum Code?

## Comments

### Umsetzung (Agent)

**Entscheidungen, wo die Spec eine Wahl ließ** (festgehalten in `docs/design.md`):

- Die Teillösungen liegen in einer eigenen Datei `web/logik/kern/logo-teil.js` (vorher `logo-probe.js`), die nur das Plugin lädt; Einzelfehler-Proben, Auswahl und `probeSucher` sind weg. `logo-pruef.js` gibt über `intern` nur noch `hoechstpunkte`, `alleHinweise`, `anwende` heraus (`NE` und `jetzt` brauchte nur der Modus); deshalb sind die beiden `aufgabe.stack.xml` der Vergleichsdaten neu erzeugt (einzige Änderung darin: diese Zeile). Die Punkteberechnung ist unverändert.
- Teillösungen: je Ausgang, den die Musterlösung baut; es fehlen die leere (nur ein Ausgang), nicht übersetzbare und schwingende. Sie stehen in den Antworten von `elektro_logik_pruefen` und von `elektro_logik_editor_lesen` (beim Prüfen einer fertigen Aufgabe), in beiden Fällen auch bei „in Ordnung“, und werden nur mit gültiger Musterlösung und gültigen Anforderungen gerechnet.
- Leere Schaltung: Die vorhandene Prüfung in `pruefeAufgabe` bleibt, nur die Meldung nennt jetzt die fehlende Voraussetzung („läuft überhaupt einmal“, `setzt_voraus`).
- Seite „Ausprobieren“: entsteht beim ersten Wählen als Kopie der Ausgangsstellung, steht in `Entwurf.seiten`, aber Export, Schlüssel, `verwendet` und `uebernimm` gehen nur über `AUFGABEN_SEITEN` (eigen, muster). Ihr Modell ist ein `ProbeModell` (wie bei Lernenden, Angaben der Ein- und Ausgänge live aus dem Entwurf), damit Eigenschaften dort die Aufgabe nicht ändern. Ob es sie gibt, entscheidet wie bei „Lösung prüfen“ der Start des Editors (Anforderungen vorhanden).
- Debug-Text für Lernende: `debugAufgabe` arbeitet mit einer Liste erlaubter Felder statt verbotener, weil der Editor in der STACK-Frage sonst das Wort `gegenproben` mitbrächte, das `stack_frage_test` (zu Recht) im Fragetext verbietet.
- CHANGELOG: Die Zeilen zum Modus standen nur unter „Unveröffentlicht“; sie sind durch die neuen ersetzt statt ergänzt, damit ein Release nicht „Modus eingeführt“ und „Modus entfernt“ zugleich nennt.
- Der Test „keine Probelösung verletzt die Regel“ ist nicht gelöscht, sondern auf Teillösungen umgestellt (dasselbe Verhalten, das bleibt); gelöscht ist „Umverbinden am RS“ (nur über Einzelfehler-Proben erreichbar). `probeloesungen_test.dart` heißt jetzt `teilloesungen_test.dart` und enthält die Teillösungs-Tests.

**Gegenprobe „… – sollte N Punkte bekommen“** (Prüfauftrag aus „Entfernen“): `elektro_logik_pruefen` behandelt sie wie jede Gegenprobe mit `punkte`. Bekommt sie andere Punkte, ist das weiter eine Meldung und sperrt das Erzeugen; die Meldung sagt jetzt, was zu tun ist: „Frag die Lehrkraft: Passen die neuen Punkte, setze punkte der Gegenprobe auf N oder entferne die Gegenprobe; sonst passe die Anforderungen an.“ Der Name selbst spielt keine Rolle mehr.

**Prüfung:** `dart format` ohne Änderungen, `dart analyze` ohne Befund, `dart test` (mit Maxima) 564 bestanden, 1 übersprungen (Messung).

**Offen / nicht geprüft:**

- Abnahme im Browser (Ausprobieren an der Steinmühle mit gelöstem Eingang S von B001, fünfmal Enter auf der Statuszeile im Schülermodus, „Fertig“ gibt die Aufgabe unverändert weiter) ist nur über die Modelltests und ein Bildschirmfoto der Seite (muehle-band) geprüft, nicht von Hand.
- Im Erstellmodus bricht die Werkzeugleiste bei 1400 px Breite jetzt um: Der Debug-Knopf (dort neu sichtbar) und der dritte Seitenknopf passen nicht mehr in eine Zeile (siehe `docs/images/editor-erstellen.png`).
- `docs/images/editor-simulation.png` und `editor-pruefen.png` sind nicht neu erzeugt (die Schüleransicht hat sich sichtbar nicht geändert).
- Abschlussreview gegen `fb27763^` durch die Hauptsitzung.
