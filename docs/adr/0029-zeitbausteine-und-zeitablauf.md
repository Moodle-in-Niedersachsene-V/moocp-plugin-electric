# 0029 Zeitbausteine und zwei Wege der Bewertung

Status: gilt.

Die LOGO! der Simulation bekommt Zeitfunktionen: Ein-/Ausschaltverzögerung, Wochenschaltuhr, Jahresschaltuhr, Komfortschalter, asynchroner Impulsgeber, Zufallsgenerator und Treppenlichtschalter. Sie verhalten sich wie das Original, und Simulation und Bewertung berücksichtigen ihr Zeitverhalten. Quellen für das Verhalten sind die Auszüge aus der LOGO!-Hilfe (PDF) und das LOGO!-Handbuch von Siemens (A5E00119092-01, Abschnitt 4.4), für die Jahresschaltuhr die Beispiele der Ausgabe A5E01248535-AA, dazu Beobachtungen des Entwicklers am Original. Mit **Annahme** markierte Sätze belegt keine dieser Quellen; sie lassen sich an einer LOGO! klären.

Worauf die Zeiten laufen, regelt [ADR 0030](0030-eine-zeitbasis.md).

## Entscheidung

### Gemeinsame Regeln der Bausteine

- Zeiten sind ganze Millisekunden im Raster 10 ms, höchstens 99 h 59 min. Die Einheit ist nur Anzeige. Dass das Original für T, T! und T!L dieselbe Zeitbasis verlangt, liegt an seiner Zahlendarstellung; die Einschränkung entfällt.
- Eine Rechenrunde: Zuerst schwingen die Verknüpfungen bei festgehaltenen Ausgängen der Zeitbausteine ein, dann lesen alle Zeitbausteine gleichzeitig ihre Eingänge und erkennen Flanken. Das wiederholt sich bis zur Ruhe, sonst „schwingt“ die Schaltung. Zwischenwerte erzeugen so keine falschen Flanken.
- Einschalten ist ein Schritt aus lauter Nullen: Ein Trg, der schon 1 ist, zählt als steigende Flanke (am Original beobachtet).
- Zeitbausteine brechen keine Rückführung; das tun weiter nur Q und M ([ADR 0010](0010-rueckfuehrung-nur-ueber-merker-oder-ausgang.md)).
- Ein unbeschalteter Eingang eines Zeitbausteins gilt als 0.

### Die Bausteine

**Ein-/Ausschaltverzögerung** (Trg; TH, TL). Trg 0→1 startet TH; bleibt Trg 1, wird Q nach TH 1. Trg 1→0 startet TL; bleibt Trg 0, wird Q nach TL 0. Ein Wechsel vor Ablauf bricht die laufende Zeit ab. Die Zeit 0 wirkt im selben Schritt.

**Zufallsgenerator** (En; TH, TL). Wie die Ein-/Ausschaltverzögerung; an der Flanke wird die Zeit aus 0 bis TH (oder 0 bis TL) im Raster 10 ms gezogen. Der Kern zieht aus einem übergebenen Keim, nie aus dem Zufall der Umgebung.

**Asynchroner Impulsgeber** (En, Inv; TH, TL, je mindestens 100 ms). En 0→1 beginnt mit TH (Q=1), dann TL (Q=0), und so fort. Bei En=0 ist Q=0, und der Takt beginnt beim nächsten En von vorn. Inv negiert nur bei En=1.

**Treppenlichtschalter** (Trg; T, Vorwarnzeit T!, Vorwarndauer T!L). Trg 0→1: Q=1, Ta wird angehalten und auf 0 gesetzt. Trg 1→0: Ta startet. Bei T−T! ist Q für T!L aus, dann wieder ein bis T, dann aus. Eine erneute Betätigung während der Zeit (auch in der Vorwarnung) setzt Q=1 und Ta zurück; die Zeit läuft ab der nächsten fallenden Flanke neu.

**Komfortschalter** (Trg, R; T, TL, T!, T!L). Bei Q=0 und außerhalb einer laufenden Vorwarnung schaltet Trg 0→1 ein, Ta startet an der steigenden Flanke. Bleibt Trg mindestens TL auf 1, gilt Dauerlicht: kein Ende, keine Vorwarnung. Sonst Vorwarnung wie beim Treppenlicht und Aus bei T. Trg 0→1 schaltet aus, solange der Baustein eingeschaltet ist (auch in der Vorwarnung, in der Q kurz 0 ist; am Original beobachtet). R=1 hat Vorrang und setzt Q und Ta zurück; danach schaltet erst eine neue Flanke wieder ein.

Für beide Schalter gilt: T mindestens 100 ms, T!L ≤ T! ≤ T; T! = 0 oder T!L = 0 heißt keine Vorwarnung; beim Komfortschalter ist TL < T. Die Vorgabe der Vorwarnung richtet sich nach der Einheit von T (Tabelle im PDF): Sekunden 990 ms und 500 ms, Minuten 15 s und 1 s, Stunden 15 min und 1 min.

**Wochenschaltuhr** (keine Eingänge; drei Nocken, Impulsausgabe). Jeder Nocken hat Wochentage, Ein-Zeit und Aus-Zeit auf die Minute genau; jede Zeit darf inaktiv sein. Zur Ein-Zeit schaltet Q an den gewählten Tagen ein, zur Aus-Zeit aus. Es gilt das letzte Schaltereignis der vergangenen sieben Tage, ohne Ereignis ist Q=0. In derselben Minute gilt Nocken 3 vor 2 vor 1. Folge: „Montag bis Freitag, 22:00 bis 06:00“ schaltet am Samstag nicht aus, weil Samstag kein gewählter Tag ist; die Hilfe zum Baustein sagt das. Überlappen sich Nocken, schaltet die erste Aus-Zeit aus.

**Jahresschaltuhr** (keine Eingänge; Ein-Datum, Aus-Datum, jährlich, monatlich, Impulsausgabe; 2000 bis 2099). Geschaltet wird um 00:00; der Aus-Tag gehört nicht mehr dazu. Ohne Häkchen: einmal von Datum bis Datum. Jährlich: in jedem Jahr vom Ein- bis zum Aus-Jahr, auch über Neujahr; ein Zeitraum beginnt nur, wenn er noch im Aus-Jahr endet. Monatlich schließt jährlich ein, wie im Original, wo das Häkchen „jährlich“ dann gesetzt und gesperrt ist: von Tag bis Tag in jedem Monat vom Ein- bis zum Aus-Jahr; die Monate der beiden Daten zählen nicht (im Handbuch stehen dort Platzhalter). Fehlt der Einschalttag in einem Monat, entfällt das Einschalten (Annahme); fehlt der Ausschalttag, schaltet sie am 1. des Folgemonats aus (am Original beobachtet). Mit Impulsausgabe zählt vom Aus-Datum nur das Jahr.

**Impulsausgabe** beider Uhren: Q ist einen eingeschwungenen Schritt lang 1 und zur selben Uhrzeit wieder 0; das entspricht dem einen Zyklus der LOGO!. Der Impuls kommt, wenn der Einschaltzeitpunkt durch laufende Zeit erreicht oder genau eingestellt wird, nicht beim Überspringen.

**Nicht enthalten:** Remanenz (die Simulation kennt keinen Netzausfall; im Plan verliert die LOGO! ohne Versorgung ihren Zustand), „Schutz aktiv“ (sperrt am Gerät nur das Menü) und Zeitwerte aus anderen Bausteinen.

### Freigabe durch die Aufgabe

Die Zeitbausteine gibt es nur in Aufgaben, die sie anbieten (`zeitbausteine: true`, in beiden Aufgabenarten). Ohne das Feld sind ihre Typen unbekannt. Die Zahlenliste einer Schaltung ohne Zeitbausteine ist zeichengleich mit der ohne diese Erweiterung: Aufgaben ohne Zeit, ihre Antworten, Fingerabdrücke und Punkte ändern sich nicht.

### `immer`: Zeit bleibt ein Ereignis

Der Ablauf einer Zeit ist wie in [ADR 0016](0016-zeit-als-ereignis.md) ein Ereignis ohne Sekunden.

- Je Zeitbaustein steht höchstens ein Ablauf aus, seine nächste Schwelle. Die Reihenfolge innerhalb eines Bausteins liegt fest, zwischen Bausteinen wird jede untersucht.
- Alle Wochenschaltuhren zusammen und alle Jahresschaltuhren zusammen sind je ein Vektor, dessen Übergänge aus den echten Schaltpunkten kommen (dazu gemeinsame Übergänge um 00:00). Gestartet wird in jedem Vektor.
- **Bekannte Grenze:** Das Stellen der Uhr ist in `immer` kein Ereignis. Die Uhren beginnen in jeder Stellung, springen aber nicht; was nach dem Stellen gelten muss, ist ein `zeitablauf`.
- Das ist strenger als die Wirklichkeit und damit zulässig ([ADR 0009](0009-punkte-nur-nach-verhalten.md), Leitsatz).
- `erreichbar` lehnt die Aufgabenprüfung in Aufgaben mit Zeitbausteinen ab und verweist auf `zeitablauf`: Ein Zeuge aus einer zeitlich unmöglichen Reihenfolge gäbe Punkte zu Unrecht.
- **Bekannte Grenze:** Bei „wenn A dann B“ kann A allein in einer zeitlich unmöglichen Reihenfolge eintreten und zählt dann als eingetreten. Das gilt ebenso für Zeitrelais.

### `zeitablauf`: ein Ablauf mit Zeitpunkten

Eine Anforderung der Art `zeitablauf` beschreibt, was wann betätigt, losgelassen und an der Uhr gestellt wird, und was in welchen Zeitfenstern gelten muss. Sie gilt für beide Aufgabenarten, im Stromlaufplan auch ohne LOGO! mit Zeitrelais, und wird exakt nachgerechnet.

- Zeiten sind Sekunden seit dem Einschalten im Raster 10 ms. Der Kalenderbeginn ist Pflicht, wenn die Aufgabe Zeitbausteine anbietet. „Ein“ und „aus“ heißen betätigt und losgelassen, nicht Signal 1 und 0.
- Eine Erwartung muss zu jedem Zeitpunkt in [von, bis) gelten, nachdem alles zu diesem Zeitpunkt Fällige erledigt ist. Geprüft wird am Beginn des Fensters und nach jedem Ereignis darin; das ist lückenlos.
- Was zum selben Zeitpunkt fällig ist, wird in jeder Reihenfolge verfolgt, wie ein Wettlauf, und jeder Zweig muss jede Erwartung erfüllen. Sonst hingen Punkte vom Platz eines Bausteins ab.
- Mit `einmal` genügt ein Zustand im Fenster, auch ein Zwischenzustand, in jedem Zweig ein eigener. Nur so sind Impulse prüfbar. Was am Beginn des Fensters nur noch vom alten Zustand übrig ist, zählt nicht.
- Die Toleranz bestimmt die Lehrkraft durch die Lücke zwischen zwei Fenstern. `vorher`, `steigt` und `faellt` sind in Erwartungen nicht erlaubt.
- Grenzen: 10 000 Zeitpunkte mit Ereignissen je Zweig, 50 000 ausgeführte Ereignisse, 1000 Zweige, höchstens 100 Jahre. Darüber ist die Anforderung nicht erfüllt, mit einem Satz dazu; geraten wird nie. Auch ein Baustein, dessen Ausgang nirgends angeschlossen ist, läuft und zählt bei den Ereignissen mit.
- In der Stromlaufplanaufgabe rechnet der Browser der Lernenden. Dort haben alle `zeitablauf` eines Berichts zusammen 12 000 Ereignisse, jede Anforderung gleich viele (nie mehr als 50 000), und sie werden in den Scheiben der Suche nachgerechnet; bei acht Anforderungen reicht das für einen Impulsgeber mit 1 s über 1200 s. Die Grenze zählt Ereignisse, nicht Zeit, so hängen Punkte nie vom Rechner oder von der Reihenfolge ab. Ist die Rechnung in der STACK-Frage nach dem Zeitbudget noch nicht fertig, wird der Plan sofort mit den Punkten ohne die offenen Abläufe gespeichert und die Auswertung danach ersetzt: Wer früher abgibt, bekommt zu wenig, nie zu viel.
- Im Plan mit Wettlauf ([ADR 0021](0021-wettlauf.md)) werden alle Endstände verfolgt, und jeder muss die Erwartung erfüllen. Ein Zeitrelais, für das weder Plan noch Aufgabe einen Zeitwert nennen, macht die Anforderung unerfüllt, mit Satz.
- Das Gegenbeispiel ist der Ablauf mit Zeitpunkten und ein Satz wie „Bei 63,5 s (Mo 02.03.2026 21:59:58): Q1 ist 1, erwartet war 0“. Steht im Ablauf kein Kalender, fehlt die Klammer.
- **Bekannte Grenze:** Geprüft werden nur die beschriebenen Abläufe. Dagegen verändert die Aufgabenprüfung jeden Zeitparameter der Musterlösung (auch Wochentage und die Schalter der Uhren) und meldet, was keine Anforderung bemerkt, als Hinweis an die Lehrkraft, nicht als Mangel.

### Zufallsgenerator in der Bewertung

In der Logikaufgabe rechnet `zeitablauf` dreiwertig (0, 1, unbestimmt): Nach der Flanke ist Q unbestimmt, nach vollem TH sicher 1, nach vollem TL sicher 0. Ein Zeitbaustein mit unbestimmtem Eingang bleibt unbestimmt. Erfüllt ist nur, was sicher gilt. Im Plan gibt es keinen dritten Wert; zieht das Programm dort in einem `zeitablauf` eine Zufallszeit, ist die Anforderung nicht erfüllt, mit Satz. `immer` behandelt den Zufallsgenerator in beiden Aufgabenarten richtig.

### Einzelfehler und Maxima

Die Suche nach dem Einzelfehler ([ADR 0009](0009-punkte-nur-nach-verhalten.md)) entfällt, sobald die Aufgabe Zeitbausteine anbietet, wie bei der Stromlaufplanaufgabe. Benotet wird im JS-Kern; der Maxima-Kern rechnet keine Zeit ([ADR 0008](0008-bewertung-im-browser.md)).

## Gründe

- Die meisten Anforderungen fragen, was nach Ablauf einer Zeit gilt; dafür genügt das Ereignis, und es deckt alle Bedienfolgen ab. Wo es auf Dauer, Uhrzeit oder Datum ankommt, braucht es Zeitpunkte, und ein beschriebener Ablauf ist schnell zu rechnen und als Gegenbeispiel nachzuvollziehen.
- Keiner der beiden Wege gibt Punkte, die nicht sicher sind: `immer` ist strenger als die Wirklichkeit, `zeitablauf` rechnet genau und wertet Unbestimmtes und Abgebrochenes als nicht erfüllt.

## Verworfen

- **Gleichzeitig Fälliges in einem Zug ausführen:** Die Simulation erreichte dann Zustände, die `immer` nicht kennt, weil es Abläufe nacheinander untersucht.
- **Vollständige Suche mit Uhren (Zonengraph):** Ein Prototyp war meist schnell, brauchte aber für eine Wochenschaltuhr mit frei laufendem 1-s-Impulsgeber 57 602 Zonen und 21,5 s, und die Sprache der Anforderungen dafür ist schwer zu erklären.
