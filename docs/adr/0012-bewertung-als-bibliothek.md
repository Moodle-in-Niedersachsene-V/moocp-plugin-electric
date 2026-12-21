# 0012 Bewertung als Bibliothek

Status: gilt. Ergänzt [ADR 0009](0009-punkte-nur-nach-verhalten.md): Wer aus den Tatsachen einen Punktevorschlag macht, liegt weiter außerhalb dieses Plugins; dieses Plugin macht die Tatsachen für ihn lesbar.

## Entscheidung

**Öffentliche Bibliothek.** Das Dart-Paket `elektro` hat neben dem Plugin eine öffentliche Bibliothek `package:elektro/logik.dart`. Sie exportiert nur, was ein anderes Programm braucht, um aus einer STACK-Frage dieses Plugins und einer Antwort die Tatsachen der Bewertung zu rechnen:

- die Domänentypen: Logikaufgabe mit Anforderungen, Punkten und Musterlösung, Schaltung, Bericht mit seinen Feldern je Anforderung, Bewertung und die Schnittstelle `Pruefkern`;
- `JsPruefkern`, der den JS-Kern aus einem ausdrücklich genannten `web/`-Ordner lädt;
- das Lesen der Logikaufgabe und der Frage-Daten (Kennung, Schlüssel, Höchstpunkte) aus dem Text der Fragenvariablen;
- `rechneAbnahmeNach`: Es rechnet für `ans1`, `ans2` und `ans3` einer Antwort nach, ob `ans1` die Antwortliste der Schaltung aus `ans2` ist, ob die Frage `ans3` bestätigt (Punkte und Text aus `ans3` samt Ergebnis), und liefert den neu gerechneten Bericht der Schaltung. Ein unlesbares `ans1` oder `ans2` ist ein eigener Ausgang, kein Absturz.

**Netzliste und Aufbauvergleich.** Zur Bibliothek gehören zwei Funktionen in Dart ohne Prüfkern:

- `netzliste`: die Schaltung als kurzer Text, eine Zeile je Baustein mit Typ, Quellen und Negationen, in einer Reihenfolge, die der Aufbau bestimmt (Ausgänge, Merker, dann die Bausteine von dort aus), mit einem eigenen Abschnitt für Bausteine ohne Verbindung zu einem Ausgang. Dieselbe Schaltung ergibt denselben Text. Er enthält keinen Freitext der Schaltung: keine Lage, keine Beschreibung, nichts aus `einstellungen`, keinen unbekannten Typ und keine Id, die nicht dem Muster ihres Typs folgt; statt einer solchen Id steht eine Ersatzkennung (X1, X2 …). Namen und Texte der Ein- und Ausgänge kommen nur aus der Aufgabe.
- `vergleicheAufbau`: ob zwei Schaltungen im Aufbau gleich sind, sonst die Unterschiede in Worten, an den Ausgängen und Merkern verankert und mit den Kennungen aus der Netzliste der Schaltung. Gleich heißt derselbe Graph aus Bausteinen mit gleichem Typ, gleichen Negationen an Ein- und Ausgängen und gleicher Verdrahtung auf Eingänge, Ausgänge und Merker; ohne Bedeutung sind Nummern der Bausteine, Reihenfolge in der Datei, Lage, Freitext, Eingangsbausteine statt der Id des Eingangs, die Reihenfolge und offene Pins vertauschbarer Bausteine (UND, ODER, XOR …). Bei RS, NICHT, Q und M zählt jeder Platz, die Nummer eines Merkers zählt mit. Bausteine ohne Verbindung zu einem Ausgang oder Merker verhindern „gleich“ nicht und stehen als Hinweis daneben.

**Im Zweifel verschieden.** Ein fälschliches „gleich“ gibt es nicht. Ein Baustein, der zwei Eingänge speist, ist nicht dasselbe wie zwei gleiche Bausteine; eine Schaltung mit Fehlern, die der Prüfkern abweisen könnte, ist nicht vergleichbar; lässt sich die Normalform nicht eindeutig bilden (gleiche Teilschaltungen an einem vertauschbaren Baustein, von denen eine auch anderswo angeschlossen ist), ist das Ergebnis „verschieden“. Gleicher Aufbau heißt nicht in jedem Fall gleiche Punkte: Der Prüfkern rechnet die Bausteine in der Reihenfolge der Datei durch, und eine Schaltung, in der ein kurzer Puls ein RS setzt, kann je nach Reihenfolge anders einschwingen.

**Nur Zeichenketten.** Die Bibliothek bekommt Zeichenketten und gibt Werte zurück. Das Plugin selbst liest weiterhin keine Versuche und keine Abgaben ([ADR 0006](0006-kein-eigener-moodle-zugang.md)); wie ein Programm an die Antworten kommt, ist seine Sache.

**Derselbe Bewertungskern.** Die Bibliothek rechnet mit dem JS-Kern, den auch Werkzeuge, Editor und STACK-Frage benutzen. Das Kennzeichen der Auswertung rechnet dieser Kern (`LogoPruef.kennzeichen`), nicht eine zweite Umsetzung in Dart; die Werkzeuge nutzen die Lesefunktionen der Bibliothek.

**Dieselbe Bibliothek für Stromlaufplanaufgaben.** `package:elektro/stromlaufplan.dart` ist das Gegenstück mit denselben Funktionsnamen (`aufgabeAusFragenvariablen`, `frageDatenAusFragenvariablen`, `rechneAbnahmeNach`, `netzliste`, `vergleicheAufbau`), den Domänentypen der Stromlaufplanaufgabe und `JsStromlaufplanPruefkern`; wer beide benutzt, importiert mit Präfix. Es gilt dasselbe wie oben: nur Zeichenketten hinein, derselbe Kern wie Editor und Frage, kein Punktevorschlag. Unterschiede, die aus der Aufgabenart folgen: `ans1` ist der Fingerabdruck des Plans ([ADR 0019](0019-ans1-ist-ein-fingerabdruck.md)), `rechneAbnahmeNach` liefert zusätzlich die frisch gerechnete Auswertung, und `netzliste` und `vergleicheAufbau` brauchen den Prüfkern, weil die Netze aus der Lage der Leitungen entstehen (ADR 0014). Die Leser der Aufgabe geben `null` für die Frage einer Logikaufgabe, damit ein Programm, das beide Bibliotheken benutzt, die Arten unterscheidet. `rechneAbnahmeNach` wirft für keine Zeichenkette der Antwort, auch nicht für leere, riesige oder falsch getypte: Was sich nicht lesen lässt, ist `AbnahmeUnlesbar` mit Grund.

**Was stabil gemeint ist.** Die exportierten Namen. Alles andere unter `lib/` ist Innenleben des Plugins.

## Gründe

- [ADR 0009](0009-punkte-nur-nach-verhalten.md) legt Teilpunkte in das Ermessen der Lehrkraft und lässt einen Punktevorschlag zu, den sie verantwortet, aber außerhalb des Plugins. Dafür braucht der Aussteller des Vorschlags die Tatsachen strukturiert: Punkte je Anforderung, verletzte Anforderungen mit Gegenbeispiel, den Einzelfehler, und ob die Auswertung der Abgabe überhaupt zur Schaltung und zur Frage gehört. Der Text von `elektro_logik_bewerten` ist für Menschen und die KI im Gespräch geschrieben.
- Ein Programm ohne KI dazwischen soll dieselben Tatsachen rechnen können (etwa um Versuche stapelweise durchzusehen); ein Werkzeug, das das Plugin ohnehin nur über moocp anbietet, ist dafür der falsche Zugang.
- Wer Abgaben durchsieht, will oft wissen, ob eine Abgabe so gebaut ist wie die Musterlösung oder eine Gegenprobe, nicht nur, ob sie sich so verhält; ein Sprachmodell liest dafür einen kurzen Text besser als JSON mit Positionen. Freitext der Schaltung bleibt draußen, damit eine Abgabe einem Sprachmodell, das den Text liest, nichts unterschieben kann.
- Die Abnahme in der Frage prüft nur Kennzeichen und Form, nicht, ob die Schaltung zur Zahlenliste passt. Wer Versuche durchsieht, will beides wissen; die Bibliothek sagt es getrennt.

## Verworfen

- **Nur den Text von `elektro_logik_bewerten` nutzen:** Ein Programm müsste Punkte und Verletzungen aus Prosa lesen; jede Änderung des Wortlauts bräche es.
- **Ein Werkzeug mit JSON-Ausgabe allein:** Es setzt das Plugin und moocp voraus und lässt sich nicht ohne die KI als Zwischenschicht aufrufen. Ein Programm soll ohne sie rechnen können.
- **Das Kennzeichen in Dart nachbauen:** Zwei Umsetzungen derselben Prüfsumme laufen auseinander; der Hash in der Frage und im Editor ist die des JS-Kerns.
- **Aufbauvergleich mit logischen Umformungen** (De Morgan, doppelte Negation, NICHT-Baustein gleich negiertem Eingang, Negation am Ausgang gleich Negation am einzigen gespeisten Eingang): Ob zwei verschieden gebaute Lösungen gleichwertig sind, sagen das Verhalten (`Pruefkern.vergleiche`) und das Ermessen der Lehrkraft. Jede Umformung macht „gleich“ unsicherer und den Vergleich zu einem zweiten, schwächeren Verhaltensvergleich.
- **Geteilte Teilschaltung gleich zwei Kopien:** Zwei Kopien eines RS können beim Einschwingen einen kurzen Puls verschieden fangen; „gleich“ wäre dann falsch.
- **Merker nach Nummer gleichsetzen** (M2 statt M1): Merker sind die benannten Punkte, an denen die Normalform ansetzt und Rückführungen bricht; ohne sie hinge die Normalform von sich selbst ab.
- **Die Bibliothek liest Versuche selbst (Moodle-Zugang, Dateien):** widerspricht [ADR 0006](0006-kein-eigener-moodle-zugang.md); wer die Versuche hat, reicht sie als Zeichenketten herein.
