# 08 Einschwingen, Schritt, Ereignisse, Zeit, Überlappungsprobe

Status: ready-for-agent
Meilenstein: 1
Blocked by: 07
Merkmale: riskant

## Ziel
Der Kern schaltet vollständig: Einschalten, Einzelschritt, Zeitereignisse, Flattern und die Überlappungsprobe sind implementiert und deterministisch.

## Umfang
- `web/stromlaufplan/kern/plan-sim.js`: `einschalten`, `schritt`, `ereignisse`, `anzeige` und `einschwingen` nach Architektur, Abschnitt 3.4 und Abschnitt 4: Zustand nach 3.2, gleichzeitiges Schalten aller Spulen aus derselben Stellung, anzug- und abfallverzögerte Relais ohne Zusatzzustand, genau ein Ereignis je Schritt (`{art:'eingang', i}` oder `{art:'zeit', k}`), Auslösen und Rücksetzen, Rastverhalten, Taster als Drücken und Loslassen, Flattern (`stabil: false`, Benennung der betroffenen Betriebsmittel), Überlappungsprobe.
- `PlanSim.anzeige(anlage, zustand)` liefert, was die Oberfläche braucht (Potentiale der Leitungen, geschlossene Kontakte, erregte Spulen und Leuchten, Motor mit Richtung und Y/Δ, Restzeit, ausgelöste Organe, Kurzschluss samt Diagnose). `inneres` wird in Ticket 09 ergänzt.

## Abnahme
- Neue Tests: `test/stromlaufplan/schritt_test.dart`, `test/stromlaufplan/zeit_test.dart`, `test/stromlaufplan/reihenfolge_test.dart` (gemischte Reihenfolge von `bauteile` und `leitungen`, gleiches Ergebnis).
- Eine Wendeschützschaltung ohne Verriegelung wird durch die Überlappungsprobe als Kurzschluss erkannt; eine richtig verriegelte löst keinen Fehlalarm aus.
- Das Flatterlimit `2·(Anzahl Betriebsmittel) + 4` ist umgesetzt.
- Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Architektur, Abschnitt 10, Punkt 1: Die Überlappungsprobe ist eine Fachregel jenseits des Wortlauts der Spezifikation; sie wird wie beschrieben gebaut und im Bericht an den Entwickler als Bestätigung offen genannt.
- Architektur, Abschnitt 10, Punkt 8: Zwei gleichzeitig gestartete Zeitrelais werden in beiden Ablaufreihenfolgen erkundet (in den ADR 0016 aufnehmen, nicht ändern).
- Verworfen: sequentielles Aktualisieren in Planreihenfolge und das Erkunden aller Schaltreihenfolgen.

## Comments
