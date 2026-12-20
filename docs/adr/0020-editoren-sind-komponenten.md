# 0020 Editoren sind Komponenten; Bauteile mit Innenleben

Status: gilt.

In einem Test stehen oft mehrere Fragen auf einer Seite, und Logik- und Stromlaufplan-Editor können nebeneinander auf einer Seite stehen. Ein Bauteil im Stromlaufplan, das ein eigenes Verhalten mitbringt (etwa eine Kleinsteuerung mit Programm), müsste Einschwingen, Zustand und Suche des Kerns durchlaufen. Beides lässt sich nicht nachträglich einbauen, ohne Editoren und Kern umzubauen.

## Entscheidung

**Editoren sind Komponenten.** Beide Editoren bauen sich in einen gegebenen Container und lassen sich mehrfach in eine Seite setzen, ohne gemeinsamen Zustand:

- Jede Element-Id trägt die Nummer ihrer Instanz; die Nummern kommen aus einem einzigen Zähler je Seite, den beide Editoren benutzen.
- Kein Ereignis-Listener außerhalb der Wurzel des Editors, außer über die Liste zum Aufräumen der Instanz, die `beende` abarbeitet. Die Erfassung unerwarteter Fehler für die Debug-Informationen ist seitenweit und wird nur einmal je Seite eingerichtet.
- Kein veränderlicher Zustand auf Ebene der Datei außer diesem Zähler und dem Fehlerprotokoll.
- Die Größe kommt aus dem Container, nicht aus dem Fenster.
- Tastenkürzel hängen an der Wurzel; der Teil, der den Fokus hat, bekommt sie.
- Ansicht (Zoom), Auswahl und Verlauf (Rückgängig) gehören je einer Instanz.

**Bauteile mit Innenleben.** Ein Eintrag der Bauteilbibliothek kann ein Innenleben unter einem Namen erklären, und ein solches Bauteil trägt dessen Daten undurchsichtig im Plan. Der Kern kennt das Verhalten nur über vier Funktionen, die unter diesem Namen angemeldet werden: aus den Daten einen Anfangszustand erzeugen (mit Fehlern, die den Plan ungültig machen), einen Schritt rechnen (welche Eingänge erregt sind → neuer Zustand, Ausgänge, ob es stabil ist), einen Schlüssel für die Suche liefern und die ausstehenden Ereignisse nennen. Die Bibliothek erklärt die Klemmen: zwei für die Versorgung, die Eingänge und die Paare der Ausgangskontakte.

Elektrisch gilt dieselbe Regel wie für jeden Verbraucher ([ADR 0015](0015-elektrische-simulation-ohne-stroeme.md)): Das Bauteil ist versorgt, wenn an der einen Versorgungsklemme genau ein Außenleiter und an der anderen genau N liegt; ein Eingang ist erregt, wenn das Bauteil versorgt ist und an ihm genau ein Außenleiter liegt; ein Ausgangskontakt leitet, solange sein Ausgang 1 ist. Der Kern ruft den Schritt im selben Durchlauf wie die Beurteilung der Spulen, und die Ausgänge schalten mit ihnen, auch in der Überlappungsprobe. Ohne Versorgung sind alle Ausgänge 0, und der Zustand ist wieder der erzeugte. Der innere Zustand gehört zum Zustand des Plans und kommt unverändert in der Anzeige heraus.

**Eine Uhr.** Bauteile mit Innenleben haben keine Zeitgeber; ihre Zeitereignisse plant die Uhr der Simulation des Plans ein ([ADR 0016](0016-zeit-als-ereignis.md)).

**Querverweise.** Der übersetzte Plan hält zu jedem Anschluss sein Netz und zu jedem Netz die Anschlüsse mit Kennzeichen und Text. „Was hängt an Eingang I3“ ist damit eine Abfrage auf diesen Tabellen.

**Folgen.** Die Bibliothek enthält kein Bauteil mit Innenleben; die Schnittstelle ist mit einer Testattrappe bewiesen. Eine geteilte Ansicht von Plan und Programm gibt es nicht.

## Gründe

- Mehrere Editoren stehen auf einer Seite. Ids, Listener und Zustand, die sich zwei Instanzen teilen, lassen sie einander stören: doppelte Ids, ein Menü, das in der falschen Instanz schließt, eine Meldung, die jede Instanz zeigt.
- Eine schmale Schnittstelle für ein Bauteil mit eigenem Verhalten ist nicht ohne Eingriff in Einschwingen, Zustand und Suche nachzurüsten; alles darüber hinaus wäre Vorrat ohne Anforderung.
- Dieselbe elektrische Regel für Versorgung und Eingänge braucht keine zweite Physik für das neue Bauteil.

## Verworfen

- **Eine geteilte Ansicht von Plan und Programm bauen:** Keine Anforderung verlangt sie; gebaut, beruhte sie auf Annahmen über ein Bauteil, das es nicht gibt.
- **Zeitgeber im Innenleben:** zwei Uhren für Plan und Programm laufen auseinander und lassen sich in Tests nicht von Hand stellen.
- **Eine Editor-Instanz je Seite als globales Objekt:** schließt mehrere Fragen mit Editor auf einer Seite aus. Das globale Objekt der Seiten des Erstellmodus bleibt Bindeglied der Seite; der Editorcode selbst liest es nie.
