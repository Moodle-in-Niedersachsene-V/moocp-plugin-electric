# Zeitfunktionen und Anforderungen mit Zeit

Gilt für Logikaufgaben und für Stromlaufplanaufgaben (dort für das Programm der LOGO! und für Zeitrelais).

## Wann du Zeitfunktionen anbietest

Nur, wenn zur Aufgabe eine Dauer, eine Uhrzeit oder ein Datum gehört: etwas läuft nach, schaltet verzögert, blinkt, läuft eine feste Zeit, schaltet zu bestimmten Uhrzeiten, Wochentagen oder an bestimmten Tagen im Jahr. Sonst biete sie nicht an. Sag beim Thema Anlage, was möglich ist, und lass die Lehrkraft entscheiden.

Die LOGO!-Zeitbausteine sind Ein-/Ausschaltverzögerung, Wochenschaltuhr, Jahresschaltuhr, Komfortschalter, asynchroner Impulsgeber, Zufallsgenerator und Treppenlichtschalter. Es gibt sie nur, wenn die Aufgabe `zeitbausteine: true` trägt (im Editor das Häkchen „Zeitfunktionen“), in einer Stromlaufplanaufgabe nur im Programm einer LOGO!. Die Zeitrelais im Stromlaufplan brauchen das Feld nicht.

Nicht nachgebildet, und das sagst du der Lehrkraft, wenn es für ihre Aufgabe zählt: Das Verhalten ist nach Handbuch und Hilfe gebaut, und am Original geprüft sind **nur einzelne Grenzfälle**; **Remanenz** (Werte über einen Netzausfall) und der **Parameterschutz** werden nicht simuliert; der **Zufallsgenerator** ist nicht vorhersagbar, deshalb lässt sich nur prüfen, was unabhängig von der gezogenen Zeit gilt.

## Bausteine

Jeder Baustein ist `{ "id", "typ", "ein", "par" }`. Zeiten sind ganze Millisekunden im Raster 10 ms, höchstens 99 h 59 min. Ein unbeschalteter Eingang ist 0, und ein Trigger, der beim Einschalten schon Signal 1 hat (auch ein nicht betätigter Öffner), zählt als Flanke. Zeitbausteine unterbrechen keine Rückführung; das tun nur Ausgänge und Merker.

| `typ` | Baustein | `ein` | `par` |
|---|---|---|---|
| `EAV` | Ein-/Ausschaltverzögerung | `[Trg]` | `th`, `tl` |
| `ZUFALL` | Zufallsgenerator | `[En]` | `th`, `tl` (obere Grenzen) |
| `TAKT` | Impulsgeber | `[En, Inv]` | `th`, `tl`, je ab 100 |
| `TREPPE` | Treppenlichtschalter | `[Trg]` | `t` ab 100, `tv` (Vorwarnzeit), `tvl` (Vorwarndauer), `tvl <= tv <= t` |
| `KOMFORT` | Komfortschalter | `[Trg, R]` | `t`, `tl` (Dauerlicht, kleiner als `t`), `tv`, `tvl` wie oben |
| `WOCHE` | Wochenschaltuhr | `[]` | `nocken`: genau drei, je `null` oder `{ "tage": [1 (Mo) bis 7], "ein": "HH:MM" oder null, "aus": "HH:MM" oder null }`; `impuls` |
| `JAHR` | Jahresschaltuhr | `[]` | `ein`, `aus` (`"JJJJ-MM-TT"`, 2000 bis 2099), `jaehrlich`, `monatlich`, `impuls` |

`tv` oder `tvl` 0 heißt ohne Vorwarnung. Eine Wochenschaltuhr schaltet nur an ihren Tagen: „Mo–Fr 22:00 bis 06:00“ schaltet am Samstagmorgen nicht aus.

Die Jahresschaltuhr schaltet um 00:00 Uhr; am Aus-Datum ist sie schon aus. Ohne `jaehrlich` schaltet sie einmal von Datum bis Datum. Mit `jaehrlich` wiederholt sie das in jedem Jahr vom Ein- bis zum Aus-Jahr; ein Zeitraum über Neujahr beginnt nur, wenn er noch im Aus-Jahr endet (`"2026-11-01"` bis `"2028-03-01"` schaltet zuletzt im November 2027 ein). `monatlich` geht nur zusammen mit `jaehrlich`: Sie schaltet dann in jedem Monat dieser Jahre von Tag bis Tag, die Monate der beiden Daten zählen nicht. Mit `impuls` zählt vom Aus-Datum nur das Jahr.

## Was die Bewertung mit Zeit macht

- **`immer` kennt keine Dauern.** Jeder Ablauf einer Zeit und jedes Schalten einer Uhr ist ein Ereignis ohne Sekunden, in jeder Reihenfolge zwischen den Bausteinen und Zeitrelais; die Schaltuhren beginnen in jeder Stellung, springen aber nicht: Die Uhr zu stellen ist in `immer` kein Ereignis. Was nach dem Stellen der Uhr gelten muss, schreibst du als `zeitablauf`. Das ist strenger als die Wirklichkeit: Eine Anforderung, die nur stimmt, weil eine Zeit kürzer ist als eine andere, verliert auch bei der richtigen Lösung. Schreib `immer` nur für das, was unabhängig von den Zeiten gelten muss (Verriegelung, Aus schaltet ab, kein Anlauf ohne Befehl), und Aussagen über Dauern und Uhrzeiten als `zeitablauf`.
- **`erreichbar` gibt es in Aufgaben mit Zeitbausteinen nicht.** Hilfsanforderungen „läuft überhaupt einmal“ schreibst du dort als `zeitablauf` mit 0 Punkten und `"einmal": true`.
- **Keinen Einzelfehler** nennt die Rückmeldung einer Logikaufgabe mit Zeitbausteinen.

## Eine Anforderung `zeitablauf` schreiben

Sie beschreibt einen Ablauf und prüft Zeitfenster. In der Logikaufgabe gibt es sie nur mit `zeitbausteine: true`, in der Stromlaufplanaufgabe auch mit Zeitrelais allein. Die Zeit eines Zeitrelais nennt dann die Spule im Plan, sonst das Betriebsmittel (`zeit`); nennt keines eine, ist die Anforderung nicht erfüllt.

```json
{ "id": "nachlauf", "art": "zeitablauf", "punkte": 3,
  "text": "Nach dem Loslassen leuchtet das Flurlicht 60 Sekunden.",
  "beginn": "2026-03-02T12:00:00",
  "ein": [],
  "ablauf": [ { "bei": 1, "ein": ["S1"] }, { "bei": 2, "aus": ["S1"] } ],
  "erwartet": [
    { "von": 0, "bis": 1, "gilt": "nicht E1" },
    { "von": 1, "bis": 61.5, "gilt": "E1" },
    { "von": 62.5, "bis": 70, "gilt": "nicht E1" } ] }
```

- `bei`, `von`, `bis` sind Sekunden seit dem Einschalten (Raster 0,01 s). `ein` und `aus` heißen betätigt und losgelassen, auch bei einem Öffner; `ein` am Anfang nennt, was beim Einschalten betätigt ist.
- `gilt` muss in **jedem Augenblick** von `[von, bis)` gelten. Mit `"einmal": true` genügt ein Augenblick; das braucht es für Impulse. `vorher`, `steigt` und `faellt` sind darin nicht erlaubt.
- **Lass um jede Umschaltzeit eine Lücke** (oben 61,5 bis 62,5 s um die erwarteten 62 s). Die Lücke ist die Toleranz, die die Lehrkraft gelten lässt; Grenzen genau auf den Schaltzeitpunkt scheitern an kleinen Abweichungen anderer richtiger Lösungen. Was in keinem Fenster liegt, wird nicht geprüft; prüf deshalb auch das Davor und Danach, sonst erfüllt ein dauernd eingeschalteter Ausgang die Anforderung.
- **Geprüft werden nur die beschriebenen Abläufe.** Schreib auch die Fälle, die der Aufgabentext nennt oder nahelegt: erneutes Betätigen während der Zeit, Abbrechen vor Ablauf, außerhalb der Schaltzeiten.
- **`beginn` wählen:** Er ist mit `zeitbausteine` Pflicht und legt Datum, Wochentag und Uhrzeit beim Einschalten fest. Nimm für Abläufe ohne Schaltuhr eine neutrale Zeit, die auf keine Schaltzeit fällt, und für Schaltuhren je ein Datum innerhalb und außerhalb, mit Abstand zu den Schaltzeiten; nenne der Lehrkraft den Wochentag dazu.
- **Uhr stellen:** `"uhr": "JJJJ-MM-TTTHH:MM:SS"` in einem Schritt stellt die Uhr, etwa um zu einer Schaltzeit zu springen. Laufende Verzögerungen laufen davon ungestört weiter. Ein Impuls einer Schaltuhr kommt, wenn die Zeit durch Laufen erreicht oder genau eingestellt wird, nicht beim Überspringen.
- **Zufallsgenerator:** In der Logikaufgabe ist der Ausgang nach der Flanke unbestimmt, nach vollem `th` sicher 1, nach vollem `tl` sicher 0; erfüllt ist nur, was sicher gilt. Im Stromlaufplan lässt sich ein Ablauf, in dem das Programm eine Zufallszeit zieht, nicht nachrechnen: Die Anforderung ist dann nicht erfüllt.
- Die Zahl der Ereignisse ist begrenzt: Ein schneller Takt über Stunden macht die Anforderung unerfüllt, mit einem Satz. Auch ein Baustein, dessen Ausgang nirgends angeschlossen ist, läuft und zählt dabei mit. In der Stromlaufplanaufgabe teilen sich alle `zeitablauf` einer Aufgabe 12 000 Ereignisse zu gleichen Teilen: Viele Anforderungen mit langen Fenstern und schnellem Takt vertragen sich dort nicht.

## Was die Prüfung der Zeiten meldet

Erreicht die Musterlösung die volle Punktzahl, ändert die Prüfung jeden Zeitparameter (und im Stromlaufplan jede Zeit eines Zeitrelais) und meldet, was kein `zeitablauf` mit Punkten (oder als Voraussetzung einer Zeile mit Punkten) bemerkt, etwa „Keine Anforderung bemerkt eine andere Zeit bei B003 (TH)“: Zeiten um 20 % verlängert und verkürzt (beim Zufallsgenerator nur verlängert; T! und T!L nur mit Vorwarnung), TH und TL vertauscht, Schaltzeiten um eine Stunde, Daten um sieben Tage verschoben, je Nocken jeder Wochentag einzeln dazu oder weg, „jährlich“, „monatlich“ und die Impulsausgabe umgeschaltet. Unbemerkte Wochentage stehen zusammen in einem Hinweis, etwa „Keine Anforderung bemerkt andere Wochentage bei B002 (Nocken 1: Di, Mi, Do, Fr)“: Stell im Ablauf die Uhr auf jeden Wochentag, an dem sie schalten soll, und auf die, an denen nicht. Ergänze oder verenge dann ein Fenster, oder klär mit der Lehrkraft, ob dieser Wert gleichgültig ist. Das sind **Hinweise** unter eigener Überschrift, keine Mängel: Die Aufgabe ist damit in Ordnung, Frage und Element entstehen. Du legst sie trotzdem der Lehrkraft vor. Bei sehr vielen Ereignissen sagt ein Hinweis, dass die Prüfung nicht alles prüfen konnte.
