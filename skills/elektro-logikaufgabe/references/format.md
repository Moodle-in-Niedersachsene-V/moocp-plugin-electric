# Format der Logikaufgabe

Jedes Werkzeug `elektro_logik_…` nimmt die Logikaufgabe als JSON-Objekt im Parameter `aufgabe` und gibt sie als JSON-Text zurück. Gib sie **vollständig** weiter, wie du sie bekommen hast, auch die Positionen `x` und `y` der Bausteine und Felder, die du nicht kennst: Der Editor und die Werkzeuge verlieren sonst, was die Lehrkraft gebaut hat.

```json
{
  "titel": "Mühle mit Zuführband",
  "aufgabentext": "Eine Mühle (M1) wird über ein Zuführband (M2) beschickt. …",
  "eingaenge": [ { "id": "I1", "name": "S1", "art": "taster_schliesser", "text": "Mühle Ein" } ],
  "ausgaenge": [ { "id": "Q1", "name": "M1", "text": "Mühle", "anlaufschutz": false } ],
  "anforderungen": [
    { "id": "kein_wiederanlauf_band", "art": "immer", "ausdruck": "steigt(M2) -> S2",
      "punkte": 2, "setzt_voraus": ["band_laeuft"],
      "text": "Das Band läuft nur an, wenn S2 betätigt wird." }
  ],
  "anzeige": { "feedback": true, "musterloesung": false, "export": false, "zwischenablage": true },
  "ausgangsstellung": { "bloecke": [ … ] },
  "musterloesung": { "bloecke": [ … ] },
  "gegenproben": [ { "name": "Band läuft ohne Mühle", "schaltung": { "bloecke": [ … ] }, "punkte": 4 } ]
}
```

## Felder

- `eingaenge`, `ausgaenge`: was an der echten Anlage angeschlossen ist; danach wird bewertet. `id` ist `I1`, `I2` … bzw. `Q1`, `Q2` …, `name` das Gerätekennzeichen der Anlage (`S1`, `M1`), `text` die kurze Bedeutung für Lernende (höchstens etwa 15 Zeichen, z. B. „Mühle Ein“, „Not-Halt“, „Mühle“). Gib im Entwurf jedem Ein- und Ausgang neben `name` ein `text`, sofern du die Bedeutung aus Aufgabentext, Technologieschema oder Gespräch kennst (nichts erfinden; bei Unklarem bleibt `text` leer oder du fragst im Plan nach). Der Editor zeigt beides über dem Baustein („S1 Mühle Ein“), die Nummer steht im Kästchen; längere Texte werden gekürzt. Ein fehlendes `text` ist gültig und keine Meldung wert.
- `art` eines Eingangs: `taster_schliesser`, `taster_oeffner` oder `schalter`. Ein Taster wird im Editor festgehalten und springt beim Loslassen zurück; ein Schalter wechselt je Klick. Ein Öffner liefert am Eingang der Schaltung 1, solange er nicht betätigt ist; in Anforderungen bedeutet sein Name trotzdem immer „betätigt“.
- `anlaufschutz` (am Ausgang, optional): `false` heißt, die Lehrkraft hat entschieden, dass die Anlauf-Regel für diesen Ausgang fehlen darf. Sonst meldet `elektro_logik_pruefen` den Ausgang.
- `aufgabentext`: die Notiz, aus der der Text über dem Editor entsteht: was die Anlage tun soll. Reiner Text ohne HTML und Markdown; eine Leerzeile (`\n\n`) trennt Absätze, ein einzelner Umbruch beginnt eine neue Zeile. Lernende lesen den Text in Moodle (Fragetext bzw. Seitentext); ein Technologieschema als Bild steht nur dort (eigenes HTML über den Parameter `aufgabentext` von `elektro_logik_frage`).
- `anzeige`: vier Schalter, jeder `true` oder `false`, keiner mit Vorgabewert: `feedback`, `musterloesung`, `export`, `zwischenablage`. Fehlt ein Schalter, meldet `elektro_logik_pruefen` die ersten drei; `zwischenablage` meldet die Prüfung nicht, trag ihn trotzdem ein. Dazu der freiwillige Schalter `vollbild` (nur im Element wirksam; der Rahmen braucht dann die Codeausnahme von moocp; setz ihn nur, wenn die Lehrkraft ihn will).
- `ausgangsstellung`: die Schaltung, mit der Lernende beginnen: leer (`{ "bloecke": [] }`), nur Ein- und Ausgänge oder teilweise gebaut. Weder die leere Fläche noch die unveränderte Ausgangsstellung darf Punkte bringen.
- `vorgabe_gesperrt` (freiwillig, `true` oder `false`, ohne Angabe `false`): Lernende können die Teile der Ausgangsstellung nicht ändern (Bausteine, Eingänge und Ausgänge nicht verschieben, löschen, negieren oder umbeschriften, ihre Leitungen nicht trennen oder umhängen); eigene Bausteine und Leitungen an freie Anschlüsse bleiben möglich. Es ändert weder die Schaltung noch die Bewertung: Der Editor leitet das Gesperrte aus der Ausgangsstellung ab. Setz es nur, wenn die Lehrkraft es will (Häkchen „Ausgangsstellung sperren“ im Editor); ohne Angabe schreibt das Plugin das Feld nicht. Ein Stand, der die Ausgangsstellung verändert, lässt sich bei gesetztem Feld nicht laden.
- `musterloesung`: eine richtige Schaltung; sie muss die volle Punktzahl erreichen.
- `gegenproben`: je `name`, `schaltung` und optional `punkte` (ganze Zahl, die Soll-Punkte der Lehrkraft); siehe `anforderungen.md`. Der Editor bearbeitet sie nicht; sie bleiben aus deiner Eingabe erhalten.
- `zeitbausteine` (freiwillig, `true` oder `false`, ohne Angabe `false`): die Aufgabe bietet die Zeitbausteine und die Anforderungsart `zeitablauf` an (`zeit.md`).
- `anforderungen`: siehe `anforderungen.md`. Je Anforderung `id`, `art`, `ausdruck`, `punkte`, `text` und optional `setzt_voraus` (Ids); `zeitablauf` hat statt `ausdruck` die Felder aus `zeit.md`.

## Schaltung

```json
{ "bloecke": [
  { "id": "B001", "typ": "NOT", "ein": ["I3"] },
  { "id": "B004", "typ": "RS",  "ein": ["I1", "B003"] },
  { "id": "Q1",   "typ": "Q",   "ein": ["B004"] }
] }
```

- `typ`: AND, NAND, OR, NOR (je bis 4 Eingänge), XOR (2), NOT (1), RS (`ein` = `[Setzen, Rücksetzen]`; Rücksetzen hat Vorrang), Q (Ausgang, 1 Quelle), M (Merker, 1 Quelle, `id` M1–M7, jede höchstens einmal; reicht das Signal durch, ist aber kein Ausgang der Aufgabe) und I (Eingangsbaustein). Dazu mit `zeitbausteine: true` (in der Aufgabe, nicht in der Schaltung) die Zeitbausteine EAV, WOCHE, JAHR, KOMFORT, TAKT, ZUFALL und TREPPE mit `par` (`zeit.md`). Sondermerker gibt es nicht.
- `ein` nennt die Quellen je Pin: einen Eingang der Aufgabe (`I1`), einen Baustein (`B004`) einen Ausgang (`Q1`) oder einen Merker (`M1`). Jede Rückführung (Schleife) muss wie bei LOGO! über einen Ausgang oder Merker laufen; ein Baustein, der direkt oder über andere Gatter seinen eigenen Ausgang liest, macht die Schaltung ungültig, und Editor und Werkzeuge weisen sie ab. `null` oder fehlend heißt unbeschaltet; ein unbeschalteter Pin wirkt wie bei LOGO! nicht mit (er zählt mit dem neutralen Wert: AND/NAND 1, OR/NOR/XOR 0).
- Ein Eingangsbaustein `{ "id": "E1", "typ": "I", "eingang": "I1" }` steht für einen Eingang der Aufgabe. Er darf in deinen Dateien mehrfach vorkommen (im Editor liegt jede Nummer nur einmal), und eine Quelle darf ihn oder direkt die Eingangs-Id nennen. Nennt er einen Eingang, den die Aufgabe nicht hat, ist das in deinen Schaltungen ein Fehler; Lernende dürfen solche Ein- und Ausgänge legen, die Bewertung betätigt sie nie bzw. beachtet sie nicht.
- Jeder Ausgang kommt höchstens einmal vor, mit der `id` des Ausgangs (`Q1`). Ein Ausgang der Aufgabe, der in der Schaltung fehlt, bleibt 0.
- Negation: `"neg_ein": [Pinnummern ab 1]` negiert Eingangspins, `"neg_aus": true` den Ausgang des Bausteins. Die Negation eines unbeschalteten Pins wirkt nicht; sie bleibt gespeichert und wirkt, sobald der Pin beschaltet wird. Beim RS bleibt der gespeicherte Zustand der unnegierte; ein negierter RS-Ausgang zeigt beim Einschalten 1.
- `x`, `y` (Lage im Editor) und `beschreibung` sind erlaubt und für die Bewertung ohne Bedeutung.

## Entwurf für den Editor

Der `entwurf` von `elektro_logik_editor` und `elektro_logik_editor_aendern` hat den Aufbau der Logikaufgabe, meist nur mit `titel`, `aufgabentext`, `eingaenge`, `ausgaenge`, `ausgangsstellung`, `musterloesung` und `anzeige` (dazu `vorgabe_gesperrt`, wenn die Lehrkraft die Ausgangsstellung sperren will). Positionen darfst du weglassen; der Editor ordnet die Bausteine an. `anzeige` zeigt der Editor als Häkchen, die die Lehrkraft ändern kann; im fertigen Stand gelten ihre Häkchen, du übernimmst sie unverändert. Sonst fügt der Editor nichts Fachliches hinzu: Anforderungen und Gegenproben ergänzt du danach selbst.

## Ausdrücke der Anforderungen

Namen sind die Id oder das Gerätekennzeichen eines Eingangs oder Ausgangs (`S1`, `M1`). Ein Eingang steht für „betätigt“ (Schalter: „eingeschaltet“), ein Ausgang für seinen Wert nach dem Schritt.

- Funktionen: `vorher(X)` (Wert vor dem Schritt), `steigt(X)` (war 0, ist 1), `faellt(X)`.
- Operatoren nach fallender Bindung: `nicht`, `und`, `oder`, `->`. Klammern und die Werte `0`, `1`, `wahr`, `falsch` sind erlaubt.
- Beispiel: `S1 und nicht S3 und nicht S0 -> M1` heißt „wird S1 betätigt, ohne dass S3 oder S0 betätigt sind, läuft M1“.

## Simulationsmodell

Das Modell bestimmt, was eine Anforderung aussagen kann.

- Ein **Zustand** ist die Stellung aller Eingänge plus der Wert jedes Bausteins. Ein **Schritt** wechselt genau einen Eingang; danach rechnet der Kern bis zum Ruhezustand durch. Gleichzeitige Wechsel prüft er nicht.
- **Einschalten** zählt als Schritt aus „Anlage aus“ (alle Ausgänge 0). Läuft ein Antrieb beim Einschalten an, ist das ein `steigt(…)`. Taster stehen dabei in Ruhestellung, Schalter in jeder möglichen Stellung.
- Die Erkundung durchläuft **jeden erreichbaren Zustand** und meldet je Verletzung einen kürzesten Ablauf. Deshalb findet sie auch ein Flipflop, das nur nach einem bestimmten Ablauf gesetzt bleibt.
- **Schwingt** eine Schaltung (kommt nicht zur Ruhe), endet die Erkundung dort: 0 Punkte, der Bericht nennt die schwingenden Bausteine.
- `art` einer Anforderung: `immer` (gilt beim Einschalten und nach jedem Schritt), `erreichbar` (mindestens ein erreichbarer Zustand erfüllt den Ausdruck) oder `zeitablauf`. Mit Zeitbausteinen ist auch der Ablauf einer Zeit und jedes Schalten einer Uhr ein Schritt, ohne Sekunden, und `erreichbar` gibt es nicht (`zeit.md`).
