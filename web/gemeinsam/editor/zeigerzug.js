/*
 * Das Gerüst der Zeigeraktionen einer Zeichenfläche (global EditorTeile.zeigerzug): ein Zeiger zur Zeit, Fangen des
 * Zeigers, die laufende Aktion samt Ende, Abbruch und verlorenem Zeiger, und die Arten „schieben“ (Ansicht) und
 * „rahmen“ (Auswahlrahmen). Was unter dem Zeiger liegt, was ein Druck beginnt und jede weitere Art (verbinden,
 * Leitungsstücke, Marken) bleibt beim Editor. Läuft nur im Browser; wird nach dom.js geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 *
 *   EditorTeile.zeigerzug.baue(o)   hängt die Hörer für Bewegen, Loslassen, Abbruch und verlorenen Zeiger an `o.svg`;
 *                                   den Druck behandelt der Editor. o:
 *     svg, flaeche        die Zeichnung und der rollbare Behälter
 *     punkt(e)            Koordinaten der Zeichnung zu einem Zeigerereignis
 *     zeichne()           zeichnet die Fläche neu
 *     schwelle            so weit (Bildschirmpixel) muss der Zeiger gezogen sein, bevor aus einem Druck ein Ziehen wird
 *     arten               die Arten des Editors: je `bewege(a, e, p, weit)`, `beende(a, abbruch)` und wahlweise
 *                         `brichAb(a)` (ohne: `beende(a, true)`); `p` ist der Punkt, `weit` sagt, ob die Schwelle
 *                         überschritten ist (die Art setzt dann `a.bewegt`)
 *     rahmen              { auswahl, treffer(x0, y0, x1, y1), schwelle? }: die Auswahl, die ein Rahmen ändert, und die
 *                         Kennungen darin; `schwelle` ersetzt die allgemeine
 *     raeume(a)           läuft vor `beende` und `brichAb` jeder Aktion (freiwillig)
 *     vorBewegung(e)      läuft bei jeder Bewegung zuerst (freiwillig)
 *     ohneAktion(e)       Bewegung ohne Aktion (Markierung unter dem Zeiger)
 *     losgelassen(e)      läuft bei Loslassen, Abbruch und verlorenem Zeiger zuerst (freiwillig)
 *
 *   Ergebnis:
 *     aktion                    die laufende Aktion { art, zeiger, cx, cy, bewegt, … } oder null; setzbar (null verwirft
 *                               sie ohne jede Folge)
 *     beginne(e, art, felder)   fängt den Zeiger und legt die Aktion an
 *     beginneSchieben(e)        „schieben“, wenn keine Aktion läuft
 *     beginneRahmen(e, p)       „rahmen“; mit Umschalt bleibt die bisherige Auswahl
 *     brichAb()                 bricht die laufende Aktion ab (Esc); gibt zurück, ob es eine gab
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { fange } = EditorTeile.dom;

  function baue(o) {
    const { svg, flaeche } = o;
    let aktion = null;

    function beginne(e, art, felder) {
      fange(svg, e);
      aktion = Object.assign({ art, zeiger: e.pointerId, cx: e.clientX, cy: e.clientY, bewegt: false }, felder);
    }

    function beginneSchieben(e) {
      if (aktion) return;
      beginne(e, 'schieben', { sl: flaeche.scrollLeft, st: flaeche.scrollTop });
      svg.style.cursor = 'grabbing';
    }

    function beginneRahmen(e, p) {
      beginne(e, 'rahmen', { x0: p.x, y0: p.y, x1: p.x, y1: p.y, basis: o.rahmen.auswahl.rahmenBasis(e.shiftKey), shift: e.shiftKey });
    }

    const arten = Object.assign({
      schieben: {
        bewege(a, e) {
          flaeche.scrollLeft = a.sl - (e.clientX - a.cx);
          flaeche.scrollTop = a.st - (e.clientY - a.cy);
        },
        beende() { svg.style.cursor = ''; },
        brichAb() { svg.style.cursor = ''; o.zeichne(); },
      },
      rahmen: {
        schwelle: o.rahmen.schwelle,
        bewege(a, e, p, weit) {
          a.x1 = p.x;
          a.y1 = p.y;
          if (weit) a.bewegt = true;
          if (!a.bewegt) return;
          o.rahmen.auswahl.rahmenAuswahl(a.basis, o.rahmen.treffer(a.x0, a.y0, a.x1, a.y1));
          o.zeichne();
        },
        // Ein Klick auf die leere Fläche hebt die Auswahl auf.
        beende(a, abbruch) {
          if (!a.bewegt && !abbruch && !a.shift) o.rahmen.auswahl.leere();
          o.zeichne();
        },
      },
    }, o.arten);

    function bewege(e) {
      if (o.vorBewegung) o.vorBewegung(e);
      const a = aktion;
      if (!a) { o.ohneAktion(e); return; }
      if (a.zeiger !== e.pointerId) return;
      const art = arten[a.art];
      if (a.art === 'schieben') { art.bewege(a, e); return; }
      const weit = Math.hypot(e.clientX - a.cx, e.clientY - a.cy) > (art.schwelle === undefined ? o.schwelle : art.schwelle);
      art.bewege(a, e, o.punkt(e), weit);
    }

    /** Die Aktion ist vorbei: erst danach wirkt ihre Art, damit ein Zeichnen sie nicht mehr sieht. */
    function nimm() {
      const a = aktion;
      aktion = null;
      if (o.raeume) o.raeume(a);
      return a;
    }

    function beende(e, abbruch) {
      if (o.losgelassen) o.losgelassen(e);
      if (!aktion || aktion.zeiger !== e.pointerId) return;
      const a = nimm();
      arten[a.art].beende(a, abbruch);
    }

    function brichAb() {
      if (!aktion) return false;
      const a = nimm();
      const art = arten[a.art];
      if (art.brichAb) art.brichAb(a); else art.beende(a, true);
      return true;
    }

    svg.addEventListener('pointermove', bewege);
    svg.addEventListener('pointerup', (e) => beende(e, false));
    svg.addEventListener('pointercancel', (e) => beende(e, true));
    svg.addEventListener('lostpointercapture', (e) => beende(e, true));

    return {
      get aktion() { return aktion; },
      set aktion(a) { aktion = a; },
      beginne,
      beginneSchieben,
      beginneRahmen,
      brichAb,
    };
  }

  EditorTeile.zeigerzug = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
