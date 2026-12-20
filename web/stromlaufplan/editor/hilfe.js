/*
 * Hilfetexte für die Lehrkraft, die im Erstellmodus des Stromlaufplan-Editors eine Aufgabe baut: was die Seiten Vorgabe,
 * Musterlösung und Ausprobieren sind und wie man setzt, verdrahtet, beschriftet und simuliert. Je Thema: titel und kurz
 * (zwei, drei Sätze), dazu optional schritte (kurze Sätze in der Reihenfolge, in der man vorgeht). Eigene Formulierungen.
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
      kurz: 'Bauteile stehen in der Leiste. Zieh ein Bauteil auf die Fläche, oder klicke es an und dann in die Fläche. Ein Bauteil verschiebst du am Körper, R dreht es, Entf löscht es, Strg+Z nimmt den letzten Schritt zurück.',
    },
    leitungen: {
      titel: 'Leitungen ziehen',
      kurz: 'Zieh von einem Anschluss eines Bauteils oder von einer Schiene zum nächsten Anschluss. Die Leitung nimmt den Weg selbst. Eine Leitung kannst du auch an einer anderen Leitung enden lassen, dann entsteht ein Verbindungspunkt. Eine gewählte Leitung lässt sich an ihren inneren Abschnitten seitwärts ziehen.',
    },
    beschriften: {
      titel: 'Beschriften',
      kurz: 'Ein Doppelklick auf ein Bauteil öffnet ein kleines Feld mit Kennzeichen, freiem Text und den Anschlussbezeichnungen. Jede Beschriftung ist ein eigener Text und lässt sich an eine bessere Stelle ziehen. Die Kennzeichen müssen zu den Betriebsmitteln der Aufgabe passen, denn die Anforderungen sprechen die Bauteile mit ihren Kennzeichen an.',
    },
    simulation: {
      titel: 'Simulation',
      kurz: 'Mit „Simulation starten“ läuft der Plan der gezeigten Seite. Einen Taster hältst du mit gedrückter Maustaste, Schalter klickst du um, Schutzorgane löst du mit einem Klick aus oder setzt sie zurück. Leitungen mit Spannung sind gefärbt. Bearbeiten ist währenddessen gesperrt; „Simulation beenden“ bringt es zurück.',
    },
    fertig: {
      titel: 'Fertig – an die KI geben',
      kurz: 'Das legt Vorgabe und Musterlösung für die KI bereit. Sie holt sie erst ab, wenn du ihr im Chat schreibst, dass du fertig bist; danach kannst du dieses Fenster schließen. „Abbrechen“ beendet den Editor, ohne dass die KI etwas bekommt. Die Anforderungen für die Bewertung schreibt die KI mit dir, nicht du allein.',
    },
  };
  if (typeof module === 'object' && module.exports) module.exports = hilfe;
  else wurzel.PLAN_HILFE = hilfe;
})(typeof self !== 'undefined' ? self : this);
