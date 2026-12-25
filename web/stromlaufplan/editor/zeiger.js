/*
 * Die Zeigereingaben der Zeichenfläche des Stromlaufplan-Editors (global PlanZeiger): Treffer unter dem Zeiger, Hinweise,
 * Doppelklick, Kontextmenü und jede Art, die Maus zu ziehen. Wird von editor/editor.js geladen und mit dem Kontext des
 * Editors gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanZeiger.baue(k)   hängt die Hörer an die Fläche und gibt zurück:
 *     trefferBei(p)      was unter dem Punkt p (Plankoordinaten) liegt, in der Reihenfolge des Vorrangs:
 *                        Anschluss, Beschriftung, Körper, Schiene, Leitung; sonst null
 *     setzeHover(e)      merkt, was unter dem Zeiger liegt (nur für Statuszeile und Markierung); null löscht es
 *     hinweis()          der Satz zum Teil unter dem Zeiger
 *     brichAb()          bricht ein laufendes Ziehen ab und stellt den Plan von vorher wieder her (Esc)
 *     beginneSchieben(e) schiebt die Ansicht (im Lesemodus und in der Simulation auf freier Fläche)
 *     gewaehltesStueck() das angeklickte Stück der allein gewählten Leitung { id, index, waagerecht, a, b } oder null;
 *                        es wird in `k.stueck` über seine Enden gemerkt und gilt nicht mehr, wenn es sie nicht mehr gibt
 *     schienenGriffe()   die Griffe an der gewählten Schiene
 *
 * Jede Art zu ziehen ist ein Eintrag in ARTEN mit `bewege(a, e, p, weit)` und `beende(a, abbruch)`; `beginne…` legt die
 * Aktion `k.aktion` an. Eine Aktion hat `art`, `zeiger` (Kennung des Zeigers), `cx`/`cy` (Bildschirmstelle des Drückens),
 * `bewegt` und meist `vorher` (Stand des Modells zum Zurückstellen).
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const Leitungen = global.PlanLeitungen;
  const Einrasten = global.PlanEinrasten;
  const EditorTeile = global.EditorTeile;
  if (!Bib || !Leitungen || !Einrasten || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanZeiger: PlanBibliothek, PlanLeitungen, PlanEinrasten und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { fange } = EditorTeile.dom;
  const DOPPELKLICK_MS = 400;
  /** Zwei Drücke, die so weit auseinander liegen (Bildschirmpixel), sind keine zwei Klicks auf dieselbe Stelle mehr. */
  const DOPPELKLICK_PX = 5;

  /** Das Ende einer neuen Leitung für einen Treffer (Anschluss, Schiene oder Leitung) und der Punkt, an dem es endet; sonst null. */
  function endeFuer(k, t, p) {
    if (!t) return null;
    if (t.art === 'anschluss') return { art: t.art, ende: { bauteil: t.anschluss.bauteil, key: t.anschluss.key }, punkt: t.anschluss.punkt, id: t.anschluss.bauteil };
    if (t.art === 'schiene') {
      const aufSchiene = Leitungen.projiziere([p.x, p.y], Bib.schienenLinie(k.bauteilMitId(t.id)));
      return { art: t.art, ende: { schiene: t.id, punkt: [p.x, p.y] }, punkt: aufSchiene, id: t.id };
    }
    if (t.art === 'leitung') return { art: t.art, ende: { leitung: t.id, punkt: [p.x, p.y] }, punkt: t.treffer.punkt, id: t.id };
    return null;
  }

  /** Ob der Druck eine Abzweigung zeichnen soll, statt das Leitungsstück zu verschieben. */
  const zweigt = (e) => e.ctrlKey || e.metaKey || e.shiftKey;

  /** Ob der Abschnitt der Leitung waagerecht läuft. */
  const waagerecht = (punkte, index) => punkte[index][1] === punkte[index + 1][1];

  /** Die Kennung des Bauteils, das ein Treffer meint (ein Anschluss und eine Beschriftung gehören zu ihrem Bauteil), sonst null. */
  const bauteilVonTreffer = (t) => {
    if (!t) return null;
    if (t.art === 'anschluss') return t.anschluss.bauteil;
    return t.art === 'bauteil' || t.art === 'marke' ? t.id : null;
  };


  // Der Zeiger gliedert sich in vier Teile, die der Reihe nach auf dem Kontext aufbauen: was unter dem Zeiger liegt (`trefferFuer`),
  // was davon in der Statuszeile steht (`hoverFuer`), wie jede Art zu ziehen verläuft (`artenFuer`) und was ein Druck auf einen
  // Treffer beginnt (`beginnenFuer`). `baue` verbindet sie mit den Ereignissen der Fläche.

  /** Treffer unter dem Zeiger und die Griffe an einer gewählten Schiene. */
  function trefferFuer(k) {
    const { masse } = k;
    const modell = () => k.modell;

    function trefferBei(p) {
      const toleranz = masse.TREFFER_PX / k.ansicht.zoom;
      const a = modell().anschlussBei(p.x, p.y, toleranz);
      if (a) return { art: 'anschluss', anschluss: a };
      const m = markeBei(p);
      if (m) return { art: 'marke', id: m.id, name: m.name };
      const id = modell().bauteilBei(p.x, p.y, toleranz * 0.5);
      const b = id ? k.bauteilMitId(id) : null;
      if (b && b.typ !== 'schiene') return { art: 'bauteil', id: id };
      if (b) return { art: 'schiene', id: id };
      const l = modell().leitungBei(p.x, p.y, toleranz * 0.6);
      if (l) return { art: 'leitung', id: l.leitung, treffer: l };
      return null;
    }

    /** Die Beschriftung unter dem Zeiger (die zuletzt gezeichnete gewinnt) oder null. */
    function markeBei(p) {
      for (let i = k.markenListe.length - 1; i >= 0; i--) {
        const m = k.markenListe[i];
        if (p.x >= m.x1 - 2 && p.x <= m.x2 + 2 && p.y >= m.y1 - 2 && p.y <= m.y2 + 2) return m;
      }
      return null;
    }

    // ---------------- Griffe an einer gewählten Schiene ----------------
    /** Die Griffe an den beiden Enden der gewählten Schiene (nur eine gewählte, waagerechte): [{ id, ende, x, y }]. */
    function schienenGriffe() {
      const ids = k.auswahl.ids();
      if (ids.length !== 1) return [];
      const b = k.bauteilMitId(ids[0]);
      if (!b || b.typ !== 'schiene' || modell().istFest(b.id)) return [];
      const li = Bib.schienenLinie(b);
      if (li.y1 !== li.y2) return [];
      return [{ id: b.id, ende: 'anfang', x: li.x1, y: li.y1 }, { id: b.id, ende: 'ende', x: li.x2, y: li.y2 }];
    }

    function griffBei(p) {
      const nah = (masse.GRIFF + 3) / k.ansicht.zoom;
      return schienenGriffe().find((g) => Math.abs(p.x - g.x) <= nah && Math.abs(p.y - g.y) <= nah) || null;
    }

    function gewaehltesStueck() {
      const s = k.stueck;
      const ids = k.auswahl.ids();
      if (!s || ids.length !== 1 || ids[0] !== s.id) return null;
      const l = k.leitungMitId(s.id);
      if (!l) return null;
      const index = l.punkte.findIndex((q, i) => i + 1 < l.punkte.length && Leitungen.gleich(q, s.a) && Leitungen.gleich(l.punkte[i + 1], s.b));
      return index < 0 ? null : { id: s.id, index: index, waagerecht: waagerecht(l.punkte, index), a: s.a, b: s.b };
    }

    return { trefferBei, griffBei, schienenGriffe, gewaehltesStueck };
  }

  /** Der Satz zum Teil unter dem Zeiger und das Merken des Treffers (Cursor, Markierung des Anschlusses, Statuszeile). */
  function hoverFuer(k, treffer) {
    const { svg } = k;
    const { trefferBei, griffBei } = treffer;

    function hinweis() {
      const t = k.hover;
      if (!t) return '';
      if (t.art === 'anschluss') {
        const b = k.bauteilMitId(t.anschluss.bauteil);
        const bez = b && b.anschluesse ? b.anschluesse[t.anschluss.key] : '';
        return k.bauteilName(b) + ', Anschluss ' + (bez ? bez : t.anschluss.key) + ': Ziehen zeichnet eine Leitung von hier.';
      }
      // Was fest ist, wird hier nicht angekündigt: Erst wer es ziehen will, liest, warum es stehen bleibt.
      const fest = (t.art === 'bauteil' || t.art === 'schiene' || t.art === 'leitung') && k.modell.istFest(t.id);
      if (t.art === 'bauteil') {
        const name = k.bauteilName(k.bauteilMitId(t.id));
        if (k.programm.hat(t.id)) return name + ': Doppelklick öffnet das Programm, Enter die Eigenschaften.' + (fest ? '' : ' Ziehen verschiebt, Entf löscht.');
        if (fest) return name + ': Doppelklick öffnet die Eigenschaften. Leitungen ziehst du von den Anschlüssen.';
        return name + ': Ziehen verschiebt, Doppelklick öffnet die Eigenschaften, R dreht, Entf löscht.';
      }
      if (fest) return t.art === 'leitung' ? 'Leitung: Ziehen zeichnet eine Abzweigung.' : 'Schiene ' + (k.bauteilMitId(t.id).leiter || '') + ': Ziehen zeichnet eine Leitung von der Schiene.';
      if (t.art === 'marke') return 'Beschriftung: Ziehen verschiebt sie, Doppelklick öffnet die Eigenschaften des Bauteils.';
      if (t.art === 'schiene') {
        return 'Schiene ' + (k.bauteilMitId(t.id).leiter || '') + ': anklicken wählt sie; Ziehen zeichnet eine Leitung von der Schiene, eine gewählte Schiene verschiebt sich.';
      }
      return 'Leitung: Ziehen verschiebt dieses Stück, Strg+Ziehen zeichnet eine Abzweigung; nach dem Anklicken verschieben es auch die Pfeiltasten.';
    }

    const CURSOR = { bauteil: 'move', marke: 'move' };

    function setzeHover(e) {
      if (k.sim) { k.simModus.hover(e); return; }
      const frei = e && !k.lesen && !k.platzEintrag;
      const mitGriff = frei && griffBei(k.punkt(e));
      const neu = frei && !mitGriff && e.pointerType !== 'touch' ? trefferBei(k.punkt(e)) : null;
      // Über einem festen Bauteil bleibt der gewöhnliche Zeiger; „verboten“ zeigt er erst beim Ziehen (ARTEN.gesperrt).
      const festesBauteil = neu && neu.art === 'bauteil' && k.modell.istFest(neu.id);
      let cursor = neu && !festesBauteil ? CURSOR[neu.art] || 'crosshair' : '';
      if (neu && neu.art === 'leitung' && !k.modell.istFest(neu.id) && !zweigt(e)) {
        cursor = waagerecht(k.leitungMitId(neu.id).punkte, neu.treffer.abschnitt) ? 'ns-resize' : 'ew-resize';
      }
      svg.style.cursor = mitGriff ? 'ew-resize' : cursor;
      const aenderung = JSON.stringify(neu) !== JSON.stringify(k.hover);
      k.hover = neu;
      if (neu && neu.art === 'anschluss') {
        k.pinMarke.setAttribute('cx', neu.anschluss.punkt[0]);
        k.pinMarke.setAttribute('cy', neu.anschluss.punkt[1]);
        k.pinMarke.setAttribute('r', 7 / k.ansicht.zoom + 1);
        k.pinMarke.removeAttribute('display');
      } else {
        k.pinMarke.setAttribute('display', 'none');
      }
      if (aenderung) {
        k.statusZeile.textContent = k.statusText();
        k.zeichneVorschau();
      }
    }

    return { hinweis, setzeHover };
  }

  /** Jede Art zu ziehen als Eintrag mit `bewege` und `beende`; dazu die Enden, die mehrere Arten teilen. */
  function artenFuer(k, treffer) {
    const { flaeche } = k;
    const { trefferBei } = treffer;
    const modell = () => k.modell;

    /** Wie weit die Aktion `a` schon gezogen ist: Erst ab ZIEH_PX wird aus einem Druck ein Ziehen. */
    const startet = (a, weit) => {
      if (!a.bewegt && !weit) return false;
      a.bewegt = true;
      return true;
    };

    /** Eine Lage, die nicht gelten darf, gilt nur, solange gezogen wird: Die Fläche färbt die Auswahl rot, die Statuszeile nennt den Grund. */
    function meldeUngueltig(a, grund) {
      a.ungueltig = grund;
      flaeche.classList.toggle('sp-ungueltig', grund !== '');
      k.statusZeile.textContent = grund !== '' ? grund : k.statusText();
    }

    const ARTEN = {
      schieben: {
        bewege(a, e) {
          flaeche.scrollLeft = a.sl - (e.clientX - a.cx);
          flaeche.scrollTop = a.st - (e.clientY - a.cy);
        },
        beende() { k.svg.style.cursor = ''; },
      },

      ziehen: {
        bewege(a, e, p, weit) {
          if (!startet(a, weit)) return;
          if (a.festSatz && !a.gemeldet) { a.gemeldet = true; k.zeigeMeldung(a.festSatz + ' Es bleibt stehen.', true); }
          let dx = Math.max(p.x - a.px, -a.grenze.x);
          const dy = Math.max(p.y - a.py, -a.grenze.y);
          k.fuehrung = null;
          if (a.start && !e.altKey) {
            const f = a.start.typ === 'schiene'
              ? Einrasten.anfangFangen(modell().bauteile, a.start.x + dx, a.start.y + dy, a.ids)
              : Einrasten.achseFangen(modell().bauteile, a.start.typ, a.start.dreh, a.start.x + dx, a.start.y + dy, a.ids);
            dx = Math.max(f.x - a.start.x, -a.grenze.x);
            k.fuehrung = f.fuehrung;
          }
          const r = modell().verschiebe(a.ids, dx, dy, a.vorher);
          k.zeichne();
          meldeUngueltig(a, r.ungueltig || '');
        },
        beende(a, abbruch) {
          if (a.bewegt && !abbruch) {
            modell().legeAb(a.ids);
            modell().verbuche(a.vorher);
            k.geaendert();
            if (a.festSatz) k.zeigeMeldung(a.festSatz + ' Es bleibt stehen.', true);
          } else if (a.bewegt) {
            modell().stelleWieder(a.vorher);
            k.geaendert();
          } else {
            if (a.klickAuf && !abbruch && k.auswahl.ids().length > 1) k.waehle([a.klickAuf]);
            k.zeichne();
          }
        },
      },

      // Ein Druck auf Teile der gesperrten Vorgabe: Zieht der Zeiger, sagt die Statuszeile, warum nichts geschieht.
      gesperrt: {
        bewege(a, e, p, weit) {
          if (!startet(a, weit) || a.gemeldet) return;
          a.gemeldet = true;
          k.svg.style.cursor = 'not-allowed';
          k.zeigeMeldung(modell().festSatz(a.ids, 'verschieben') + ' Eine neue Leitung beginnt an einem Anschluss oder an einer Leitung, die nicht gewählt ist.', true);
        },
        beende() { k.svg.style.cursor = ''; k.zeichne(); },
      },

      marke: {
        bewege(a, e, p, weit) {
          if (!startet(a, weit)) return;
          const dx = Math.max(a.start[0] + p.x - a.px, a.kleinster[0]);
          const dy = Math.max(a.start[1] + p.y - a.py, a.kleinster[1]);
          modell().verschiebeMarke(a.id, a.name, [dx, dy], a.vorher);
          k.zeichne();
        },
        // Endet das Ziehen dort, wo es begann, entsteht kein Schritt (Verlauf.verbuche vergleicht die Zustände).
        beende: beendeVerbuchend,
      },

      abschnitt: {
        bewege(a, e, p, weit) {
          if (!startet(a, weit)) return;
          // Die gezogene Leitung ist gewählt, damit sie sich bei einer abgelehnten Lage rot zeigt.
          if (!k.auswahl.enthaelt(a.id)) k.waehle([a.id]);
          const r = modell().verschiebeAbschnitt(a.id, a.index, [Math.max(p.x, 0), Math.max(p.y, 0)], a.vorher);
          a.stueck = r.stueck || null;
          k.zeichne();
          meldeUngueltig(a, r.ungueltig || '');
        },
        beende(a, abbruch) {
          if (!a.bewegt && !abbruch) {
            k.auswahl.klick(a.id, false);
            k.stueck = a.gedrueckt;
          } else if (a.stueck && !abbruch) {
            k.stueck = { id: a.id, a: a.stueck[0], b: a.stueck[1] };
          }
          beendeMitSchritt(a, abbruch);
        },
      },

      schienenende: {
        bewege(a, e, p, weit) {
          if (!startet(a, weit)) return;
          let x = Math.max(p.x, 0);
          k.fuehrung = null;
          if (a.ende === 'anfang' && !e.altKey) {
            const f = Einrasten.anfangFangen(modell().bauteile, x, k.bauteilMitId(a.id).y, [a.id]);
            x = f.x;
            k.fuehrung = f.fuehrung;
          }
          modell().verlaengereSchiene(a.id, a.ende, x, a.vorher);
          k.zeichne();
        },
        beende: beendeMitSchritt,
      },

      rahmen: {
        bewege(a, e, p, weit) {
          a.x1 = p.x;
          a.y1 = p.y;
          if (!a.bewegt && weit) a.bewegt = true;
          if (!a.bewegt) return;
          const r = modell().imRahmen(a.x0, a.y0, a.x1, a.y1);
          k.auswahl.rahmenAuswahl(a.basis, r.bauteile.concat(r.leitungen));
          k.zeichne();
        },
        beende(a, abbruch) {
          if (!a.bewegt && !abbruch && !a.shift) k.auswahl.leere();
          k.zeichne();
        },
      },

      leitung: {
        bewege(a, e, p, weit) {
          a.ende = { x: p.x, y: p.y };
          if (!startet(a, weit)) return;
          const ziel = endeFuer(k, trefferBei(p), p);
          a.ziel = ziel && ziel.id !== a.ausser ? ziel : null;
          planeVorschau(a);
          k.zeichneVorschau();
          k.statusZeile.textContent = k.statusText();
        },
        beende(a, abbruch) {
          if (!a.bewegt) {
            // Ein Klick auf einen Anschluss, eine Schiene oder eine Leitung wählt sie.
            if (!abbruch && a.klickId) k.auswahl.klick(a.klickId, a.shift);
            k.zeichne();
          } else if (abbruch) {
            k.zeichne();
          } else if (!a.ziel) {
            k.zeigeMeldung('Eine Leitung endet an einem Anschluss, einer Schiene oder einer Leitung.', false);
            k.zeichne();
          } else {
            legeLeitung(a);
          }
        },
      },
    };

    /** Ende einer gezogenen Marke: ein Rückgängig-Schritt, wenn sich etwas bewegt hat. */
    function beendeVerbuchend(a, abbruch) {
      if (a.bewegt && !abbruch && modell().verbuche(a.vorher)) k.geaendert();
      else { if (a.bewegt && abbruch) modell().stelleWieder(a.vorher); k.zeichne(); }
    }

    /** Ende von innerem Leitungsabschnitt und Schienenende: Ein Abbruch stellt den Plan von vorher wieder her. */
    function beendeMitSchritt(a, abbruch) {
      if (a.bewegt && !abbruch) { modell().verbuche(a.vorher); k.geaendert(); }
      else { if (a.bewegt) modell().stelleWieder(a.vorher); k.zeichne(); }
    }

    /**
     * Der Weg der Vorschau (`a.weg`). Gibt es keinen, bleibt die Leitung trotzdem zu sehen, als direkter Weg ohne Rücksicht
     * auf Hindernisse, und `a.grund` sagt, warum sie so nicht geht.
     */
    function planeVorschau(a) {
      const punkt = a.ziel ? a.ziel.punkt : [a.ende.x, a.ende.y];
      // Gesucht wird nur, wenn sich am Raster etwas ändert: Wo es keinen Weg gibt, durchsucht der Umweg den ganzen Plan.
      const schluessel = JSON.stringify([a.ziel ? a.ziel.ende : null, punkt.map(Leitungen.aufRaster)]);
      if (schluessel === a.schluessel) return;
      a.schluessel = schluessel;
      a.weg = modell().vorschauLeitung(a.von, a.ziel ? a.ziel.ende : { punkt: punkt });
      a.grund = '';
      if (a.weg) return;
      a.weg = Leitungen.verlege(a.vonPunkt, punkt, {});
      if (a.weg) a.grund = global.PlanModell.KEIN_WEG;
    }

    function legeLeitung(a) {
      const r = modell().zieheLeitung(a.von, a.ziel.ende);
      if (r.ok) {
        k.waehle([r.id]);
        k.geaendert();
      } else {
        k.zeigeMeldung(r.fehler || 'Zwischen diesen beiden Punkten gibt es nichts zu verlegen.', !!r.fehler);
        k.zeichne();
      }
    }

    return { ARTEN };
  }

  /** Was ein Druck auf die Fläche beginnt: eine Aktion in `k.aktion`, je nach Treffer. */
  function beginnenFuer(k, treffer) {
    const { svg, flaeche, masse } = k;
    const { trefferBei, griffBei } = treffer;
    const modell = () => k.modell;

    function beginneSchieben(e) {
      if (k.aktion) return;
      fange(svg, e);
      k.aktion = { art: 'schieben', zeiger: e.pointerId, cx: e.clientX, cy: e.clientY, sl: flaeche.scrollLeft, st: flaeche.scrollTop };
      svg.style.cursor = 'grabbing';
    }

    /** Wie die meisten Aktionen beginnen: Der Zeiger wird gefangen, der Stand des Modells für das Zurückstellen gemerkt. */
    function beginne(e, art, felder) {
      fange(svg, e);
      k.aktion = Object.assign({ art: art, zeiger: e.pointerId, cx: e.clientX, cy: e.clientY, bewegt: false }, felder);
    }

    function beginneZiehen(e, p, id) {
      const neu = k.auswahl.klick(id, e.shiftKey);
      if (neu.includes(id)) {
        const alle = neu.filter((x) => k.bauteilMitId(x));
        const ids = alle.filter((x) => !modell().istFest(x));
        if (ids.length === 0) {
          beginne(e, 'gesperrt', { ids: alle });
          k.zeichne();
          return;
        }
        const einzeln = ids.length === 1 ? k.bauteilMitId(ids[0]) : null;
        beginne(e, 'ziehen', {
          festSatz: modell().festSatz(alle, 'verschieben'),
          ids: ids, px: p.x, py: p.y, vorher: modell().merke(), grenze: k.untereGrenze(ids), klickAuf: e.shiftKey ? null : id,
          start: einzeln ? { typ: einzeln.typ, dreh: einzeln.dreh || 0, x: einzeln.x, y: einzeln.y } : null,
        });
      }
      k.zeichne();
    }

    function beginneMarke(e, p, t) {
      const m = k.markenListe.find((x) => x.id === t.id && x.name === t.name);
      const b = k.bauteilMitId(t.id);
      const lage = b && b.lage && Array.isArray(b.lage[t.name]) ? b.lage[t.name] : [0, 0];
      beginne(e, 'marke', {
        id: t.id, name: t.name, px: p.x, py: p.y, start: [lage[0], lage[1] ],
        // Die Beschriftung bleibt auf der Fläche: links bis zum Rand von LINKS, oben bis zur Oberkante des Plans.
        kleinster: [2 - masse.LINKS - (m.x1 - lage[0]), -(m.y1 - lage[1])],
        vorher: modell().merke(),
      });
    }

    function beginneLeitung(e, p, von, vonPunkt, klickId) {
      beginne(e, 'leitung', { von: von, vonPunkt: vonPunkt, ausser: von.leitung || von.schiene || null, klickId: klickId, shift: e.shiftKey, ziel: null, ende: { x: p.x, y: p.y } });
    }

    /** Ein Druck auf eine Schiene: Eine gewählte Schiene verschiebt sich wie ein Bauteil; sonst beginnt hier eine Leitung. */
    function beginneAnSchiene(e, p, id) {
      if (k.auswahl.enthaelt(id) && !e.shiftKey) { beginneZiehen(e, p, id); return; }
      beginneLeitung(e, p, { schiene: id, punkt: [p.x, p.y] }, Leitungen.projiziere([p.x, p.y], Bib.schienenLinie(k.bauteilMitId(id))), id);
    }

    /**
     * Ein Druck auf eine Leitung: Ziehen verschiebt das Stück seitwärts, mit Strg (oder Umschalt) zeichnet es eine
     * Abzweigung. Eine Leitung der gesperrten Vorgabe verschiebt sich nicht: An ihr beginnt das Ziehen die Abzweigung,
     * gewählt sagt es, warum nichts geschieht.
     */
    function beginneAnLeitung(e, p, t) {
      const punkte = k.leitungMitId(t.id).punkte;
      const index = t.treffer.abschnitt;
      const fest = modell().istFest(t.id);
      if (fest && k.auswahl.enthaelt(t.id) && !zweigt(e)) beginne(e, 'gesperrt', { ids: [t.id] });
      else if (!fest && !zweigt(e)) {
        beginne(e, 'abschnitt', { id: t.id, index: index, vorher: modell().merke(), gedrueckt: { id: t.id, a: punkte[index], b: punkte[index + 1] } });
      } else beginneLeitung(e, p, { leitung: t.id, punkt: [p.x, p.y] }, t.treffer.punkt, t.id);
    }

    /** Ein Druck auf freie Fläche beginnt einen Auswahlrahmen. */
    function beginneRahmen(e, p) {
      beginne(e, 'rahmen', { x0: p.x, y0: p.y, x1: p.x, y1: p.y, basis: k.auswahl.rahmenBasis(e.shiftKey), shift: e.shiftKey });
    }

    /** Beginnt, was unter dem Zeiger liegt: ein Griff, eine Beschriftung, ein Bauteil, eine Schiene oder eine Leitung. */
    function beginneAnTreffer(e, p) {
      const griff = griffBei(p);
      if (griff) { beginne(e, 'schienenende', { id: griff.id, ende: griff.ende, vorher: modell().merke() }); return; }
      const t = trefferBei(p);
      if (!t) beginneRahmen(e, p);
      else if (t.art === 'marke') beginneMarke(e, p, t);
      else if (t.art === 'anschluss') beginneLeitung(e, p, { bauteil: t.anschluss.bauteil, key: t.anschluss.key }, t.anschluss.punkt, t.anschluss.bauteil);
      else if (t.art === 'bauteil') beginneZiehen(e, p, t.id);
      else if (t.art === 'schiene') beginneAnSchiene(e, p, t.id);
      else beginneAnLeitung(e, p, t);
    }

    return { beginneSchieben, beginneAnTreffer };
  }

  function baue(k) {
    const { svg, flaeche, masse } = k;
    const modell = () => k.modell;
    let letzterDruck = { zeit: -1e9, x: 0, y: 0 };
    const treffer = trefferFuer(k);
    const { trefferBei, schienenGriffe, gewaehltesStueck } = treffer;
    const { hinweis, setzeHover } = hoverFuer(k, treffer);
    const { ARTEN } = artenFuer(k, treffer);
    const { beginneSchieben, beginneAnTreffer } = beginnenFuer(k, treffer);

    // ---------------- Ereignisse ----------------
    // Ein Doppelklick wird beim zweiten Drücken erkannt, nicht am Ereignis dblclick: Das erste Drücken zeichnet die Fläche
    // neu, das Element darunter verschwindet, und der Browser meldet dann keinen Doppelklick mehr.
    function istDoppelklick(e) {
      const doppelt = e.timeStamp - letzterDruck.zeit < DOPPELKLICK_MS
        && Math.abs(e.clientX - letzterDruck.x) < DOPPELKLICK_PX && Math.abs(e.clientY - letzterDruck.y) < DOPPELKLICK_PX;
      letzterDruck = doppelt ? { zeit: -1e9, x: 0, y: 0 } : { zeit: e.timeStamp, x: e.clientX, y: e.clientY };
      return doppelt;
    }

    /** Öffnet das Programm des Bauteils unter `p`, sonst seine Eigenschaften; seine Beschriftung öffnet immer die Eigenschaften. */
    function beiDoppelklick(p) {
      const t = trefferBei(p);
      const id = bauteilVonTreffer(t);
      if (id && t.art !== 'marke' && k.programm.hat(id)) k.oeffneProgramm(id);
      else if (id) k.eigenschaften.oeffne(id);
    }

    function beiRunter(e) {
      if (e.pointerType === 'mouse' && e.button !== 0) return;
      k.wurzel.focus({ preventScroll: true });
      if (k.sim) {
        const id = istDoppelklick(e) ? bauteilVonTreffer(trefferBei(k.punkt(e))) : null;
        if (id && k.programm.hat(id)) k.programmAnzeige.schalte(id);
        else k.simModus.zeigerRunter(e);
        return;
      }
      if (k.lesen) {
        if (istDoppelklick(e)) {
          e.preventDefault();
          beiDoppelklick(k.punkt(e));
        } else beginneSchieben(e);
        return;
      }
      if (k.aktion) return;
      if (k.status.meldung) { k.status.meldung = ''; k.aktualisiereAnzeige(); }
      const p = k.punkt(e);
      if (k.platzEintrag) { k.palette.platziere(k.platzEintrag, p); return; }
      if (istDoppelklick(e)) {
        // Das Feld, das sich öffnet, nimmt den Fokus; ohne das Abbrechen holte ihn das Drücken zurück.
        e.preventDefault();
        beiDoppelklick(p);
        return;
      }
      beginneAnTreffer(e, p);
    }

    function beiBewegt(e) {
      if (k.sim && k.sim.halten.has('z' + e.pointerId)) k.simModus.pruefeHalten(e);
      if (!k.aktion) {
        setzeHover(e);
        if (k.platzEintrag && e.pointerType !== 'touch') k.palette.zeigeVorschau(k.platzEintrag, k.punkt(e));
        return;
      }
      const a = k.aktion;
      if (a.zeiger !== e.pointerId) return;
      if (a.art === 'schieben') { ARTEN.schieben.bewege(a, e); return; }
      const weit = Math.hypot(e.clientX - a.cx, e.clientY - a.cy) > masse.ZIEH_PX;
      ARTEN[a.art].bewege(a, e, k.punkt(e), weit);
    }

    /** Ende einer Mausaktion; bei `abbruch` wird nichts Neues angelegt. */
    function beende(e, abbruch) {
      if (!k.aktion || k.aktion.zeiger !== e.pointerId) return;
      const a = k.aktion;
      k.aktion = null;
      k.fuehrung = null;
      flaeche.classList.remove('sp-ungueltig');
      if (a.ungueltig && !abbruch) {
        modell().stelleWieder(a.vorher);
        k.geaendert();
        k.zeigeMeldung(a.ungueltig, true);
        return;
      }
      ARTEN[a.art].beende(a, abbruch);
    }

    function brichAb() {
      const a = k.aktion;
      k.aktion = null;
      k.fuehrung = null;
      flaeche.classList.remove('sp-ungueltig');
      if (a.art === 'schieben') svg.style.cursor = '';
      if (a.bewegt && a.vorher !== undefined) { modell().stelleWieder(a.vorher); k.geaendert(); } else k.zeichne();
      k.aktualisiereAnzeige();
    }

    /** Rechtsklick auf der Fläche: Menü mit den Befehlen für das Teil unter dem Zeiger (nur eine Abkürzung zu den Knöpfen). */
    function kontextmenue(e) {
      e.preventDefault();
      k.schliesseMenue();
      if (k.lesen || k.sim || k.aktion || k.dialoge.offen) return;
      k.status.meldung = '';
      const t = trefferBei(k.punkt(e));
      const id = t ? (t.art === 'anschluss' ? t.anschluss.bauteil : t.id) : null;
      if (!id) { k.zeichne(); return; }
      if (!k.auswahl.enthaelt(id)) k.waehle([id]);
      k.zeichne();
      const eintraege = [];
      const eigenschaftenId = k.auswahlEigenschaften();
      if (eigenschaftenId !== null && k.programm.hat(eigenschaftenId)) eintraege.push({ text: 'Programm bearbeiten …', kuerzel: 'Doppelklick', titel: 'Das Programm der LOGO! ansehen und ändern', tu: () => k.oeffneProgramm(eigenschaftenId) });
      if (eigenschaftenId !== null && k.zuordnung.hat(eigenschaftenId)) eintraege.push({ text: 'Zuordnungsliste …', titel: 'Was an welchem Ein- und Ausgang angeschlossen ist', tu: () => k.zuordnung.oeffne(eigenschaftenId) });
      if (eigenschaftenId !== null) eintraege.push({ text: 'Eigenschaften …', kuerzel: 'Enter', titel: 'Kennzeichen, Text und Anschlüsse eintragen', tu: () => k.eigenschaften.oeffne(eigenschaftenId) });
      if (k.auswahlDrehbar()) eintraege.push({ text: 'Drehen', kuerzel: 'R', tu: k.dreheAuswahl });
      eintraege.push({ text: 'Löschen', kuerzel: 'Entf', tu: k.loescheAuswahl });
      k.oeffneMenue(e, eintraege);
    }

    svg.addEventListener('pointerdown', beiRunter);
    svg.addEventListener('pointermove', beiBewegt);
    svg.addEventListener('pointerleave', () => {
      if (k.aktion) return;
      setzeHover(null);
      // Ein Ziehen aus der Leiste führt die Leiste selbst: Sie hält den Zeiger.
      if (!k.leistenZug) k.palette.entferneVorschau();
    });
    svg.addEventListener('pointerup', (e) => { k.simModus.lasse('z' + e.pointerId); beende(e, false); });
    svg.addEventListener('pointercancel', (e) => { k.simModus.lasse('z' + e.pointerId); beende(e, true); });
    svg.addEventListener('lostpointercapture', (e) => { k.simModus.lasse('z' + e.pointerId); beende(e, true); });
    svg.addEventListener('contextmenu', kontextmenue);
    k.wurzel.addEventListener('contextmenu', (e) => { if (k.lesen || k.sim) e.preventDefault(); });

    return { trefferBei, setzeHover, hinweis, brichAb, beginneSchieben, schienenGriffe, gewaehltesStueck, bauteilVonTreffer };
  }

  global.PlanZeiger = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
