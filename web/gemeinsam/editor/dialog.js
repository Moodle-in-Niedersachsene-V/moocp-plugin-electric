/*
 * Fenster über dem Editor (global EditorTeile.Dialog): ein offenes Fenster je Editor-Wurzel und das Fenster mit
 * einer Ja/Nein-Frage. Der Inhalt kommt vom Editor. Wird nach dom.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h } = EditorTeile.dom;

  class Dialog {
    /** `schliesseMenue` (darf fehlen) wird vor dem Öffnen eines Fensters aufgerufen: ein offenes Menü verschwindet dabei. */
    constructor(wurzel, schliesseMenue) {
      this.wurzel = wurzel;
      this.schliesseMenue = schliesseMenue || (() => {});
      this.offen = null;       // offenes Fenster {huelle}
    }

    schliesse() {
      if (!this.offen) return;
      this.offen.huelle.remove();
      this.offen = null;
      this.wurzel.focus({ preventScroll: true });
    }

    /** Öffnet ein Fenster über dem Editor. Schließen: Knopf, Esc oder Klick neben das Fenster. Gibt das Element zurück, das den Fokus bekommen soll. */
    oeffne(titel, inhalt, breit) {
      this.schliesse();
      this.schliesseMenue();
      const zu = h('button', { type: 'button', class: 'le-dialog-zu', 'aria-label': 'Schließen', title: 'Schließen (Esc)', text: '×' });
      zu.addEventListener('click', () => this.schliesse());
      const kasten = h('div', { class: 'le-dialog' + (breit ? ' le-dialog-breit' : ''), role: 'dialog', 'aria-modal': 'true', 'aria-label': titel, tabindex: '-1' },
        h('div', { class: 'le-dialog-kopf' }, h('h2', { class: 'le-dialog-titel', text: titel }), zu), inhalt);
      const huelle = h('div', { class: 'le-dialog-huelle' }, kasten);
      huelle.addEventListener('pointerdown', (ev) => { if (ev.target === huelle) this.schliesse(); });
      this.wurzel.append(huelle);
      this.offen = { huelle };
      return zu;
    }

    /** Fenster mit Frage: `tu` läuft nur nach „ja“. `extra` ist ein Element zwischen Text und Knöpfen. Der Fokus liegt auf dem Abbrechen-Knopf. */
    frage(titel, absatz, jaText, tu, extra, neinText) {
      const ja = h('button', { type: 'button', class: 'le-knopf le-knopf-ok', text: jaText });
      const nein = h('button', { type: 'button', class: 'le-knopf', text: neinText || 'Abbrechen' });
      nein.addEventListener('click', () => this.schliesse());
      ja.addEventListener('click', () => { this.schliesse(); tu(); });
      this.oeffne(titel, h('div', { class: 'le-dialog-inhalt' },
        h('p', { class: 'le-frage-text', text: absatz }), extra, h('div', { class: 'le-form-knoepfe' }, ja, nein)), false);
      nein.focus({ preventScroll: true });
    }
  }

  EditorTeile.Dialog = Dialog;
})(typeof window !== 'undefined' ? window : globalThis);
