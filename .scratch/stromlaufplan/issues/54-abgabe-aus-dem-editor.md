# 54 Stand aus dem Editor direkt als Abgabe einreichen (aufgeschoben)

Status: needs-info
Blocked by: Entscheidung in moocp, https://github.com/Moodle-in-Niedersachsene-V/moocp/issues/670

## Ziel
In der Aktivität Aufgabe gibt ein Knopf „Abgeben“ im Editor den aktuellen Stand als Abgabe dieser Aufgabe vor; Lernende bestätigen nur noch in Moodle. Gilt für beide Editoren (Logikaufgabe und Stromlaufplan).

## Warum aufgeschoben
Das Element läuft im abgeschotteten Rahmen und kommt nicht an die Moodle-Sitzung ([ADR 0005](../../../docs/adr/0005-einsatzorte.md)). Ohne `allow-same-origin` bliebe nur eine Nachricht an die Seite und ein Skript in der Beschreibung, das mit der Sitzung aller läuft, die die Seite öffnen; das lassen die Regeln von moocp für den Regelbetrieb nicht zu. Moodle bietet dafür außerdem keine Schnittstelle für die Seite (`mod_assign_save_submission` ist nicht für AJAX freigegeben), es bliebe Moodles HTML-Formular.

## Wenn moocp einen Weg freigibt
- ADR 0005 ändern: Der Satz, die Abgabe per Skript gehe nur mit `allow-same-origin` oder einem Moodle-Plugin, ist unvollständig; den Weg über eine Nachricht an die Seite nennen und nach der Entscheidung in moocp einordnen.
- `lib/core/moodle/element_regeln.dart` (Befund für `parent.`), die Erzeugung der Elementdatei, requirements.md, README und beide Skills anpassen.
- Zuerst die Stufe „nur vorbelegen“ im Testkurs erproben: Der Stand steht im Feld für Online-Text, gespeichert wird mit Moodles Knopf.
- Zu beachten: Ohne „Abgabetaste muss gedrückt werden“ ist Speichern schon die endgültige Abgabe; Gruppenabgaben und vorhandener Online-Text würden überschrieben.

## Ohne Freigabe möglich
Ein geführter Weg ohne Skript: Knopf „Stand für die Abgabe kopieren“ und ein Satz, wo er einzufügen ist. ADR 0005 lehnt einen eingebauten Ablauf dafür bisher ab; das wäre eine eigene Entscheidung.
