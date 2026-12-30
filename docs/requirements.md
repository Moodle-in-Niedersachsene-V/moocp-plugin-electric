# Anforderungen

Was die Software leisten muss, im aktuellen Stand. Änderungen über die Zeit stehen in der Git-Historie, nicht hier.

## Ziel

moocp um besondere Funktionen für Elektrotechnik und Mechatronik erweitern. Jede Funktion steht für sich. Es gibt zwei:

- **Logikaufgaben** (speicherprogrammierte Steuerung): Lernende bauen in einem Editor im Stil von LOGO!Soft Comfort eine Verknüpfungssteuerung, simulieren sie und bekommen eine Bewertung oder Feedback, das das Verhalten der Schaltung prüft, nicht ihren Aufbau.
- **Stromlaufplanaufgaben** (verbindungsprogrammierte Steuerung): Lernende zeichnen den Stromlaufplan einer Schützsteuerung mit Haupt- und Steuerstromkreis, auf Wunsch mit einer Kleinsteuerung LOGO! 230RCE und ihrem Programm, beschriften ihn normgerecht, simulieren ihn und bekommen eine Bewertung oder Feedback nach seinem Verhalten und nach Formregeln der Norm. In Bedienung und Arbeitsweise entspricht die Funktion der Logikaufgabe, vom Erstellmodus über die Musterlösung bis zu den Einsatzorten und der Papierfassung.

## Nutzer

- **Lehrkräfte** an berufsbildenden Schulen (Elektrotechnik, Mechatronik, Steuerungstechnik), die mit moocp und einem KI-Werkzeug ihre Moodle-Kurse pflegen. Sie kennen LOGO!Soft Comfort und Stromlaufpläne nach DIN EN 81346-2, aber nicht unbedingt diese Funktionen.
- **Lernende**, die die Aufgaben in Moodle bearbeiten. Sie sehen nur Moodle, nie das Plugin.

## Funktionale Anforderungen

### L1 Logikaufgabe entwerfen und bearbeiten

- Die Lehrkraft baut Ausgangsstellung und Musterlösung und legt Ein- und Ausgänge fest, im Erstellmodus des Editors im Browser. Das Plugin öffnet den Editor selbst; die Lehrkraft öffnet keine Datei von Hand und speichert nichts auf der Festplatte.
- Alternativ beschreibt die Lehrkraft die Aufgabe, die KI baut einen Entwurf, und das Plugin zeigt ihn im Editor.
- Der Editor bleibt offen, während die Lehrkraft mit der KI spricht. Die KI kann lesen, was gebaut ist, und auf Wunsch der Lehrkraft etwas einbauen; die Lehrkraft sieht es sofort, kann es mit einem Schritt zurücknehmen, und die KI überschreibt nie, was die Lehrkraft gerade gebaut hat.
- „Fertig“ im Editor gibt den Stand frei, den die KI abholt.
- Eine Logikaufgabe, die schon in Moodle steht, lässt sich auf demselben Weg wieder im Editor öffnen, ändern und neu einspielen. Das Plugin liest sie selbst aus der von moocp gelesenen Datei, ordnet die Änderung ein (nur Form, Schaltung, Ein- und Ausgänge) und prüft sie; die Logikaufgabe geht dabei nicht als JSON durch die KI, solange die Anforderungen unverändert gelten.
- Die KI leitet die Anforderungen mit Punkten ab und legt sie der Lehrkraft in Worten vor. Die fachlichen Entscheidungen trifft die Lehrkraft (Abschnitt „Entscheidungen der Lehrkraft“ im Skill).
- Die Lehrkraft kann je Logikaufgabe die Ausgangsstellung sperren: Lernende können deren Teile nicht verschieben, löschen, negieren oder umbeschriften, aber an freie Anschlüsse anschließen. Die Bewertung hängt nie von der Sperre ab.

### L2 Logikaufgabe prüfen

- Vor dem Einspielen prüft das Plugin die Logikaufgabe: Eine leere Abgabe und die unveränderte Ausgangsstellung bekommen 0 Punkte, die Musterlösung die volle Punktzahl, jede Gegenprobe genau ihr erwartetes Ergebnis, jeder Ausgang hat eine Anlauf-Regel oder ausdrücklich keine.
- Eine Lösung lässt sich bewerten, mit Bericht und kürzestem Gegenbeispiel je verletzter Anforderung.
- Punkte gibt es nur für das Verhalten der abgegebenen Schaltung. Hat eine Lösung genau einen Fehler (eine fehlende oder überzählige Negation, ein falscher Bausteintyp, ein falsch angeschlossener Eingang), nach dessen Behebung sie die volle Punktzahl erreicht, nennt die Rückmeldung die Stelle; die Punkte ändert das nicht. Bietet die Aufgabe Zeitbausteine an, gibt es diese Suche nicht (Z3). Teilpunkte dafür vergibt die Lehrkraft beim Nachbewerten ([ADR 0009](adr/0009-punkte-nur-nach-verhalten.md)).
- Die Prüfung der Logikaufgabe bewertet auch die leere Schaltung (bekommt sie Punkte, ist das eine Meldung) und je Ausgang die Musterlösung ohne diesen Ausgang (Teillösung); die Punkte der Teillösungen nennt sie als Tatsachen, ohne das Erzeugen zu sperren. Daran erkennt die KI Anforderungen, denen eine Voraussetzung fehlt ([ADR 0011](adr/0011-bewertung-ausprobieren-statt-beurteilen.md)).
- Aus einer Logikaufgabe mit Mängeln entsteht keine Frage und kein Element. Ein Element darf ohne Musterlösung oder ohne Anforderungen entstehen (Übung). Geprüft wird dann alles, was ohne das Fehlende prüfbar ist; kein Mangel sind nur das Fehlende selbst, was allein daraus folgt, und eine nicht getroffene Entscheidung zu Ausgangsstellung oder Anzeige. Beim Austausch der Engine gilt für Elemente dieselbe Prüfung.
- Die KI legt der Lehrkraft das Schema als Tabelle in Worten vor, mit dem, was unfertige Lösungen bekommen, und fragt einmal nach der Gewichtung. Auf Wunsch probiert die Lehrkraft die Bewertung im Erstellmodus auf der Seite „Ausprobieren“ an eigenen Lösungen aus; sie sieht dort die Rückmeldung, die Lernende bekämen. Das ist freiwillig, und die Seite gehört nicht zur Aufgabe.
- Auf dem Rechner der Lehrkraft ist dafür weder Node.js noch Maxima nötig.
- Ein anderes Dart-Programm kann aus den Fragenvariablen einer Frage des Plugins und den drei Antwortfeldern einer Abgabe die Tatsachen der Bewertung rechnen (Bericht, Abnahme der Auswertung), ohne das Plugin zu starten ([ADR 0012](adr/0012-bewertung-als-bibliothek.md)).
- Wie in LOGO! läuft jede Rückführung über einen Ausgang oder einen Merker (M1–M7, je einmal): Eine Schaltung mit einer Schleife ohne beides ist ungültig und bekommt keine Punkte, die Meldung nennt die Bausteine. Der Editor lässt eine solche Verbindung gar nicht erst zu und lädt keine solche Schaltung; die Suche nach dem Einzelfehler schlägt keine vor ([ADR 0010](adr/0010-rueckfuehrung-nur-ueber-merker-oder-ausgang.md)).
- Wie in LOGO!Soft Comfort dürfen Lernende Ein- und Ausgänge legen, die die Aufgabe nicht hat (I1–I8, Q1–Q4), und Nummern ändern; das stört die Bewertung nicht: Ein Eingang, den die Aufgabe nicht hat, wird nie betätigt, ein solcher Ausgang zählt bei keiner Anforderung, ein Ausgang der Aufgabe, den die Lösung nicht hat, bleibt 0.

### L3 Einsatzorte

| Einsatzort | Bewertung | Gespeichert |
|---|---|---|
| Frage in der Aktivität Test (STACK) | im Browser der Lernenden (JS-Prüfkern); Maxima prüft nur, dass die Auswertung zur Abgabe gehört | ja, im Versuch |
| Textseite | keine, auf Wunsch Feedback im Browser | nein |
| Textfeld | keine, auf Wunsch Feedback im Browser | nein |
| Beschreibung der Aktivität Aufgabe | keine, auf Wunsch Feedback im Browser | ja, als Abgabe: Lernende geben ihren Stand mit „Abgeben“ aus dem Editor ab und finden ihn beim nächsten Öffnen wieder (L6a); ohne den Abgabebaustein von moocp nur von Hand über Zwischenablage oder Datei |

- Ein Test kann bewertet sein oder nur der Übung dienen, etwa mit unbegrenzten Versuchen, „Jeder Versuch baut auf dem letzten auf“ und „Bester Versuch“.
- Weitere Textfelder (Abschnitt, Buchkapitel, Beschreibungen) sind nicht Teil der ersten Version.

### L4 Alles bleibt am Einsatzort

- Alles, was zu einer Logikaufgabe gehört (Ein- und Ausgänge, Ausgangsstellung, Musterlösung, Anforderungen, Gegenproben, Anzeige-Schalter), steckt dort, wo sie eingesetzt ist: in der STACK-Frage oder im Element der Textseite, des Textfelds oder der Aufgabe. Es gibt keine zweite Ablage, weder lokal noch in Moodle, und keine Verweise zwischen Einsatzorten.
- Aus jedem Einsatzort lässt sich die Logikaufgabe vollständig zurückgewinnen und bearbeiten.
- Jeder Einsatzort trägt eine Papierfassung, die nur im Druck erscheint: die Bausteine, die Ein- und Ausgänge, die Ausgangsstellung und Platz zum Zeichnen von Hand, nie die Lösung. So lässt sich die Aufgabe drucken, wenn die Technik ausfällt (siehe `docs/design.md`, Papierfassung).

### L5 Was Lernende sehen dürfen

- **Test:** Die Musterlösung erreicht den Browser der Lernenden nur, wenn die Lehrkraft sie freigegeben hat (`anzeige.musterloesung`), auch nicht versteckt im Quelltext. Die Anforderungen (Ausdrücke und Punkte, nicht ihre Texte) stehen immer im Quelltext, weil der Editor in der Frage selbst bewertet ([ADR 0008](adr/0008-bewertung-im-browser.md)); ihre Texte erscheinen nur mit `anzeige.feedback`. Die Musterlösung im allgemeinen Feedback zeigt Moodle nach den Überprüfungsoptionen des Tests.
- **Element:** Ein Element ist für Lernende lesbar, auch Teile ohne Knopf. Musterlösung und Anforderungen dürfen darin stehen. Die Lehrkraft wird darauf hingewiesen (L7).

### L6 Anzeige-Schalter

Je Logikaufgabe entscheidet die Lehrkraft einzeln, ohne Vorgabewert: Feedback („Lösung prüfen“), Musterlösung während der Bearbeitung, Export (Speichern und Öffnen; den Dateinamen legt die Person beim Speichern selbst fest, ohne Vorschlag beim ersten Mal; als Datei, im Test als HTML-Seite, im Element als JSON; im Element trägt der Rahmen dann `allow-downloads`, ohne Export bleibt dort nur die Zwischenablage), **Zwischenablage** (Stand als Text kopieren und laden; unabhängig vom Export) und freiwillig **Vollbild** (nur im Element, Rahmen mit `allowfullscreen`; im Test nicht möglich). Ein Rahmen mit mehr Rechten schreibt moocp nur mit Codeausnahme und der Zustimmung der Lehrkraft.

### L6a Abgeben aus dem Editor

Gilt für Logikaufgabe und Stromlaufplanaufgabe in der Beschreibung einer Aktivität Aufgabe ([ADR 0026](adr/0026-abgabe-ueber-den-abgabebaustein.md)):

- „Abgeben“ übergibt den Stand an die Abgabe in Moodle; gespeichert und endgültig abgegeben wird mit den Knöpfen von Moodle. Der Knopf erscheint nur, wenn die Person gerade abgeben kann.
- Beim nächsten Öffnen steht der gespeicherte Stand im Editor. Er ersetzt nie eine Arbeit, die schon begonnen ist.
- Unterscheidet sich der Stand vom zuletzt übergebenen, sagt der Editor, dass „Abgeben“ noch einmal zu drücken ist. Beim Verlassen der Seite mit Änderungen, die nicht abgegeben sind, fragt der Browser nach. Ist ein Stand zu groß (über 64 KiB) oder lässt er sich nicht laden, sagt der Editor es in der Sprache der Lernenden.
- Lehrkräfte können den Text einer Abgabe im Editor öffnen; ein beschädigter wird nicht geladen.
- Der Weg von Hand über die Zwischenablage bleibt möglich. An allen anderen Einsatzorten ändert sich nichts.

### L7 Beratung

- Kommt im Gespräch Steuerungstechnik vor (SPS, LOGO!, Verknüpfungssteuerung, Selbsthaltung, Schütz, Not-Aus, Lernfeld …), bietet die KI Logikaufgaben von sich aus an, mit einem kurzen didaktischen Vorschlag. Die Lehrkraft muss die Funktion nicht kennen.
- Die KI berät zum Einsatzort: Ein Test speichert und kann bewerten; in einer Aktivität Aufgabe geben Lernende ihren Stand aus dem Editor ab, und die Lehrkraft beurteilt ihn selbst; Textseite und Textfeld speichern nichts. Bei einer Aktivität Aufgabe fragt sie nach dem pädagogischen Zweck (üben und beliebig oft weiterarbeiten, eine verbindliche Arbeit, oder nur zeigen), nicht nach Einstellungen, und leitet die Einstellungen daraus ab. Für eine Klassenarbeit nur der Test, weil ein Element die Musterlösung für geschickte Lernende lesbar enthält. Herunterladen und Vollbild im Element rät sie nur, wenn die Lehrkraft es will, und nennt den Preis: die rote Codewarnung von moocp beim Schreiben eines neuen Rahmens und bei jeder Änderung der Elementdatei.

- **Planungsgespräch:** Ist bei einer neuen Aufgabe nicht alles entschieden, was sich einstellen lässt, beginnt die KI von selbst ein Gespräch: ein Thema je Nachricht, mit Möglichkeiten, Folgen für Schüler und Lehrkraft und einer Empfehlung. Vorher baut sie nichts. Was schon gesagt ist, fragt sie nicht; „mach du“ überlässt ihr ein Thema oder den Rest; am Ende steht eine Zusammenfassung, der die Lehrkraft zustimmt. Es hängt von keinem fremden Skill ab ([ADR 0028](adr/0028-planungsgespraech-vor-dem-bauen.md)).

### L8 Weitere Funktionen

Das Plugin ist so aufgebaut, dass Funktionen nebeneinander entstehen, ohne einander zu berühren. Gemeinsames (MCP-Server, Verbindung zu moocp, JavaScript-Maschine, lokaler Webserver, gemeinsame Teile von Kernen und Editoren) gehört keiner Funktion. Ergebnisse und Bedienung der Logikaufgabe bleiben unverändert, wenn eine andere Funktion Teile mit ihr teilt.

### S1 Stromlaufplanaufgabe entwerfen und bearbeiten

- Wie L1: Die Lehrkraft baut im Erstellmodus des Stromlaufplan-Editors die Vorgabe (womit Lernende beginnen) und die Musterlösung, die KI liest und ändert den offenen Editor mit, „Fertig“ gibt den Stand frei, und eine Stromlaufplanaufgabe, die schon in Moodle steht, lässt sich aus der gelesenen Datei wieder öffnen, ändern (eingeordnet als nur Form, Schaltung oder Betriebsmittel) und neu einspielen.
- Die Aufgabe nennt jedes Betriebsmittel, von dem ihre Anforderungen sprechen, mit Kennzeichen und Art; Lernende und Bewertung leiten sie nie aus der Musterlösung ab.
- Je Aufgabe legt die Lehrkraft fest, wie Lernende beschriften: Kennzeichen „automatisch“, „Auswahlliste“ (mit richtigen und falschen Einträgen) oder „Freitext“, Anschlussbezeichnungen „automatisch“ oder „Freitext“, Strompfadnummern „automatisch“ oder „von Hand“; ohne Angabe Freitext und automatisch.
- Die Musterlösung ist normgerecht: Der Erstellmodus zeigt ihre Formverstöße laufend, und die Prüfung der Aufgabe weist eine Musterlösung mit Formverstoß ab.
- Die Lehrkraft kann die Vorgabe sperren: Lernende können deren Bauteile und Leitungen nicht verschieben, drehen, löschen oder umbeschriften, aber neue Leitungen daran anschließen. Die Bewertung hängt nie von der Sperre ab.

### S2 Stromlaufplan zeichnen und simulieren

- Haupt- und Steuerstromkreis liegen auf einem Blatt und dürfen sich die Schienen teilen. Schienen (L1, L2, L3, N, PE) sind Bauteile wie alle anderen.
- Bauteile: Schienen; Schmelzsicherung und Leitungsschutzschalter (ein- und dreipolig), Motorschutzschalter, Motorschutzrelais; Schließer, Öffner, dreipoliger Hauptkontakt, anzug- und abfallverzögerte Schließer und Öffner; Taster und Schalter als Schließer und Öffner; Not-Halt nur als Öffner (Drahtbruchsicherheit; ein vorhandener Plan mit Not-Halt-Schließer wird weiter geöffnet, simuliert und bewertet); Grenztaster und Näherungsschalter als Schließer und Öffner; Schützspule, anzug- und abfallverzögerte Spule; Leuchte, Drehstrommotor mit drei und mit sechs Klemmen; die Kleinsteuerung LOGO! 230RCE (höchstens eine je Plan); freier Text.
- Leitungen zieht man von Anschluss, Schiene oder Leitung zu Anschluss, Schiene oder Leitung; der Editor führt sie rechtwinklig und setzt den Verbindungspunkt selbst. Jedes gerade Stück einer Leitung lässt sich quer verschieben (ziehen oder Pfeiltasten), ohne dass sich ändert, was verbunden ist. Gespeichert und bewertet wird, was gezeichnet ist ([ADR 0014](adr/0014-leitungen-sind-geometrie.md)).
- Alle Symbole mit demselben Betriebsmittelkennzeichen schalten gemeinsam ([ADR 0017](adr/0017-ein-kennzeichen-ein-betriebsmittel.md)). Jedes Bauteil trägt Kennzeichen, freien Text und Anschlussbezeichnungen, jede Beschriftung lässt sich verschieben.
- Die LOGO! hat Versorgung, acht Eingänge und vier Relaisausgänge. Ihr Programm bearbeiten Lehrkraft und Lernende im Editor der Logikaufgabe, der an die Stelle des Plans tritt; jede Änderung steht sofort im Plan. Ohne Versorgung sind alle Ausgänge 0 und das Programm vergisst seinen Zustand ([ADR 0024](adr/0024-logo-als-bauteil-im-stromlaufplan.md)).
- Zur LOGO! gehört eine Zuordnungsliste: je Ein- und Ausgang das Betriebsmittel, bei Eingängen sein Schaltverhalten, und ein Kommentar. Die Lehrkraft kann sie leer lassen, vorbelegen oder mit gesperrter Vorgabe vorgeben; ihre Namen stehen auch im Programm an den Ein- und Ausgängen.
- Die Simulation zeigt von Beginn an das laufende Programm mit den Signalen des Plans, während der Plan bedienbar bleibt; wer es schließt, bekommt es in dieser Sitzung nicht wieder aufgedrängt. Fehlt der LOGO! die Versorgung, sagt die Simulation das.
- Die Simulation zeigt, welche Leitungen welchen Leiter führen, welche Schütze angezogen sind, welche Leuchten leuchten, wie der Motor läuft (Drehrichtung, Stern, Dreieck), welches Schutzorgan ausgelöst hat und wo ein Kurzschluss ist, und nennt den Grund, wenn ein angeschlossener Verbraucher keine Spannung hat oder ein Motor trotz Spannung nicht läuft; jeder gefährliche Fall (Strom durch den stehenden Motor) ist deutlich hervorgehoben, und auch die Rückmeldung der Prüfung nennt den Grund. Taster gelten, solange sie gehalten werden; Schalter und Schutzorgane schalten mit einem Klick. Zeitrelais laufen in Echtzeit ab, auf derselben Zeitbasis wie die Zeitbausteine eines Programms (Z2; [ADR 0015](adr/0015-elektrische-simulation-ohne-stroeme.md), [ADR 0030](adr/0030-eine-zeitbasis.md)).

### S3 Stromlaufplanaufgabe prüfen und bewerten

- Punkte gibt es für das Verhalten des Plans in allen erreichbaren Zuständen (Anforderungen wie bei der Logikaufgabe, gegliedert nach Funktion und Sicherheit) und für die Form nach acht allgemeinen Formregeln (Absicherung, Motorschutz, Kennzeichen, Anschlussbezeichnungen, Strompfadnummern, Zeitrelais, geforderte Geräte, Zuordnungsliste), ein Punkt Abzug je Verstoß. Keine Regel vergleicht mit der Musterlösung oder kennt eine Ausnahme für eine Aufgabe ([ADR 0013](adr/0013-formregeln-mit-eigenen-punkten.md)). Die Bewertung darf strenger sein als die Lehrkraft, nie großzügiger; Teilpunkte nach Augenmaß vergibt die Lehrkraft beim Nachbewerten.
- Plan und Programm der LOGO! werden zusammen bewertet. Anforderungen sprechen von den Betriebsmitteln, nicht von den Ausgängen der LOGO!; eine Verriegelung nur im Programm gilt als unsicher. Die Zuordnungsliste wird nur gegen Verdrahtung und Programm desselben Plans geprüft, nie gegen die Musterlösung; der Kommentar wird nie gelesen ([ADR 0025](adr/0025-zuordnungsliste-erklaert-die-eigene-loesung.md)). Die Rückmeldung nennt, was an den Klemmen der LOGO! geschieht und wo Programm und Verdrahtung nicht zusammenpassen.
- Ob jeder Stromkreis gegen Kurzschluss und jeder Motor gegen Überlast geschützt ist, lässt sich unabhängig von Gerät und Kennzeichen bewerten, auch wenn der Aufgabentext keinen Schutz erwähnt.
- Fordert die Aufgabe ein bestimmtes Schutzorgan, gilt ein anderes mit gemeinsamer Schutzfunktion (gegen Kurzschluss oder gegen Überlast) als vorhanden und wird nach seinem Verhalten beurteilt. Was es wert ist, entscheidet die Lehrkraft: gleich richtig oder mit Abzug; eine Aufgabe ohne diese Entscheidung weist die Prüfung ab ([ADR 0017](adr/0017-ein-kennzeichen-ein-betriebsmittel.md)).
- Der Ablauf einer Zeit ist in `immer` und `erreichbar` ein Ereignis wie ein Tastendruck; die Sekunden prüfen die Formregel Zeitrelais, wenn die Aufgabe einen Sollwert nennt, und Anforderungen `zeitablauf` (Z3).
- Ein Plan mit mehr als 10 Betätigungen, Schutzorganen der Aufgabe und Zeitrelais zusammen bekommt 0 Punkte mit einem Satz, was zu entfernen ist.
- Vor dem Einspielen prüft das Plugin die Aufgabe: Der leere Plan, die unveränderte Vorgabe und die Musterlösung ohne Leitungen bekommen 0 Punkte, die Musterlösung die volle Punktzahl, jede Gegenprobe mit Soll-Punkten genau diese; jede Leuchte und jeder Motor hat eine Anlauf-Regel oder ausdrücklich keine. Als Tatsachen nennt sie die Punkte der Teillösungen (die Musterlösung ohne je ein Schütz, Zeitrelais, eine Leuchte oder einen Motor, dazu je LOGO! die Musterlösung mit leerem Programm) und ob eine Anforderung der Kategorie Sicherheit fehlt.
- Eine Lösung lässt sich bewerten, mit kürzestem Gegenbeispiel je verletzter Verhaltensanforderung und den Verstößen am Bauteil je Formregel. Eine Suche nach dem Einzelfehler gibt es nicht.

### S4 Einsatzorte, Ablage und Anzeige der Stromlaufplanaufgabe

- Einsatzorte, Ablage am Einsatzort, Papierfassung, was Lernende sehen dürfen, und Anzeige-Schalter wie in L3 bis L6. Die Papierfassung zeigt einen Bogen mit allen Bauteilen, die Betriebsmittel der Aufgabe, die Vorgabe und Platz zum Zeichnen von Hand, mit LOGO! auch die Zuordnungsliste zum Ausfüllen, die Bausteine, ein vorgegebenes Programm und Platz für das Programm. Frage und Element tragen den Code der LOGO! nur, wenn die Aufgabe eine enthält.
- Anders als bei der Logikaufgabe (L2) braucht auch ein Element eine Musterlösung; ohne sie weist die Prüfung die Aufgabe ab.
- In der STACK-Frage steht die Antwort als Fingerabdruck des Plans (`ans1`), damit jeder Testfall in die Grenzen von STACK passt; Maxima prüft nur, dass die Auswertung zur Abgabe gehört ([ADR 0019](adr/0019-ans1-ist-ein-fingerabdruck.md)).

### S5 Beratung zur Stromlaufplanaufgabe

- Kommen im Gespräch Stromlaufplan, Schützsteuerung, verbindungsprogrammierte Steuerung, Selbsthaltung, Wendeschütz- oder Stern-Dreieck-Schaltung vor, bietet die KI Stromlaufplanaufgaben an.
- Das Planungsgespräch (L7) gilt ebenso.
- Welche Kategorien zählen (Funktion, Sicherheit, Absicherung, Motorschutz, Kennzeichen, Anschlüsse, Strompfade, bei Aufgaben mit LOGO! die Zuordnungsliste), fragt die KI ab, jede mit einer kurzen Erklärung; Sicherheit ist vorausgewählt. Ebenso die Stufen der Beschriftung.
- Bei Aufgaben mit Verbrauchern oder Motoren spricht die KI den Schutz an: ob der Text ihn erwähnt oder das Drandenken zur Aufgabe gehört, ob sein Vorhandensein bewertet wird und was ein anderes Schutzorgan als das geforderte gilt. Die Entscheidung trifft die Lehrkraft.

### Z1 LOGO!-Zeitbausteine

- Eine Aufgabe beider Arten kann Zeitbausteine anbieten (Häkchen „Zeitfunktionen“, Feld `zeitbausteine`): Ein-/Ausschaltverzögerung, Wochenschaltuhr, Jahresschaltuhr, Komfortschalter, asynchroner Impulsgeber, Zufallsgenerator und Treppenlichtschalter, mit dem Verhalten und den Parametern des Originals, soweit Handbuch und Hilfe es belegen ([ADR 0029](adr/0029-zeitbausteine-und-zeitablauf.md)). Ohne das Feld sind sie unbekannt; Aufgaben ohne Zeit ändern sich nicht.
- Lehrkraft und Lernende bauen sie im Logikeditor und im Programm der LOGO! und stellen ihre Parameter ein; ein Fehler steht am Feld.
- Die Hilfe erklärt Lernenden, die nicht gut lesen, jeden Baustein in kurzen Sätzen: mit beschriftetem Bild, bei Zeitbausteinen mit jeder Einstellung und Beispielen für den Zeitablauf (außer bei den Schaltuhren).
- Nicht nachgebildet sind Remanenz und Parameterschutz. Am Original geprüft sind nur einzelne Grenzfälle, nicht das ganze Verhalten.

### Z2 Zeit in der Simulation

- Alle Zeiten der Simulation (Zeitrelais, Zeitbausteine) laufen auf einer Zeitbasis in Echtzeit, mit angezeigter Restzeit ([ADR 0030](adr/0030-eine-zeitbasis.md)).
- In Aufgaben mit Zeitfunktionen zeigt die Simulation eine Uhr mit Datum, Wochentag und Uhrzeit, die man stellen kann (im Stromlaufplan nur, wenn der Plan eine LOGO! hat); das Stellen verändert laufende Zeiten nicht.
- Der Ablauf eines `zeitablauf`-Gegenbeispiels lässt sich im Logikeditor mit seinen Zeiten nachspielen; im Stromlaufplan steht er als Text.

### Z3 Bewertung von Zeit

- `immer` prüft jede Reihenfolge der Abläufe und jede Stellung der Schaltuhren ohne Sekunden; `erreichbar` gibt es in Aufgaben mit Zeitbausteinen nicht.
- `zeitablauf` beschreibt einen Ablauf mit Zeitpunkten (Betätigungen, Uhr stellen) und Zeitfenster, in denen ein Ausdruck gelten muss, und rechnet ihn exakt nach, auch im Stromlaufplan mit Zeitrelais allein; ein Zufallsgenerator zählt nur, was sicher gilt (im Plan gar nicht).
- Die Prüfung der Aufgabe meldet Zeitparameter und Relaiszeiten der Musterlösung, deren Änderung keine Anforderung `zeitablauf` mit Punkten bemerkt.
- Eine Suche nach dem Einzelfehler gibt es mit Zeitbausteinen nicht.

### P1 Ausprobieren ohne Moodle

Gilt für beide Aufgabenarten ([ADR 0033](adr/0033-ausprobieren-ohne-moodle.md)).

- Die Lehrkraft arbeitet im Editor in der Ansicht der Lernenden, ohne dass etwas in Moodle steht: bauen oder zeichnen, simulieren, „Lösung prüfen“ mit Punkten und Rückmeldung. Der Aufgabentext steht wie in Moodle darüber.
- Sie wählt eine mitgelieferte Beispielaufgabe mit Anforderungen und Punkten oder bekommt von der KI eine Aufgabe geöffnet, auch aus der Datei einer Frage oder eines Elements. Sie beginnt mit der Vorgabe oder der Musterlösung. „Lösung prüfen“ gilt, wie die Aufgabe es festlegt, und lässt sich zum Ausprobieren einschalten.
- Sie öffnet dort eine gespeicherte oder kopierte Lösung oder den Text einer Abgabe, auch ohne die Aufgabe; dann gibt es keine Bewertung, und die Seite sagt das. Beschädigtes wird mit dem Grund abgelehnt, und was offen war, bleibt.
- Auf ihren Wunsch liest die KI, was offen ist, und bespricht es mit ihr.
- Die Seite sagt immer, dass Moodle und STACK hier nicht laufen und dass sie die Vorschau in Moodle nicht ersetzt. Sie ist nie ein nötiger Schritt. Lernende bekommen sie nie.

### A1 Vorhandene Aufgaben auf den neuen Stand bringen

Jede Aufgabe in Moodle enthält die Engine, mit der sie erzeugt wurde (Editor, Simulation, Prüfkern, Papierfassung), und trägt deren Nummer. Gilt für beide Aufgabenarten zugleich ([ADR 0031](adr/0031-engine-nummer-und-austausch.md)).

- **Prüfen und Aktualisieren:** Die Lehrkraft lässt einen ganzen Kurs, eine Aktivität (Textseite, Textfeld, Aufgabe, Test) oder eine Fragensammlung (auch eine einzelne Frage) prüfen oder aktualisieren. Prüfen schreibt nichts nach Moodle. Aktualisiert wird nur auf ihren Auftrag, dann ohne weitere Rückfrage; es gelten die Freigaben von moocp. Von sich aus darf die KI es anbieten, etwa wenn sie beim Lesen eine ältere Engine sieht, und wartet dann auf ein Ja.
- **Was gleich bleibt:** Nur die Engine wird ersetzt. Anforderungen, Punkte, Musterlösung, Anzeige-Schalter, der Text in Moodle und Einstellungen der Lehrkraft bleiben. Vorher rechnet das Plugin die Aufgabe mit der neuen Engine nach; ändern sich Punkte, ist die Stelle nicht sicher erkannt oder nennen der Code einer Frage und ihre Fragenvariablen nachweislich verschiedene Aufgaben, schreibt es nicht.
- **Beschädigte Fragen:** Eine Testfrage soll das Öffnen und Speichern im Frageformular von Moodle überstehen. Ist der Code einer Frage dabei beschädigt worden, meldet das Plugin es und ersetzt ihn beim Aktualisieren, wenn die Aufgabe noch lesbar ist; der Text der Lehrkraft um ihn bleibt ([ADR 0032](adr/0032-code-der-frage-verpackt.md)).
- **Bericht:** Je Aufgabe nennt er eine Gruppe mit Grund: aktualisiert bzw. lässt sich aktualisieren, schon aktuell, braucht die KI (Inhalt nur nach Absprache ändern), wartet wegen Abgaben, nicht möglich; dazu, was neu ist, und was nicht geprüft werden konnte.
- **Alte Versuche:** Ist an der nächsten Version einer Frage nichts geändert, was zur Bewertung oder ihrer Rückmeldung gehört, nimmt sie die gespeicherten Auswertungen der bisherigen Version an. Sonst nimmt sie keine an, und die Lehrkraft erfährt vor dem Einspielen den Grund, die Folge beim Neubewerten und was zu tun ist. Ein alter Versuch bekommt nie mehr Punkte, als er hatte.
- **Abgaben:** Ein Element, das abgibt und dessen vorhandene Abgaben sich mit der neuen Engine eventuell nicht mehr öffnen, wird nicht von selbst getauscht. Die Lehrkraft wird gewarnt und kann den Austausch für diese Aktivität einzeln anordnen. Eine neue Engine öffnet die Lösungen älterer, solange der Entwickler nichts anderes entscheidet.
- **Kein Eingriff außerhalb:** Geändert wird nur, was im Umfang liegt und eine Aufgabe dieses Plugins ist. STACK-Fragen in Tests, die in keiner gelesenen Sammlung des Kurses liegen (fremder Kurs oder feste ältere Version), nennt der Bericht und ändert sie nie. Ungespeicherte Arbeit im Arbeitsordner wird nicht überschrieben.
- **Keine Daten von Lernenden:** Auch dabei liest das Plugin keine Abgaben, Versuche oder Teilnehmenden ([ADR 0006](adr/0006-kein-eigener-moodle-zugang.md)).

## Nicht-funktionale Anforderungen

- **Plattform:** Windows; Linux und macOS, soweit Dart und moocp es ohne Mehraufwand tragen.
- **Keine Laufzeit-Voraussetzungen** beim Lehrer außer moocp und einem Browser: kein Node.js, kein Maxima.
- **Wartbarkeit:** Dart mit wenigen, stabilen Paketen. Fremder C-Code (QuickJS) liegt als Quelltext im Repository und wird nur bewusst von Hand aktualisiert.
- **Datenschutz:** Das Plugin liest aus Moodle keine personenbezogenen Daten, keine Abgaben, keine Versuche. Öffnet die Lehrkraft beim Ausprobieren (P1) selbst eine Lösung, bleibt sie auf ihrem Rechner, bis die KI sie auf ihren Wunsch liest; einen Dateinamen bekommt das Plugin nicht. Die Seite bittet, nichts mit Namen zu öffnen; prüfen kann sie das nicht.
- **Lernende:** Editor und Elemente laden nichts nach (kein CDN, keine fremde Adresse) und laufen in den abgeschotteten Rahmen von moocp und STACK.
- **Sprache:** Deutsch.
