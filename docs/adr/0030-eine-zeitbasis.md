# 0030 Eine Zeitbasis mit Laufzeit und Kalenderzeit

Status: gilt.

Zeitrelais im Plan, Verzögerungen und Impulsgeber der LOGO! messen Dauern; Wochen- und Jahresschaltuhr lesen Datum und Uhrzeit ([ADR 0029](0029-zeitbausteine-und-zeitablauf.md)). Zum Ausprobieren muss man die Uhr stellen können, und Plan und Programm dürfen dabei nicht auseinanderlaufen.

## Entscheidung

**Zwei Zeiten aus einer Basis.**

- Die **Laufzeit** in Millisekunden läuft nur vorwärts und treibt Zeitrelais, Verzögerungen und Impulsgeber.
- Die **Kalenderzeit** ist Laufzeit plus Versatz und treibt nur die Wochen- und Jahresschaltuhr. „Uhr stellen“ ändert nur den Versatz; laufende Zeiten laufen ungestört weiter.

Der Kalender rechnet in reinen Zahlen, ohne Zeitzone und Sommerzeit. Beim Start der Simulation wird einmal die Ortszeit des Rechners übernommen.

**Fristen.** Folgezeiten beginnen am Sollzeitpunkt des auslösenden Ereignisses, nicht am Takt. Vor jeder Bedienung, jedem Zurücksetzen und jedem Stellen der Uhr wird alles bis dahin Fällige ausgeführt. Das Ergebnis hängt so nie vom Takt ab.

**Unterbrechung während des Schaltens.** Verliert die Spule eines Zeitrelais nur während des Umschaltens der Schütze eines Schritts die Spannung und hat sie danach wieder, läuft seine Zeit weiter, in Simulation und Bewertung gleich: Die Wiederbereitschaftszeit eines Zeitrelais ist länger als die Umschaltzeit eines Schützes. Verglichen werden deshalb nur die ausstehenden Abläufe vor und nach dem Schritt. Ein Zeitbaustein der LOGO! dagegen liest jeden Zustand seiner Eingänge; zwei Verläufe eines Wettlaufs, die seine Zeit verschieden neu gestartet haben, bleiben zwei.

**Gleichzeitig Fälliges** läuft nacheinander, mit Einschwingen dazwischen: erst Schaltpunkte der Uhren, dann Relais in ihrer festen Reihenfolge im Plan, dann Zeitbausteine nach Platz des Bauteils im Plan und Platz im Programm. Jede solche Folge untersucht `immer` ohnehin; die Simulation zeigt also nichts, was die Bewertung nicht kennt.

**Die Uhr ist ein Gleichteil.** Zeitbasis und Uhr samt Stellfenster sind Editorteile beider Editoren ([ADR 0018](0018-gemeinsame-kern-und-editorteile.md)). Im Plan mit LOGO! gibt es genau eine Zeitbasis und eine Anzeige, die des Plans; die Programmanzeige ([ADR 0024](0024-logo-als-bauteil-im-stromlaufplan.md)) hat weder Uhr noch Takt. Angezeigt werden Datum und Uhrzeit mit Sekunden, wenn die Aufgabe Zeitbausteine anbietet; in einem reinen Relaisplan wirkt das Datum auf nichts. „Zurücksetzen“ schaltet neu ein und behält die gestellte Uhr. Beim Nachspielen eines Gegenbeispiels steht die Uhr und zeigt dessen Zeitpunkte.

## Gründe

- Eine einzige Zeitbasis hält Zeitrelais und LOGO! im Gleichtakt und lässt sich in Tests von Hand stellen.
- Wer die Uhr stellt, will eine Schaltuhr ausprobieren. Liefe die Laufzeit mit, liefen dabei alle Verzögerungen ab oder sprängen zurück.
- Ohne Zeitzone und Sommerzeit ist derselbe Ablauf auf jedem Rechner und in jeder Bewertung gleich.

## Verworfen

- **Eine eigene Uhr je Editor oder je Bauteil:** Plan und Programm zeigten verschiedene Zeitpunkte.
- **Pause und Zeitraffer:** Uhr stellen und kurze Zeitwerte reichen zum Ausprobieren.
