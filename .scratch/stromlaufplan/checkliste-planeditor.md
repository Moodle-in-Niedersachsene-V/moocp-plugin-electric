# Browser-Checkliste: Stromlaufplan-Editor (Gerüst)

Für das Gerüst des Planeditors (`web/stromlaufplan/editor/editor.js`, Ticket 20). Beschriften, Simulation, Prüfen, Drucken und die Formulare der Lehrkraft folgen in eigenen Paketen und gehören nicht hierher.

## Öffnen

Statischen Server am Wurzelordner des Projekts starten (Port 8123), dann:

- Entwicklerseite: `http://localhost:8123/docs/images/quelle/stromlaufplan-szene.html?aufgabe=selbsthaltung&loesung=muster&modus=loesen`. Die Leiste oben listet die Beispiele (`selbsthaltung`, `wendeschuetz`, `stern-dreieck`) und ihre Lösungen als Links; `modus=erstellen` öffnet den Erstellmodus, `&lesen=1` den Lesemodus.
- Zwei Editoren: `http://localhost:8123/docs/images/quelle/plan-und-logik.html` (links Plan, rechts Logik).

## Schritte

1. Bauteil setzen per Ziehen. Ein Bauteil aus der Leiste auf die Fläche ziehen. Erwartet: ein Geist folgt dem Zeiger, das Bauteil liegt nach dem Loslassen mit der Mitte unter dem Zeiger auf dem Raster und ist gewählt.
2. Bauteil setzen per Klick. Ein Bauteil in der Leiste anklicken, dann in die Fläche klicken. Erwartet: Eintrag in der Leiste hervorgehoben, Statuszeile nennt den nächsten Schritt, ein Klick setzt das Bauteil, Esc bricht ab.
3. Schienen. L1, L2, L3, N, PE aus der Versorgungsgruppe setzen. Erwartet: Schiene mit Leiterbeschriftung.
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
28. Stufe Kennzeichen. `kennzeichen=freitext|auswahlliste|automatisch`. Erwartet: Freitext ein Eingabefeld; Auswahlliste Buchstabe plus Zahl; automatisch nur „Gehört zu“ bei Kontakten (vorbelegt mit dem zuletzt gesetzten Hauptsymbol), beim Setzen eines Hauptsymbols gleich das nächste freie Kennzeichen.
29. Stufe Anschlüsse. `anschluesse=freitext|auswahlliste|automatisch`. Erwartet: je Anschluss ein Feld; Auswahl je Pol mit richtigen und falschen Paaren; automatisch zeigt die vergebenen Nummern (Spule A1/A2, Hauptkontakt 1-2/3-4/5-6, Ordnungsziffer je Betriebsmittel frei).
30. Strompfade. `strompfade=automatisch|von_hand`. Erwartet: automatisch Nummern 1 bis n über jedem Zweig; von Hand Hinweis im Streifen, Doppelklick über einem Zweig legt ein Zahlenfeld an (Enter trägt ein, Esc bricht ab, leer löscht), Doppelklick auf eine Nummer ändert sie, Ziehen verschiebt sie seitwärts; je ein Rückgängig-Schritt.
31. Erstellmodus. Erwartet: Kennzeichen und Anschlüsse immer als Auswahlliste, vorbelegt; Strompfade nach der Aufgabe.
32. Palette. Erwartet: Symbole ohne Anschlussbezeichnungen.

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
