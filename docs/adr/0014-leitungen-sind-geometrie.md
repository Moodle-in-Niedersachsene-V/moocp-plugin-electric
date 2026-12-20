# 0014 Leitungen sind Geometrie

Status: Entwurf.

Im Stromlaufplan zeichnen Lernende Leitungen von Anschluss zu Anschluss, zur Schiene oder auf eine vorhandene Leitung; der Editor führt sie rechtwinklig und setzt den Verbindungspunkt selbst. Bewertet, gedruckt und wieder geladen werden muss genau das, was gezeichnet ist.

## Entscheidung

**Eine Leitung ist ein gespeicherter Linienzug.** Sie besteht aus waagerechten und senkrechten Abschnitten mit Punkten auf dem Raster von 10 Pixeln. Wer verbunden ist, folgt allein aus der Lage, nach einer einzigen Regel, die Kern und Zeichencode gleich anwenden:

> Ein Punkt ist mit einer Linie verbunden, auf der er liegt. Punkte sind die Anschlüsse der Bauteile und die beiden Endpunkte jeder Leitung. Linien sind die Abschnitte jeder Leitung und die Linie jeder Schiene. Zwei Anschlüsse auf demselben Rasterpunkt sind verbunden. Zwei Leitungen, die sich nur kreuzen (kein Endpunkt am Kreuzungspunkt), sind nicht verbunden. Zwei Leitungen, die ein Stück aufeinander liegen, sind verbunden.

Die Netze des Plans entstehen daraus in ganzen Zahlen und unabhängig von der Reihenfolge der Bauteile und Leitungen in der Datei. Eine Schiene bringt ihren Leiter (L1, L2, L3, N oder PE) als Potential in ihr Netz.

**Kein Verbindungspunkt als Objekt.** Endet eine Leitung auf einer anderen, liegt ihr Endpunkt auf ihr; mehr braucht es nicht. Der Editor zeichnet einen Punkt, wo drei oder mehr Richtungen zusammenkommen. Ein Bauteil „Verbindungspunkt“ und eine Liste von Knoten gibt es nicht.

**`von` und `nach` nur als Eingabe.** Eine Leitung darf ohne Punkte als `von`/`nach` mit Bauteil und Anschluss, Schiene oder Leitung angegeben werden. Der Kern verbindet diese Enden logisch; der Editor verlegt sie beim Laden und schreibt danach nur noch Punkte. Die Lage der Bauteile ist immer angegeben; einen automatischen Satz des Plans gibt es nicht.

**Folgen.** Was eine Leitung in der Zeichnung kreuzt, ohne dort zu enden, ist elektrisch getrennt. Löscht jemand eine Leitung, hat die andere nur ein freies Ende; nichts hängt in der Luft, und keine Kennung ändert sich. Legt jemand ein Bauteil so auf eine Leitung, dass zwei seiner Anschlüsse darauf liegen, schneidet der Editor die Leitung zwischen ihnen auf. Verschiebt jemand ein Bauteil, verlegt der Editor die angeschlossenen Leitungen neu und rückt Enden nach, die auf ihnen lagen. Gesperrte Teile der Vorgabe behalten ihre Kennung und ihre Lage.

## Gründe

- Was gezeichnet ist, wird bewertet und gedruckt. Ein Stand von Lernenden ist ohne weitere Daten vollständig, und der Druck ohne Browser braucht keinen eigenen Wegsucher.
- Der Verbindungspunkt, den Lernende wählen (Spezifikation, Entscheidung 15), lässt sich nur speichern, wenn die Lage der Leitung gespeichert ist.
- Gesperrte Leitungen der Vorgabe bleiben über ihre Kennung stabil, weil keine Bearbeitung eine Leitung in zwei neue zerlegt.
- Die KI schreibt Entwürfe und Gegenproben. Enden in der Art einer Netzliste sind dabei robust, Koordinaten von Knicken nicht.

## Verworfen

- **Logische Leitungen mit berechnetem Weg** wie im Logikeditor: Alle Wege springen, sobald sich etwas bewegt, und der gewählte Verbindungspunkt lässt sich nicht speichern.
- **Knoten als eigene Objekte, an denen Leitungen geteilt werden:** Beim Teilen ändern sich Kennungen; das bricht das Sperren über die Kennung und verlangt eine Buchführung über Knoten, die nichts zur Bewertung beiträgt.
