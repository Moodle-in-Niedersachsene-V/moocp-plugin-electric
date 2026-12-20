# 15 Editor-Herauslösung E6: Ansicht, Auswahl, Leiste, Ablage (Oberfläche), teile.css

Status: ready-for-agent
Meilenstein: 2
Blocked by: 14
Merkmale: berührt die Logikaufgabe, riskant

## Ziel
Zoom und Verschieben, Auswahl, Werkzeugleiste und der Datei- und Zwischenablageteil sind gemeinsame Bausteine, das Aussehen bleibt gleich.

## Umfang
- Architektur, Abschnitt 7.1, Schritt E6.
- `web/gemeinsam/editor/ansicht.js`: Zoom und Verschieben (`punkt`, `setzeZoom`, `einpassen`, Rad-Behandlung, Zoom-Konstanten) als Klasse `Ansicht`.
- `web/gemeinsam/editor/auswahl.js`: Auswahlmenge, Rahmenauswahl, Umschalt-/Strg-Taste als Klasse `Auswahl`.
- `web/gemeinsam/editor/leiste.js`: `symbolKnopf`, `knoepfe`, `gruppe`, `werkzeugleiste`, Bänder, Statuszeile, `zeigeMeldung`.
- `web/gemeinsam/editor/ablage.js` (Oberflächenteil): `ladeHerunter`, `waehleDatei`, `kopiereText`, `kopiereMitMarkierung`, Kopier-/Einfügedialoge, CSP-Hinweis, `dateiEintraege`.
- `web/gemeinsam/editor/teile.css`: gemeinsame Stile; `StackQuellen.editorCss` liefert sie vor `editor.css`.

## Abnahme
- Browser-Checkliste aus Ticket 10 durchgespielt und festgehalten; CSS eines erzeugten Elements sieht unverändert aus.
- Die Tests der Logikaufgabe laufen unverändert.
- Die Logik-Suite ist grün: `test/logik/`, `test/core/`, `test/werkzeuge_test.dart`, `test/skills_test.dart`, `test/plugin_*_test.dart`.
- `dart analyze` ohne Meldungen, `dart format` angewendet.

## Hinweise
- Nicht herausgelöst werden Routing (`wegBerechnen`, `Haufen`, `routeLeitungen`, `verzweigungen`), `Modell`, `Entwurf`, Figuren, `standLesen`, `rueckmeldungAnzeige` (Architektur, Abschnitt 7.1, Absatz „Not extracted“).
- Ohne automatischen Beweis: bei Verfangen im Zustand anhalten und Ticket teilen.
- Alle neuen JS- und CSS-Dateien halten Architektur, Abschnitt 7.3 ein.

## Comments
