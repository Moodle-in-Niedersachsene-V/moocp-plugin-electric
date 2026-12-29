/*
 * Hilfetexte für die Lehrkraft, die im Erstellmodus des Stromlaufplan-Editors eine Aufgabe baut: was die Seiten Vorgabe,
 * Musterlösung und Ausprobieren sind und wie man setzt, verdrahtet, beschriftet und simuliert. Je Thema: titel und kurz
 * (zwei, drei Sätze), dazu optional schritte (kurze Sätze in der Reihenfolge, in der man vorgeht) und mitLogo: true (nur
 * zeigen, wenn der gezeigte Plan eine LOGO! enthält).
 */
(function (wurzel) {
  'use strict';
  const hilfe = {
    vorgabe: {
      titel: 'Seite „Vorgabe“',
      kurz: 'Die Vorgabe ist das, womit Lernende beginnen. Sie kann leer sein oder schon etwas enthalten, zum Beispiel den Hauptstromkreis mit Schütz und Motor, an dem Lernende den Steuerstromkreis zeichnen. Eine unveränderte Vorgabe bekommt später keine Punkte.',
    },
    musterloesung: {
      titel: 'Seite „Musterlösung“',
      kurz: 'Die Musterlösung ist der vollständige, richtige Plan zur Aufgabe. Die Bewertung wird an ihr geprüft: Sie muss alle Anforderungen erfüllen und die volle Punktzahl bekommen. Baue sie so, wie du sie von Lernenden erwartest, mit Kennzeichen und Anschlussbezeichnungen. Lernende sehen sie nur, wenn die Aufgabe es erlaubt.',
    },
    ausprobieren: {
      titel: 'Seite „Ausprobieren“',
      kurz: 'Hier baust du eine beliebige Lösung, zum Beispiel einen typischen Fehler von Lernenden, und probierst sie in der Simulation aus. Was du hier baust, gehört nicht zur Aufgabe und geht nicht an die KI.',
    },
    setzen: {
      titel: 'Bauteile setzen',
      kurz: 'Bauteile stehen in der Leiste. Zieh ein Bauteil auf die Fläche, oder klicke es an und dann in die Fläche. Ein Bauteil verschiebst du am Körper, R dreht es, Entf löscht es, Strg+Z nimmt den letzten Schritt zurück. Unter „Steuergeräte“ steht die LOGO!; sobald eine im Plan ist, erklärt die Hilfe auch sie.',
    },
    leitungen: {
      titel: 'Leitungen ziehen',
      kurz: 'Zieh von einem Anschluss eines Bauteils oder von einer Schiene zum nächsten Anschluss. Die Leitung nimmt den Weg selbst. Eine Leitung kannst du auch an einer anderen Leitung enden lassen, dann entsteht ein Verbindungspunkt. Ein gerades Stück einer Leitung ziehst du seitwärts an eine bessere Stelle, oder du klickst es an und nimmst die Pfeiltasten; die Verbindungen bleiben dabei, wie sie sind. Verschiebst du danach ein Bauteil, werden die Leitungen an seinen Anschlüssen neu verlegt. Eine Abzweigung beginnst du an einer Leitung mit gedrückter Strg-Taste.',
    },
    beschriften: {
      titel: 'Beschriften',
      kurz: 'Ein Doppelklick auf ein Bauteil öffnet ein kleines Feld mit Kennzeichen, freiem Text und den Anschlussbezeichnungen. Bei der LOGO! öffnet er ihr Programm; ihr Kennzeichen änderst du mit Enter. Die Anschlussbezeichnungen tippst du in die Felder am Bild des Symbols. Jede Beschriftung ist ein eigener Text und lässt sich an eine bessere Stelle ziehen. Sollen Strompfadnummern von Hand gesetzt werden, steht an jedem Strompfad oben ein Feld dafür. Die Kennzeichen müssen zu den Betriebsmitteln der Aufgabe passen, denn die Anforderungen sprechen die Bauteile mit ihren Kennzeichen an.',
    },
    simulation: {
      titel: 'Simulation',
      kurz: 'Mit „Simulation starten“ läuft der Plan der gezeigten Seite. Einen Taster hältst du mit gedrückter Maustaste, Schalter klickst du um, Schutzorgane löst du mit einem Klick aus oder setzt sie zurück; neben einem ausgelösten steht „✕ ausgelöst“. Leitungen mit Spannung sind gefärbt. Hat ein Motor Spannung und läuft trotzdem nicht, ist er orange gestrichelt umrandet, und über der Fläche steht, warum; pulsiert der Rand, fließt dabei Strom durch ihn und er würde heiß. Bearbeiten ist währenddessen gesperrt; „Simulation beenden“ bringt es zurück.',
    },
    logo: {
      titel: 'LOGO! im Plan',
      kurz: 'Eine LOGO! verdrahtest du wie jedes Bauteil: L1 und N versorgen sie, Taster und Sensoren liegen an I1 bis I8, und je zwei Klemmen von Q1 bis Q4 sind ein Relaiskontakt für ein Schütz oder eine Leuchte. Was sie schaltet, steht in ihrem Programm.',
      mitLogo: true,
      schritte: [
        'Programm: Ein Doppelklick auf die LOGO! öffnet es. „Fertig“ übernimmt es und führt zurück zum Plan, „Abbrechen“ lässt das vorige stehen.',
        'Zuordnungsliste: Der Knopf „Zuordnungsliste“ zeigt sie unter dem Plan. „Aus der Verdrahtung füllen“ trägt ein, was angeschlossen ist. In der Vorgabe lässt du leer, was Lernende selbst eintragen sollen.',
        'Simulation: Beim Start steht unter dem Plan das Programm mit den Signalen; wer es schließt, holt es mit einem Doppelklick auf die LOGO! zurück. Eine 1 an einer Klemme ist rot, der Kontakt eines Ausgangs schließt. Ohne L1 und N bleibt die Anzeige dunkel und nennt das.',
        'Verriegelung: Zwei Schütze nur im Programm zu verriegeln, gilt als unsicher; sie gehört auch in die Verdrahtung.',
        'Zeitfunktionen: Der Haken „Zeitfunktionen“ oben gibt dem Programm Bausteine mit Zeit frei: Verzögerungen, Wochen- und Jahresschaltuhr, Komfortschalter, Impulsgeber, Zufallsgenerator und Treppenlichtschalter. Ein Doppelklick auf einen solchen Baustein öffnet seine Zeiten und Termine. Ausschalten lässt sich der Haken nur, solange keiner in einem Programm liegt.',
        'Zeit simulieren: Unter den Bausteinen steht die Restzeit, über dem Plan stehen Datum und Uhrzeit; Zeitrelais im Plan laufen auf derselben Zeit. Mit „Uhr stellen“ springst du zum Beispiel kurz vor eine Schaltzeit. Laufende Verzögerungen bleiben dabei ungestört, „Zurücksetzen“ behält die gestellte Uhr, und ohne Versorgung verliert die LOGO! ihren Zustand.',
      ],
    },
    pruefen: {
      titel: 'Lösung prüfen',
      kurz: 'Auf den Seiten Musterlösung und Ausprobieren zeigt „Lösung prüfen“ rechts, wie der Plan nach den Anforderungen der Aufgabe bewertet wird: welche Anforderungen er erfüllt, wo es fehlt und welche Punkte er bekommt. Das geht erst, wenn die KI die Anforderungen ergänzt hat. Die Musterlösung soll alle Punkte bekommen; ein Plan ohne Funktion darf nicht gut aussehen. Hat sich der Plan seit der Prüfung geändert, steht oben „Lösung geändert – neu prüfen“. Lernende haben den Knopf nur, wenn du „Lösung prüfen“ oben für sie freigibst.',
    },
    formverstoesse: {
      titel: 'Formverstöße',
      kurz: 'Auf der Musterlösung steht rechts, gegen welche Regeln der Form der Plan verstößt, etwa fehlende oder falsche Beschriftungen und Strompfadnummern. Ein Klick auf einen Verstoß zeigt die Bauteile im Plan. Die Liste folgt deinen Änderungen. Die Musterlösung darf keinen Formverstoß haben: Solange einer bleibt, weist die Prüfung der Aufgabe sie ab: Die Aufgabe lässt sich dann nicht an Lernende geben.',
    },
    kopf: {
      titel: 'Titel, Aufgabentext und Freigaben',
      kurz: 'Über der Werkzeugleiste trägst du Titel und Aufgabentext ein, die Texte der Betriebsmittel und bei Schutzorganen, welche anderen ebenso richtig sind, welche Knöpfe Lernende bekommen (Lösung prüfen, Musterlösung, Speichern und Öffnen, Zwischenablage) und wie sie beschriften: Kennzeichen automatisch, aus einer Auswahlliste oder als Freitext, Anschlüsse automatisch oder als Freitext, Strompfadnummern automatisch oder von Hand. Die Betriebsmittel selbst legt die KI mit dir fest.',
    },
    abgeben: {
      titel: 'Abgeben in einer Aktivität Aufgabe',
      kurz: 'Steht die Aufgabe in Moodle in der Beschreibung einer Aktivität Aufgabe, haben Lernende rechts oben den Knopf „Abgeben“; hier siehst du ihn nicht. Er übergibt ihre Lösung an Moodle, und die Seite rollt zum Speichern-Knopf von Moodle, den sie dann drücken. Öffnen sie die Aufgabe wieder, ist der gespeicherte Stand da. Verlassen sie die Seite mit Änderungen, die nicht abgegeben sind, fragt der Browser vorher nach. Bei einer Gruppenabgabe gilt der zuletzt gespeicherte Stand. Ob sie mehrmals abgeben dürfen, richtet die KI danach ein, wozu die Aufgabe dient.',
    },
    zwischenablage: {
      titel: 'Kopieren und Einfügen',
      kurz: 'Im Menü „Datei“ kopiert „In Zwischenablage kopieren“ den Plan der gezeigten Seite als Text, „Aus Zwischenablage laden“ ersetzt die gezeigte Seite durch einen kopierten Plan, auch durch den, den Lernende kopiert haben. Titel, Texte, Betriebsmittel und Anforderungen der Aufgabe bleiben, Strg+Z nimmt das Laden zurück.',
    },
    fertig: {
      titel: 'Fertig – an die KI geben',
      kurz: 'Das legt Vorgabe und Musterlösung für die KI bereit. Sie holt sie erst ab, wenn du ihr im Chat schreibst, dass du fertig bist; danach kannst du dieses Fenster schließen. „Abbrechen“ beendet den Editor, ohne dass die KI etwas bekommt. Die Anforderungen für die Bewertung schreibt die KI mit dir, nicht du allein.',
    },
  };
  if (typeof module === 'object' && module.exports) module.exports = hilfe;
  else wurzel.PLAN_HILFE = hilfe;
})(typeof self !== 'undefined' ? self : this);
