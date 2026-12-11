# 0002 Editor für Lehrkräfte im Standardbrowser über einen lokalen Webserver

Status: gilt.

## Entscheidung

Zum Erstellen und Bearbeiten startet das Plugin einen Webserver auf `127.0.0.1` (`dart:io` `HttpServer`, kein Paket) und öffnet den Erstellmodus des Editors im Standardbrowser. Die Adresse trägt einen Zufallsschlüssel; Anfragen ohne ihn lehnt der Server ab. „Fertig – an die KI geben“ sendet den Stand an den Server, und der Werkzeugaufruf, der den Editor geöffnet hat, kehrt damit zurück. Der Aufruf bleibt bis dahin offen; bricht die KI ab, endet er ohne Stand. Der Server lebt nur, solange ein Editor offen ist.

Gründe: Der Editor ist schon eine Webseite und läuft so unverändert. Die Lehrkraft öffnet keine Datei und speichert nichts in ihren Download-Ordner. Der Weg ist für jedes KI-Werkzeug gleich, das moocp unterstützt, und für jedes Betriebssystem.

## Verworfen

Den Editor per Doppelklick von der Festplatte öffnen und über den Download-Ordner austauschen (so arbeitete der Baukasten; umständlich und fehleranfällig für Lehrkräfte). Ein eigenes Fenster mit eingebettetem Browser (WebView2 nur unter Windows, braucht Flutter, bringt gegenüber dem Standardbrowser nichts). Den eingebauten Browser eines KI-Werkzeugs (gibt es nicht in jedem Werkzeug, das moocp unterstützt).
