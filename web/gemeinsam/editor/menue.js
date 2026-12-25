/*
 * Menüs und Kontextmenüs der Editoren (global EditorTeile.Menue). Eine Instanz gehört zu einer Editor-Wurzel und
 * hält das eine offene Menü in offen. Dazu der Knopf „Datei“ mit seinen Tasten (EditorTeile.verdrahteDateiMenue).
 * Welche Einträge ein Menü hat, entscheidet der Editor. Wird nach dom.js geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h } = EditorTeile.dom;

  class Menue {
    /**
     * `kennung` nummeriert die Menü-Id je Editor-Instanz. `aufraeumer` (Liste von Funktionen, darf fehlen) bekommt
     * eine Funktion, die das offene Menü samt seinem Dokument-Hörer schließt, wenn der Editor beendet wird.
     */
    constructor(wurzel, kennung, aufraeumer) {
      this.wurzel = wurzel;
      this.kennung = kennung;
      this.offen = null;       // offenes Menü {element, ausserhalb, anker}
      if (aufraeumer) aufraeumer.push(() => this.schliesse());
    }

    /** Schließt das Menü; mit `fokus` geht der Fokus zurück auf den Knopf, der es geöffnet hat. */
    schliesse(fokus) {
      if (!this.offen) return;
      const { anker } = this.offen;
      document.removeEventListener('pointerdown', this.offen.ausserhalb, true);
      this.offen.element.remove();
      this.offen = null;
      if (anker) {
        anker.setAttribute('aria-expanded', 'false');
        anker.removeAttribute('aria-controls');
        if (fokus) anker.focus({ preventScroll: true });
      }
    }

    /**
     * Ein Menü mit seinen Einträgen. Eintrag: { text, tu, kuerzel?, titel?, aus?, grund?, unter? } oder { trenner: true }.
     * `aus` macht den Eintrag ausgegraut (er bleibt mit der Tastatur erreichbar, damit der `grund` vorgelesen wird);
     * `unter` ist eine Liste von Einträgen für ein Untermenü.
     */
    baue(eintraege, uebermenue) {
      const wurzel = this.wurzel;
      const element = h('div', { class: 'le-menue' + (uebermenue ? ' le-untermenue' : ''), role: 'menu', tabindex: '-1' });
      let unter = null;       // das offene Untermenü { knopf, element }
      const schliesseUnter = () => {
        if (!unter) return;
        unter.knopf.setAttribute('aria-expanded', 'false');
        unter.element.remove();
        unter = null;
      };
      const oeffneUnter = (knopf, liste, mitFokus) => {
        schliesseUnter();
        const u = this.baue(liste, { element, knopf });
        element.append(u);
        u.style.top = knopf.offsetTop + 'px';
        // Passt das Untermenü rechts nicht mehr in den Editor, steht es links vom Menü.
        if (u.getBoundingClientRect().right > wurzel.getBoundingClientRect().right) u.classList.add('le-links');
        knopf.setAttribute('aria-expanded', 'true');
        unter = { knopf, element: u };
        if (mitFokus) u.querySelector('.le-menue-eintrag').focus({ preventScroll: true });
      };
      for (const e of eintraege) {
        if (e.trenner) { element.append(h('div', { class: 'le-menue-trenner', role: 'separator' })); continue; }
        const attribute = { type: 'button', class: 'le-menue-eintrag' + (e.aus ? ' le-aus' : ''), role: 'menuitem' };
        if (e.aus) attribute['aria-disabled'] = 'true';
        if (e.grund || e.titel) attribute.title = e.aus && e.grund ? e.grund : (e.titel || '');
        if (e.unter) { attribute['aria-haspopup'] = 'menu'; attribute['aria-expanded'] = 'false'; }
        const zeile = h('span', { class: 'le-menue-zeile' }, h('span', { class: 'le-menue-text', text: e.text }),
          e.kuerzel ? h('span', { class: 'le-menue-kuerzel', text: e.kuerzel }) : null,
          e.unter ? h('span', { class: 'le-menue-pfeil', 'aria-hidden': 'true', text: '▸' }) : null);
        const knopf = h('button', attribute, zeile, e.aus && e.grund ? h('span', { class: 'le-menue-grund', text: e.grund }) : null);
        knopf.addEventListener('click', () => {
          if (e.aus) return;
          if (e.unter) { if (unter && unter.knopf === knopf) schliesseUnter(); else oeffneUnter(knopf, e.unter, true); return; }
          this.schliesse(true);
          e.tu();
        });
        element.append(knopf);
      }
      element.addEventListener('keydown', (ev) => {
        const liste = [...element.children].filter((k) => k.classList.contains('le-menue-eintrag'));
        const i = liste.indexOf(document.activeElement);
        const geh = (j) => { ev.preventDefault(); ev.stopPropagation(); liste[(j + liste.length) % liste.length].focus({ preventScroll: true }); };
        if (ev.key === 'ArrowDown') geh(i + 1);
        else if (ev.key === 'ArrowUp') geh(i < 0 ? -1 : i - 1);
        else if (ev.key === 'Home') geh(0);
        else if (ev.key === 'End') geh(-1);
        else if (ev.key === 'ArrowRight' && i >= 0 && eintraege.filter((e) => !e.trenner)[i].unter) {
          ev.preventDefault(); ev.stopPropagation();
          oeffneUnter(liste[i], eintraege.filter((e) => !e.trenner)[i].unter, true);
        } else if ((ev.key === 'ArrowLeft' || ev.key === 'Escape') && uebermenue) {
          ev.preventDefault(); ev.stopPropagation();
          uebermenue.knopf.focus({ preventScroll: true });
          uebermenue.element.dispatchEvent(new global.CustomEvent('le-unter-zu'));
        } else if (ev.key === 'Tab') {
          this.schliesse(true);
        }
      });
      element.addEventListener('le-unter-zu', (ev) => { ev.stopPropagation(); schliesseUnter(); });
      return element;
    }

    /**
     * Öffnet ein Menü: an der Mausposition von `e` (Kontextmenü) oder, mit `anker`, unter dem Knopf.
     * Eintraege: siehe baue; ein Eintrag der Form [Text, Funktion] genügt für einfache Menüs.
     */
    oeffne(e, eintraege, anker) {
      const wurzel = this.wurzel;
      this.schliesse();
      const element = this.baue(eintraege.map((x) => (Array.isArray(x) ? { text: x[0], tu: x[1] } : x)), null);
      element.id = `le-menue-${this.kennung}`;
      wurzel.append(element);
      const r = wurzel.getBoundingClientRect();
      const von = anker ? anker.getBoundingClientRect() : null;
      const x = von ? von.left - r.left : e.clientX - r.left;
      const y = von ? von.bottom - r.top : e.clientY - r.top;
      element.style.left = Math.max(0, Math.min(x, wurzel.clientWidth - element.offsetWidth - 4)) + 'px';
      element.style.top = Math.max(0, Math.min(y, wurzel.clientHeight - element.offsetHeight - 4)) + 'px';
      const ausserhalb = (ev) => { if (!element.contains(ev.target) && !(anker && anker.contains(ev.target))) this.schliesse(); };
      document.addEventListener('pointerdown', ausserhalb, true);
      this.offen = { element, ausserhalb, anker: anker || null };
      if (anker) { anker.setAttribute('aria-expanded', 'true'); anker.setAttribute('aria-controls', element.id); }
      element.querySelector('.le-menue-eintrag').focus({ preventScroll: true });
    }
  }

  /**
   * Der Knopf „Datei“ einer Editor-Instanz und die Tasten dazu. Der Knopf öffnet und schließt das Menü, auch mit Pfeil
   * nach unten.
   *   menues, dialoge       Menue und Dialog der Instanz
   *   knopf                 der Knopf „Datei“
   *   eintraege()           die Einträge im aktuellen Zustand (siehe Menue.baue); leer: es gibt kein Menü
   *   melde(text, fehler)   die Meldung des Editors, für den Grund eines ausgegrauten Eintrags
   * Zurück kommen zwei Fälle für den keydown-Hörer an der Wurzel; beide geben zurück, ob die Taste verbraucht ist:
   *   schliesseOffenes(e)   Esc schließt ein offenes Menü oder Fenster
   *   taste(e)              Strg+O und Strg+S, die Kürzel der Einträge
   */
  function verdrahteDateiMenue({ menues, dialoge, knopf, eintraege, melde }) {
    const offenAmKnopf = () => !!menues.offen && menues.offen.anker === knopf;
    const oeffne = () => {
      const liste = eintraege();
      if (dialoge.offen || !liste.length) return;
      menues.oeffne(null, liste, knopf);
    };
    knopf.addEventListener('click', () => { if (offenAmKnopf()) menues.schliesse(true); else oeffne(); });
    knopf.addEventListener('keydown', (ev) => {
      if (ev.key === 'ArrowDown') { ev.preventDefault(); if (!offenAmKnopf()) oeffne(); }
    });

    function schliesseOffenes(e) {
      if (e.key !== 'Escape' || !(menues.offen || dialoge.offen)) return false;
      e.preventDefault();
      if (menues.offen) {
        const hatAnker = !!menues.offen.anker;
        menues.schliesse(true);
        if (!hatAnker) menues.wurzel.focus({ preventScroll: true });
      } else {
        dialoge.schliesse();
      }
      return true;
    }

    function taste(e) {
      if (!(e.ctrlKey || e.metaKey) || e.altKey || e.shiftKey || dialoge.offen || menues.offen || e.defaultPrevented) return false;
      const kuerzel = 'Strg+' + e.key.toUpperCase();
      const eintrag = kuerzel === 'Strg+O' || kuerzel === 'Strg+S' ? eintraege().find((x) => x.kuerzel === kuerzel) : null;
      if (eintrag) {
        e.preventDefault();
        if (eintrag.aus) melde(eintrag.grund, false); else eintrag.tu();
        return true;
      }
      // Ohne eigenes Speichern hielte sonst der Browser „Seite speichern“ bereit: eine Moodle-Seite statt der Lösung.
      if (kuerzel !== 'Strg+S') return false;
      e.preventDefault();
      return true;
    }

    return { schliesseOffenes, taste };
  }

  EditorTeile.Menue = Menue;
  EditorTeile.verdrahteDateiMenue = verdrahteDateiMenue;
})(typeof window !== 'undefined' ? window : globalThis);
