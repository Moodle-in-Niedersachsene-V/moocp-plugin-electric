# 05 Prüfkern über QuickJS: bewerten und Logikaufgabe prüfen

Status: ready-for-agent
Blocked by: 02, 04

Unter `lib/features/logik/domain/`: Logikaufgabe und Schaltung als unveränderliche Modelle (Format: README des Baukastens, Abschnitt 3), Laden der JS-Dateien in eine `JsEngine`, `bewerte`, `pruefeAufgabe`, `berichtText` als Dart-Fassung von `werkzeuge/bewertung.js` (ohne Maxima-Zweig). Die JS-Dateien werden zur Laufzeit aus `web/logik/` neben dem Programm gelesen.

Messung: Laufzeit des JS-Kerns in QuickJS für die größte Zufallsschaltung (8 Eingänge, ~29 Bausteine) im Vergleich zu Node; Ergebnis als Kommentar.

Akzeptanz: Alle Beispiele treffen ihr `erwartet`; Berichte und `pruefeAufgabe` treffen die Vergleichsdaten aus 04.
