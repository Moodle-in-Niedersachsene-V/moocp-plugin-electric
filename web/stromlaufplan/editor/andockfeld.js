/*
 * Das Andockfeld des Stromlaufplan-Editors (global PlanAndockfeld): ein Streifen unter der Zeichenfläche, der immer höchstens
 * einen Inhalt zeigt (die Zuordnungsliste oder in der Simulation das Programm der LOGO!). Seine Oberkante lässt sich ziehen, mit den Pfeiltasten verschieben oder durch
 * Doppelklick zwischen normaler und großer Höhe umschalten; die Höhe bleibt, solange der Editor lebt. Wird von
 * editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanAndockfeld.baue(k)   gibt zurück:
 *     element                  der Streifen; er steht in der Wurzel zwischen Fläche und Statuszeile
 *     zeige(feld)              zeigt { id, titel, kopf: [Element], inhalt: Element, taste(e), schliessen() } und ersetzt, was zu sehen war;
 *                              dessen `schliessen` ruft es vorher auf, ebenso wie der Knopf „×“; `taste` bekommt jede
 *                              Taste, die im Feld gedrückt wird
 *     benenne(titel)           ändert die Überschrift
 *     schliesse()              blendet den Streifen aus (ruft `schliessen` nicht auf)
 *     offen()                  die `id` dessen, was zu sehen ist, sonst null
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  if (!EditorTeile || !EditorTeile.dom) throw new Error('PlanAndockfeld: die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  const { h, fange } = EditorTeile.dom;

  const NORMAL = 268;
  const MINDEST = 110;
  /** So viel Höhe bleibt der Zeichenfläche auch beim größten Feld. */
  const FLAECHE_MINDEST = 150;
  const SCHRITT = 24;

  function baue(k) {
    let hoehe = NORMAL;
    let feld = null;
    let zug = null;

    const titel = h('strong', { class: 'sp-dock-titel' });
    const kopfMitte = h('span', { class: 'sp-dock-kopfteile' });
    const zu = h('button', { type: 'button', class: 'le-dialog-zu sp-dock-zu', 'aria-label': 'Schließen', title: 'Schließen (Esc)', text: '×' });
    const griff = h('div', {
      class: 'sp-dock-griff', role: 'separator', 'aria-orientation': 'horizontal', tabindex: '0', 'aria-label': 'Höhe des Feldes',
      title: 'Höhe ändern: ziehen, Pfeiltasten oder Doppelklick',
    });
    const inhalt = h('div', { class: 'sp-dock-inhalt' });
    const element = h('div', { class: 'sp-dock', hidden: true, role: 'group' }, griff, h('div', { class: 'sp-dock-kopf' }, titel, kopfMitte, zu), inhalt);

    /** Mehr als das, was Fläche und Feld zusammen haben, abzüglich des Rests der Fläche, geht nicht. */
    function hoechstens() {
      const platz = k.haupt.offsetHeight + element.offsetHeight - FLAECHE_MINDEST;
      return Math.max(MINDEST, k.optionen.fuellen && platz > 0 ? platz : 560);
    }

    function setzeHoehe(neu) {
      hoehe = Math.min(Math.max(Math.round(neu), MINDEST), hoechstens());
      element.style.height = hoehe + 'px';
      griff.setAttribute('aria-valuenow', String(hoehe));
    }

    griff.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      griff.focus({ preventScroll: true });
      fange(griff, e);
      zug = { y: e.clientY, hoehe: element.offsetHeight };
    });
    griff.addEventListener('pointermove', (e) => { if (zug) setzeHoehe(zug.hoehe + zug.y - e.clientY); });
    const lass = () => { zug = null; };
    griff.addEventListener('pointerup', lass);
    griff.addEventListener('pointercancel', lass);
    griff.addEventListener('dblclick', () => setzeHoehe(hoehe === NORMAL ? hoechstens() : NORMAL));
    griff.addEventListener('keydown', (e) => {
      if (e.key !== 'ArrowUp' && e.key !== 'ArrowDown') return;
      e.preventDefault();
      setzeHoehe(element.offsetHeight + (e.key === 'ArrowUp' ? SCHRITT : -SCHRITT));
    });
    zu.addEventListener('click', () => { if (feld) feld.schliessen(); });

    element.addEventListener('keydown', (e) => { if (feld) feld.taste(e); });

    function zeige(neu) {
      if (feld) (feld.verdraengt || feld.schliessen)();
      feld = neu;
      titel.textContent = neu.titel;
      element.setAttribute('aria-label', neu.titel);
      kopfMitte.replaceChildren(...(neu.kopf || []));
      inhalt.replaceChildren(neu.inhalt);
      element.hidden = false;
      setzeHoehe(hoehe);
    }

    function benenne(text) {
      if (titel.textContent === text) return;
      titel.textContent = text;
      element.setAttribute('aria-label', text);
    }

    function schliesse() {
      feld = null;
      zug = null;
      element.hidden = true;
      inhalt.replaceChildren();
    }

    return { element, zeige, benenne, schliesse, offen: () => (feld ? feld.id : null) };
  }

  global.PlanAndockfeld = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
