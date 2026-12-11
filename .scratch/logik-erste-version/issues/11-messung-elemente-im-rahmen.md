# 11 Messung: Editor als Element im abgeschotteten Rahmen

Status: resolved

Den Editor als Element (moocp E22, `sandbox="allow-scripts"`) auf einer Textseite im Testkurs einsetzen und messen: Läuft er mit der Content-Security-Policy von moocp? Reicht eine feste Höhe? Funktionieren Herunterladen, Datei laden, Clipboard-API, `execCommand('copy')` in Chrome, Firefox, Edge? Läuft das Element im Textfeld und in der Beschreibung einer Aufgabe gleich? Nimmt moocp eine Datei dieser Größe (~250 KB) an?

Ergebnis als Kommentar; Folgen für Ticket 10 und 12.

## Comments

Aufbau (2026-12-11, bbs-bass, Kurs 43, verborgener Abschnitt „Probe: Logikeditor als Element“ id 5558): dieselbe Probedatei (Editor mit „Mühle mit Zuführband“, Feedback und Export an, darunter eine Messleiste für Herunterladen, Datei laden, Clipboard-API schreiben/lesen, `execCommand('copy')`, Einfügen mit Strg+V, CSP-Verstöße und Fehler) als Element im Rahmen `sandbox="allow-scripts"`, Höhe 900 px, auf Textseite (cmid 18161), im Textfeld (cmid 18162) und in der Beschreibung einer Aufgabe (cmid 18163). moocp nimmt die Datei (266 KB, mit Kopf 272 KB) ohne Einwand an. Kopf von moocp: CSP `default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline' <moodle>; font-src data: <moodle>; img-src data: <moodle>; form-action 'none'; base-uri 'none'`, ein Wächter (hält die Datei außerhalb des Rahmens an), Fehlermeldung per `postMessage` an die Seite, Theme-Stylesheet. Bildschirmfoto nicht möglich (Edge auf diesem Rechner nicht steuerbar). Browserergebnisse: folgen.

Erste Rückmeldung des Entwicklers (Textseite, 2026-12-11): Herunterladen kommt im Rahmen nicht an (erwartet: `sandbox` ohne `allow-downloads`). Datei laden über die Dateiauswahl funktioniert. Zur Bedienung: „Als Text …“ ist uneinheitlich (ein Knopf für Speichern und Laden); Folge in Ticket 10. Offen: Clipboard-API schreiben/lesen, `execCommand('copy')`, Strg+V, je Browser; Textfeld und Aufgabe.

Firefox (Textseite, Fenster 1062 × 900): Skript und Editor laufen, keine CSP-Verstöße gemeldet; `navigator.clipboard.writeText` und `readText` gelingen (45 Zeichen gelesen); `execCommand('copy')` meldet Erfolg. Offen: Chrome, Edge (Rahmen ohne `allow="clipboard-read; clipboard-write"`), Textfeld und Aufgabe.

Chrome (Textseite, Fenster 1216 × 900): Skript und Editor laufen; `writeText` und `readText` schlagen fehl mit `NotAllowedError` (Clipboard API durch die Permissions Policy des Rahmens gesperrt, crbug 414348233). Folge für Ticket 10: Die Rückfallwege (`execCommand('copy')`, Fenster zum Kopieren mit Strg+C bzw. Einfügen mit Strg+V) sind in Chrome der Normalfall. Offen: `execCommand('copy')` und Strg+V in Chrome, Edge, Textfeld und Aufgabe.

Edge (Textseite, Fenster 1322 × 900): wie Chrome; Skript und Editor laufen, `writeText` und `readText` mit `NotAllowedError` gesperrt. Offen: `execCommand('copy')` und Strg+V in Chrome und Edge, Textfeld und Aufgabe.

Chrome und Edge: `execCommand('copy')` meldet Erfolg. Offen: ob der Text beim Einfügen tatsächlich ankommt, Strg+V im Feld, Textfeld und Aufgabe.

Chrome und Edge, auch bei 785 px Breite: Einfügen mit Strg+V in ein Feld im Rahmen gelingt (42 Zeichen). Damit tragen in allen drei Browsern `execCommand('copy')` zum Kopieren und ein Feld mit Strg+V zum Laden. Offen: Textfeld und Aufgabe.

Textfeld (cmid 18162) und Beschreibung der Aufgabe (cmid 18163): Editor startet und läuft wie auf der Textseite.

Ergebnis: Der Editor läuft als Element mit der CSP von moocp in Firefox, Chrome und Edge, auf Textseite, im Textfeld und in der Aufgabe; 900 px Höhe reichen; moocp nimmt ~280 KB an. Herunterladen geht im Rahmen in keinem Browser (`sandbox` ohne `allow-downloads`), Datei öffnen geht. Clipboard-API nur in Firefox; `execCommand('copy')` und Einfügen mit Strg+V in ein Feld gehen überall. Der Rahmen hat die Breite der Moodle-Seite; ausbrechen kann das Element nicht.

Folgen: Ticket 10 – „Speichern“ fehlt, wo es nicht gehen kann; Kopieren über `writeText`, sonst `execCommand`; Laden immer über ein Feld mit Strg+V; die Leiste bricht zwischen Gruppen um statt zu scrollen. Ticket 12 – das Element setzt `dateiErzeugen: null` und schaltet `zwischenablage` statt `export` als Weg zum Sichern; feste Höhe 900 px. Vollbild oder Download bräuchten eine Freigabe im Rahmen von moocp (Entscheidung dort).
