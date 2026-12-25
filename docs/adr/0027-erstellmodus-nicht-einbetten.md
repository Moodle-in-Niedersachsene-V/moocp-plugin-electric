# 0027 Der Erstellmodus steht nicht in Frage und Element

Status: gilt.

STACK-Fragen und Elemente tragen den Editor als Text in sich, die Frage sogar zweimal (Fragetext und Musterlösung). Die Frage mit LOGO! lag nur rund 35 kB unter ihrer geprüften Grenze von 1 650 000 Byte. Ein guter Teil des eingebetteten Codes bedient allein Lehrkräfte, die eine Aufgabe bauen.

## Entscheidung

Was nur der Erstellmodus braucht (Entwurf, Kopfbereich, Seitenwahl, Band, Neu, Öffnen, Speichern und „Fertig“, Hilfe des Plan-Editors samt ihren Stilen), steht in eigenen Dateien (`erstellen.js`, `erstellen.css`, beim Plan auch `aufgabenkopf.js` und `hilfe.js`), die allein die Seite des Erstellmodus lädt. Der Editor kommt ohne sie aus und bietet dann keinen Erstellmodus an; wer ihn ohne sie im Erstellmodus startet, bekommt einen Fehler.

## Verworfen

**Alles weiter einbetten.** Kein zweiter Ort für den Editorcode, aber Lernende bekommen Code, den sie nicht nutzen können, und die Grenze der Frage lässt keinen Platz für neue Funktionen.
