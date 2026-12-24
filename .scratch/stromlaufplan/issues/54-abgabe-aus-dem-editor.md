# 54 Stand aus dem Editor direkt als Abgabe einreichen

Status: resolved

## Ziel
In der Aktivität Aufgabe gibt ein Knopf „Abgeben“ im Editor den aktuellen Stand als Abgabe dieser Aufgabe vor; Lernende bestätigen nur noch in Moodle. Gilt für beide Editoren (Logikaufgabe und Stromlaufplan).

## Answer

moocp liefert die Gegenseite als festes Skript in der Beschreibung (Abgabebaustein, https://github.com/Moodle-in-Niedersachsene-V/moocp/issues/670). Beide Editoren geben im Element mit `mit_abgabe` darüber ab und stellen den gespeicherten Stand wieder her; Entscheidung in [ADR 0026](../../../docs/adr/0026-abgabe-ueber-den-abgabebaustein.md), Aufbau in docs/design.md, „Abgeben aus dem Editor“. Der Skill fragt nach dem Zweck der Aufgabe und leitet die Einstellungen ab. Ohne Moodle ausprobiert mit `docs/images/quelle/abgabe.html`; die Probe in einem Testkurs ist [Ticket 61](61-abgabe-in-moodle-proben.md).
