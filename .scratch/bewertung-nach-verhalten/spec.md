# Bewertung nach Verhalten: Punkte ohne Korrektur, Einzelfehler als Diagnose

Status: ready-for-agent

Entscheidung und Gründe: [ADR 0009](../../docs/adr/0009-punkte-nur-nach-verhalten.md). Diese Spec sagt, was sich dadurch ändert; die Tickets unter `issues/` teilen es in Arbeitspakete.

## Problem

Die Bewertung schreibt einer Lösung über eine vermutete Ein-Schritt-Korrektur Punkte für Anforderungen gut, die sie verletzt (`betrifft`, Fehlerort, `mitKorrektur` in `web/logik/kern/logo-pruef.js`). Das gibt manchen Lösungen zu viele Punkte (volle Punktzahl trotz verletzter Anforderung, Punkte für ein Band, das nicht gebaut ist), anderen keine (ein falscher Anschluss über eine Rückführung: 0 Punkte), und trifft das Urteil der Lehrkraft nicht. Im Modus „Bewertung prüfen“ verlangt die Lehrkraft dann Soll-Punkte, die kein Schema erfüllen kann.

## Zielbild

1. Punkte gibt es nur für das Verhalten der abgegebenen Schaltung.
2. Ein Einzelfehler wird gesucht und genannt, ändert aber keine Punkte.
3. Teilpunkte für den Aufbau vergibt die Lehrkraft beim Nachbewerten; das Plugin liefert die Tatsachen.

## 1. Punkte

- Das Ergebnis einer Bewertung ist das von `bewerteOhne` (JS-Kern) bzw. `lk_bewerte` ohne Hinweis (Maxima-Kern): je Anforderung erfüllt, verletzt oder „Bedingung tritt nie ein“, angerechnet nach `setzt_voraus`. Die Regel „Bedingung muss eintreten“ bleibt unverändert.
- Eine Antwort ist `[bl, aus]`. Einen dritten Eintrag (Hinweis) gibt es nicht mehr.
- `betrifft` gehört nicht mehr zum Format einer Anforderung (Abschnitt 5).

## 2. Einzelfehler

- **Bestimmung.** Eine Lösung hat einen Einzelfehler, wenn sie gültig ist, nicht schwingt, nicht die volle Punktzahl hat und es eine Ein-Schritt-Änderung gibt, nach der die Schaltung nicht schwingt und die volle Punktzahl erreicht (Punkte nach Abschnitt 1 gleich Höchstpunkte). Diese Änderung ist die **Korrektur**.
- **Vorrat.** Wie bisher `alleHinweise`/`anwende` in `logo-pruef.js`: (1) eine Negation an einem Pin oder am Ausgang eines Bausteins umschalten, (2) den Typ eines Bausteins tauschen (AND, NAND, OR, NOR, XOR untereinander mit den bisherigen Einschränkungen beim XOR; beim RS S und R tauschen), (3) die Quelle eines Pins ändern. Der Vorrat und die Reihenfolge (Negationen, Typtausch, Verbindungen; je Art nach Baustein, Pin, neuer Quelle) ändern sich nicht.
- **Auswahl.** Die erste Änderung in dieser Reihenfolge, die zur vollen Punktzahl führt. Die Suche darf dort aufhören.
- **Kein Fehlerort.** Die Regel „leerer Fehlerort ist unzulässig“ entfällt mit dem Fehlerort: Eine Änderung, die zur vollen Punktzahl führt, ist immer eine echte Korrektur (auch die Negation an einem offenen Pin, wenn sie den Baustein erst arbeiten lässt).
- **Schwingen.** Für eine schwingende Lösung wird wie bisher nichts gesucht.
- **Abkürzungen** sind erlaubt, wenn sie das Ergebnis nicht ändern; ein Test vergleicht mit und ohne (`optionen.ohneAbkuerzung` bleibt). Naheliegend: Die Korrektur muss jede Anforderung mit Punkten heilen, die nicht angerechnet ist; also nur Bausteine, die in den Kegel der Ausgänge jeder verletzten Anforderung hineinwirken, und nur Kandidaten, die das gespeicherte Gegenbeispiel jeder verletzten „immer“-Anforderung überstehen (`gegenbeispielBehoben`).
- **Nur im JS-Kern.** Der Maxima-Kern sucht und prüft keine Korrektur mehr.

## 3. Bericht und Rückmeldung

Bericht (`berichtAus` in `logo-pruef.js`, `Bericht` in `lib/features/logik/domain/bericht.dart`):

- `korrektur` ist `{ text, hinweis, baustein }` oder fehlt. `ort`, `zaehlt`, `zaehlt_text`, `gewinn` und `durch_korrektur` an den Ergebnissen entfallen.
- `korrektur.text` nennt die Stelle ohne „vermutlich“ (die bisherige Form `sicher` von `korrekturText` wird die einzige): „Am Eingang R von B002 fehlt eine Negation.“, „Am Eingang S von B002 ist eine Negation zu viel.“, „B003 ist kein UND, sondern ein ODER.“, „Bei B004 sind die Eingänge S und R vertauscht.“, „Eingang 1 von B001 ist falsch angeschlossen; dorthin gehört S4.“, „Eingang 2 von B003 sollte nicht angeschlossen sein.“ Die Sonderfälle für Ein- und Ausgänge, die die Aufgabe nicht hat (`plan`), bleiben.

Texte, überall gleich für Lernende und Lehrkraft (ein Versuch im Lesemodus zeigt derselben Seite beiden):

| Ort | Text |
|---|---|
| Editor, Kasten über der Liste der Anforderungen (`zeichneRueckmeldung` in `web/logik/editor/editor.js`) | Überschrift „Nur ein Fehler“, darunter `korrektur.text`, darunter „Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl. Die Punkte zeigen, was sie ohne die Änderung leistet.“ |
| Zeilen der Anforderungen im Editor | wie ohne Korrektur; der Zusatz „Zählt trotzdem …“ entfällt |
| Rückmeldung in der STACK-Frage (`rueckmeldungsText`) | „Nur ein Fehler: <text> Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl.“, danach wie bisher „Nicht erfüllt: „…“, „…“.“ mit allen verletzten Anforderungen mit Punkten |
| `berichtText` (`lib/features/logik/domain/bewertung.dart`, Antwort von `elektro_logik_bewerten`) | zweite Zeile „  Einzelfehler: <text> Mit dieser einen Änderung erreicht die Schaltung die volle Punktzahl.“; der Zusatz „zählt trotzdem (vermutete Korrektur)“ entfällt |

## 4. STACK-Frage

- Die Auswertung im dritten Antwortfeld ist `punkte;z;text`. Den Vermerk `offen` gibt es nicht mehr, auch nicht im Hash (`kennzeichen` in `logo-pruef.js`, `lk_summe`/`lk_abnahme` in `web/logik/kern/logo-abnahme.mac`), und nicht die Meldung „… konnte in der verfügbaren Zeit nicht vollständig ausgewertet werden …“.
- `auswerter` schreibt zu jeder Änderung sofort eine Auswertung mit den endgültigen Punkten. Läuft die Suche nach dem Einzelfehler länger als das Budget, steht zunächst der Text ohne die Zeile „Nur ein Fehler“ im Feld, und nach dem Ende der Suche einmal die Auswertung mit ihr (gleiche Punkte). Eine neue Änderung verwirft die laufende Suche. Ohne `anzeige.feedback` ist der Text leer; dann sucht die Frage nichts.
- Die Warnleisten („Deine Lösung wird ausgewertet – bitte kurz warten …“) entfallen samt Option `warnleisten` und `editor.auswertungLaeuft`: Es gibt keinen Zeitpunkt mehr, zu dem eine Abgabe Punkte verliert.
- Fragen, die schon in Moodle stehen, tragen ihren Code selbst und bewerten wie bisher, bis sie neu erzeugt werden (Skill, Abschnitt „Wenn eine Logikaufgabe nicht mehr geht“, Schritt „Neu erzeugen“).

## 5. Format

- `betrifft` entfällt aus `Anforderung` (Dart), aus `aufgabeDaten` (JS), aus der Übersetzung nach Maxima und aus dem Skill. Eine gelesene Logikaufgabe mit `betrifft` (Altbestand in Moodle) wird ohne Fehler gelesen; das Feld wird nicht ausgewertet und nicht wieder geschrieben.
- Der Hinweis von `elektro_logik_pruefen` zu Anforderungen ohne `betrifft` entfällt.
- `ordneAenderungEin` findet betroffene Anforderungen nur noch über den Namen im `ausdruck`.

## 6. Probelösungen und Modus „Bewertung prüfen“

- Kandidaten „Einzelfehler“: jede Ein-Schritt-Änderung der Musterlösung, ohne schwingende und ohne die, die die volle Punktzahl behalten. Der Ausschluss „leerer Fehlerort“ entfällt.
- Bewertung der Kandidaten: nach Abschnitt 1, einmal, ohne Suche. Die Zweiteilung (erst ohne Korrektursuche als Untergrenze, dann die Gewählten genau) entfällt. Auswahlregeln 1 bis 5 und Beschreibungen bleiben.
- Rechts neben der Schaltung zeigt der Modus die Bewertung wie bei Lernenden, also bei einer Lösung mit Einzelfehler auch den Kasten „Nur ein Fehler“.
- Unter dem Urteil steht bei jeder Lösung, deren Bericht eine Korrektur hat (Probelösung oder eigene), fest und ohne Klick: „Diese Lösung hat genau einen Fehler. Die Punkte zeigen, was die Schaltung damit noch leistet, nicht wie nah sie an der Musterlösung ist. Mehr Punkte kann die Bewertung dafür nicht geben. In einer Prüfung siehst du den Fehler beim Nachbewerten und kannst Teilpunkte selbst eintragen.“
- Das Urteil bleibt „Punkte passen“ oder „Sollte N Punkte bekommen“ (mit Grund), gespeichert wie bisher als Gegenprobe mit `punkte`. Kein neues Urteil, kein neues Feld in der Logikaufgabe.
- Mit „Fertig“ trägt jede Lösung im Ergebnis an die KI zusätzlich den Text ihrer Korrektur, wenn sie eine hat; `elektro_logik_editor_lesen` nennt ihn bei einer abweichenden Lösung, damit die KI die Abweichung einordnen kann (Abschnitt 7).
- Die Hilfe der Seite (`web/logik/editor/bewertung.html`, „So geht es“) bekommt einen Satz dazu: Punkte gibt es für das Verhalten; ein kleiner Fehler mit großer Wirkung kostet viele Punkte.

## 7. Skill

- `references/anforderungen.md`: Abschnitt „Ein einzelner Fehler: Taster je Anforderung“ wird ersetzt durch „Ein einzelner Fehler“: Punkte nach Verhalten, der Einzelfehler wird genannt, Teilpunkte vergibt die Lehrkraft beim Nachbewerten. `betrifft` kommt nicht mehr vor (auch nicht im letzten Absatz von „setzt_voraus“).
- `SKILL.md`, Entscheidung 6: Der Satz „Eine Gesamtbegrenzung … ein Fehler setzt nicht die ganze Aufgabe auf 0“ und die Pflicht zu `betrifft` entfallen. Neu: Ein einzelner Fehler kann alle Punkte kosten, wenn danach nichts mehr läuft; die Rückmeldung nennt ihn.
- `SKILL.md`, Schritt 3 beim Anlegen: der Satz zum Hinweis „Anforderungen ohne Taster“ entfällt.
- `SKILL.md`, Schritt 4 (Abweichungen): Vor jedem Vorschlag ordnet die KI die Abweichung ein.
  - *Das Schema kann es ausdrücken* (Punkte einer Anforderung, `setzt_voraus`, eine neue Anforderung oder Hilfsanforderung): wie bisher vorschlagen, Ja abwarten, ändern, Modus neu öffnen. Dazu gehört jedes Soll unter den Punkten der Lösung.
  - *Das Schema kann es nicht ausdrücken:* Das Soll liegt über den Punkten, und die Lösung zeigt das Verhalten nicht, für das die Lehrkraft Punkte geben will (richtig gebaute Teile, die wegen eines Fehlers an anderer Stelle nichts bewirken; „nur ein kleiner Fehler“). Die KI ändert nichts. Sie sagt der Lehrkraft in zwei Sätzen, dass die Bewertung nur zählt, was die Schaltung tut, was Lernende in der Übung davon haben (die Rückmeldung nennt den Fehler) und was in der Prüfung geschieht (Nachbewerten), und öffnet den Modus wieder; die Lehrkraft wählt dort „Punkte passen“ oder bleibt bei ihrem Soll und bespricht es weiter. Die Soll-Punkte ändert die KI nie.
- `SKILL.md`, „Eine Lösung bewerten“: Der Bericht nennt einen Einzelfehler („Einzelfehler: Am Eingang R von B002 fehlt eine Negation. …“); Punkte ändert er nicht. Neu: Die Lehrkraft kann eine Schaltung aus einem Versuch selbst in den Chat geben (ohne Namen); mit `abgabe: true` bewertet das Werkzeug sie wie die Frage. Abgaben liest die KI weiterhin nie aus Moodle.
- `references/einsatzort.md`, Einstellungen „Prüfung“: ein Satz zum Nachbewerten (Versuch öffnen, der Editor zeigt Punkte und gegebenenfalls „Nur ein Fehler“, Teilpunkte mit „Bewertung überschreiben“).
- `references/format.md`: `betrifft` aus Beispiel und Feldliste.

## 8. Werkzeug für Abgaben

`elektro_logik_bewerten` bekommt den optionalen Parameter `abgabe` (Wahrheitswert, Vorgabe `false`). Mit `true` gilt die Schaltung als Lösung von Lernenden: Ein- und Ausgänge, die die Aufgabe nicht hat, sind erlaubt und werden bewertet wie in der STACK-Frage (`LogoSim.uebersetze(…, fremde)` mit `fremde = true`). Ohne den Parameter bleibt eine solche Schaltung ein Fehler, damit sich ein Tippfehler in einer Lösung der Lehrkraft zeigt. Die Schaltung hat dasselbe JSON wie überall (`{bloecke: […]}`; Positionen und `einstellungen` werden überlesen), also auch das, was der Editor der Frage als Stand der Lernenden ablegt. Das Werkzeug liest weiterhin nichts aus Moodle.

## Prüfbeispiel

Aufgabe „Steuerung einer Steinmühle“ mit zwei RS-Flipflops, 13 Anforderungen, 25 Punkten. Sie kommt als Testdaten nach `test/support/` (Ticket 02), ohne `betrifft`.

Eingänge: I1 S1 Taster Schließer „Band Ein“, I2 S2 Taster Öffner „Band Aus“, I3 F1 Schalter „Motorschutz ok“, I4 S3 Taster Schließer „Mühle Ein“, I5 S4 Taster Öffner „Mühle Aus“, I6 F2 Schalter „Motorschutz ok“. Ausgänge: Q1 Förderband, Q2 Mühle.

Musterlösung:

```json
{ "bloecke": [
  { "id": "B001", "typ": "OR",  "ein": ["I5", "I6"], "neg_ein": [1, 2] },
  { "id": "B002", "typ": "RS",  "ein": ["I4", "B001"] },
  { "id": "Q2",   "typ": "Q",   "ein": ["B002"] },
  { "id": "B003", "typ": "AND", "ein": ["I1", "Q2"] },
  { "id": "B004", "typ": "OR",  "ein": ["I2", "I3", "Q2"], "neg_ein": [1, 2, 3] },
  { "id": "B005", "typ": "RS",  "ein": ["B003", "B004"] },
  { "id": "Q1",   "typ": "Q",   "ein": ["B005"] }
] }
```

Anforderungen:

```json
[
  { "id": "muehle_laeuft", "art": "erreichbar", "ausdruck": "Q2", "punkte": 0 },
  { "id": "band_laeuft", "art": "erreichbar", "ausdruck": "Q1", "punkte": 0 },
  { "id": "anlauf_muehle", "art": "immer", "ausdruck": "steigt(Q2) -> S3", "punkte": 3, "setzt_voraus": ["muehle_laeuft"] },
  { "id": "anlauf_band", "art": "immer", "ausdruck": "steigt(Q1) -> S1", "punkte": 3, "setzt_voraus": ["band_laeuft"] },
  { "id": "band_nur_mit_muehle", "art": "immer", "ausdruck": "Q1 -> Q2", "punkte": 3, "setzt_voraus": ["band_laeuft"] },
  { "id": "muehle_aus_s4", "art": "immer", "ausdruck": "S4 -> nicht Q2", "punkte": 2, "setzt_voraus": ["muehle_laeuft"] },
  { "id": "muehle_aus_f2", "art": "immer", "ausdruck": "nicht F2 -> nicht Q2", "punkte": 2, "setzt_voraus": ["muehle_laeuft"] },
  { "id": "band_aus_s2", "art": "immer", "ausdruck": "S2 -> nicht Q1", "punkte": 2, "setzt_voraus": ["band_laeuft"] },
  { "id": "band_aus_f1", "art": "immer", "ausdruck": "nicht F1 -> nicht Q1", "punkte": 2, "setzt_voraus": ["band_laeuft"] },
  { "id": "muehle_ein", "art": "immer", "ausdruck": "S3 und nicht S4 und F2 -> Q2", "punkte": 2, "setzt_voraus": ["anlauf_muehle"] },
  { "id": "muehle_halt", "art": "immer", "ausdruck": "vorher(Q2) und nicht S4 und F2 -> Q2", "punkte": 2, "setzt_voraus": ["muehle_laeuft"] },
  { "id": "band_ein", "art": "immer", "ausdruck": "S1 und Q2 und nicht S2 und F1 -> Q1", "punkte": 2, "setzt_voraus": ["anlauf_band"] },
  { "id": "band_halt", "art": "immer", "ausdruck": "vorher(Q1) und Q2 und nicht S2 und F1 -> Q1", "punkte": 2, "setzt_voraus": ["band_laeuft"] }
]
```

Erwartet (mit dem JS-Kern nach den Regeln dieser Spec vorab gerechnet):

| Lösung | Punkte | Korrektur |
|---|---|---|
| Musterlösung | 25 | keine |
| B001 Pin 1 an `I6` statt `I5` | 23 (verletzt: `muehle_aus_s4`) | „Eingang 1 von B001 ist falsch angeschlossen; dorthin gehört S4.“ |
| B001 Pin 1 an `B003` statt `I5` | 0 | „Eingang 1 von B001 ist falsch angeschlossen; dorthin gehört S4.“ |
| B002 mit `"neg_ein": [1]` (Negation zu viel an S) | 20 (verletzt: `anlauf_muehle`, `muehle_ein`) | „Am Eingang S von B002 ist eine Negation zu viel.“ |
| nur B001, B002, Q2 (das Band fehlt) | 11 (`band_halt` zählt nicht) | keine |
| B003 Pin 2 an `I4` statt `Q2` | 23 (verletzt: `band_ein`) | eine (führt zu 25 Punkten) |

Jede der 221 Ein-Schritt-Änderungen der Musterlösung, die nicht schwingt und Punkte kostet, hat eine Korrektur. Die Suche ohne Abkürzungen dauert in Node bei dieser Aufgabe 60 bis 400 ms je Lösung.

## Abgrenzung

- Keine neue Art, Punkte zu vergeben (kein Abzug je Fehler, keine Mindestpunkte).
- Das Plugin liest keine Versuche und keine Abgaben und macht keinen Punktevorschlag für eine Abgabe.
- Auswahlregeln und Zahl der Probelösungen bleiben.
- Bedienung, Simulation und Erstellmodus des Editors bleiben.

## Tickets

| Nr. | Inhalt | Blockiert von |
|---|---|---|
| 01 | Rückmeldung nennt „undefined“, wenn eine Anforderung keinen Text hat (unabhängiger Fehler, vorab) | – |
| 02 | JS-Kern, Bericht und Anzeige: Punkte nach Verhalten, Einzelfehler als Diagnose, Probelösungen | 01 |
| 03 | Maxima-Kern und Übersetzung: Korrektur und `betrifft` entfernen | 02 |
| 04 | STACK-Frage: Auswertung ohne „offen“, Warnleisten entfernen | 02 |
| 05 | `betrifft` aus Format, Prüfung und Einordnung entfernen | 03 |
| 06 | Modus „Bewertung prüfen“: Einzelfehler erklären, Ergebnis an die KI | 02 |
| 07 | `elektro_logik_bewerten` für Abgaben | 02 |
| 08 | Skill und README | 04, 05, 06, 07 |
| 09 | Idee, noch nicht entschieden: Einzelfehler im Bericht des Tests finden | 04 |

Die Tickets werden nacheinander in dieser Reihenfolge umgesetzt, nicht nebeneinander: Mehrere ändern dieselben Dateien (`logo-pruef.js`, `editor.js`, `docs/design.md`). Zwischen Ticket 02 und Ticket 08 nennt der Skill noch `betrifft`; das stört nicht, weil kein Prüfkern es mehr liest.

Jedes Ticket bringt die Stellen in `docs/design.md`, `GLOSSARY.md`, `CHANGELOG.md` und den Kommentaren mit, die sein Teil betrifft; was dort steht, beschreibt nach dem Ticket den neuen Stand, ohne Rückblick. Formatter, Analyzer und Tests sind danach grün. Tests mit dem Tag `maxima` brauchen Maxima auf dem Rechner; wer sie nicht laufen lassen kann, sagt das im Kommentar des Tickets.
