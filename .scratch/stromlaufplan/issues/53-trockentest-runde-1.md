# 53 Trockentest, Runde 1: Bedienung des Planeditors

Status: resolved

Beobachtungen des Entwicklers am Editor im Browser (Entwicklerseite `docs/images/quelle/stromlaufplan-szene.html`). Nichts davon ändert, wie Punkte gerechnet werden.

## Was zu tun ist

1. **Versorgungsschienen beginnen untereinander.** Die Beschriftungen L1, L2, L3 (ebenso N, PE) stehen direkt untereinander. Eine neu gesetzte Schiene übernimmt das linke Ende der vorhandenen; beim Ziehen rastet das linke Ende einer Schiene am linken Ende der anderen ein. Die Beispielaufgaben und ihre Lösungen beginnen ihre Schienen an derselben Stelle.
2. **Anschlussbezeichnungen ohne Auswahlliste.** Die Einstellung für Anschlüsse kennt nur noch „automatisch“ und „Freitext“. Bei Freitext zeigen die Eigenschaften ein kleines Bild des Symbols, und neben jedem Anschluss steht ein Eingabefeld an der Stelle, an der die Bezeichnung im Plan steht (auch bei drei- und sechspoligen Symbolen überschaubar). Die Zeilen „Anschluss oben / unten / Pol n“ entfallen.
3. **Kennzeichen mit Vorschlägen.** Das Freitextfeld für das Kennzeichen schlägt beim Tippen und über eine Liste die Kennzeichen vor, die im Plan schon vorkommen (etwa die Spule Q1 beim Schließer). Jeder andere Text bleibt möglich.
4. **Motor zeigt seine Drehrichtung.** Läuft ein Motor in der Simulation, zeigt sein Symbol eine Bewegung in der Drehrichtung, die die Simulation rechnet. Wer im System weniger Bewegung eingestellt hat, sieht einen stehenden Richtungspfeil.
5. **Strompfadnummern am Strompfad.** Die Nummer steht im Plan dort, wo der Strompfad oben beginnt (am Abzweig von der Schiene oder vom übergeordneten Pfad), nicht abgesetzt in einer Zeile über der Zeichnung. Bei „Strompfade von Hand“ steht an jeder dieser Stellen ein sichtbares Eingabefeld; ein leeres Feld ist als auszufüllen erkennbar.

## Fertig wenn

- Die fünf Punkte sind im Browser an allen drei Beispielaufgaben zu sehen, im Lösungs-, Erstell- und Lesemodus, und im Druck steht nichts Neues, das dort nicht hingehört.
- Tests für das, was sich ohne Browser prüfen lässt (Einstellung der Anschlüsse, Einrasten, Lage der Strompfadnummern, Vorschläge); Checkliste des Planeditors, README, design.md, Skill und Glossar nennen die Auswahlliste für Anschlüsse nicht mehr und beschreiben den neuen Stand.
- `dart format`, `dart analyze`, betroffene Tests grün.

## Comments

Alle fünf Punkte sind umgesetzt und in der Entwicklerseite angesehen.

Punkt 2: Die Stufe „auswahlliste“ für Anschlüsse bietet der Editor nicht mehr an; gespeichert gilt sie als Freitext. In `web/stromlaufplan/kern/plan-bibliothek.js` stehen sie und ihre Einträge (`AUSWAHL`, Feld `auswahl`) noch, weil der Kern in diesem Paket nicht geändert wurde.

Punkt 5: Eine Strompfadnummer lässt sich nicht mehr ziehen. Eine von Hand vergebene Nummer wandert nicht mit verschobenen Bauteilen mit; sie steht dann rot umrandet über dem Plan.
