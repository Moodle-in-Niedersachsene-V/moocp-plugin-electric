# 0015 Elektrische Simulation ohne Ströme

Status: gilt.

Lernende sollen sehen, ob ihr Plan tut, was er soll: welches Schütz anzieht, welche Leuchte leuchtet, in welche Richtung der Motor läuft, wo ein Kurzschluss entsteht und welches Schutzorgan auslöst. Bauteilwerte (Widerstände, Leistungen, Nennströme) trägt niemand ein, und die Steuerungstechnik in der Schule fragt nach „an“ und „aus“, nicht nach Ampere.

## Entscheidung

**Potentialknoten statt Ströme.** In einer Stellung (welche Betätigungen betätigt, welche Schutzorgane ausgelöst, welche Spulen angezogen sind) werden die Netze des Plans ([ADR 0014](0014-leitungen-sind-geometrie.md)) über alle geschlossenen Kontakte und leitenden Pole zu Potentialknoten vereinigt. Jeder Knoten trägt die Menge der Leiter der Schienen, die in ihm liegen. Ströme und Spannungen werden nicht berechnet.

**Verbraucher.** Eine Spule oder Leuchte ist unter Spannung, wenn am Knoten ihres einen Anschlusses genau ein Potential liegt und es ein Außenleiter ist und am Knoten des anderen genau N. Ein Knoten mit zwei Potentialen hat kein bestimmtes Potential; was an einem kurzgeschlossenen Knoten hängt, ist nicht unter Spannung. Ein Verbraucher zwischen zwei Außenleitern (etwa eine Spule für 400 V) gilt als nicht unter Spannung, denn die Spezifikation verlangt den Weg nach N; die Anzeige sagt „liegt zwischen zwei Außenleitern“. Liegen am Rückleiter N und PE zusammen, ist er nicht „genau N“: Der Verbraucher gilt als nicht unter Spannung, und die Anzeige sagt „Der Rückleiter N ist mit PE verbunden“. Der Drehstrommotor mit drei Klemmen läuft, wenn an ihnen drei verschiedene Außenleiter liegen, die Drehrichtung folgt der Phasenfolge. Der Motor mit sechs Klemmen kennt Stern und Dreieck aus der Lage der Außenleiter an seinen Wicklungsenden; sind Stern- und Dreieckschütz zugleich zu, liegen drei Außenleiter in einem Knoten, und das ist ein Kurzschluss wie jeder andere, ohne eigene Regel.

**Diagnosen ohne Wirkung.** Für einen Verbraucher, der nicht unter Spannung ist, aber nach seinem Anschluss welche haben könnte, nennen Anzeige und Bericht den Grund („in Reihe mit …“, „Rückleiter fehlt“, „PE ist kein Rückleiter“, „liegt zwischen zwei Außenleitern“, „Der Rückleiter N ist mit PE verbunden“). Die Diagnose ändert nichts am Verhalten.

**Kurzschluss.** Ein Kurzschluss ist ein Knoten mit zwei verschiedenen Potentialen aus L1, L2, L3, N und PE; N und PE zusammen sind keiner.

**Welches Schutzorgan auslöst.** Ein Schutzorgan mit Kurzschlussschutz (Sicherung, Leitungsschutzschalter, Motorschutzschalter, nicht das Motorschutzrelais) löst aus, wenn einer seiner geschlossenen Pole Kurzschlussstrom führt: Ohne diesen einen Pol erreichen seine beiden Enden verschiedene Potentiale. Von zwei parallelen Sicherungen lösen beide aus, ein Schutzorgan in einem toten Zweig nicht. Löst bei einem Kurzschluss keines aus, ist er ungeschützt und bleibt bestehen. Die Regel nähert von oben, in drei Punkten: Hängt ein Schutzorgan in einer Schleife an einem kurzgeschlossenen Knoten (auch über einen geschlossenen Kontakt oder ein zweites Schutzorgan), löst es aus, obwohl durch es kein Strom fließt. Von zwei Sicherungen in Reihe lösen beide aus; Selektivität kennt der Kern nicht, weil niemand Nennströme einträgt. Eine dreipolige Schmelzsicherung löst als Ganzes aus, auch wenn nur ein Pol den Kurzschluss führt. Alle drei machen das Ergebnis strenger, nie großzügiger, und sind hingenommen.

**Hilfskontakte von Schutzorganen.** Bei Sicherung, Leitungsschutzschalter und Motorschutzschalter folgen die Hilfskontakte den Hauptkontakten: Ein Schließer 13-14 ist zu, solange das Gerät eingeschaltet ist, und öffnet beim Auslösen. Beim Motorschutzrelais, dessen Hauptstrombahnen immer leiten, folgen sie dem Auslösen: 95-96 öffnet, 97-98 schließt. Die Bibliothek nennt je Schutzorgan, wem seine Hilfskontakte folgen und ob es Kurzschlussschutz hat.

**Einschwingen.** Nach jedem Ereignis schaltet der Plan in Durchläufen, bis nichts mehr schaltet. Löst in einem Durchlauf ein Schutzorgan aus, greift zuerst der Schutz, dann wird neu beurteilt. Sonst werden alle Spulen aus derselben Stellung beurteilt und schalten gemeinsam; eine Reihenfolge nach Plan oder Kennung gibt es nicht. Der Kern merkt sich den Zustand jedes Durchlaufs; wiederholt sich einer, schwingt der Plan (Flatterschaltung), und die Bewertung endet mit 0 Punkten wie bei der Logikaufgabe. Das Ergebnis hängt nicht von der Reihenfolge in der Datei ab; der Kern kennt keine Uhr und keinen Zufall.

**Überlappungsprobe.** Zieht in einem Durchlauf ein Schütz an, während ein anderes abfällt, prüft der Kern den Augenblick, in dem das neue schon zu und das alte noch nicht auf ist, auf Kurzschluss. Ein Kurzschluss in diesem Augenblick löst Schutzorgane aus und zählt als Kurzschluss des Schritts. Eine Wendeschützschaltung ohne Schützverriegelung, die über einen Taster mit Öffner und Schließer umgeschaltet wird, ist damit ein Kurzschluss; eine mit Schützverriegelung ist nie betroffen, denn bei ihr schließt der Öffner des alten Schützes im Kreis der neuen Spule erst, wenn das alte abgefallen ist, und das neue zieht einen Durchlauf später an. Dasselbe gilt für die Ausgänge eines Bauteils mit Innenleben ([ADR 0020](0020-editoren-sind-komponenten.md)). Geprüft wird nur die eine Zwischenstellung „alles Neue schon zu, alles Alte noch nicht auf“; ziehen in einem Durchlauf zwei Schütze an, während eines abfällt, bleibt ein Kurzschluss unentdeckt, der nur in einer anderen Zwischenstellung entsteht. Das ist hingenommen: Die Probe soll den Fall der fehlenden Schützverriegelung finden, und dort fällt ein Schütz ab, während eines anzieht.

## Gründe

- Auf dieser Stufe zählt, ob etwas anzieht, leuchtet oder läuft. Eine Rechnung mit Strömen bräuchte Bauteilwerte, die niemand angibt, und sagte Lernenden nicht mehr.
- Gemeinsames Schalten aller Spulen macht das Ergebnis unabhängig von Zeichenreihenfolge und Kennungen. Im Stromlaufplan gibt es keine Reihenfolge der Bausteine wie im Funktionsplan; jede gewählte wäre willkürlich.
- Ohne die Überlappungsprobe gälte eine Wendeschütz- oder Stern-Dreieck-Schaltung ohne Schützverriegelung als sicher, sobald ein Kontakt beide Spulen umschaltet. Das wäre großzügiger als eine Lehrkraft. Eine richtig verriegelte Schaltung schaltet nie beide im selben Durchlauf und löst keinen Fehlalarm aus.
- Die Regel für das Auslösen ist unabhängig von der Reihenfolge und kurz; sie unterscheidet sich vom genauen Weg-Test nur in einem Fall, den Schulschaltungen nicht haben.

## Verworfen

- **Ströme und Spannungen berechnen:** braucht Bauteilwerte und Numerik und beantwortet keine Frage, die diese Aufgaben stellen.
- **Spulen nacheinander in der Reihenfolge des Plans schalten,** wie es der Kern der Logikaufgabe tut: Der Plan hat keine solche Reihenfolge; das Ergebnis hinge von der Zeichenreihenfolge oder den Kennungen ab.
- **Jede mögliche Schaltreihenfolge durchsuchen:** Der Zustandsraum wächst stark, und die Gegenbeispiele kann niemand mehr lesen. Die Überlappungsprobe deckt den Fall ab, um den es geht.
- **Schutzorgane auf einem kürzesten Weg auslösen lassen:** hängt von der Zeichenreihenfolge ab.
- **Genauer Weg-Test über zweifach zusammenhängende Teilgraphen:** mehr Code für einen Unterschied, der nur bei einer Schleife an einem kurzgeschlossenen Knoten auftritt.
- **Feste Obergrenze für die Durchläufe als Zeichen für Schwingen:** Eine große Schaltung, die zur Ruhe kommt, aber viele Durchläufe braucht, gälte als Flatterschaltung und bekäme 0 Punkte.
