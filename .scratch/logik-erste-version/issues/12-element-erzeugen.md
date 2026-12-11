# 12 Element erzeugen und zurücklesen

Status: ready-for-agent
Blocked by: 05, 10, 11

Unter `lib/features/logik/data/`: aus einer Logikaufgabe eine Element-HTML-Datei erzeugen (Editor im Schülermodus, JS-Kern bei Feedback, Anzeige-Schalter, vollständige Logikaufgabe als JSON-Block) nach den Regeln von moocp für Elemente (keine fremden Adressen, kein Nachladen, Kopf setzt moocp). Dazu der passende `<iframe>`-Ausschnitt mit `title` und Höhe. Umgekehrt: aus einer von moocp gelesenen Element-Datei die Logikaufgabe zurückgewinnen.

Akzeptanz: Hin und zurück ergibt dieselbe Logikaufgabe; Test gegen die Prüfregeln von moocp für Elemente (`elementFehler` als Vorbild).
