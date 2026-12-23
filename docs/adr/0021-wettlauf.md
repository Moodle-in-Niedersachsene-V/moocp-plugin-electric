# 0021 Ein Wettlauf hat mehrere Ausgänge

Status: gilt.

Der Simulationskern beurteilt in jedem Durchlauf alle Spulen aus derselben Stellung ([ADR 0015](0015-elektrische-simulation-ohne-stroeme.md)). Schalten sie danach immer alle gemeinsam, entsteht ein Verlauf, den es nur auf dem Papier gibt: Stehen zwei Relais an, von denen jedes über einen Öffner des anderen liegt, ziehen beide an, nehmen einander den Weg, fallen beide ab, ziehen wieder an. Der Kern meldete Schwingen und 0 Punkte. In Wirklichkeit ist eines zuerst fertig, und es herrscht Ruhe; nur welches, sagt der Plan nicht.

## Entscheidung

**Was ein Wettlauf ist.** In einem Durchlauf stehen Änderungen an: jede Spule für sich, jedes Bauteil mit Innenleben als Ganzes. Eine Änderung u ist mit einer Änderung v im Wettlauf, wenn v nicht mehr ansteht, nachdem u allein geschaltet hat. Das folgt aus dem Modell; Art, Name und Zweck der Schaltung spielen keine Rolle. Das Auslösen eines Schutzorgans geht wie bisher allem voraus und ist kein Wettlauf.

**Ohne Wettlauf** schalten alle gemeinsam, mit der Überlappungsprobe.

**Mit Wettlauf** hat der Durchlauf mehrere Folgen:

1. je beteiligter Änderung eine, in der sie zuerst schaltet. Die unbeteiligten schalten mit ihr, über die übrigen urteilt der nächste Durchlauf.
2. den **Gleichstand**, in dem alle im selben Augenblick schalten.

Einschalten und Ereignis können deshalb in mehreren Zuständen enden, den **Ausgängen**. Die Bewertung geht jedem nach: Eine `immer`-Anforderung gilt nur, wenn sie bei jedem Ausgang gilt; für eine `erreichbar`-Anforderung genügt einer. Das Gegenbeispiel nennt den Ausgang, den es meint („… → Q2 zieht zuerst an“, „… → Q1 und Q2 ziehen gleichzeitig an“). Der Vergleich zweier Pläne nennt sie nur gleich, wenn sie dieselben Ausgänge zulassen und jeder für sich gleich weitergeht.

**Schwingen.** Ein Plan schwingt, wenn er bei irgendeinem Ausgang in einen Kreis gerät, in dem sich sein Zustand wiederholt. Zwei Arten von Kreisen zählen nicht, weil sie kein Verhalten der Schaltung sind:

- Ein Kreis, der nur besteht, wenn der Gleichstand jedes Mal von Neuem eintritt. Ein Gleichstand ist ein einzelner möglicher Augenblick, kein Dauerzustand.
- Ein Kreis, in dem eine Änderung in jedem Zustand ansteht und nie schaltet. Jede anstehende Änderung geschieht nach endlicher Zeit, solange ihr Grund besteht; ihr Schalten beendet den Kreis. Die Zustände, in die es führt, verfolgt der Kern wie jeden anderen Ausgang. Fällt der Grund der Änderung dagegen in jeder Runde wieder weg, kann sie immer zu spät kommen, und der Kreis zählt.

Ein Relais über seinen eigenen Öffner schwingt weiterhin, auch neben einem Wettlauf. Gemeldet wird, was auf irgendeinem solchen Kreis schaltet.

**Zwischenzustände.** Von dem, was auf dem Weg zu einem Ausgang geschieht, zählt nur ein Kurzschluss, wie bei der Überlappungsprobe. Dass zwei Schütze im Gleichstand für einen Augenblick beide angezogen sind, verletzt für sich keine Anforderung; der Kurzschluss, den das im Hauptstromkreis macht, schon.

**Die Simulation im Editor** folgt einem Verlauf und nimmt einen Ausgang, immer denselben: den mit den wenigsten Durchläufen, bei gleich vielen den, in dem der erste nach dem Namen gewinnt. Das Band sagt, wer um die Wette geschaltet hat und dass die Reihenfolge nicht feststeht.

## Folgen

- Ein Schritt endet immer: in mindestens einem Ausgang oder im Schwingen.
- Eine `immer`-Anforderung wird durch die weiteren Ausgänge nie leichter erfüllbar. Eine `erreichbar`-Anforderung kann jetzt durch den Ausgang eines Gewinners erfüllt sein, zu dem das gemeinsame Schalten nie führt. Das ist gewollt: Die Schaltung kann diesen Zustand erreichen.

## Gründe

- Der Satz „schwingt“ ist für einen Wettlauf falsch, und er kostet alle Punkte, auch die für richtiges Verhalten.
- Der Gleichstand gehört dazu, damit die Bewertung nicht großzügiger wird als ohne die Regel: Was vorher beim gemeinsamen Schalten auffiel (ein Kurzschluss, zwei Relais, die sich danach beide halten), fällt weiter auf. Nah beieinander liegende Schaltzeiten gibt es wirklich.
- Die Regel fragt nur, ob eine Änderung einer anderen den Grund nimmt. Dadurch verzweigt die Suche nur dort, wo die Reihenfolge das Ergebnis bestimmen kann. Pläne ohne Wettlauf werden genau wie mit gemeinsamem Schalten bewertet.

## Grenzen

- Einen Wettlauf sieht der Kern nur innerhalb eines Durchlaufs. Eine Änderung, die erst durch eine andere entsteht, tritt gegen eine schon anstehende nur an, wenn beide im selben Durchlauf anstehen; dass ein langsames Relais erst nach mehreren Durchläufen anderer fertig wird, ohne mit ihnen im Wettlauf zu stehen, verfolgt er nicht. Er kann deshalb einen Ausgang oder ein Schwingen übersehen, das nur bei sehr verschiedenen Schaltzeiten vorkommt.
- Schaltzeiten kennt der Kern nicht; über jeden Wettlauf urteilt er für sich. Ein Kreis zählt deshalb auch, wenn er oder der Weg zu ihm verlangt, dass dasselbe Relais einmal schneller und einmal langsamer ist als ein anderes. Mit immer gleichen Schaltzeiten käme er nicht vor. Das ist strenger als ein Mensch und hingenommen.
- Bei einem Bauteil mit Innenleben zählt nur, ob es noch umschalten will, nicht, ob es nach dem Schalten eines anderen etwas anderes täte.
- Die Überlappungsprobe behält ihre eine Zwischenstellung (ADR 0015).
- Mit der Zahl der gegenseitig gesperrten Relais, die zugleich anziehen können, wächst die Zahl der Ausgänge; die Grenze der Suche gilt unverändert.

## Verworfen

- **Beim gemeinsamen Schalten bleiben:** meldet Schwingen, wo keines ist.
- **Immer jede Schaltreihenfolge verfolgen:** meldet Schaltungen als schwingend, die zur Ruhe kommen (ein Relais über seinen Öffner, den ein im selben Durchlauf anziehendes überbrückt), und verzweigt auch dort, wo die Reihenfolge gleichgültig ist.
- **Den Gleichstand nur auflösen, wenn er sich als Schwingen zeigt:** Die Regel hinge an einem Symptom statt an der Ursache; derselbe Wettlauf bliebe unbemerkt, wenn er zufällig in Ruhe endet.
- **Nur die Gewinner, ohne Gleichstand:** großzügiger als bisher, wo der Gleichstand beide Relais hält oder einen Kurzschluss macht.
