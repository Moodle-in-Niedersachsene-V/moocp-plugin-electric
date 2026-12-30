# 0011 Bewertung ausprobieren statt beurteilen

Status: gilt. Löst in [ADR 0009](0009-punkte-nur-nach-verhalten.md) den Absatz „Modus ‚Bewertung prüfen‘“ und den verworfenen Punkt „Den Modus ‚Bewertung prüfen‘ streichen“ ab; alles andere dort gilt weiter. Der verworfene Punkt „Eine Vorschau der Schüleransicht“ ist durch [ADR 0033](0033-ausprobieren-ohne-moodle.md) teilweise abgelöst.

## Entscheidung

**Kein Pflichtschritt mehr.** Der Modus „Bewertung prüfen“ entfällt mit seiner Seite, seinem Werkzeug (`elektro_logik_bewertung_pruefen`), den Urteilen der Lehrkraft und den Probelösungen zum Durchsehen. Nach dem Ableiten der Anforderungen geht es ohne Urteile der Lehrkraft weiter zum Erzeugen.

**Die KI prüft das Schema an unfertigen Lösungen.** `elektro_logik_pruefen` bewertet zusätzlich die leere Schaltung und je Ausgang die Teillösung (Musterlösung ohne diesen Ausgang). Bekommt die leere Schaltung Punkte, ist das eine Meldung der Prüfung. Die Punkte der Teillösungen stehen als Tatsachen in der Antwort; die KI beurteilt sie und spricht die Lehrkraft nur an, wenn etwas auffällt.

**Die Lehrkraft liest das Schema.** Die KI legt es als Tabelle in Worten vor (Anforderung und Punkte, keine Ausdrücke) und fragt einmal, ob die Gewichtung passt. Die Gewichte sind das, was die Lehrkraft am Schema entscheiden kann.

**Die Lehrkraft kann die Bewertung ausprobieren.** Der Erstellmodus bekommt eine dritte Seite „Ausprobieren“: eine freie Schaltung, die nicht zur Aufgabe gehört, mit „Lösung prüfen“ gegen die Anforderungen und derselben Rückmeldung, die Lernende bekommen. Die KI bietet das nach dem Ableiten einmal an; es ist freiwillig.

**Debug-Informationen überall, bei Lernenden versteckt.** Im Erstellmodus ist der Knopf „Debug-Informationen kopieren“ sichtbar. Auf Seiten, die auch Lernende sehen (Schülermodus, Rückblick auf einen Versuch), erscheint er erst nach fünfmaligem Betätigen der Statuszeile. Dort enthält der Text nie mehr, als die Seite Lernenden zeigen darf: Musterlösung und Gegenproben nur, wenn der Schalter „Musterlösung“ gesetzt ist.

**Wer Punkte vergibt, bleibt wie in ADR 0009.** Der Algorithmus bewertet überall, in der STACK-Frage wie im Element. In einer Übung genügt das. In einer benoteten Prüfung sind seine Punkte eine Vorprüfung: Die Lehrkraft sieht die Versuche durch und trägt Abweichungen mit „Bewertung überschreiben“ ein, allein oder mit einem Vorschlag einer KI, den sie bestätigt.

## Gründe

- **Die Urteile änderten selten etwas.** Wo die Lehrkraft mehr Punkte wollte, als die Schaltung an Verhalten zeigt, konnte kein Schema das erfüllen (ADR 0009); der Modus konnte das nur mitteilen. Wo ein Schema etwas ändern kann, stimmten die Punkte in der Regel schon.
- **Der Aufwand stand dazu in keinem Verhältnis.** Bis zu fünf Urteile vor jedem Erzeugen, und es ist fraglich, ob jede Lehrkraft sie sorgfältig abgibt. Ein Pflichtschritt, der durchgeklickt wird, sichert nichts.
- **Was der Modus sichern sollte, braucht kein Urteil der Lehrkraft.** Sein Zweck nach ADR 0009 war, zu viele Punkte für unfertige Lösungen zu finden. Ob ein leeres Blatt Punkte bekommt, ist eine Tatsache; die Prüfung stellt sie fest.
- **Ausprobieren hat sich bewährt, Beurteilen nicht.** Hilfreich war, eine bestimmte Lösung zu bauen, ihre Bewertung zu sehen und bei einem seltsamen Ergebnis die Debug-Informationen an die KI zu geben. Das bleibt.
- **Ein Versuch mit KI-Bewertung** an der Aufgabe „Steuerung einer Steinmühle“ (32 Punkte, fünf Probelösungen, je drei Läufe mit und ohne vorgegebenen Maßstab; die KI bekam die Tatsachen des Kerns): Bei drei Lösungen vergab die KI in allen Läufen dieselben Punkte wie der Algorithmus (14, 30, 30). Bei einem gefährlichen Einzelfehler (Mühle läuft ohne Befehl an) war sie strenger (20 bis 21 statt 24). Nur bei der Lösung, in der ein offener Setzeingang die ganze Anlage stilllegt, wich sie stark ab (Algorithmus 0) und streute dabei selbst: 17, 24, 24 ohne Maßstab, 26, 26, 30 mit Maßstab. Das bestätigt ADR 0009: Der Algorithmus ist als Vorprüfung verlässlich, und das Urteil über solche Fälle ist Ermessen, das nicht wiederholbar ausfällt und deshalb bei der Lehrkraft bleibt.

## Verworfen

- **Den Modus verkleinert als eigene Seite behalten** (nur eigene Lösungen, ohne Urteile): eine zweite Seite, ein zweites Werkzeug und ein eigener Schritt im Ablauf für etwas, das im Erstellmodus eine weitere Seite ist. Dort stehen auch die Schalter für Lernende.
- **Eine Vorschau der Schüleransicht vor dem Einspielen** (als Schritt im Ablauf weiter verworfen; die Ansicht selbst gibt es seit [ADR 0033](0033-ausprobieren-ohne-moodle.md) zum Kennenlernen und Ansehen)**:** Sie wäre nicht das, was Lernende sehen (ohne STACK, Moodle-Rahmen, Fragenverhalten und Abgabe), und verdoppelt die Vorschau in Moodle. Wird die Runde über Moodle lästig, weil ein Schalter falsch steht, ist das eine eigene Entscheidung.
- **Die Probelösungen mit Einzelfehler weiter berechnen und der KI geben:** Sie kosten im Plugin bei großen Aufgaben rund 40 Sekunden, und ihre Punkte folgen aus dem Verhalten; was daran auffiele, wäre wieder ein Urteil über die Schwere eines Fehlers.
- **Den Debug-Knopf Lernenden offen zeigen:** Er lenkt ab, und niemand außer der Lehrkraft braucht ihn. Verstecken ist kein Schutz; der Schutz ist, dass der Text nur enthält, was die Seite ohnehin zeigen darf.
- **Die KI statt des Algorithmus bewerten lassen:** siehe den Versuch oben und ADR 0009 („Die KI bewertet Prüfungen allein“).
