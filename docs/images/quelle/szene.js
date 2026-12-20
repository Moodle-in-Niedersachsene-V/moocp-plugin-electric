// Bringt den Editor für ein Bildschirmfoto in den Zustand der Szene aus dem Parameter `szene`
// der Adresse (siehe bilder.ps1). Die Aufgabe und die Lösungen kommen aus daten.js.
(function () {
  'use strict';
  const szene = new URLSearchParams(location.search).get('szene');
  const behaelter = document.getElementById('editor');
  const D = window.BILD_DATEN;

  function loesen(loesung, nachher) {
    const editor = LogoEditor.starte(behaelter, D.aufgabe, { fuellen: true });
    editor.lade(D.loesungen[loesung]);
    editor.einpassen();
    nachher(editor);
  }

  if (szene === 'pruefen') {
    // Eine Lösung ohne Not-Aus am Ausgang: „Lösung prüfen“ zeigt die verletzte Anforderung mit Gegenbeispiel.
    loesen('gefaehrlich_notaus_fehlt', (editor) => { editor.pruefe(); });
  } else if (szene === 'simulation') {
    // Mühle und Band laufen: S1 und S2 sind gedrückt (Eingänge 0 und 1; die Öffner S3 und S0 liegen auf 1).
    loesen('richtig_selbsthaltung', (editor) => {
      editor.modus('simulation');
      [0, 1].forEach((i) => {
        const ziel = behaelter.querySelector('[data-eingang="' + i + '"]');
        ziel.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, pointerId: 10 + i }));
      });
    });
  } else if (szene === 'erstellen') {
    LogoEditor.starte(behaelter, D.aufgabe, { modus: 'erstellen', fuellen: true, warnungBeimVerlassen: true, beiFertig: async () => {}, beiAbbruch: async () => {} });
  } else if (szene === 'ausprobieren') {
    // Erstellmodus, Seite „Ausprobieren“: eine Lösung mit Einzelfehler, „Lösung prüfen“ zeigt den Kasten „Nur ein
    // Fehler“ und darunter die Erklärung für die Lehrkraft.
    const editor = LogoEditor.starte(behaelter, D.aufgabe, { modus: 'erstellen', fuellen: true, warnungBeimVerlassen: true, beiFertig: async () => {}, beiAbbruch: async () => {} });
    editor.lade(D.loesungen.fehler_negation_fehlt, 'probe');
    editor.einpassen();
    editor.pruefe();
  } else if (szene === 'gesperrt') {
    // Lösungsmodus mit gesperrter Ausgangsstellung: Sie ist die Lösung aus dem Parameter `vorgabe` (Vorgabe: eine
    // Lösung mit Fehler); alle Teile davon lassen sich nur anschließen.
    const name = new URLSearchParams(location.search).get('vorgabe') || 'fehler_negation_fehlt';
    const aufgabe = Object.assign({}, D.aufgabe, { vorgabe_gesperrt: true, ausgangsstellung: D.loesungen[name] });
    const editor = LogoEditor.starte(behaelter, aufgabe, { fuellen: true });
    editor.einpassen();
    window.editor = editor;
  } else {
    behaelter.textContent = 'Unbekannte Szene: ' + szene;
  }
})();
