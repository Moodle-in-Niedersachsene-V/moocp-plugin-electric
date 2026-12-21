# 49 Korrekturen nach dem Review von Meilenstein 4

Status: resolved
Meilenstein: 4
Blocked by: 43

## Ziel
Die Befunde der drei Reviews zu Frage, Element, Papierfassung, Zurücklesen, Sperren, Skill und Dokumenten sind behoben oder mit Grund dem Entwickler vorgelegt.

## Umfang

### Falsche Note
1. `PlanPruef.auswerter` gibt den Fingerabdruck als Feld weiter; im Antwortfeld `ans1` steht dann `2,16,…` ohne Klammern, und Maxima lehnt jede Abgabe ab. Der Auswerter schreibt den Text `[2,…]` wie der Auswerter der Logikaufgabe. Ein Test führt den Startcode der Frage mit nachgebildeten Antwortfeldern aus und gibt, was dort steht, an Maxima.
2. Der Rückmeldetext in `ans3` kann Folgen enthalten, die STACK in Eingaben umschreibt (`$$`, `on…=`, `href=`, `src=`); dann stimmt die Prüfsumme nicht, und es gibt 0 Punkte. `bereinigeText` entschärft sie; ein Test schickt Texte durch eine Nachbildung der Regeln.
3. Eine gesperrte Vorgabe, die nicht in der Musterlösung steckt, macht die volle Punktzahl unerreichbar; die Aufgabenprüfung meldet das.
4. `elektro_stromlaufplan_frage` und `_element` erzeugen aus einer ungeprüften Aufgabe; sie prüfen vorher und lehnen mit den Meldungen ab.

### Verlorene Arbeit
5. Der freie Text gesperrter Teile gehört nicht zum Vergleich mit der Vorgabe (eine reine Formänderung der Lehrkraft sperrt sonst gespeicherte Dateien aus).
6. Wirft die Auswertung im Startcode der Frage, bleibt der alte Stand in den Antwortfeldern, ohne dass jemand es merkt: sichtbare Meldung im Editor.
7. Lässt sich die gespeicherte Antwort nicht laden, startet der Editor aus der Vorgabe mit Meldung statt gar nicht.
8. Der Start im Element zeigt einen Fehler an, statt einen leeren Rahmen zu lassen.

### Bricht im Gebrauch
9. Texte der Aufgabe mit Adressen, `import`, `fetch`, `{@`, `]]>` lassen die Frage mit einer Meldung über den „Editor-Code“ scheitern: Die Texte werden getrennt geprüft und das Feld genannt, oder so eingebettet, dass die Prüfung nur den Code trifft.
10. Der Aufgabentext steht in der Frage roh, im Element maskiert: in beiden maskiert.
11. Eine Logikaufgabe, an ein Planwerkzeug gegeben (und umgekehrt), bekommt den Hinweis auf das richtige Werkzeug.
12. Werkzeugparameter vom falschen Typ (`aufgabe`, `entwurf`, `aufgabentext`, `vorlage`) werden gemeldet, nicht still übergangen; ein nicht lesbarer Stand der Seite ebenso.
13. Freitext im Plan bekommt eine Längengrenze.
14. `<ordner>/dateien` wird wie `<ordner>` aufgelöst; ein gescheitertes Suchen des Web-Ordners wird nicht bis zum Neustart behalten.

### Hinweise für die Lehrkraft
15. Die Aufgabenprüfung nennt ab 8 Quellen, wie viele die Aufgabe belegt und wie wenig Reserve Lernenden bleibt; der Skill sagt es, ebenso dass Freitext-Kennzeichen genau stimmen müssen (Großschreibung, keine Leerzeichen) und dass Lernende beim Ansehen ihres abgegebenen Versuchs die Auswertung sehen (Überprüfungsoptionen des Tests).

### Projektregeln
16. Gemeinsam in `lib/core/`, soweit die Ausgabe der Logikaufgabe zeichengleich bleibt: die Regel für den Zielordner einer Sitzung und die Antworten des Standnummer-Protokolls, die Regel `bestaetigt` der Abnahme, das Erzeugen von Kennung und Schlüssel, der Rahmen der Papierfassung, `htmlMaskiert`.
17. `docs/design.md` und ADR 0019 beschreiben `planNetzliste`, `vergleichePlanAufbau` und `rechneAbnahmeNach` als das, was sie sind (noch ohne Aufrufer in den Werkzeugen).
18. Kleines: Ticketnummer im Kommentar von `element_rahmen.dart`, Begründung im Kommentar von `plan.css`, „Korrektur“ im Skill, Zusicherung in `fingerabdruck_test.dart` (ganzer Schritt), Testname in `vorgabe_sperren_test.dart`, Leerzeile im CHANGELOG.

## Dem Entwickler vorzulegen (nicht umgesetzt)
- Die Auswertung im Antwortweg der Frage läuft in einem Zug über bis zu 100 000 Zustände; ein krankhafter Plan friert den Rahmen bei jeder Änderung ein. Eine kleinere Grenze dort hieße „nicht prüfbar“ für Pläne, die „Lösung prüfen“ noch bewertet.
- Im Lesemodus zeigt der Editor die Auswertung auch ohne Rückmeldung, wie der Logikeditor (ADR 0008); Lernende sehen sie beim Ansehen des Versuchs.
- Kennzeichen im Freitext automatisch groß schreiben (Eingabehilfe).
- Punkt 2 trifft die Logikaufgabe genauso; die Korrektur liegt im gemeinsamen Kern.

## Comments

- Stand: Punkte 1 bis 15 und 17 umgesetzt; die ganze Testsuite läuft grün (2195 Tests, Maxima eingeschlossen). Punkt 1 hat einen Test, der den Startcode der Frage ausführt und die geschriebenen Antwortfelder an Maxima gibt; der Editor ist dort nachgebildet, Auswerter, Fingerabdruck und Maxima sind echt. Punkt 2: `bereinigeText` schreibt `=` und `$` als Vollbreite-Zeichen; die zwei aufgezeichneten Logikfragen ändern sich um genau diese Zeile. Punkt 9: Texte der Aufgabe werden maskiert eingebettet, statt die Frage abzulehnen. Punkt 16 teils: gemeinsam sind die Abnahmeregel, das Erzeugen der Kennung und der Rahmen der Papierfassung; Sitzung und Antworten des Standnummer-Protokolls bleiben je Werkzeugdatei, weil fast jeder Satz eigene Namen nennt. Punkt 18: die Zusicherung in `fingerabdruck_test.dart` ist unverändert. Offen: Die Logikwerkzeuge für Frage und Element prüfen die Aufgabe ebenfalls nicht vor dem Erzeugen; die Logikfrage hat keinen Test über den Startcode bis Maxima. Nicht geprüft: Browser und Moodle.
