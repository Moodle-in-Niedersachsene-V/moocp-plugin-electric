# 0005 Einsatzorte und Speichern

Status: gilt.

## Entscheidung

Erste Version: Frage in einem Test (STACK), Textseite, Textfeld, Beschreibung der Aktivität Aufgabe. Elemente folgen den Regeln von moocp für interaktive Elemente (moocp E22: eigene HTML-Datei, Rahmen `sandbox="allow-scripts"`). Schaltet die Lehrkraft Herunterladen (`export`) oder Vollbild (`vollbild`) frei, trägt der Rahmen mehr Rechte: `allow-downloads` bzw. `allowfullscreen`. moocp schreibt ihn nur über die Codeausnahme (moocp E43): Die KI nennt die Rechte im Plan und gibt dem schreibenden Werkzeug den Parameter `code_ausnahme` mit einer Begründung; die Lehrkraft entscheidet in der roten Codewarnung, je Schreibvorgang, und jede spätere Änderung der Elementdatei fragt wieder. Nie `allow-same-origin`. Die Schalter sind einzeln und ohne Vorgabewert: Die KI schaltet sie nie von sich aus ein, sie berät und fragt.

Im Test (STACK-Frage) gibt es kein Vollbild: STACK legt den Rahmen selbst an (`sandbox="allow-scripts allow-downloads"`, ohne `allow` und `allowfullscreen`), der Browser lehnt die Anfrage ab, und das Plugin kann den Rahmen nicht ändern. Der Schalter `vollbild` wirkt dort nicht, die Antwort von `elektro_logik_frage` sagt es. Herunterladen geht in der STACK-Frage mit `export`.

Gespeichert wird nur im Test: STACK hält den Stand im Versuch. Für dauerhaftes Üben empfiehlt der Skill einen Test mit unbegrenzten Versuchen, „Jeder Versuch baut auf dem letzten auf“ und, wenn er zählen soll, „Bester Versuch“.

In einer Aufgabe gibt das Plugin den Stand nicht selbst ab: Der abgeschottete Rahmen kommt nicht an die Moodle-Sitzung, und der Rahmen kommt nie an die Moodle-Sitzung (nie `allow-same-origin`; das fordert das Plugin auch mit Codeausnahme nie an). Die Lehrkraft kann Export und Zwischenablage freigeben; die Lernenden speichern ihren Stand mit `export` als Datei auf ihrem Rechner (der Rahmen trägt dann `allow-downloads`) oder kopieren ihn und geben ihn von Hand als Datei oder Online-Text ab. Ein eigener Weg dafür wird nicht gebaut. Der Skill erklärt das bei der Beratung.

## Verworfen

Abgabe in der Aktivität Aufgabe per Skript (nur mit `allow-same-origin` oder einem Moodle-Plugin möglich; beides schließt moocp aus, E22 und E23). Ein eingebauter Ablauf „kopieren und als Online-Text abgeben“ (lohnt nicht; Zwischenablage und Export reichen der Lehrkraft). Wiki, Forum und Abschnitte in der ersten Version. Eine „große Ansicht“ als Ersatz für Vollbild im Test über die Nachricht `resize-frame` von STACK (bleibt in der Spalte der Frage, ist kein Vollbild und hinge an einer internen Schnittstelle von STACK).
