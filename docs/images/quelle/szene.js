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
    LogoEditor.starte(behaelter, D.aufgabe, { modus: 'erstellen', fuellen: true, beiFertig: async () => {}, beiAbbruch: async () => {} });
  } else if (szene === 'bewertung') {
    // Modus „Bewertung prüfen“: die Teillösung (Mühle fehlt) mit Urteil „Sollte 1 Punkt bekommen“, zwei weitere Lösungen
    // ohne Urteil. Die Probelösungen entstehen in Stücken; die Szene wartet, bis sie da sind.
    const editor = LogoEditor.starte(behaelter, D.aufgabe, { modus: 'bewertung', fuellen: true, beiFertig: async () => {}, beiAbbruch: async () => {} });
    const warte = () => {
      if (!editor.pruefen.bereit()) { setTimeout(warte, 50); return; }
      const liste = editor.pruefen.loesungen();
      editor.pruefen.urteil(liste[1].id, { art: 'passt' });
      editor.pruefen.urteil(liste[0].id, { art: 'abweichung', soll: 1, grund: 'Das Band darf ohne Mühle nicht zählen.' });
      editor.einpassen();
      document.body.setAttribute('data-bereit', 'ja');
    };
    warte();
  } else {
    behaelter.textContent = 'Unbekannte Szene: ' + szene;
  }
})();
