# Zeitfunktionen der LOGO!

Status: ready-for-agent

## Anlass

Die Simulation der LOGO! kennt bisher keine Zeit. Sie bekommt sieben Zeitfunktionen der LOGO!: Ein-/Ausschaltverzögerung, Wochenschaltuhr, Jahresschaltuhr, Komfortschalter, asynchroner Impulsgeber, Zufallsgenerator und Treppenlichtschalter. Vorgabe des Entwicklers:

- Die Funktionen verhalten sich wie das Original. Die Fenster dürfen anders aussehen, die wesentlichen Parameter sind in den Eigenschaften einstellbar.
- Simulation und Bewertung berücksichtigen das Zeitverhalten.
- In der Simulation beider Editoren stehen Datum und Uhrzeit mit Sekunden, und man kann sie über einen Knopf neu stellen; die Simulation reagiert darauf.
- Die Uhr ist ein Gleichteil beider Editoren. Zeitrelais im Plan und Zeitbausteine der LOGO! laufen auf einer einzigen Zeitbasis.
- Schwierige Teile sind durch Tests abgesichert.

Quellen für das Verhalten: die Auszüge aus der LOGO!-Hilfe, die der Entwickler geliefert hat (unten „PDF“), und das LOGO!-Handbuch von Siemens (A5E00119092-01, Abschnitt 4.4), für die Jahresschaltuhr die Beispiele der Ausgabe A5E01248535-AA, dazu Beobachtungen des Entwicklers am Original. Mit **Annahme** markierte Sätze belegt keine dieser Quellen.

## 1. Bausteine

### Gemeinsame Regeln

- Zeiten sind ganze Millisekunden im Raster 10 ms, höchstens 99 h 59 min.
- Eine Rechenrunde: Zuerst schwingen die Verknüpfungen bei festgehaltenen Ausgängen der Zeitbausteine ein. Dann lesen alle Zeitbausteine gleichzeitig ihre Eingänge und erkennen Flanken. Das wiederholt sich bis zur Ruhe, sonst „schwingt“ die Schaltung. Zwischenwerte erzeugen so keine falschen Flanken.
- Einschalten ist ein Schritt aus lauter Nullen: Ein Trg, der schon 1 ist, zählt als steigende Flanke (am Original beobachtet).
- Zeitbausteine brechen keine Rückführung; das tun weiter nur Q und M ([ADR 0010](../../docs/adr/0010-rueckfuehrung-nur-ueber-merker-oder-ausgang.md)).
- Ein unbeschalteter Eingang eines Zeitbausteins gilt als 0.

### Tabelle

| Baustein | `typ` | Code | Eingänge | `par` |
|---|---|---|---|---|
| Ein-/Ausschaltverzögerung | `EAV` | 10 | Trg | `th`, `tl` |
| Wochenschaltuhr | `WOCHE` | 11 | keine | `nocken` (3), `impuls` |
| Jahresschaltuhr | `JAHR` | 12 | keine | `ein`, `aus`, `jaehrlich`, `monatlich`, `impuls` |
| Komfortschalter | `KOMFORT` | 13 | Trg, R | `t`, `tl`, `tv`, `tvl` |
| Asynchroner Impulsgeber | `TAKT` | 14 | En, Inv | `th`, `tl` |
| Zufallsgenerator | `ZUFALL` | 15 | En | `th`, `tl` |
| Treppenlichtschalter | `TREPPE` | 16 | Trg | `t`, `tv`, `tvl` |

`tv` ist die Vorwarnzeit T!, `tvl` die Vorwarndauer T!L.

**EAV.** Trg 0→1 startet TH; bleibt Trg 1, wird Q nach TH 1. Trg 1→0 startet TL; bleibt Trg 0, wird Q nach TL 0. Ein Wechsel vor Ablauf bricht die laufende Zeit ab. Die Zeit 0 wirkt im selben Schritt.

**ZUFALL.** Wie `EAV`; an der Flanke wird die Zeit aus 0 bis TH (oder 0 bis TL) im Raster 10 ms gezogen. Der Kern zieht aus einem übergebenen Keim, nie aus dem Zufall der Umgebung. Eine gezogene 0 bei TH oder TL über 0 wirkt nicht im selben Schritt, sondern ist sofort fällig, damit die Suche nicht vom Keim abhängt.

**TAKT.** En 0→1 beginnt mit TH (Q=1), dann TL (Q=0), und so fort. En=0: Q=0, der Takt beginnt beim nächsten En von vorn. Inv negiert nur bei En=1.

**TREPPE.** Trg 0→1: Q=1, Ta wird angehalten und auf 0 gesetzt. Trg 1→0: Ta startet. Bei T−T! ist Q für T!L aus, dann wieder ein bis T, dann aus. Eine erneute Betätigung während der Zeit (auch in der Vorwarnung) setzt Q=1 und Ta zurück; die Zeit läuft ab der nächsten fallenden Flanke neu.

**KOMFORT.** Bei Q=0 (und außerhalb einer laufenden Vorwarnung) schaltet Trg 0→1 ein, Ta startet an der steigenden Flanke. Bleibt Trg mindestens TL auf 1, gilt Dauerlicht: kein Ende, keine Vorwarnung. Sonst Vorwarnung wie beim Treppenlicht und Aus bei T. Trg 0→1 schaltet aus, solange der Baustein eingeschaltet ist (auch in der Vorwarnung, in der Q kurz 0 ist; am Original beobachtet). R=1 hat Vorrang und setzt Q und Ta zurück; danach schaltet erst eine neue Flanke wieder ein.

**WOCHE.** Drei Nocken, je mit Wochentagen, Ein-Zeit und Aus-Zeit (Minuten genau); jede Zeit darf inaktiv sein. Zur Ein-Zeit schaltet Q an den gewählten Tagen ein, zur Aus-Zeit aus. Es gilt das letzte Schaltereignis der vergangenen sieben Tage, ohne Ereignis ist Q=0. In derselben Minute gilt Nocken 3 vor 2 vor 1; hat ein Nocken dieselbe Ein- und Aus-Zeit, gilt Aus. Folge: Mo–Fr 22:00 bis 06:00 schaltet am Samstag nicht aus, weil Samstag kein gewählter Tag ist; die Hilfe zum Baustein sagt das. Überlappen sich Nocken, schaltet die erste Aus-Zeit aus (Mo 8–12 und Mo 9–10: aus ab 10); auch das steht in der Hilfe.

**JAHR.** Geschaltet wird um 00:00; der Aus-Tag gehört nicht mehr dazu. Ohne Häkchen: einmal von Datum bis Datum. Jährlich: in jedem Jahr vom Ein- bis zum Aus-Jahr, auch über Neujahr; ein Zeitraum beginnt nur, wenn er noch im Aus-Jahr endet. Monatlich schließt jährlich ein, wie im Original, wo das Häkchen „jährlich“ dann gesetzt und gesperrt ist: von Tag bis Tag in jedem Monat vom Ein- bis zum Aus-Jahr; die Monate der beiden Daten zählen nicht (im Handbuch stehen dort Platzhalter). Liegt bei einmaligem Schalten das Aus-Datum nicht nach dem Ein-Datum, schaltet die Uhr nie; ebenso monatlich bei gleichem Tag. Fehlt der Einschalttag in einem Monat, entfällt das Einschalten (Annahme); fehlt der Ausschalttag, schaltet er am 1. des Folgemonats (am Original beobachtet). Mit Impulsausgabe zählt vom Aus-Datum nur das Jahr. Bereich 2000 bis 2099.

**Impulsausgabe** beider Uhren: Q ist einen eingeschwungenen Schritt lang 1 und zur selben Uhrzeit wieder 0; das entspricht dem einen Zyklus der LOGO!. Er kommt, wenn der Einschaltzeitpunkt durch laufende Zeit erreicht oder genau eingestellt wird, nicht beim Überspringen. Auch ein Einschalten genau zum Einschaltzeitpunkt (`beginn`) gibt den Impuls.

### Gültigkeit und Vorgaben

- `TAKT`: `th` und `tl` je mindestens 100 ms. `TREPPE`, `KOMFORT`: `t` mindestens 100 ms, `tvl ≤ tv ≤ t`; `tv = 0` oder `tvl = 0` heißt keine Vorwarnung. `KOMFORT`: `tl < t`.
- Vorgabe der Vorwarnung nach der Einheit von T (Tabelle im PDF): Sekunden 990 ms und 500 ms, Minuten 15 s und 1 s, Stunden 15 min und 1 min.
- Die Einheit ist nur Anzeige. „Dieselbe Zeitbasis“ für T, T! und T!L verlangt das Original wegen seiner Zahlendarstellung; gespeichert werden Millisekunden, deshalb entfällt die Einschränkung.

### Nicht enthalten

- **Remanenz:** Die Simulation kennt keinen Netzausfall; im Plan verliert die LOGO! ohne Versorgung ihren Zustand.
- **Schutz aktiv:** sperrt am Gerät nur das Menü.
- **Zeitwerte aus anderen Bausteinen.**
- **Pause und Zeitraffer:** Uhr stellen und kurze Werte reichen.

## 2. Eine Zeitbasis

- **Laufzeit** in ms läuft nur vorwärts und treibt Zeitrelais, Verzögerungen und Impulsgeber.
- **Kalenderzeit** ist Laufzeit plus Versatz und treibt nur Wochen- und Jahresschaltuhr. „Uhr stellen“ ändert nur den Versatz; laufende Zeiten laufen ungestört weiter.
- Der Kalender rechnet in reinen Zahlen, ohne Zeitzone und Sommerzeit. Beim Start der Simulation wird einmal die Ortszeit des Rechners übernommen.
- Folgezeiten beginnen am Sollzeitpunkt des auslösenden Ereignisses, nicht am Takt. Vor jeder Bedienung, jedem Zurücksetzen und jedem Stellen der Uhr wird alles bis dahin Fällige ausgeführt; das Ergebnis hängt so nie vom Takt ab. Fristen sind ganze Millisekunden.
- Gleichzeitig Fälliges läuft nacheinander, mit Einschwingen dazwischen: erst Schaltpunkte der Uhren, dann Relais nach `k`, dann Zeitbausteine nach Platz des Bauteils im Plan und Platz im Programm. Jede solche Folge untersucht `immer` ohnehin; die Simulation zeigt also nichts, was die Bewertung nicht kennt.
- Mit LOGO! im Plan gibt es genau eine Zeitbasis und eine Anzeige, die des Plans. Die Programmanzeige (`fremdeWerte`) hat weder Uhr noch Takt.

## 3. Bewertung

### `immer`: Zeit bleibt ein Ereignis

- Je Zeitbaustein steht höchstens ein Ablauf aus, seine nächste Schwelle. Die Reihenfolge innerhalb eines Bausteins liegt fest, zwischen Bausteinen wird jede untersucht.
- Alle Wochenschaltuhren zusammen und alle Jahresschaltuhren zusammen sind je ein Vektor, dessen Übergänge aus den echten Schaltpunkten kommen (dazu gemeinsame Übergänge um 00:00). Gestartet wird in jedem Vektor.
- Das ist strenger als die Wirklichkeit und damit zulässig ([ADR 0009](../../docs/adr/0009-punkte-nur-nach-verhalten.md)).
- `erreichbar` lehnt die Aufgabenprüfung in Aufgaben mit Zeitbausteinen ab und verweist auf `zeitablauf`: Ein Zeuge aus einer zeitlich unmöglichen Reihenfolge gäbe Punkte zu Unrecht.
- **Bekannte Grenze:** Bei „wenn A dann B“ kann A allein in einer zeitlich unmöglichen Reihenfolge eintreten und zählt dann als eingetreten. Das ist bei Zeitrelais schon so.

### `zeitablauf`: ein Ablauf mit Zeitpunkten

```json
{ "id": "nachlauf", "art": "zeitablauf", "punkte": 3, "text": "…",
  "beginn": "2026-03-02T07:59:50", "ein": ["S2"],
  "ablauf": [ {"bei": 2, "ein": ["S1"]}, {"bei": 3, "aus": ["S1"]},
              {"bei": 60, "uhr": "2026-03-02T21:59:55"} ],
  "erwartet": [ {"von": 2, "bis": 62.5, "gilt": "Q1"},
                {"von": 63.5, "bis": 70, "gilt": "nicht Q1"},
                {"von": 64, "bis": 66, "gilt": "Q2", "einmal": true} ] }
```

- Zeiten sind Sekunden seit dem Einschalten im Raster 10 ms. `beginn` ist Pflicht, wenn die Aufgabe Zeitbausteine anbietet. `ein` ganz oben: beim Einschalten betätigt. `ein`/`aus` heißt betätigt/losgelassen, nicht Signal 1/0.
- `gilt` muss zu jedem Zeitpunkt in [von, bis) gelten, nachdem alles zu diesem Zeitpunkt Fällige erledigt ist. Geprüft wird am Beginn des Fensters und nach jedem Ereignis darin; das ist lückenlos.
- **Gleichzeitig Fälliges:** Der Ablauf wird in jeder Reihenfolge verfolgt, wie ein Wettlauf; jeder Zweig muss jede Erwartung erfüllen. So hängen Punkte nie vom Platz eines Bausteins ab, und das Ergebnis passt zu `immer`. Die Simulation zeigt eine dieser Reihenfolgen (Abschnitt 2).
- `einmal: true`: Ein Zustand im Fenster genügt, auch ein Zwischenzustand, in jedem Zweig ein eigener. Nur so sind Impulse prüfbar. Genau bei `von` zählt ein Zwischenzustand nur, wenn der Ausdruck vor diesem Zeitpunkt oder seitdem einmal sicher 0 war (unbestimmt reicht nicht); was bei `von` nur noch vom alten Zustand übrig ist, zählt nicht. Der eingeschwungene Zustand zählt immer.
- `von` und `bis` werden nach dem Runden auf das Raster verglichen; ein leeres Fenster ist ein Formfehler.
- Die Toleranz bestimmt die Lehrkraft durch die Lücke zwischen zwei Fenstern. `vorher`, `steigt`, `faellt` sind in `gilt` nicht erlaubt.
- Grenzen: 10 000 Zeitpunkte mit Ereignissen je Zweig, 50 000 ausgeführte Ereignisse über alle Zweige (im Stromlaufplan teilen sich alle `zeitablauf` eines Berichts 12 000), 1000 Zweige, höchstens 100 Jahre. Darüber ist die Anforderung nicht erfüllt, mit einem Satz dazu; geraten wird nie.
- Im Plan mit Wettlauf ([ADR 0021](../../docs/adr/0021-wettlauf.md)) werden alle Endstände verfolgt (höchstens 1000), und jeder muss die Erwartung erfüllen. Ein Relais ohne Zeitwert in Plan und Aufgabe: nicht erfüllt, mit Satz.
- Gegenbeispiel: der Ablauf mit Zeitpunkten und dem Satz „Bei 63,5 s (Mo 02.03.2026 21:59:58): Q1 ist 1, erwartet war 0“. Steht im Ablauf kein Kalender, fehlt die Klammer.
- `zeitablauf` gilt auch für Stromlaufplanaufgaben ohne LOGO!, nur mit Zeitrelais.
- **Bekannte Grenze:** Geprüft werden nur die beschriebenen Abläufe. Dagegen verändert die Aufgabenprüfung jeden Zeitparameter der Musterlösung und meldet, was keine Anforderung bemerkt.

### Zufallsgenerator

In der Logikaufgabe rechnet `zeitablauf` dreiwertig (0, 1, unbestimmt): Nach der Flanke ist Q unbestimmt, nach vollem TH sicher 1, nach vollem TL sicher 0. Ein Zeitbaustein mit unbestimmtem Eingang bleibt unbestimmt. Erfüllt ist nur, was sicher gilt. Im Plan gibt es keinen dritten Wert; zieht das Programm dort in einem `zeitablauf` eine Zufallszeit, ist die Anforderung nicht erfüllt, mit Satz. `immer` behandelt ihn in beiden Aufgabenarten richtig.

### Einzelfehler, Maxima, Verworfenes

- Die Suche nach dem Einzelfehler entfällt, sobald die Aufgabe Zeitbausteine anbietet, wie bei der Stromlaufplanaufgabe.
- Benotet wird im JS-Kern ([ADR 0008](../../docs/adr/0008-bewertung-im-browser.md)). Der Maxima-Vergleichskern wird nicht erweitert; er lehnt Aufgaben mit Zeit mit einem klaren Satz ab.
- Verworfen: vollständige Suche mit Uhren (Zonengraph). Ein Prototyp war meist schnell, brauchte aber für eine Wochenschaltuhr mit frei laufendem 1-s-Impulsgeber 57 602 Zonen und 21,5 s, dazu eine schwer erklärbare Anforderungssprache.

## 4. Datenformat

- Baustein: `{"id":"B003","typ":"EAV","ein":["I1"],"par":{"th":5000,"tl":3000}}`, Zeiten in ms.
- `WOCHE`: `{"nocken":[{"tage":[1,2,3,4,5],"ein":"08:00","aus":"17:00"},null,null],"impuls":false}`, 1 = Montag, inaktive Zeit `null`.
- `JAHR`: `{"ein":"2026-10-01","aus":"2027-04-01","jaehrlich":true,"monatlich":false,"impuls":false}`.
- Aufgabe (beide Arten): `zeitbausteine: true`; fehlt = nein. Ohne das Feld sind die Typen unbekannt wie bisher, und Frage und Element tragen den Zeitkern nicht.
- Zahlenliste: `[code, q…, neg, p1, p2, …]`, nur Ganzzahlen, feste Länge je Typ: `EAV`, `TAKT`, `ZUFALL`: th, tl. `TREPPE`: t, tv, tvl. `KOMFORT`: t, tl, tv, tvl. `WOCHE`: je Nocken Tagesmaske, Ein- und Ausminute (−1 inaktiv), dann Impuls. `JAHR`: ein, aus als JJJJMMTT, Bitmaske aus jährlich, monatlich, Impuls.
- **Ohne Zeitbausteine ist die Zahlenliste zeichengleich mit bisher.** Bestehende Aufgaben, Antworten, Fingerabdrücke und Punkte ändern sich nicht.
- Fallen im Bestand: `logo-pruef.js` erkennt Q und M an `b[0] >= 8`; das muss genau 8 und 9 heißen. `plan-logo.js` (`bausteinAus`) liest `neg` als letztes Element.

## 5. Oberfläche

- **Freigabe:** Im Erstellmodus beider Aufgabenarten schaltet die Lehrkraft „Zeitfunktionen“ ein (im Stromlaufplan nur sinnvoll mit LOGO!; dort erscheint der Schalter, sobald die Aufgabe eine LOGO! anbietet). Ausschalten geht nur, solange kein Zeitbaustein auf einer Seite liegt; sonst sagt der Schalter, warum.
- **Palette:** Gruppe „Zeitfunktionen“, nur mit Freigabe. Unter dem Schaltbild stehen die Parameter („TH 5 s“, „Mo–Fr 08:00–17:00“).
- **Eigenschaften:** Doppelklick, Enter oder Kontextmenü. Zeit als Zahl und Einheit (ms, s, min, h), Wochentage als Kästchen, Uhrzeit mit Haken „aktiv“, Datum, Haken „Impulsausgabe“. Fehler stehen am Feld.
- **Simulation:** Restzeit am Baustein wie am Zeitrelais.
- **Uhr:** `Di 29.12.2026 14:05:09` und Knopf „Uhr stellen“. Fenster mit Datum und Uhrzeit samt Sekunden, OK (Enter), Abbrechen (Esc), Bereich 2000 bis 2099. Beim Öffnen steht die aktuelle Simulationszeit darin. Sie erscheint, wenn die Aufgabe Zeitbausteine anbietet; in einem reinen Relaisplan wirkt das Datum auf nichts und fehlt.
- „Zurücksetzen“ schaltet neu ein und behält die gestellte Uhr. Beim Nachspielen eines Gegenbeispiels steht die Uhr und zeigt dessen Zeitpunkte.

## 6. Schnittstellen

**`web/gemeinsam/kern/kalender.js`** (`ElektroKalender`): Kalenderzeit ist die Zahl der Millisekunden seit 2000-01-01T00:00:00, ohne Zeitzone. `ausText('2026-03-02T07:59:50')` → ms oder null, `alsText(ms)`, `teile(ms)` → `{jahr, monat, tag, stunde, minute, sekunde, wochentag}` (1 = Montag), `ausTeilen(teile)` → ms oder null, `anzeige(ms)` → `Mo 02.03.2026 07:59:50`, `vonOrtszeit(date)`, `MIN`, `MAX`.

**`web/logik/kern/logo-zeit.js`** (`LogoZeit`; keine Uhr, kein Zufall der Umgebung):

```
LogoZeit.TYPEN                                  typ → { code, eingaenge, parZahl }
LogoZeit.pruefePar(typ, par)                    → [Sätze]
LogoZeit.parZuZahlen(typ, par) / zahlenZuPar(typ, zahlen)
LogoZeit.einschalten(netz, ein, umwelt)         → { zustand, werte, stabil, schwinger }
LogoZeit.rechne(netz, zustand, ein, umwelt)     → { zustand, werte, stabil, schwinger }
LogoZeit.laeuftAb(netz, zustand, b, umwelt)     → { zustand }      danach rechne()
LogoZeit.ausstehend(netz, zustand)              → [{ b, kennung, frist (ms) | null, art }]
LogoZeit.schluessel(netz, zustand)              → Text ohne Zeitpunkte und ohne Keim
LogoZeit.uhren(netz, kalenderMs)                → [0|1 je Uhr]
LogoZeit.naechsterSchaltpunkt(netz, kalenderMs) → { bei, werte, impuls:[0|1] } | null
LogoZeit.uhrGraph(netz)                         → { starts, folgen } für `immer`
Umwelt  = { zeit: ms, uhr: [0|1 je Uhr], keim: Zahl }
Zustand = { w: [Werte], p: [je Zeitbaustein {phase, start, trg, r}], keim }
```

`uhren` liefert für Uhren mit Impulsausgabe 0; für einen Impuls ruft der Aufrufer `rechne` mit `werte | impuls` und danach mit `werte`. `laeuftAb` setzt die Folgezeit ab der Frist; der Aufrufer setzt `umwelt.zeit` auf die Frist. `rechne` ist bei gleichen Argumenten idempotent (Pflicht der Naht zum Plan). In der Suche ist `zeit` immer 0. Beim Laden meldet die Datei ihre Typen über `LogoSim.ergaenzeTypen(TYPEN)` an; ohne sie kennt `LogoSim` sie nicht.

**`web/gemeinsam/editor/zeitbasis.js`** (`EditorTeile.Zeitbasis`): `new Zeitbasis({ jetzt, takt, beginn, naechstes, fuehreAus, melde })`. `naechstes()` → `{ frist (Laufzeit in ms), kennung, rang } | null`, `fuehreAus(kennung, frist)`, höchstens 1000 je Takt. Methoden: `laufzeit()`, `kalender()`, `stelleUhr(kalenderMs)`, `tick()`, `stoppe()`.

**`web/gemeinsam/editor/uhr.js`** (`EditorTeile.Uhr`): `new Uhr({ dialog, kennung, lies, stelle })` → `{ element, zeichne() }`.

**`web/gemeinsam/kern/zeitablauf.js`** (`ElektroZeitablauf`): `pruefeForm(anforderung, namen)` → Sätze; `pruefe(anforderung, maschine, optionen)` → `{ erfuellt, spur: [{bei, uhr, text}], grund }` (`optionen.ereignisse` senkt die Grenze), `schritte(…)` dasselbe als Generator zum Rechnen in Scheiben. Maschine: `einschalten(betaetigt, uhr)` → [Zustand], `stelle(z, namen, wert, zeit)` → [Zustand], `stelleUhr(z, uhr, zeit)` → [Zustand], `naechste(z, zeit)` → `{frist, ereignisse: [Ereignis]} | null` (alle mit der frühesten Frist), `fuehreAus(z, ereignis, zeit)` → [Zustand], `wert(z, ausdruck, zeit)` → 0 | 1 | 2 (unbestimmt), freiwillig `zusatz(z)` → Text hinter dem Befund, `schluessel(z)` samt allen ausstehenden Fristen. Sie kennt weder LOGO! noch Relais.

**Naht `plan-sim.js`:** `schritt(zustand, ein, umwelt)` bekommt ein drittes Argument, `ereignisse(zustand)` wird benutzt, neu und freiwillig sind `laeuftAb(zustand, b, umwelt)`, `uhren`, `naechsterSchaltpunkt`, `uhrGraph`. Neue Ereignisse: `{art:'innen', c, b, zeitpunkt}` und `{art:'uhr', werte, impuls, zeitpunkt}`. Der Planzustand trägt `umwelt` nur bei einem Innenleben mit Zeit; `umwelt.zeit` und `keim` stehen nicht im Schlüssel, `umwelt.uhr` schon. Ohne Versorgung gilt der Anfangszustand, die Uhr läuft weiter.

## 7. Regeln für alle Tickets

- Tests zuerst oder zusammen mit dem Code; feste Daten (2026-03-02 ist ein Montag), fester Keim, nie die echte Uhr.
- Kein bestehender Test wird abgeschwächt oder gelöscht. Vergleichsdaten (`test/*/vergleich`) fasst nur Ticket 11 an; bis dahin dürfen genau die Tests rot sein, die eingebetteten Code zeichenweise vergleichen, und jedes Ticket nennt sie.
- Der Kern bleibt generisch: keine Sonderfälle für eine Aufgabe ([.claude/rules/project.md](../../.claude/rules/project.md)).
- Nach jedem Ticket: `dart format`, `dart analyze` sauber, betroffene Tests grün. Kein Commit durch Agenten.
- Annahmen dieser Spezifikation, die eine LOGO! klären kann, stehen auch in der Beschreibung des PR.
