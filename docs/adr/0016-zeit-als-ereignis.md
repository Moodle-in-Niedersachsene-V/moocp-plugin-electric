# 0016 Zeit als Ereignis

Status: gilt für `immer`-Anforderungen und die Simulation. Anforderungen mit Zeitpunkten (`zeitablauf`) regelt [ADR 0029](0029-zeitbausteine-und-zeitablauf.md).

Zeitrelais (anzug- und abfallverzögert) gehören zur Stern-Dreieck-Schaltung und zu vielen Aufgaben der verbindungsprogrammierten Steuerung. In der Simulation sollen Lernende die eingestellte Zeit ablaufen sehen. Eine `immer`-Anforderung durchsucht dagegen alle erreichbaren Zustände, und in diesem Zustandsraum gibt es keine Sekunden.

## Entscheidung

**Ein Zeitrelais hat keinen Zusatzzustand.** Ob seine Zeit läuft, folgt aus dem Zustand: anzugverzögert, wenn die Spule unter Spannung ist und das Relais noch nicht angezogen hat; abfallverzögert, wenn sie es nicht mehr ist und das Relais noch angezogen ist. Der Kern nennt zu jedem Zustand die ausstehenden Zeitabläufe.

**In der Suche ist der Ablauf einer Zeit ein Ereignis** wie ein Tastendruck: Ein ausstehender Ablauf ist ein weiterer möglicher Schritt, jede Reihenfolge der Ereignisse wird untersucht, Sekunden werden nie verglichen. Geprüft wird, was vor und nach dem Ablauf gilt. `steigt(K1)` ist der Augenblick, in dem ein anzugverzögertes Relais schaltet, `faellt(K1)` der, in dem ein abfallverzögertes abfällt; die Sprache der Ausdrücke bekommt dafür nichts Neues. Ein Gegenbeispiel nennt den Schritt als „Die Zeit von K1 läuft ab“.

**In der Simulation läuft die eingestellte Zeit ab.** Nach jedem Schritt vergleicht die Steuerung der Simulation die ausstehenden Abläufe mit denen davor: Ein neuer bekommt seine Frist aus dem eingestellten Zeitwert, einer, der nicht mehr aussteht, wird verworfen; fällige Abläufe werden als Schritt ausgeführt, die Restzeit steht an der Spule. Ereignisse eines Bauteils mit Innenleben gehen über dieselbe Schnittstelle ([ADR 0020](0020-editoren-sind-komponenten.md)); worauf alle Fristen laufen, regelt [ADR 0030](0030-eine-zeitbasis.md).

**Die Suche kennt keine Zeit.** Die allgemeine Suche der Bewertung kennt eine Maschine nur über ihre Schnittstelle, und zu dieser gehört, welche Zeitereignisse in einem Zustand ausstehen; Sekunden kennt sie nicht. Die Logikaufgabe behält ihre eigene Suche; ihre Zeitbausteine sind auch dort Ereignisse ([ADR 0029](0029-zeitbausteine-und-zeitablauf.md)).

**Der Zeitwert ist für `immer` ohne Einfluss.** Nennt die Aufgabe für ein Zeitrelais einen Sollwert, prüft ihn die Formregel für Zeitrelais ([ADR 0013](0013-formregeln-mit-eigenen-punkten.md)). Auf das Verhalten wirkt er nur in `zeitablauf`.

**Bekannte Grenze.** Zwei Relais, die im selben Schritt zu laufen beginnen, werden in beiden Reihenfolgen ihres Ablaufs untersucht, auch wenn ihre Zeiten verschieden sind. Ein Plan, der nur richtig ist, weil 3 s kürzer sind als 5 s, fällt bei `immer` durch. Das ist strenger als eine Lehrkraft und damit hingenommen; der Skill sagt der Lehrkraft, dass `immer`-Anforderungen nicht davon abhängen dürfen, welches von zwei gleichzeitig gestarteten Zeitrelais zuerst abläuft.

## Gründe

- Meist fragt der Unterricht, was nach Ablauf der Zeit gilt, nicht, wie viele Sekunden es sind. Ein Ereignis passt in die Suche über erreichbare Zustände, ohne dass sich die Sprache der Ausdrücke oder der Bericht ändern.
- Ein abgeleiteter Zustand „Zeit läuft“ hält den Zustandsraum klein; es gibt nichts, das neben den angezogenen Relais gespeichert werden müsste.

## Verworfen

- **Die Suche mit Uhren und Sekunden** (zeitbewertete Zustände): siehe [ADR 0029](0029-zeitbausteine-und-zeitablauf.md).
- **Sekunden in `immer` vergleichen:** Ein Plan wäre falsch, weil eine Zahl anders ist, nicht weil er anders schaltet. Ob der Zeitwert stimmt, ist eine Formfrage oder die eines beschriebenen Ablaufs.
