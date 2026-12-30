# 0026 Abgabe aus dem Editor über den Abgabebaustein von moocp

Status: gilt. Durchgespielt mit dem Stromlaufplan-Editor an Moodle 5.1 mit dem Theme Boost; mit dem Logikeditor ist das Abgeben erprobt, der Rest des Ablaufs noch nicht; moocp führt den Abgabebaustein als Erprobung (moocp E52).

In einer Aktivität Aufgabe sollen Lernende den Stand des Editors direkt abgeben und beim nächsten Öffnen dort weiterarbeiten. Der abgeschottete Rahmen kommt nicht an die Moodle-Sitzung ([ADR 0005](0005-einsatzorte.md)), und das bleibt so. moocp liefert die Gegenseite: den **Abgabebaustein**, ein festes Skript in der Beschreibung der Aufgabe, das den Stand ins Abgabefeld einträgt und den gespeicherten zurückgibt. Mit ihm spricht ein Element nur über Nachrichten; welche das sind, beschreibt moocp (`docs/plugins/abgabe-aus-elementen.md` dort).

## Entscheidung

**Beide Editoren sprechen mit dem Baustein, und nur im Element für die Aufgabe.** Alles dazu steht in einer Datei, `web/gemeinsam/editor/abgabe.js`. Sie hängt sich von außen an die Editoren, über deren Optionen und Schnittstelle. STACK-Fragen und Elemente an anderen Stellen enthalten sie nicht.

**Ob ein Element abgibt, ist eine Angabe beim Erzeugen** (`mit_abgabe`), kein Feld der Aufgabe. Dieselbe Aufgabe kann an einem anderen Ort ohne Abgabe stehen. Fehlt die Angabe beim erneuten Erzeugen, bleibt es, wie es das bisherige Element hatte.

**Nicht zusammen mit `export` und `vollbild`.** Der Baustein nimmt nur einen Rahmen mit genau `sandbox="allow-scripts"` an. Der Erzeuger lehnt die Verbindung ab, statt ein Element zu schreiben, in dem das Abgeben still ausbleibt. Statt des Vollbilds bietet der Baustein selbst eine Großansicht an (ein Knopf der Moodle-Seite über dem Rahmen, ohne weitere Rechte), die beim Abgeben endet; der Editor tut dafür nichts und hat keinen eigenen Knopf.

**Der Knopf erscheint erst, wenn der Baustein sagt, dass die Person abgeben kann.** Ohne Antwort sieht der Editor aus wie an jeder anderen Stelle.

**Der gespeicherte Stand kommt nur in einen unberührten Editor.** Berührt ist er nach jeder Änderung, Eingabe oder begonnenen Bewegung, auch wenn sie zurückgenommen ist; Ansehen, Zoomen und Simulieren zählen nicht. Kommt der Stand zu spät, sagt der Editor es und lässt die Arbeit stehen. Geladen wird mit derselben Prüfung wie bei einer Datei: Das Abgabefeld können Lernende ändern.

**Offene Änderungen meldet der Editor dem Baustein** (`changes`, dritte Nachricht, der Kanal bleibt Version 1), damit der Browser vor dem Verlassen der Seite nachfragt. Selbst kann das Element das nicht: Ein Rahmen mit nur `sandbox="allow-scripts"` löst die Rückfrage des Browsers nicht aus, das kann nur die Seite, also der Baustein. Gemeldet wird nur beim Wechsel und nur, solange die Person abgeben kann: `open: true`, sobald der Stand vom zuletzt geladenen oder abgegebenen abweicht (ohne einen solchen vom Anfangsstand), `open: false`, sobald er ihm wieder gleicht. Nach „Abgeben“ sendet der Editor kein `open: false`: Der Baustein nimmt die Rückfrage selbst zurück, wenn er den Stand annimmt, und behält sie, wenn er ihn abweist.

**Der Stand ist das Format, das der Editor auch in Datei und Zwischenablage schreibt.** Deshalb liest „Aus Zwischenablage laden“ im Element für die Aufgabe und im Erstellmodus auch den Text einer Abgabe (`MOOCP-STAND:1:…`); so öffnet die Lehrkraft einen abgegebenen Stand.

**Was eine Aufgabe erreichen soll, klärt der Skill pädagogisch** (üben oder bewerten) und leitet die Einstellungen daraus ab. Verbindlich gemacht wird eine Abgabe von Moodle („Aufgabe abgeben“), nie vom Editor.

## Verworfen

- **`allow-same-origin` oder ein Moodle-Plugin:** gäbe der ganzen Elementdatei die Sitzung beziehungsweise braucht den Server; moocp schließt beides aus (E22, E23).
- **Ein eigenes Skript dieses Plugins in der Beschreibung:** Es liefe in der Sitzung aller, die die Seite öffnen. Nur moocp darf ein solches Skript liefern und prüfen.
- **Der Kanal in jedem Element:** brächte Nachrichten an die Seite dorthin, wo sie niemand beantwortet, und änderte jedes vorhandene Element.
- **Ein Knopf im Menü „Datei“:** Abgeben ist der letzte Schritt der Aufgabe, kein Umgang mit Dateien; er soll ohne Suchen zu finden sein.
- **Nach jeder Änderung von selbst übergeben:** Der Baustein nimmt einen Stand nur nach einem Klick an, und Lernende sollen entscheiden, was sie abgeben.
- **Beim Laden fragen, welcher Stand gelten soll:** ein Dialog für einen seltenen Fall; neu laden genügt.
- **Die Elemente anderer Stellen und die STACK-Frage lesen den Text einer Abgabe:** Dort gibt es keine Abgabe dieser Form, und jede Frage würde neu.

## Grenzen

- Der Editor erfährt nicht, ob der Baustein einen Stand angenommen hat und auf welcher Seite er steht. Seine Sätze passen deshalb auf beide Seiten; was mit dem Feld geschah, sagt der Baustein selbst.
- Ein Stand hat höchstens 64 KiB. Größere gibt der Editor nicht ab und nennt den Weg über die Zwischenablage.
- In der Moodle-App läuft der Baustein nicht.
- Ein Stand der Logikaufgabe gehört zu Titel, Ein- und Ausgängen; ändert die Lehrkraft sie nach der ersten Abgabe, lädt er nicht mehr. Bei beiden Aufgabenarten gilt das für eine geänderte gesperrte Vorgabe.
- Nach einem Austausch der Engine öffnet das Element ältere Abgaben nur, soweit die neue Engine ihr Format noch liest; das Plugin prüft es vorher und warnt ([ADR 0031](0031-engine-nummer-und-austausch.md)).
- Musterlösung und Anforderungen stehen lesbar in der Datei ([ADR 0004](0004-alles-am-einsatzort.md)); für Klassenarbeiten bleibt der Test.
