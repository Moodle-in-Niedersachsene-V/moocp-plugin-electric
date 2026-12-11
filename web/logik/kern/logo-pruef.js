/*
 * JS-Prüfkern: dieselbe Bewertung wie lk_bewerte in kern/logo-kern.mac, damit
 * eine Aufgabe auch dort laufen kann, wo es kein Maxima gibt (unbewertete
 * Übung auf einer Moodle-Textseite: der Browser bewertet selbst).
 *
 * Maxima bleibt maßgeblich für STACK. Dies ist eine zweite Umsetzung, und
 * test/pruefkern.test.js beweist, dass beide für jede Aufgabe und jede Antwort
 * bitgleich dasselbe liefern (Ergebnis, Reihenfolge der Startzustände,
 * Breitensuche, erste Verletzung je Anforderung, Abläufe, Zahl der Zustände).
 * Wer eine Regel im Maxima-Kern ändert, ändert sie hier genauso.
 *
 * Läuft unverändert in Node (require) und im Browser (window.LogoPruef; dort
 * muss kern/logo-sim.js vorher geladen sein).
 *
 *   aufgabeDaten(aufgabe) → daten       Gegenstück zum ersten Argument von lk_bewerte
 *   bewerteListe(daten, antwort)        Port von lk_bewerte; antwort = [bl, aus] (Zahlenliste
 *                                       wie LogoSim.antwortListe sie liefert), Ergebnis false
 *                                       oder [punkte, [[erfuellt, erreicht, start, ablauf], …], zustaende]
 *   bericht(aufgabe, schaltung[, daten]) → Bericht wie Bericht in lib/features/logik/domain/bericht.dart, mit diesem Kern
 *   berichtAus(aufgabe, netz, ergebnis, ms) → Bericht aus einem Ergebnis (gleich für beide Kerne)
 *   gegenbeispielText(aufgabe, netz, start, ablauf) → Zeilen des nachgespielten Gegenbeispiels
 *
 * daten = { art, nAus, anf, grenze }
 *   art      je Eingang 0 Taster Schließer, 1 Taster Öffner, 2 Schalter
 *   nAus     Zahl der Ausgänge der Aufgabe
 *   anf      je Anforderung { typ (1 immer, 2 erreichbar), f, punkte, voraus }
 *              f(betV, ausV, betN, ausN) → true/false mit derselben Bedeutung wie das
 *              Lambda in Maxima: betV/betN „betätigt“ je Eingang (0/1) vor/nach dem Schritt,
 *              ausV/ausN die Ausgänge in Aufgabenreihenfolge vor/nach dem Schritt;
 *              voraus = Indizes (ab 0, anders als in Maxima) in anf
 *   grenze   größte erlaubte Zustandszahl (wie lk_grenze; nur Tests ändern sie)
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik(require('./logo-sim.js'));
  else wurzel.LogoPruef = fabrik(wurzel.LogoSim);
})(typeof self !== 'undefined' ? self : this, function (LogoSim) {
  'use strict';

  if (!LogoSim) throw new Error('LogoPruef: LogoSim (kern/logo-sim.js) muss vorher geladen sein.');

  /** Eingänge je Bausteintyp 1..8 (AND, NAND, OR, NOR, XOR, NOT, RS, Q), wie lk_ne. */
  const NE = [4, 4, 4, 4, 2, 1, 2, 1];
  /** Höchstzahl untersuchter Zustände, wie lk_grenze. */
  const GRENZE = 100000;
  const MAX_PINS = 4;

  const jetzt = typeof performance !== 'undefined' && performance.now ? () => performance.now() : () => Date.now();

  // ------------------------------------------------------------------
  // Aufgabe → Daten
  // ------------------------------------------------------------------
  /**
   * Ausdrucksbaum (LogoSim.parse) → Prädikat f(betV, ausV, betN, ausN).
   * Gleiche Bedeutung wie ausdruck() in lib/features/logik/data/maxima_uebersetzung.dart: Eingänge stehen für
   * „betätigt“, Ausgänge für ihren Wert; vorher = V, nachher = N.
   */
  function praedikat(baum) {
    const lies = (v, nachher) => {
      const i = v.art === 'e' ? v.i : v.k;
      if (v.art === 'e') return nachher ? (bV, aV, bN) => bN[i] : (bV) => bV[i];
      return nachher ? (bV, aV, bN, aN) => aN[i] : (bV, aV) => aV[i];
    };
    switch (baum.op) {
      case 'konst': { const w = !!baum.w; return () => w; }
      case 'var': { const g = lies(baum.v, true); return (a, b, c, d) => g(a, b, c, d) === 1; }
      case 'vorher': { const g = lies(baum.v, false); return (a, b, c, d) => g(a, b, c, d) === 1; }
      case 'steigt': {
        const v = lies(baum.v, false);
        const n = lies(baum.v, true);
        return (a, b, c, d) => v(a, b, c, d) === 0 && n(a, b, c, d) === 1;
      }
      case 'faellt': {
        const v = lies(baum.v, false);
        const n = lies(baum.v, true);
        return (a, b, c, d) => v(a, b, c, d) === 1 && n(a, b, c, d) === 0;
      }
      case 'nicht': { const x = praedikat(baum.x); return (a, b, c, d) => !x(a, b, c, d); }
      case 'und': {
        const l = praedikat(baum.l);
        const r = praedikat(baum.r);
        return (a, b, c, d) => l(a, b, c, d) && r(a, b, c, d);
      }
      case 'oder': {
        const l = praedikat(baum.l);
        const r = praedikat(baum.r);
        return (a, b, c, d) => l(a, b, c, d) || r(a, b, c, d);
      }
      case '->': {
        const l = praedikat(baum.l);
        const r = praedikat(baum.r);
        return (a, b, c, d) => !l(a, b, c, d) || r(a, b, c, d);
      }
    }
    throw new Error('Unbekannter Knoten ' + baum.op);
  }

  /** Aufgabe → daten (siehe Kopf); wirft bei unbekannter Art oder Voraussetzung wie aufgabeZuMaxima. */
  function aufgabeDaten(aufgabe) {
    const namen = LogoSim.namensraum(aufgabe);
    const anf = aufgabe.anforderungen || [];
    const index = new Map(anf.map((a, k) => [a.id, k]));
    const art = (aufgabe.eingaenge || []).map((e) => {
      if (!(e.art in LogoSim.ARTEN)) throw new Error(`Eingang ${e.id}: unbekannte Art ${e.art}`);
      return LogoSim.ARTEN[e.art];
    });
    const liste = anf.map((a) => {
      const typ = a.art === 'immer' ? 1 : a.art === 'erreichbar' ? 2 : null;
      if (!typ) throw new Error(`Anforderung ${a.id}: unbekannte Art ${a.art}`);
      const voraus = (a.setzt_voraus || []).map((v) => {
        if (!index.has(v)) throw new Error(`Anforderung ${a.id}: unbekannte Voraussetzung ${v}`);
        return index.get(v);
      });
      return { typ, f: praedikat(LogoSim.parse(a.ausdruck, namen)), punkte: a.punkte || 0, voraus };
    });
    return { art, nAus: (aufgabe.ausgaenge || []).length, anf: liste, grenze: GRENZE };
  }

  // ------------------------------------------------------------------
  // Port von lk_bewerte
  // ------------------------------------------------------------------
  /**
   * Gültigkeit der Zahlenliste, Wort für Wort wie lk_gueltig: Typen 1..8, Länge je
   * Typ, Quellen von -n bis m, Negationsmaske unter 2^(1+K), Ausgangsliste der
   * richtigen Länge mit Bausteinnummern. Zahlen müssen ganze Zahlen sein.
   */
  function gueltig(art, nAus, bl, aus) {
    if (!(Array.isArray(bl) && Array.isArray(aus))) return false;
    const m = bl.length;
    const n = art.length;
    for (const b of bl) {
      if (!(Array.isArray(b) && b.length >= 1 && Number.isInteger(b[0]) && b[0] >= 1 && b[0] <= 8)) return false;
      const k0 = NE[b[0] - 1];
      if (b.length !== 2 + k0) return false;
      const neg = b[b.length - 1];
      if (!(Number.isInteger(neg) && neg >= 0 && neg < 2 ** (1 + k0))) return false;
      for (let k = 1; k <= k0; k++) if (!(Number.isInteger(b[k]) && b[k] >= -n && b[k] <= m)) return false;
    }
    if (aus.length !== nAus) return false;
    for (const j of aus) if (!(Number.isInteger(j) && j >= 1 && j <= m)) return false;
    return true;
  }

  /**
   * Hülle der Voraussetzungen von k (lk_huelle): alle direkt oder über andere
   * vorausgesetzten Anforderungen; Kreise sind erlaubt.
   */
  function huelle(k, voraus) {
    const h = new Set();
    const offen = voraus[k].slice();
    while (offen.length) {
      const v = offen.shift();
      if (!h.has(v)) { h.add(v); offen.push(...voraus[v]); }
    }
    return [...h];
  }

  /** Angerechnet (lk_ang): erfüllt, und jede Anforderung in der Hülle der Voraussetzungen ist erfüllt. */
  function angerechnet(k, erfl, anf) {
    return erfl[k] === 1 && huelle(k, anf.map((a) => a.voraus)).every((v) => erfl[v] === 1);
  }

  /** Eingänge (ab 1), die in der Stellung p auf 1 stehen (lk_ein). */
  function ein(p, n) {
    const l = [];
    for (let i = 0; i < n; i++) if (p[i] === 1) l.push(i + 1);
    return l;
  }

  /**
   * Bewertet eine Antwort [bl, aus] gegen daten; Ergebnisformat wie lk_bewerte.
   * Die Nummern im Kommentar „lk_…“ verweisen auf die entsprechende Stelle im Maxima-Kern.
   * Innen zählt alles ab 0 (Eingänge, Bausteine); nach außen (start, ablauf) ab 1 wie in Maxima.
   */
  function bewerteListe(daten, antwort) {
    const { art, nAus, anf } = daten;
    const grenze = daten.grenze === undefined ? GRENZE : daten.grenze;
    if (!(Array.isArray(antwort) && antwort.length === 2)) return false;
    const bl = antwort[0];
    const aus = antwort[1];
    if (!gueltig(art, nAus, bl, aus)) return false;
    const n = art.length;
    const m = bl.length;
    const na = anf.length;

    // lk_intern / lk_startwerte: Bausteine in flachen Feldern, je Baustein bis zu 4 Pins.
    const typ = new Uint8Array(m);
    const kEin = new Uint8Array(m);
    const offen = new Uint8Array(m);          // lk_offen: Wert eines unbeschalteten Eingangs
    const quelle = new Int32Array(m * MAX_PINS); // 0 unbeschaltet, -i Eingang i, j Baustein j (ab 1)
    const negE = new Uint8Array(m * MAX_PINS);
    const negA = new Uint8Array(m);
    for (let j = 0; j < m; j++) {
      const b = bl[j];
      const k0 = NE[b[0] - 1];
      typ[j] = b[0];
      kEin[j] = k0;
      offen[j] = b[0] === 1 || b[0] === 2 ? 1 : 0;
      for (let k = 0; k < k0; k++) {
        quelle[j * MAX_PINS + k] = b[k + 1];
        negE[j * MAX_PINS + k] = (b[k0 + 1] >> k) & 1;
      }
      negA[j] = (b[k0 + 1] >> k0) & 1;
    }
    const oe = art.map((a) => (a === 1 ? 1 : 0)); // lk_oe: Taster-Öffner liefern 1 in Ruhestellung
    const ausIdx = aus.map((j) => j - 1);

    // lk_verbraucher: vb[j] = aufsteigend, wer Baustein j liest; ve[i] = wer Eingang i liest.
    const vb = Array.from({ length: m }, () => []);
    const ve = Array.from({ length: n }, () => []);
    for (let c = 0; c < m; c++) {
      for (let k = 0; k < kEin[c]; k++) {
        const q = quelle[c * MAX_PINS + k];
        const liste = q > 0 ? vb[q - 1] : q < 0 ? ve[-q - 1] : null;
        if (liste && liste[liste.length - 1] !== c) liste.push(c);
      }
    }

    /**
     * lk_f / lk_fneg: neuer Ausgang von Baustein j. Negierte Eingänge kehren den
     * ankommenden Wert um (auch den offenen), ein negierter Ausgang den Ausgang;
     * der gespeicherte RS-Zustand ist w[j] ^ negA[j].
     */
    function rechne(j, w, sig) {
      const b = j * MAX_PINS;
      const k0 = kEin[j];
      let summe = 0;
      let e0 = 0;
      let e1 = 0;
      for (let k = 0; k < k0; k++) {
        const q = quelle[b + k];
        const v = (q === 0 ? offen[j] : q < 0 ? sig[-q - 1] : w[q - 1]) ^ negE[b + k];
        summe += v;
        if (k === 0) e0 = v;
        else if (k === 1) e1 = v;
      }
      let r;
      switch (typ[j]) {
        case 1: r = summe === k0 ? 1 : 0; break;
        case 2: r = summe === k0 ? 0 : 1; break;
        case 3: r = summe > 0 ? 1 : 0; break;
        case 4: r = summe > 0 ? 0 : 1; break;
        case 5: r = e0 !== e1 ? 1 : 0; break;
        case 6: r = 1 - e0; break;
        case 7: r = e1 === 1 ? 0 : e0 === 1 ? 1 : w[j] ^ negA[j]; break; // Rücksetzen hat Vorrang
        default: r = e0;
      }
      return r ^ negA[j];
    }

    /**
     * lk_einschwingen: Bausteine in Listenreihenfolge durchrechnen, bis ein Durchlauf
     * nichts ändert; jeder Baustein sieht die aktuellsten Werte. Ohne ruhigen
     * Durchlauf in 2m+4 Durchläufen schwingt die Schaltung (false). Wie im Maxima-Kern
     * werden nur „schmutzige“ Bausteine gerechnet (Quelle seit der letzten Auswertung
     * geändert): `jetzt` = in diesem Durchlauf noch dran (Verbraucher hinter j),
     * `spaeter` = im nächsten Durchlauf (Verbraucher vor oder gleich j). Das Ergebnis
     * ist bitgleich mit dem vollen Durchrechnen. w wird an Ort und Stelle geändert.
     */
    const jetztDran = new Uint8Array(m);
    const spaeter = new Uint8Array(m);
    const grenzeDurchlaeufe = 2 * m + 4;
    function einschwingen(w, sig, anfangs) {
      jetztDran.fill(0);
      spaeter.fill(0);
      for (let x = 0; x < anfangs.length; x++) jetztDran[anfangs[x]] = 1;
      for (let z = 0; z < grenzeDurchlaeufe; z++) {
        let geaendert = false;
        for (let j = 0; j < m; j++) {
          if (!jetztDran[j]) continue;
          jetztDran[j] = 0;
          const neu = rechne(j, w, sig);
          if (neu !== w[j]) {
            w[j] = neu;
            geaendert = true;
            const v = vb[j];
            for (let x = 0; x < v.length; x++) {
              if (v[x] > j) jetztDran[v[x]] = 1;
              else spaeter[v[x]] = 1;
            }
          }
        }
        if (!geaendert) return true;
        jetztDran.set(spaeter);
        spaeter.fill(0);
      }
      return false;
    }
    const alle = Array.from({ length: m }, (_, j) => j);

    // lk_startstellungen: Taster 0, Schalter in jeder Kombination, aufsteigend (Schalter 1 = niedrigstes Bit).
    const schalter = [];
    art.forEach((a, i) => { if (a === 2) schalter.push(i); });
    const nStart = 2 ** schalter.length;

    const sig = new Uint8Array(n);
    const setzeSignale = (p) => { for (let i = 0; i < n; i++) sig[i] = p[i] ^ oe[i]; };

    // Startzustände einschwingen; schwingt einer, ist nichts prüfbar: 0 Punkte (der Rest wird nicht mehr gerechnet).
    const wurzeln = [];
    let instab = null; // [start, ablauf]
    for (let k = 0; k < nStart && instab === null; k++) {
      const p0 = new Uint8Array(n);
      schalter.forEach((pos, j) => { p0[pos] = Math.floor(k / 2 ** j) % 2; });
      const w0 = Uint8Array.from(negA);
      setzeSignale(p0);
      if (!einschwingen(w0, sig, alle)) instab = [ein(p0, n), []];
      else wurzeln.push({ p0, w0 });
    }
    if (instab !== null) {
      return [0, [[0, 0, instab[0], []]].concat(anf.map(() => [1, 0, [], []])), 0];
    }

    // Zustände: Vektor aus den n Eingangsstellungen und den m Bausteinwerten; die Schlüssel packen 15 Bit je Zeichen.
    const laenge = n + m;
    const zustaende = [];
    const eltern = [];
    const eingangAm = [];
    const wertAm = [];
    const bekannt = new Map();
    const schluessel = (v) => {
      let s = '';
      for (let a = 0; a < laenge; a += 15) {
        let c = 0;
        for (let x = a, ende = Math.min(a + 15, laenge); x < ende; x++) c = c * 2 + v[x];
        s += String.fromCharCode(c);
      }
      return s;
    };
    const neuerZustand = (v, vater, i, b) => {
      bekannt.set(schluessel(v), zustaende.length);
      zustaende.push(v);
      eltern.push(vater);
      eingangAm.push(i);
      wertAm.push(b);
      return zustaende.length - 1;
    };
    /** lk_weg: [start, schritte] vom Startzustand bis zu Zustand idx. */
    const weg = (idx) => {
      const schritte = [];
      let k = idx;
      while (eltern[k] !== -1) { schritte.push([eingangAm[k], wertAm[k]]); k = eltern[k]; }
      return [ein(zustaende[k], n), schritte.reverse()];
    };

    const aus0 = new Uint8Array(nAus);
    const werteAus = (w, ziel) => { for (let k = 0; k < nAus; k++) ziel[k] = w[ausIdx[k]]; return ziel; };
    const nullen = new Uint8Array(nAus);

    // verl[k]: null = bisher nicht verletzt, sonst [start, ablauf] bis zum Fehler.
    const verl = new Array(na).fill(null);
    const gef = new Array(na).fill(false);

    // Startzustände anlegen und prüfen. Das Einschalten ist ein Schritt aus „Anlage aus“: vorher sind alle Ausgänge 0.
    let ebene = [];
    for (const { p0, w0 } of wurzeln) {
      const v = new Uint8Array(laenge);
      v.set(p0);
      v.set(w0, n);
      const idx = neuerZustand(v, -1, 0, 0);
      werteAus(w0, aus0);
      for (let k = 0; k < na; k++) {
        if (anf[k].typ === 1 && verl[k] === null && !anf[k].f(p0, nullen, p0, aus0)) verl[k] = [ein(p0, n), []];
        if (anf[k].typ === 2 && !gef[k] && anf[k].f(p0, aus0, p0, aus0)) gef[k] = true;
      }
      ebene.push(idx);
    }
    let anzahl = ebene.length;
    if (anzahl > grenze) return false;

    // Breitensuche Ebene für Ebene (Reihenfolge der Ebene = Reihenfolge der Entdeckung wie in Maxima).
    const arbeit = new Uint8Array(laenge);
    const arbeitP = arbeit.subarray(0, n);
    const arbeitW = arbeit.subarray(n);
    const ausV = new Uint8Array(nAus);
    const ausN = new Uint8Array(nAus);
    while (ebene.length > 0) {
      const naechste = [];
      for (const idx of ebene) {
        const z = zustaende[idx];
        const p = z.subarray(0, n);
        werteAus(z.subarray(n), ausV);
        for (let i = 0; i < n; i++) {
          arbeit.set(z);
          arbeit[i] ^= 1;
          setzeSignale(arbeitP);
          if (!einschwingen(arbeitW, sig, ve[i])) {
            // Schwingt: die Erkundung endet hier, nichts weiter wird gerechnet.
            const [start, schritte] = weg(idx);
            instab = [start, schritte.concat([[i + 1, arbeitP[i]]])];
            break;
          }
          werteAus(arbeitW, ausN);
          for (let k = 0; k < na; k++) {
            if (anf[k].typ === 1 && verl[k] === null && !anf[k].f(p, ausV, arbeitP, ausN)) {
              const [start, schritte] = weg(idx);
              verl[k] = [start, schritte.concat([[i + 1, arbeitP[i]]])];
            }
          }
          const sl = schluessel(arbeit);
          if (!bekannt.has(sl)) {
            const nr = neuerZustand(arbeit.slice(), idx, i + 1, arbeitP[i]);
            anzahl++;
            if (anzahl > grenze) return false;
            for (let k = 0; k < na; k++) {
              if (anf[k].typ === 2 && !gef[k] && anf[k].f(arbeitP, ausN, arbeitP, ausN)) gef[k] = true;
            }
            naechste.push(nr);
          }
        }
        if (instab !== null) break;
      }
      ebene = instab !== null ? [] : naechste;
    }

    // Bewerten: Voraussetzungen und Schwingen (schwingt die Schaltung, zählt nichts).
    const schwingt = instab !== null;
    const erfl = anf.map((a, k) => (a.typ === 1 ? (verl[k] === null ? 1 : 0) : (gef[k] ? 1 : 0)));
    const erg = anf.map((a, k) => [
      erfl[k],
      !schwingt && angerechnet(k, erfl, anf) ? a.punkte : 0,
      a.typ === 1 && verl[k] !== null ? verl[k][0] : [],
      a.typ === 1 && verl[k] !== null ? verl[k][1] : [],
    ]);
    let punkte = erg.reduce((s, e) => s + e[1], 0);
    return [punkte, [schwingt ? [0, 0, instab[0], instab[1]] : [1, 0, [], []]].concat(erg), anzahl];
  }

  // ------------------------------------------------------------------
  // Bericht (gemeinsam für den Maxima- und den JS-Kern)
  // ------------------------------------------------------------------
  const STABIL = { id: 'stabil', text: 'Die Schaltung schwingt nicht (kein Ausgang schaltet ständig hin und her).', punkte: 0 };

  function geraet(e) { return e.name || e.id; }

  function ausgabeText(aufgabe, z) {
    return aufgabe.ausgaenge.map((a, k) => `${a.name || a.id}=${z.aus[k]}`).join(' ');
  }

  function schrittWort(e, ein) {
    if (e.art === 'schalter') return ein ? 'einschalten' : 'ausschalten';
    return ein ? 'betätigen' : 'loslassen';
  }

  /**
   * Spielt start und ablauf mit der Simulation nach und beschreibt jeden
   * Schritt. Der erste Eintrag ist das Einschalten.
   */
  function gegenbeispielText(aufgabe, netz, start, ablauf) {
    let z = LogoSim.einschalten(netz, start);
    const eingeschaltet = start.map((i) => geraet(aufgabe.eingaenge[i - 1]));
    const folge = (s) => (s.stabil ? ausgabeText(aufgabe, s) : 'Schaltung schwingt');
    const texte = [`Einschalten${eingeschaltet.length ? ` (${eingeschaltet.join(', ')} steht auf Ein)` : ''} → ${folge(z)}`];
    for (const [i, b] of ablauf) {
      z = LogoSim.schritt(netz, z, i);
      texte.push(`${geraet(aufgabe.eingaenge[i - 1])} ${schrittWort(aufgabe.eingaenge[i - 1], b)} → ${folge(z)}`);
    }
    return texte;
  }

  /**
   * Bericht zu einer Schaltung aus dem Ergebnis eines Prüfkerns (lk_bewerte oder
   * bewerteListe). netz = LogoSim.uebersetze(aufgabe, schaltung); bei Fehlern im
   * Netz gibt es kein Ergebnis (null). ms = Rechenzeit des Prüfkerns.
   * bericht = { gueltig, fehler, punkte, hoechstpunkte, schwingt, zustaende, ms,
   *   ergebnisse: [{ id, text, punkte, erfuellt, erreicht,
   *                  nicht_angerechnet, grund,             // erfüllt, aber 0 Punkte
   *                  start, ablauf, gegenbeispiel }] }      // nur bei verletzter Anforderung
   * ergebnisse[0] ist die eingebaute Anforderung „stabil“ (schwingt nicht, 0 Punkte).
   */
  function berichtAus(aufgabe, netz, ergebnis, ms) {
    const anf = aufgabe.anforderungen || [];
    const hoechstpunkte = anf.reduce((s, a) => s + (a.punkte || 0), 0);
    const leer = { gueltig: false, fehler: netz.fehler, ergebnisse: [], punkte: 0, hoechstpunkte, schwingt: false, zustaende: 0, ms: 0 };
    if (netz.fehler.length) return leer;
    if (ergebnis === false) return { ...leer, fehler: ['Prüfkern: Schaltung ungültig oder zu groß.'], ms };
    const [punkte, liste, zustaende] = ergebnis;
    const schwingt = liste[0][0] === 0;
    const ergebnisse = [STABIL].concat(anf.map((a) => ({ id: a.id, text: a.text, punkte: a.punkte || 0 }))).map((basis, k) => {
      const [erf, erreicht, start, ablauf] = liste[k];
      const r = { ...basis, erfuellt: erf === 1, erreicht };
      if (erf === 0 && (k === 0 || anf[k - 1].art === 'immer')) {
        Object.assign(r, { start, ablauf, gegenbeispiel: gegenbeispielText(aufgabe, netz, start, ablauf) });
        if (k === 0) {
          // Schwingen: den Ablauf nachspielen und die Bausteine nennen, die
          // ständig hin- und herschalten (Ids, im Editor markierbar).
          let z = LogoSim.einschalten(netz, start);
          for (const [i] of ablauf) if (z.stabil) z = LogoSim.schritt(netz, z, i);
          r.schwingend = z.schwinger.filter((id, n, alle) => alle.indexOf(id) === n);
          r.text = 'Keine Bewertung möglich: Die Schaltung schwingt. ' + (r.schwingend.length
            ? `${r.schwingend.join(', ')} ${r.schwingend.length === 1 ? 'schaltet' : 'schalten'} ständig hin und her (Rückkopplung).`
            : 'Ein Ausgang schaltet ständig hin und her.');
        }
      }
      if (r.erfuellt && erreicht === 0 && r.punkte > 0) {
        r.nicht_angerechnet = true;
        if (schwingt) r.grund = 'Die Schaltung schwingt, deshalb ist nichts sicher prüfbar.';
        else {
          // Den Grund mit der Anforderung nennen, an der es scheitert: die erste
          // nicht erfüllte in der Hülle der Voraussetzungen.
          const index = new Map(anf.map((a, i) => [a.id, i]));
          const voraus = anf.map((a) => (a.setzt_voraus || []).map((v) => index.get(v)));
          const fehlend = huelle(k - 1, voraus).filter((v) => liste[v + 1][0] === 0).sort((x, y) => x - y)[0];
          r.grund = fehlend === undefined ? 'Voraussetzung fehlt' : `„${anf[fehlend].text}“ ist nicht erfüllt.`;
          if (fehlend !== undefined) r.grund_id = anf[fehlend].id;
        }
      }
      return r;
    });
    return {
      gueltig: true, fehler: [], punkte, hoechstpunkte, zustaende, ms,
      schwingt,
      ergebnisse,
    };
  }

  /**
   * Bericht zu einer Schaltung, bewertet mit dem JS-Kern. `daten` (aus aufgabeDaten)
   * darf für mehrere Schaltungen derselben Aufgabe wiederverwendet werden.
   * ms misst nur bewerteListe, wie in Maxima nur lk_bewerte.
   */
  function bericht(aufgabe, schaltung, daten) {
    const netz = LogoSim.uebersetze(aufgabe, schaltung);
    if (netz.fehler.length) return berichtAus(aufgabe, netz, null, 0);
    const d = daten || aufgabeDaten(aufgabe);
    const antwort = LogoSim.antwortAusNetz(netz);
    const t0 = jetzt();
    const ergebnis = bewerteListe(d, antwort);
    return berichtAus(aufgabe, netz, ergebnis, Math.round(jetzt() - t0));
  }

  return { GRENZE, aufgabeDaten, bewerteListe, bericht, berichtAus, gegenbeispielText, STABIL };
});
