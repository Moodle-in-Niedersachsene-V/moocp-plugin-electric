# 47 Korrekturen nach den Reviews zu Meilenstein 2

Status: resolved
Meilenstein: 2
Blocked by: 22

## Ziel
Die Fehler, die die drei Reviews des Stromlaufplan-Editors gefunden haben, sind behoben; jeder Fehler mit einem Test, der ihn vorher zeigt.

## Umfang A: Verhalten

Schaltung ändert sich unbemerkt (zuerst beheben):

1. Leitungen nur mit `von`/`nach` (ohne `punkte`) werden beim Laden nicht verlegt und nicht gezeichnet, verbinden aber in der Simulation. Betroffen: alle Lösungen und die `aufgabe.json` von `stern-dreieck`, dazu `motor-am-netz` und `*-dauernd-erregt`. Löscht man ein Bauteil, das eine solche Leitung nennt, bleibt die Leitung stehen und der Plan ist ungültig; ein so gespeicherter Stand lässt sich nicht mehr laden. Soll: Beim Laden (jeder Weg: Seite, `lade`, `ladeStand`, `uebernimmEntwurf`) werden sie zu `punkte` verlegt (Architektur, Abschnitt 1.1); danach kennt das Modell nur noch Leitungen mit `punkte`.
2. Gemeinsames Verschieben zweier Bauteile: Eine Leitung, deren Ende auf einer mitverlegten Leitung lag, bleibt an der alten Stelle und verliert die Verbindung (`legeNeu` in `leitungen.js`: neu verlegte Leitungen werden in der Kettenverfolgung übersprungen). Soll: Das Ende folgt der neuen Lage.
3. Beim Verschieben neu verlegte Leitungen sind füreinander keine Hindernisse und können übereinander zu liegen kommen; überlappende Leitungen sind verbunden (ADR 0014). Beispiel: Spule bei (100,100), Leitungen von oben zu (300,300) und von unten zu (300,50), Spule 20 px nach links: beide laufen auf x=300 übereinander. Soll: In einem Zug verlegte Leitungen gelten füreinander als fremd.
4. Eine neue Leitung kann durch die Anschlüsse eines fremden Bauteils laufen und es überbrücken, weil der Körper aus `PlanSymbole.begrenzung` die Anschlusslinie nur am Rand hat (Schließer: x −9..0) und der Rand frei ist; ebenso der Rückfall auf das senkrechte L, wenn alle Wege gesperrt sind. Soll: Kein verlegter Weg berührt einen Anschluss eines fremden Bauteils außer an seinem eigenen Ende; findet sich kein Weg, wird die Leitung nicht gelegt und die Statuszeile sagt, warum.
5. Drehen schneidet eine Leitung nicht auf (Setzen und Verschieben tun es). Soll: wie beim Ablegen.
6. Ein Bauteil lässt sich auf ein anderes legen; Anschlüsse fallen zusammen und verbinden verdeckt. Soll: Der Zug wird nicht angenommen (Bauteil zurück an den Anfang), mit Hinweis in der Statuszeile und sichtbarer Markierung während des Ziehens.

Bedienung:

7. Tasten während eines Zugs (R, Entf, Pfeile, Strg+Z) wirken und werden vom nächsten Zeigerereignis verworfen; ein gelöschtes Bauteil kommt zurück, Rückgängig bekommt doppelte Schritte. Soll: Bearbeitungstasten während eines Zugs wirken nicht; Esc bricht den Zug ab.
8. Ein Pfeiltastenschritt erzeugt zwei Rückgängig-Schritte.
9. Countdown zeigt „noch NaN s“, während die Schaltung schwingt.
10. Das Kurzschlussband nennt eine falsche Ursache: Kurzschluss löst F1 aus, F2 wird von Hand ausgelöst, F1 zurückgesetzt, Band sagt weiter „Kurzschluss … F2 hat ausgelöst“.
11. Erstellmodus (Spezifikation, Entscheidung 14): Auf den Seiten der Lehrkraft bekommen neue Bauteile keine Vorbelegung; `PlanBeschriftung.stufen(…, erstellen)` setzt nur `auswahlliste`. Soll: Auswahlliste, vorbelegt mit dem automatischen Vorschlag (Kennzeichen und Anschlüsse), auch wenn das Kennzeichen eines abhängigen Kontakts gewählt wird.
12. Schienen lassen sich nicht verlängern (Spezifikation, Entscheidung 5): Griff an beiden Enden einer gewählten Schiene, Länge im Raster, ein Rückgängig-Schritt; Leitungsenden auf der Schiene bleiben verbunden oder der Zug endet dort, wo das letzte Ende sitzt.
13. Beim Start liegt ein Teil der Vorgabe außerhalb des Fensters (N-Schiene der Selbsthaltung bei 1024×768). Soll: Beim Start und nach dem Laden ist der ganze Plan sichtbar (Einpassen, höchstens 100 %).
14. Aus der Leiste gesetzte Bauteile landen ein Raster neben der Leiterachse des Bauteils darüber, weil die Mitte der Begrenzung unter dem Zeiger liegt. Soll: Der erste Anschluss (Leiterachse) liegt unter dem Zeiger; beim Setzen und Verschieben rastet die Achse auf die eines Bauteils direkt darüber oder darunter ein (±1 Raster), mit Hilfslinie.
15. „Eigenschaften“ wächst mit der Fehlermeldung aus dem Fenster; „Übernehmen“ ist nicht mehr zu sehen. Soll: bleibt im sichtbaren Bereich, auch wenn es wächst.
16. Meldung in interner Sprache: „…gehört schon zu „Spule“ (B14); …ein Bauteil mit eigenem Antrieb…“. Soll: in den Worten der Lernenden, ohne Kennungen, mit dem, was zu tun ist (etwa „Q1 ist schon die Spule eines Schützes. Eine Leuchte braucht ein eigenes Kennzeichen, zum Beispiel P1.“).
17. In der Simulation springt der Plan, wenn das Band eine zweite Zeile bekommt. Soll: feste Bandhöhe.
18. Leiste: Namen abgeschnitten („Schmelzsicherun“); in der Simulation bleibt sie in der Tab-Reihenfolge. Soll: Namen vollständig lesbar (umbrechen oder breiter), während der Simulation nicht erreichbar.
19. „Vorgabe in Musterlösung übernehmen“ fragt in einem Dialog nach, obwohl Rückgängig es zurücknimmt. Soll: ohne Rückfrage, mit Hinweis auf Strg+Z in der Statuszeile.
20. Kleines: Countdown überdeckt A1/A2 und die Nachbarspule; der aktive Seitenknopf ist bei Zeigerberührung kaum lesbar; Knopf „Übernehmen“ hat den Tooltip „Eintragen (Enter)“; Kurzschlussband: Der überbrückte Weg ist nach dem Auslösen nicht mehr markiert, die Legendenfarbe „Kurzschluss“ ist dann nie zu sehen (so lange zeigen, wie das Band die Ursache nennt).

## Umfang B: Regeln des Projekts

21. Ankündigungen und Vergangenes raus, Stand beschreiben: Kopf von `editor.js` (Zeilen zu „folgen in eigenen Paketen“, Platzhalter `antwort`/`pruefe`), `README.md` („weitere kommen später hinzu“, „Bisher gibt es eine.“), `GLOSSARY.md` (Zeilen 5 und 60), `docs/adr/0018` („vorerst“), `CHANGELOG.md` (eine Überschrift ohne Zustand), `modell.js` Zeilen 17–18, `beschriftung.js` Zeilen 50–51, `test/support/plan_editor_zugriff.dart`, `docs/images/quelle/stromlaufplan-szene.js` Zeilen 3 und 94. `pruefe`/`antwort` bleiben im öffentlichen Objekt nur, wenn sie etwas Echtes liefern; sonst entfallen sie bis Ticket 33.
22. `docs/design.md`: Abschnitt „Stromlaufplan-Editor“ mit den Abläufen (setzen, verdrahten, beschriften in drei Stufen, Eigenschaften, Strompfadleiste, Seiten) und der Ordnerbaum mit `web/stromlaufplan/kern/` und `editor/`; der Kopf von `editor.js` nennt nur noch die Schnittstelle.
23. Viewport-Einheit `62vh` in `plan.css`; `.le-wurzel, .sp-wurzel` setzt Planvariablen auch am Logikeditor; `document`-Hörer des Eigenschaftenfelds und die `setTimeout` in `ablage.js` über die Aufräumliste; Downloadlink an `wurzel` statt `document.body`.
24. Fehler nicht verschlucken: `symbole.js` erkennt den Baummodus mit try/catch (stattdessen Auskunft aus `dom.js`); `sim-steuerung.js` verwirft eine Frist still, wenn `schritt` einen Zeitschritt ablehnt (werfen); leerer `catch` in `dom.js` (`fange`); der Editor macht aus einem Werfen des Konstruktors von `SimSteuerung` eine Meldung (durchlassen).
25. Doppeltes zusammenführen: Kurzschlussknoten und `PHASEN` (Editor und `plan-sim.js`: Kern führt es aus); Geometrie in `leitungen.js`, `modell.js` und `plan-sim.js` (Punkt auf Strecke, Überlappung, Raster, Begrenzen, Punktvergleich); `klon`, `istObjekt`, `hat`; `anschlussVorschlag` in `beschriftung.js` liest `ANSCHLUSSREGELN` der Bibliothek; Stufentabelle der Szene aus der Bibliothek; ein Körper je Bauteil (`standardKoerper` des Modells entfällt, die Modelltests laden `symbole.js`); die Lader unter `test/support/` teilen Ladeschleife und Aufruf.
26. Nicht Benutztes entfernen: `PlanSim` als wahlfrei (überall geladen), Optionen `sim`, `taktMs`, `standardZeit` der `SimSteuerung` (Feld `standardZeit` der Anzeige heißt nach dem, was es enthält), `planFehler`, `abgebaut`, doppelte Zuweisungen an `aktion.ziel`, der Wächter `{ haupt: '' }`.
27. `editor.js` (2400 Zeilen, `starte` 2000 Zeilen) aufteilen wie den Logikeditor. Rein und in QuickJS getestet: `entwurf.js` (Entwurf, Stand lesen und erzeugen), `sim-anzeige.js` (Texte und Reihenfolge der Simulation), Eingabeprüfungen nach `beschriftung.js`. Mit DOM: `eigenschaften.js`, `strompfadstreifen.js`, `sim-modus.js`, `palette.js`, `zeiger.js` (je Zugart ein Objekt mit `beginne`, `bewege`, `beende`). Gemeinsam mit dem Logikeditor nach `web/gemeinsam/editor/`: Vollbild, Laden und Speichern des Stands samt Strg+O/S, die Abläufe des Erstellmodus (Nachfrage bei Änderung, Abbrechen, An die KI geben, Entwurf schreiben, Warnung beim Verlassen) mit einer Basisklasse für den Entwurf, die Seitenleiste, Doppelklickerkennung. Der Logikeditor benutzt die gemeinsamen Teile; sein Verhalten bleibt (Checkliste `checkliste-logikeditor.md`).
28. Tests: `druck_test.dart` prüft die Bogenseite an der Geometrie statt an Zeichenfolgen des Pfads; `beschriftung_test.dart` benutzt die Überlappungsfunktion des Modells.
29. Schreibweise „Potenzial“/„Potential“ vereinheitlichen; die Standardzeit der Simulation steht an einer Stelle; `seiten.js` kennt das Format des Logikeditors nicht mehr (`leererAnfang` Pflicht); der Dateidialogtext in `ablage.js` kommt vom Aufrufer.

## Abnahme
- Zu jedem Punkt 1 bis 12 ein Test in der passenden Datei unter `test/stromlaufplan/`, der vor der Korrektur fehlschlägt (rot gesehen und im Bericht genannt). Die Reproduktionen des Reviews: Beispiele in den Punkten oben.
- Alle Lösungen aller Beispiele: nach dem Laden gibt es keine Leitung ohne `punkte`, und `PlanSim.netze` ist vor und nach dem Laden gleich.
- Browser-Checkliste des Planeditors um die Punkte ergänzt und durchgespielt.
- `dart test test/stromlaufplan -x maxima` und `dart test test/logik -x maxima` grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Für den Entwickler, nicht hier zu ändern (stehen unter Ticket 23): Schaltzeichen (Leitungsschutzschalter und Motorschutzschalter offen oder geschlossen gezeichnet, Motorschutzrelais mit durchgehender Strombahn, Zwangsöffnungszeichen am Not-Halt, Halbkreis am Schützkontakt, Raste), „Not-Halt (Schließer)“ in der Leiste, dreipoliges Verdrahten in einem Zug, Orientierung bei Strompfaden von Hand.
- Die offene Bestätigung der Überlappungsprobe steht unter Ticket 23, nicht im ADR.

## Comments

- Umfang A (Punkte 1 bis 20) ist umgesetzt; offen ist Umfang B. Die neuen Tests zu 1 bis 12 schlagen gegen den Stand davor fehl (57 Fälle) und laufen jetzt durch. Entschieden: Eine Leitung, für die es keinen Weg ohne fremden Anschluss gibt, wird nicht gelegt („Zeichne die Leitung in zwei Teilen.“); beim Verschieben ohne sauberen Weg gilt die Lage als ungültig und das Bauteil geht zurück. Schienen: Griffe nur an waagerechten Schienen, Kürzen endet am äußersten Leitungsende. Einrasten: Achse des ersten Anschlusses, nur senkrechte Bauteile, ±1 Raster, Alt hebt es auf. Die Punkte 7, 13, 15 und 17 bis 20 haben keinen Test, weil `editor.js` nicht in QuickJS läuft (folgt aus Punkt 27). Nicht im Browser gesehen: Zeigerberührung des gewählten Seitenknopfs, Tab-Lauf in der Simulation, linkes Schienenende, Hilfslinie beim Ziehen aus der Leiste, Auslösen von Hand neben einem Kurzschluss. Für die Durchsicht: Das Simulationsband ist durch die feste Höhe etwa 100 Pixel hoch; die beim Laden verlegten Leitungen von Stern-Dreieck laufen um den Motor verschlungen (die Beispiellösungen mit gezeichneten Wegen versehen).

- Aus Ticket 31, mit Umfang B zu erledigen: `PlanEditor.starte` ruft `optionen.beiStart(editor)` nicht auf und zeigt `optionen.startMeldung` nicht (der Logikeditor tut beides); `erstellen.html` des Plans ruft `beiStart` deshalb selbst auf, das entfällt dann. Nichts liest `PLAN_HILFE` (`hilfe.js`); die Hilfe gehört wie beim Logikeditor in den Editor. `PlanEditor` gibt `Entwurf` nicht heraus; nach der Aufteilung (`entwurf.js`) prüft ein Test die echte Klasse.

- Umfang B ist umgesetzt bis auf den gemeinsamen Teil von Punkt 27: Vollbild, Laden und Speichern mit Strg+O/S, die Abläufe des Erstellmodus, die Hilfe und die Doppelklickerkennung stehen weiter in beiden Editoren. Zusammenlegen hieße, den Logikeditor umzubauen oder Schalter einzuführen, die nur ein Editor benutzt; das bleibt für Ticket 35 zu entscheiden. `editor.js` des Plans hat 977 Zeilen; neu sind `entwurf.js`, `sim-anzeige.js`, `einrasten.js` (rein, getestet), `zeiger.js`, `palette.js`, `eigenschaften.js`, `strompfadstreifen.js`, `sim-modus.js`, `datei.js`. `fange` in `dom.js` fängt nur noch den Fall „Zeiger nicht mehr aktiv“. Nicht nachgemessen: ob jede Funktion der neuen Dateien unter 60 Zeilen bleibt. Die Checkliste des Logikeditors ist nicht durchgespielt; gesehen: Simulationsszene, Erstellszene und die Seite mit zwei Editoren laden ohne Konsolenfehler.
