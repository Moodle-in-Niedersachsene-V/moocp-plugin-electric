/*
 * Wo ein Bauteil landet, wenn es gesetzt oder verschoben wird (global PlanEinrasten, reine Logik ohne DOM, läuft im Browser
 * und in QuickJS): Es rastet an der Achse des Bauteils ein, das senkrecht direkt über oder unter ihm steht; Schienen
 * beginnen untereinander. Wird nach
 * kern/plan-bibliothek.js und editor/symbole.js geladen.
 *
 *   ACHSE_ABSTAND                      so weit darf ein Bauteil über oder unter einem anderen stehen, damit es einrastet
 *   achsenVersatz(typ, dreh)           Rechtsabstand des ersten Anschlusses von der Lage; null bei waagerechten Bauteilen
 *                                      und solchen ohne Anschluss
 *   achseFangen(bauteile, typ, dreh, x, y, ausser)
 *                                      { x, fuehrung }: die Lage x nach dem Einrasten und die Hilfslinie { x, y1, y2 } (oder
 *                                      null), wenn eine Achse nah genug ist; `ausser` sind Kennungen, die nicht zählen
 *   platzLage(bauteile, eintrag, p)    { x, y, fuehrung }: wo ein Bauteil des Paletteneintrags landet, wenn es bei p gesetzt
 *                                      wird: Die Achse liegt unter dem Zeiger, mittig in der Höhe. Eine Schiene übernimmt
 *                                      das linke Ende der vorhandenen (das am weitesten links liegende)
 *   SCHIENE_FANG                       so nah muss das linke Ende einer Schiene an dem einer anderen liegen, damit es einrastet
 *   anfangFangen(bauteile, x, y, ausser)  { x, fuehrung }: das linke Ende einer Schiene auf der Höhe y, die gezogen wird
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const Symbole = global.PlanSymbole;
  if (!Bib || !Symbole) throw new Error('PlanEinrasten: PlanBibliothek und PlanSymbole müssen vorher geladen sein.');
  const RASTER = Bib.RASTER;
  const ACHSE_ABSTAND = 60;

  /** Ein Bauteil vom Typ `typ` an der Lage (x, y), nur so vollständig, wie die Körper- und Anschlussberechnung es braucht. */
  const probeBauteil = (typ, dreh, x, y, leiter) => ({ typ: typ, x: x, y: y, dreh: dreh, laenge: 200, leiter: leiter || '', text: '', bmk: '' });

  function achsenVersatz(typ, dreh) {
    if (dreh === 90 || dreh === 270) return null;
    const lagen = Bib.anschlussLagen(probeBauteil(typ, dreh, 0, 0));
    return lagen.length ? lagen[0].x : null;
  }

  function achseFangen(bauteile, typ, dreh, x, y, ausser) {
    const versatz = achsenVersatz(typ, dreh);
    if (versatz === null) return { x: x, fuehrung: null };
    const k = Symbole.begrenzung(probeBauteil(typ, dreh, x, y));
    let bester = null;
    bauteile.forEach((c) => {
      if (c.typ === 'schiene' || ausser.indexOf(c.id) >= 0) return;
      const v = achsenVersatz(c.typ, c.dreh || 0);
      if (v === null) return;
      const kc = Symbole.begrenzung(c);
      const luecke = kc.y1 >= k.y2 ? kc.y1 - k.y2 : kc.y2 <= k.y1 ? k.y1 - kc.y2 : -1;
      if (luecke < 0 || luecke > ACHSE_ABSTAND) return;
      const abweichung = Math.abs(c.x + v - (x + versatz));
      if (abweichung > RASTER) return;
      if (!bester || luecke < bester.luecke) bester = { luecke: luecke, achse: c.x + v, y1: Math.min(k.y1, kc.y1), y2: Math.max(k.y2, kc.y2) };
    });
    if (!bester) return { x: x, fuehrung: null };
    return { x: bester.achse - versatz, fuehrung: { x: bester.achse, y1: bester.y1, y2: bester.y2 } };
  }

  const SCHIENE_FANG = 2 * RASTER;
  const schienen = (bauteile, ausser) => bauteile.filter((c) => c.typ === 'schiene' && ausser.indexOf(c.id) < 0);
  /** Die Hilfslinie am linken Ende x zwischen der Schiene auf der Höhe y und der Schiene `c`. */
  const anfangFuehrung = (x, y, c) => ({ x: x, y1: Math.min(y, c.y), y2: Math.max(y, c.y) });

  function anfangFangen(bauteile, x, y, ausser) {
    let bester = null;
    schienen(bauteile, ausser).forEach((c) => {
      if (Math.abs(c.x - x) <= SCHIENE_FANG && (!bester || Math.abs(c.x - x) < Math.abs(bester.x - x))) bester = c;
    });
    return bester ? { x: bester.x, fuehrung: anfangFuehrung(bester.x, y, bester) } : { x: x, fuehrung: null };
  }

  function platzLage(bauteile, eintrag, p) {
    const k = Symbole.begrenzung(probeBauteil(eintrag.typ, 0, 0, 0, eintrag.felder.leiter));
    const versatz = achsenVersatz(eintrag.typ, 0);
    const rund = (v) => Math.round(v / RASTER) * RASTER;
    const x0 = Math.max(rund(versatz !== null ? p.x - versatz : p.x - (k.x1 + k.x2) / 2), -k.x1);
    const y = Math.max(rund(p.y - (k.y1 + k.y2) / 2), -k.y1);
    if (eintrag.typ === 'schiene') {
      const andere = schienen(bauteile, []).sort((a, b) => a.x - b.x)[0];
      if (andere) return { x: andere.x, y: y, fuehrung: anfangFuehrung(andere.x, y, andere) };
    }
    const f = achseFangen(bauteile, eintrag.typ, 0, x0, y, []);
    return { x: Math.max(f.x, -k.x1), y: y, fuehrung: f.fuehrung };
  }

  global.PlanEinrasten = { ACHSE_ABSTAND, SCHIENE_FANG, achsenVersatz, achseFangen, anfangFangen, platzLage };
})(typeof window !== 'undefined' ? window : globalThis);
