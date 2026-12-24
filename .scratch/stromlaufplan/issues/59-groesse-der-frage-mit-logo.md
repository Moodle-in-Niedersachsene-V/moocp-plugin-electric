# 59 Größe der Frage mit LOGO!

Status: needs-triage

## Ziel

Eine STACK-Frage mit LOGO! ist rund 1,77 MB groß, die ohne rund 1,26 MB; angestrebt waren höchstens 1,65 MB.

## Was zu tun ist

- Der Block der Musterlösung im allgemeinen Feedback kommt ohne den Editor der Logikaufgabe (mit Hilfe und CSS) aus; das spart rund 0,2 MB. Dann zeigt die Seite der Musterlösung das Programm nicht in der Programmansicht; vorher klären, ob das hinnehmbar ist oder wie das Programm dort sonst zu sehen ist.

## Hinweise

- Messen: `dart test test/stromlaufplan/messung_groesse_test.dart --run-skipped -t messung -r expanded`.
- Ob Moodle die Größe überhaupt stört, zeigt [Ticket 60](60-probe-in-moodle.md).
