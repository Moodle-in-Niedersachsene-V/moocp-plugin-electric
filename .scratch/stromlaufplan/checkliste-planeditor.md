# Browser-Checkliste: Stromlaufplan-Editor (Gerüst)

Für das Gerüst des Planeditors (`web/stromlaufplan/editor/editor.js`, Ticket 20). Beschriften, Simulation, Prüfen, Drucken und die Formulare der Lehrkraft folgen in eigenen Paketen und gehören nicht hierher.

## Öffnen

Statischen Server am Wurzelordner des Projekts starten (Port 8123), dann:

- Entwicklerseite: `http://localhost:8123/docs/images/quelle/stromlaufplan-szene.html?aufgabe=selbsthaltung&loesung=muster&modus=loesen`. Die Leiste oben listet die Beispiele (`selbsthaltung`, `wendeschuetz`, `stern-dreieck`) und ihre Lösungen als Links; `modus=erstellen` öffnet den Erstellmodus, `&lesen=1` den Lesemodus.
- Zwei Editoren: `http://localhost:8123/docs/images/quelle/plan-und-logik.html` (links Plan, rechts Logik).

## Schritte

1. Bauteil setzen per Ziehen. Ein Bauteil aus der Leiste auf die Fläche ziehen. Erwartet: außerhalb der Fläche folgt ein Geist dem Zeiger; über der Fläche verschwindet er und das Symbol steht blass, in Größe des Plans, mit seiner Achse (dem ersten Anschluss) unter dem Zeiger auf dem Raster und springt von Rasterstelle zu Rasterstelle (eine Schiene gleich am linken Ende der vorhandenen). Beim Loslassen liegt das Bauteil genau dort und ist gewählt. Esc während des Ziehens setzt nichts.
2. Bauteil setzen per Klick. Ein Bauteil in der Leiste anklicken, dann in die Fläche klicken. Erwartet: Eintrag in der Leiste hervorgehoben, Statuszeile nennt den nächsten Schritt, über der Fläche steht die blasse Vorschau wie beim Ziehen (verlässt der Zeiger die Fläche, verschwindet sie), ein Klick setzt das Bauteil dorthin, Esc bricht ab.
3. Schienen. L1, L2, L3, N, PE aus der Versorgungsgruppe setzen. Erwartet: Schiene mit Leiterbeschriftung, jede neue beginnt links wie die vorhandenen. Eine Schiene oder ihren linken Griff nahe an das linke Ende einer anderen ziehen rastet ein, weiter weg oder mit Alt bleibt sie frei.
4. Verschieben. Ein Bauteil am Körper ziehen, auch mehrere gewählte. Erwartet: Leitungen gehen mit; beim Loslassen schneidet ein Bauteil auf einer Leitung diese auf; ein Rückgängig-Schritt.
5. Pfeiltasten. Auswahl mit den Pfeiltasten um ein Raster schieben.
6. Drehen. R, Knopf „Drehen“ und Kontextmenü. Erwartet: 90° im Uhrzeigersinn, Leitungen folgen; Schienen und Text drehen nicht.
7. Löschen. Entf und Knopf. Erwartet: Bauteil und seine Leitungen weg; Strg+Z holt sie zurück.
8. Leitung ziehen, Anschluss zu Anschluss. Erwartet: Vorschau mit gestrichelter Route, mögliche Anschlüsse als Ringe, Ziel hervorgehoben, Leitungsende genau auf dem Anschluss.
9. Leitung zur Schiene. Erwartet: Ende rastet auf der Schiene ein.
10. Leitung auf eine Leitung. Erwartet: Verbindungspunkt (Punkt) erscheint dort, wo drei Richtungen zusammentreffen.
11. Leitung von einer Schiene oder Leitung aus. Ungewählte Schiene oder Leitung ziehen beginnt eine Leitung; ins Leere loslassen legt nichts an und meldet es in der Statuszeile.
12. Abschnitt einer Leitung. Gewählte Leitung mit innerem Abschnitt anklicken und den Abschnitt seitwärts ziehen. Erwartet: nur quer verschieben, Strg+Z stellt zurück.
13. Auswählen. Klick, Umschalt+Klick, Rahmen, Strg+A. Erwartet: gewählte Teile blau, Rahmen sichtbar.
14. Zoom. „+“, „−“, Stufe, Strg+Mausrad, Einpassen. Erwartet: 40 % bis 300 %, Linien scharf und Leitungsenden auf den Anschlüssen in jeder Stufe.
15. Rückgängig und Wiederholen. Strg+Z, Strg+Y, Umschalt+Strg+Z und die Knöpfe.
16. Kontextmenü. Rechtsklick auf Bauteil. Erwartet: Drehen und Löschen; Esc schließt.
17. Datei (Lösungsmodus). Menü Datei: Öffnen …, Speichern, Zwischenablage. Speichern, dann Öffnen mit der Datei und mit einer `loesungen/*.json`. Erwartet: derselbe Stand; eine kaputte Datei zeigt eine Meldung in der Statuszeile.
18. Meldung der Regeln. Etwas tun, was das Modell ablehnt (etwa eine Leitung von einem Anschluss auf denselben). Erwartet: ein Satz in der Statuszeile in Fehlerfarbe, kein Fenster.
19. Musterlösung (Lösungsmodus mit `anzeige.musterloesung`). Knopf „Musterlösung“. Erwartet: grünes Band, grüner Rahmen, Rücksetzknopf bei Änderung.
20. Erstellmodus. Seiten Vorgabe, Musterlösung, Ausprobieren: eigene Pläne, Verlauf und Zoom, farbiges Band je Seite; „Vorgabe in Musterlösung übernehmen“; Datei: Neu, Öffnen, Speichern.
21. Lesemodus (`&lesen=1`). Erwartet: Band „Abgegeben“, nichts lässt sich ändern, Ziehen verschiebt die Ansicht.
22. Beschriftung zeichnen. Kennzeichen links vom Symbol (fett), freier Text kleiner und grau darüber links neben dem oberen Anschluss, Anschlussbezeichnungen innen neben den Anschlüssen. Die drei Beispiele mit `muster` bei 100 % lesbar, nichts überdeckt sich.
23. Zwei Editoren. Auf `plan-und-logik.html` beide bedienen und mit `beende()` abbauen. Erwartet: unabhängig, kein Hörer bleibt übrig (Zähler unten).
24. Konsole. Erwartet: keine Meldung in allen Schritten.
25. Beschriftung ziehen. Kennzeichen, freien Text, Anschlussbezeichnung am Beschriftungstext ziehen. Erwartet: Zeiger „Verschieben“, der Text folgt, ein Rückgängig-Schritt je Zug, ein Zug zurück zum Anfang bucht nichts; die Texte folgen dem Bauteil beim Verschieben und Drehen und bleiben aufrecht.
26. Eigenschaften öffnen. Doppelklick auf Bauteil oder Beschriftung, Enter bei gewähltem Bauteil, Kontextmenü „Eigenschaften …“, Knopf. Erwartet: kleines Feld neben dem Bauteil, erstes Feld hat den Fokus; nur Tastatur: Tab wandert in Folge, Enter übernimmt, Esc schließt ohne Änderung, Klick daneben übernimmt.
27. Zweites Hauptsymbol unter einem Kennzeichen. Im Feld das Kennzeichen eines anderen Schützes eintragen. Erwartet: Satz neben dem Feld während des Tippens, „Übernehmen“ gesperrt.
28. Stufe Kennzeichen. `kennzeichen=freitext|auswahlliste|automatisch`. Erwartet: Freitext ein Eingabefeld mit den Kennzeichen des Plans als Vorschlägen (jeder andere Text bleibt möglich); Auswahlliste Buchstabe plus Zahl; automatisch nur „Gehört zu“ bei Kontakten (vorbelegt mit dem zuletzt gesetzten Hauptsymbol), beim Setzen eines Hauptsymbols gleich das nächste freie Kennzeichen.
29. Stufe Anschlüsse. `anschluesse=freitext|automatisch`. Erwartet: bei Freitext ein kleines Bild des Symbols mit je einem Eingabefeld neben jedem Anschluss, wo die Bezeichnung im Plan steht (auch drei- und sechspolig ohne Überlappung), Tab folgt den Polen; automatisch zeigt die vergebenen Nummern (Spule A1/A2, Hauptkontakt 1-2/3-4/5-6, Ordnungsziffer je Betriebsmittel frei). Nirgends eine Auswahlliste für Anschlüsse.
30. Strompfade. `strompfade=automatisch|von_hand`. Erwartet: automatisch Nummern 1 bis n, je mittig gerade über der Stelle, an der der Strompfad oben beginnt (Schiene oder Abknicken, Hauptstromkreis über dem mittleren Leiter und L1), ohne auf einer Linie oder aufeinander zu liegen; von Hand an jeder dieser Stellen ein Feld, leer gelb gestrichelt ohne Text; Tab von links nach rechts, Enter oder Tab trägt ein, Esc verwirft, leer löscht, je ein Rückgängig-Schritt; im Lesemodus, in der Simulation und im Druck nur Text. Eine Nummer, deren Strompfad verschoben wurde, steht rot umrandet über dem Plan.
31. Erstellmodus. Erwartet: Kennzeichen immer als Auswahlliste, Anschlüsse als Felder am Bild des Symbols, beide vorbelegt; Strompfade nach der Aufgabe.
32. Palette. Erwartet: Symbole ohne Anschlussbezeichnungen.
33. Ganzer Plan beim Öffnen (Ticket 47, Punkt 13). Fenster 1024 × 768, jede der drei Beispielaufgaben mit der Vorgabe öffnen, auch nach „Öffnen …“ einer Lösung. Erwartet: der ganze Plan ist sichtbar (keine Bildlaufleiste), höchstens 100 %.
34. Achse unter dem Zeiger (Punkt 14). Bauteil aus der Leiste ziehen oder per Klick setzen. Erwartet: der erste Anschluss (die Achse) liegt unter dem Zeiger; liegt die Achse höchstens ein Raster neben der Achse eines Bauteils direkt darüber oder darunter, rastet das Bauteil dort ein und eine gepunktete Hilfslinie zeigt es; dasselbe beim Verschieben eines einzelnen Bauteils (Alt hebt das Einrasten auf).
35. Bauteil auf Bauteil (Punkt 6). Ein Bauteil im Ziehen über ein anderes führen. Erwartet: Bauteil färbt sich rot, Statuszeile nennt, worauf es läge; beim Loslassen springt es zurück. Ein Bauteil aus der Leiste auf ein anderes setzen: wird abgelehnt, Vorschau rot, Satz in der Statuszeile.
36. Tasten im Ziehen (Punkt 7). Während des Ziehens R, Entf, Strg+Z, Pfeil drücken. Erwartet: ohne Wirkung; Esc bricht das Ziehen ab, das Bauteil steht wieder am Anfang, das Loslassen danach tut nichts.
37. Schiene verlängern (Punkt 12). Schiene anklicken. Erwartet: je ein Griff an beiden Enden, Zeiger „Breite ändern“; Ziehen ändert die Länge im Raster; Leitungen auf der Schiene bleiben verbunden, die Schiene hört am letzten Leitungsende auf; ein Rückgängig-Schritt.
38. Leitungsfelder in der Sprache der Lernenden (Punkt 16). Im Feld „Eigenschaften“ einer Leuchte das Kennzeichen einer Spule eintragen. Erwartet: ein Satz ohne Kennungen wie „B14“, der sagt, was zu tun ist („… zum Beispiel P2.“).
39. Feld bleibt sichtbar (Punkt 15). Wie Schritt 38, bei kleinem Fenster. Erwartet: das Feld wächst nicht aus dem Editor, „Übernehmen“ und „Schließen“ bleiben sichtbar; der Knopf „Übernehmen“ hat den Hinweis „Übernehmen und schließen (Enter)“.
40. Simulation: Band und Restzeit (Punkte 9, 17, 20). `stern-dreieck` mit `muster`, Simulation starten, S1 drücken. Erwartet: das Band ändert seine Höhe nie (die Fläche springt nicht, wenn eine zweite Zeile erscheint); „noch x,x s“ steht unter der Spule des Zeitrelais, nie „NaN“, und deckt weder A1/A2 noch die Nachbarspule; erst Stern, nach fünf Sekunden Dreieck. Läuft der Motor (auch im `wendeschuetz` nach S1 bzw. S2), dreht sich in seinem Symbol ein Ring in der berechneten Drehrichtung neben dem Richtungspfeil; bei verringerter Bewegung im System steht nur der Pfeil.
41. Simulation: Kurzschluss (Punkte 10, 20). Zwei Sicherungszweige, einer mit Taster über die Sicherung F1 zwischen L1 und N. Taster drücken. Erwartet: Band „Kurzschluss zwischen L1 und N: F1 hat ausgelöst.“; der Weg bleibt in der Farbe des Kurzschlusses und die Legende „Kurzschluss“ ist zu sehen, solange das Band die Ursache nennt; löst man F2 von Hand aus, nennt das Band weiter nur F1.
42. Simulation: Leiste ausgeblendet (Punkt 18). Erwartet: die Leiste ist weg und kommt mit „Simulation beenden“ wieder, der Ausschnitt des Plans ist dann wie vorher; außerhalb der Simulation sind die Namen der Bauteile ganz lesbar (kein „Schmelzsicherun g“).
43. Vorgabe in Musterlösung übernehmen (Punkt 19). Im Erstellmodus den Knopf bei nicht leerer Musterlösung drücken. Erwartet: keine Rückfrage, die Statuszeile sagt, dass Strg+Z es zurücknimmt; Strg+Z stellt die alte Musterlösung wieder her.
44. Seitenknopf. Den gewählten Knopf „Vorgabe“ mit dem Zeiger berühren. Erwartet: weiße Schrift bleibt lesbar (Farbe der Seite bleibt).
45. Anschlüsse im Erstellmodus (Punkt 11). Eine Spule und einen Schließer setzen. Erwartet: Kennzeichen und Anschlüsse stehen schon auf dem Vorschlag; wählt man im Feld das Kennzeichen einer Spule für den Schließer, springen die unberührten Anschlussfelder auf die nächsten freien Paare.
46. Verschieben ohne Verbinden (Punkte 2 bis 5, Bauteile). Zwei Bauteile über Leitungen verbinden und gemeinsam verschieben; ein Bauteil drehen; ein Bauteil so verschieben, dass eine Leitung über einen fremden Anschluss laufen müsste. Erwartet: Leitungsenden bleiben dran, keine Spule wird überbrückt, ein Zug in eine Lage ohne Weg wird rot gezeigt und springt zurück, mit Satz in der Statuszeile.
47. Lösung prüfen (Ticket 33). `muster` der Aufgabe `selbsthaltung`, „Lösung prüfen“ klicken. Erwartet: rechts die Spalte „Rückmeldung“ mit „Punkte: 22 von 22“, Gruppen Funktion, Sicherheit, Absicherung, Kennzeichen, Anschlüsse, alle Zeilen ✓; der Knopf „◂/▸“ klappt die Spalte ein und aus.
48. Gegenbeispiel lesen. `ohne-selbsthaltung` prüfen. Erwartet: „Punkte: 19 von 22“; die Zeile „Q1 bleibt eingeschaltet …“ ist ✗ mit „0/3“ und eingeklapptem „Gegenbeispiel: So wird die Anforderung verletzt“; aufgeklappt stehen drei nummerierte Schritte („Einschalten → alles aus“, „S1 betätigen → …“, „S1 loslassen → Q1 fällt ab …“).
49. Formverstoß anklicken. `beschriftung-falsch` prüfen, unten in der Spalte einen Verstoß („Q1, Schließer: Die Ordnungsziffer 1 …“) anklicken. Erwartet: das Bauteil ist im Plan gewählt (Rahmen), liegt im sichtbaren Ausschnitt (der Plan scrollt dorthin), der Verstoß in der Spalte ist hervorgehoben; ein Klick auf einen anderen Verstoß wechselt die Wahl.
50. Leerer Plan, Plan mit Fehlern, schwingender Plan. `leer`, `flattert` prüfen; bei einem Plan mit Fehlern (zwei gleiche Kennungen über `editor.lade`) den Satz des Kerns. Erwartet: `leer` 0 Punkte, „Im Plan fehlen …“ an den Zeilen, Formzeilen mit „Im Plan gibt es nichts, was diese Regel beurteilen könnte.“; `flattert` Kasten „Die Schaltung schwingt“ ohne Punkte; ein Plan mit Fehlern „Die Lösung kann nicht geprüft werden:“ mit den Sätzen des Kerns.
51. Rückmeldung aus, nur lesen, gesperrt. `&feedback=aus`: kein Knopf „Lösung prüfen“, keine Spalte, `editor.pruefe()` gibt null. `&lesen=1` mit Rückmeldung: Spalte sofort da, kein Knopf, nichts lässt sich ändern. `&feedback=aus&gesperrt=1` (Nachbewerten): Spalte sofort da, obwohl der Schalter aus ist.
52. Geändert nach der Prüfung. Prüfen, dann ein Kennzeichen ändern. Erwartet: „Lösung geändert – neu prüfen“, die Zeilen blass; eine Änderung der Lage einer Beschriftung ändert nichts daran.
53. Lange Prüfung. Die Suche künstlich verlangsamen. Erwartet: von Anfang an „Wird geprüft …“, nach 0,4 s „Wird geprüft … n s“ mit Balken und „Prüfung abbrechen“; der Plan bleibt bedienbar; „Prüfung abbrechen“ zeigt „Die Prüfung wurde abgebrochen …“ und die Suche läuft nicht weiter; eine Änderung des Plans beendet sie ebenfalls.
54. Erstellmodus (`modus=erstellen`). Seite „Musterlösung“: Spalte „Formverstöße“ mit einer Zeile je Regel; ein Kennzeichen ändern (z. B. P1 zu H1). Erwartet: nach etwa einer Viertelsekunde „Ein Formverstoß“ mit dem Satz, ein Klick darauf wählt das Bauteil. Seite „Vorgabe“: keine Spalte, kein Knopf „Lösung prüfen“.
55. Kopf der Aufgabe (Erstellmodus). Über der Werkzeugleiste: Titel, Aufgabentext (Knopf „Text aufklappen“), „Für Lernende freigeben:“ mit vier Häkchen und „?“, drei Auswahlfelder der Beschriftung, die aufklappbare Liste „Betriebsmittel der Aufgabe (n)“. Erwartet: Eingaben gelten sofort (`editor.entwurf()` zeigt Titel, Text, Stufen), das Feld eines Betriebsmittels ändert nur dessen Text; „Öffnen“ und „Neu“ füllen die Felder neu.
56. „Lösung prüfen“ im Erstellmodus. Auf „Musterlösung“ und „Ausprobieren“ ist der Knopf da, auf „Vorgabe“ nicht. Ohne Anforderungen: Knopf gedämpft, daneben „Prüfen möglich, sobald die KI die Anforderungen ergänzt hat“, Klick zeigt denselben Satz in der Statuszeile. Mit Anforderungen: Klick auf der Musterlösung zeigt unter den Formverstößen „Punkte: 24 von 24“; ist die Musterlösung kaputt (z. B. ohne Leitungen), steht „Die Musterlösung bekommt nicht alle Punkte …“.
57. Hinweis „Lösung geändert – neu prüfen“ klebt oben in der Spalte, auch wenn man durch die Liste bis nach unten blättert.
58. Halbfertiger Plan (Musterlösung ohne Spule und Leuchte auf „Ausprobieren“, geprüft). Erwartet: ganz oben als Warnung „Im Plan fehlen: Schütz Q1 und Leuchte P1 …“ mit dem Satz des Kerns zu Q1, an den verletzten Zeilen „Nicht prüfbar …“; die Zeile „Kennzeichen“ nennt keinen Beschriftungsfehler der Kontakte von Q1, sondern „Wartet auf die fehlenden Betriebsmittel (siehe oben).“; „Wird geprüft …“ einheitlich.
59. „Fertig – an die KI geben“ zweimal schnell klicken. Erwartet: beiFertig läuft einmal, der Knopf ist während der Übergabe gesperrt, die Statuszeile nennt „Der Entwurf wird an die KI gegeben …“ und danach „Der Entwurf ist bei der KI …“.
60. Hilfe im Erstellmodus. Erwartet: Themen „Lösung prüfen“, „Formverstöße“ und „Titel, Aufgabentext und Freigaben“ stehen in der Liste (die Hilfe kommt über die Option `hilfe`).
61. Zeiger und Simulation nach dem Umbau von `zeiger.js` und `sim-modus.js`: Hover-Satz am Bauteil, Verschieben und Strg+Z, Simulation starten, S1 drücken (Q1 hält sich selbst), Simulation beenden.
62. Vorgabe sperren (Ticket 40): `stromlaufplan-szene.html?aufgabe=selbsthaltung&modus=loesen&sperren=1&vorgabe=muster` (die Musterlösung ist die gesperrte Vorgabe). Erwartet: ein Bauteil der Vorgabe mit der Maus ziehen verschiebt nichts, die Statuszeile sagt „… gehört zur gesperrten Vorgabe und lässt sich nicht verschieben.“; das Bauteil ist danach gewählt.
63. Gesperrt, Tastatur. Ein festes Bauteil wählen, Entf, R; Strg+A, Entf. Erwartet: je ein Satz in der Statuszeile („… lässt sich nicht löschen / drehen“, bei Strg+A „… und 39 weitere Teile …“), nichts ändert sich; die Pfeiltasten verschieben ein festes Bauteil nicht.
64. Gesperrt, beschriften. Doppelklick auf ein festes Bauteil, Enter bei gewähltem festem Bauteil, Kontextmenü „Eigenschaften …“. Erwartet: kein Feld, der Satz „… lässt sich nicht umbeschriften.“.
65. Anschließen. Ein freies Bauteil aus der Leiste setzen und mit einer Leitung an eine feste Leitung, an einen festen Anschluss und an eine feste Schiene anschließen. Erwartet: die Leitung entsteht (ohne `fest`), die Vorgabe bleibt unverändert; ein freies Bauteil auf eine feste Leitung setzen oder ziehen wird mit Satz abgelehnt (rot, springt zurück).
66. Feste Leitung, Abschnitt. Eine feste Leitung mit Knick anklicken, dann den inneren Abschnitt ziehen. Erwartet: die Leitung bleibt, die Statuszeile sagt, warum und wie eine Abzweigung beginnt. Hinweis: Der Druck nach einem ersten Klick an derselben Stelle zählt innerhalb von 0,4 s als Doppelklick.
67. Zusammengehörige Symbole. `stromlaufplan-szene.html?aufgabe=wendeschuetz&loesung=muster&modus=loesen`: auf ein Symbol von S2 zeigen, dann wählen. Erwartet: das andere Symbol von S2 ist gestrichelt gerahmt, die Auswahl bleibt ein Bauteil. In der Simulation: auf einen Kontakt von Q1 zeigen (alle Symbole von Q1 gerahmt), S2 gedrückt halten (beide Symbole von S2 blau hinterlegt, beim Loslassen nicht mehr), mit Tab ein Betriebsmittel wählen (gleicher Rahmen wie beim Zeigen); nach einem Klick und Wegziehen des Zeigers bleibt kein Rahmen stehen.
67. Rückgängig und Wiederholen mit Strg+Z, Strg+Y bis zum Anfang und zurück. Erwartet: Die festen Teile bleiben in jedem Schritt, Strg+Z entfernt nur eigene Änderungen.
68. Speichern und Laden. `editor.ladeStand` mit dem eigenen Stand plus einem freien Bauteil: geladen, `fest` an der Vorgabe. Mit einem Stand, in dem ein Bauteil der Vorgabe verschoben ist oder fehlt: abgelehnt mit „Die gesperrte Vorgabe der Aufgabe ist darin verändert: …“, der Plan bleibt.
69. Gespeicherter Stand nach geänderter Vorgabe. Editor mit `stand` (eine Schaltung mit festen Teilen) starten, dessen Vorgabe von der der Aufgabe abweicht, bearbeitbar und mit `nurLesen`. Erwartet: der Stand wird ganz gezeigt, die Statuszeile nennt „… ist anders …“ und „Dein Stand wird so gezeigt, wie du ihn gespeichert hast.“.
70. Erstellmodus. Das Kästchen „Vorgabe sperren“ im Kopf (neben den Stufen der Beschriftung) setzen. Erwartet: `editor.entwurf().vorgabe_gesperrt` ist wahr; im Erstellmodus lässt sich trotzdem alles ändern (Schiene löschen), auch auf „Ausprobieren“.
71. Debug-Informationen. Lösungsmodus: Die Statuszeile fünfmal innerhalb von drei Sekunden anklicken (oder mit Tab wählen und fünfmal Enter); erst dann steht rechts „Debug-Informationen kopieren“, nach Neuladen nicht mehr. Erstellmodus: Der Knopf ist sofort da. Erwartet: Der Knopf zeigt kurz „Kopiert ✓“; der Text hat die Abschnitte Allgemein, Aufgabe, Seiten, Beschriftungsstufen, Simulation, Bewertung, Letzte Fehler und keinen Schlüssel des Plugins.
72. Abgelehnte Stelle beim Setzen. Ein Bauteil aus der Leiste über ein anderes führen (ziehen, und nach Anklicken des Eintrags nur mit dem Zeiger). Erwartet: Die Vorschau ist rot gerahmt wie beim Verschieben, die Statuszeile nennt den Grund; an freier Stelle wieder blass, ohne Grund.
73. Fehlendes Kennzeichen. Musterlösung der Aufgabe `selbsthaltung`, Motor ohne Kennzeichen, laden und „Lösung prüfen“. Erwartet: ganz oben die rote Warnung „Im Plan fehlt: Drehstrommotor mit drei Klemmen M1 …“ mit der Vermutung zum Motor ohne Kennzeichen (Klick wählt ihn) und „Anforderungen, die darauf aufbauen, …“; in der Zeile „Der Motor M1 kann laufen.“ „Nicht prüfbar, im Plan fehlt: …“, kein Gegenbeispiel.
74. Fehlendes Kennzeichen in der Testfrage. In Moodle die Frage zur Aufgabe `selbsthaltung` mit Rückmeldung, denselben Plan wie in 73 zeichnen, prüfen. Erwartet: Der Text beginnt mit „Im Plan fehlt: …“, der Vermutung zum Motor ohne Kennzeichen und „Anforderungen, die darauf aufbauen, …“; danach „Nicht prüfbar, weil dafür im Plan etwas fehlt: …“, die betroffenen Anforderungen stehen nicht unter „Nicht erfüllt“.
75. LOGO!, Programm öffnen. `stromlaufplan-szene.html?aufgabe=selbsthaltung&loesung=leer&modus=loesen`, Editor etwa 800 × 760 und 1200 × 760: LOGO! setzen, Doppelklick. Erwartet: Band „Programm der LOGO! 230RCE“ (mit Kennzeichen „Programm von K1“), leerer Editor der Logikaufgabe an der Stelle des Plans, Fokus darin.
76. LOGO!, Programm bauen. I1 und Q1 setzen, verbinden, „Fertig“. Erwartet: Plan wie vorher, LOGO! gewählt, Satz mit Strg+Z in der Statuszeile, Eigenschaften nennen den Umfang; Strg+Z und Strg+Y nehmen das ganze Programm zurück und holen es wieder.
77. LOGO!, „Abbrechen“ ohne Änderung (keine Frage) und mit Änderung (Frage; „Weiter bearbeiten“ und Esc bleiben im Programm, „Verwerfen“ stellt das vorige her, kein Rückgängig-Schritt).
78. LOGO!, nur Tastatur. Tab bis „Programm“, Enter, Umschalt+Tab ins Band, Esc. Erwartet: zurück im Plan, LOGO! gewählt, Enter öffnet ihre Eigenschaften.
79. LOGO!, „Aus Datei laden …“ mit einer Datei aus einer Logikaufgabe, einem Stromlaufplan und einer fremden Datei. Erwartet: die erste wird geladen (Strg+Z holt das vorige), die anderen je mit einem Satz im Band abgelehnt.
80. LOGO!, Simulation, Lesemodus, unlesbares Programm (`inneres: { bloecke: 'kaputt' }` über `editor.lade`). Erwartet: ein unlesbares Programm lässt die Simulation nicht starten; nach `editor.sperre()` nur Ansicht mit „Zurück zum Plan“; unlesbar mit Frage „Leer beginnen“, „Abbrechen“ holt es zurück.
81. LOGO!, Erstellmodus (`modus=erstellen`), Vorgabe und Musterlösung. Erwartet: Das Band nennt die Seite, das Programm steht im Entwurf.
82. LOGO!, Vollbild im Plan, dann Programm öffnen und schließen. Erwartet: Vollbild bleibt.
83. LOGO!, Eigenschaftenfeld bei 800 px Breite. Erwartet: Es verdeckt weder Symbol noch Kennzeichen, wenn daneben, darunter oder darüber Platz ist.
84. Beschriftungen mit und ohne `logik/editor/editor.css` (Stylesheet in der Seite abschalten). Erwartet: gleiche Schrift und Farbe, auch Strompfadnummern und „✕ ausgelöst“.
85. Zuordnungsliste, Ausfüllen (`?logo=1`, 800 × 760). Knopf „Zuordnungsliste“, mit Tab, Pfeiltasten und Enter eine Zeile nach der anderen füllen; im Kommentar Strg+A, Entf; Esc. Erwartet: ganze Liste ohne Blättern (8 Eingänge links, 4 Ausgänge rechts), Entf ändert nur den Kommentar, der Plan bleibt, Esc schließt und gibt den Fokus an die Fläche.
86. Zuordnungsliste, „Lösung prüfen“ mit S0 (Öffner) als Schließer in der Liste. Erwartet: in der Rückmeldung unter „Zuordnungsliste“ der Satz „I2: S0 ist als Öffner angeschlossen, die Liste sagt Schließer.“
87. Zuordnungsliste, Simulation. Erwartet: je Zeile 0/1, mit gedrücktem S1 wird I1 zu 1; Auswahlfelder und Kommentare nicht änderbar.
88. Zuordnungsliste, gesperrte Vorgabe (`?logo=1&vorgabe=muster&sperren=1&liste=1`). Erwartet: Zeilen I1, I2 und Q1 mit Schloss und grau; in I2 sind Schaltverhalten und Kommentar frei (Tooltip „… die leeren Felder füllst du aus“), „+“ legt eine eigene Zeile darunter an, „×“ nimmt sie zurück.
89. Zuordnungsliste, Erstellmodus (`?modus=erstellen&logo=1`), „Aus der Verdrahtung füllen“. Erwartet: I1, I2 (Öffner), Q1 mit Kommentar aus den Betriebsmitteln, Meldung in der Statuszeile, Strg+Z nimmt alles zurück.
90. Zuordnungsliste, Programmansicht (`?logo=1&liste=1`, Doppelklick auf die LOGO!, Eingänge und Ausgang setzen). Erwartet: Über I1 steht „S1 Ein“, über Q1 „Q1 Motorschütz“, über I2 ohne Zeile nichts.
91. Zuordnungsliste, Oberkante des Feldes ziehen, Pfeiltasten, Doppelklick. Erwartet: Höhe folgt, mindestens 110 px, die Fläche behält mindestens 150 px.
92. Programm in der Simulation (`?logo=1&programm=klein&liste=1`, 800 und 1200 × 760). Simulation starten, Doppelklick auf die LOGO!, S1 drücken und loslassen, S0 drücken, F1 auslösen. Erwartet: Das Programm steht ganz im Feld unter dem Plan; S1 macht alle Leitungen rot, nach dem Loslassen bleibt nur I1 blau, S0 setzt alles auf blau; ohne Versorgung blass mit „Keine Versorgung: Das Programm läuft nicht.“
93. Programm in der Simulation, größer als das Feld (`&programm=gross`). Strg+Mausrad, Mausrad, Ziehen, Pfeiltasten, +, −, 0, Esc. Erwartet: Nur das Programm bewegt sich, die zuletzt angeklickte Fläche trägt den blauen Rahmen, 0 passt wieder ein, Esc schließt und gibt den Fokus an den Plan.
94. Programm und Zuordnungsliste im Wechsel, Simulation beenden und wieder starten. Erwartet: immer nur eines im Feld; das Programm kommt mit der nächsten Simulation wieder.
95. Programm im Symbol (`&live=symbol`). Erwartet: dasselbe Verhalten im Kasten der LOGO!, es folgt Zoom und Ausschnitt des Plans.

## Lauf

| Schritt | Ergebnis |
|---|---|
| 1 | gesehen, ok (Schließer auf `selbsthaltung`) |
| 2 | gesehen, ok (Schiene L1) |
| 3 | gesehen, ok (L1, N) |
| 4 | gesehen, ok (Schütz-Kontakt, Leitungen folgen); Aufschneiden einer Leitung durch Setzen eines Öffners gesehen, ok |
| 5 | gesehen, ok (Lampe) |
| 6 | gesehen, ok (R) |
| 7 | gesehen, ok (Entf, Strg+Z) |
| 8 | gesehen, ok |
| 9 | gesehen, ok |
| 10 | gesehen, ok (Punkt erscheint) |
| 11 | gesehen, ok (Meldung im Leeren) |
| 12 | gesehen, ok |
| 13 | Klick, Umschalt+Klick, Rahmen, Strg+A gesehen, ok |
| 14 | gesehen: 80 %, 100 %, 300 % scharf; Einpassen ok; Strg+Mausrad nicht gesehen |
| 15 | Strg+Z gesehen; Strg+Y und Knöpfe nicht eigens gespielt |
| 16 | gesehen, ok |
| 17 | Menü gesehen; Speichern, Öffnen und Zwischenablage nicht gesehen (Dateidialog liegt außerhalb der Seite) |
| 18 | nicht gesehen |
| 19 | Umschalten gesehen, ok |
| 20 | Seitenwechsel und Bänder gesehen, ok; Übernehmen-Knöpfe, Neu, Öffnen, Speichern nicht gesehen |
| 21 | gesehen, ok |
| 22 | gesehen; dichte Pläne überlappen Texte (siehe Bericht) |
| 23 | gesehen, ok; Zähler: nach `beende()` beider Editoren keine Hörer des Planeditors übrig |
| 24 | gesehen, keine Meldung |
| 25 | |
| 26 | |
| 27 | |
| 28 | |
| 29 | |
| 30 | |
| 31 | |
| 32 | |
| 33 | gesehen, ok: `selbsthaltung`, `wendeschuetz`, `stern-dreieck` bei 1024 × 768 ohne Bildlaufleiste (in einem Rahmen dieser Größe gemessen); „Öffnen …“ einer Lösung nicht gesehen, nur `editor.lade` mit einem Plan (ok) |
| 34 | gesehen, ok: Klick-Setzen mit Hilfslinie und Einrasten (Zeiger zehn Pixel neben der Achse, Bauteil lag auf x = 160 der Achse); Verschieben mit Hilfslinie und Alt nicht gesehen; Ziehen aus der Leiste nicht gesehen |
| 35 | gesehen, ok: Verschieben über ein Bauteil rot, beim Loslassen zurück mit Satz (Zeigerereignisse künstlich ausgelöst); Setzen auf ein Bauteil nur im Modell geprüft |
| 36 | gesehen, ok (Tastenereignisse und Zeigerereignisse künstlich ausgelöst): R, Entf, Strg+Z, Pfeil ohne Wirkung, Esc stellt wieder her, Loslassen danach ohne Wirkung |
| 37 | gesehen, ok: Griffe an beiden Enden, rechtes Ende mit der Maus gezogen (300 auf 430), ein Rückgängig-Schritt; linkes Ende, Grenzen an Leitungsenden nicht in der Seite gesehen (nur im Modelltest) |
| 38 | gesehen, ok: „Q1 ist schon vergeben (Spule). „Leuchte“ braucht ein eigenes Kennzeichen, zum Beispiel P2.“ |
| 39 | gesehen, ok bei 1024 × 768 (Feld ganz im Editor, beide Knöpfe sichtbar); höheres Feld mit zusätzlichem Zeitfeld nicht gesehen |
| 40 | gesehen, ok: Stern dann Dreieck, „noch 3,7 s“ unter der Spule; Bandhöhe bei zwei Zeilen und mit Kurzschlusszeile gleich (98 und 106 Pixel: die Höhe der Info-Zeilen wurde danach noch einmal geändert, nicht erneut gemessen) |
| 41 | gesehen, ok: „Kurzschluss zwischen L1 und N: F1 hat ausgelöst“, Leitungen und Schienen in Kurzschlussfarbe nach dem Auslösen; das Auslösen von F2 von Hand mit künstlichem Klick versucht, nicht sicher getroffen (im Modelltest geprüft) |
| 42 | gesehen: Leiste `inert` (Eigenschaft geprüft), Tab-Lauf nicht gespielt; Namen in der Leiste ganz lesbar gesehen |
| 43 | gesehen, ok: keine Rückfrage, Satz mit Strg+Z; Rückgängig nach dem Übernehmen nicht gespielt |
| 44 | nicht gesehen (Zeigen mit dem Zeiger wurde nicht gespielt; nur CSS geändert) |
| 45 | gesehen: Anschlüsse „13“ und „14“ beim Setzen eines Schließers schon vorbelegt; Wechsel des Kennzeichens im Feld nicht gesehen |
| 46 | nicht in der Seite gesehen: nur in den Modelltests (`modell_test.dart`, `leitungen_test.dart`) |
| 47 | gesehen, ok (echter Klick, 1024 × 768) |
| 48 | gesehen, ok (echter Klick; Gegenbeispiel aufgeklappt, drei Schritte lesbar) |
| 49 | gesehen, ok (echter Klick auf den Verstoß „Q1, Schließer“: Kontakt gewählt, Plan nach rechts gescrollt, Verstoß hervorgehoben) |
| 50 | `leer` gesehen, ok (echter Klick); `flattert` und Plan mit Fehlern nur im Modelltest (`rueckmeldung_test.dart`), nicht in der Seite gesehen |
| 51 | gesehen, ok: `feedback=aus` (kein Knopf, keine Spalte, `pruefe()` null), `lesen=1` (Spalte, kein Knopf), `feedback=aus&gesperrt=1` (Spalte); „Lösung prüfen“ nach `sperre()` ohne Schalter nicht gespielt |
| 52 | gesehen, ok (Kennzeichen über `editor.lade` geändert, nicht mit der Maus); Änderung nur der Lage nicht in der Seite gesehen (Modelltest) |
| 53 | gesehen, ok mit künstlich verlangsamter Suche (`PlanPruef.starteBewertung` umhüllt): „Wird bewertet …“, dann Fortschritt mit Balken, echter Klick auf „Prüfung abbrechen“ beendet die Suche; Bedienbarkeit des Plans während der Suche nicht eigens gespielt |
| 54 | gesehen, ok: Musterlösung zeigt „Keine Formverstöße“, nach der Änderung (über `editor.lade`) „Ein Formverstoß“, echter Klick wählt das Bauteil; Vorgabe nicht eigens, Ausprobieren ohne Spalte und ohne Knopf gesehen |
| 55 | gesehen, ok (echte Eingabe im Titelfeld, Liste der Betriebsmittel geöffnet; `entwurf().titel` und Text des Betriebsmittels geprüft); Auswahlfeld der Strompfade über ein künstlich ausgelöstes `change` auf `von_hand` (Entwurf zeigt die Stufe); „Öffnen“ und „Neu“ nicht in der Seite gespielt |
| 56 | gesehen, ok (echter Klick): Knopf auf Musterlösung und Ausprobieren, nicht auf Vorgabe; ohne Anforderungen (Entwurf über `uebernimmEntwurf` ohne Anforderungen) gedämpft mit Satz daneben und in der Statuszeile; Musterlösung „Punkte: 24 von 24“; ohne Leitungen (über `editor.lade`) „Die Musterlösung bekommt nicht alle Punkte …“, „Punkte: 0 von 24“ |
| 57 | gesehen, ok: Hinweis blieb sichtbar, nachdem die Spalte ganz nach unten gescrollt war (echtes Mausrad) |
| 58 | gesehen, ok (Plan über `editor.lade` und `editor.pruefe()`): „Im Plan fehlen: Schütz Q1 und Leuchte P1 (so nennt die Aufgabe sie).“ einmal oben, „Kennzeichen“ mit „Wartet auf die fehlenden Betriebsmittel (siehe oben).“; der Hinweis „Q1 fehlt im Plan: Es gibt nur Kontakte mit diesem Kennzeichen.“ steht weiter unter „Hinweise“ |
| 59 | gesehen, ok (künstliche Klicks auf den Knopf, `beiFertig` der Entwicklerseite): ein Aufruf, Knopf sofort gesperrt, danach „Der Entwurf ist bei der KI. …“; mit einem Fehler der KI-Seite nicht gespielt |
| 60 | gesehen, ok (Knopf „Hilfe“ künstlich ausgelöst, Entwicklerseite): die Themen „Lösung prüfen“, „Formverstöße“, „Titel, Aufgabentext und Freigaben“ stehen in der Liste; `erstellen.html` mit `hilfe: PLAN_HILFE` ohne Plugin nicht lauffähig, nur die Skripte laden (ein 404 für die Plugin-Schnittstelle) |
| 61 | gesehen, ok: Hover-Satz, Verschieben der Leuchte mit echtem Ziehen und Strg+Z, Simulation: S1 gedrückt, Q1 hält sich, Motor und Leuchte an |
| 62 | gesehen, ok (echtes Ziehen der Spule Q1; `&sperren=1&vorgabe=muster`): Satz „„Spule Q1“ gehört zur gesperrten Vorgabe und lässt sich nicht verschieben. …“, Spule gewählt, unverändert |
| 63 | gesehen, ok (echte Tasten Entf, R, Strg+A + Entf): „… nicht löschen.“, „… nicht drehen.“, „„Schiene“ und 39 weitere Teile gehören … nicht löschen.“; Plan unverändert (16 Bauteile). Pfeiltasten nur im Modell geprüft (Test), nicht im Browser |
| 64 | gesehen, ok (echter Doppelklick auf Q1): „… nicht umbeschriften.“, kein Feld. Enter und Kontextmenü nicht gespielt, gehen durch dieselbe Funktion `oeffne` |
| 65 | gesehen, ok: Schließer aus der Leiste gesetzt, echte Leitung von seinem Anschluss auf die feste Leitung; neue Leitung ohne `fest`, 16 feste Bauteile unverändert. Anschluss an feste Anschlüsse und Schienen nur im Modell-Test; Aufsetzen auf eine feste Leitung nur im Modell-Test (Browser nicht gespielt) |
| 66 | gesehen, ok (eigene Vorgabe mit Z-Leitung über `PlanEditor.starte`, nach einer Sekunde Pause echt gezogen): „Die Leitung gehört zur gesperrten Vorgabe und lässt sich nicht verschieben. Eine neue Leitung beginnt …“, Leitung unverändert. Ohne die Pause zählte der Druck als Doppelklick und es geschah nichts (so auch ohne Sperre) |
| 67 | gesehen, ok (echte Tasten Strg+Z ×3, Strg+Y ×3 nach einem geladenen Stand): erst B1F, B2F, V1F, dann mit B9 wieder |
| 68 | gesehen, ok (künstlich über `editor.ladeStand`, nicht über Datei-Dialog): angenommener Stand 2/3 fest, veränderte Spule „„Spule Q1“ ist anders“, fehlende Teile „„Schließer S1“ fehlt, eine Leitung fehlt oder verläuft anders“; Plan blieb |
| 69 | gesehen, ok (künstlich über `PlanEditor.starte` mit `stand`): Meldung „… „Spule Q1“ ist anders, eine Leitung fehlt oder verläuft anders. Dein Stand wird so gezeigt, wie du ihn gespeichert hast.“ in bearbeitbarem und im Lesemodus („Abgegeben – nur Ansicht“), alle 3 Bauteile da |
| 70 | gesehen, ok (echter Klick auf das Kästchen; Löschen einer Schiene mit echter Taste): `vorgabe_gesperrt` wahr im Entwurf, Schiene ließ sich löschen. Konsole ohne Fehler außer einem 404 (Favicon der Entwicklerseite) |
| 71 | gesehen, ok (`wendeschuetz`: fünf Klicks im Lösungsmodus, sofort da im Erstellmodus, Text gelesen); Tastatur und Zwischenablage des Systems nicht geprüft |
| 72 | gesehen, ok (Schließer auf Spule Q1, nach Anklicken des Eintrags); beim Ziehen nur die Meldung nach dem Loslassen gesehen |
| 75–77 | gesehen, ok (echte Maus und Tasten in Edge ohne Fenster, 800 und 1200 px) |
| 78 | gesehen, ok (echte Tasten, 800 px) |
| 79 | gesehen, ok (Dateien über das Dateifeld gesetzt; der Dateidialog des Browsers wurde nicht gespielt) |
| 80 | gesehen, ok; Doppelklick im Lesemodus auf den Teil der LOGO!, den die Rückmeldung nicht verdeckt |
| 81 | gesehen, ok (Plan über `editor.lade`) |
| 82 | gesehen, ok (Berechtigung für Vollbild über die Entwicklerwerkzeuge gesetzt) |
| 83 | gesehen, ok an drei Stellen des Plans; Platz nur darunter oder darüber nicht gespielt |
| 84 | gesehen, ok (berechnete Stile aller Texte verglichen, Plan und Simulation mit ausgelöstem Schutzorgan: kein Unterschied) |
| 85 | gesehen, ok (Eingaben über Tasten; die Auswahl per Pfeiltaste, Buchstabensuche im Auswahlfeld nicht gespielt) |
| 86 | gesehen, ok (Werte per Skript gesetzt, Prüfen per Klick) |
| 87 | gesehen, ok (S1 über ein ausgelöstes `pointerdown`) |
| 88 | gesehen, ok |
| 89 | gesehen, ok; bei 760 px Höhe zeigt das Feld nur zwei Zeilen |
| 90 | gesehen, ok |
| 91 | Ziehen gesehen, ok; Pfeiltasten und Doppelklick nicht gespielt |
| 92 | gesehen, ok (echte Maus- und Tasteneingaben in Edge ohne Fenster, ebenso 93 bis 95) |
| 93 | gesehen, ok |
| 94 | gesehen, ok |
| 95 | gesehen, ok; bei 62 % Zoom des Plans ist der Kasten 131 × 35 Pixel groß und das Programm nicht lesbar |
