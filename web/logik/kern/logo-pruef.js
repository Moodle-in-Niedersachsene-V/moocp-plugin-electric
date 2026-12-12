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
 *   bewerteListe(daten, antwort)        Port von lk_bewerte; antwort = [bl, aus] oder [bl, aus, hinweis]
 *                                       (Zahlenliste wie LogoSim.antwortListe sie liefert, der Hinweis ist
 *                                       eine Korrektur, siehe unten), Ergebnis false oder
 *                                       [punkte, [[erfuellt, erreicht, start, ablauf], …], zustaende] und mit
 *                                       wirksamem Hinweis [.., [hinweis, ort, zaehlt, dank, punkteOhne]]
 *   sucher(daten, antwort)              sucht die beste Ein-Schritt-Korrektur (weiter(ms), hinweis());
 *   sucheKorrektur(daten, antwort)      dasselbe in einem Zug: der Hinweis oder null
 *   bericht(aufgabe, schaltung[, daten, vorgabe, fremde]) → Bericht wie Bericht in lib/features/logik/domain/bericht.dart, mit diesem Kern
 *   berichtAus(aufgabe, netz, ergebnis, ms) → Bericht aus einem Ergebnis (gleich für beide Kerne)
 *   gegenbeispielText(aufgabe, netz, start, ablauf) → Zeilen des nachgespielten Gegenbeispiels
 *   Die Probelösungen („Bewertung prüfen“) stehen in kern/logo-probe.js, das LogoPruef erweitert.
 *
 * daten = { art, nAus, anf, grenze }
 *   art      je Eingang 0 Taster Schließer, 1 Taster Öffner, 2 Schalter
 *   nAus     Zahl der Ausgänge der Aufgabe
 *   anf      je Anforderung { typ (1 immer, 2 erreichbar), f, bed, punkte, voraus, betrifft, ausgaenge }
 *              f(betV, ausV, betN, ausN) → true/false mit derselben Bedeutung wie das
 *              Lambda in Maxima: betV/betN „betätigt“ je Eingang (0/1) vor/nach dem Schritt,
 *              ausV/ausN die Ausgänge in Aufgabenreihenfolge vor/nach dem Schritt;
 *              bed = bei einer „immer“-Anforderung der Form `A -> B` das Prädikat zu A (gleiche Argumente wie f), sonst
 *              null; die Anforderung zählt nur, wenn A bei irgendeinem Schritt (auch dem Einschalten) gilt;
 *              voraus = Indizes (ab 0, anders als in Maxima) in anf; betrifft = Eingänge (ab 0), deren
 *              Wirkung die Anforderung prüft; ausgaenge = Ausgänge (ab 0), die der Ausdruck liest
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

  /** Indizes (ab 0) der Ausgänge, die ein Ausdruck liest; nur die Suche nach einer Korrektur braucht sie. */
  function ausgaengeIn(baum) {
    const k = new Set();
    (function lauf(b) {
      if (!b) return;
      if (b.v && b.v.art === 'a') k.add(b.v.k);
      lauf(b.x); lauf(b.l); lauf(b.r);
    })(baum);
    return [...k].sort((x, y) => x - y);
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
      const baum = LogoSim.parse(a.ausdruck, namen);
      const betrifft = (a.betrifft || []).map((name) => {
        const g = namen.get(name);
        if (!g || g.art !== 'e') throw new Error(`Anforderung ${a.id}: betrifft nennt „${name}“, das ist kein Eingang der Aufgabe`);
        return g.i;
      });
      // Eine Implikation auf oberster Ebene zählt nur, wenn ihre Bedingung in der Schaltung eintreten kann.
      const bed = typ === 1 && baum.op === '->' ? praedikat(baum.l) : null;
      return { typ, f: praedikat(baum), bed, punkte: a.punkte || 0, voraus, betrifft: [...new Set(betrifft)].sort((x, y) => x - y), ausgaenge: ausgaengeIn(baum) };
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
   * Das Rechenwerk zu einer gültigen Antwort: Bausteine in flachen Feldern, Verbraucherlisten und
   * das Einschwingen (Port von lk_intern, lk_verbraucher, lk_einschwingen). Die Bewertung und das
   * Nachspielen eines Gegenbeispiels (Vorfilter der Korrektursuche) rechnen mit demselben.
   */
  function rechner(art, bl, aus) {
    const n = art.length;
    const m = bl.length;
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
    const sig = new Uint8Array(n);
    // Taster-Öffner liefern in Ruhestellung 1: Signal = Stellung xor oe.
    const setzeSignale = (p) => { for (let i = 0; i < n; i++) sig[i] = p[i] ^ oe[i]; };
    return { n, m, negA, ausIdx, ve, einschwingen, alle, sig, setzeSignale };
  }

  /**
   * Bewertet eine Antwort [bl, aus] gegen daten; Ergebnisformat wie lk_bewerte ohne Hinweis
   * (bewerteListe fügt die Korrektur hinzu). Innen zählt alles ab 0 (Eingänge, Bausteine); nach
   * außen (start, ablauf) ab 1 wie in Maxima.
   */
  function bewerteOhne(daten, antwort) {
    const { art, nAus, anf } = daten;
    const grenze = daten.grenze === undefined ? GRENZE : daten.grenze;
    if (!(Array.isArray(antwort) && antwort.length === 2)) return false;
    const bl = antwort[0];
    const aus = antwort[1];
    if (!gueltig(art, nAus, bl, aus)) return false;
    const na = anf.length;
    const { n, m, negA, ausIdx, ve, einschwingen, alle, sig, setzeSignale } = rechner(art, bl, aus);


    // lk_startstellungen: Taster 0, Schalter in jeder Kombination, aufsteigend (Schalter 1 = niedrigstes Bit).
    const schalter = [];
    art.forEach((a, i) => { if (a === 2) schalter.push(i); });
    const nStart = 2 ** schalter.length;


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
    // bedGef[k]: die Bedingung A einer „immer“-Anforderung `A -> B` hat bei einem Schritt gegolten.
    const bedGef = new Array(na).fill(false);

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
        if (anf[k].bed !== null && !bedGef[k] && anf[k].bed(p0, nullen, p0, aus0)) bedGef[k] = true;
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
            if (anf[k].bed !== null && !bedGef[k] && anf[k].bed(p, ausV, arbeitP, ausN)) bedGef[k] = true;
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
    // erfl: 0 verletzt, 1 erfüllt, 2 nicht verletzt, aber die Bedingung A der Implikation tritt nie ein (zählt nicht).
    const erfl = anf.map((a, k) => (a.typ === 1
      ? (verl[k] !== null ? 0 : (a.bed !== null && !bedGef[k] ? 2 : 1))
      : (gef[k] ? 1 : 0)));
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
  // Korrektur: eine Ein-Schritt-Korrektur der Schaltung des Schülers
  // ------------------------------------------------------------------
  // Ein Hinweis [art, j, k, v] nennt eine Korrektur der abgegebenen Schaltung (j ab 1, Baustein in bl):
  //   art 1  Negation umschalten: k = Bit der Negationsmaske (0 .. K-1 Eingangspin k+1, K Ausgang), v = 0
  //   art 2  Bausteintyp tauschen: k = 0, v = neuer Typ 1..5 (AND, NAND, OR, NOR, XOR) oder 7 (RS: S und R tauschen)
  //   art 3  Eingang umverbinden: k = Pin 1..K, v = neue Quelle (0 offen, -i Eingang i, j' Baustein j')
  // Maxima prüft genau dasselbe (lk_anwende) und rechnet dann mit der korrigierten Schaltung.

  /** Neue Schaltung bl mit der Korrektur h (oder null, wenn h keine zulässige Korrektur von bl ist) samt den Quellen des Anschlusses vor und nach der Korrektur. */
  function anwende(n, bl, h) {
    if (!(Array.isArray(h) && h.length === 4 && h.every(Number.isInteger))) return null;
    const [art, j, k, v] = h;
    const m = bl.length;
    if (j < 1 || j > m) return null;
    const b = bl[j - 1];
    const t = b[0];
    const k0 = NE[t - 1];
    const neg = b[k0 + 1];
    const mit = (nb) => ({ bl: bl.map((x, i) => (i === j - 1 ? nb : x)), vor: null, nach: null });
    let r;
    if (art === 1) {
      if (v !== 0 || k < 0 || k > k0) return null;
      r = mit(b.slice(0, k0 + 1).concat([neg ^ (1 << k)]));
      // Der Anschluss ist der Pin (seine Quelle) bzw. beim Ausgang der ganze Baustein.
      r.vor = r.nach = k < k0 ? [b[k + 1]] : [j];
    } else if (art === 2) {
      if (k !== 0) return null;
      if (t === 7) {
        if (v !== 7) return null;
        const n0 = neg & 1;
        const n1 = (neg >> 1) & 1;
        // S und R tauschen, die Negationsbits der beiden Pins gehen mit; das Bit des Ausgangs bleibt.
        r = mit([7, b[2], b[1], neg + n0 - n1]);
      } else if (t >= 1 && t <= 5 && v >= 1 && v <= 5 && v !== t) {
        const k2 = NE[v - 1];
        if (k2 === k0) r = mit([v].concat(b.slice(1)));
        else if (k2 < k0) {
          // 4 Eingänge → XOR: Pins 3 und 4 müssen frei und nicht negiert sein; das Bit des Ausgangs rückt auf Bit 2.
          if (b[3] !== 0 || b[4] !== 0 || ((neg >> 2) & 3) !== 0) return null;
          r = mit([v, b[1], b[2], (neg & 3) + (((neg >> k0) & 1) << k2)]);
        } else {
          // XOR → 4 Eingänge: Pins 3 und 4 offen, das Bit des Ausgangs rückt auf Bit 4.
          r = mit([v, b[1], b[2], 0, 0, (neg & 3) + (((neg >> k0) & 1) << k2)]);
        }
      } else return null;
      r.vor = r.nach = [j];
    } else if (art === 3) {
      if (k < 1 || k > k0 || v < -n || v > m || v === b[k]) return null;
      const nb = b.slice();
      nb[k] = v;
      r = mit(nb);
      r.vor = [b[k]];
      r.nach = [v];
    } else return null;
    return r;
  }

  /** Eingänge (ab 1, aufsteigend), deren Signalweg zu einer der Quellen läuft: der Eingangskegel (lk_kegel). */
  function eingangskegel(bl, quellen) {
    const e = new Set();
    const gesehen = new Set();
    const offen = [];
    const nimm = (q) => {
      if (q < 0) e.add(-q);
      else if (q > 0 && !gesehen.has(q)) { gesehen.add(q); offen.push(q); }
    };
    quellen.forEach(nimm);
    while (offen.length) {
      const b = bl[offen.pop() - 1];
      for (let k = 1; k <= NE[b[0] - 1]; k++) nimm(b[k]);
    }
    return [...e].sort((x, y) => x - y);
  }

  /** Fehlerort einer Korrektur: Eingänge im Kegel des Anschlusses vor (alte Schaltung) und nach der Korrektur. */
  function fehlerort(bl, k) {
    const vor = eingangskegel(bl, k.vor);
    const nach = eingangskegel(k.bl, k.nach);
    return [...new Set(vor.concat(nach))].sort((x, y) => x - y);
  }

  /**
   * Eine Korrektur mit leerem Fehlerort (kein Eingang im Kegel des Anschlusses, weder vor noch nach der
   * Korrektur) ist keine zulässige Korrektur: Sie ändert nichts an dem, was ein Eingang bewirkt, und würde
   * jede Anforderung „frei“ machen (etwa das Negieren eines offenen Pins). bewerteListe verwirft sie, die
   * Suche übergeht sie.
   *
   * Ergebnis mit Korrektur (lk_korrektur): r0 = Ergebnis der abgegebenen Schaltung, rk = Ergebnis der
   * korrigierten (beide stabil), ort = Fehlerort. Eine Anforderung ist „frei“, wenn sie Eingänge betrifft
   * und keiner davon im Fehlerort liegt. Die Korrektur kann nur einer freien Anforderung Punkte bringen: Sie muss
   * in der korrigierten Schaltung erfüllt sein, und jede ihrer Voraussetzungen (die ganze Hülle) muss es
   * auch sein und dazu frei oder schon in der abgegebenen Schaltung erfüllt gewesen sein. Alles wird an
   * derselben, der korrigierten Schaltung geprüft: Würde die Korrektur nur eine Schaltung erzeugen, in der nichts
   * läuft, gäbe es keine Punkte für Sicherheitsanforderungen, die dann leer erfüllt sind, denn ihre Voraussetzung
   * („läuft überhaupt einmal“) gilt in der korrigierten Schaltung nicht. Was ohne Korrektur zählte, zählt weiter,
   * die Punkte werden also nie weniger. Liefert null, wenn die Korrektur keine Punkte bringt.
   *   [punkte, liste, zustaende, [hinweis, ort, gilt, dank, punkteOhne]]
   * gilt/dank: je Anforderung 0/1, ob sie mit Korrektur als Voraussetzung gilt (in der korrigierten Schaltung
   * erfüllt und frei oder schon vorher erfüllt) bzw. nur dank der Korrektur Punkte bringt.
   */
  function mitKorrektur(daten, r0, rk, h, ort) {
    const anf = daten.anf;
    const erflS = anf.map((a, k) => r0[1][k + 1][0]);
    const erflK = anf.map((a, k) => rk[1][k + 1][0]);
    const imOrt = new Set(ort.map((i) => i - 1));
    const frei = anf.map((a) => a.betrifft.length > 0 && a.betrifft.every((i) => !imOrt.has(i)));
    const gilt = anf.map((a, k) => (erflK[k] === 1 && (erflS[k] === 1 || frei[k]) ? 1 : 0));
    const voraus = anf.map((a) => a.voraus);
    const angS = anf.map((a, k) => angerechnet(k, erflS, anf));
    const ang = anf.map((a, k) => angS[k] || (frei[k] && gilt[k] === 1 && huelle(k, voraus).every((v) => gilt[v] === 1)));
    const punkte = anf.reduce((s, a, k) => s + (ang[k] ? a.punkte : 0), 0);
    if (punkte <= r0[0]) return null;
    const liste = [r0[1][0]].concat(anf.map((a, k) => [erflS[k], ang[k] ? a.punkte : 0, r0[1][k + 1][2], r0[1][k + 1][3]]));
    return [punkte, liste, r0[2], [h, ort, gilt, anf.map((a, k) => (ang[k] && !angS[k] ? 1 : 0)), r0[0]]];
  }

  /**
   * Bewertet eine Antwort [bl, aus] oder [bl, aus, hinweis] (Format wie lk_bewerte):
   * `false` oder [punkte, [[erfuellt, erreicht, start, ablauf], …], zustaende] und, wenn der Hinweis
   * eine zulässige Korrektur ist, die Punkte bringt, als vierter Eintrag die Korrektur
   * (siehe mitKorrektur). Ein Hinweis, der nichts bringt oder nicht zulässig ist, wird verworfen.
   */
  function bewerteListe(daten, antwort) {
    if (!(Array.isArray(antwort) && (antwort.length === 2 || antwort.length === 3))) return false;
    const r0 = bewerteOhne(daten, antwort.slice(0, 2));
    if (r0 === false || antwort.length === 2 || r0[1][0][0] === 0) return r0;
    if (r0[0] >= hoechstpunkte(daten)) return r0;
    const k = anwende(daten.art.length, antwort[0], antwort[2]);
    if (k === null) return r0;
    const rk = bewerteOhne(daten, [k.bl, antwort[1]]);
    if (rk === false || rk[1][0][0] === 0) return r0;
    const ort = fehlerort(antwort[0], k);
    if (ort.length === 0) return r0;
    return mitKorrektur(daten, r0, rk, antwort[2], ort) || r0;
  }

  const hoechstpunkte = (daten) => daten.anf.reduce((s, a) => s + a.punkte, 0);

  /** Alle Hinweise in fester Reihenfolge: erst Negationen, dann Typtausch, dann Verbindungen; je Art nach Baustein, Pin, neuer Quelle. */
  function* alleHinweise(n, bl) {
    const m = bl.length;
    for (let j = 1; j <= m; j++) for (let bit = 0; bit <= NE[bl[j - 1][0] - 1]; bit++) yield [1, j, bit, 0];
    for (let j = 1; j <= m; j++) {
      const t = bl[j - 1][0];
      if (t === 7) yield [2, j, 0, 7];
      else if (t <= 5) for (let v = 1; v <= 5; v++) if (v !== t) yield [2, j, 0, v];
    }
    for (let j = 1; j <= m; j++) {
      const b = bl[j - 1];
      for (let k = 1; k <= NE[b[0] - 1]; k++) for (let v = -n; v <= m; v++) if (v !== b[k]) yield [3, j, k, v];
    }
  }

  /** Alle Bausteine (ab 1), die in einen der Ausgänge (ab 0) hineinwirken. */
  function bausteinKegel(bl, aus, ausgaenge) {
    const gesehen = new Set();
    const offen = ausgaenge.map((o) => aus[o]);
    while (offen.length) {
      const j = offen.pop();
      if (gesehen.has(j)) continue;
      gesehen.add(j);
      const b = bl[j - 1];
      for (let k = 1; k <= NE[b[0] - 1]; k++) if (b[k] > 0) offen.push(b[k]);
    }
    return gesehen;
  }

  /**
   * Spielt ein Gegenbeispiel (start ab 1, ablauf [[eingang, wert], …]) auf einer Schaltung nach und
   * sagt, ob die Anforderung f dabei nie verletzt wird und die Schaltung nicht schwingt.
   */
  function gegenbeispielBehoben(daten, bl, aus, gegen, f) {
    const { n, negA, ausIdx, ve, einschwingen, alle, sig, setzeSignale } = rechner(daten.art, bl, aus);
    const nAus = daten.nAus;
    const p = new Uint8Array(n);
    for (const i of gegen[0]) p[i - 1] = 1;
    const w = Uint8Array.from(negA);
    setzeSignale(p);
    if (!einschwingen(w, sig, alle)) return false;
    const holeAus = (ziel) => { for (let k = 0; k < nAus; k++) ziel[k] = w[ausIdx[k]]; return ziel; };
    // Das Einschalten ist ein Schritt aus „Anlage aus“: vorher sind alle Ausgänge 0.
    if (!f(p, new Uint8Array(nAus), p, holeAus(new Uint8Array(nAus)))) return false;
    for (const [i] of gegen[1]) {
      const pV = p.slice();
      const ausV = holeAus(new Uint8Array(nAus));
      p[i - 1] ^= 1;
      setzeSignale(p);
      if (!einschwingen(w, sig, ve[i - 1])) return false;
      if (!f(pV, ausV, p, holeAus(new Uint8Array(nAus)))) return false;
    }
    return true;
  }

  /**
   * Sucher für die beste Ein-Schritt-Korrektur einer Antwort [bl, aus]. `weiter(ms)` rechnet höchstens ms
   * Millisekunden und sagt, ob die Suche fertig ist (nur das Zeitfenster, nie das Ergebnis hängt von der
   * Zeit ab); `hinweis()` ist die Korrektur mit den meisten Punkten (bei Gleichstand der Punkte der größere Fehlerort, dann die erste in der
   * Reihenfolge von alleHinweise) oder null, wenn keine Punkte bringt.
   *
   * Der Rest sind Abkürzungen, die das Ergebnis nicht ändern, weil sie nur Kandidaten auslassen, die keine
   * Punkte bringen können: Punkte kann nur gewinnen, wer eine bisher nicht zählende Anforderung k (Ergebnis 0 oder 2) mit `betrifft`
   * erfüllt und keinen ihrer Eingänge im Fehlerort hat.
   *  - Der Baustein muss in den Eingangskegel der Ausgänge eines solchen k hineinwirken; sonst bleibt k
   *    unverändert (die Werte im Kegel hängen nur vom Kegel ab).
   *  - Der Fehlerort muss mindestens ein solches k freigeben.
   *  - Für ein verletztes „immer“-k muss die Korrektur das Gegenbeispiel von k nachgespielt überstehen (der Ablauf ist
   *    ein Weg im Zustandsraum der korrigierten Schaltung); ein „erreichbar“-k und ein „immer“-k, dessen
   *    Bedingung nie eintritt (Ergebnis 2), haben kein Gegenbeispiel.
   * `optionen.ohneAbkuerzung` schaltet sie ab (Tests vergleichen beides).
   */
  function sucher(daten, antwort, optionen) {
    const abkuerzen = !(optionen && optionen.ohneAbkuerzung);
    const fertig = { weiter: () => true, hinweis: () => null };
    const r0 = Array.isArray(antwort) ? bewerteOhne(daten, antwort.slice(0, 2)) : false;
    const [bl, aus] = Array.isArray(antwort) ? antwort : [];
    if (r0 === false || r0[1][0][0] === 0 || r0[0] >= hoechstpunkte(daten)) return fertig;
    const n = daten.art.length;
    const anf = daten.anf;
    // Kandidaten für einen Gewinn: nicht erfüllte Anforderungen, die ein Fehlerort freigeben kann.
    const offen = [];
    anf.forEach((a, k) => { if (r0[1][k + 1][0] !== 1 && a.betrifft.length > 0) offen.push(k); });
    if (offen.length === 0) return fertig;
    let erlaubt = null;
    if (abkuerzen) {
      const ausgaenge = new Set();
      for (const k of offen) anf[k].ausgaenge.forEach((o) => ausgaenge.add(o));
      erlaubt = bausteinKegel(bl, aus, [...ausgaenge]);
    }
    const hinweise = alleHinweise(n, bl);
    let beste = null;
    let bestePunkte = r0[0];
    let besteOrt = 0;
    return {
      weiter(ms) {
        const ende = jetzt() + ms;
        for (;;) {
          const naechster = hinweise.next();
          if (naechster.done) return true;
          const h = naechster.value;
          if (erlaubt && !erlaubt.has(h[1])) continue;
          const k = anwende(n, bl, h);
          if (k === null) continue;
          const ortListe = fehlerort(bl, k);
          if (ortListe.length === 0) continue;
          const ort = new Set(ortListe);
          const frei = offen.filter((x) => anf[x].betrifft.every((i) => !ort.has(i + 1)));
          if (frei.length === 0) continue;
          if (abkuerzen && !frei.some((x) => anf[x].typ === 2 || r0[1][x + 1][0] === 2 || gegenbeispielBehoben(daten, k.bl, aus, [r0[1][x + 1][2], r0[1][x + 1][3]], anf[x].f))) continue;
          const rk = bewerteOhne(daten, [k.bl, aus]);
          if (rk === false || rk[1][0][0] === 0) continue;
          const r = mitKorrektur(daten, r0, rk, h, ortListe);
          // Mehr Punkte gewinnt; bei gleichen Punkten der größere Fehlerort (die vorsichtigere Erklärung), dann die erste.
          if (r !== null && (r[0] > bestePunkte || (r[0] === bestePunkte && ortListe.length > besteOrt))) {
            beste = h; bestePunkte = r[0]; besteOrt = ortListe.length;
          }
          if (jetzt() >= ende) return false;
        }
      },
      hinweis: () => beste,
    };
  }

  /** Die beste Ein-Schritt-Korrektur (siehe sucher) in einem Zug, oder null. */
  function sucheKorrektur(daten, antwort, optionen) {
    const s = sucher(daten, antwort, optionen);
    while (!s.weiter(1e9)) { /* bis zum Ende */ }
    return s.hinweis();
  }

  // ------------------------------------------------------------------
  // Bericht (gemeinsam für den Maxima- und den JS-Kern)
  // ------------------------------------------------------------------
  /** Grund einer „immer“-Anforderung `A -> B`, deren Bedingung A in der Schaltung nie eintritt (Ergebnis 2). */
  const GRUND_NIE = 'Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung nie vor.';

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

  const TYP_WORT = ['UND', 'NAND', 'ODER', 'NOR', 'XOR', 'NICHT', 'RS', 'Q'];

  /**
   * Die vermutete Korrektur in der Sprache der Lernenden. bl = Antwort der abgegebenen Schaltung,
   * h = Hinweis; die Bausteine heißen wie im Editor (ids = Id je Baustein in der Reihenfolge von bl).
   * plan (netz.plan, freiwillig) verrät, an welchen Pins ein fremder Eingang liegt: Dort steht in bl „unbeschaltet“,
   * die Lernenden haben aber etwas angeschlossen, das nur nichts bewirkt.
   * sicher: ohne „vermutlich“ (die Probelösungen kennen ihren Fehler).
   */
  function korrekturText(aufgabe, ids, bl, h, plan, sicher) {
    const [art, j, k, v] = h;
    const b = bl[j - 1];
    const t = b[0];
    const k0 = NE[t - 1];
    const vm = sicher ? '' : 'vermutlich ';
    const pin = (p) => `Eingang${t === 7 ? (p === 1 ? ' S' : ' R') : k0 === 1 ? '' : ' ' + p} von ${ids[j - 1]}`;
    const quelle = (q) => (q < 0 ? geraet(aufgabe.eingaenge[-q - 1]) : ids[q - 1]);
    if (art === 1) {
      const da = (b[k0 + 1] >> k) & 1;
      const wo = k < k0 ? `Am ${pin(k + 1)}` : `Am Ausgang von ${ids[j - 1]}`;
      return da ? `${wo} ist ${vm}eine Negation zu viel.` : `${wo} fehlt ${vm}eine Negation.`;
    }
    if (art === 2) {
      return t === 7
        ? `Bei ${ids[j - 1]} sind ${vm}die Eingänge S und R vertauscht.`
        : `${ids[j - 1]} ist ${vm}kein ${TYP_WORT[t - 1]}, sondern ein ${TYP_WORT[v - 1]}.`;
    }
    const fremd = !!plan && plan[j - 1].quellen[k - 1] !== null && plan[j - 1].quellen[k - 1].art === 'x';
    const alt = b[k];
    if (v === 0) return `${pin(k)} sollte ${vm}nicht angeschlossen sein.`;
    const wie = alt === 0 && !fremd ? 'nicht' : 'falsch';
    return sicher
      ? `${pin(k)} ist ${wie} angeschlossen; dorthin gehört ${quelle(v)}.`
      : `${pin(k)} ist vermutlich ${wie} angeschlossen; vermutlich gehört ${quelle(v)} dorthin.`;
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
    const [punkte, liste, zustaende, korr] = ergebnis;
    const schwingt = liste[0][0] === 0;
    // Mit Korrektur gilt eine Voraussetzung, wenn sie in korr[2] steht (siehe mitKorrektur).
    const gilt = (k) => (korr ? korr[2][k] === 1 : liste[k + 1][0] === 1);
    const ergebnisse = [STABIL].concat(anf.map((a) => ({ id: a.id, text: a.text, punkte: a.punkte || 0 }))).map((basis, k) => {
      const [erf, erreicht, start, ablauf] = liste[k];
      // erf 2: nicht verletzt, aber die Bedingung tritt nie ein; kein Gegenbeispiel, zählt nicht.
      const r = { ...basis, erfuellt: erf !== 0, erreicht };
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
      if (korr && k > 0 && korr[3][k - 1] === 1) r.durch_korrektur = true;
      if (r.erfuellt && erreicht === 0 && r.punkte > 0) {
        r.nicht_angerechnet = true;
        if (schwingt) r.grund = 'Die Schaltung schwingt, deshalb ist nichts sicher prüfbar.';
        else {
          // Den Grund mit der Anforderung nennen, an der es scheitert: die erste
          // nicht erfüllte in der Hülle der Voraussetzungen. Fehlt keine, trifft es die Anforderung selbst:
          // Ihre Bedingung tritt nie ein (Ergebnis 2).
          const index = new Map(anf.map((a, i) => [a.id, i]));
          const voraus = anf.map((a) => (a.setzt_voraus || []).map((v) => index.get(v)));
          const fehlend = huelle(k - 1, voraus).filter((v) => !gilt(v)).sort((x, y) => x - y)[0];
          r.grund = fehlend === undefined
            ? (erf === 2 ? GRUND_NIE : korr ? 'Der vermutete Fehler liegt im Signalweg dieser Anforderung.' : 'Voraussetzung fehlt')
            : (liste[fehlend + 1][0] === 2
              ? `Die Situation, die „${anf[fehlend].text}“ prüft, kommt in dieser Schaltung nie vor.`
              : `„${anf[fehlend].text}“ ist nicht erfüllt.`);
          if (fehlend !== undefined) r.grund_id = anf[fehlend].id;
        }
      }
      return r;
    });
    const bericht = {
      gueltig: true, fehler: [], punkte, hoechstpunkte, zustaende, ms,
      schwingt,
      ergebnisse,
    };
    if (korr) {
      const [bl] = LogoSim.antwortAusNetz(netz);
      const zaehlt = anf.filter((a, k) => korr[3][k] === 1 && (a.punkte || 0) > 0);
      bericht.korrektur = {
        text: korrekturText(aufgabe, netz.plan.map((b) => b.id), bl, korr[0], netz.plan),
        hinweis: korr[0],
        baustein: netz.plan[korr[0][1] - 1].id,
        ort: korr[1].map((i) => geraet(aufgabe.eingaenge[i - 1])),
        zaehlt: zaehlt.map((a) => a.id),
        zaehlt_text: zaehlt.map((a) => a.text || a.id),
        gewinn: punkte - korr[4],
      };
    }
    return bericht;
  }

  /**
   * Bericht zu einer Schaltung, bewertet mit dem JS-Kern. `daten` (aus aufgabeDaten)
   * darf für mehrere Schaltungen derselben Aufgabe wiederverwendet werden.
   * Erreicht die Schaltung nicht die volle Punktzahl, sucht der Bericht die beste Ein-Schritt-Korrektur
   * (sucheKorrektur) und bewertet mit ihr als Hinweis. ms misst die Suche und die Bewertung.
   * `fremde`: die Schaltung darf Ein- und Ausgänge haben, die die Aufgabe nicht kennt (Lösungen von Lernenden, siehe
   * LogoSim.uebersetze); die Anforderungen sehen sie nie.
   */
  function bericht(aufgabe, schaltung, daten, vorgabe, fremde) {
    const netz = LogoSim.uebersetze(aufgabe, schaltung, fremde);
    if (netz.fehler.length) return berichtAus(aufgabe, netz, null, 0);
    const d = daten || aufgabeDaten(aufgabe);
    const antwort = LogoSim.antwortAusNetz(netz);
    const t0 = jetzt();
    // vorgabe: ein schon gefundener Hinweis (oder null für „keiner“); ohne sie sucht der Bericht selbst.
    const hinweis = vorgabe === undefined ? sucheKorrektur(d, antwort) : vorgabe;
    const ergebnis = bewerteListe(d, hinweis ? antwort.concat([hinweis]) : antwort);
    return berichtAus(aufgabe, netz, ergebnis, Math.round(jetzt() - t0));
  }

  // ------------------------------------------------------------------
  // Verhalten zweier Schaltungen vergleichen
  // ------------------------------------------------------------------
  /**
   * Verhalten sich zwei Schaltungen derselben Aufgabe gleich? Gleich heißt: Bei jeder Folge von Eingangswechseln,
   * beginnend beim Einschalten (jede Stellung der Schalter), zeigen beide nach jedem Schritt dieselben Ausgänge. Eine
   * Schaltung, die einmal nicht einschwingt, zeigt „schwingt“: Wie bei der Bewertung (bewerteOhne) ist dann nichts
   * weiter prüfbar, schwingen beide an derselben Stelle, gilt das als gleich, schwingt nur eine, ist es ein Unterschied.
   * Breitensuche über die erreichbaren Paare von Zuständen (dieselbe Zustandsdarstellung und dasselbe Einschwingen wie
   * bewerteOhne); der erste Unterschied hat deshalb die kürzeste Folge.
   *
   * Ergebnis: { gleich: true, zustaende } | { gleich: false, folge: [Text je Schritt], alt, neu } mit den Ausgängen
   * beider Schaltungen nach der Folge | { unbestimmt: text } (zu groß oder eine Schaltung ungültig).
   */
  function vergleiche(aufgabe, alt, neu) {
    const netzAlt = LogoSim.uebersetze(aufgabe, alt);
    const netzNeu = LogoSim.uebersetze(aufgabe, neu);
    const fehler = netzAlt.fehler.concat(netzNeu.fehler);
    if (fehler.length) return { unbestimmt: 'Eine Schaltung ist ungültig: ' + fehler.join(' ') };
    const art = (aufgabe.eingaenge || []).map((e) => LogoSim.ARTEN[e.art]);
    const nAus = (aufgabe.ausgaenge || []).length;
    const [blA, ausA] = LogoSim.antwortAusNetz(netzAlt);
    const [blB, ausB] = LogoSim.antwortAusNetz(netzNeu);
    if (!gueltig(art, nAus, blA, ausA) || !gueltig(art, nAus, blB, ausB)) {
      return { unbestimmt: 'Eine Schaltung ist ungültig.' };
    }
    const A = rechner(art, blA, ausA);
    const B = rechner(art, blB, ausB);
    const n = art.length;
    const laenge = n + A.m + B.m;

    const schalter = [];
    art.forEach((a, i) => { if (a === 2) schalter.push(i); });

    const zustaende = [];
    const eltern = [];
    const eingangAm = [];
    const wertAm = [];
    const bekannt = new Set();
    const schluessel = (v) => {
      let s = '';
      for (let a = 0; a < laenge; a += 15) {
        let c = 0;
        for (let x = a, ende = Math.min(a + 15, laenge); x < ende; x++) c = c * 2 + v[x];
        s += String.fromCharCode(c);
      }
      return s;
    };
    const aus = (R, w) => R.ausIdx.map((j) => w[j]);
    const gleichAus = (x, y) => x.every((v, k) => v === y[k]);

    const ausgabeText = (a) => (a === null ? 'Schaltung schwingt' : aufgabe.ausgaenge.map((o, k) => `${o.name || o.id}=${a[k]}`).join(' '));
    const geraetName = (i) => aufgabe.eingaenge[i].name || aufgabe.eingaenge[i].id;
    const unterschied = (idx, i, b, beobachtetA, beobachtetB) => {
      // Weg zurück bis zum Startzustand (wie weg in bewerteOhne).
      const schritte = [];
      let k = idx;
      while (eltern[k] !== -1) { schritte.push([eingangAm[k], wertAm[k]]); k = eltern[k]; }
      schritte.reverse();
      if (i !== null) schritte.push([i + 1, b]);
      const start = ein(zustaende[k], n);
      const eingeschaltet = start.map((x) => geraetName(x - 1));
      const folge = [`Einschalten${eingeschaltet.length ? ` (${eingeschaltet.join(', ')} steht auf Ein)` : ''}`];
      for (const [x, wert] of schritte) folge.push(`${geraetName(x - 1)} ${schrittWort(aufgabe.eingaenge[x - 1], wert)}`);
      return { gleich: false, folge, alt: ausgabeText(beobachtetA), neu: ausgabeText(beobachtetB) };
    };
    /** Beobachtung nach einem Schritt: Ausgänge oder null (schwingt). */
    const beobachte = (R, w, stabil) => (stabil ? aus(R, w) : null);
    const verschieden = (a, b) => (a === null || b === null ? a !== b : !gleichAus(a, b));

    let ebene = [];
    let nStart = 2 ** schalter.length;
    for (let k = 0; k < nStart; k++) {
      const p0 = new Uint8Array(n);
      schalter.forEach((pos, j) => { p0[pos] = Math.floor(k / 2 ** j) % 2; });
      const wA = Uint8Array.from(A.negA);
      const wB = Uint8Array.from(B.negA);
      A.setzeSignale(p0);
      const okA = A.einschwingen(wA, A.sig, A.alle);
      B.setzeSignale(p0);
      const okB = B.einschwingen(wB, B.sig, B.alle);
      const v = new Uint8Array(laenge);
      v.set(p0);
      v.set(wA, n);
      v.set(wB, n + A.m);
      zustaende.push(v);
      eltern.push(-1);
      eingangAm.push(0);
      wertAm.push(0);
      const idx = zustaende.length - 1;
      const oA = beobachte(A, wA, okA);
      const oB = beobachte(B, wB, okB);
      if (verschieden(oA, oB)) return unterschied(idx, null, 0, oA, oB);
      if (okA && okB) { bekannt.add(schluessel(v)); ebene.push(idx); }
    }

    const arbeit = new Uint8Array(laenge);
    const arbeitP = arbeit.subarray(0, n);
    const arbeitA = arbeit.subarray(n, n + A.m);
    const arbeitB = arbeit.subarray(n + A.m);
    while (ebene.length > 0) {
      const naechste = [];
      for (const idx of ebene) {
        const z = zustaende[idx];
        for (let i = 0; i < n; i++) {
          arbeit.set(z);
          arbeit[i] ^= 1;
          A.setzeSignale(arbeitP);
          const okA = A.einschwingen(arbeitA, A.sig, A.ve[i]);
          B.setzeSignale(arbeitP);
          const okB = B.einschwingen(arbeitB, B.sig, B.ve[i]);
          const oA = beobachte(A, arbeitA, okA);
          const oB = beobachte(B, arbeitB, okB);
          if (verschieden(oA, oB)) return unterschied(idx, i, arbeitP[i], oA, oB);
          if (!okA || !okB) continue;
          const sl = schluessel(arbeit);
          if (bekannt.has(sl)) continue;
          bekannt.add(sl);
          if (bekannt.size > GRENZE) return { unbestimmt: 'Der Vergleich ist zu groß (mehr als ' + GRENZE + ' Zustände).' };
          zustaende.push(arbeit.slice());
          eltern.push(idx);
          eingangAm.push(i + 1);
          wertAm.push(arbeitP[i]);
          naechste.push(zustaende.length - 1);
        }
      }
      ebene = naechste;
    }
    return { gleich: true, zustaende: bekannt.size };
  }

  // ------------------------------------------------------------------
  // Auswertung für die STACK-Frage
  // ------------------------------------------------------------------
  // Der Editor bewertet im Browser; das Antwortfeld trägt die Auswertung „punkte;z;offen;text“. Maxima
  // (kern/logo-abnahme.mac) rechnet nicht nach, sondern prüft nur, dass z zu Zahlenliste, Punkten, offen, Text, der
  // Kennung der Frage und dem Schlüssel passt, den nur die Frage kennt. offen ist 1, solange die Suche nach einer
  // Korrektur noch läuft: Maxima vergibt dann keine Punkte, und die Lehrkraft bewertet nach. Beide Seiten
  // müssen das Gleiche rechnen: ein einfacher Hash über ganze Zahlen (Modul 2^31-1, die Produkte bleiben unter 2^53).
  const MODUL = 2147483647;
  const mische = (h, x) => (h * 1000003 + x + 7) % MODUL;

  /** z aus Schlüssel, Kennung, den Zahlen der Antwort (bl und aus, flach), Punkten, offen und Text (UTF-16-Einheiten). */
  function kennzeichen(schluessel, kennung, zahlen, punkte, offen, text) {
    let h = schluessel % MODUL;
    h = mische(h, kennung);
    for (const x of zahlen) h = mische(h, x);
    h = mische(h, punkte);
    h = mische(h, offen);
    for (let i = 0; i < text.length; i++) h = mische(h, text.charCodeAt(i));
    return h;
  }

  /**
   * Text der Rückmeldung für Maxima: eine Zeile ohne Zeichen, die dort stören (Anführungszeichen,
   * Rückstrich, Umbrüche, spitze Klammern, &) und ohne Zeichen außerhalb der Grundebene.
   */
  function bereinigeText(text) {
    return text
      .replace(/[\ud800-\udbff][\udc00-\udfff]|[\ud800-\udfff]/g, '?')
      .replace(/[\u0000-\u001f<>&]/g, ' ')
      .replace(/"/g, "'")
      .replace(/\\/g, '/')
      .replace(/\s+/g, ' ')
      .trim()
      .slice(0, 900);
  }

  /** Die Rückmeldung als Text: vermutete Korrektur und was nicht erfüllt ist (die Punkte zeigt Maxima selbst). */
  function rueckmeldungsText(b) {
    if (!b.gueltig) return 'Die Lösung kann nicht geprüft werden.';
    if (b.schwingt) return 'Die Schaltung schwingt, deshalb gibt es keine Punkte.';
    const teile = [];
    if (b.korrektur) {
      teile.push(`Vermutlich ein einzelner Fehler: ${b.korrektur.text} Deshalb zählen trotzdem: ${b.korrektur.zaehlt_text.map((t) => `„${t}“`).join(', ')}.`);
    }
    const verletzt = b.ergebnisse.filter((r, k) => k > 0 && !r.erfuellt && !r.durch_korrektur && r.punkte > 0);
    if (verletzt.length) teile.push(`Nicht erfüllt: ${verletzt.map((r) => `„${r.text || r.id}“`).join(', ')}.`);
    return teile.join(' ');
  }

  /**
   * Die Auswertung „punkte;z;offen;text“ zu einem Bericht (siehe bericht). antwort ist die Zahlenliste
   * [bl, aus] ohne Hinweis, wie der Editor sie ins Antwortfeld schreibt; offen: Suche noch nicht fertig.
   * Ohne Feedback der Aufgabe bleibt der Text leer: Maxima zeigt dann nur die Punkte.
   */
  function auswertungText(aufgabe, b, antwort, kennung, schluessel, offen) {
    const punkte = b.gueltig ? b.punkte : 0;
    const o = offen ? 1 : 0;
    const text = aufgabe.anzeige && aufgabe.anzeige.feedback === true ? bereinigeText(rueckmeldungsText(b)) : '';
    return `${punkte};${kennzeichen(schluessel, kennung, antwort.flat(Infinity), punkte, o, text)};${o};${text}`;
  }

  /**
   * Hält die Auswertung für die STACK-Frage aktuell. `aendere(schaltung, schreibe)` (schreibe(antwortText, auswertung, offen)) bewertet und sucht die
   * Korrektur zunächst in einem Zug; wird die Suche innerhalb von budgetMs fertig, geht genau eine
   * vollständige Auswertung an schreibe(antwortText, auswertung). Sonst geht zuerst die Bewertung ohne
   * Korrektur mit Vermerk „offen“ hinaus, danach die Suche in Stücken (setTimeout); jedes bessere
   * Zwischenergebnis wird sofort geschrieben (nie ein schlechteres), am Ende die vollständige Auswertung ohne
   * Vermerk. Eine neue Änderung verwirft die laufende Suche. Ungültige Schaltungen werfen wie LogoSim.antwortListe.
   */
  function auswerter(aufgabe, kennung, schluessel, optionen) {
    const daten = aufgabeDaten(aufgabe);
    const budget = optionen && optionen.budgetMs !== undefined ? optionen.budgetMs : 150;
    const stueck = (optionen && optionen.stueckMs) || 20;
    const warte = (optionen && optionen.warte) || ((f) => setTimeout(f, 0));
    let lauf = 0;
    return {
      aendere(schaltung, schreibe) {
        const meins = ++lauf;
        const netz = LogoSim.uebersetze(aufgabe, schaltung, true);
        if (netz.fehler.length) throw new Error('Schaltung ungültig: ' + netz.fehler.join(' '));
        const antwort = LogoSim.antwortAusNetz(netz);
        const antwortText = JSON.stringify(antwort);
        const schreibeMit = (hinweis, offen) => schreibe(
          antwortText, auswertungText(aufgabe, bericht(aufgabe, schaltung, daten, hinweis, true), antwort, kennung, schluessel, offen), offen);
        const such = sucher(daten, antwort);
        if (such.weiter(budget)) { schreibeMit(such.hinweis(), false); return; }
        let letzter = such.hinweis();
        schreibeMit(letzter, true);
        const weiter = () => {
          if (meins !== lauf) return;
          const fertig = such.weiter(stueck);
          const h = such.hinweis();
          if (fertig) { schreibeMit(h, false); return; }
          if (h !== letzter) { letzter = h; schreibeMit(h, true); }
          warte(weiter);
        };
        warte(weiter);
      },
    };
  }

  return { GRENZE, aufgabeDaten, vergleiche, bewerteListe, sucher, sucheKorrektur, kennzeichen, bereinigeText, auswertungText, auswerter, bericht, berichtAus, gegenbeispielText, korrekturText, STABIL,
    // für kern/logo-probe.js
    intern: { NE, hoechstpunkte, alleHinweise, anwende, fehlerort, jetzt } };
});
