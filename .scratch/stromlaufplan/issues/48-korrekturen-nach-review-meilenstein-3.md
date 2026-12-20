# 48 Korrekturen nach den Reviews zu Meilenstein 3

Status: resolved
Meilenstein: 3
Blocked by: 33

## Ziel
Die Fehler, die die drei Reviews zu Prüfkern, Werkzeugen und „Lösung prüfen“ gefunden haben, sind behoben. Vorrang hat alles, was einem Plan mehr Punkte gibt, als sein Verhalten verdient (ADR 0009).

## Umfang A: Prüfkern (`web/stromlaufplan/kern/`, Beispiele)

1. Ein Zeitrelais, das die Aufgabe nicht nennt, läuft in der Suche nie ab. Beispiel: Musterlösung der Selbsthaltung, dazu K9 (`spule_anzug`, 5 s) dauernd am Ausgang von F1, sein Schließer speist die Spule von Q1 an F2, S0 und S1 vorbei: 22 von 22, verdient höchstens 14. Soll: Der Ablauf jedes Zeitrelais im Plan ist ein Ereignis der Suche.
2. Ein Schalter, Taster, Sensor oder Schutzorgan, das die Aufgabe nicht nennt, bleibt in der Suche in Ruhe. Beispiel: S9 (`schalter_s`) vom Ausgang von F1 an Q1.A1: 22 von 22. Soll: Jede Betätigung und jedes Schutzorgan im Plan ist eine Quelle der Suche; die Obergrenze der Quellen gilt für alle zusammen, darüber ist der Plan nicht prüfbar (0 Punkte, mit einem Satz, der sagt, was zu tun ist: Betätigungen entfernen, die die Aufgabe nicht verlangt). Gegenbeispiele nennen fremde Betriebsmittel beim Kennzeichen des Plans; ohne Kennzeichen bei Art und Strompfad.
3. Überbrückte Pole am Hauptschütz bleiben unbemerkt, weil nur „Motor läuft“ beobachtbar ist. Soll: beobachtbare Größe `spannung(M)` (an mindestens einer Klemme des Motors liegt ein Außenleiter); die Beispielaufgaben verlangen damit, dass der Motor bei abgefallenem Schütz spannungsfrei ist. Die Größe steht in der Sprache der Anforderungen wie `rechts(M)`; Architektur, Abschnitt 5.1, und GLOSSARY nennen sie.
4. Gegenbeispiel: Ein Schutzorgan, das auslöst, wird genannt, auch wenn die Aufgabe es nicht nennt („Kurzschluss, F3 löst aus“), und spätere Schritte sagen, dass es noch ausgelöst ist. Gehaltene Taster sind erkennbar („S0 drücken und halten“, „S1 drücken (S0 ist noch gedrückt)“), damit sich der Ablauf in der Simulation nachspielen lässt. Eine Anforderung, deren Ausdruck für den Plan fest steht (`oeffner(S0)`), bekommt keinen Ablauf, sondern einen Satz („S0 ist im Plan als Schließer gezeichnet.“).
5. Fingerabdruck (ADR 0019: alles, was die Bewertung liest): Felder, die über die Gültigkeit entscheiden, gehören in die Prüfform: `text`, `lage` und `zeit` mit ihrem Typ (`null` und fehlend sind verschieden, wenn die Bewertung sie verschieden liest), Textbauteile mit Kennung und Lage. Die Version der Prüfform steigt auf 2.
6. Aufräumen im Kern: `ms` aus dem Bericht (immer 0); nicht benutzte Exporte (`MAX_QUELLEN`, `KURZSCHLUSS`, `STABIL`, `FORMREGELN`, `maschine`), soweit nach den Punkten oben noch unbenutzt; `PHASEN` und `kanonisch` an einer Stelle; `TEXT_PLATZ` aus `auswertung.js`; der Text von `STABIL` spricht nicht von „Ausgang“; Verweise auf Tickets in Kommentaren durch den Grund ersetzen; `steigende(aufgabe, ausdruck)` als öffentliche Funktion des Kerns statt des Griffs in `aufgabeDaten` aus dem Klebstoff; try/catch um `parse` nur für den Fehler des Parsers.
7. Sätze der Rückmeldung (Wortlaut der Vorschläge im Review, Abschnitt 3; sinngemäß übernehmen):
   - „Im Plan fehlt P1.“ → nennt die Art („Im Plan gibt es keine Leuchte P1 (so nennt sie die Aufgabe).“).
   - Kontakt ohne Hauptsymbol: „Q3 (Schließer): Im Plan gibt es keine Spule Q3, zu der dieser Kontakt gehört.“
   - Ordnungsziffer doppelt: nennt die Bezeichnung und was stattdessen geht (23-24, 33-34 …).
   - Endziffern: mit Beispiel (11-12 oder 21-22).
   - Absicherung: „Die Spule Q1 ist nicht abgesichert: Zwischen L1 und Q1 liegt keine Sicherung und kein Leitungsschutzschalter.“; im Text der Testfrage unter „Absicherung:“, nicht unter „Formfehler:“.
   - Schwingen: ein Satz, mit 0 Punkten und Ursache, nicht doppelt und ohne „Keine Bewertung möglich“.
   - Nicht angerechnet: „Zählt erst, wenn „…“ erfüllt ist.“
   - Text der Testfrage nennt verletzte Voraussetzungen ohne Punkte, an denen andere Zeilen hängen.
   - Eine Formzeile, die nichts beurteilt hat, sagt das überall mit demselben Satz.
8. Beispielaufgaben (Vorlage für echte Aufgaben): `kein_kurzschluss` in der Selbsthaltung; Formzeilen und `kein_kurzschluss` hängen an einer Funktionsanforderung statt nur an „läuft“; „Motor nur mit Schütz“ mit mehr Gewicht und `spannung(M1)`; Stern-Dreieck: an `umschalten` hängt, was ohne Umschaltung nicht gelten darf; Verriegelung so, dass sie ohne Verriegelungskontakt nicht erfüllt ist. Jede neue oder geänderte Zeile mit einer Lösung unter `loesungen/`, die sie verletzt, und der erwarteten Punktzahl im Test. Die Musterlösungen bekommen gezeichnete Leitungswege statt `von`/`nach`.

## Umfang B: Dart, Editor, Dokumente

9. Aufgabenprüfung: zusätzlich „Musterlösung ohne Leitungen“ bewerten und 0 Punkte verlangen (Satz wie beim leeren Plan). Teillösungen auch je Zeitrelais. Tatsache (nicht blockierend): Teillösungen mit ihren Punkten bleiben Fakten; der Schlusssatz nennt das wirkliche Anzeichen („Bekommt eine Teillösung viele Punkte, obwohl ihr ein zentrales Betriebsmittel fehlt …“).
10. Werkzeuge: Schema von `bewerten` nennt `bmk` und `anschluesse` (nicht `kennzeichen`); „Die Prüfung meldet 4 Mängel:“ statt „Punkte“; unbekannter Name in einem Ausdruck mit nächstem Schritt; ein Fehler in `schaltung` nennt die Schaltung, nicht die Aufgabe; `[1 Zustand]`; Hinweise, die jede Zeile schon sagt, nicht wiederholen; `_bisherigerEditor` fängt nur den Fehler des Webordners.
11. Abhängigkeiten: Die Plan-Datenschicht und die Planwerkzeuge importieren nichts aus `lib/features/logik/` (nach Ticket 35 aus `lib/core/`). Die Gruppe zu `LogikFormatFehler` in `stromlaufplanaufgabe_test.dart` gehört nach `test/core` oder `test/logik`.
12. Schnittstelle `StromlaufplanPruefkern`: Methoden ohne Aufrufer in `lib/` bleiben nur, wenn Meilenstein 4 sie benutzt (Tickets 36 bis 39 nennen sie); sonst entfallen sie.
13. Editor, Erstellmodus (Spezifikation 2; Architektur 7.2): „Lösung prüfen“ auf den Seiten Musterlösung und Ausprobieren, sobald die Aufgabe Anforderungen hat, wie im Logikeditor. Felder für Titel, Aufgabentext, Texte der Betriebsmittel, Schalter der Anzeige und Stufen der Beschriftung, wie der Kopf des Logikeditors sie hat.
14. Editor, Rückmeldung: Der Hinweis „Lösung geändert – neu prüfen“ bleibt beim Blättern sichtbar. Leerer oder halb gebauter Plan: fehlende Betriebsmittel einmal oben zusammengefasst statt in jeder Zeile; Kontakte einer noch nicht gezeichneten Spule sind kein Beschriftungsfehler, solange das Hauptsymbol fehlt (sie stehen bei „fehlt“). „Wird geprüft …“ einheitlich.
15. Editor, Fehlerbehandlung: `pruefung.js`, `rueckmeldung-ansicht.js`, `datei.js` fangen nur, was der Kern als `{fehler}` meldet oder was eine Datei falsch macht; Programmierfehler gehen weiter. `gibAnKi` nimmt den Schlüssel vor dem Aufruf und sperrt einen zweiten Klick, wie der Logikeditor. `PLAN_HILFE` kommt als Option von `starte`. `hilfe.js`: Themen zu „Lösung prüfen“, zur Spalte Formverstöße und dazu, dass sie die Aufgabe sperren; die Zeile „Eigene Formulierungen.“ entfällt.
16. Lange Funktionen: `baue` in `zeiger.js` (434 Zeilen) je Zugart ein Objekt; `sim-modus.js` und `rueckmeldung-ansicht.js` entlang ihrer Teilansichten.
17. Gemeinsames mit der Logikaufgabe, nur wo der Wortlaut gleich bleibt: Kürzen der Auswertung an einer Stelle in `lib/core/` (die Logikfassung kann um ein Byte zu lang werden, wenn das neue Kennzeichen eine Stelle mehr hat: erst mit reproduzierender Eingabe belegen, dann beheben); Gerüst der Werkzeuge (`melde`, `objektOderNull`, `Anleitung`, Antwort auf Änderungsergebnisse) in `lib/core/mcp/`; Vollbild und Warnung beim Verlassen in `web/gemeinsam/editor/`.
18. Tests: Der Rundlauf in `modell_test.dart` prüft wieder, dass außer `punkte` nichts hinzukommt. Ein Test vergleicht den Aufbau der Berichte beider Aufgabenarten.
19. Dokumente: Ordnerliste in `docs/design.md` vollständig; „noch keine Einsatzorte“ als Stand; GLOSSARY: Zeitrelais bei den Kategorien, dazu Quelle/Betätigung, Schutzorgan, Formzeile, beurteilt, Formverstoß, Entwurf für beide Aufgabenarten; ADR 0013: Formzeile gibt nur Punkte, wenn ihre Regel etwas beurteilt hat, schwingender Plan bekommt keine Formpunkte; ADRs ohne Verweise auf `.scratch`.

## Abnahme
- Zu den Punkten 1 bis 3 und 9 je ein Test mit dem Plan des Reviews, der vor der Korrektur fehlschlägt; die Punktzahlen der bestehenden Beispiellösungen ändern sich nur, wo Punkt 8 die Aufgabe ändert, und jede Änderung steht im Bericht.
- Messung der Suchzeit mit fremden Quellen (schlimmster Fall an der Obergrenze) im Bericht.
- `dart test test/stromlaufplan -x maxima` und `dart test test/logik -x maxima` grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Für den Entwickler (unter Ticket 34): ob ein fremdes Betriebsmittel überhaupt erlaubt sein soll; ob die ADRs 0013 bis 0020 von „Entwurf“ auf angenommen gehen.
- Kein Sonderfall für eine Aufgabe, eine Lösung oder ein Kennzeichen im Kern (`.claude/rules/project.md`).

## Comments

- Umfang A ist umgesetzt; offen ist Umfang B. Abweichungen: (a) Fremde Schutzorgane löst die Suche nicht von Hand aus (sie lösen bei Kurzschluss aus). Sonst scheiterte „einschalten“ an jedem Plan, der eine Sicherung mehr hat als die Aufgabe nennt; dafür bleibt eine Lücke: ein fremdes Schutzorgan, dessen Auslösen etwas einschaltet (Hilfskontakt, oder ein Relais fällt ab und dessen Öffner schaltet), wird nicht gefunden. Steht unter Ticket 34 zur Entscheidung. (b) `TEXT_PLATZ` bleibt doppelt, weil `auswertung.js` in Logikfragen eingebettet ist. (c) Beim Fingerabdruck fehlte die Kennung des Bauteils in der Prüfform; sie ist ergänzt.

- Umfang B ist umgesetzt. Offen geblieben: Vollbild und Warnung beim Verlassen stehen weiter in beiden Editoren (Zusammenlegen änderte die eingebettete Ausgabe des Logikeditors). Die Kürzung der Auswertung liegt in `lib/core/stack/auswertung_kuerzung.dart` und wird nur vom Plan benutzt; die Logikaufgabe behält ihre Fassung mit dem bekannten Überlauf um ein Byte, bis der Entwickler entscheidet. Nicht gesehen: die Erstellseite hinter dem laufenden Plugin nach dem Umbau des Kopfs, „Öffnen“ und „Neu“ mit den Kopffeldern.
