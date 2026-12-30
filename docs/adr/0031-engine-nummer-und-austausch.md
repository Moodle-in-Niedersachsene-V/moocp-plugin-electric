# 0031 Engine-Nummer, Austausch und alte Lösungen

Status: gilt.

Eine Aufgabe in Moodle enthält alles, womit sie läuft: Editor, Simulation, Prüfkern und Papierfassung, zusammen die **Engine**. Sie bleibt auf dem Stand, mit dem sie erzeugt wurde ([ADR 0004](0004-alles-am-einsatzort.md)). Damit Verbesserungen vorhandene Aufgaben erreichen, muss erkennbar sein, welche alt sind, und der Austausch darf weder Inhalt noch Bewertung noch gespeicherte Lösungen beschädigen.

## Entscheidung

**Der Austausch ersetzt nur die Engine.** Anforderungen, Punkte, Musterlösung, Anzeige-Schalter, der Text in Moodle und Einstellungen der Lehrkraft bleiben. Was sich nur mit geänderten Aufgabendaten aktualisieren ließe, geht an die KI, und die fragt zuerst die Lehrkraft.

**Eine eigene, fortlaufende Nummer.** Sie gilt für beide Aufgabenarten gemeinsam und ist unabhängig von der Version des Plugins. Sie steigt nur, wenn sich Code ändert, der nach Moodle geht. Ein Test vergleicht dafür einen Fingerabdruck der fertigen Ausgaben; für eine freigegebene Engine ist er fest. Aufgaben ohne Nummer haben die Engine 0.

**Eine gepflegte Liste** sagt je Nummer: ob die Aufgabendaten unverträglich sind, ab welcher Engine sie gespeicherte Lösungen öffnet und was neu ist. Beim Sprung über mehrere Nummern zählen alle dazwischen und die neue. Die Liste beginnt mit dem Schritt von 0 auf 1: Aufgabendaten verträglich, Lösungen ab Engine 0. Engine 1 bringt die Nummer mit und ändert weder die Bewertung noch das Format der Lösungen.

**Der Trockenlauf entscheidet.** Auch ohne unverträgliche Daten wird jede Aufgabe vor dem Austausch mit der neuen Engine nachgerechnet: Sie ist gültig, die Musterlösung bekommt die volle Punktzahl, und alle bekannten früheren Punkte (Testfälle der Frage, Soll-Punkte der Gegenproben) bleiben gleich. Die Liste urteilt über die Engine, der Trockenlauf über die einzelne Aufgabe. Hat ein Element keine Punkte zu vergleichen, weil ihm Musterlösung oder Anforderungen fehlen, genügt, dass es sich lesen und erzeugen lässt; eine Logikaufgabe besteht dafür die Prüfung, die auch vor dem Erzeugen gilt, soweit sie ohne das Fehlende möglich ist.

**Neue Engines öffnen alte Lösungen und wandeln sie beim Laden um.** Eine alte Simulation wird nie mitgeliefert. Musterlösungen je Nummer sind Testdaten; eine Engine muss alle öffnen, die sie laut Liste öffnet. Bei jeder neuen Nummer wird der Entwickler gefragt, ob die Unterstützung einer alten wegfallen darf; ohne ausdrückliches Ja bleibt sie. So wächst die Engine nur um kleine Umwandlungen und lässt sich trotzdem aufräumen.

**Jede Aufgabe trägt zwei Zahlen:** ihre Engine und die älteste, aus der noch Abgaben stammen können („Abgaben ab“). Die zweite bleibt beim Austausch stehen, denn eine Abgabe aus Engine 3 bleibt im Format von 3, auch wenn das Element inzwischen 5 hat. Sie entscheidet nur bei Elementen, die abgeben ([ADR 0026](0026-abgabe-ueber-den-abgabebaustein.md)): Öffnet die neue Engine Lösungen von dort nicht mehr, tauscht das Plugin nicht von selbst, sondern rät, bis Kursende zu warten. Ordnet die Lehrkraft es an, beginnt die Zahl neu. Eine STACK-Frage braucht das nicht: Ein begonnener Versuch behält seine Frageversion.

**Beim Austausch einer STACK-Frage bleiben Kennung und Schlüssel.** Bewertet jemand einen Test neu, misst Moodle auch alte Versuche an der neuesten Version, außer der Platz im Test hält eine feste. Die gespeicherte Auswertung gilt nur mit den Zahlen der Frage, aus der sie stammt ([ADR 0008](0008-bewertung-im-browser.md)); mit neuen bekäme jeder alte Versuch 0 Punkte. Neu gerechnet wird dabei nichts: Der alte Versuch behält Punkte und Rückmeldung der Engine, mit der er entstand. Sind die Zahlen nicht lesbar, geht die Frage an die KI.

**Er setzt voraus, dass Code und Fragenvariablen dieselbe Aufgabe nennen.** Die Aufgabe steht in der Frage zweimal: im Code des Editors, mit dem Lernende bewertet wurden, und im Kommentar der Fragenvariablen, aus dem die neue Fassung entsteht. Trägt der Code nachweislich eine andere Aufgabe oder andere Zahlen, hat jemand eine der beiden Stellen bearbeitet; ein Austausch gäbe alten Versuchen Punkte zu einer Aufgabe, die sie nicht gelöst haben. Die Frage geht dann an die KI, die mit der Lehrkraft klärt, welche gilt. Verglichen wird wie bei der nächsten Version (unten), aber nur Aufgabe und Zahlen, bei jeder Engine. Beschädigter oder sonst nicht lesbarer Code belegt keinen Unterschied: Er wird ersetzt, und der Bericht sagt, dass nichts verglichen ist. Ein Element braucht den Vergleich nicht, denn darin steht die Aufgabe nur einmal; der Editor liest denselben JSON-Block wie das Plugin.

**Die nächste Version einer Frage behält sie nur, wenn sich an der Bewertung nachweislich nichts geändert hat.** Neue Zahlen entwerten jede gespeicherte Auswertung; das ist richtig, wenn sie zur geänderten Aufgabe nicht mehr passt, und falsch, wenn die Lehrkraft nur einen Tippfehler im Aufgabentext berichtigt. Beide Aufgabenarten entscheiden es gleich:

- Jedes Feld der Aufgabe zählt, auch eines, das das Plugin nicht kennt. Ausgenommen sind nur Titel, Aufgabentext, Musterlösung und die Freigaben für Musterlösung, Datei, Zwischenablage und Vollbild: Kein Prüfkern liest sie, wenn er eine Abgabe bewertet. Die Freigabe „Lösung prüfen“ und die Texte der Anforderungen zählen, denn sie bestimmen den gespeicherten Rückmeldetext. Die Einordnung „nur Form“ des Editors taugt dafür nicht: Sie übergeht geänderte Texte und unbekannte Felder.
- Als gleich gelten fehlend und leer nur dort, wo Kerne und Editoren beides gleich behandeln und der Editor das Leere von selbst ergänzt: `ausgangsstellung`, `text` an Ein- und Ausgängen der Logikaufgabe und `anzeige.feedback` (fehlend oder `false`).
- Bewertet wurden die alten Versuche mit der Aufgabe im Code des Fragetexts, verglichen wird die im Kommentar der Fragenvariablen. Beide müssen nachweislich zusammengehören. Bei der aktuellen Engine ist der entpackte Code zeichengleich mit dem, den das Plugin zu Kommentar und Zahlen schreibt. Bei einer älteren kann das Plugin den Code nicht mehr erzeugen; es liest daraus die Aufgabe und die beiden Zahlen und vergleicht sie. Beschädigter Code belegt nichts, dann gibt es neue Zahlen.
- Der Prüfkern, den die neue Version trägt, ist der, den das Plugin auch zur bisherigen Aufgabe schriebe (mit oder ohne LOGO!).
- Abnahme in den Fragenvariablen, Höchstpunkte, Punkte der Frage, Eingaben, Rückmeldebaum und Einstellungen von STACK sind in Moodle genau die, die das Plugin wieder schreibt. Einen in Moodle geänderten Abzug übernimmt die neue Version.
- Trägt die Frage eine andere Engine, gelten die Bedingungen des Austauschs, auch der Trockenlauf.

Sonst, auch bei unlesbaren Zahlen, bekommt sie neue, und das Werkzeug nennt den Grund und warnt vor dem Neubewerten. Eine Frage ohne Vorgänger bekommt immer neue.

**Die Zahlen stehen neben der Aufgabe, nicht darin:** in der Frage als eigene Zeilen der Fragenvariablen, im Element als eigener JSON-Block. Das Aufgabenformat, ältere Fassungen des Plugins und die Bibliothek ([ADR 0012](0012-bewertung-als-bibliothek.md)) bleiben davon unberührt.

**Im Zweifel nicht schreiben.** Ausgangspunkt ist immer, was in Moodle steht. Lässt sich die Stelle von Rahmen, Papierfassung oder Editor nicht eindeutig erkennen, weil jemand sie bearbeitet hat, meldet das Plugin es, ebenso, wenn Code und Fragenvariablen nachweislich verschiedene Aufgaben nennen. Code, den das Speichern im Frageformular beschädigt hat, ist kein Zweifel: Er wird erkannt und ersetzt ([ADR 0032](0032-code-der-frage-verpackt.md)).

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
- Beim Neubewerten trifft eine gespeicherte Antwort auf die Abnahme der neuesten Version. Ändert eine Engine das Format von `ans1` oder `ans3`, die Prüfsumme oder die Abnahme, reichen gleiche Kennung und gleicher Schlüssel nicht mehr; das ist bei jeder neuen Engine zu prüfen.
- Dass alte Versuche beim Neubewerten ihre Punkte behalten, ist im Plugin nachgerechnet (die Abnahme der neuen Version nimmt die alte Auswertung an), in Moodle aber nicht beobachtet.
- Ob jemand im Code einer älteren Engine etwas anderes als Aufgabe und Zahlen geändert hat, erkennen weder die nächste Version noch der Austausch.
- Eine unbeschädigte Frage der neuesten Engine wird nicht getauscht und deshalb auch nicht verglichen: Der Bericht nennt sie schon aktuell, auch wenn Code und Fragenvariablen verschiedene Aufgaben nennen.
- Bei beschädigtem Code ist nicht zu erkennen, ob jemand den Kommentar in Moodle bearbeitet hat. Der Austausch repariert die Frage trotzdem mit der Aufgabe aus dem Kommentar und den alten Zahlen und sagt es im Bericht.
- Behält die nächste Version die Zahlen, gilt das für Versuche, deren Auswertungen auch die bisherige annimmt. Versuche von vor einer früheren Änderung der Bewertung bekommen beim Neubewerten weiter 0 Punkte.
- „Abgaben ab“ sagt, was es geben kann, nicht, was es gibt.
- Engine 0 ist kein einzelner Stand, sondern alles vor der Nummer. Ob eine solche Aufgabe passt, zeigt der Trockenlauf.
- Erzeugt eine ältere Fassung des Plugins eine Aufgabe neu, fehlen die Zahlen, und sie gilt wieder als Engine 0. Das ist vorsichtig, nicht falsch: Sie wird geprüft wie jede alte.
