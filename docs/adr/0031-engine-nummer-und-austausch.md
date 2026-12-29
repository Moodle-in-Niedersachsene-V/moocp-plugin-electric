# 0031 Engine-Nummer, Austausch und alte Lösungen

Status: gilt.

Eine Aufgabe in Moodle enthält alles, womit sie läuft: Editor, Simulation, Prüfkern und Papierfassung, zusammen die **Engine**. Sie bleibt auf dem Stand, mit dem sie erzeugt wurde ([ADR 0004](0004-alles-am-einsatzort.md)). Damit Verbesserungen vorhandene Aufgaben erreichen, muss erkennbar sein, welche alt sind, und der Austausch darf weder Inhalt noch Bewertung noch gespeicherte Lösungen beschädigen.

## Entscheidung

**Der Austausch ersetzt nur die Engine.** Anforderungen, Punkte, Musterlösung, Anzeige-Schalter, der Text in Moodle und Einstellungen der Lehrkraft bleiben. Was sich nur mit geänderten Aufgabendaten aktualisieren ließe, geht an die KI, und die fragt zuerst die Lehrkraft.

**Eine eigene, fortlaufende Nummer.** Sie gilt für beide Aufgabenarten gemeinsam und ist unabhängig von der Version des Plugins. Sie steigt nur, wenn sich Code ändert, der nach Moodle geht. Ein Test vergleicht dafür einen Fingerabdruck der fertigen Ausgaben; für eine freigegebene Engine ist er fest. Aufgaben ohne Nummer haben die Engine 0.

**Eine gepflegte Liste** sagt je Nummer: ob die Aufgabendaten unverträglich sind, ab welcher Engine sie gespeicherte Lösungen öffnet und was neu ist. Beim Sprung über mehrere Nummern zählen alle dazwischen und die neue. Die Liste beginnt mit dem Schritt von 0 auf 1: Aufgabendaten verträglich, Lösungen ab Engine 0. Engine 1 bringt die Nummer mit und ändert weder die Bewertung noch das Format der Lösungen.

**Der Trockenlauf entscheidet.** Auch ohne unverträgliche Daten wird jede Aufgabe vor dem Austausch mit der neuen Engine nachgerechnet: Sie ist gültig, die Musterlösung bekommt die volle Punktzahl, und alle bekannten früheren Punkte (Testfälle der Frage, Soll-Punkte der Gegenproben) bleiben gleich. Die Liste urteilt über die Engine, der Trockenlauf über die einzelne Aufgabe. Hat ein Element keine Punkte zu vergleichen, weil ihm Musterlösung oder Anforderungen fehlen, genügt, dass es sich lesen und erzeugen lässt.

**Neue Engines öffnen alte Lösungen und wandeln sie beim Laden um.** Eine alte Simulation wird nie mitgeliefert. Musterlösungen je Nummer sind Testdaten; eine Engine muss alle öffnen, die sie laut Liste öffnet. Bei jeder neuen Nummer wird der Entwickler gefragt, ob die Unterstützung einer alten wegfallen darf; ohne ausdrückliches Ja bleibt sie. So wächst die Engine nur um kleine Umwandlungen und lässt sich trotzdem aufräumen.

**Jede Aufgabe trägt zwei Zahlen:** ihre Engine und die älteste, aus der noch Abgaben stammen können („Abgaben ab“). Die zweite bleibt beim Austausch stehen, denn eine Abgabe aus Engine 3 bleibt im Format von 3, auch wenn das Element inzwischen 5 hat. Sie entscheidet nur bei Elementen, die abgeben ([ADR 0026](0026-abgabe-ueber-den-abgabebaustein.md)): Öffnet die neue Engine Lösungen von dort nicht mehr, tauscht das Plugin nicht von selbst, sondern rät, bis Kursende zu warten. Ordnet die Lehrkraft es an, beginnt die Zahl neu. Eine STACK-Frage braucht das nicht: Ein begonnener Versuch behält seine Frageversion.

**Die Zahlen stehen neben der Aufgabe, nicht darin:** in der Frage als eigene Zeilen der Fragenvariablen, im Element als eigener JSON-Block. Das Aufgabenformat, ältere Fassungen des Plugins und die Bibliothek ([ADR 0012](0012-bewertung-als-bibliothek.md)) bleiben davon unberührt.

**Im Zweifel nicht schreiben.** Ausgangspunkt ist immer, was in Moodle steht. Lässt sich die Stelle von Rahmen, Papierfassung oder Editor nicht eindeutig erkennen, weil jemand sie bearbeitet hat, meldet das Plugin es.

## Verworfen

- **Die Version des Plugins als Nummer:** Sie steigt auch, wenn sich nur Werkzeuge oder Skills ändern; jede Aufgabe gälte dann als alt.
- **Je Aufgabenart eine Nummer:** Beide teilen sich Kern- und Editorteile ([ADR 0018](0018-gemeinsame-kern-und-editorteile.md)), und zwei Zählungen müssten für jede gemeinsame Änderung zugleich steigen. Der Text je Aufgabenart in der Liste sagt genug.
- **Den Fingerabdruck selbst in die Aufgabe schreiben:** erkennt „anders“, aber nicht „älter“, und trägt keine Aussage über Verträglichkeit.
- **Nur eine feste Liste von Quelldateien hashen:** Vorlagen stehen auch im Dart-Code; eine Änderung daran fiele nicht auf.
- **Vorhandene Abgaben zum Testen lesen:** Das Plugin läse Daten von Lernenden; das tut es nicht ([ADR 0006](0006-kein-eigener-moodle-zugang.md)).
- **Alte Simulationen mitliefern oder auf alte Lösungen ganz verzichten:** Das eine lässt jede Aufgabe wachsen, das andere nimmt Lernenden mitten im Kurs ihre Arbeit.
- **Die KI erzeugt jede Aufgabe neu:** Das kostete viele Schritte je Aufgabe, und das Aufgaben-JSON könnte im Gespräch verändert werden.
- **Die Engine-Nummer im gespeicherten Stand:** Der Stand hat ein eigenes Versionsfeld, das nur steigt, wenn sich sein Format ändert.

## Grenzen

- Der Trockenlauf kennt nur gespeicherte Lösungen. Eine andere Abgabe kann mit der neuen Engine andere Punkte bekommen als vorher.
- „Abgaben ab“ sagt, was es geben kann, nicht, was es gibt.
- Engine 0 ist kein einzelner Stand, sondern alles vor der Nummer. Ob eine solche Aufgabe passt, zeigt der Trockenlauf.
- Erzeugt eine ältere Fassung des Plugins eine Aufgabe neu, fehlen die Zahlen, und sie gilt wieder als Engine 0. Das ist vorsichtig, nicht falsch: Sie wird geprüft wie jede alte.
