/*
 * Bausteine der Werkzeugleiste, der Bänder und der Statuszeile (global EditorTeile.leiste). Welche Knöpfe in welcher
 * Reihenfolge stehen, welche Bänder es gibt und was in der Statuszeile steht, entscheidet der Editor; hier stehen die
 * Knöpfe, die jeder Editor hat (Rückgängig, Zoom, Vollbild), samt dem Verhalten von Zoom und Vollbild, und die Hüllen.
 * Die Stile stehen in gemeinsam/editor/teile.css.
 * Wird nach dom.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h } = EditorTeile.dom;

  // Bearbeiten und Ansicht: Beschriftung und Symbol; in einem schmalen Rahmen zeigt das CSS nur das Symbol (der Tooltip bleibt).
  const symbolKnopf = (klasse, titel, text, symbol) => h('button', { type: 'button', class: 'le-knopf le-symbolknopf ' + klasse, title: titel, 'aria-label': text },
    h('span', { class: 'le-knopf-text', text }), h('span', { class: 'le-knopf-symbol', 'aria-hidden': 'true', text: symbol }));

  /** Die Knöpfe der Gruppe „Bearbeiten“. */
  const bearbeitenKnoepfe = () => ({
    rueckgaengig: symbolKnopf('le-nur-bearbeiten', 'Rückgängig (Strg+Z)', 'Rückgängig', '↶'),
    wiederholen: symbolKnopf('le-nur-bearbeiten', 'Wiederholen (Strg+Y)', 'Wiederholen', '↷'),
    loeschen: symbolKnopf('le-nur-bearbeiten', 'Auswahl löschen (Entf)', 'Löschen', '✕'),
  });

  /** Die Knöpfe der Gruppe „Ansicht“; „Vollbild“ nur mit `mitVollbild`, sonst null. */
  const ansichtKnoepfe = (mitVollbild) => ({
    kleiner: h('button', { type: 'button', class: 'le-knopf le-knopf-zoom', title: 'Verkleinern (Strg+Mausrad)', 'aria-label': 'Verkleinern', text: '−' }),
    stufe: h('button', { type: 'button', class: 'le-knopf le-knopf-stufe', title: 'Auf 100 % zurücksetzen', text: '100 %' }),
    groesser: h('button', { type: 'button', class: 'le-knopf le-knopf-zoom', title: 'Vergrößern (Strg+Mausrad)', 'aria-label': 'Vergrößern', text: '+' }),
    einpassen: symbolKnopf('', 'Alles sichtbar machen', 'Einpassen', '⤢'),
    vollbild: mitVollbild ? symbolKnopf('le-knopf-vollbild', 'Editor im Vollbild zeigen (Esc beendet es)', 'Vollbild', '⛶') : null,
  });

  /** Die Zoomknöpfe der Gruppe „Ansicht“ und das Strg+Mausrad an der Fläche, für die Ansicht einer Instanz. */
  function verdrahteZoom({ knoepfe, ansicht, flaeche }) {
    flaeche.addEventListener('wheel', (e) => ansicht.rad(e), { passive: false });
    knoepfe.groesser.addEventListener('click', () => ansicht.setzeZoom(ansicht.zoom * 1.25));
    knoepfe.kleiner.addEventListener('click', () => ansicht.setzeZoom(ansicht.zoom / 1.25));
    knoepfe.stufe.addEventListener('click', () => ansicht.setzeZoom(1));
    knoepfe.einpassen.addEventListener('click', () => ansicht.einpassen(false));
  }

  /** Die Stufe auf ihrem Knopf und ausgegraute Knöpfe an den Grenzen; der Editor ruft es beim Neuzeichnen seiner Anzeige. */
  function zeigeZoom({ knoepfe, ansicht }) {
    const { Ansicht } = EditorTeile;
    knoepfe.kleiner.disabled = ansicht.zoom <= Ansicht.ZOOM_MIN + 1e-6;
    knoepfe.groesser.disabled = ansicht.zoom >= Ansicht.ZOOM_MAX - 1e-6;
    knoepfe.stufe.textContent = Math.round(ansicht.zoom * 100) + ' %';
  }

  /**
   * Der Knopf „Vollbild“: zeigt das Element im Vollbild oder beendet es; ohne Knopf geschieht nichts. Esc beendet es im
   * Browser selbst, fullscreenchange hält die Beschriftung richtig.
   *   melde(text, fehler)   die Meldung des Editors, wenn der Browser ablehnt
   *   aufraeumer            bekommt das Abmelden des Hörers am Dokument
   *   entferntesAbmelden    true: Der Hörer meldet sich auch selbst ab, sobald element nicht mehr im Dokument steht
   */
  function verdrahteVollbild({ knopf, element, melde, aufraeumer, entferntesAbmelden }) {
    if (!knopf) return;
    const textSpan = knopf.querySelector('.le-knopf-text');
    const symbolSpan = knopf.querySelector('.le-knopf-symbol');
    const zeigeZustand = () => {
      if (entferntesAbmelden && !element.isConnected) { document.removeEventListener('fullscreenchange', zeigeZustand); return; }
      const an = document.fullscreenElement === element;
      knopf.setAttribute('aria-pressed', an ? 'true' : 'false');
      knopf.title = an ? 'Vollbild beenden (Esc)' : 'Editor im Vollbild zeigen (Esc beendet es)';
      knopf.setAttribute('aria-label', an ? 'Vollbild beenden' : 'Vollbild');
      textSpan.textContent = an ? 'Vollbild beenden' : 'Vollbild';
      symbolSpan.textContent = an ? '⤡' : '⛶';
    };
    const fehler = (f) => melde('Vollbild ist hier nicht möglich' + (f && f.message ? ': ' + f.message : '.'), true);
    knopf.setAttribute('aria-pressed', 'false');
    knopf.addEventListener('click', () => {
      try {
        const antwort = document.fullscreenElement === element ? document.exitFullscreen() : element.requestFullscreen();
        if (antwort && typeof antwort.catch === 'function') antwort.catch(fehler);
      } catch (f) { fehler(f); }
    });
    document.addEventListener('fullscreenchange', zeigeZustand);
    aufraeumer.push(() => document.removeEventListener('fullscreenchange', zeigeZustand));
  }

  const gruppe = (name, ...kinder) => h('span', { class: 'le-leistengruppe', role: 'group', 'aria-label': name }, ...kinder);
  const werkzeugleiste = (...kinder) => h('div', { class: 'le-werkzeugleiste', role: 'toolbar', 'aria-label': 'Werkzeuge' }, ...kinder);

  /** Ein Band unter der Werkzeugleiste; `zusatz` ist die weitere Klasse des Bandes, `attribute` kommen dazu. */
  const seitenband = (zusatz, attribute, ...kinder) => h('div', Object.assign({ class: zusatz ? 'le-seitenband ' + zusatz : 'le-seitenband' }, attribute), ...kinder);

  const statusleiste = (statusZeile, debugKnopf) => h('div', { class: 'le-statusleiste' }, statusZeile, debugKnopf);

  /**
   * Die Meldung in der Statuszeile: Sie bleibt bis zur nächsten Eingabe stehen und wird als Hinweis oder Fehler
   * gefärbt. `aktualisiere()` zeichnet die Anzeige des Editors neu; den Text ohne Meldung bestimmt der Editor.
   */
  class Statuszeile {
    constructor(element, aktualisiere) {
      this.element = element;
      this.aktualisiere = aktualisiere;
      this.meldung = '';
      this.fehler = false;     // die Meldung ist eine Fehlermeldung (rot)
    }

    /** Zeigt eine Meldung in der Statuszeile (bis zur nächsten Eingabe). */
    zeige(text, fehler) {
      this.meldung = text;
      this.fehler = !!fehler;
      this.aktualisiere();
    }

    /** Färbt die Zeile: rot bei Fehlern (oder wenn `schwingt`), bräunlich bei einer Meldung ohne Fehler. */
    klassen(schwingt) {
      this.element.classList.toggle('le-status-fehler', schwingt || (!!this.meldung && this.fehler));
      this.element.classList.toggle('le-status-hinweis', !!this.meldung && !schwingt && !this.fehler);
    }
  }

  EditorTeile.leiste = { symbolKnopf, bearbeitenKnoepfe, ansichtKnoepfe, verdrahteZoom, zeigeZoom, verdrahteVollbild, gruppe, werkzeugleiste, seitenband, statusleiste, Statuszeile };
})(typeof window !== 'undefined' ? window : globalThis);
