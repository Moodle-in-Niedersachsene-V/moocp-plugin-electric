# 21 Größe einer Logikaufgabe für STACK prüfen

Status: wontfix

Überholt durch Ticket 19: Maxima rechnet in der STACK-Frage nicht mehr (nur die Prüfsumme der Auswertung), die Größe einer Aufgabe ist kein STACK-Zeitproblem mehr; eine große Aufgabe braucht im Browser bis wenige Sekunden (Messung in docs/design.md, „Bewertung und Korrektur“), die Suche läuft dann in Stücken, und die Lehrkraft bewertet einen noch offenen Versuch nach. Das CAS-Zeitlimit bleibt ungeprüft, betrifft die Frage aber nicht mehr.
Blocked by: –

Die Bewertung in Maxima braucht bei einer großen Aufgabe (8 Eingänge, viele Merker, rund 2500 Zustände) schon heute etwa 12 s auf dem Entwicklungsrechner; STACK bricht CAS-Rechnungen nach seinem Zeitlimit ab (Einstellung „CAS-Zeitlimit“, `castimeout`, Standard vermutlich 10 s, ungeprüft). Die Grenze „höchstens 8 Eingänge“ im Skill schützt nicht sicher.

Lösung: `elektro_logik_pruefen` schätzt die Rechenzeit in Maxima aus Zuständen × Eingängen (gemessen etwa 0,25–0,5 ms je Zustand und Eingang) samt der Nachprüfung aus Ticket 19 und warnt, wenn eine Aufgabe für eine STACK-Frage zu groß ist; als Element bleibt sie möglich. Der Skill ersetzt die starre Grenze durch diese Warnung.

Offen: das echte Zeitlimit des Servers der Lehrkraft (Einstellung nachsehen oder mit einer Testfrage messen).
