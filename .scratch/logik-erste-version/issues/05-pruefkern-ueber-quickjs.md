# 05 Prüfkern über QuickJS: bewerten und Logikaufgabe prüfen

Status: resolved
Blocked by: 02, 04

Unter `lib/features/logik/domain/`: Logikaufgabe und Schaltung als unveränderliche Modelle (Format: README des Baukastens, Abschnitt 3), Laden der JS-Dateien in eine `JsEngine`, `bewerte`, `pruefeAufgabe`, `berichtText` als Dart-Fassung von `werkzeuge/bewertung.js` (ohne Maxima-Zweig). Die JS-Dateien werden zur Laufzeit aus `web/logik/` neben dem Programm gelesen.

Messung: Laufzeit des JS-Kerns in QuickJS für die größte Zufallsschaltung (8 Eingänge, ~29 Bausteine) im Vergleich zu Node; Ergebnis als Kommentar.

Akzeptanz: Alle Beispiele treffen ihr `erwartet`; Berichte und `pruefeAufgabe` treffen die Vergleichsdaten aus 04.

## Comments

**Messung (2026-12-11):** Laufzeit des JS-Kerns für die größte der 30 Zufallsschaltungen, die `werkzeuge/zufall.js` des alten Repositorys mit `erzeuge(30, 8, 25, 1)` liefert (Startwert 1, 8 Eingänge, 25 + 4 Ausgangsbausteine = 29 Bausteine, Eingangsarten gemischt wie dort festgelegt); es ist Schaltung Nr. 19 mit 1200 Zuständen (die nächstkleineren haben 912 und 576). Der alte Code wurde nur gelesen. Gemessen wurde jeweils ein ganzer Aufruf von `bericht` (Übersetzen, Prüfen, Bericht): in Node 22.15.0 direkt, in QuickJS über `JsPruefkern.bewerte` einschließlich JSON-Weg von Dart hinein und zurück. Je 25 Läufe in einem Prozess, der erste getrennt, Median der übrigen 24. Rechner: Intel Core Ultra 7 155H, 31 GB, Windows 11, Netzbetrieb ohne besondere Einstellung.

- Node: Median 6,3 ms (Bereich 5,4 bis 10,3 ms), erster Lauf 8,3 ms.
- QuickJS (Dart, FFI): Median 162 ms (drei Prozesse: 162,5 / 161,7 / 164,7 ms, Bereich rund 150 bis 168 ms), erster Lauf 158 bis 177 ms. Der Kern lädt in 55 bis 77 ms.
- QuickJS ist damit rund 26-mal langsamer als Node (V8 mit JIT gegen einen Interpreter). Der JSON-Weg macht nur einen kleinen Teil aus; die Zustandssuche dominiert.

Bewertung: Für das Prüfen einer Lösung (Gegenbeispiel in der Antwort der KI) und die Aufgabenprüfung (drei Bewertungen, rund 0,5 s im ungünstigsten Fall) ist das unkritisch. Angenommene Grenze für „interaktiv“: unter einer Sekunde je Werkzeugaufruf, denn der Aufruf läuft ohnehin über die KI-Sitzung. Der Browser-Editor rechnet weiter mit V8 und ist nicht betroffen. Die Obergrenze von 8 Eingängen und 100000 Zuständen begrenzt den schlimmsten Fall; die 1200 Zustände dieser Schaltung sind der größte der 30 Fälle, nicht die Höchstgrenze. Ein Prüflauf mit der Zustandsgrenze (100000 Zustände) würde bei gleicher Geschwindigkeit rund 13 s dauern; ob das vorkommt, ist offen.

Die Messskripte liegen im Scratchpad (`erzeuge.js` für Schaltung und Node-Zeit, `bench.dart` für QuickJS), nicht im Repository.
