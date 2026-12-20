# 20 Editor-Gerüst (PlanEditor) mit Entwicklerszene

Status: ready-for-agent
Meilenstein: 2
Blocked by: 16, 17, 18, 19

## Ziel
Der Stromlaufplan-Editor läuft in einer lokalen Entwicklerszene: Bauteile setzen, verschieben, drehen, löschen, verdrahten, auswählen, zoomen, rückgängig machen.

## Umfang
- Architektur, Abschnitt 7.2 (`editor.js`, öffentliches Objekt, Optionen) und Abschnitt 7.4.
- `web/stromlaufplan/editor/editor.js`: `PlanEditor.starte(container, aufgabe, optionen)`; Palette nach `gruppe`; Ebenen (Leitungen, Bauteile, Beschriftungen, Vorschau, Strompfadleiste über dem Plan); `Ansicht`, `Auswahl`, `Menue`, `Dialog`, Leiste, Datei- und Zwischenablageteile aus den gemeinsamen Dateien; öffentliches Objekt wie beim Logikeditor (`schaltung`, `antwort`, `stand`, `ladeStand`, `nurLesen`, `sperre`, `lade`, `modus`, `seite`, `zoom`, `einpassen`, `pruefe`, `entwurf`, `veraendert`, `zieht`, `uebernimmEntwurf`, `meldung`, `beende`); Option `fuellen`; keine Viewport-Einheiten.
- Die Seiten „Vorgabe“, „Musterlösung“, „Ausprobieren“ mit einer Planklasse `Entwurf` (Architektur, Abschnitt 7.2, „Pages“) im Gerüst anlegen; Inhalte folgen in den Tickets 21 bis 33.
- Instanzregeln aus Architektur, Abschnitt 7.0 einhalten (keine Kennungen ohne Instanznummer, Hörer nur über `aufraeumer`).
- `docs/images/quelle/stromlaufplan-szene.html`: Entwicklerszene mit Beispielaufgabe, per Skript-Tags, nicht ausgeliefert (Spezifikation, Entscheidung 26).

## Abnahme
- In der Entwicklerszene gehen: setzen, verschieben, drehen, löschen, verdrahten (Anschluss zu Anschluss, zu Schiene, auf Leitung, Verbindungspunkt wird gezeichnet), auswählen, zoomen, Rückgängig/Wiederholen, Tastatur und Menüs.
- Zwei Editoren (ein Plan, ein Logik) laufen auf einer Seite unabhängig.
- Browser-Checkliste für den Planeditor angelegt (Ergänzung der Datei aus Ticket 10) und durchgespielt; nicht geprüfte Punkte werden gemeldet.
- `einbettung_test.dart` deckt `editor.js` ab; Logik-Suite grün; `dart analyze` sauber; `dart format` angewendet.

## Hinweise
- Keine eingezeichneten Verbindungskreuze und keine gestrichelten Wirklinien zwischen getrennten Symbolen (Zusammengehörigkeit ergibt sich aus dem Kennzeichen).
- Alle neuen JS-Dateien halten Architektur, Abschnitt 7.3 ein.
- Kein automatischer Beweis für den Editor selbst: Checkliste ist die Abnahme.

## Comments

- Aus dem Bau des Planmodells (Ticket 18), im Editor zu beachten: (1) `EditorTeile.Seiten` nimmt für eine Seite ohne Anfang die Form des Logikeditors (`{ bloecke: [] }`), die das Planmodell ablehnt. (2) Den Körper eines Bauteils für Treffer und Hindernisse liefert das Modell über eine austauschbare Funktion; der Editor übergibt `PlanSymbole.begrenzung`. (3) Schneidet ein Bauteil eine Leitung auf, bleiben Enden anderer Leitungen, die auf dem entfernten Stück saßen, frei im Bauteil stehen; im Editor ansehen, ob das beim Zeichnen vorkommt und stört.
