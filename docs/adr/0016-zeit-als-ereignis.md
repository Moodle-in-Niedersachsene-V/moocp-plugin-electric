# 0016 Zeit als Ereignis

Status: Entwurf.

Zeitrelais (anzug- und abfallverzögert) gehören zur Stern-Dreieck-Schaltung und zu vielen Aufgaben der verbindungsprogrammierten Steuerung. In der Simulation sollen Lernende die eingestellte Zeit ablaufen sehen. Die Bewertung durchsucht dagegen alle erreichbaren Zustände wie bei der Logikaufgabe, und in diesem Zustandsraum gibt es keine Sekunden.

## Entscheidung

**Ein Zeitrelais hat keinen Zusatzzustand.** Ob seine Zeit läuft, folgt aus dem Zustand: anzugverzögert, wenn die Spule unter Spannung ist und das Relais noch nicht angezogen hat; abfallverzögert, wenn sie es nicht mehr ist und das Relais noch angezogen ist. Der Kern nennt zu jedem Zustand die ausstehenden Zeitabläufe.

**In der Bewertung ist der Ablauf einer Zeit ein Ereignis** wie ein Tastendruck: Ein ausstehender Ablauf ist ein weiterer möglicher Schritt der Suche, jede Reihenfolge der Ereignisse wird untersucht, Sekunden werden nie verglichen. Geprüft wird, was vor und nach dem Ablauf gilt. `steigt(K1)` ist der Augenblick, in dem ein anzugverzögertes Relais schaltet, `faellt(K1)` der, in dem ein abfallverzögertes abfällt; die Sprache der Anforderungen bekommt dafür nichts Neues. Ein Gegenbeispiel nennt den Schritt als „Die Zeit von K1 läuft ab“.

**In der Simulation laufen echte Sekunden, mit einer Uhr je Editor.** Nach jedem Schritt vergleicht die Steuerung der Simulation die ausstehenden Abläufe mit denen davor: Ein neuer bekommt seine Frist aus dem eingestellten Zeitwert, einer, der nicht mehr aussteht, wird verworfen; ein einziger Takt führt fällige Abläufe als Schritt aus und zeigt die Restzeit an der Spule. Zeit und Takt lassen sich von außen vorgeben, sodass Tests die Zeit von Hand weiterstellen. Bauteile mit Innenleben haben keine eigenen Zeitgeber; ihre ausstehenden Ereignisse meldet der Kern über dieselbe Schnittstelle, und dieselbe Uhr plant sie ein ([ADR 0020](0020-editoren-sind-komponenten.md)).

**Allgemein genug für spätere Zeitbausteine.** Die Suche der Bewertung kennt eine Maschine nur über ihre Schnittstelle, und zu dieser gehört, welche Zeitereignisse in einem Zustand ausstehen. Ein Kern der Logikaufgabe mit Zeitbausteinen könnte sie bedienen. Für ihn wird jetzt nichts gebaut; die Logikaufgabe behält ihre eigene Suche, und Zeitbausteine gehören nicht zu dieser Funktion.

**Der Zeitwert ist Form.** Nennt die Aufgabe für ein Zeitrelais einen Sollwert, prüft ihn die Formregel für Zeitrelais ([ADR 0013](0013-formregeln-mit-eigenen-punkten.md)); auf das Verhalten in der Bewertung hat er keinen Einfluss.

**Bekannte Grenze.** Zwei Relais, die im selben Schritt zu laufen beginnen, werden in beiden Reihenfolgen ihres Ablaufs untersucht, auch wenn ihre Zeiten verschieden sind. Ein Plan, der nur richtig ist, weil 3 s kürzer sind als 5 s, fällt durch. Das ist strenger als eine Lehrkraft und damit hingenommen; der Skill sagt der Lehrkraft, dass Anforderungen nicht davon abhängen dürfen, welches von zwei gleichzeitig gestarteten Zeitrelais zuerst abläuft. Die kleinste spätere Abhilfe wäre eine Reihenfolgebedingung für Zeitrelais, die im selben Schritt starten. Zeitereignisse eines Bauteils mit Innenleben meldet der Kern schon, ausführen kann er sie noch nicht; sie kommen mit dem ersten Bauteil, das sie braucht.

## Gründe

- Der Unterricht fragt, was nach Ablauf der Zeit gilt, nicht, wie viele Sekunden es sind. Ein Ereignis passt in die vorhandene Suche über erreichbare Zustände, ohne dass sich Sprache oder Bericht ändern.
- Ein abgeleiteter Zustand „Zeit läuft“ hält den Zustandsraum klein; es gibt nichts, das neben den angezogenen Relais gespeichert werden müsste.
- Eine einzige Uhr hält Plan und ein späteres eingebettetes Programm im Gleichtakt und lässt sich in Tests vorgeben.

## Verworfen

- **Suche mit Uhren und Sekunden** (zeitbewertete Zustände): Der Zustandsraum wird groß, Gegenbeispiele mit Zeitpunkten liest niemand, und die Aufgaben fragen nicht danach.
- **Sekunden in der Bewertung vergleichen:** Ein Plan wäre falsch, weil eine Zahl anders ist, nicht weil er anders schaltet; ob der Zeitwert stimmt, ist eine Formfrage.
- **Eigene Zeitgeber in Bauteilen mit Innenleben:** zwei Uhren laufen auseinander, Plan und Programm zeigten verschiedene Zeitpunkte, und Tests könnten die Zeit nicht von Hand stellen.
