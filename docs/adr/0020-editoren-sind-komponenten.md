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

**Bauteile mit Innenleben.** Ein Eintrag der Bauteilbibliothek kann ein Innenleben unter einem Namen erklären, und ein solches Bauteil trägt dessen Daten undurchsichtig im Plan. Der Kern kennt das Verhalten nur über Funktionen, die unter diesem Namen angemeldet werden. Vier sind nötig: aus den Daten einen Anfangszustand erzeugen (mit Fehlern, die den Plan ungültig machen), einen Schritt rechnen (welche Eingänge erregt sind → neuer Zustand, Ausgänge, ob es stabil ist), einen Schlüssel für die Suche liefern und die ausstehenden Ereignisse nennen. Freiwillig sagen weitere, was am Innenleben für die Bewertung zählt (Prüfform), wie die Klemmen darin heißen und welche benutzt sind, wie groß es ist und welche Signale gerade darin anliegen. Die Bibliothek erklärt die Klemmen: zwei für die Versorgung, die Eingänge, die Paare der Ausgangskontakte und ihre Namen für die Zuordnungsliste ([ADR 0025](0025-zuordnungsliste-erklaert-die-eigene-loesung.md)).

Elektrisch gilt dieselbe Regel wie für jeden Verbraucher ([ADR 0015](0015-elektrische-simulation-ohne-stroeme.md)): Das Bauteil ist versorgt, wenn an der einen Versorgungsklemme genau ein Außenleiter und an der anderen genau N liegt; ein Eingang ist erregt, wenn das Bauteil versorgt ist und an ihm genau ein Außenleiter liegt; ein Ausgangskontakt leitet, solange sein Ausgang 1 ist. Der Kern ruft den Schritt im selben Durchlauf wie die Beurteilung der Spulen, und die Ausgänge schalten mit ihnen, auch in der Überlappungsprobe. Ohne Versorgung sind alle Ausgänge 0, und der Zustand ist wieder der erzeugte. Der innere Zustand gehört zum Zustand des Plans.

**Zeit kommt von außen.** Bauteile mit Innenleben haben keine Zeitgeber und lesen keine Uhr. Der Schritt bekommt als Umwelt die Laufzeit, die Stellung der Schaltuhren und den Keim des Zufalls übergeben und ist bei gleichen Argumenten idempotent. Zeitereignisse plant die Zeitbasis der Simulation des Plans ein ([ADR 0030](0030-eine-zeitbasis.md)). Ein Innenleben mit Zeit meldet freiwillig zusätzlich, wie ein Ablauf wirkt, welche Schaltuhren es hat, wann ihr nächster Schaltpunkt ist und welche Übergänge sie in der Suche haben. Nur dann trägt der Zustand des Plans die Umwelt; in seinem Schlüssel stehen die Stellung der Schaltuhren, nicht Laufzeit und Keim. Ohne Versorgung gilt der Anfangszustand, die Uhr läuft weiter.

**Querverweise.** Der übersetzte Plan hält zu jedem Anschluss sein Netz und zu jedem Netz die Anschlüsse mit Kennzeichen und Text. „Was hängt an Eingang I3“ ist damit eine Abfrage auf diesen Tabellen.

**Folgen.** Das eine Bauteil mit Innenleben ist die LOGO! 230RCE; wie sie bearbeitet, angezeigt und bewertet wird, steht in [ADR 0024](0024-logo-als-bauteil-im-stromlaufplan.md). Die Schnittstelle selbst ist zusätzlich mit einer Testattrappe geprüft.

## Gründe

- Mehrere Editoren stehen auf einer Seite. Ids, Listener und Zustand, die sich zwei Instanzen teilen, lassen sie einander stören: doppelte Ids, ein Menü, das in der falschen Instanz schließt, eine Meldung, die jede Instanz zeigt.
- Eine schmale Schnittstelle für ein Bauteil mit eigenem Verhalten ist nicht ohne Eingriff in Einschwingen, Zustand und Suche nachzurüsten; alles darüber hinaus wäre Vorrat ohne Anforderung.
- Dieselbe elektrische Regel für Versorgung und Eingänge braucht keine zweite Physik für das neue Bauteil.

## Verworfen

- **Eine geteilte Ansicht von Plan und Programm** zum Bearbeiten: im Rahmen einer Testfrage zu eng für beide ([ADR 0024](0024-logo-als-bauteil-im-stromlaufplan.md)).
- **Zeitgeber im Innenleben:** Plan und Programm liefen auseinander und ließen sich in Tests nicht von Hand stellen ([ADR 0030](0030-eine-zeitbasis.md)).
- **Eine Editor-Instanz je Seite als globales Objekt:** schließt mehrere Fragen mit Editor auf einer Seite aus. Das globale Objekt der Seiten des Erstellmodus bleibt Bindeglied der Seite; der Editorcode selbst liest es nie.
