/*
 * Die Strompfadnummern im Plan (global PlanStrompfade): Jede steht dort, wo ihr Strompfad oben beginnt. Auf der Stufe
 * „von_hand“ liegt beim Bearbeiten an jeder dieser Stellen ein Eingabefeld, sonst (Stufe „automatisch“, Lesemodus,
 * Simulation, Druck) steht die Nummer als Text. Welche Nummer wo steht, rechnet PlanBeschriftung.strompfadNummern. Wird von
 * editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort); die Felder gibt es nur im Browser.
 *
 *   PlanStrompfade.nummern(masse, stufe, plan)   { teile, punkte }: die Nummern als Textknoten in Planlagen und die Ecken
 *                                  der Rechtecke, die sie decken; `plan` ist { bauteile, leitungen, strompfade } (auch ohne
 *                                  Browser, für die Papierfassung)
 *   PlanStrompfade.baue(k)         gibt zurück:
 *     zeichne()          zeichnet die Nummern in k.strompfadEbene oder bringt die Eingabefelder auf den Stand des Plans
 *     positioniere()     rückt die Felder an ihre Stellen (nach dem Zoomen)
 *     schliesse(speichern)  übernimmt mit `speichern` eine noch nicht eingetragene Eingabe, sonst verwirft es sie
 */
(function (global) {
  'use strict';

  const PlanSim = global.PlanSim;
  const Beschriftung = global.PlanBeschriftung;
  const EditorTeile = global.EditorTeile;
  if (!PlanSim || !Beschriftung || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanStrompfade: PlanSim (kern/plan-sim.js), PlanBeschriftung und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h, s } = EditorTeile.dom;
  const { textBreite } = EditorTeile;

  /** Die Plätze der Nummern im Plan (siehe PlanBeschriftung.strompfadNummern). */
  function plaetze(masse, stufe, plan) {
    const zweige = PlanSim.zweige({ bauteile: plan.bauteile, leitungen: [] });
    return Beschriftung.strompfadNummern(Object.assign({ zweige: zweige }, plan), stufe, masse.ZWEIG_SPIELRAUM);
  }

  function nummern(masse, stufe, plan) {
    const teile = [];
    const punkte = [];
    plaetze(masse, stufe, plan).forEach((p) => {
      if (p.text === '') return;
      teile.push(s('text', { class: stufe === 'von_hand' ? 'sp-strompfad sp-strompfad-hand' : 'sp-strompfad', x: p.x, y: p.y, 'text-anchor': 'middle', text: p.text }));
      const halb = textBreite(p.text, masse.SCHRIFT_STROMPFAD, true) / 2;
      punkte.push([p.x - halb, p.y - masse.SCHRIFT_STROMPFAD], [p.x + halb, p.y + 4]);
    });
    return { teile, punkte };
  }

  // Maße eines Feldes in Planpixeln. Unter MIN_ZOOM schrumpft es nicht weiter, damit die Zahl lesbar bleibt.
  const FELD = Beschriftung.NUMMER_FELD;
  const FELD_SCHRIFT = 12;
  const MIN_ZOOM = 0.6;

  function baue(k) {
    const { LINKS, OBEN } = k.masse;
    const huelle = h('div', { class: 'sp-strompfade-felder' });
    k.flaeche.append(huelle);
    // Schlüssel (Zweig oder übrige Nummer) → { eingabe, platz, stand }; `stand` ist der Wert, den das Modell hat.
    let felder = new Map();

    function setzeLage(f) {
      const z = Math.max(k.ansicht.zoom, MIN_ZOOM);
      const st = f.eingabe.style;
      // Mitte und Unterkante bleiben im Plan fest: Ein bei kleinem Zoom vergrößertes Feld wächst nach oben, nicht in die Leitung.
      st.left = ((LINKS + f.platz.x) * k.ansicht.zoom - FELD.breite * z / 2) + 'px';
      st.top = ((OBEN + f.platz.y + FELD.hoehe - FELD.grund) * k.ansicht.zoom - FELD.hoehe * z) + 'px';
      st.width = FELD.breite * z + 'px';
      st.height = FELD.hoehe * z + 'px';
      st.fontSize = FELD_SCHRIFT * z + 'px';
    }

    function uebernimm(f) {
      const wert = f.eingabe.value;
      if (wert === f.stand) return;
      let r = { ok: false };
      if (f.platz.index >= 0) r = k.modell.beschrifteStrompfad(f.platz.index, wert);
      else if (wert.trim() !== '') r = k.modell.legeStrompfadAn(f.platz.neuX, wert);
      if (r.fehler) k.zeigeMeldung(r.fehler, true);
      // Was das Modell nicht übernimmt, verschwindet aus dem Feld; das nächste Zeichnen setzt den Wert des Plans.
      f.eingabe.value = f.stand;
      if (r.ok) k.geaendert();
    }

    function beiTaste(ev, f) {
      // Speichern und Öffnen gelten auch aus dem Feld; vorher wird eingetragen, was darin steht.
      if ((ev.ctrlKey || ev.metaKey) && /^[sSoO]$/.test(ev.key)) { uebernimm(f); return; }
      ev.stopPropagation();
      if (ev.key !== 'Enter' && ev.key !== 'Escape') return;
      ev.preventDefault();
      if (ev.key === 'Escape') f.eingabe.value = f.stand;
      else uebernimm(f);
      k.wurzel.focus({ preventScroll: true });
    }

    function neuesFeld() {
      const eingabe = h('input', {
        type: 'text', class: 'sp-strompfad-feld', maxlength: 10, autocomplete: 'off',
        title: 'Strompfadnummer: Enter oder Tab trägt ein, Esc verwirft, leer löscht',
      });
      const f = { eingabe: eingabe, platz: null, stand: '' };
      eingabe.addEventListener('keydown', (ev) => beiTaste(ev, f));
      eingabe.addEventListener('change', () => uebernimm(f));
      return f;
    }

    function aktualisiere(f, platz) {
      const offen = document.activeElement === f.eingabe && f.eingabe.value !== f.stand;
      f.platz = platz;
      f.stand = platz.text;
      if (!offen) f.eingabe.value = platz.text;
      f.eingabe.classList.toggle('sp-leer', platz.text === '');
      f.eingabe.classList.toggle('sp-ohne-zweig', platz.zweig === null);
      f.eingabe.setAttribute('aria-label', platz.zweig === null ? 'Strompfadnummer ohne Strompfad (leer löscht sie)' : 'Strompfadnummer, Strompfad ' + platz.zweig + ' von links');
      setzeLage(f);
    }

    /** Legt, entfernt und rückt die Felder; vorhandene bleiben dieselben Elemente, damit der Fokus beim Zeichnen bleibt. */
    function zeigeFelder(liste) {
      const neu = new Map();
      liste.forEach((platz) => {
        const schluessel = platz.zweig === null ? 'v' + platz.index : 'z' + platz.zweig;
        const f = felder.get(schluessel) || neuesFeld();
        aktualisiere(f, platz);
        neu.set(schluessel, f);
      });
      felder.forEach((f, schluessel) => {
        if (neu.get(schluessel) === f) return;
        if (document.activeElement === f.eingabe) k.wurzel.focus({ preventScroll: true });
        f.eingabe.remove();
      });
      felder = neu;
      // Die Tab-Reihenfolge folgt den Strompfaden von links nach rechts.
      let davor = null;
      Array.from(neu.values()).reverse().forEach((f) => {
        if (f.eingabe.parentNode !== huelle || f.eingabe.nextSibling !== davor) {
          if (document.activeElement !== f.eingabe) huelle.insertBefore(f.eingabe, davor);
        }
        davor = f.eingabe;
      });
    }

    function zeichne() {
      // Die Musterlösung trägt keine von Hand gesetzten Nummern: Richtig ist die berechnete Zählung, also zeigt
      // ihre Seite diese, auch wenn Lernende selbst nummerieren.
      const stufe = k.seite.id === 'muster' ? 'automatisch' : k.stufen().strompfade;
      const plan = { bauteile: k.modell.bauteile, leitungen: k.modell.leitungen, strompfade: k.modell.strompfade };
      const mitFeldern = stufe === 'von_hand' && !k.lesen && !k.sim;
      k.strompfadEbene.replaceChildren(...(mitFeldern ? [] : nummern(k.masse, stufe, plan).teile));
      zeigeFelder(mitFeldern ? plaetze(k.masse, stufe, plan) : []);
    }

    const positioniere = () => felder.forEach(setzeLage);

    function schliesse(speichern) {
      felder.forEach((f) => {
        if (speichern) uebernimm(f);
        else f.eingabe.value = f.stand;
      });
    }

    k.aufraeumer.push(() => huelle.remove());
    return { zeichne, positioniere, schliesse };
  }

  global.PlanStrompfade = { baue, nummern };
})(typeof window !== 'undefined' ? window : globalThis);
