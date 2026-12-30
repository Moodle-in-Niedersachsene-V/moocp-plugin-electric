# Format der Stromlaufplanaufgabe

Jedes Werkzeug `elektro_stromlaufplan_…` nimmt die Stromlaufplanaufgabe als JSON-Objekt im Parameter `aufgabe` und gibt sie als JSON-Text zurück. Gib sie **vollständig** weiter, wie du sie bekommen hast, auch Positionen, Leitungen mit ihren Punkten, Versatz der Beschriftungen (`lage`) und Felder, die du nicht kennst: Der Editor und die Werkzeuge verlieren sonst, was die Lehrkraft gezeichnet hat.

Eine vollständige Aufgabe (die Selbsthaltung mit Meldeleuchte; Leitungen mit `von`/`nach`, wie du sie schreibst):

```json
{
  "titel": "Motorsteuerung mit Selbsthaltung",
  "aufgabentext": "Der Drehstrommotor M1 wird über das Schütz Q1 mit S1 ein- und mit S0 ausgeschaltet; Q1 hält sich selbst. P1 leuchtet, solange Q1 angezogen ist. Das Motorschutzrelais F2 schaltet bei Überlast die Steuerung ab.",
  "betriebsmittel": [
    { "kennzeichen": "S0", "art": "taster", "text": "Aus" },
    { "kennzeichen": "S1", "art": "taster", "text": "Ein" },
    { "kennzeichen": "F2", "art": "motorschutzrelais", "text": "Motorschutzrelais" },
    { "kennzeichen": "Q1", "art": "schuetz", "text": "Motorschütz" },
    { "kennzeichen": "P1", "art": "leuchte", "text": "Betrieb", "anlaufschutz": false },
    { "kennzeichen": "M1", "art": "motor3", "text": "Motor", "anlaufschutz": false }
  ],
  "anforderungen": [
    { "id": "laeuft", "art": "erreichbar", "ausdruck": "rechts(M1)", "punkte": 0, "kategorie": "funktion", "text": "Der Motor M1 kann laufen." },
    { "id": "einschalten", "art": "immer", "ausdruck": "S1 und nicht S0 und nicht F2 -> Q1", "punkte": 2, "kategorie": "funktion", "setzt_voraus": ["laeuft", "ausschalten"], "text": "Mit S1 wird Q1 eingeschaltet, wenn S0 nicht gedrückt und F2 nicht ausgelöst ist." },
    { "id": "selbsthaltung", "art": "immer", "ausdruck": "vorher(Q1) und nicht S0 und nicht F2 -> Q1", "punkte": 3, "kategorie": "funktion", "setzt_voraus": ["einschalten"], "text": "Q1 bleibt eingeschaltet, wenn S1 losgelassen wird." },
    { "id": "ausschalten", "art": "immer", "ausdruck": "(S0 oder F2) -> nicht Q1", "punkte": 3, "kategorie": "sicherheit", "setzt_voraus": ["laeuft"], "text": "Mit S0 und beim Auslösen von F2 fällt Q1 ab." },
    { "id": "motor", "art": "immer", "ausdruck": "Q1 -> rechts(M1)", "punkte": 1, "kategorie": "funktion", "setzt_voraus": ["laeuft"], "text": "Bei angezogenem Q1 läuft der Motor rechts." },
    { "id": "meldung", "art": "immer", "ausdruck": "(nicht Q1 oder P1) und (nicht P1 oder Q1)", "punkte": 1, "kategorie": "funktion", "setzt_voraus": ["laeuft"], "text": "P1 leuchtet genau dann, wenn Q1 angezogen ist." },
    { "id": "aus_oeffner", "art": "immer", "ausdruck": "oeffner(S0)", "punkte": 1, "kategorie": "sicherheit", "setzt_voraus": ["laeuft"], "text": "Der Aus-Taster S0 ist ein Öffner." },
    { "id": "motor_nur_mit_schuetz", "art": "immer", "ausdruck": "spannung(M1) -> Q1", "punkte": 2, "kategorie": "sicherheit", "setzt_voraus": ["laeuft"], "text": "Der Motor hat nur bei angezogenem Q1 Spannung." },
    { "id": "nur_auf_befehl", "art": "immer", "ausdruck": "nicht Q1 oder S1 oder vorher(Q1)", "punkte": 2, "kategorie": "sicherheit", "setzt_voraus": ["laeuft"], "text": "Q1 zieht nur auf Befehl von S1 an und bleibt nur durch seine Selbsthaltung angezogen." },
    { "id": "kein_kurzschluss", "art": "immer", "ausdruck": "nicht kurzschluss", "punkte": 1, "kategorie": "sicherheit", "setzt_voraus": ["einschalten"], "text": "Es entsteht kein Kurzschluss." },
    { "id": "form_absicherung", "art": "form", "regel": "absicherung", "punkte": 2, "setzt_voraus": ["einschalten"], "text": "Hauptstromkreis und Steuerstromkreis sind abgesichert." },
    { "id": "form_kennzeichen", "art": "form", "regel": "kennzeichen", "punkte": 3, "setzt_voraus": ["einschalten"], "text": "Die Betriebsmittelkennzeichen entsprechen der Norm." },
    { "id": "form_anschluesse", "art": "form", "regel": "anschluesse", "punkte": 3, "setzt_voraus": ["einschalten"], "text": "Die Anschlüsse sind nach der Norm bezeichnet." },
    { "id": "form_geraete", "art": "form", "regel": "geraeteart", "punkte": 1, "setzt_voraus": ["einschalten"], "text": "Als Motorschutz ist das geforderte Gerät eingebaut." }
  ],
  "beschriftung": { "kennzeichen": "auswahlliste", "anschluesse": "freitext", "strompfade": "automatisch" },
  "vorgabe_gesperrt": false,
  "anzeige": { "feedback": true, "musterloesung": false, "export": false, "zwischenablage": true },
  "ausgangsstellung": {
    "bauteile": [
      { "id": "B1", "typ": "schiene", "x": 40, "y": 40, "leiter": "L1", "laenge": 420 },
      { "id": "B2", "typ": "schiene", "x": 40, "y": 60, "leiter": "L2", "laenge": 100 },
      { "id": "B3", "typ": "schiene", "x": 40, "y": 80, "leiter": "L3", "laenge": 100 },
      { "id": "B4", "typ": "schiene", "x": 200, "y": 560, "leiter": "N", "laenge": 260 }
    ],
    "leitungen": []
  },
  "musterloesung": {
    "bauteile": [
      { "id": "B1", "typ": "schiene", "x": 40, "y": 40, "leiter": "L1", "laenge": 420 },
      { "id": "B2", "typ": "schiene", "x": 40, "y": 60, "leiter": "L2", "laenge": 100 },
      { "id": "B3", "typ": "schiene", "x": 40, "y": 80, "leiter": "L3", "laenge": 100 },
      { "id": "B4", "typ": "schiene", "x": 200, "y": 560, "leiter": "N", "laenge": 260 },
      { "id": "B5", "typ": "motorschutzschalter", "x": 60, "y": 120, "bmk": "Q2", "anschluesse": { "o1": "1", "u1": "2", "o2": "3", "u2": "4", "o3": "5", "u3": "6" } },
      { "id": "B6", "typ": "hauptkontakt3", "x": 60, "y": 200, "bmk": "Q1", "anschluesse": { "o1": "1", "u1": "2", "o2": "3", "u2": "4", "o3": "5", "u3": "6" } },
      { "id": "B7", "typ": "motorschutzrelais", "x": 60, "y": 280, "bmk": "F2", "anschluesse": { "o1": "1", "u1": "2", "o2": "3", "u2": "4", "o3": "5", "u3": "6" } },
      { "id": "B8", "typ": "motor3", "x": 60, "y": 360, "bmk": "M1", "text": "Motor" },
      { "id": "B9", "typ": "ls1", "x": 220, "y": 120, "bmk": "F1", "text": "Steuersicherung", "anschluesse": { "o1": "1", "u1": "2" } },
      { "id": "B10", "typ": "oeffner", "x": 300, "y": 200, "bmk": "F2", "anschluesse": { "o": "95", "u": "96" } },
      { "id": "B11", "typ": "taster_oe", "x": 300, "y": 280, "bmk": "S0", "text": "Aus", "anschluesse": { "o": "11", "u": "12" } },
      { "id": "B12", "typ": "taster_s", "x": 300, "y": 360, "bmk": "S1", "text": "Ein", "anschluesse": { "o": "13", "u": "14" } },
      { "id": "B13", "typ": "schliesser", "x": 360, "y": 360, "bmk": "Q1", "anschluesse": { "o": "13", "u": "14" } },
      { "id": "B14", "typ": "spule", "x": 300, "y": 440, "bmk": "Q1", "text": "Motorschütz", "anschluesse": { "o": "A1", "u": "A2" } },
      { "id": "B15", "typ": "schliesser", "x": 420, "y": 360, "bmk": "Q1", "anschluesse": { "o": "23", "u": "24" } },
      { "id": "B16", "typ": "leuchte", "x": 420, "y": 440, "bmk": "P1", "text": "Betrieb" }
    ],
    "leitungen": [
      { "id": "W1", "von": "B1", "nach": "B5.o1" },
      { "id": "W2", "von": "B2", "nach": "B5.o2" },
      { "id": "W3", "von": "B3", "nach": "B5.o3" },
      { "id": "W4", "von": "B5.u1", "nach": "B6.o1" },
      { "id": "W5", "von": "B5.u2", "nach": "B6.o2" },
      { "id": "W6", "von": "B5.u3", "nach": "B6.o3" },
      { "id": "W7", "von": "B6.u1", "nach": "B7.o1" },
      { "id": "W8", "von": "B6.u2", "nach": "B7.o2" },
      { "id": "W9", "von": "B6.u3", "nach": "B7.o3" },
      { "id": "W10", "von": "B7.u1", "nach": "B8.u1" },
      { "id": "W11", "von": "B7.u2", "nach": "B8.v1" },
      { "id": "W12", "von": "B7.u3", "nach": "B8.w1" },
      { "id": "W13", "von": "B1", "nach": "B9.o1" },
      { "id": "W14", "von": "B9.u1", "nach": "B10.o" },
      { "id": "W15", "von": "B9.u1", "nach": "B15.o" },
      { "id": "W16", "von": "B10.u", "nach": "B11.o" },
      { "id": "W17", "von": "B11.u", "nach": "B12.o" },
      { "id": "W18", "von": "B11.u", "nach": "B13.o" },
      { "id": "W19", "von": "B12.u", "nach": "B14.o" },
      { "id": "W20", "von": "B13.u", "nach": "B14.o" },
      { "id": "W21", "von": "B14.u", "nach": "B4" },
      { "id": "W22", "von": "B15.u", "nach": "B16.o" },
      { "id": "W23", "von": "B16.u", "nach": "B4" }
    ]
  },
  "gegenproben": []
}
```

## Felder der Aufgabe

- `titel`, `aufgabentext`: Der `aufgabentext` ist die Notiz, aus der der Text über dem Editor entsteht: was die Anlage tun soll. Reiner Text ohne HTML und Markdown; eine Leerzeile (`\n\n`) trennt Absätze, ein einzelner Umbruch beginnt eine neue Zeile. Lernende lesen den Text in Moodle (Fragetext bzw. Seitentext); ein Technologieschema als Bild steht nur dort (eigenes HTML über den Parameter `aufgabentext`).
- `betriebsmittel`: jedes Betriebsmittel, das eine Anforderung nennt, mit `kennzeichen`, `art` und optional `text` (kurze Bedeutung für Lernende, etwa „Aus“, „Rechtslauf“), `auch_zulaessig` (Liste weiterer Arten, die unter diesem Kennzeichen ebenso richtig sind, siehe unten), `zeit` (Sollzeit eines Zeitrelais in Sekunden) und `anlaufschutz` (nur `false`, siehe `anforderungen.md`). Die Liste legt fest, was die Bewertung betätigt und beobachtet; ein Plan wird nach ihr bewertet, nicht nach der Musterlösung. Jedes Kennzeichen kommt einmal vor und lässt sich in Ausdrücken schreiben (ein Buchstabe mit Ziffern, davor darf eine Anlagenziffer stehen: `Q1`, `1Q1`); `kurzschluss` ist reserviert. Der Editor legt keine Betriebsmittel an: Du trägst sie ein, die Lehrkraft ändert dort nur ihre Texte und kreuzt weitere zulässige Arten an.
- `anforderungen`: siehe `anforderungen.md`. Je Zeile `id`, `art` (`immer`, `erreichbar`, `zeitablauf` oder `form`), bei Verhalten `ausdruck`, bei Form `regel`, `punkte`, optional `kategorie` (`funktion` oder `sicherheit`, nur zur Gruppierung der Rückmeldung), `setzt_voraus` und `text`.
- `beschriftung`: wie Lernende beschriften. `kennzeichen` `automatisch` (der Editor schlägt vor), `auswahlliste` (Buchstabe und Zahl zur Wahl, auch falsche Buchstaben) oder `freitext`; `anschluesse` `automatisch` oder `freitext`; `strompfade` `automatisch` (der Editor nummeriert, nichts wird gespeichert) oder `von_hand`. Ohne Angabe gilt `freitext`, `freitext`, `automatisch`; unbekannte Werte zählen wie die fehlende Angabe.
- `zeitbausteine` (`true` oder `false`, ohne Angabe `false`): Programme der LOGO! dürfen Zeitbausteine enthalten (`zeit.md`).
- `vorgabe_gesperrt` (`true` oder `false`, ohne Angabe `false`): Lernende können Bauteile und Leitungen der Vorgabe nicht verschieben, drehen, löschen oder umbeschriften, aber neue Leitungen daran anschließen. Bei einer LOGO! der Vorgabe bleibt das Programm änderbar; in ihrer Zuordnungsliste sind die ausgefüllten Felder fest, leere füllen Lernende, und sie dürfen Zeilen ergänzen. Im Editor heißt das Häkchen „Vorgabe sperren“. Die Bewertung liest es nie.
- `anzeige`: `feedback` („Lösung prüfen“), `musterloesung`, `export` (Speichern und Öffnen als Datei), `zwischenablage`, jeder `true` oder `false`. Fehlt einer der ersten drei, meldet `elektro_stromlaufplan_pruefen` ihn; trag alle vier ein. Dazu der freiwillige Schalter `vollbild` (nur im Element wirksam; setz ihn nur, wenn die Lehrkraft ihn will).
- `ausgangsstellung`: die Vorgabe, mit der Lernende beginnen, meist nur die Schienen, auch leer (`{ "bauteile": [], "leitungen": [] }`) oder mit einem vorbereiteten Hauptstromkreis. Sie darf keine Punkte bringen.
- `musterloesung`: ein richtiger Plan; er muss die volle Punktzahl erreichen und darf gegen keine Formregel verstoßen, auch gegen keine, die die Aufgabe nicht bewertet (`motorschutz`, `geraeteart` und `zuordnung` nur, wenn die Aufgabe sie bewertet). Bei mehreren zulässigen Arten zeigt sie die, die die Lehrkraft gewählt hat.
- `gegenproben`: je `name`, `schaltung` (ein Plan) und optional `punkte` (die Soll-Punkte der Lehrkraft); siehe `anforderungen.md`. Der Editor bearbeitet sie nicht.

### Arten der Betriebsmittel

| `art` | Hauptsymbol im Plan (`typ`) | Kennbuchstabe | Der Name im Ausdruck heißt |
|---|---|---|---|
| `taster` | `taster_s`, `taster_oe` | S | betätigt (gedrückt) |
| `schalter` | `schalter_s`, `schalter_oe` | S | betätigt (eingeschaltet, rastet) |
| `not_halt` | `nothalt_oe` (siehe unten) | S | betätigt (gedrückt, rastet) |
| `grenztaster` | `grenztaster_s`, `grenztaster_oe` | B | betätigt |
| `naeherungsschalter` | `naeherung_s`, `naeherung_oe` | B | betätigt |
| `sicherung` | `sicherung1`, `sicherung3` | F | ausgelöst |
| `leitungsschutzschalter` | `ls1`, `ls3` | F | ausgelöst |
| `motorschutzschalter` | `motorschutzschalter` | Q oder F | ausgelöst |
| `motorschutzrelais` | `motorschutzrelais` | F | ausgelöst |
| `schuetz` | `spule` | Q, als Hilfsschütz K | angezogen |
| `zeitrelais_anzug` | `spule_anzug` | K | angezogen (Kontakte umgeschaltet) |
| `zeitrelais_abfall` | `spule_abfall` | K | angezogen |
| `leuchte` | `leuchte` | P (Meldeleuchte), E (Beleuchtung) | leuchtet |
| `motor3` | `motor3` | M | läuft |
| `motor6` | `motor6` | M | läuft |
| `logo` | `logo` | K oder A | nichts: Eine Anforderung kann sie nicht nennen. Nur nötig, wenn sie ein bestimmtes Kennzeichen tragen soll. |

Ein Betriebsmittel der Aufgabe zählt im Plan nur, wenn dort ein Hauptsymbol mit seinem Kennzeichen steht, dessen Art `art` ist, in `auch_zulaessig` steht oder, bei Schutzorganen, eine Schutzfunktion mit `art` teilt; sonst fehlt es (es wirkt nie, und jede Anforderung, die es nennt, ist verletzt), und der Bericht sagt es („S1 ist in der Aufgabe ein Taster, im Plan ein Schalter“). Nennt eine Anforderung ein Schutzorgan, muss die Aufgabe sagen, was ein solches anderes Gerät wert ist: mit `auch_zulaessig` oder mit der Formregel `geraeteart` (`anforderungen.md`, „Schutzorgane in der Aufgabe“).

`auch_zulaessig` verbindet nur Arten, die die Bewertung gleich betätigt und beobachtet: die vier Schutzorgane untereinander (`sicherung`, `leitungsschutzschalter`, `motorschutzschalter`, `motorschutzrelais`) sowie `grenztaster` und `naeherungsschalter`. Jede andere Verbindung, etwa Taster und Schalter, weist `elektro_stromlaufplan_pruefen` mit dem Grund ab. Beispiel: `{ "kennzeichen": "F2", "art": "motorschutzrelais", "auch_zulaessig": ["motorschutzschalter"] }`.

## Plan

Ein Plan (`ausgangsstellung`, `musterloesung`, `gegenproben[].schaltung`) ist `{ "bauteile": [ … ], "leitungen": [ … ] }`, bei Strompfadnummern von Hand dazu `"strompfade": [ { "x": 300, "nr": "2" } ]` (Lage über dem Zweig und Nummer als Text; auf der Stufe `automatisch` gibt es das Feld nicht).

### Bauteile

- `id`: Kennung im Plan (Buchstaben, Ziffern, `_`, `-`), eindeutig. Das Kennzeichen ist sie nicht.
- `typ`: einer aus der Tabelle unten.
- `x`, `y`: Lage auf dem 10-Pixel-Raster, immer angeben (der Editor ordnet nichts selbst an). Bezugspunkt ist der erste Anschluss des ungedrehten Symbols: bei Symbolen mit `o`/`u` der obere Anschluss, bei mehrpoligen `o1`.
- `dreh`: 0, 90, 180 oder 270 (Grad im Uhrzeigersinn), ohne Angabe 0. Eine Schiene wird nicht gedreht.
- `bmk`: das Betriebsmittelkennzeichen. Alle Symbole mit demselben Kennzeichen sind **ein** Betriebsmittel und schalten zusammen: die Spule `Q1` mit den Kontakten `Q1`, die Hauptstrombahnen von `F2` mit dem Öffner `F2` 95-96. Wirklinien zwischen getrennten Symbolen gibt es nicht. Mehrere Hauptsymbole unter einem Kennzeichen sind nur bei Hand- und Sensorbetätigung erlaubt (zwei Kontakte von S1 für eine Tasterverriegelung); zwei Spulen `Q1` oder Spule und Taster unter einem Kennzeichen machen den Plan ungültig. Ein führendes „-“ (`-Q1`) wird überlesen.
- `text`: freier Text am Bauteil („Steuersicherung“); er wird nie bewertet.
- `anschluesse`: je Anschlussschlüssel die Anschlussbezeichnung als Text (`{ "o": "13", "u": "14" }`). Die Schlüssel kommen aus der Tabelle, die Bezeichnungen schreibt die Musterlösung nach Norm.
- `lage`: Versatz verschobener Beschriftungen (`{ "bmk": [-30, 0] }`); vom Editor, nicht von dir.
- `zeit`: nur an `spule_anzug` und `spule_abfall`, Sekunden größer 0.
- `leiter` (`L1`, `L2`, `L3`, `N`, `PE`) und `laenge`: nur an `schiene`. Eine Schiene liegt waagerecht von `x` bis `x + laenge` auf der Höhe `y`.
- `inneres` und `zuordnung`: nur an `logo`, siehe „LOGO!“ unten.
- `fest`: schreibt der Editor bei gesperrter Vorgabe in den Stand der Lernenden; nie von dir.

| `typ` | Anschlüsse | Bezeichnung nach Norm |
|---|---|---|
| `schiene` | keine; eine Leitung nennt sie mit ihrer `id` | – |
| `sicherung1`, `ls1` | `o1`, `u1` | 1-2 |
| `sicherung3`, `ls3`, `motorschutzschalter`, `motorschutzrelais`, `hauptkontakt3` | `o1`, `u1`, `o2`, `u2`, `o3`, `u3` (Pole im Abstand 20 nach rechts) | 1-2, 3-4, 5-6 |
| `schliesser`, `oeffner` (Kontakt eines Schützes, Zeitrelais oder Schutzorgans) | `o`, `u` | Schließer x3-x4, Öffner x1-x2 mit Ordnungsziffer x, je Betriebsmittel eine andere (13-14 und 23-24); am Motorschutzrelais Öffner 95-96, Schließer 97-98 |
| `schliesser_anzug`, `oeffner_anzug`, `schliesser_abfall`, `oeffner_abfall` | `o`, `u` | Schließer x7-x8, Öffner x5-x6 (17-18, 15-16) |
| `taster_s`, `taster_oe`, `schalter_s`, `schalter_oe`, `nothalt_oe`, `grenztaster_s`, `grenztaster_oe`, `naeherung_s`, `naeherung_oe` | `o`, `u` | wie Hilfskontakte; ohne Ordnungsziffer (3-4, 1-2) ist bei höchstens einem Symbol des Betriebsmittels auch richtig |
| `spule`, `spule_anzug`, `spule_abfall` | `o`, `u` | A1-A2 |
| `leuchte` | `o`, `u` | wird nicht geprüft |
| `motor3` | `u1`, `v1`, `w1` oben | fest am Symbol (U1 V1 W1) |
| `motor6` | `u1`, `v1`, `w1` oben, `w2`, `u2`, `v2` 80 tiefer (Reihenfolge am Klemmbrett) | fest am Symbol |
| `text` | keine | freier Hinweis („Rechtslauf“), wird nie bewertet |
| `logo` | oben (`y` 0): `l1` (x 0), `n` (20), `i1` bis `i8` (60, 80 … 200); unten (`y` 140): `q11`, `q12` (0, 20), `q21`, `q22` (60, 80), `q31`, `q32` (120, 140), `q41`, `q42` (180, 200) | fest am Symbol (L1 N I1–I8, Q1–Q4 mit 1 und 2); kein `anschluesse`, kein `dreh` |

Ein Not-Halt ist immer ein Öffner (`nothalt_oe`), damit ein Drahtbruch ihn auslöst; der Editor bietet keinen Schließer an, und du zeichnest keinen. Ein älterer Plan kann noch `nothalt_s` enthalten; er öffnet und wird bewertet wie bisher.

Welcher Anschluss die kleinere Nummer trägt, prüft die Formregel nicht. Symbole mit `o`/`u` sind 40 Pixel hoch.

**Motorschutzrelais und Motorschutzschalter** sind zwei verschiedene Bauteile. Das Motorschutzrelais (`motorschutzrelais`) liegt mit drei Strombahnen im Hauptstromkreis, die immer leiten; es wirkt nur über seine Hilfskontakte im Steuerstromkreis, die du als eigene Symbole `oeffner` (95-96, öffnet beim Auslösen) und `schliesser` (97-98, schließt beim Auslösen) mit seinem Kennzeichen zeichnest. Ohne den Öffner 95-96 im Steuerstromkreis bewirkt sein Auslösen nichts. Es löst bei einem Kurzschluss nicht aus und zählt für die Formregel Absicherung nicht als Schutzorgan. Der Motorschutzschalter (`motorschutzschalter`) trennt selbst im Hauptstromkreis, löst auch bei Kurzschluss aus und braucht keinen Kontakt im Steuerstromkreis; zeichnet jemand einen Hilfskontakt dazu, folgt er den Hauptkontakten (ein Schließer 13-14 ist zu, solange der Schalter eingeschaltet ist). Sicherung und Leitungsschutzschalter verhalten sich ebenso.

### LOGO!

```json
{ "id": "B10", "typ": "logo", "x": 300, "y": 240, "bmk": "K1",
  "inneres": { "bloecke": [
    { "id": "B001", "typ": "OR",  "ein": ["I1", "Q1"] },
    { "id": "B002", "typ": "AND", "ein": ["B001", "I2"] },
    { "id": "Q1",   "typ": "Q",   "ein": ["B002"] } ] },
  "zuordnung": [
    { "adresse": "I1", "bmk": "S1", "verhalten": "schliesser", "kommentar": "Ein" },
    { "adresse": "I2", "bmk": "S0", "verhalten": "oeffner", "kommentar": "Aus" },
    { "adresse": "Q1", "bmk": "Q1", "kommentar": "Motorschütz" } ] }
```

- `inneres` ist das Programm, eine Schaltung im Format der Logikaufgabe (Skill `elektro-logikaufgabe`, `references/format.md`, „Schaltung“): Bausteine AND, NAND, OR, NOR, XOR, NOT, RS, M, Q und I; Quellen `I1`–`I8`, Bausteine, Ausgänge `Q1`–`Q4` und Merker; mit `zeitbausteine: true` in der Aufgabe auch die Zeitbausteine mit `par` (`zeit.md`), ohne das Feld sind sie unbekannt. Fehlt es, ist das Programm leer und alle Ausgänge bleiben 0. `x` und `y` der Bausteine brauchst du nicht. Ein Eingang ist 1, wenn an seiner Klemme Spannung liegt, auch wenn dort ein Öffner angeschlossen ist (im Beispiel ist I2 bei nicht gedrücktem S0 also 1).
- `zuordnung`: je Zeile `adresse` (`I1`–`I8`, `Q1`–`Q4`), `bmk` (Kennzeichen eines Betriebsmittels im Plan), bei Eingängen `verhalten` (`schliesser` oder `oeffner`) und `kommentar` (höchstens 500 Zeichen). Mehrere Geräte an einer Klemme sind mehrere Zeilen mit derselben Adresse; höchstens 64 Zeilen.
- In Leitungen heißen die Klemmen wie in der Tabelle, etwa `"B10.i1"` oder `"B10.q11"`. Ein Ausgang ist ein potentialfreier Schließer zwischen seinen zwei Klemmen: Die eine legst du an den Außenleiter, von der anderen geht es zur Spule.
- Das Symbol ist zwischen den äußeren Klemmen 200 Pixel breit: Lass ihm in der Spaltenkonvention die Spalten daneben frei.

### Lage: Spaltenkonvention

Positionen schreibst du nach diesem Raster, dann liegen die Bauteile wie in einem Lehrbuchplan, die Leitungen bleiben kurz, und jeder Zweig wird ein eigener Strompfad:

- **Schienen oben:** L1 bei `y` 40, L2 bei 60, L3 bei 80, alle ab `x` 40; L1 reicht über den Steuerstromkreis. N (und PE) unten, etwa 40 Pixel unter dem untersten Bauteil (im Beispiel `y` 560).
- **Hauptstromkreis links:** die dreipoligen Symbole in einer Spalte bei `x` 60 (ihre Pole liegen bei 60, 80, 100), untereinander bei `y` 120, 200, 280, 360: je Symbol 40 Pixel, dazwischen 40 Pixel für die Leitung. Der Motor steht unten in derselben Spalte.
- **Steuerstromkreis rechts daneben:** je Strompfad eine Spalte, mindestens 60 Pixel auseinander (im Beispiel 220, 300, 360, 420), damit die Beschriftungen Platz haben; in jeder Spalte die Zeilen 120, 200, 280 … wie links. Ein paralleler Zweig (der Selbsthaltekontakt neben dem Ein-Taster) bekommt eine eigene Spalte in derselben Zeile; die Spule steht darunter in der Spalte des Zweigs, in den er zurückführt.
- Strompfade zählt der Kern nur aus den Lagen: Bauteile, deren Anschlüsse waagerecht übereinander liegen, sind ein Zweig, von links nach rechts gezählt. Ein um 90 Grad gedrehtes Bauteil kann zwei Spalten zu einem Zweig verbinden.

### Leitungen

Du schreibst eine Leitung mit ihren Enden: `{ "id": "W14", "von": "B9.u1", "nach": "B10.o" }`. Ein Ende ist `"<Bauteil-Id>.<Anschluss>"`, die `id` einer Schiene (`"B1"`, Anschluss an die Schiene) oder die `id` einer anderen Leitung (Abzweig von ihr). Eine Abzweigung schreibst du als zweite Leitung vom selben Anschluss (W14 und W15 im Beispiel). Ein Anschluss nimmt so viele Abzweige, wie am Raster Platz ist; findet der Editor für eine Leitung keinen Weg, lässt er sie an einer schon verlegten Leitung desselben Anschlusses enden. Lässt sich ein Plan trotzdem nicht laden, nennen `elektro_stromlaufplan_pruefen` und die Editor-Werkzeuge die Leitung und den Grund; zeichne sie dann in zwei Teilen oder lass sie von einer anderen Leitung abzweigen (ihre `id` als Ende). Der Editor verlegt solche Leitungen beim Laden rechtwinklig und speichert danach nur noch Punkte: `{ "id": "V1", "punkte": [[60, 40], [60, 120]] }`, waagerechte und senkrechte Stücke auf dem Raster. Leitungen mit Punkten, die du gelesen hast, gibst du unverändert weiter. Für Punkte gilt: Ein Punkt verbindet sich mit einer Linie, auf der er liegt (Anschluss, Ende einer Leitung, Schiene); zwei Leitungen, die sich nur kreuzen, sind nicht verbunden.

## Entwurf für den Editor

Der `entwurf` von `elektro_stromlaufplan_editor` und `elektro_stromlaufplan_editor_aendern` hat den Aufbau der Aufgabe: `titel`, `aufgabentext`, `betriebsmittel` (immer, der Editor legt keine an), `anzeige`, `beschriftung` und, wenn du sie schon kennst, `ausgangsstellung` und `musterloesung` mit Positionen; `vorgabe_gesperrt` nur, wenn die Lehrkraft es will. Fehlende Schalter in `anzeige` zeigt der Editor als nicht gesetzte Häkchen. Die Lehrkraft ändert im Kopf des Editors Titel, Aufgabentext, die Texte und weiteren zulässigen Arten der Betriebsmittel, die Häkchen unter „Für Lernende freigeben“, die Stufen der Beschriftung und „Vorgabe sperren“; im fertigen Stand gelten ihre Werte, du übernimmst sie. Anforderungen und Gegenproben gehen durch den Editor unverändert hindurch. Der fertige Stand trägt das Merkmal `entwurf` nicht mehr.

## Simulationsmodell

Das Modell bestimmt, was eine Anforderung aussagen kann.

- Ein Verbraucher (Spule, Leuchte) ist erregt, wenn an einem Anschluss genau ein Außenleiter und am anderen genau N liegt. Ströme und Spannungen werden nicht berechnet. Zwei Verbraucher in Reihe ziehen nicht an; zwischen zwei Außenleitern oder mit PE statt N auch nicht.
- Der Drehstrommotor läuft, wenn seine Klemmen U1 V1 W1 an drei verschiedenen Außenleitern liegen; die Phasenfolge ergibt rechts oder links. Der Motor mit sechs Klemmen kennt Stern und Dreieck aus der Lage der Außenleiter an seinen Klemmen.
- **Kurzschluss**: zwei verschiedene Leiter (außer N mit PE) in einem Knoten. Ein Schutzorgan mit Kurzschlussschutz im Weg löst aus; löst keines aus, bleibt der Kurzschluss bestehen.
- Ein **Schritt** ist genau ein Ereignis: ein Taster wird gedrückt oder losgelassen, ein Schalter, Not-Halt oder Sensor umgeschaltet, ein Schutzorgan der Aufgabe ausgelöst oder zurückgesetzt, oder die Zeit eines Zeitrelais läuft ab. Danach schalten alle Spulen aus derselben Stellung gemeinsam, bis nichts mehr schaltet (Ausnahme: Wettlauf). Zieht dabei ein Schütz an, während ein anderes abfällt, prüft der Kern den Augenblick, in dem beide zu sind, auf Kurzschluss.
- **Wettlauf**: Mehrere Geräte schalten im selben Schritt, und das Schalten des einen nimmt einem anderen den Grund. Dann verfolgt die Simulation jede Möglichkeit bis zu ihrem Endstand: Jedes schaltet einmal zuerst, und einmal schalten alle im selben Augenblick. Eine `immer`-Anforderung („immer“, „nie“) gilt nur, wenn sie bei jedem Endstand gilt; für `erreichbar` genügt einer. Von den Augenblicken dazwischen zählt nur ein Kurzschluss. Das Gegenbeispiel nennt, was zuerst schaltet („… → Q2 zieht zuerst an“). Schalten in einem Schritt so viele Geräte um die Wette, dass es mehr als 1000 mögliche Zustände gibt, ist der Plan zu groß zum Prüfen und bekommt keine Punkte.
- **Einschalten**: Taster losgelassen, Schutzorgane eingeschaltet, Schalter, Not-Halt und Sensoren in jeder Stellung.
- Die **LOGO!** arbeitet, wenn an L1 genau ein Außenleiter und an N genau N liegt; ein Eingang ist dann 1, wenn an ihm genau ein Außenleiter liegt. Ein Ausgang, der 1 ist, schließt seinen Kontakt im selben Augenblick, in dem die Spulen schalten, auch in der Überlappungsprobe. Ohne Versorgung sind alle Ausgänge 0, und das Programm vergisst seinen Zustand. Für die Formregeln ist ihre Versorgung ein Verbraucher (Absicherung); einen Strompfad bildet sie nicht.
- **Zeit** ist in `immer` und `erreichbar` ein Ereignis wie ein Tastendruck, ohne Sekunden. Zwei Zeitrelais, die zugleich laufen, laufen in beiden Reihenfolgen ab, auch wenn ihre Zeiten verschieden sind. Nur `zeitablauf` rechnet mit den wirklichen Zeiten (`zeit.md`).
- Die Erkundung durchläuft **jeden erreichbaren Zustand** und meldet je Verletzung einen kürzesten Ablauf. **Schwingt** ein Plan (Flatterschaltung; es genügt, dass er es in irgendeiner Schaltreihenfolge kann), endet sie dort: 0 Punkte, auch für die Formregeln.
- **Quellen** der Suche sind Taster, Schalter, Not-Halt, Sensoren, Schutzorgane und Zeitrelais der Aufgabe, dazu Taster, Schalter, Sensoren und Zeitrelais im Plan, die die Aufgabe nicht nennt (fremde), wenn sie etwas schalten können. Fremde Schutzorgane löst die Bewertung nicht von Hand aus, nur ein Kurzschluss. Höchstens 10 Quellen: Eine Aufgabe mit mehr weist die Prüfung ab, ein Plan mit mehr bekommt 0 Punkte mit einem Satz, was zu entfernen ist. Jede Quelle und jeder Haltekreis vervielfacht die Zustände; braucht eine Suche der Aufgabenprüfung mehr als 1000, sagt `elektro_stromlaufplan_pruefen`, die Aufgabe sei zu groß.
