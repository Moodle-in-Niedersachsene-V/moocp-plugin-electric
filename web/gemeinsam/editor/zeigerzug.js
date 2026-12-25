/*
 * Das Gerüst der Zeigeraktionen einer Zeichenfläche (global EditorTeile.zeigerzug): ein Zeiger zur Zeit, Fangen des
 * Zeigers, die laufende Aktion samt Ende, Abbruch und verlorenem Zeiger, und die Arten „schieben“ (Ansicht),
 * „rahmen“ (Auswahlrahmen), „ziehen“ (die gewählten Teile verschieben) und „gesperrt“ (ein Druck auf lauter gesperrte
 * Teile). Was unter dem Zeiger liegt, was ein Druck beginnt und jede weitere Art (verbinden, Leitungsstücke, Marken)
 * bleibt beim Editor.
 *
 * Ein Druck wird erst ab der Schwelle zum Ziehen; Esc und ein verlorener Zeiger stellen die alte Lage wieder her, und
 * gesperrte Teile zeigen den Zeiger „nicht erlaubt“ erst, wenn jemand sie zu ziehen versucht. Läuft nur im Browser; wird nach dom.js geladen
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
 *     rahmen              { auswahl, treffer(x0, y0, x1, y1) }: die Auswahl, die ein Rahmen ändert, und die Kennungen darin
 *     ziehen              was nur der Editor beim Verschieben weiß:
 *                           verschiebe(a, e, p)  verschiebt gegenüber dem Beginn und zeichnet; gibt den Satz zurück, wenn
 *                                                die Lage nicht gelten darf (beim Loslassen kommt dann die alte zurück)
 *                           verbuche(a)          Loslassen an der neuen Stelle: Rückgängig-Schritt und Meldungen
 *                           stelleWieder(a)      zurück zur Lage vor dem Ziehen
 *                           waehle(ids)          wählt nur diese (Klick ohne Ziehen in eine Mehrfachauswahl)
 *                           gesperrtText(a)      warum die Teile stehen bleiben
 *                           bleibtText(a)        der Satz, wenn neben beweglichen auch gesperrte gewählt sind (`a.festSatz`)
 *                           melde(text)          zeigt ihn als Fehler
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
 *     beginneZiehen(e, felder)  „ziehen“, oder „gesperrt“, wenn `felder.beweglich` falsch ist. felder: `ids` (alle
 *                               gewählten), `klickAuf` (Kennung, auf die ein Klick ohne Ziehen die Auswahl verengt, sonst
 *                               null), `festSatz` (leer, wenn nichts Gewähltes gesperrt ist) und was der Editor braucht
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

    function beginneZiehen(e, felder) {
      beginne(e, felder.beweglich ? 'ziehen' : 'gesperrt', felder);
    }

    /** Ob die Aktion weit genug gezogen ist oder war. */
    function zieht(a, weit) {
      if (!a.bewegt && !weit) return false;
      a.bewegt = true;
      return true;
    }

    function verenge(a) {
      if (a.klickAuf && o.rahmen.auswahl.ids().length > 1) o.ziehen.waehle([a.klickAuf]);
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
      ziehen: {
        bewege(a, e, p, weit) {
          if (!zieht(a, weit)) return;
          if (a.festSatz && !a.gemeldet) { a.gemeldet = true; o.ziehen.melde(o.ziehen.bleibtText(a)); }
          a.ungueltig = o.ziehen.verschiebe(a, e, p) || '';
        },
        beende(a, abbruch) {
          if (a.ungueltig && !abbruch) {
            o.ziehen.stelleWieder(a);
            o.ziehen.melde(a.ungueltig);
          } else if (a.bewegt && !abbruch) o.ziehen.verbuche(a);
          else if (a.bewegt) o.ziehen.stelleWieder(a);
          else {
            if (!abbruch) verenge(a);
            o.zeichne();
          }
        },
        brichAb(a) { if (a.bewegt) o.ziehen.stelleWieder(a); else o.zeichne(); },
      },
      gesperrt: {
        bewege(a, e, p, weit) {
          if (!zieht(a, weit) || a.gemeldet) return;
          a.gemeldet = true;
          svg.style.cursor = 'not-allowed';
          o.ziehen.melde(o.ziehen.gesperrtText(a));
        },
        beende() { svg.style.cursor = ''; o.zeichne(); },
      },
      rahmen: {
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
      const weit = Math.hypot(e.clientX - a.cx, e.clientY - a.cy) > o.schwelle;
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
      beginneZiehen,
      brichAb,
    };
  }

  EditorTeile.zeigerzug = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
