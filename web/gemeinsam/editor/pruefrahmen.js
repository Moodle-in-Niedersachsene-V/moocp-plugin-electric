/*
 * Der Rahmen von „Lösung prüfen“ (global EditorTeile.pruefrahmen): die Spalte „Rückmeldung“ samt Kopf und Knopf zum
 * Einklappen, die Zeile einer Anforderung (Zeichen, Text, Grund, Punkte), der Sprung zur genannten Anforderung, die
 * Klicks in der Spalte und Zeitgeber, die mit dem Editor verschwinden. Was geprüft wird und was die Spalte sagt, geben
 * die Editoren hinein. Läuft nur im Browser; wird nach dom.js geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 *
 *   VERALTET                       der Satz, wenn sich die Lösung seit der Prüfung geändert hat
 *   zeitplanung(aufraeumer)        gibt plane(fn, ms) zurück, das einen Aufruf vormerkt und eine Funktion liefert, die ihn
 *                                  zurücknimmt; beim Abbau des Editors verschwinden alle
 *   spalte(o)                      baut die Spalte. o: praefix ('xx': die Klassen heißen 'xx-fb-…'), klasse (die der Spalte),
 *                                  zuKlasse (die der eingeklappten Spalte), plane (aus zeitplanung), zeichne() (nach dem Ein- und Ausklappen)
 *     rahmen, inhalt, titel        die Knoten; `inhalt` füllt der Editor
 *     oeffne()                     klappt wieder aus (vor dem nächsten zeige)
 *     zeige()                      stellt Klasse und Knopf auf den Stand
 *     beiKlick(attribut, fn)       fn(wert) bei einem Klick auf ein Element mit diesem Attribut; die zuerst gemeldeten gehen vor
 *     zeile(z)                     der Eintrag <li> einer Anforderung. z: k (Nummer im Bericht), art ('ok' | 'falsch' |
 *                                  'offen'), klassen (weitere Namen ohne Präfix), text, grund (null: keiner), grundK
 *                                  (null: Grund ohne Sprung), anhang (Knoten unter dem Grund), punkte (null: keine),
 *                                  tag und attribute der Hülle (Vorgabe: ein <div>)
 *
 * Der Klick auf einen Grund mit Sprung (data-grund) gehört dem Rahmen: Er rollt zur Zeile und hebt sie kurz hervor.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h } = EditorTeile.dom;

  const VERALTET = 'Lösung geändert – neu prüfen';
  const ZEICHEN = { ok: '✓', falsch: '✗', offen: '○' };
  const BLITZ_MS = 1600;

  function zeitplanung(aufraeumer) {
    const zeitgeber = new Set();
    let abgebaut = false;
    aufraeumer.push(() => {
      abgebaut = true;
      zeitgeber.forEach((id) => global.clearTimeout(id));
      zeitgeber.clear();
    });
    return function plane(fn, ms) {
      if (abgebaut) return () => {};
      const id = global.setTimeout(() => { zeitgeber.delete(id); if (!abgebaut) fn(); }, ms);
      zeitgeber.add(id);
      return () => { global.clearTimeout(id); zeitgeber.delete(id); };
    };
  }

  function spalte(o) {
    // Jedes Teil trägt den gemeinsamen Namen (Blattstil: teile.css) und, wo er ein anderer ist, den des Editors.
    const namen = (name) => Array.from(new Set(['le-fb-' + name, o.praefix + '-fb-' + name]));
    const klasse = (name) => namen(name).join(' ');
    const plane = o.plane;
    let zu = false;

    const knopf = h('button', { type: 'button', class: klasse('zu') });
    const titel = h('span', { class: klasse('titel'), text: 'Rückmeldung' });
    const inhalt = h('div', { class: klasse('inhalt') });
    const rahmen = h('div', { class: 'le-fb-spalte ' + o.klasse, hidden: true },
      h('div', { class: klasse('innen') }, h('div', { class: klasse('kopf') }, titel, knopf), inhalt));

    function zeige() {
      rahmen.classList.toggle(o.zuKlasse, zu);
      rahmen.classList.toggle('le-fb-eingeklappt', zu);
      knopf.textContent = zu ? '◂' : '▸';
      knopf.title = zu ? 'Rückmeldung ausklappen' : 'Rückmeldung einklappen';
      knopf.setAttribute('aria-label', knopf.title);
    }

    /** Zur genannten Anforderung rollen und sie kurz hervorheben. */
    function zeigeZeile(k) {
      const eintrag = inhalt.querySelector('li[data-k="' + k + '"]');
      if (!eintrag) return;
      eintrag.scrollIntoView({ block: 'nearest' });
      const blitz = (an) => namen('blitz').forEach((x) => eintrag.classList.toggle(x, an));
      blitz(true);
      plane(() => blitz(false), BLITZ_MS);
    }

    const klicks = [];
    const beiKlick = (attribut, fn) => { klicks.push([attribut, fn]); };
    beiKlick('data-grund', (k) => zeigeZeile(Number(k)));
    inhalt.addEventListener('click', (e) => {
      for (const [attribut, fn] of klicks) {
        const ziel = e.target.closest ? e.target.closest('[' + attribut + ']') : null;
        if (ziel) { fn(ziel.getAttribute(attribut), ziel); return; }
      }
    });
    knopf.addEventListener('click', () => { zu = !zu; o.zeichne(); });

    function zeile(z) {
      const grund = z.grund === null ? null : z.grundK === null
        ? h('span', { class: klasse('grund'), text: z.grund })
        : h('button', { type: 'button', class: klasse('grund') + ' ' + klasse('grundlink'), 'data-grund': z.grundK, title: 'Zur genannten Anforderung springen', text: z.grund });
      const zusaetze = [z.art].concat(z.klassen || []);
      const huelle = h(z.tag || 'div', Object.assign({ class: [klasse('zeile')].concat(zusaetze.map(klasse)).join(' ') }, z.attribute),
        h('span', { class: klasse('zeichen'), 'aria-hidden': 'true', text: ZEICHEN[z.art] }),
        h('span', { class: klasse('zeilentext') }, h('span', { class: klasse('text'), text: z.text }), grund, ...(z.anhang || [])),
        z.punkte === null ? null : h('span', { class: klasse('pkt'), text: z.punkte }));
      return h('li', { 'data-k': z.k }, huelle);
    }

    zeige();
    return { rahmen, inhalt, titel, oeffne() { zu = false; }, zeige, beiKlick, zeile };
  }

  EditorTeile.pruefrahmen = { VERALTET, zeitplanung, spalte };
})(typeof window !== 'undefined' ? window : globalThis);
