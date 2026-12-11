# 06 Kerntests: bitgleich mit Maxima, Orakel

Status: ready-for-agent
Blocked by: 05, 07

`test/pruefkern.test.js` und `test/orakel.test.js` des Baukastens nach Dart übersetzen: JS-Kern über QuickJS gegen Maxima-Kern als Prozess, Beispiele, Zufallsschaltungen mit festem Startwert, manipulierte Antworten, Einschwingen, Nachspielen der Gegenbeispiele, zufällige Bedienfolgen. Maxima-Pfad wie im Baukasten (`C:\maxima-5.50.0`, sonst Umgebungsvariable `MAXIMA`). Ohne Maxima werden diese Tests mit Hinweis übersprungen (Tag `maxima`).

Akzeptanz: Mit Maxima grün; ohne Maxima übersprungen, nicht rot.
