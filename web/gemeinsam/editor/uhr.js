/*
 * Die Uhr der Simulation (global EditorTeile.Uhr): Anzeige von Datum und Uhrzeit mit Sekunden, der Knopf „Uhr stellen“ und
 * sein Fenster. Die Zeit selbst gehört dem Aufrufer. Braucht dom.js, dialog.js und kern/kalender.js (global
 * ElektroKalender); Reihenfolge: lib/core/web/gemeinsame_quellen.dart, Stil: uhr.css.
 *
 *   const uhr = new EditorTeile.Uhr({ dialog, kennung, lies, stelle });
 *     dialog    EditorTeile.Dialog des Editors
 *     kennung   EditorTeile.naechsteKennung() (für die Element-Ids der Felder)
 *     lies      Funktion () → Kalenderzeit in ms
 *     stelle    Funktion (kalenderMs): stellt die Uhr; nur nach „OK“ mit gültiger Eingabe
 *   uhr.element    das Element für die Oberfläche
 *   uhr.zeichne()  schreibt die aktuelle Zeit in die Anzeige (der Aufrufer ruft es im Takt)
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h } = EditorTeile.dom;

  /** Die Eingabe eines Datumsfelds → { datum: {jahr, monat, tag} } oder { fehler }. */
  function liesDatum(text) {
    const m = /^(\d+)-(\d\d)-(\d\d)$/.exec(text);
    if (!m) return { fehler: 'Gib ein vollständiges Datum ein, das es gibt.' };
    const [jahr, monat, tag] = m.slice(1).map(Number);
    if (jahr < 2000 || jahr > 2099) return { fehler: 'Das Jahr muss zwischen 2000 und 2099 liegen.' };
    if (global.ElektroKalender.ausTeilen({ jahr, monat, tag, stunde: 0, minute: 0, sekunde: 0 }) === null) {
      return { fehler: 'Dieses Datum gibt es nicht.' };
    }
    return { datum: { jahr, monat, tag } };
  }

  /** Die Eingabe eines Zeitfelds → { zeit: {stunde, minute, sekunde} } oder { fehler }. */
  function liesZeit(text) {
    // Browser lassen die Sekunden weg, wenn sie 0 sind.
    const m = /^(\d\d):(\d\d)(?::(\d\d))?$/.exec(text);
    const [stunde, minute, sekunde] = m ? [Number(m[1]), Number(m[2]), Number(m[3] || 0)] : [];
    if (!m || stunde > 23 || minute > 59 || sekunde > 59) return { fehler: 'Gib eine vollständige Uhrzeit ein.' };
    return { zeit: { stunde, minute, sekunde } };
  }

  class Uhr {
    constructor({ dialog, kennung, lies, stelle }) {
      this._dialog = dialog;
      this._kennung = kennung;
      this._lies = lies;
      this._stelle = stelle;
      this._anzeige = h('span', { class: 'le-uhr-zeit', title: 'Datum und Uhrzeit der Simulation' });
      this._knopf = h('button', { type: 'button', class: 'le-knopf le-uhr-knopf', text: 'Uhr stellen' });
      this._knopf.addEventListener('click', () => this._oeffne());
      this.element = h('span', { class: 'le-uhr' }, this._anzeige, this._knopf);
      this.zeichne();
    }

    zeichne() {
      const text = global.ElektroKalender.anzeige(this._lies());
      if (this._anzeige.textContent !== text) this._anzeige.textContent = text;
    }

    _schliesse() {
      this._dialog.schliesse();
      this._knopf.focus({ preventScroll: true });
    }

    _oeffne() {
      const jetzt = global.ElektroKalender.alsText(this._lies());
      const feld = (name, beschriftung, attribute, wert) => {
        const id = 'le-uhr-' + name + '-' + this._kennung;
        const eingabe = h('input', Object.assign({ id, class: 'le-feld' }, attribute));
        eingabe.value = wert;
        const fehler = h('p', { class: 'le-uhr-fehler' });
        fehler.hidden = true;
        const zeile = h('div', { class: 'le-uhr-zeile' }, h('label', { for: id, text: beschriftung }), eingabe);
        const zeige = (satz) => {
          fehler.textContent = satz || '';
          fehler.hidden = !satz;
          eingabe.setAttribute('aria-invalid', satz ? 'true' : 'false');
        };
        return { eingabe, zeige, teile: [zeile, fehler] };
      };
      const datum = feld('datum', 'Datum', { type: 'date', min: '2000-01-01', max: '2099-12-31' }, jetzt.slice(0, 10));
      const zeit = feld('zeit', 'Uhrzeit', { type: 'time', step: '1' }, jetzt.slice(11));
      const abbrechen = h('button', { type: 'button', class: 'le-knopf', text: 'Abbrechen' });
      abbrechen.addEventListener('click', () => this._schliesse());
      const form = h('form', { class: 'le-form', novalidate: true }, ...datum.teile, ...zeit.teile,
        h('div', { class: 'le-form-knoepfe' }, h('button', { type: 'submit', class: 'le-knopf le-knopf-ok', text: 'OK' }), abbrechen));

      const uebernimm = () => {
        const d = liesDatum(datum.eingabe.value);
        const z = liesZeit(zeit.eingabe.value);
        datum.zeige(d.fehler);
        zeit.zeige(z.fehler);
        if (d.fehler || z.fehler) {
          (d.fehler ? datum : zeit).eingabe.focus({ preventScroll: true });
          return;
        }
        this._stelle(global.ElektroKalender.ausTeilen(Object.assign({}, d.datum, z.zeit)));
        this._schliesse();
        this.zeichne();
      };
      form.addEventListener('submit', (ev) => { ev.preventDefault(); uebernimm(); });
      form.addEventListener('keydown', (ev) => {
        if (ev.key === 'Escape') {
          ev.preventDefault();
          ev.stopPropagation();
          this._schliesse();
        } else if (ev.key === 'Enter' && ev.target.tagName === 'INPUT') {
          ev.preventDefault();
          ev.stopPropagation();
          uebernimm();
        }
      });

      this._dialog.oeffne('Uhr stellen', form, false);
      datum.eingabe.focus({ preventScroll: true });
    }
  }

  EditorTeile.Uhr = Uhr;
})(typeof window !== 'undefined' ? window : globalThis);
