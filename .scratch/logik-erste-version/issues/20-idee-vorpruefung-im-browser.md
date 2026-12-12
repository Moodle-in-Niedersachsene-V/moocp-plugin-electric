# 20 Idee: Vorprüfung im Browser entlastet Maxima

Status: resolved

Überholt durch Ticket 19: Der Browser bewertet in der STACK-Frage vollständig (Suche, Punkte, Rückmeldung), Maxima prüft nur eine Prüfsumme. Die Nachprüfung eines Hinweises in Maxima ist verworfen (docs/adr/0008-bewertung-im-browser.md).
Blocked by: –

Nur angehen, wenn die Laufzeit der Bewertung in STACK (Maxima) zum Problem wird, etwa durch die Korrektursuche aus Ticket 19.

Idee der Lehrkraft: Der Editor im Browser rechnet mit dem JS-Kern vor und gibt Maxima vorbereitetes Material mit, damit der Server nicht alles selbst durchsuchen muss.

Grenze: Was aus dem Browser kommt, kann ein Schüler verändern. Maxima darf es deshalb nur als **Hinweis** nehmen, den es selbst nachprüft, nie als Ergebnis. Beispiel Korrektursuche: Der Browser findet die beste Ein-Schritt-Korrektur und schickt sie mit der Antwort; Maxima prüft nur diese eine Korrektur statt aller. Ein gefälschter Hinweis bringt nichts: Er kann nur eine andere zulässige Ein-Schritt-Korrektur nennen, und die ehrliche Vorprüfung wählt ohnehin die mit den meisten Punkten. Ohne Hinweis (etwa bei einer alten Antwort) sucht Maxima selbst. Ob sich das lohnt, zeigt erst eine Messung.
