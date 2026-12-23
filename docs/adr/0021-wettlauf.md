# 0021 Ein Wettlauf hat mehrere Endstände

Status: gilt.

Der Simulationskern beurteilt in jedem Durchlauf alle Spulen aus derselben Stellung ([ADR 0015](0015-elektrische-simulation-ohne-stroeme.md)). Schalten sie danach immer alle gemeinsam, entsteht ein Verlauf, den es nur auf dem Papier gibt: Stehen zwei Relais an, von denen jedes über einen Öffner des anderen liegt, ziehen beide an, nehmen einander den Weg, fallen beide ab, ziehen wieder an. Das sähe nach Schwingen aus und kostete alle Punkte. In Wirklichkeit ist eines zuerst fertig, und es herrscht Ruhe; nur welches, sagt der Plan nicht.

Die Schaltungen in dieser Akte sind Beispiele. Die Regeln folgen aus dem Modell; Art, Name und Zweck einer Schaltung spielen keine Rolle.

## Entscheidung

**Was ein Wettlauf ist.** In einem Durchlauf stehen Änderungen an: jede Spule für sich, jedes Bauteil mit Innenleben als Ganzes. Um die Wette schalten

- zwei Änderungen u und v, wenn v nicht mehr ansteht, nachdem u allein geschaltet hat;
- eine Änderung v und die, die ihr gemeinsam den Grund nehmen, wenn v nicht mehr ansteht, nachdem alle anderen geschaltet haben. Das sind die Änderungen, ohne die v weiter anstünde; kommt es auf keine einzelne an, alle, deren Kontakte auf v wirken können.

Das Auslösen eines Schutzorgans geht allem voraus und ist kein Wettlauf.

**Ohne Wettlauf** schalten alle gemeinsam, mit der Überlappungsprobe.

**Mit Wettlauf** hat der Durchlauf mehrere Folgen:

1. je beteiligter Änderung eine, in der sie zuerst schaltet. Die unbeteiligten schalten mit ihr, über die übrigen urteilt der nächste Durchlauf.
2. den **Gleichstand**, in dem alle im selben Augenblick schalten.

Einschalten und Ereignis können deshalb in mehreren Zuständen enden, den **Endständen**. Die Bewertung geht jedem nach: Eine `immer`-Anforderung gilt nur, wenn sie bei jedem Endstand gilt; für eine `erreichbar`-Anforderung genügt einer. Das Gegenbeispiel nennt den Weg zu dem Endstand, den es meint („… → Q2 zieht zuerst an“), in der Reihenfolge des Schaltens und unter mehreren Wegen den mit den wenigsten Gleichständen: „ziehen gleichzeitig an“ steht dort nur, wenn es ohne diesen Augenblick nicht geht. Der Vergleich zweier Pläne nennt sie nur gleich, wenn sie dieselben Endstände zulassen und jeder für sich gleich weitergeht.

**Schwingen.** Ein Plan kann schwingen, wenn er in einen Kreis geraten kann, in dem sich sein Zustand wiederholt. Dafür verfolgt der Kern neben den Folgen oben auch jede Reihenfolge, in der immer nur eine Änderung schaltet und alle anderen warten, ob sie um die Wette schalten oder nicht. Diese zweite Suche ergibt keine Endstände, nur Kreise. Zwei Arten von Kreisen zählen in beiden Suchen nicht, weil sie kein Verhalten der Schaltung sind:

- Ein Kreis, der nur besteht, wenn der Gleichstand jedes Mal von Neuem eintritt. Ein Gleichstand ist ein einzelner möglicher Augenblick, kein Dauerzustand.
- Ein Kreis, in dem eine Änderung in jedem Zustand ansteht und nie schaltet. Jede anstehende Änderung geschieht nach endlicher Zeit, solange ihr Grund besteht; ihr Schalten beendet den Kreis. Die Zustände, in die es führt, verfolgt der Kern wie jeden anderen. Fällt der Grund der Änderung dagegen in jeder Runde wieder weg, kann sie immer zu spät kommen, und der Kreis zählt.

Wer schwingen kann, bekommt 0 Punkte. Der Satz dazu unterscheidet: „Die Schaltung schwingt“ steht nur da, wenn sie in keiner Reihenfolge zur Ruhe kommt und sich das innerhalb der Grenze eines Schritts zeigen lässt, sonst „Die Schaltung kann schwingen“ mit der Reihenfolge, auf die es ankommt („…, wenn K1 jedes Mal abfällt, bevor K2 anzieht“), oder „je nachdem, was zuerst schaltet“, wenn mehr als zwei Bedingungen nötig wären oder sie sich widersprechen. Genannt wird, was auf irgendeinem solchen Kreis schaltet.

**Zwischenzustände.** Von dem, was auf dem Weg zu einem Endstand geschieht, zählt nur ein Kurzschluss, wie bei der Überlappungsprobe. Dass zwei Schütze im Gleichstand für einen Augenblick beide angezogen sind, verletzt für sich keine Anforderung; der Kurzschluss, den das im Hauptstromkreis macht, schon. Zwei Endstände, die sich nur darin unterscheiden, ob es unterwegs einen Kurzschluss gab, sind verschieden.

**Grenze eines Schritts.** Die Zahl der Zustände eines Schritts wächst mit jedem unabhängigen Wettlauf auf ein Vielfaches. Beide Suchen dürfen zusammen höchstens 1000 Zustände über den ersten Weg hinaus betrachten. Sind es mehr, ist der Plan zu groß zum Prüfen wie bei der Grenze der ganzen Suche: keine Punkte, ein Satz mit dem Grund, nie ein Urteil aus einer abgebrochenen Suche. Die Simulation im Editor bleibt stehen und sagt es, der Vergleich zweier Pläne ist unbestimmt.

**Die Simulation im Editor** folgt einem Verlauf und nimmt einen Endstand, immer denselben: den mit den wenigsten Gleichständen, darunter den mit den wenigsten Durchläufen, bei gleich vielen den, in dem der erste nach dem Namen gewinnt. Das Band sagt, wer um die Wette geschaltet hat und dass die Reihenfolge nicht feststeht. Kann der Schritt schwingen, geht das vor: `einschalten` und `schritt`, die ein einziges Ergebnis liefern, melden dann das Schwingen und keinen Endstand, auch wenn es welche gibt.

## Folgen

- Ein Schritt endet immer: in mindestens einem Endstand, im Schwingen oder an der Grenze.
- Gegenüber dem gemeinsamen Schalten wird eine `immer`-Anforderung durch die weiteren Endstände nie leichter erfüllbar. Eine `erreichbar`-Anforderung kann durch den Endstand eines Gewinners erfüllt sein, zu dem das gemeinsame Schalten nie führt. Das ist gewollt: Die Schaltung kann diesen Zustand erreichen.
- Ein Plan, der bei gemeinsamem Schalten zur Ruhe kommt, bekommt 0 Punkte, wenn er in einer anderen Reihenfolge schwingen kann.
- Ein Plan, in dem sehr viele Geräte in einem Schritt um die Wette schalten, wird nicht bewertet.

## Gründe

- Der Satz „schwingt“ ist für einen Wettlauf, der zur Ruhe kommt, falsch, und er kostet alle Punkte, auch die für richtiges Verhalten.
- Großzügiger als das gemeinsame Schalten darf die Regel nicht werden ([ADR 0009](0009-punkte-nur-nach-verhalten.md)). Dafür sorgt zweierlei: Der Gleichstand bleibt eine der Folgen, denn nah beieinander liegende Schaltzeiten gibt es wirklich, und ein Kurzschluss oder zwei Relais, die sich danach beide halten, fallen nur dort auf. Und nach Schwingen sucht der Kern in jeder Reihenfolge einzelner Änderungen, denn ein Kreis kann gerade daran hängen, dass eine unbeteiligte später schaltet als die anderen; die Endstände allein zeigen ihn nicht.
- Für die Endstände fragt die Regel nur, ob Änderungen einer anderen den Grund nehmen. Dadurch verzweigt die Suche nur dort, wo die Reihenfolge das Ergebnis bestimmen kann. Pläne ohne Wettlauf haben genau den einen Endstand des gemeinsamen Schaltens.
- Die zweite Suche betrachtet nur Änderungen, die im Kreis aufeinander wirken, und die, die auf diese wirken. Alle übrigen können an einem Kreis nichts ändern.

## Grenzen

Was der Kern nicht sieht:

- Einen Endstand, zu dem es nur kommt, wenn eine Änderung langsamer ist als eine Folge mehrerer anderer, ohne mit ihnen im Wettlauf zu stehen. Bei einer Folge von zweien muss sie mehr als doppelt so lange brauchen wie die schnellere von ihnen; das kommt vor, wo flinke Hilfsrelais neben großen Schützen arbeiten. Ein Beispiel ist ein Wischimpuls, der endet, bevor ein drittes Relais ihn übernommen hat.
- Einen Wettlauf, in dem eine Änderung ihren Grund weder verliert, wenn eine andere allein schaltet, noch wenn alle anderen geschaltet haben, sondern nur bei einer Auswahl dazwischen.
- Ein Schwingen, das es nur gibt, wenn in jeder Runde einige Änderungen im selben Augenblick und andere einzeln schalten, solange es sich nicht aus den Folgen eines Wettlaufs ergibt.
- Bei einem Bauteil mit Innenleben zählt nur, ob es noch umschalten will, nicht, ob es nach dem Schalten eines anderen etwas anderes täte.
- Die Überlappungsprobe behält ihre eine Zwischenstellung (ADR 0015).

Wo er strenger ist als die wirkliche Schaltung:

- Schaltzeiten kennt der Kern nicht; über jeden Wettlauf urteilt er für sich. Ein Kreis zählt deshalb auch, wenn er oder der Weg zu ihm verlangt, dass dasselbe Relais einmal schneller und einmal langsamer ist als ein anderes. Mit immer gleichen Schaltzeiten käme er nicht vor. Das ist strenger als ein Mensch und hingenommen.
- Ein Weg, der 10000 Durchläufe erreicht, ohne dass sich ein Zustand wiederholt, gilt als Schwingen. Das betrifft nur ein Bauteil mit Innenleben, das nie fertig wird; gibt es daneben Wettläufe, greift vorher die Grenze eines Schritts.

## Verworfen

- **Beim gemeinsamen Schalten bleiben:** meldet Schwingen, wo keines ist.
- **Für die Endstände jede Schaltreihenfolge verfolgen:** verzweigt auch dort, wo die Reihenfolge gleichgültig ist; unabhängige Änderungen vervielfachten die Zustände eines Schritts. Für das Schwingen, wo ein übersehener Kreis volle Punkte gäbe, ist der Aufwand nötig und durch die Auswahl der Änderungen begrenzt.
- **Schwingen nur unter den Folgen der Wettläufe suchen:** übersieht Kreise, die es bei nah beieinander liegenden Schaltzeiten gibt, und gibt solchen Plänen Punkte.
- **Den Gleichstand nur auflösen, wenn er sich als Schwingen zeigt:** Die Regel hinge an einem Symptom statt an der Ursache; derselbe Wettlauf bliebe unbemerkt, wenn er zufällig in Ruhe endet.
- **Nur die Gewinner, ohne Gleichstand:** großzügiger als das gemeinsame Schalten, wo der Gleichstand beide Relais hält oder einen Kurzschluss macht.
- **An der Grenze eines Schritts mit dem weiterrechnen, was gefunden ist:** Der Rest könnte ein Schwingen oder einen Kurzschluss enthalten; die Punkte wären geraten.
