// Bringt den Stromlaufplan-Editor für ein Bildschirmfoto in den Zustand der Szene aus dem Parameter `szene`
// der Adresse (siehe bilder.ps1). Die Aufgabe und die Lösungen kommen aus plan-daten.js.
(function () {
  'use strict';
  const szene = new URLSearchParams(location.search).get('szene');
  const behaelter = document.getElementById('editor');
  const D = window.PLAN_BILD_DATEN;

  // Wie im Element: Lernende dürfen prüfen und in die Zwischenablage kopieren, die Musterlösung sehen sie nicht.
  function loesen(loesung) {
    const aufgabe = Object.assign({}, D.aufgabe, { anzeige: Object.assign({}, D.aufgabe.anzeige, { feedback: true, musterloesung: false }) });
    const editor = PlanEditor.starte(behaelter, aufgabe, { fuellen: true, stand: D.loesungen[loesung] });
    editor.einpassen();
    return editor;
  }

  /** Hält den Taster mit dem Kennzeichen `bmk` kurz gedrückt, wie mit der Tastatur (Enter drücken und loslassen). */
  function tippe(editor, bmk) {
    const id = editor.schaltung().bauteile.find((b) => b.bmk === bmk).id;
    const ziel = () => behaelter.querySelector('[data-id="' + id + '"]');
    ziel().dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
    setTimeout(() => ziel().dispatchEvent(new KeyboardEvent('keyup', { key: 'Enter', bubbles: true })), 300);
  }

  if (szene === 'stromlaufplan-editor') {
    // Die fertige Musterlösung der Selbsthaltung im Editor der Lernenden.
    loesen('muster');
  } else if (szene === 'stromlaufplan-simulation') {
    // S1 einmal gedrückt: Q1 hält sich selbst, der Motor läuft, P1 leuchtet.
    const editor = loesen('muster');
    editor.modus('simulation');
    tippe(editor, 'S1');
  } else if (szene === 'stromlaufplan-pruefen') {
    // Eine Lösung mit falsch beschrifteter Leuchte und falschen Anschlüssen: „Lösung prüfen“ nennt das fehlende
    // Betriebsmittel, die verletzte Anforderung und die Formverstöße.
    loesen('beschriftung-falsch').pruefe();
  } else if (szene === 'stromlaufplan-erstellen') {
    // Erstellmodus mit dem Kopf der Aufgabe, Seite „Musterlösung“ mit der Prüfung der Formregeln.
    const editor = PlanEditor.starte(behaelter, D.aufgabe, { modus: 'erstellen', fuellen: true, hilfe: window.PLAN_HILFE, beiFertig: async () => {}, beiAbbruch: async () => {} });
    editor.seite('muster');
    editor.einpassen();
  } else {
    behaelter.textContent = 'Unbekannte Szene: ' + szene;
  }
})();
