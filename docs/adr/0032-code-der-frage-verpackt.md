# 0032 Der Code einer STACK-Frage steht verpackt in Moodle

Status: gilt.

Editor und Musterlösung einer Frage sind JavaScript in zwei Blöcken `[[jsxgraph]]`, im Fragetext und im allgemeinen Feedback. Moodles Texteditor behandelt den Inhalt dieser Blöcke im Frageformular als HTML: Zeilenumbrüche und Einrückungen werden zu einem Leerzeichen (ein `//`-Kommentar verschluckt dann den Rest, und wo ein Semikolon fehlte, fehlt es jetzt wirklich), `&`, `<` und `>` werden zu Zeichenreferenzen, und was wie ein Tag aussieht, wird entfernt oder umgebaut. Es genügt, die Frage zu öffnen und zu speichern, etwa um den Namen zu ändern; eine Fehlermeldung gibt es nicht, der Editor bleibt danach einfach weg. Eine Frage aus Engine 0 oder 1 ist dann beschädigt.

## Entscheidung

**Der Code beider Blöcke steht als Zeichenkette in einem kurzen Start** (`lib/core/stack/block_verpackung.dart`). Die Zeichenkette besteht nur aus Buchstaben, Ziffern, `_` und Kommas. Der Start hält dieselben Regeln ein: kein `<`, `>`, `&`, kein Kommentar, Semikolons überall, kein Leerraum mit Bedeutung und keine Zeichenfolge, die für STACK oder einen Filter von Moodle etwas heißt. So soll nach dem Speichern derselbe Code laufen.

**Der Code ist komprimiert** (zlib, höchste Stufe). Eine Frage ist damit weniger als halb so groß; ausgepackt wird mit einem eigenen kleinen Auspacker im Start, synchron, bevor der Editor beginnt. Die Kosten sind klein: im größten Fall (Stromlaufplan mit LOGO!, 0,84 MB Code) rund 0,15 Sekunden auf einem Arbeitsplatzrechner.

**Scheitert das Auspacken oder stimmt die Prüfsumme des Codes nicht, steht das im Kasten** wie jeder andere Startfehler; veränderter Code startet nie still. Übersteht der Start selbst eine Bearbeitung nicht, kann er nichts mehr melden; solche Blöcke erkennt nur das Plugin.

**Die Prüfungen am Code laufen vor dem Verpacken** (`pruefeCode`: keine Adressen, kein Nachladen, keine verbotenen Wörter). Der Fingerabdruck der Engine rechnet über den ausgepackten Code und den Start: Eine andere Fassung von Dart darf anders komprimieren, ohne dass eine neue Engine entsteht.

**Das Plugin erkennt beschädigten Code und ersetzt ihn.** `elektro_engine_pruefen` und `elektro_engine_aktualisieren` prüfen beide Blöcke jeder Frage, auch wenn sie die neueste Nummer trägt; eine beschädigte Frage gilt nie als aktuell. Die Aufgabe steht in den Fragenvariablen, die der Texteditor nicht anfasst. Lässt sie sich dort lesen und besteht den Trockenlauf, entstehen die Blöcke neu, und der Text der Lehrkraft um sie bleibt. Sonst gilt „Im Zweifel nicht schreiben“ ([ADR 0031](0031-engine-nummer-und-austausch.md)): Die Frage geht mit Angabe des Schadens an die KI.

## Verworfen

- **Den Code nur maskieren, ohne ihn zu komprimieren:** Die Frage würde größer statt kleiner, und im Text blieben Wörter und Klammern, die STACK (`{@`, `[[`, `\(`) und Filter von Moodle (Glossar, Verweise, Emoticons) finden.
- **Base64:** `+`, `/` und `=` trennen Wörter, und zwischen ihnen findet ein Filter ein Wort.
- **`DecompressionStream` des Browsers:** Er arbeitet nur asynchron; der Editor begänne erst, nachdem der Block durchgelaufen ist, und ältere Browser haben ihn nicht.
- **Ein Paket zum Komprimieren in Dart:** eine Abhängigkeit für etwas, das `dart:io` kann.
- **Ein eingefügtes `<script>`-Element statt `Function`:** Es liefe auch ohne `unsafe-eval`, und ein `error`-Listener am Fenster finge seine Fehler beim Einfügen sofort. Es sieht aber nur, was am Fenster hängt: Die Namen, die STACK nur im Block sichtbar macht (`divid`, `stack_js`, `ans1Ref` …), müssten über `window` gereicht werden. `Function` bekommt sie als Parameter, und Auspacken, Übersetzen und Starten stehen in demselben `try`. Der Preis ist, dass der Rahmen `unsafe-eval` erlauben muss.
- **Den Code so schreiben, dass er das Speichern unverpackt übersteht:** Ohne `<`, `>` und `&` lässt sich ein Editor nicht vernünftig schreiben, und jede Zeile müsste die Regel einhalten.
- **Der Lehrkraft verbieten, im Formular zu speichern:** Sie kennt den Grund nicht, und Moodle warnt nicht.

## Grenzen

- **In Moodle gemessen** an einer Logikfrage und einer Stromlaufplanfrage mit LOGO!: Nach zweimaligem Speichern im Frageformular ist der verpackte Code beider Blöcke Zeichen für Zeichen gleich, die Testfälle bestehen, und der Editor startet in der Vorschau. Der Texteditor fasst nur die Leerzeichen und Umbrüche im Starter zusammen. Nicht beobachtet ist dort der Start der Musterlösung nach dem Speichern; ihr Starter ist bis auf den Blocknamen derselbe.
- moocp sucht im Text einer Frage nach verbotenen Wörtern. Im verpackten Code findet diese Suche nichts mehr, auch nichts Verbotenes. Es bleiben die Prüfung des Plugins vor dem Verpacken und die Abschottung des Rahmens durch STACK; an beidem ändert sich nichts.
- Der Code läuft über `Function`. Verbietet eine Instanz das im Rahmen von STACK (`unsafe-eval` in ihrer Policy), startet der Editor nicht und meldet es im Kasten.
- Ein Eingriff in die Fragenvariablen macht auch die Aufgabe unlesbar; dann hilft nur die KI mit der Lehrkraft.
- Geschützt ist nur der Code. Text und Papierfassung um ihn schreibt der Texteditor von Moodle auf seine Weise um; das ändert ihr Aussehen nicht.
