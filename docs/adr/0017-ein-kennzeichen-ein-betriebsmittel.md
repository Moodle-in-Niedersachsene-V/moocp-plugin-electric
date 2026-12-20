# 0017 Ein Kennzeichen, ein Betriebsmittel; Art aus der Aufgabe

Status: gilt.

Im Stromlaufplan steht ein Schütz an mehreren Stellen: die Spule im Steuerstromkreis, die Hauptkontakte im Hauptstromkreis, Hilfskontakte für Selbsthaltung und Verriegelung. Wirklinien zwischen getrennten Symbolen werden nicht gezeichnet; was zusammengehört, sagt allein das Betriebsmittelkennzeichen. Die Anforderungen sprechen von diesen Kennzeichen („Q1 und Q2 sind nie zugleich angezogen“) und müssen sich lesen lassen, bevor jemand einen Plan gezeichnet hat.

## Entscheidung

**Gleiches Kennzeichen, ein Betriebsmittel.** Alle Symbole mit demselben nicht leeren Kennzeichen (ohne Leerraum am Rand und ohne ein führendes „-“) bilden ein Betriebsmittel und schalten gemeinsam: die Kontakte eines Schützes mit seiner Spule, mehrere Kontakte eines Tasters, die Hilfskontakte eines Motorschutzrelais mit seinen Hauptstrombahnen. Innerhalb eines dreipoligen Symbols gehört die Wirklinie zum Symbol.

**Hauptsymbol.** Das Symbol mit einem Antrieb (Spule, Taster, Schalter, Not-Halt, Sensor, Schutzorgan, Leuchte, Motor) ist das Hauptsymbol des Betriebsmittels und bestimmt, was es ist; Kontakte folgen ihm. Mehrere Hauptsymbole mit demselben Hand- oder Sensorantrieb unter einem Kennzeichen sind erlaubt (mehrere Kontakte eines Tasters, Tasterverriegelung). Jedes andere zweite Hauptsymbol (zwei Spulen Q1, eine Spule und ein Taster, zwei Leuchten P1) macht den Plan ungültig, und die Meldung nennt die Symbole; der Editor lehnt einen solchen Eintrag sofort ab.

**Kontakte ohne Hauptsymbol.** Ein Kontakt, zu dessen Kennzeichen es kein Hauptsymbol gibt, bleibt in Ruhelage. Das ist in der Simulation kein Fehler, so wenig wie ein Eingang, den die Aufgabe nicht hat; die Formregel für Kennzeichen meldet ihn ([ADR 0013](0013-formregeln-mit-eigenen-punkten.md)).

**Ohne Kennzeichen.** Ein Hauptsymbol ohne Kennzeichen ist ein Betriebsmittel für sich, über seine Kennung im Plan bestimmt und nie mit der Aufgabe abgeglichen: Eine unbeschriftete Leuchte leuchtet, eine unbeschriftete Spule zieht an, eine unbeschriftete Sicherung löst aus, ein unbeschrifteter Taster lässt sich in der Simulation drücken. Keine Anforderung kann es nennen, also bringt es keine Punkte. Ein Kontakt ohne Kennzeichen gehört zu nichts und bleibt in Ruhelage. Grund: Was Lernende gezeichnet und verdrahtet haben, soll in der Simulation arbeiten, bevor es beschriftet ist; die Beschriftung ist Sache der Formregeln. Bei einem Kontakt ohne Kennzeichen gibt es dagegen nichts, dem er folgen könnte, und jede Zuordnung wäre geraten.

**Die Art kommt aus der Aufgabe.** Die Aufgabe nennt jedes Betriebsmittel, das ihre Anforderungen verwenden, mit Kennzeichen und Art (Taster, Schütz, Zeitrelais, Motor …). Damit liegt der Zustandsraum durch die Aufgabe fest, nicht durch das, was Lernende zeichnen. Ein Betriebsmittel der Aufgabe gilt nur dann als vorhanden, wenn der Plan ein Hauptsymbol mit diesem Kennzeichen hat, dessen Antrieb der Art der Aufgabe entspricht. Sonst gilt es als abwesend: Es wird nie betätigt, seine Kontakte bleiben in Ruhelage, was die Anforderungen an ihm beobachten, ist 0, und der Bericht sagt es („S1 ist in der Aufgabe ein Taster, im Plan ein Schalter.“).

**Fremde Betriebsmittel.** Betriebsmittel im Plan, die die Aufgabe nicht hat, auch solche ohne Kennzeichen, werden mitsimuliert und zählen bei keiner Anforderung. Fremde Schutzorgane löst die Bewertung nie von Hand aus; sie lösen nur durch einen Kurzschluss aus. Das gilt auch für die Musterlösung: Sie enthält in der Regel Sicherungen, von denen keine Anforderung spricht, und die Aufgabe nennt ein Schutzorgan nur, wenn eine Anforderung es braucht. So vergrößern Sicherungen den Zustandsraum der Bewertung nicht. Ein fremder Taster, Schalter, Not-Halt, Grenztaster oder Näherungsschalter und ein fremdes Zeitrelais, dessen Kontakt zwei Netze trennt, an denen beiden etwas anderes hängt, betätigt die Bewertung dagegen wie eines der Aufgabe: Sonst wäre ein Plan mit einem Schalter vor dem Motor, den keine Anforderung nennt, von einem richtigen nicht zu unterscheiden. Alle Quellen der Suche zusammen (Betätigungen, Schutzorgane und Zeitrelais der Aufgabe und die fremden des Plans) dürfen höchstens 10 sein; ein Plan mit mehr bekommt 0 Punkte, und der Bericht sagt, was zu entfernen ist.

## Gründe

- So steht es in der Norm, und so lesen Lehrkräfte einen Stromlaufplan.
- Für „zwei Spulen, ein Schütz“ gibt es keine vertretbare Simulation; was der Plan meint, ist nicht zu erkennen.
- Die Anforderungen müssen ohne Plan lesbar sein, und die Bewertung darf die Musterlösung nicht lesen.
- Nie großzügiger als die Lehrkraft: Wer statt des Tasters einen Schalter zeichnet, hat ein anderes Gerät gebaut; die Lehrkraft gäbe dafür keine Punkte. Die Regel gilt für jede Aufgabe gleich und braucht keinen Sonderfall.

## Verworfen

- **Zwei Spulen unter einem Kennzeichen als ODER verknüpfen:** erfindet Physik, die es nicht gibt.
- **Nach der Art der Aufgabe bewerten, gleich welches Symbol im Plan steht:** Ein Schalter, wo ein Taster hingehört, bekäme die Punkte des Tasters; das ist großzügiger als die Lehrkraft.
- **Die Betriebsmittel aus der Musterlösung ableiten:** zwei Orte für dieselbe Angabe, und die Bewertung müsste die Musterlösung lesen.
- **Fremde Betätigungen nie betätigen:** Ein zusätzlicher Schalter im Stromkreis bliebe in Ruhelage, und ein Plan, der nur mit ihm in dieser Stellung richtig ist, bekäme volle Punkte. Das ist großzügiger als die Lehrkraft.
- **Fremde Schutzorgane wie die der Aufgabe auslösen:** Jede Sicherung, die keine Anforderung nennt, verdoppelte den Zustandsraum und brächte Gegenbeispiele, nach denen die Aufgabe nicht fragt.
- **Unbeschriftete Hauptsymbole in der Simulation abschalten:** Lernende sähen ihren Plan nicht arbeiten, bis alles beschriftet ist, und hielten einen Beschriftungsfehler für einen Schaltungsfehler.
