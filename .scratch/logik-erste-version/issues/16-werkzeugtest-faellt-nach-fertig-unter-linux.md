# 16 Test „nach Fertig liefert Lesen den fertigen Stand“ fällt unter Linux

Status: needs-triage

In `test/logik/werkzeuge_test.dart` fällt der Test „elektro_logik_editor_lesen und elektro_logik_editor_aendern nach Fertig liefert Lesen den fertigen Stand und Ändern wird abgewiesen“ unter Linux bei jedem Lauf, allein und in der ganzen Suite.

## Befund

- Meldung: `HttpException: Connection closed before full header was received`, Adresse `…/api/status` des Editor-Servers, mit dem Zusatz „This test failed after it had already completed“.
- Der Fehler kommt also aus einer Anfrage, die noch läuft, wenn der Test fertig ist und der Server schließt: Der Test wartet nicht auf alles, was er angestoßen hat.
- Alle anderen Tests der Suite laufen unter Linux durch, auch die mit Maxima.

## Offen

- Ob der Test unter Windows ebenfalls fällt oder dort nur zufällig durchläuft.
- Welche Anfrage an `/api/status` offen bleibt (eine Statusabfrage des Editors oder des Tests selbst) und ob das auch außerhalb des Tests beim Schließen des Editors eine Rolle spielt.
