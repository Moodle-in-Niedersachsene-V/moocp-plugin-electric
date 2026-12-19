# 01 STACK-Frage: Import scheitert an Testfällen mit einer Eingabe über 255 Zeichen

Status: resolved

Eine erzeugte STACK-Frage lässt sich nicht importieren, wenn einer ihrer Testfälle eine Eingabe mit mehr als 255 Zeichen trägt. Moodle meldet nur „Fehler beim Schreiben der Datenbank“, und keine Frage der Datei wird angelegt.

## Befund

- Betroffen ist die Eingabe `ans3` (`punkte;z;text`) eines Testfalls, wenn `anzeige.feedback` eingeschaltet ist und der Text lang wird. Beispiel: „Mühle mit Zuführband“, Testfall „fehler_negation_fehlt“ mit 334 Zeichen.
- Ohne diesen einen Testfall läuft der Import derselben Datei durch, und alle übrigen Testfälle bestehen. Mit ihm scheitert er, auch unter einer anderen Sachnummer.
- Vermutet, nicht an der Datenbank geprüft: Die Spalte, in der STACK die Eingaben der Testfälle ablegt, fasst 255 Zeichen.
- Antworten von Lernenden sind nicht betroffen, nur die mitgelieferten Testfälle.

## Umsetzung

Die Eingaben eines Testfalls bleiben beim Erzeugen der Frage auf höchstens 255 Zeichen (`testEingabeHoechstlaenge` in `stack_frage.dart`), gezählt so, wie der Wert in der XML steht, also mit den umschließenden Anführungszeichen, und vorsichtshalber auch in UTF-8-Bytes (offen ist, ob Moodle Zeichen oder Bytes zählt).

- `ans3`: Ist die Auswertung zu lang, behält der Testfall seine Punkte, und der Text wird gekürzt und endet mit „…“. Der Hash wird für den gekürzten Text mit demselben `kennzeichen` des JS-Kerns neu berechnet (`kuerzeAuswertung` in `kern_klebstoff.dart`, nicht in `logo-pruef.js`, das in jede Frage eingebettet wird). Moodle prüft beim Import so weiter Punkte und Hash dieses Falls.
- `ans1` (die Zahlenliste einer großen Schaltung) lässt sich nicht kürzen: Ein Testfall mit einer zu langen `ans1` fällt weg, und die Antwort von `elektro_logik_frage` nennt, wie viele Testfälle fehlen.

Die Antworten der Lernenden und die Frage selbst ändern sich nicht. Geprüft: `stack_frage_test.dart` (keine Vergleichsdatei hat eine Eingabe über 255 Zeichen; Hash des gekürzten Falls; Wegfall bei großer Schaltung) und `abnahme_test.dart` (Maxima nimmt die gekürzte Auswertung an und weist sie mit dem alten Hash ab).

## Offen

- Der volle Rückmeldetext der gekürzten Fälle wird in Moodle nicht geprüft; lokal decken ihn die Tests mit Maxima ab.
- Ungemessen: ob die Grenze von 255 Zeichen an der STACK-Version hängt (an einer zweiten Instanz messen) und ob Moodle Zeichen oder Bytes zählt.
