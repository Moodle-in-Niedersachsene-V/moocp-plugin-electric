# 50 Korrekturen nach dem Abschlussreview

Status: resolved

Teil der [Spec](../spec.md).

## Was zu tun ist

Das Abschlussreview nach Aktenlage hat neue Aufgaben auf dem Weg gebaut, den der Skill der KI vorgibt, und dabei Folgendes gefunden.

1. **Verschieben der Ansicht wirft einen Fehler.** `zeiger.js`: `beende` der Ansicht-Verschiebung greift auf `svg` zu, das es in `artenFuer` nicht gibt. Jedes Loslassen nach dem Verschieben im Lesemodus und in der Simulation wirft; der Zeiger bleibt auf „greifen“.
2. **Leitungen mit `von`/`nach`: der vierte Abzweig von einem Anschluss lässt sich nicht verlegen, und die KI erfährt es nicht.** Das Werkzeug zum Öffnen des Editors meldet „geöffnet“, die Seite zeigt den Startfehler; beim Ändern antwortet das Werkzeug nach fünf Sekunden mit einer falschen Ursache (Fenster geschlossen). `pruefeAufgabe` nennt die Aufgabe in Ordnung, Frage und Element entstünden mit einer Musterlösung, die nicht startet. Der Skill schreibt genau diese Form vor (`format.md`, Abzweigung).
3. **Tatsachen zu Teillösungen sind falsch, solange die Musterlösung `von`/`nach`-Leitungen hat.** Das Entfernen eines Betriebsmittels lässt Leitungen auf ein fehlendes Bauteil zeigen, der Plan ist ungültig, jede Teillösung meldet 0 Punkte.
4. **Steuerstromkreis allein mit Hilfskontakt eines Motorschutzes.** Ohne Hauptsymbol lautet die Meldung zur richtigen Bezeichnung 95-96, sie passe nicht zu einem Öffner, und rät zu 11-12. Die Einschränkung selbst folgt aus ADR 0017; die Meldung rät Falsches, und der Skill sagt nichts dazu.
5. **Editor, Erstellmodus.** „Öffnen …“ mit ungesicherten Änderungen fragt zweimal; Textfelder der Betriebsmittel im Kopf bleiben nach einer Änderung von außen stehen, wenn Kennzeichen und Art gleich sind; „veraltet“ wird nur für die angezeigte Seite neu bestimmt; die Meldung verspricht Strg+Z für Dinge, die nicht in der Rückgängig-Liste stehen; eine gehaltene Leertaste wird beim Verlust des Fokus nicht losgelassen.
6. **Sätze der Rückmeldung.** Grenztaster und Sensoren in Gegenbeispielen („Einschalten (B1 steht auf Ein)“, „B1, B2 steht auf Ein“); gleiche Zeilen ohne Nennung des Symbols bei falschem Kennzeichen; die Zeitrelais-Regel nennt den verlangten Wert nicht und unterscheidet fehlende von falscher Zeit nicht.
7. **Akten.** Spec Entscheidung 20 (fünf Formregeln); `design.md` (gemeinsame Kerne in einer Liste; „9 bis 38 Zustände“); Bildunterschrift im README zur Prüfung (Punkte und genannter Plan); Beispielsatz im Skill mit altem Höchstwert; `architektur.md` 8.4 und 8.5; README zur Bibliothek (beide Merker von `rechneAbnahmeNach` prüfen; wann `frageDatenAusFragenvariablen` wirft); Skill zum Kennzeichen (was der Kern annimmt); `debug.js` auf der Erstellseite des Plans.
8. **Skill.** Abzweigungen; Teillösungen; Steuerstromkreis mit Motorschutz; gefährliche Pläne mit hoher Punktzahl der Lehrkraft als Gegenprobe zeigen; bei „halten“-Anforderungen an Varianten mit Verriegelung denken.

## Nicht Teil dieses Tickets

- Wendeschaltung ohne Tasterverriegelung „schwingt“ (beide Spulen ziehen im selben Schritt an): Entscheidung des Entwicklers über das Modell (ADR 0015).
- Gewichte der Beispielaufgaben.

## Comments

1. `zeiger.js`: `k.svg` statt `svg`; alle Editor-, gemeinsamen und Kerndateien mit ESLint (`no-undef`) geprüft, nichts weiter gefunden. Im Browser nicht ausprobiert.
2. Router: `PlanLeitungen.suche` versucht von einer schon verlegten Leitung desselben Anschlusses weiter, wenn der Anschluss selbst zugestellt ist (Test in `modell_test.dart`, ein Anschluss mit 1 bis 8 Abzweigen, Raster 60 und 80). Die Prüfung der Aufgabe (`editorProbleme`) und die Werkzeuge zum Öffnen und Ändern nennen eine Vorgabe oder Musterlösung, die der Editor nicht lädt, mit dem Satz des Modells; die Seite quittiert eine abgelehnte Änderung mit „abgelehnt“ und ihrem Grund; der Skill (`format.md`) beschreibt, was geht.
3. Teillösungen gehen durch das Modell des Editors (`alsImEditor`); Test mit der Aufgabe aus `format.md`.
4. Der Satz zu 95-96 ohne Hauptsymbol sagt, dass das Hauptsymbol fehlt, und rät keine anderen Nummern; Punkte unverändert; Skill ergänzt.
5. „Öffnen …“ fragt einmal, Textfelder im Kopf folgen einer Änderung von außen, „veraltet“ je Seite, Strg+Z nur für Pläne versprochen, Leertaste wird beim Verlassen des Fensters losgelassen. Nur im Quelltext, nicht im Browser geprüft.
6. Sätze: Schalter „eingeschaltet“, Sensoren und Not-Halt „betätigt“, „nicht mehr betätigen“; Symbol im Kennzeichensatz genannt, bei gleichen Zeilen mit dem Strompfad; Zeitrelais unterscheidet fehlende und falsche Zeit, ohne den Sollwert zu nennen.
7. Akten angepasst (Spec 20, Design, Skill, Architektur 8.4/8.5, README Bibliothek). Die Bildunterschrift zur Prüfung stimmt mit dem Bild und der Bewertung überein (19 von 24, P1 fehlt), das Bild blieb. `debug.js` bleibt: Die Liste der gemeinsamen Editor-Dateien ist die eine Wahrheit für beide Seiten.
8. Skill: Abzweige, Teillösungen, Motorschutzrelais im Steuerstromkreis, gefährliche Pläne mit hohen Punkten, Varianten mit Verriegelung.
