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
 * müssen gemeinsam/kern/auswertung.js und kern/logo-sim.js vorher geladen sein).
 *
 * Aufgaben mit Zeitbausteinen (`aufgabe.zeitbausteine`) rechnet kern/logo-zeitpruef.js: Die Funktionen hier reichen sie
 * an LogoPruef.zeit weiter, das diese Datei beim Laden setzt. Aufgaben ohne sie laden weder diese noch die Zeitkerne,
 * und Maxima rechnet keine Zeit; die Übereinstimmung mit Maxima gilt für Aufgaben ohne Zeit (ADR 0029).
 *
 *   uebersetze(aufgabe, schaltung[, fremde]) → Netz wie LogoSim.uebersetze; ohne Freigabe sind Zeitbausteine unbekannt
 *   aufgabeDaten(aufgabe) → daten       Gegenstück zum ersten Argument von lk_bewerte
 *   bewerteListe(daten, antwort)        Port von lk_bewerte; antwort = [bl, aus] (Zahlenliste wie
 *                                       LogoSim.antwortListe sie liefert), Ergebnis false oder
 *                                       [punkte, [[erfuellt, erreicht, start, ablauf], …], zustaende]. Punkte gibt es
 *                                       nur für das Verhalten der Schaltung (ADR 0009).
 *   sucher(daten, antwort)              sucht den Einzelfehler: die erste Ein-Schritt-Änderung (Hinweis, siehe unten),
 *                                       nach der die Schaltung nicht schwingt und die volle Punktzahl erreicht
 *                                       (weiter(ms), hinweis()); die Korrektur ändert nie die Punkte
 *   sucheKorrektur(daten, antwort)      dasselbe in einem Zug: der Hinweis oder null
 *   bericht(aufgabe, schaltung[, daten, vorgabe, fremde]) → Bericht wie Bericht in lib/features/logik/domain/bericht.dart, mit diesem Kern
 *   berichtAus(aufgabe, netz, ergebnis, ms, hinweis) → Bericht aus einem Ergebnis und der Korrektur (gleich für beide Kerne)
 *   gegenbeispielText(aufgabe, netz, start, ablauf) → Zeilen des nachgespielten Gegenbeispiels
 *   Die Teillösungen der Schema-Prüfung stehen in kern/logo-teil.js, das LogoPruef erweitert.
 *
 * daten = { art, nAus, anf, grenze } (mit Zeit zusätzlich zeit: true und die Namen, siehe logo-zeitpruef.js)
 *   art      je Eingang 0 Taster Schließer, 1 Taster Öffner, 2 Schalter
 *   nAus     Zahl der Ausgänge der Aufgabe
 *   anf      je Anforderung { typ (1 immer, 2 erreichbar), f, bed, punkte, voraus, ausgaenge }
 *              f(betV, ausV, betN, ausN) → true/false mit derselben Bedeutung wie das
 *              Lambda in Maxima: betV/betN „betätigt“ je Eingang (0/1) vor/nach dem Schritt,
 *              ausV/ausN die Ausgänge in Aufgabenreihenfolge vor/nach dem Schritt;
 *              bed = bei einer „immer“-Anforderung der Form `A -> B` das Prädikat zu A (gleiche Argumente wie f), sonst
 *              null; die Anforderung zählt nur, wenn A bei irgendeinem Schritt (auch dem Einschalten) gilt;
 *              voraus = Indizes (ab 0, anders als in Maxima) in anf; ausgaenge = Ausgänge (ab 0), die der
 *              Ausdruck liest
 *   grenze   größte erlaubte Zustandszahl (wie lk_grenze; nur Tests ändern sie)
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) {
    module.exports = fabrik(require('./logo-sim.js'), require('../../gemeinsam/kern/auswertung.js'));
  } else wurzel.LogoPruef = fabrik(wurzel.LogoSim, wurzel.ElektroAuswertung);
})(typeof self !== 'undefined' ? self : this, function (LogoSim, ElektroAuswertung) {
  'use strict';

  if (!LogoSim) throw new Error('LogoPruef: LogoSim (kern/logo-sim.js) muss vorher geladen sein.');
  if (!ElektroAuswertung) throw new Error('LogoPruef: ElektroAuswertung (gemeinsam/kern/auswertung.js) muss vorher geladen sein.');
  const { kennzeichen, bereinigeText, huelle, angerechnet } = ElektroAuswertung;

  /** Eingänge je Bausteintyp 1..9 (AND, NAND, OR, NOR, XOR, NOT, RS, Q, M), wie lk_ne. */
  const NE = [4, 4, 4, 4, 2, 1, 2, 1, 1];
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

  /** Indizes (ab 0) der Ausgänge, die ein Ausdruck liest; nur die Suche nach dem Einzelfehler braucht sie. */
  function ausgaengeIn(baum) {
    const k = new Set();
    (function lauf(b) {
      if (!b) return;
      if (b.v && b.v.art === 'a') k.add(b.v.k);
      lauf(b.x); lauf(b.l); lauf(b.r);
    })(baum);
    return [...k].sort((x, y) => x - y);
  }

  // ------------------------------------------------------------------
  // Weiche zu den Aufgaben mit Zeitbausteinen
  // ------------------------------------------------------------------
  const mitZeit = (aufgabe) => aufgabe.zeitbausteine === true;

  function zeitKern() {
    if (!api.zeit) throw new Error('LogoPruef: Für Aufgaben mit Zeitbausteinen muss logik/kern/logo-zeitpruef.js geladen sein.');
    return api.zeit;
  }

  /**
   * LogoSim.uebersetze mit der Freigabe der Aufgabe: Ohne `zeitbausteine` sind die Zeitbausteine unbekannt, auch wenn
   * die Zeitkerne geladen sind. Ein Typ mit Parametern ist ein Zeitbaustein.
   */
  function uebersetze(aufgabe, schaltung, fremde) {
    const netz = LogoSim.uebersetze(aufgabe, schaltung, fremde);
    if (mitZeit(aufgabe)) return netz;
    for (const b of netz.plan) {
      if (!LogoSim.TYPEN[b.typ].pruefePar) continue;
      netz.fehler = netz.fehler.filter((satz) => !satz.startsWith(`${b.id}: `)).concat(`${b.id}: unbekannter Baustein „${b.typ}“.`);
    }
    return netz;
  }

  /** Aufgabe → daten (siehe Kopf); wirft bei unbekannter Art oder Voraussetzung wie aufgabeZuMaxima. */
  function aufgabeDaten(aufgabe) {
    if (mitZeit(aufgabe)) return zeitKern().aufgabeDaten(aufgabe);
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
      if (typeof a.ausdruck !== 'string') throw new Error(`Anforderung ${a.id}: ausdruck fehlt.`);
      const baum = LogoSim.parse(a.ausdruck, namen);
      // Eine Implikation auf oberster Ebene zählt nur, wenn ihre Bedingung in der Schaltung eintreten kann.
      const bed = typ === 1 && baum.op === '->' ? praedikat(baum.l) : null;
      return { typ, f: praedikat(baum), bed, punkte: a.punkte || 0, voraus, ausgaenge: ausgaengeIn(baum) };
    });
    return { art, nAus: (aufgabe.ausgaenge || []).length, anf: liste, grenze: GRENZE };
  }

  // ------------------------------------------------------------------
  // Port von lk_bewerte
  // ------------------------------------------------------------------
  /**
   * Gültigkeit der Zahlenliste, Wort für Wort wie lk_gueltig: Typen 1..9, Länge je
   * Typ, Quellen von -(n+1) bis m (-(n+1) ist der fremde Eingang: ein Eingang, den die Aufgabe nicht hat und der
   * immer 0 liefert), Negationsmaske unter 2^(1+K), Ausgangsliste der
   * richtigen Länge mit Bausteinnummern, jede Schleife über einen Q- oder M-Baustein (ohneKreis).
   * Zahlen müssen ganze Zahlen sein.
   */
  function gueltig(art, nAus, bl, aus) {
    if (!(Array.isArray(bl) && Array.isArray(aus))) return false;
    const m = bl.length;
    const n = art.length;
    for (const b of bl) {
      if (!(Array.isArray(b) && b.length >= 1 && Number.isInteger(b[0]) && b[0] >= 1 && b[0] <= 9)) return false;
      const k0 = NE[b[0] - 1];
      if (b.length !== 2 + k0) return false;
      const neg = b[b.length - 1];
      if (!(Number.isInteger(neg) && neg >= 0 && neg < 2 ** (1 + k0))) return false;
      for (let k = 1; k <= k0; k++) if (!(Number.isInteger(b[k]) && b[k] >= -(n + 1) && b[k] <= m)) return false;
    }
    if (aus.length !== nAus) return false;
    for (const j of aus) if (!(Number.isInteger(j) && j >= 1 && j <= m)) return false;
    return ohneKreis(bl);
  }

  /**
   * Rückführungsregel auf der Zahlenliste (lk_rueckfuehrung_ok): Jede Schleife führt über einen Baustein vom Typ 8 (Q)
   * oder 9 (M). Dieselbe Prüfung wie LogoSim.uebersetze, über dieselbe Funktion. bl muss sonst gültig sein.
   */
  function ohneKreis(bl) {
    const quellen = bl.map((b) => b.slice(1, 1 + NE[b[0] - 1]).filter((q) => q > 0).map((q) => q - 1));
    return LogoSim.kreiseOhneMerker(quellen, bl.map((b) => b[0] === 8 || b[0] === 9)).length === 0;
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
    const ve = Array.from({ length: n + 1 }, () => []); // ve[n] (fremder Eingang) wechselt nie und bleibt leer
    for (let c = 0; c < m; c++) {
      for (let k = 0; k < kEin[c]; k++) {
        const q = quelle[c * MAX_PINS + k];
        const liste = q > 0 ? vb[q - 1] : q < 0 ? ve[-q - 1] : null;
        if (liste && liste[liste.length - 1] !== c) liste.push(c);
      }
    }

    /**
     * lk_f / lk_fneg: neuer Ausgang von Baustein j. Negierte Eingänge kehren den
     * ankommenden Wert um, ein negierter Ausgang den Ausgang; der gespeicherte
     * RS-Zustand ist w[j] ^ negA[j]. Ein freier Pin wirkt nicht mit: Er bekommt den
     * neutralen Wert, auch wenn seine Negation gesetzt ist.
     */
    function rechne(j, w, sig) {
      const b = j * MAX_PINS;
      const k0 = kEin[j];
      let summe = 0;
      let e0 = 0;
      let e1 = 0;
      for (let k = 0; k < k0; k++) {
        const q = quelle[b + k];
        const v = q === 0 ? offen[j] : (q < 0 ? sig[-q - 1] : w[q - 1]) ^ negE[b + k];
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
    const sig = new Uint8Array(n + 1); // sig[n] = fremder Eingang, immer 0
    // Taster-Öffner liefern in Ruhestellung 1: Signal = Stellung xor oe.
    const setzeSignale = (p) => { for (let i = 0; i < n; i++) sig[i] = p[i] ^ oe[i]; };
    return { n, m, negA, ausIdx, ve, einschwingen, alle, sig, setzeSignale };
  }

  /**
   * Bewertet eine Antwort [bl, aus] gegen daten (Port von lk_bewerte): `false` (ungültig oder zu groß)
   * oder [punkte, [[erfuellt, erreicht, start, ablauf], …], zustaende]. Punkte gibt es nur für das Verhalten der
   * Schaltung. Innen zählt alles ab 0 (Eingänge, Bausteine); nach außen (start, ablauf) ab 1 wie in Maxima.
   */
  function bewerteListe(daten, antwort) {
    if (daten.zeit) return zeitKern().bewerteListe(daten, antwort);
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
  // Einzelfehler: eine Ein-Schritt-Änderung (Korrektur) der Schaltung des Schülers
  // ------------------------------------------------------------------
  // Ein Hinweis [art, j, k, v] nennt eine Änderung der abgegebenen Schaltung (j ab 1, Baustein in bl):
  //   art 1  Negation umschalten: k = Bit der Negationsmaske (0 .. K-1 Eingangspin k+1, K Ausgang), v = 0; ein freier Pin kommt nicht in Frage
  //   art 2  Bausteintyp tauschen: k = 0, v = neuer Typ 1..5 (AND, NAND, OR, NOR, XOR) oder 7 (RS: S und R tauschen)
  //   art 3  Eingang umverbinden: k = Pin 1..K, v = neue Quelle (0 offen, -i Eingang i, j' Baustein j', auch ein
  //          Merker); eine Änderung, die eine Schleife ohne Q oder M schließt, ist unzulässig
  // Die Punkte ändern sie nie: Eine Lösung hat einen Einzelfehler, wenn eine Änderung sie zu einer Schaltung macht, die
  // nicht schwingt und die volle Punktzahl erreicht; diese Änderung ist die Korrektur (ADR 0009).

  /** Neue Schaltung { bl } mit der Korrektur h (oder null, wenn h keine zulässige Änderung von bl ist). */
  function anwende(n, bl, h) {
    if (!(Array.isArray(h) && h.length === 4 && h.every(Number.isInteger))) return null;
    const [art, j, k, v] = h;
    const m = bl.length;
    if (j < 1 || j > m) return null;
    const b = bl[j - 1];
    const t = b[0];
    const k0 = NE[t - 1];
    const neg = b[k0 + 1];
    const mit = (nb) => ({ bl: bl.map((x, i) => (i === j - 1 ? nb : x)) });
    let r;
    if (art === 1) {
      if (v !== 0 || k < 0 || k > k0) return null;
      // Die Negation eines freien Pins wirkt nicht; die Änderung wäre keine Korrektur.
      if (k < k0 && b[k + 1] === 0) return null;
      r = mit(b.slice(0, k0 + 1).concat([neg ^ (1 << k)]));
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
          // 4 Eingänge → XOR: Pins 3 und 4 müssen frei sein (ihre Negation wirkt dort nicht); das Bit des Ausgangs rückt auf Bit 2.
          if (b[3] !== 0 || b[4] !== 0) return null;
          r = mit([v, b[1], b[2], (neg & 3) + (((neg >> k0) & 1) << k2)]);
        } else {
          // XOR → 4 Eingänge: Pins 3 und 4 offen, das Bit des Ausgangs rückt auf Bit 4.
          r = mit([v, b[1], b[2], 0, 0, (neg & 3) + (((neg >> k0) & 1) << k2)]);
        }
      } else return null;
    } else if (art === 3) {
      if (k < 1 || k > k0 || v < -n || v > m || v === b[k]) return null;
      const nb = b.slice();
      nb[k] = v;
      r = mit(nb);
      // Nur eine neue Leitung von einem Baustein kann eine Schleife schließen; eine Änderung, die die Rückführungsregel
      // verletzt, ist keine Lösung, die jemand bauen kann (also auch keine Korrektur).
      if (v > 0 && !ohneKreis(r.bl)) return null;
    } else return null;
    return r;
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
   * Sucher für den Einzelfehler einer Antwort [bl, aus]: die erste Änderung in der Reihenfolge von alleHinweise,
   * nach der die Schaltung nicht schwingt und die volle Punktzahl erreicht (die Korrektur), sonst null. Die Suche
   * hört bei der ersten auf. `weiter(ms)` rechnet höchstens ms Millisekunden und sagt, ob die Suche fertig ist (nur
   * das Zeitfenster, nie das Ergebnis hängt von der Zeit ab); `hinweis()` ist die Korrektur oder null. Für eine
   * Antwort, die ungültig ist, schwingt oder schon die volle Punktzahl hat, gibt es nichts zu suchen.
   *
   * Der Rest sind Abkürzungen, die das Ergebnis nicht ändern, weil sie nur Kandidaten auslassen, die die volle
   * Punktzahl nicht erreichen können. Die Korrektur muss jede Anforderung heilen, die der Punktzahl im Weg steht:
   * jede nicht angerechnete Anforderung mit Punkten und jede nicht erfüllte Anforderung in der Hülle ihrer
   * Voraussetzungen (die „Heilungsmenge“).
   *  - Der Baustein muss in den Kegel der Ausgänge jeder Anforderung der Heilungsmenge hineinwirken; sonst bleibt
   *    sie unverändert (die Werte im Kegel hängen nur vom Kegel ab).
   *  - Für eine verletzte „immer“-Anforderung der Heilungsmenge muss die Korrektur ihr Gegenbeispiel nachgespielt
   *    überstehen (der Ablauf ist ein Weg im Zustandsraum der korrigierten Schaltung); ein „erreichbar“ und ein
   *    „immer“, dessen Bedingung nie eintritt (Ergebnis 2), haben kein Gegenbeispiel.
   * `optionen.ohneAbkuerzung` schaltet sie ab (Tests vergleichen beides).
   */
  function sucher(daten, antwort, optionen) {
    const abkuerzen = !(optionen && optionen.ohneAbkuerzung);
    const fertig = { weiter: () => true, hinweis: () => null };
    // Mit Zeit gibt es keine Suche nach dem Einzelfehler (ADR 0029).
    if (daten.zeit) return fertig;
    const r0 = Array.isArray(antwort) ? bewerteListe(daten, antwort) : false;
    const [bl, aus] = Array.isArray(antwort) ? antwort : [];
    const hoechst = hoechstpunkte(daten);
    if (r0 === false || r0[1][0][0] === 0 || r0[0] >= hoechst) return fertig;
    const n = daten.art.length;
    const anf = daten.anf;
    const voraus = anf.map((a) => a.voraus);
    const erfl = anf.map((a, k) => r0[1][k + 1][0]);
    const heilung = new Set();
    anf.forEach((a, k) => {
      if (a.punkte <= 0 || angerechnet(k, erfl, anf)) return;
      for (const x of [k].concat(huelle(k, voraus))) if (erfl[x] !== 1) heilung.add(x);
    });
    let erlaubt = null;
    const gegenbeispiele = [];
    if (abkuerzen) {
      for (const x of heilung) {
        const kegel = bausteinKegel(bl, aus, anf[x].ausgaenge);
        erlaubt = erlaubt === null ? kegel : new Set([...erlaubt].filter((j) => kegel.has(j)));
        if (anf[x].typ === 1 && erfl[x] === 0) gegenbeispiele.push([anf[x].f, [r0[1][x + 1][2], r0[1][x + 1][3]]]);
      }
    }
    const hinweise = alleHinweise(n, bl);
    let gefunden = null;
    return {
      weiter(ms) {
        const ende = jetzt() + ms;
        while (gefunden === null) {
          const naechster = hinweise.next();
          if (naechster.done) return true;
          const h = naechster.value;
          if (erlaubt && !erlaubt.has(h[1])) continue;
          const k = anwende(n, bl, h);
          if (k === null) continue;
          if (gegenbeispiele.some(([f, gegen]) => !gegenbeispielBehoben(daten, k.bl, aus, gegen, f))) continue;
          const rk = bewerteListe(daten, [k.bl, aus]);
          if (rk !== false && rk[1][0][0] !== 0 && rk[0] >= hoechst) gefunden = h;
          else if (jetzt() >= ende) return false;
        }
        return true;
      },
      hinweis: () => gefunden,
    };
  }

  /** Die Korrektur des Einzelfehlers (siehe sucher) in einem Zug, oder null. */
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

  const TYP_WORT = ['UND', 'NAND', 'ODER', 'NOR', 'XOR', 'NICHT', 'RS', 'Q', 'Merker'];

  /**
   * Die Korrektur in der Sprache der Lernenden. bl = Antwort der abgegebenen Schaltung,
   * h = Hinweis; die Bausteine heißen wie im Editor (ids = Id je Baustein in der Reihenfolge von bl).
   * Ein fremder Eingang (-(n+1) in bl) zählt als angeschlossen, aber falsch.
   */
  function korrekturText(aufgabe, ids, bl, h) {
    const [art, j, k, v] = h;
    const b = bl[j - 1];
    const t = b[0];
    const k0 = NE[t - 1];
    const pin = (p) => `Eingang${t === 7 ? (p === 1 ? ' S' : ' R') : k0 === 1 ? '' : ' ' + p} von ${ids[j - 1]}`;
    const quelle = (q) => (q < 0 ? geraet(aufgabe.eingaenge[-q - 1]) : ids[q - 1]);
    if (art === 1) {
      const da = (b[k0 + 1] >> k) & 1;
      const wo = k < k0 ? `Am ${pin(k + 1)}` : `Am Ausgang von ${ids[j - 1]}`;
      return da ? `${wo} ist eine Negation zu viel.` : `${wo} fehlt eine Negation.`;
    }
    if (art === 2) {
      return t === 7
        ? `Bei ${ids[j - 1]} sind die Eingänge S und R vertauscht.`
        : `${ids[j - 1]} ist kein ${TYP_WORT[t - 1]}, sondern ein ${TYP_WORT[v - 1]}.`;
    }
    const alt = b[k];
    if (v === 0) return `${pin(k)} sollte nicht angeschlossen sein.`;
    const wie = alt === 0 ? 'nicht' : 'falsch';
    return `${pin(k)} ist ${wie} angeschlossen; dorthin gehört ${quelle(v)}.`;
  }

  /** Name einer Anforderung in Berichten: ihr Text, ohne Text (oder leer) ihre Id. */
  const anfName = (a) => a.text || a.id;

  /**
   * Bericht zu einer Schaltung aus dem Ergebnis eines Prüfkerns (lk_bewerte oder
   * bewerteListe). netz = LogoSim.uebersetze(aufgabe, schaltung); bei Fehlern im
   * Netz gibt es kein Ergebnis (null). ms = Rechenzeit des Prüfkerns. hinweis = die Korrektur des Einzelfehlers
   * (sucheKorrektur) oder null; sie ändert die Punkte nie, der Bericht nennt sie nur.
   * bericht = { gueltig, fehler, punkte, hoechstpunkte, schwingt, zustaende, ms,
   *   ergebnisse: [{ id, text, punkte, erfuellt, erreicht,
   *                  nicht_angerechnet, grund,             // erfüllt, aber 0 Punkte
   *                  start, ablauf, gegenbeispiel }],      // nur bei verletzter Anforderung
   *   korrektur: { text, hinweis, baustein } }                // nur bei einem Einzelfehler
   * ergebnisse[0] ist die eingebaute Anforderung „stabil“ (schwingt nicht, 0 Punkte).
   */
  function berichtAus(aufgabe, netz, ergebnis, ms, hinweis) {
    const anf = aufgabe.anforderungen || [];
    const hoechstpunkte = anf.reduce((s, a) => s + (a.punkte || 0), 0);
    const leer = { gueltig: false, fehler: netz.fehler, ergebnisse: [], punkte: 0, hoechstpunkte, schwingt: false, zustaende: 0, ms: 0 };
    if (netz.fehler.length) return leer;
    if (ergebnis === false) return { ...leer, fehler: ['Prüfkern: Schaltung ungültig oder zu groß.'], ms };
    const [punkte, liste, zustaende] = ergebnis;
    const schwingt = liste[0][0] === 0;
    const gegenbeispiel = (k) => {
      const [, , start, ablauf, zeit] = liste[k];
      // Ein fünftes Element gibt es nur mit Zeit: Dann beschreibt die Spur den Ablauf, nicht Eingangswechsel allein.
      if (zeit) return zeitKern().gegenbeispiel(aufgabe, netz, liste[k], k === 0 ? null : anf[k - 1]);
      return { start, ablauf, gegenbeispiel: gegenbeispielText(aufgabe, netz, start, ablauf) };
    };
    const ergebnisse = [STABIL].concat(anf.map((a) => ({ id: a.id, text: a.text, punkte: a.punkte || 0 }))).map((basis, k) => {
      const [erf, erreicht, start, ablauf] = liste[k];
      // erf 2: nicht verletzt, aber die Bedingung tritt nie ein; kein Gegenbeispiel, zählt nicht.
      const r = { ...basis, erfuellt: erf !== 0, erreicht };
      if (erf === 0 && (k === 0 || anf[k - 1].art === 'immer' || liste[k][4])) {
        const g = gegenbeispiel(k);
        const schwinger = g.schwinger;
        delete g.schwinger;
        Object.assign(r, g);
        if (k === 0) {
          // Schwingen: den Ablauf nachspielen und die Bausteine nennen, die
          // ständig hin- und herschalten (Ids, im Editor markierbar).
          let z = schwinger ? { schwinger } : LogoSim.einschalten(netz, start);
          if (!schwinger) for (const [i] of ablauf) if (z.stabil) z = LogoSim.schritt(netz, z, i);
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
          // nicht erfüllte in der Hülle der Voraussetzungen. Fehlt keine, trifft es die Anforderung selbst:
          // Ihre Bedingung tritt nie ein (Ergebnis 2).
          const index = new Map(anf.map((a, i) => [a.id, i]));
          const voraus = anf.map((a) => (a.setzt_voraus || []).map((v) => index.get(v)));
          const fehlend = huelle(k - 1, voraus).filter((v) => liste[v + 1][0] !== 1).sort((x, y) => x - y)[0];
          r.grund = fehlend === undefined
            ? (erf === 2 ? GRUND_NIE : 'Voraussetzung fehlt')
            : (liste[fehlend + 1][0] === 2
              ? `Die Situation, die „${anfName(anf[fehlend])}“ prüft, kommt in dieser Schaltung nie vor.`
              : `„${anfName(anf[fehlend])}“ ist nicht erfüllt.`);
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
    if (hinweis) {
      const [bl] = LogoSim.antwortAusNetz(netz);
      bericht.korrektur = {
        text: korrekturText(aufgabe, netz.plan.map((b) => b.id), bl, hinweis),
        hinweis,
        baustein: netz.plan[hinweis[1] - 1].id,
      };
    }
    return bericht;
  }

  /**
   * Bericht zu einer Schaltung, bewertet mit dem JS-Kern. `daten` (aus aufgabeDaten)
   * darf für mehrere Schaltungen derselben Aufgabe wiederverwendet werden.
   * Erreicht die Schaltung nicht die volle Punktzahl, sucht der Bericht den Einzelfehler (sucheKorrektur) und
   * nennt seine Korrektur; die Punkte sind immer die von bewerteListe. ms misst die Suche und die Bewertung.
   * `fremde`: die Schaltung darf Ein- und Ausgänge haben, die die Aufgabe nicht kennt (Lösungen von Lernenden, siehe
   * LogoSim.uebersetze); die Anforderungen sehen sie nie.
   */
  function bericht(aufgabe, schaltung, daten, vorgabe, fremde) {
    const netz = uebersetze(aufgabe, schaltung, fremde);
    if (netz.fehler.length) return berichtAus(aufgabe, netz, null, 0);
    const d = daten || aufgabeDaten(aufgabe);
    const antwort = LogoSim.antwortAusNetz(netz);
    const t0 = jetzt();
    // vorgabe: eine schon gefundene Korrektur (oder null für „keine“); ohne sie sucht der Bericht selbst.
    const hinweis = vorgabe === undefined ? sucheKorrektur(d, antwort) : vorgabe;
    const ergebnis = bewerteListe(d, antwort);
    return berichtAus(aufgabe, netz, ergebnis, Math.round(jetzt() - t0), hinweis);
  }

  // ------------------------------------------------------------------
  // Verhalten zweier Schaltungen vergleichen
  // ------------------------------------------------------------------
  /**
   * Verhalten sich zwei Schaltungen derselben Aufgabe gleich? Gleich heißt: Bei jeder Folge von Eingangswechseln,
   * beginnend beim Einschalten (jede Stellung der Schalter), zeigen beide nach jedem Schritt dieselben Ausgänge. Eine
   * Schaltung, die einmal nicht einschwingt, zeigt „schwingt“: Wie bei der Bewertung (bewerteListe) ist dann nichts
   * weiter prüfbar, schwingen beide an derselben Stelle, gilt das als gleich, schwingt nur eine, ist es ein Unterschied.
   * Breitensuche über die erreichbaren Paare von Zuständen (dieselbe Zustandsdarstellung und dasselbe Einschwingen wie
   * bewerteListe); der erste Unterschied hat deshalb die kürzeste Folge.
   *
   * Ergebnis: { gleich: true, zustaende } | { gleich: false, folge: [Text je Schritt], alt, neu } mit den Ausgängen
   * beider Schaltungen nach der Folge | { unbestimmt: text } (zu groß oder eine Schaltung ungültig).
   */
  function vergleiche(aufgabe, alt, neu) {
    // Die Suche kennt Zeit nur als Ereignis: Zwei Schaltungen mit verschiedenen Zeiten sähen gleich aus.
    if (mitZeit(aufgabe)) return { unbestimmt: 'Mit Zeitbausteinen lässt sich das Verhalten zweier Schaltungen nicht vergleichen.' };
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
      // Weg zurück bis zum Startzustand (wie weg in bewerteListe).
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
  // Der Editor bewertet im Browser; das Antwortfeld trägt die Auswertung „punkte;z;text“. Maxima
  // (kern/logo-abnahme.mac) rechnet nicht nach, sondern prüft nur, dass z zu Zahlenliste, Punkten, Text, der
  // Kennung der Frage und dem Schlüssel passt, den nur die Frage kennt. Die Punkte stehen sofort fest; nur die
  // Zeile „Nur ein Fehler“ im Text kann später dazukommen. Beide Seiten
  // müssen das Gleiche rechnen: der Hash steht in gemeinsam/kern/auswertung.js.

  /** Die Rückmeldung als Text: der Einzelfehler und was nicht erfüllt ist (die Punkte zeigt Maxima selbst). */
  function rueckmeldungsText(b) {
    if (!b.gueltig) return 'Die Lösung kann nicht geprüft werden.';
    if (b.schwingt) return 'Die Schaltung schwingt, deshalb gibt es keine Punkte.';
    const teile = [];
    if (b.korrektur) {
      teile.push(`Nur ein Fehler: ${b.korrektur.text} Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl.`);
    }
    const verletzt = b.ergebnisse.filter((r, k) => k > 0 && !r.erfuellt && r.punkte > 0);
    if (verletzt.length) teile.push(`Nicht erfüllt: ${verletzt.map((r) => `„${anfName(r)}“`).join(', ')}.`);
    return teile.join(' ');
  }

  /**
   * Die Auswertung „punkte;z;text“ zu einem Bericht (siehe bericht). antwort ist die Zahlenliste
   * [bl, aus], wie der Editor sie ins Antwortfeld schreibt.
   * Ohne Feedback der Aufgabe bleibt der Text leer: Maxima zeigt dann nur die Punkte.
   */
  function auswertungText(aufgabe, b, antwort, kennung, schluessel) {
    const punkte = b.gueltig ? b.punkte : 0;
    const text = aufgabe.anzeige && aufgabe.anzeige.feedback === true ? bereinigeText(rueckmeldungsText(b)) : '';
    return ElektroAuswertung.formatiere(punkte, kennzeichen(schluessel, kennung, antwort.flat(Infinity), punkte, text), text);
  }

  /**
   * Hält die Auswertung für die STACK-Frage aktuell. `aendere(schaltung, schreibe)` bewertet und sucht den
   * Einzelfehler zunächst in einem Zug; zu jeder Änderung geht sofort eine Auswertung mit den endgültigen Punkten an
   * schreibe(antwortText, auswertung). Wird die Suche innerhalb von budgetMs fertig, ist es genau eine (mit der
   * Korrektur, wenn es eine gibt). Sonst geht zuerst die Auswertung ohne die Zeile „Nur ein Fehler“ hinaus, danach läuft
   * die Suche in Stücken (setTimeout); findet sie eine Korrektur, folgt genau eine zweite Auswertung mit ihr (gleiche
   * Punkte), sonst bleibt es bei der ersten. Ohne anzeige.feedback bleibt der Text leer, dann wird nichts gesucht.
   * Eine neue Änderung verwirft die laufende Suche. Ungültige Schaltungen werfen wie LogoSim.antwortListe.
   */
  function auswerter(aufgabe, kennung, schluessel, optionen) {
    const daten = aufgabeDaten(aufgabe);
    const budget = optionen && optionen.budgetMs !== undefined ? optionen.budgetMs : 150;
    const stueck = (optionen && optionen.stueckMs) || 20;
    const warte = (optionen && optionen.warte) || ((f) => setTimeout(f, 0));
    const mitText = !!(aufgabe.anzeige && aufgabe.anzeige.feedback === true);
    let lauf = 0;
    return {
      aendere(schaltung, schreibe) {
        const meins = ++lauf;
        const netz = uebersetze(aufgabe, schaltung, true);
        if (netz.fehler.length) throw new Error('Schaltung ungültig: ' + netz.fehler.join(' '));
        const antwort = LogoSim.antwortAusNetz(netz);
        const antwortText = JSON.stringify(antwort);
        const schreibeMit = (hinweis) => schreibe(
          antwortText, auswertungText(aufgabe, bericht(aufgabe, schaltung, daten, hinweis, true), antwort, kennung, schluessel));
        const such = sucher(daten, mitText ? antwort : false);
        if (such.weiter(budget)) { schreibeMit(such.hinweis()); return; }
        schreibeMit(null);
        const weiter = () => {
          if (meins !== lauf) return;
          if (such.weiter(stueck)) {
            if (such.hinweis() !== null) schreibeMit(such.hinweis());
            return;
          }
          warte(weiter);
        };
        warte(weiter);
      },
    };
  }

  const api = { GRENZE, uebersetze, aufgabeDaten, vergleiche, bewerteListe, sucher, sucheKorrektur, kennzeichen, bereinigeText, auswertungText, auswerter, bericht, berichtAus, gegenbeispielText, korrekturText, STABIL,
    // für kern/logo-teil.js, kern/logo-zeitpruef.js und die Kerntests
    intern: { hoechstpunkte, alleHinweise, anwende, praedikat, ausgaengeIn, geraet, ausgabeText, schrittWort, jetzt } };
  return api;
});
