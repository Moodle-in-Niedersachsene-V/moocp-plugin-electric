# 0003 Der LOGO-STACK-Baukasten zieht ins Plugin

Status: gilt.

## Entscheidung

Der Baukasten aus dem Projekt `logo-stack-framework` wird Teil dieses Plugins; das alte Repository ist danach überholt. Was im Browser oder im Prüfkern rechnet, zieht unverändert als JavaScript ein (`web/logik/`): Simulation, JS-Prüfkern, Editor, Hilfe, Stil. Der Maxima-Prüfkern zieht ebenfalls ein, denn STACK bewertet mit ihm auf dem Server. Die Werkzeuge in Node.js (Bewertung, Übersetzung nach Maxima, Erzeugen der STACK-Frage, Entwurf) werden nach Dart übersetzt. Danach braucht das Projekt kein Node.js mehr.

Beim Übersetzen sichern Vergleichsdateien ab, dass nichts sich ändert: Einmal mit dem alten Node-Code erzeugte Ergebnisse (Maxima-Daten, STACK-XML, Berichte) liegen als Testdaten im Repository, und die Dart-Fassung muss sie treffen. Abweichungen, die gewollt sind (ADR 0004, L5), sind in den Vergleichsdateien nachgeführt.

Die fachlichen Regeln des Baukastens gelten weiter (Verhalten statt Aufbau, jeder erreichbare Zustand, höchstens 8 Eingänge, `setzt_voraus`, Anlauf-Regel, Entscheidungen der Lehrkraft). Sie stehen künftig im Skill `elektro-logikaufgabe` und in der README dieses Projekts.

Der Test, der beide Prüfkerne auf bitgleiche Ergebnisse prüft, läuft mit `dart test`: JS-Kern über QuickJS, Maxima als Prozess. Er braucht Maxima und läuft deshalb nur auf dem Entwicklungsrechner; ohne Maxima wird er übersprungen und meldet das.

## Verworfen

Den Baukasten als eigenes Repository behalten und beim Bauen einbinden (er hat ohne das Plugin keinen eigenen Zweck mehr). Die Werkzeuge in JavaScript lassen und über QuickJS ausführen (sie lesen Dateien und starten Prozesse mit Node-APIs; der Teil, der sich lohnt, ist der Prüfkern).
