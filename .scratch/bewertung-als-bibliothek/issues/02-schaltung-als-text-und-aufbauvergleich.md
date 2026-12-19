# 02 Schaltung als Text und Vergleich im Aufbau

Status: resolved

Teil der [Spec](../spec.md). Wer aus den Tatsachen einen Punktevorschlag baut (etwa eine KI, deren Vorschlag die Lehrkraft bestätigt), braucht die abgegebene Schaltung in einer Form, die er lesen kann, und die Antwort auf die Frage, ob sie im Aufbau der Musterlösung oder einer Gegenprobe gleicht, nicht nur im Verhalten. Das Verhalten vergleicht der Prüfkern schon (`Pruefkern.vergleiche`).

## Auftrag

Die Bibliothek (`lib/logik.dart`) bekommt zwei Funktionen:

1. **Schaltung als kompakter Text (Netzliste).** Eine Zeile je Baustein mit Typ und Eingängen samt Negationen (Quelle je Pin, negierte Pins und negierter Ausgang erkennbar). Ohne Positionen und ohne `einstellungen` oder Beschriftungen. Der Text ist stabil und für Menschen und Programme lesbar: dieselbe Schaltung ergibt denselben Text.
2. **Zwei Schaltungen im Aufbau vergleichen.** Verglichen wird eine Normalform, die nicht von den Nummern der Bausteine, ihrer Reihenfolge und ihren Positionen abhängt. Das Ergebnis ist „gleich“ oder die Unterschiede in Worten (ein sealed Ergebnis wie bei `Verhaltensvergleich`). Im Zweifel „verschieden“: Ein fälschliches „gleich“ darf es nie geben.

Die neue Logik gehört in `domain` (rein Dart, ohne Prüfkern); `lib/logik.dart` exportiert nur.

## Akzeptanz

- Tests: gleiche Schaltung mit umnummerierten Bausteinen, anderer Reihenfolge und anderen Positionen ist „gleich“; eine Negation mehr, ein anderer Typ, eine andere Quelle ist „verschieden“ und wird in Worten genannt.
- Fälle, in denen die Normalform nicht eindeutig ist (etwa symmetrische Schleifen), ergeben „verschieden“, nie „gleich“.
- ADR 0012 und README nennen die neuen Funktionen.
