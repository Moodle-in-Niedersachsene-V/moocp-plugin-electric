# 18 KI ändert den offenen Editor

Status: resolved
Blocked by: –

Die Lehrkraft baut im Erstellmodus und will dabei mit der KI weiterreden („bau noch einen Eingang für die Leuchte ein“) und die Änderung sofort im Editor sehen. Bisher blockiert `elektro_logik_editor`, bis „Fertig – an die KI geben“ gedrückt ist; solange kann die KI nichts tun.

## Lösung

1. `elektro_logik_editor` kehrt sofort zurück, sobald die Seite geöffnet ist; der Editor bleibt offen. „Fertig – an die KI geben“ legt den Stand als fertig ab, „Abbrechen“ verwirft ihn.
2. Neues Werkzeug zum Lesen des Stands: liefert den aktuellen Stand des offenen Editors (auch Änderungen der Lehrkraft), eine Standnummer und ob die Lehrkraft schon „Fertig“ oder „Abbrechen“ gedrückt hat. Ist „Fertig“ gedrückt, ist der Stand derselbe, den bisher `elektro_logik_editor` zurückgab.
3. Neues Werkzeug zum Ändern: nimmt einen vollständigen neuen Entwurf und die Standnummer, auf der er beruht. Die Seite holt ihn bei ihrer sekündlichen Abfrage ab, übernimmt ihn als einen rückgängig machbaren Schritt (Strg+Z) und hebt neue oder geänderte Bausteine kurz hervor. Neue Bausteine ohne Position setzt der Editor an eine freie Stelle.
4. Hat die Lehrkraft seit der genannten Standnummer selbst etwas geändert, wird die Änderung abgewiesen; die KI liest neu und versucht es noch einmal. Die KI überschreibt nie, was die Lehrkraft gerade gebaut hat.
5. Nur Erstellmodus; Elemente und Fragen für Lernende bleiben unverändert.

## Abnahme

- Editor öffnen, KI-Werkzeug kehrt sofort zurück; Stand lesen zeigt Änderungen der Lehrkraft.
- Änderung der KI erscheint binnen etwa einer Sekunde im Editor, ist hervorgehoben und mit einem Strg+Z rückgängig.
- Änderung auf veraltetem Stand wird abgewiesen, mit einer Meldung, die der KI sagt, was zu tun ist.
- Nach „Fertig“ liefert das Lesen den fertigen Stand; der weitere Weg (Prüfen, Frage, Element) ist unverändert.
- Skill beschreibt den neuen Ablauf. Tests, Doku (design.md, README, CHANGELOG) angepasst.

## Umsetzung

Gebaut: `elektro_logik_editor` kehrt sofort zurück; neue Werkzeuge `elektro_logik_editor_lesen` (offen: Entwurf und Standnummer; „Fertig“: Antwort wie früher; „Abbrechen“) und `elektro_logik_editor_aendern` (`entwurf`, `standnummer`; wartet bis zu fünf Sekunden auf die Seite). Die Seite zählt die Standnummer, meldet Stand und Nummer mit `POST api/stand` und holt Änderungen über `api/status`; sie prüft die Nummer vor der Übernahme noch einmal, übernimmt je Seite als ein Rückgängig-Schritt, rahmt Neues sechs Sekunden blau und meldet es im Kopfbereich; beim Ziehen wird danach übernommen. Das Ergebnis von „Fertig“ und „Abbrechen“ bleibt im `EditorDienst` lesbar, bis ein neuer Editor geöffnet wird; der Server endet damit weiter, sobald kein Editor offen ist. Entscheidungen in `docs/design.md` („KI ändert den offenen Editor“). Getestet mit Dart-Tests (Dienst, Werkzeuge, `Entwurf.uebernimm` in QuickJS) und einem echten Durchlauf mit Edge ohne Fenster.

Nicht geprüft: Chrome/Firefox, echtes Ziehen mit Bewegung (nur Maus gedrückt), ein Fenster im Hintergrund, das der Browser drosselt (die Antwort kommt dann ggf. nach der Frist: „nicht bestätigt“).
