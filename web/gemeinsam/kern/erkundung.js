/*
 * Allgemeine Zustandssuche: Breitensuche über Zustandsmaschinen mit kürzestem Gegenbeispiel.
 *
 * Läuft unverändert in Node (require) und im Browser und in QuickJS (global ElektroErkundung).
 * Der Kern kennt weder Schaltungen noch Zeit noch Uhren: Er bekommt eine Maschine und fragt sie.
 *
 * Maschine (alles Werte, die die Maschine selbst versteht; der Kern liest sie nie, er reicht sie nur weiter):
 *   quellen        Liste der Ereignisquellen. Wird nur bei der Produktsuche gebraucht: beide Maschinen müssen
 *                  dieselben Quellen haben (Vergleich über die kanonische Textform).
 *   starts()       Liste der Startzustände in fester Reihenfolge. Ein Eintrag null heißt: Schon das Einschalten
 *                  schwingt.
 *   moegliche(z)   Liste der Ereignisse, die in Zustand z eintreten können, in fester Reihenfolge. Anstehende
 *                  Zeitereignisse (ein ablaufendes Relais) meldet die Maschine hier wie jedes andere Ereignis:
 *                  Die Suche erkundet jede Reihenfolge, Sekunden vergleicht sie nie.
 *   schritt(z, e)  Folgezustand oder null, wenn die Maschine nach dem Ereignis nicht einschwingt (schwingt).
 *                  z wird nie verändert; schritt liefert einen neuen Zustand.
 *   schluessel(z)  Text, der Zustände genau dann gleich nennt, wenn sie sich nie unterscheiden lassen.
 *   beobachte(z)   Ganzzahliger Vektor (Array) dessen, was von außen sichtbar ist. Vor dem Einschalten ist alles 0.
 *
 * Prüfung: { art: 'immer' | 'erreichbar', pruefe(vorher, nachher, ereignis) } mit den Beobachtungsvektoren vor und
 * nach einem Schritt. Das Einschalten ist ein Schritt aus lauter Nullen mit ereignis null. 'immer': pruefe muss bei
 * jedem Schritt wahr sein, das Gegenbeispiel ist der erste Schritt (in Breitenreihenfolge, also kürzester Ablauf),
 * bei dem es falsch wird. 'erreichbar': pruefe muss bei irgendeinem Schritt wahr werden, der Zeuge ist der kürzeste.
 *
 * Spur: { startNr, start, ablauf }: Nummer und Wert des Startzustands (aus starts()) und die Ereignisse bis zum
 * Schritt, der gemeint ist, dieser eingeschlossen. Beim schwingenden Einschalten ist start null und ablauf leer.
 *
 * erkunde(maschine, pruefungen, grenze) liefert eine Suche. Ergebnis (suche.ergebnis, erst wenn suche.fertig):
 *   { status: 'fertig' | 'schwingt' | 'grenze', zustaende, schwingt: Spur oder null,
 *     pruefungen: [{ art, erfuellt: true | false | null, spur: Spur oder null }] }
 * erfuellt ist null, wo die Suche abbrach (schwingt, grenze), bevor es feststand. Schwingt die Maschine, endet die
 * Suche dort wie bei bewerteListe. grenze ist die größte Zahl verschiedener Zustände.
 *
 * vergleiche(a, b, grenze) ist die Produktsuche zweier Maschinen über denselben Quellen. Die Startzustände werden
 * der Reihe nach gepaart. Ein Ereignis, das nur eine Maschine melden kann (ein Zeitereignis), tritt im Paar ein;
 * die andere Maschine bleibt dabei stehen. Verschieden heißt: unterschiedliche Beobachtung nach einem Schritt oder
 * nur eine Maschine schwingt; schwingen beide am selben Ereignis, ist das gleich. Ergebnis:
 *   { ergebnis: 'gleich' | 'verschieden' | 'unbestimmt', zustaende, spur, beobachtungA, beobachtungB }
 * spur ist { startNr, startA, startB, ablauf } (bei 'verschieden'), die Beobachtungen gelten nach dem Ablauf (null:
 * schwingt). 'unbestimmt' heißt: Die Grenze wurde erreicht, bevor ein Unterschied oder die Gleichheit feststand.
 *
 * Wiederaufnahme: suche.laufe(bisMs, jetzt) rechnet, bis jetzt() den Wert bisMs erreicht, oder bis zum Ende, wenn
 * keine Zeit übergeben wird. Der Kern liest keine Uhr; wer Scheiben will, reicht seine Uhr als Funktion herein.
 * suche.laufeSchritte(anzahl) erweitert höchstens so viele Zustände (für Tests und Aufrufer ohne Uhr). Beide
 * liefern true, wenn die Suche fertig ist; die Uhr wird vor jedem erweiterten Zustand gefragt, die Zeit einer
 * Scheibe ist also so fein wie ein Zustand. Das Einschalten (alle starts) gehört zur ersten Scheibe.
 *
 * Bestimmt: Reihenfolge der Suche und das gefundene Gegenbeispiel hängen nur von den Listen der Maschine ab, nie
 * von Schlüsselreihenfolgen von Objekten oder von der Zeit.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik();
  else wurzel.ElektroErkundung = fabrik();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // Text eines Werts mit sortierten Objektschlüsseln, damit gleiche Ereignisse gleich heißen,
  // auch wenn zwei Maschinen ihre Felder in anderer Reihenfolge anlegen.
  function kanonisch(wert) {
    if (Array.isArray(wert)) return '[' + wert.map(kanonisch).join(',') + ']';
    if (wert !== null && typeof wert === 'object') {
      const namen = Object.keys(wert).sort();
      return '{' + namen.map(function (n) { return JSON.stringify(n) + ':' + kanonisch(wert[n]); }).join(',') + '}';
    }
    return JSON.stringify(wert);
  }

  // Die gemeinsame Breitensuche. Die Knoten stehen in Entdeckungsreihenfolge im Feld knoten; diese Reihenfolge ist
  // zugleich die Warteschlange (kopf zeigt auf den nächsten zu erweiternden). Der Rest ist Sache von aufgabe:
  //   starts()                 Liste der Startknoten (null: schwingt)
  //   schluessel(k)            Text des Knotens
  //   ereignisse(k)            Liste der Ereignisse des Knotens
  //   schritt(k, e)            Folgeknoten oder null (schwingt)
  //   beiStart(d, k, nr, idx)  nach dem Anlegen eines Startknotens (idx -1 bei null); liefert einen Status,
  //                            um die Suche zu beenden
  //   beiSchritt(d, idx, e, k) bei jedem Schritt von Knoten idx mit Ereignis e zum Folgeknoten k (auch zu schon
  //                            bekannten); liefert einen Status, um die Suche zu beenden
  // d.weg(idx, e) liefert die Spur bis Knoten idx und optional weiter über das Ereignis e.
  function breitensuche(aufgabe, grenze) {
    const knoten = [];
    const eltern = [];
    const ereignisAm = [];
    const startNrAm = [];
    const bekannt = new Map();
    let kopf = 0;
    let gestartet = false;
    const d = {
      knoten: knoten,
      status: null,
      weg: function (idx, e) {
        const ablauf = [];
        let k = idx;
        while (eltern[k] !== -1) {
          ablauf.push(ereignisAm[k]);
          k = eltern[k];
        }
        ablauf.reverse();
        if (e !== undefined) ablauf.push(e);
        return { startNr: startNrAm[k], start: knoten[k], ablauf: ablauf };
      },
    };

    // Legt k an, wenn neu; liefert dessen Nummer, sonst -1. Setzt den Status, wenn die Grenze überschritten ist.
    function lege(k, vater, e, startNr) {
      const sl = aufgabe.schluessel(k);
      if (bekannt.has(sl)) return -1;
      bekannt.set(sl, knoten.length);
      knoten.push(k);
      eltern.push(vater);
      ereignisAm.push(e);
      startNrAm.push(startNr);
      if (knoten.length > grenze) d.status = 'grenze';
      return knoten.length - 1;
    }

    function starte() {
      gestartet = true;
      const starts = aufgabe.starts();
      for (let nr = 0; nr < starts.length && d.status === null; nr++) {
        const k = starts[nr];
        if (k === null) {
          d.status = aufgabe.beiStart(d, null, nr, -1) || d.status;
          continue;
        }
        const idx = lege(k, -1, null, nr);
        if (idx >= 0 && d.status !== 'grenze') d.status = aufgabe.beiStart(d, k, nr, idx) || d.status;
      }
    }

    function erweitere() {
      const idx = kopf;
      kopf++;
      const k = knoten[idx];
      const liste = aufgabe.ereignisse(k);
      for (let i = 0; i < liste.length && d.status === null; i++) {
        const e = liste[i];
        const folge = aufgabe.schritt(k, e);
        const halt = aufgabe.beiSchritt(d, idx, e, folge);
        if (halt) {
          d.status = halt;
          return;
        }
        if (folge !== null) lege(folge, idx, e, -1);
      }
    }

    // halt() wird vor jedem Schritt gefragt; die Suche ist fertig, wenn ein Status gesetzt ist oder nichts
    // mehr zu erweitern bleibt.
    d.laufe = function (halt) {
      if (!gestartet) starte();
      while (d.status === null && kopf < knoten.length) {
        if (halt()) return false;
        erweitere();
      }
      if (d.status === null) d.status = 'fertig';
      return true;
    };
    d.anzahl = function () { return knoten.length; };
    return d;
  }

  // Die beiden Arten, eine Suche in Scheiben zu laufen, für beide Suchen gleich.
  function mitScheiben(suche, d) {
    suche.laufe = function (bisMs, jetzt) {
      if (suche.fertig) return true;
      const ende = typeof jetzt === 'function' && typeof bisMs === 'number';
      suche.fertig = d.laufe(function () { return ende && jetzt() >= bisMs; });
      return suche.fertig;
    };
    suche.laufeSchritte = function (anzahl) {
      if (suche.fertig) return true;
      let rest = anzahl;
      suche.fertig = d.laufe(function () {
        if (rest <= 0) return true;
        rest--;
        return false;
      });
      return suche.fertig;
    };
    suche.fertig = false;
    return suche;
  }

  function nullen(n) {
    const v = [];
    for (let i = 0; i < n; i++) v.push(0);
    return v;
  }

  /** Eine Suche, ob die Prüfungen auf allen erreichbaren Schritten der Maschine gelten. */
  function erkunde(maschine, pruefungen, grenze) {
    const stand = pruefungen.map(function (p) {
      if (p.art !== 'immer' && p.art !== 'erreichbar') throw new Error('Unbekannte Art der Prüfung: ' + p.art);
      return { art: p.art, pruefe: p.pruefe, erfuellt: null, spur: null };
    });
    let schwingt = null;
    // Die Beobachtung des Knotens, der gerade erweitert wird, wird einmal für alle seine Schritte gebildet.
    let vaterNr = -1;
    let vaterBeobachtung = null;

    // Beurteilt einen Schritt; die Spur wird nur bei einem Treffer gebildet.
    function beurteile(d, vorher, nachher, vaterIdx, e) {
      for (let i = 0; i < stand.length; i++) {
        const s = stand[i];
        if (s.erfuellt !== null) continue;
        const ok = s.pruefe(vorher, nachher, e);
        if (s.art === 'immer' && !ok) {
          s.erfuellt = false;
          s.spur = e === null ? d.weg(vaterIdx) : d.weg(vaterIdx, e);
        } else if (s.art === 'erreichbar' && ok) {
          s.erfuellt = true;
          s.spur = e === null ? d.weg(vaterIdx) : d.weg(vaterIdx, e);
        }
      }
    }

    const d = breitensuche({
      starts: function () { return maschine.starts(); },
      schluessel: function (z) { return maschine.schluessel(z); },
      ereignisse: function (z) { return maschine.moegliche(z); },
      schritt: function (z, e) { return maschine.schritt(z, e); },
      beiStart: function (dd, z, nr, idx) {
        if (z === null) {
          schwingt = { startNr: nr, start: null, ablauf: [] };
          return 'schwingt';
        }
        const nachher = maschine.beobachte(z);
        beurteile(dd, nullen(nachher.length), nachher, idx, null);
        return null;
      },
      beiSchritt: function (dd, idx, e, folge) {
        if (folge === null) {
          schwingt = dd.weg(idx, e);
          return 'schwingt';
        }
        const nachher = maschine.beobachte(folge);
        if (vaterNr !== idx) {
          vaterNr = idx;
          vaterBeobachtung = maschine.beobachte(dd.knoten[idx]);
        }
        beurteile(dd, vaterBeobachtung, nachher, idx, e);
        return null;
      },
    }, grenze);

    const suche = mitScheiben({}, d);
    Object.defineProperty(suche, 'ergebnis', {
      get: function () {
        if (!suche.fertig) return null;
        const offen = d.status === 'fertig';
        return {
          status: d.status,
          zustaende: d.anzahl(),
          schwingt: schwingt,
          pruefungen: stand.map(function (s) {
            let erfuellt = s.erfuellt;
            if (erfuellt === null && offen) erfuellt = s.art === 'immer';
            return { art: s.art, erfuellt: erfuellt, spur: s.spur };
          }),
        };
      },
    });
    return suche;
  }

  /** Produktsuche: Verhalten zweier Maschinen über denselben Quellen vergleichen. */
  function vergleiche(a, b, grenze) {
    if (kanonisch(a.quellen) !== kanonisch(b.quellen)) throw new Error('Die Maschinen haben nicht dieselben Quellen.');
    let unterschied = null;

    function gleich(x, y) {
      if (x === null || y === null) return x === y;
      if (x.length !== y.length) return false;
      for (let i = 0; i < x.length; i++) if (x[i] !== y[i]) return false;
      return true;
    }
    function beobachtung(m, z) { return z === null ? null : m.beobachte(z); }
    function spurZu(dd, idx, e) {
      const s = e === undefined ? dd.weg(idx) : dd.weg(idx, e);
      return {
        startNr: s.startNr,
        startA: s.start.a,
        startB: s.start.b,
        ablauf: s.ablauf.map(function (x) { return x.e; }),
      };
    }
    function pruefeUnterschied(dd, idx, e, paar, spur) {
      const oa = beobachtung(a, paar.a);
      const ob = beobachtung(b, paar.b);
      if (gleich(oa, ob)) return null;
      unterschied = { spur: spur, beobachtungA: oa, beobachtungB: ob };
      return 'verschieden';
    }

    const d = breitensuche({
      starts: function () {
        const sa = a.starts();
        const sb = b.starts();
        if (sa.length !== sb.length) throw new Error('Die Maschinen haben nicht gleich viele Startzustände.');
        return sa.map(function (z, i) { return { a: z, b: sb[i] }; });
      },
      // Ein Teil null (schwingt) bekommt einen eigenen Schlüssel; solche Paare werden nicht weiter erweitert.
      schluessel: function (p) {
        return (p.a === null ? '~' : '=' + a.schluessel(p.a)) + '|' + (p.b === null ? '~' : '=' + b.schluessel(p.b));
      },
      ereignisse: function (p) {
        if (p.a === null || p.b === null) return [];
        const aus = [];
        const gesehen = {};
        const la = a.moegliche(p.a);
        const lb = b.moegliche(p.b);
        const inB = {};
        lb.forEach(function (e) { inB[kanonisch(e)] = true; });
        la.forEach(function (e) {
          const k = kanonisch(e);
          gesehen[k] = true;
          aus.push({ e: e, inA: true, inB: inB[k] === true });
        });
        lb.forEach(function (e) {
          if (gesehen[kanonisch(e)] !== true) aus.push({ e: e, inA: false, inB: true });
        });
        return aus;
      },
      schritt: function (p, x) {
        return {
          a: x.inA ? a.schritt(p.a, x.e) : p.a,
          b: x.inB ? b.schritt(p.b, x.e) : p.b,
        };
      },
      beiStart: function (dd, p, nr, idx) {
        // Schwingt das Einschalten einer Maschine, ist nur ihr Teil des Paars null (siehe beobachtung).
        const spur = { startNr: nr, startA: p.a, startB: p.b, ablauf: [] };
        return pruefeUnterschied(dd, idx, undefined, p, spur);
      },
      beiSchritt: function (dd, idx, x, folge) {
        return pruefeUnterschied(dd, idx, x, folge, spurZu(dd, idx, x));
      },
    }, grenze);

    const suche = mitScheiben({}, d);
    Object.defineProperty(suche, 'ergebnis', {
      get: function () {
        if (!suche.fertig) return null;
        if (unterschied !== null) {
          return {
            ergebnis: 'verschieden',
            zustaende: d.anzahl(),
            spur: unterschied.spur,
            beobachtungA: unterschied.beobachtungA,
            beobachtungB: unterschied.beobachtungB,
          };
        }
        return {
          ergebnis: d.status === 'fertig' ? 'gleich' : 'unbestimmt',
          zustaende: d.anzahl(),
          spur: null,
          beobachtungA: null,
          beobachtungB: null,
        };
      },
    });
    return suche;
  }

  return { erkunde: erkunde, vergleiche: vergleiche, kanonisch: kanonisch };
});
