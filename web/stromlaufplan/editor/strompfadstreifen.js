/*
 * Der Streifen über dem Plan mit den Strompfadnummern (global PlanStrompfadstreifen): Zeichnen der Nummern, Treffer unter dem
 * Zeiger und das Eingabefeld für eine Nummer von Hand. Welche Nummern es gibt, bestimmen die Stufen der Beschriftung (editor/
 * beschriftung.js): berechnet (`automatisch`, nichts gespeichert) oder gespeichert (`von_hand`, im Modell). Wird von
 * editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanStrompfadstreifen.nummern(masse, stufe, bauteile, strompfade, ohneIndex)   die Nummern als Knoten { teile, marken }, auch
 *                                  ohne Browser (Papierfassung)
 *   PlanStrompfadstreifen.baue(k)   gibt zurück:
 *     zeichne()          zeichnet die Nummern in k.strompfadEbene
 *     positioniere()     rückt ein offenes Eingabefeld an seine Stelle (nach Zoom und Neuzeichnen)
 *     strompfadBei(p)    die von Hand gesetzte Nummer unter dem Punkt p (Plankoordinaten, nur im Streifen) oder null
 *     bearbeiteBei(p)    Doppelklick im Streifen (Stufe „von Hand“): ändert die Nummer unter dem Zeiger oder legt eine über dem
 *                        Zweig an
 *     schliesse(speichern)  schließt das Eingabefeld; mit `speichern` wird eingetragen (leer entfernt eine vorhandene Nummer)
 */
(function (global) {
  'use strict';

  const PlanSim = global.PlanSim;
  const EditorTeile = global.EditorTeile;
  if (!PlanSim || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanStrompfadstreifen: PlanSim (kern/plan-sim.js) und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h, s } = EditorTeile.dom;
  const { textBreite } = EditorTeile;

  /**
   * Die Nummern im Streifen als Knoten: berechnet je Zweig des Plans (Stufe `automatisch`) oder die gespeicherten (`von_hand`);
   * die Nummer mit dem Index `ohneIndex` bleibt weg (sie steht gerade im Eingabefeld). `marken` sind die Plätze der
   * gespeicherten Nummern { index, x1, y1, x2, y2 } für die Treffer unter dem Zeiger.
   */
  function nummern(masse, stufe, bauteile, strompfade, ohneIndex) {
    const { STROMPFAD_Y, SCHRIFT_STROMPFAD } = masse;
    const teile = [];
    const marken = [];
    const zeige = (x, text, klasse) => {
      teile.push(s('text', { class: klasse, x: x, y: STROMPFAD_Y, 'text-anchor': 'middle', text: text }));
      const halbe = textBreite(text, SCHRIFT_STROMPFAD, true) / 2;
      return { x1: x - halbe, x2: x + halbe, y1: STROMPFAD_Y - SCHRIFT_STROMPFAD, y2: STROMPFAD_Y + 4 };
    };
    if (stufe === 'automatisch') {
      PlanSim.zweige({ bauteile: bauteile, leitungen: [] }).forEach((z) => zeige((z.x1 + z.x2) / 2, z.nr, 'sp-strompfad'));
    } else {
      strompfade.forEach((n, i) => {
        if (i === ohneIndex) return;
        const m = zeige(n.x, String(n.nr), 'sp-strompfad sp-strompfad-hand');
        m.index = i;
        marken.push(m);
      });
    }
    return { teile, marken };
  }

  function baue(k) {
    const { RASTER, STREIFEN, LINKS, STROMPFAD_Y, ZWEIG_SPIELRAUM } = k.masse;
    // Die von Hand gesetzten Nummern der letzten Zeichnung: { index, x1, y1, x2, y2 }.
    let marken = [];
    // Das offene Eingabefeld { index, x, eingabe, positioniere } oder null.
    let feld = null;

    /** Die Zweige des Plans von links nach rechts. */
    const zweige = () => PlanSim.zweige({ bauteile: k.modell.bauteile, leitungen: [] });

    function strompfadBei(p) {
      if (k.stufen().strompfade !== 'von_hand') return null;
      for (let i = marken.length - 1; i >= 0; i--) {
        const m = marken[i];
        if (p.x >= m.x1 - 2 && p.x <= m.x2 + 2 && p.y + STREIFEN >= m.y1 - 2 && p.y + STREIFEN <= m.y2 + 2) return m;
      }
      return null;
    }

    /** Die Nummern im Streifen: berechnet (automatisch) oder gespeichert (von Hand), nichts anderes. */
    function zeichne() {
      const r = nummern(k.masse, k.stufen().strompfade, k.modell.bauteile, k.modell.strompfade, feld ? feld.index : -2);
      marken = r.marken;
      const teile = r.teile;
      if (k.stufen().strompfade !== 'automatisch' && !k.modell.strompfade.length && !k.lesen && zweige().length) {
        teile.push(s('text', { class: 'sp-streifenhinweis', x: 0, y: STROMPFAD_Y, text: 'Strompfadnummern: Doppelklick über dem Zweig' }));
      }
      k.strompfadEbene.replaceChildren(...teile);
    }

    function positioniere() {
      if (feld) feld.positioniere();
    }

    function schliesse(speichern) {
      if (!feld) return;
      const f = feld;
      feld = null;
      const wert = f.eingabe.value;
      const hatteFokus = document.activeElement === f.eingabe;
      f.eingabe.remove();
      if (hatteFokus) k.wurzel.focus({ preventScroll: true });
      let r = { ok: false };
      if (speichern) {
        if (f.index >= 0) r = k.modell.beschrifteStrompfad(f.index, wert);
        else if (wert.trim() !== '') r = k.modell.legeStrompfadAn(f.x, wert);
      }
      if (r.fehler) k.zeigeMeldung(r.fehler, true);
      if (r.ok) k.geaendert();
      else k.zeichne();
    }

    /** Öffnet das Eingabefeld für die Nummer `ziel` ({ index (−1: neu), x, vorgabe }). */
    function oeffne(ziel) {
      k.eigenschaften.schliesse(true);
      schliesse(true);
      const eingabe = h('input', { type: 'text', class: 'sp-strompfad-feld', maxlength: 10, 'aria-label': 'Strompfadnummer', title: 'Enter trägt ein, Esc bricht ab, leer löscht die Nummer' });
      eingabe.value = ziel.vorgabe;
      const f = {
        index: ziel.index, x: ziel.x, eingabe: eingabe,
        positioniere() {
          eingabe.style.left = ((LINKS + ziel.x) * k.ansicht.zoom - 28) + 'px';
          eingabe.style.top = Math.max(0, (STREIFEN * k.ansicht.zoom - 26) / 2) + 'px';
        },
      };
      eingabe.addEventListener('keydown', (ev) => {
        ev.stopPropagation();
        if (ev.key === 'Enter') {
          ev.preventDefault();
          schliesse(true);
        } else if (ev.key === 'Escape') {
          ev.preventDefault();
          schliesse(false);
        }
      });
      eingabe.addEventListener('blur', () => { if (feld && feld.eingabe === eingabe) schliesse(true); });
      k.flaeche.append(eingabe);
      feld = f;
      f.positioniere();
      k.zeichne();
      eingabe.focus({ preventScroll: true });
      eingabe.select();
    }

    const vorhandene = (index) => ({ index: index, x: k.modell.strompfade[index].x, vorgabe: String(k.modell.strompfade[index].nr) });

    function bearbeiteBei(p) {
      if (k.stufen().strompfade !== 'von_hand') return;
      const n = strompfadBei(p);
      if (n) { oeffne(vorhandene(n.index)); return; }
      const z = zweige().find((q) => p.x >= q.x1 - ZWEIG_SPIELRAUM && p.x <= q.x2 + ZWEIG_SPIELRAUM);
      if (!z) {
        k.zeigeMeldung('Hier steht kein Zweig. Die Nummer gehört in den Streifen über einen Zweig, also über ein Bauteil.', false);
        return;
      }
      const index = k.modell.strompfade.findIndex((m) => m.x >= z.x1 - ZWEIG_SPIELRAUM && m.x <= z.x2 + ZWEIG_SPIELRAUM);
      if (index >= 0) oeffne(vorhandene(index));
      else oeffne({ index: -1, x: Math.round((z.x1 + z.x2) / 2 / RASTER) * RASTER, vorgabe: z.nr });
    }

    k.aufraeumer.push(() => schliesse(false));
    return { zeichne, positioniere, strompfadBei, bearbeiteBei, schliesse };
  }

  global.PlanStrompfadstreifen = { baue, nummern };
})(typeof window !== 'undefined' ? window : globalThis);
