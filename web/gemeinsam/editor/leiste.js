/*
 * Bausteine der Werkzeugleiste, der Bänder und der Statuszeile (global EditorTeile.leiste). Welche Knöpfe in welcher
 * Reihenfolge stehen, welche Bänder es gibt und was in der Statuszeile steht, entscheidet der Editor; hier stehen die
 * Knöpfe, die jeder Editor hat (Rückgängig, Zoom), und die Hüllen. Die Stile stehen in gemeinsam/editor/teile.css.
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

  EditorTeile.leiste = { symbolKnopf, bearbeitenKnoepfe, ansichtKnoepfe, gruppe, werkzeugleiste, seitenband, statusleiste, Statuszeile };
})(typeof window !== 'undefined' ? window : globalThis);
