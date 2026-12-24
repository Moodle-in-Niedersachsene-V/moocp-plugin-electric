# 0005 Einsatzorte und Speichern

Status: gilt.

## Entscheidung

Erste Version: Frage in einem Test (STACK), Textseite, Textfeld, Beschreibung der Aktivität Aufgabe. Elemente folgen den Regeln von moocp für interaktive Elemente (moocp E22: eigene HTML-Datei, Rahmen `sandbox="allow-scripts"`). Schaltet die Lehrkraft Herunterladen (`export`) oder Vollbild (`vollbild`) frei, trägt der Rahmen mehr Rechte: `allow-downloads` bzw. `allowfullscreen`. moocp schreibt ihn nur über die Codeausnahme (moocp E43): Die KI nennt die Rechte im Plan und gibt dem schreibenden Werkzeug den Parameter `code_ausnahme` mit einer Begründung; die Lehrkraft entscheidet in der roten Codewarnung, je Schreibvorgang, und jede spätere Änderung der Elementdatei fragt wieder. Nie `allow-same-origin`. Die Schalter sind einzeln und ohne Vorgabewert: Die KI schaltet sie nie von sich aus ein, sie berät und fragt.

Im Test (STACK-Frage) gibt es kein Vollbild: STACK legt den Rahmen selbst an (`sandbox="allow-scripts allow-downloads"`, ohne `allow` und `allowfullscreen`), der Browser lehnt die Anfrage ab, und das Plugin kann den Rahmen nicht ändern. Der Schalter `vollbild` wirkt dort nicht, die Antwort von `elektro_logik_frage` sagt es. Herunterladen geht in der STACK-Frage mit `export`.

Gespeichert wird im Test, wo STACK den Stand im Versuch hält, und in einer Aktivität Aufgabe als Abgabe; auf Textseite und Textfeld nicht. Für dauerhaftes Üben empfiehlt der Skill einen Test mit unbegrenzten Versuchen, „Jeder Versuch baut auf dem letzten auf“ und, wenn er zählen soll, „Bester Versuch“.

In einer Aufgabe geben Lernende ihren Stand aus dem Editor über den Abgabebaustein von moocp ab ([ADR 0026](0026-abgabe-ueber-den-abgabebaustein.md)). Der Rahmen selbst kommt nie an die Moodle-Sitzung (nie `allow-same-origin`; das fordert das Plugin auch mit Codeausnahme nie an). Will die Lehrkraft das Skript des Bausteins nicht, bleibt der Weg von Hand: Lernende kopieren ihren Stand (`zwischenablage`) oder speichern ihn als Datei (`export`) und geben ihn als Online-Text oder Datei ab.

## Verworfen

Abgabe in der Aktivität Aufgabe mit `allow-same-origin` oder einem Moodle-Plugin (beides schließt moocp aus, E22 und E23). Ein eingebauter, geführter Ablauf „kopieren und als Online-Text abgeben“ (lohnt nicht; als Weg von Hand reicht die Zwischenablage). Wiki, Forum und Abschnitte in der ersten Version. Eine „große Ansicht“ als Ersatz für Vollbild im Test über die Nachricht `resize-frame` von STACK (bleibt in der Spalte der Frage, ist kein Vollbild und hinge an einer internen Schnittstelle von STACK).
