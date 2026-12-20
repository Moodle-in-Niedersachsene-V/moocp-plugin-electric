# 25 Allgemeine Zustandssuche erkundung.js

Status: ready-for-agent
Meilenstein: 3
Merkmale: parallel möglich

## Ziel
Eine allgemeine, wiederaufnehmbare Breitensuche über Zustandsmaschinen mit Gegenbeispiel existiert und ist an einer Spielmaschine getestet.

## Umfang
- Architektur, Abschnitt 5.1 („Search“) und Abschnitt 4 (allgemeine Maschinenschnittstelle).
- `web/gemeinsam/kern/erkundung.js` (global `ElektroErkundung`): `ElektroErkundung.erkunde(maschine, pruefungen, grenze)`, Breitensuche Ebene für Ebene mit kürzestem Gegenbeispiel wie `bewerteListe`; Maschinenschnittstelle `quellen`, `starts()`, `moegliche(z)`, `schritt(z, e)` (null = schwingt), `schluessel(z)`, `beobachte(z)` (ganzzahliger Vektor); Produktsuche zweier Maschinen über dieselben Quellen mit Ergebnis gleich, verschieden mit Spur oder unbestimmt am Limit; wiederaufnehmbar (`laufe(bisMs)`).
- Maschinen melden anstehende Zeitereignisse je Zustand (damit spätere Zeitbausteine anschließen können; nichts davon wird gebaut).
- Der Logikkern `logo-pruef.js` behält seine eigene Suche.

## Abnahme
- Neuer Test `test/gemeinsam/erkundung_test.dart`: Suche und Produktsuche auf einer Spielmaschine, kürzestes Gegenbeispiel, Wiederaufnahme in Scheiben, Limit.
- `einbettung_test.dart` deckt die Datei ab; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Die Datei wird in v1 nur vom Stromlaufplan benutzt.
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein; `test/support/plan_kern_zugriff.dart` lädt sie bei Bedarf mit.

## Comments
