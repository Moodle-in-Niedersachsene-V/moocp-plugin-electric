# Bewertungsnotiz: LOGO! im Plan

Stand: nach Meilenstein 4, vor der Probe im Testkurs (Ticket 44 ist offen; alles zu Moodle ist deshalb ungemessen). Grundlage: Spezifikation 19 und 23 bis 25, Architektur 2.5, 4, 7.0, 7.6 und 10, ADR 0009, 0018, 0019, 0020 und der Code. Geschätzt, nicht gemessen, sind die Fragegröße mit Logikcode, die Breite des Rahmens der Frage (im Code steht `width="100%"`) und die Ticketzahlen.

## 1. Empfehlung

Bauen, aber in Stufen und erst nach einem Prototyp. Der Kern ist vorbereitet: Die Naht `PlanSim.registriereInneres` (`web/stromlaufplan/kern/plan-sim.js`) trägt Einschwingen, Zustand, Schlüssel der Suche und Überlappungsprobe und ist mit einer Attrappe getestet (`test/stromlaufplan/inneres_test.dart`). Das Risiko liegt in der Oberfläche und in der Größe der Frage, nicht in der Simulation.

- **Stufe 0, Prototyp (nicht ausgeliefert):** Entwicklerseite aus `docs/images/quelle/plan-und-logik.html`, siehe Abschnitt 6.
- **Stufe 1, kleinste nützliche Fassung (Spezifikation 23 ohne 24):** LOGO! als Bauteil, verdrahten, Knopf „Programm“ tauscht im selben Rahmen den Plan gegen den Logikeditor, „Fertig“ führt zurück. Gemeinsame Simulation und Bewertung; das Display im Plan zeigt Ein- und Ausgänge.
- **Stufe 2:** Programm während der Simulation schreibgeschützt mit Signalen ansehen, Belegung „I3 – S1 Start“ im Programm.
- **Stufe 3:** geteilte Ansicht mit Trennlinie, zuerst nur im Element (Vollbild), in der STACK-Frage nur, wenn der Prototyp den Platz bestätigt.

## 2. Modell

**Bauteil.** Eine Zeile in der Bibliothek mit `inneres: 'logo'`, Versorgung L1 und N, Eingänge I1 bis I8, Ausgänge als vier Klemmenpaare (Q1 bis Q4, je 1 und 2), Anschlussregel `fest`. `bauteil.inneres` trägt die Schaltung im Format der Logikaufgabe. Eine kleine neue Datei meldet das Verhalten an: `erzeuge` ruft `LogoSim.uebersetze` mit einer festen Aufgabe (acht Eingänge, vier Ausgänge; Fehler wie die Rückführungsregel werden Planfehler), `schritt` ruft `LogoSim.einschwingen` mit den erregten Eingängen, `schluessel` ist der Wertevektor. Schwingt das Programm, meldet es `stabil: false` bei gleichem Schlüssel, und der Plan schwingt.

**Fixpunkt und Uhr.** Nichts Neues nötig: Der Durchlauf ruft `schritt` zusammen mit den Spulen, die Relaisausgänge schalten als AN und AB mit. Ohne Versorgung beginnt das Programm neu (keine Remanenz). Ohne Zeitbausteine hat das Programm keine Ereignisse; die Uhr bleibt allein bei `SimSteuerung`.

**Was die Naht nicht bietet.**
- Zeitereignisse des Innenlebens führt der Kern nicht aus (`ereignisse` und `schritt` kennen nur Relais). Architektur 4 und der Kopf von `sim-steuerung.js` beschreiben es anders; für spätere Zeitbausteine fehlt das.
- Es gibt keine Normalform der inneren Daten für Fingerabdruck und Strukturschlüssel.
- Gegenbeispiele nennen keine Änderung am Innenleben (`aenderungenText` in `plan-pruef.js`).
- Die Versorgung der LOGO! beurteilt die Regel `absicherung` nicht (`istVerbraucher`).
- Die Strompfadregel fasst unter einem rund 200 Pixel breiten Symbol alle Zweige zu einem zusammen; die LOGO! muss wie Schienen ausgenommen werden.
- Im Editor fehlen Zeichnung, Leiste und Eigenschaften für die Rolle `inneres`.

**Suche.** Zustandsraum = Planzustand × Speicher des Programms (RS-Bausteine, Rückführungen über Merker und Ausgänge). Die LOGO! bringt keine Quelle mit; die Grenze von 10 Quellen bleibt unberührt. Der Raum bleibt endlich, jede Anforderung bleibt entscheidbar oder endet wie heute an der Zustandsgrenze. Offen ist die Größe: Laut `docs/design.md` wachsen die Zustände mit den Speichergliedern (10 Quellen, 12 Haltekreise: 31317 Zustände, 87 s in QuickJS, 4,4 s in Node), und die Aufgabenprüfung bricht bei 1000 Zuständen ab (`plan_bewertung.dart`). Jeder Durchlauf wird teurer (Kopie des inneren Zustands, zweimal `schluessel`). Ob eine Wendeschaltung mit Programm darunter bleibt, ist ohne Messung nicht entscheidbar. Mit späteren Zeitbausteinen wäre jeder Baustein eine Zeitquelle und zählte gegen die 10.

**Anforderungen** lesen weiter nur Betriebsmittel der Anlage (ADR 0009). Die LOGO! bekommt eine Art in `betriebsmittel`, aber keine Größe; Ausgänge der LOGO! sind nicht beobachtbar.

**Fingerabdruck, `ans1`, `ans2`.** Das Programm ist Teil des Plans. Die Zeile des Bauteils im Fingerabdruck nimmt `inneres` heute roh auf, also mit der Lage der Bausteine; dasselbe im Strukturschlüssel des Editors. Das widerspricht ADR 0019 („was die Bewertung nicht liest, ändert den Fingerabdruck nicht“). Nötig: eine fünfte Funktion der Naht `pruefform(daten)` (für die LOGO! die Zahlenliste aus `LogoSim.antwortListe`) und Formatversion 3. `ans1` bleibt rund 40 Zeichen. `ans2` wächst um das Programm (Beispielaufgaben der Logik: 3 bis 5 kB für die ganze Aufgabe) auf einen Plan von 8 bis 15 kB; die Grenze des Textfelds in Moodle ist ungemessen.

**Änderung und `vergleiche`.** `PlanPruef.vergleiche` arbeitet unverändert (dieselben Quellen, der Schlüssel enthält das Innere). Mit der Normalform ist ein verschobener Baustein eine Formänderung, ein geändertes Programm eine geänderte Schaltung mit Verhaltensvergleich. Neue Teillösung: Musterlösung mit leerem Programm.

## 3. Editoren

**Platz.** Der Rahmen der STACK-Frage ist 760 Pixel hoch (`plan_stack_bloecke.dart`), die Breite ist die der Fragenspalte. Bei angenommenen 1000 Pixeln nebeneinander: je 500, abzüglich der Leisten (232 im Plan, 176 im Logikeditor) bleiben 268 und 324 Pixel Zeichenfläche. Mit offener Rückmeldespalte (330 und 310) bleibt nichts. Übereinander: je 380 abzüglich Werkzeugleiste und Statuszeile, also rund 300 Pixel; der Logikeditor selbst hält 440 für das Minimum. Die geteilte Ansicht in der Frage geht nur, wenn der Teil ohne Fokus Leiste und Werkzeugleiste verliert. Ob das brauchbar ist, entscheidet nur der Prototyp. Im Element (900 Pixel, Vollbild möglich) ist Platz.

**Was dem Logikeditor fehlt** (`web/logik/editor/editor.js`, `starte` ist eine einzige Funktion von rund 2000 Zeilen):
- Signale von außen: Die Simulation ist Zustand im Abschluss, nur der eigene Knopf startet. Nötig: `zeigeZustand(werte, eingangssignale)` ohne eigenes Schrittwerk, Klicks auf Eingänge wirkungslos.
- Einbettungsoption: ohne Menü „Datei“, Seitenwahl, „Lösung prüfen“, Rückmeldespalte, Simulationsknopf und Vollbild; feste Ein- und Ausgänge I1 bis I8 und Q1 bis Q4; eine neutrale Eingangsart (heute zeichnet jeder Eingang ein Kontaktsymbol, und `taster_oeffner` kehrt das Signal um); Belegung nachträglich setzen.
- Instanzregeln: nach ADR 0020 erfüllt, `plan-und-logik.html` zeigt beide Editoren nebeneinander mit eigenem `beende()`. Offen: Vollbild gehört dem Wirt, nicht einem Teil.

**Querverweis.** `anlage.netzAnschluesse` liefert je Netz die Anschlüsse mit Kennzeichen und Text. Für I3 ist ohne Simulation nur das Netz bekannt, also der letzte Kontakt davor; das genügt für „I3 – S1 Start“. Bei mehreren Betriebsmitteln im Netz alle nennen. Der Logikeditor zeigt „Name Bedeutung“ über dem Kästchen und kürzt ab 16 Zeichen.

## 4. Aufgabenformat, Werkzeuge, Skill, Papier

- **Format:** kein neues Feld am Plan außer `inneres` am Bauteil. In der Aufgabe ein Schalter, ob die LOGO! in der Leiste steht und der Logikcode eingebettet wird. Die Vorgabe kann die verdrahtete LOGO! mit leerem Programm sein (Programmieraufgabe) oder umgekehrt.
- **Dart:** Prüfkern, gemeinsame Quellen und Fragevorlagen laden `logo-sim.js` und die Anmeldung; Netzliste und Aufbauvergleich lernen das Programm; die Positivliste der Lernenden bleibt.
- **Werkzeuge:** Die KI schreibt das Programm als Logikschaltung in `inneres`; die Aufgabenprüfung meldet dessen Fehler mit dem Namen des Bauteils.
- **Skill:** Abschnitt im Format-Dokument, Regel „Schützverriegelung auch in der Verdrahtung“, Hinweis auf die Zustandsgrenze.
- **Papier:** LOGO!-Symbol in der Vorlage; dazu das vorgegebene Programm und die Bausteine aus der Papierfassung des Logikeditors und eine leere Zuordnungsliste I1 bis I8, Q1 bis Q4.

## 5. Fragegröße und Ladezeit

Der Logikeditor ohne die gemeinsamen Teile und ohne `logo-pruef.js` (den die Planfrage nicht braucht) macht je Fassung rund 0,14 MB aus (Schätzung aus den Dateigrößen). Die Frage hat zwei Fassungen (Fragetext und allgemeine Rückmeldung): von 0,98 auf etwa 1,25 bis 1,3 MB. Nur Aufgaben mit LOGO! sollten das tragen. Ob Moodle das annimmt und wie lange es lädt, ist schon für 0,98 MB nicht gemessen.

## 6. Aufwand, Risiken, Prototyp

Meilensteine 1 bis 4 waren 47 Tickets (9, 15, 12, 11).

| Paket | Tickets |
|---|---|
| P0 Prototyp und Messung | 2 |
| P1 Kern: Anmeldung, Bibliothekszeile, Normalform und Fingerabdruck 3, Formregeln, Texte, Teillösung, Aufgabenprüfung | 4 |
| P2 Planeditor: Symbol mit Display, Leiste, Eigenschaften, Programm laden, Simulationsanzeige | 3 |
| P3 Logikeditor: Einbettungsoption, Ansichtstausch im Rahmen | 3 |
| P4 Dart: Lader, Frage, Element, Änderung, Werkzeuge | 4 |
| P5 Papier, Skill, Dokumentation, ADR | 2 |
| P6 Review und Probe im Testkurs | 2 |
| **Stufe 1** | **20 (gut 40 %)** |
| Stufe 2: Signale von außen, Belegung | 3 |
| Stufe 3: Teilung mit Trennlinie, Fokus, eigener Zoom | 4 |

**Risiken, schwerstes zuerst.**
1. Platz im festen Rahmen: Die geteilte Ansicht kann in der Frage unbrauchbar sein.
2. Umbau des Logikeditors in einer Funktion von 2000 Zeilen ohne automatische Oberflächentests; ein Fehler trifft die ausgelieferte Logikaufgabe.
3. Zustandsraum und Rechenzeit, vor allem in QuickJS und an der Grenze von 1000 Zuständen der Aufgabenprüfung.
4. Fragegröße und Ladezeit, ungemessen.
5. Fachregeln, die überraschen: Ein Programm, das Q1 ab- und Q2 im selben Zyklus einschaltet, lässt beide Schütze im selben Durchlauf wechseln; die Überlappungsprobe meldet Kurzschluss, wenn die Verriegelung nur im Programm steht.
6. Namen: Ausgang Q1 der LOGO! und Schütz Q1 heißen gleich.

**Der Prototyp muss zeigen:** (a) Selbsthaltung und Wendeschaltung mit LOGO! über die Naht, Zustände und Zeit in QuickJS und Node nach dem Muster von `messung_suche_test.dart`; (b) beide Editoren in einem Kasten von 760 Pixeln Höhe bei 800, 1000 und 1200 Pixeln Breite, nebeneinander und übereinander, mit ausgeblendeten Leisten; (c) die Größe einer erzeugten Frage mit Logikcode.

## 7. Offene Fragen an den Entwickler

1. Gilt eine Verriegelung nur im Programm als unsicher? Empfehlung: ja, so lassen; es ist die Regel der Praxis und kostet keinen Code.
2. Geteilte Ansicht in der STACK-Frage oder dort nur der Ansichtstausch? Empfehlung: Tausch; Teilung nur im Element, bis der Prototyp anderes zeigt.
3. Kennbuchstabe der LOGO!? Empfehlung: K, A zusätzlich zulassen.
4. Sperrt `fest` an der LOGO! auch das Programm? Empfehlung: nein, nur Lage und Beschriftung; ein gesperrtes vorgegebenes Programm später als eigenes Feld.
5. Verliert die LOGO! ohne Versorgung ihren Zustand? Empfehlung: ja, wie gebaut.
6. Sollen Anforderungen Ausgänge der LOGO! lesen können? Empfehlung: nein.
7. Mehr als eine LOGO! je Plan? Empfehlung: der Kern kann es, der Editor erlaubt in Stufe 1 eine.
8. Logikcode in jeder Planfrage oder nur bei Aufgaben mit LOGO!? Empfehlung: nur dort.
9. Reihenfolge: erst die Probe im Testkurs abschließen? Empfehlung: ja; ohne gemessene 0,98 MB ist jede Aussage zu 1,3 MB wertlos.
