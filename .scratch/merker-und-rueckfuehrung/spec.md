# Merker und Rückführungsregel

Status: ready-for-human (umgesetzt, Abnahme im Browser und mit Maxima offen)

## Anlass

Im Modus „Bewertung prüfen“ erschien eine Probelösung, in der Eingang 3 eines ODER-Bausteins an seinem eigenen Ausgang hing. In LOGO! ist das nicht baubar: Eine Rückführung muss dort über einen Ausgang oder einen Merker laufen. Im Projekt gibt es diese Regel bisher nirgends: Der Editor lässt die Verbindung zu, die Prüfkerne bewerten die Schaltung, die Suche nach dem Einzelfehler und die Probelösungen erzeugen solche Schaltungen selbst.

## Entscheidungen (mit dem Entwickler getroffen)

1. **Rückführungsregel:** Jede Schleife in einer Schaltung muss über mindestens einen Q- oder M-Baustein führen. Eine Schaltung, die das verletzt (auch ein Baustein, der sich selbst speist), ist ungültig, nicht bewertet: Sie bekommt keine Punkte und die Meldung, dass die Rückführung einen Merker oder Ausgang braucht, mit den beteiligten Bausteinen. Strenger als bisher, wie LOGO!.
2. **Merker:** neuer Baustein `M` mit einem Eingang. Er reicht sein Signal durch (wie Q), darf Quelle anderer Bausteine sein, ist aber nie ein Ausgang der Aufgabe und zählt bei keiner Anforderung. Nummern M1 bis M7, alle gewöhnlich; keine Sondermerker (kein Anlaufmerker M8, keine Displaymerker).
3. Die Simulation bleibt, wie sie ist (Ruhezustand nach einem Schritt, logo-sim.js `einschwingen`): Der Merker verzögert hier nichts. Das ist dieselbe bewusste Abweichung von LOGO!, die dort schon beschrieben ist.

Die Regel ist eine Gültigkeitsregel des Modells (wie „unbekannter Baustein“), keine Ausnahme für eine Aufgabe; ADR 0009 bleibt unberührt. Sie wird als eigener ADR festgehalten.

## Umfang

### Prüfkerne (`web/logik/kern/`)

- `logo-sim.js`: Typ `M` (Code 9, 1 Eingang, offen 0, Durchreichen; Negationen wie bei Q). `uebersetze` prüft die Bezeichnung (M1–M7, nicht doppelt, kein Name eines Ausgangs oder Eingangs) und die Rückführungsregel und meldet beides als Fehler in der Sprache der Lehrkraft und der Lernenden (Bausteinnamen, kein interner Begriff). Die Schleifenprüfung ist eine Funktion, die auch der Editor nutzt; keine zweite Umsetzung.
- `logo-pruef.js`: `bewerteListe` kennt Code 9 und weist eine Zahlenliste, die die Rückführungsregel verletzt, als ungültig ab (wie andere ungültige Antworten). `anwende` liefert `null` für eine Änderung, die eine unzulässige Schleife erzeugt; damit schlagen weder die Suche nach dem Einzelfehler noch die Probelösungen so etwas vor. M wird beim Typtausch nicht angefasst (wie Q und NOT), ist aber als Quelle beim Umverbinden erlaubt. Texte (`korrekturText`) nennen den Merker richtig.
- `logo-kern.mac`: dieselbe Erweiterung (Code 9, Rückführungsregel → `false`), damit beide Kerne weiter gleich rechnen. `logo-abnahme.mac` und die Übersetzung nach Maxima (`lib/features/logik/data/`) prüfen, ob sie Typcodes oder den Aufbau der Antwort kennen müssen, und nachziehen.
- `logo-probe.js`: `TYP_NAME` um M; `mitAenderung` und `ohneAusgang` gehen mit M-Bausteinen richtig um. Fehler in `umkehrung` beheben: Die Ausnahme für RS gilt nur für den Typtausch (art 2); beim Umverbinden (art 3) an einem RS-Baustein muss die Umkehrung die ursprüngliche Quelle nennen. Heute heißt eine Probelösung mit offenem S-Eingang fälschlich „Eingang S von B001 sollte nicht angeschlossen sein“.

### Editor (`web/logik/editor/`)

- Genau ein Eintrag „Merker (M)“ in der Palette (Gruppe „Ein- und Ausgänge, Merker“). Gelegt bekommt er die kleinste freie Nummer M1–M7; welcher Merker es ist, wählt man in den Eigenschaften des Bausteins mit derselben Nummernauswahl wie bei Ausgängen (Q). Jede Nummer gibt es höchstens einmal in einer Schaltung; angeboten werden die eigene und die freien Nummern, wie bei Q. Sind alle sieben gelegt, ist der Eintrag nicht mehr legbar und sagt, warum. Darstellung, Auswahl, Kopieren, Rückgängig, Datei- und Zwischenablageformat wie bei den anderen Bausteinen.
- Verbinden und Umhängen lehnen eine Verbindung ab, die eine Schleife ohne Q oder M schließt, mit einer Meldung neben der Ursache, die sagt, was hilft („Rückführung braucht einen Merker oder Ausgang dazwischen“). Keine modale Abfrage.
- Der Editor kann nie eine Schaltung halten, die die Regel verletzt: Zeichnen, Umhängen, Laden einer Datei, Laden aus der Zwischenablage und eine Schaltung von außen (Änderung der KI am offenen Editor, Aufgabendaten mit Ausgangsstellung, Musterlösung oder Gegenproben) lehnen sie als Fehler ab. Der Inhalt des Editors bleibt, wie er war; die Meldung nennt die beteiligten Bausteine und was hilft und steht dort, wo der Editor heute Lade-Fehler meldet (keine modale Abfrage). Alte Dateien gibt es nicht, ein duldender Weg ist nicht nötig. Die MCP-Werkzeuge `elektro_logik_editor` und `elektro_logik_editor_aendern` weisen eine solche Quelle schon vor dem Editor ab, damit die KI die Meldung bekommt.
- Hilfe (`hilfe.js`) ergänzen.

### Plugin (Dart) und Skill

- Werkzeuge, Erzeugung von STACK-Frage und Element, Validierung: M durchreichen, wo Typen aufgezählt oder geprüft werden. Antworten des MCP-Servers, die Bausteintypen nennen, anpassen.
- `skills/elektro-logikaufgabe/` (SKILL.md, references/format.md): Merker und Rückführungsregel beschreiben; der Satz „keine Merker“ entfällt.

### Tests

- Beide Kerne: M reicht durch (auch negiert, auch offen); Schaltung mit direkter Schleife ist ungültig (Selbstschleife, Schleife über zwei Gatter, RS über Gatter auf sich selbst); dieselbe Schaltung mit M oder Q dazwischen ist gültig und wird wie bisher bewertet; Vergleich JS gegen Maxima.
- Der Zufallsgenerator (`test/support/zufall.dart`) erzeugt weiterhin Rückkopplungen und Schwinger, aber nur gültige (über Q oder M). Kein Test wird abgeschwächt oder gelöscht; wo ein Test eine jetzt ungültige Schaltung benutzt, bekommt sie einen Merker oder der Test prüft ausdrücklich die Ungültigkeit.
- `anwende`/Suche/Probelösungen: Keine vorgeschlagene Änderung und keine Probelösung verletzt die Regel (auch an der Aufgabe „Steinmühle“ aus dem Anlass: Musterlösung mit zwei RS, B002 = ODER mit negierten Eingängen S4 und F2). `umkehrung` an RS mit art 3.
- Editor-Logik, soweit sie getestet ist (Modell: `verbinde` lehnt ab; Merker legen und nummerieren).

### Dokumentation

- `docs/adr/0010-…md`: Rückführung nur über Ausgang oder Merker; verworfen: nur die Probelösungen filtern (Lernende könnten es weiter bauen, die Korrektur es weiter vorschlagen), Sondermerker.
- `docs/requirements.md`, `docs/design.md`, `README.md` (Benutzerhandbuch: Bausteine), `GLOSSARY.md` (Merker, Rückführung), `CHANGELOG.md` (eine Überschrift). Bildschirmfotos, die die Palette zeigen: melden, falls sie nicht neu erzeugt werden können.

## Bestehende Fragen in Moodle

Fragen und Elemente tragen Editor und Prüfkern in sich (ADR 0004, 0008). Sie arbeiten unverändert weiter, kennen aber weder Merker noch Regel, bis sie neu erzeugt werden. Im Auftrag prüfen und in README oder CHANGELOG nur festhalten, was eine Lehrkraft dafür wissen muss. Eine Aufgabe, deren Musterlösung oder Gegenprobe die Regel verletzt, muss beim erneuten Prüfen eine verständliche Fehlermeldung geben.

## Abnahme

- Alle Tests laufen (auch die mit Maxima, soweit Maxima vorhanden ist; sonst ausdrücklich melden), Analyzer sauber, Formatter angewandt.
- Im Editor lässt sich die Selbstschleife aus dem Anlass nicht mehr ziehen; mit einem Merker dazwischen geht sie.
- „Bewertung prüfen“ an der Steinmühle zeigt keine Probelösung mit unzulässiger Rückführung, und die Probelösung mit offenem S-Eingang ist richtig beschrieben.

## Comments

Umsetzung (Implementer):

- Die Nummernauswahl des Merkers folgt Q genau: Die Id ist die Nummer, `freieNummern` bietet die eigene und die nicht gelegten an, ein Wechsel benennt den Baustein um und die Leitungen folgen. Eigenschaften öffnen Lernende wie bei I und Q über das Kontextmenü, der Doppelklick öffnet sie nur im Erstellmodus.
- „Einfügen“ gibt es im Editor nur als „Aus Zwischenablage laden“ (ganzer Stand); ein Einfügen von Teilen gibt es nicht, also auch keine Prüfung dafür.
- Die Suche nach dem Einzelfehler zählt Negationshinweise (art 1) an M wie an Q mit, obwohl der Editor Q und M nicht negieren lässt; das war bei Q schon so und ist nicht geändert.
- Merker haben keinen Namen und keine Beschreibung (anders als I und Q); falls das gebraucht wird, ist es eine eigene Entscheidung.
- Mit Maxima nicht geprüft (hier nicht installiert): `lk_rueckfuehrung_ok` in `logo-kern.mac` und der neue Vergleichstest „Rückführungsregel“ in `test/logik/kern_vergleich_test.dart` laufen erst auf einem Rechner mit Maxima.
- Bildschirmfotos mit der Palette (`docs/images/`) sind nicht neu erzeugt; der Editor ist nicht in einem echten Browser bedient worden, nur sein Modell in QuickJS.
- Fragen und Elemente in Moodle tragen Editor und Kern in sich und kennen Merker und Regel erst nach dem erneuten Erzeugen.
