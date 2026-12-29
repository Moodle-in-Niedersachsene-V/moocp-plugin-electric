/*
 * Bewertung der Logikaufgaben mit Zeitbausteinen (docs/adr/0029): `immer` über die Zustandssuche, in der jeder Ablauf
 * einer Zeit und jedes Schalten der Uhren ein Ereignis ist, `zeitablauf` als exakt nachgerechneter Ablauf. Die Regeln
 * für Punkte, Voraussetzungen und Bedingung sind die von bewerteListe in kern/logo-pruef.js. Maxima rechnet keine Zeit.
 *
 * Das Laden setzt LogoPruef.zeit; davor müssen auswertung.js, kalender.js, logo-sim.js, logo-zeit.js, logo-pruef.js,
 * erkundung.js und zeitablauf.js geladen sein. Läuft unverändert in Node, im Browser und in QuickJS.
 *
 *   aufgabeDaten(aufgabe) → daten   wie LogoPruef.aufgabeDaten; wirft bei `erreichbar`, fehlendem `beginn`, Formfehlern
 *   bewerteListe(daten, antwort)    wie LogoPruef.bewerteListe; auch mit den Daten einer Aufgabe ohne Zeit, dann
 *                                   dasselbe Ergebnis. Ein Ablauf nennt außer [eingang, wert] auch ['ab', baustein],
 *                                   ['uhr', werte, impuls] und ['pulsende']; mit Zeit hat eine verletzte Zeile ein
 *                                   fünftes Element: { uhren, impuls } (Schaltuhren beim Einschalten) oder
 *                                   { spur, grund }.
 *   gegenbeispiel(aufgabe, netz, zeile, anforderung) → { gegenbeispiel: Zeilen, spur: [Schritte], schwinger? }
 *   mutationen(aufgabe)             Sätze zu Zeitparametern der Musterlösung, die keine Anforderung bemerkt
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) {
    module.exports = fabrik(require('./logo-sim.js'), require('./logo-pruef.js'), require('./logo-zeit.js'),
      require('../../gemeinsam/kern/erkundung.js'), require('../../gemeinsam/kern/zeitablauf.js'),
      require('../../gemeinsam/kern/auswertung.js'), require('../../gemeinsam/kern/kalender.js'));
  } else {
    wurzel.LogoZeitPruef = fabrik(wurzel.LogoSim, wurzel.LogoPruef, wurzel.LogoZeit, wurzel.ElektroErkundung,
      wurzel.ElektroZeitablauf, wurzel.ElektroAuswertung, wurzel.ElektroKalender);
  }
})(typeof self !== 'undefined' ? self : this, function (LogoSim, LogoPruef, LogoZeit, ElektroErkundung, ElektroZeitablauf, ElektroAuswertung, ElektroKalender) {
  'use strict';

  for (const [modul, name] of [[LogoSim, 'logo-sim.js'], [LogoPruef, 'logo-pruef.js'], [LogoZeit, 'logo-zeit.js'],
    [ElektroErkundung, 'erkundung.js'], [ElektroZeitablauf, 'zeitablauf.js'], [ElektroAuswertung, 'auswertung.js'],
    [ElektroKalender, 'kalender.js']]) {
    if (!modul) throw new Error('LogoZeitPruef: ' + name + ' muss vorher geladen sein.');
  }
  const { praedikat, ausgaengeIn, geraet, ausgabeText, schrittWort } = LogoPruef.intern;
  const { angerechnet, huelle } = ElektroAuswertung;

  /** So viele Ereignisse darf die Prüfung der Zeitparameter insgesamt rechnen; so bleibt ihre Dauer begrenzt. */
  const PRUEF_EREIGNISSE = 100000;

  // ------------------------------------------------------------------
  // Aufgabe → Daten
  // ------------------------------------------------------------------
  function aufgabeDaten(aufgabe) {
    const namen = LogoSim.namensraum(aufgabe);
    const anf = aufgabe.anforderungen || [];
    const index = new Map(anf.map((a, k) => [a.id, k]));
    const eingaenge = aufgabe.eingaenge || [];
    const art = eingaenge.map((e) => {
      if (!(e.art in LogoSim.ARTEN)) throw new Error(`Eingang ${e.id}: unbekannte Art ${e.art}`);
      return LogoSim.ARTEN[e.art];
    });
    const bedienbar = new Map();
    eingaenge.forEach((e, i) => { bedienbar.set(e.id, i); if (e.name) bedienbar.set(e.name, i); });
    const liste = anf.map((a) => {
      const voraus = (a.setzt_voraus || []).map((v) => {
        if (!index.has(v)) throw new Error(`Anforderung ${a.id}: unbekannte Voraussetzung ${v}`);
        return index.get(v);
      });
      const gemeinsam = { punkte: a.punkte || 0, voraus, ausgaenge: [], bed: null };
      if (a.art === 'zeitablauf') {
        if (a.beginn === undefined || a.beginn === null) {
          throw new Error(`Anforderung ${a.id}: beginn fehlt (Datum und Uhrzeit beim Einschalten, etwa 2026-03-02T08:00:00).`);
        }
        const fehler = ElektroZeitablauf.pruefeForm(a, { bedienbar, groessen: namen });
        if (fehler.length) throw new Error(`Anforderung ${a.id}: ${fehler[0]}`);
        return { ...gemeinsam, typ: 3, anforderung: a };
      }
      if (a.art === 'erreichbar') {
        throw new Error(`Anforderung ${a.id}: „erreichbar“ gibt es in Aufgaben mit Zeitbausteinen nicht; dafür ist „zeitablauf“ da.`);
      }
      if (a.art !== 'immer') throw new Error(`Anforderung ${a.id}: unbekannte Art ${a.art}`);
      const baum = LogoSim.parse(a.ausdruck, namen);
      const bed = baum.op === '->' ? praedikat(baum.l) : null;
      return { ...gemeinsam, typ: 1, f: praedikat(baum), bed, ausgaenge: ausgaengeIn(baum) };
    });
    return { zeit: true, art, nAus: (aufgabe.ausgaenge || []).length, anf: liste, grenze: LogoPruef.GRENZE, namen, bedienbar };
  }

  // ------------------------------------------------------------------
  // Zahlenliste → Netz
  // ------------------------------------------------------------------
  const nachCode = () => new Map(Object.entries(LogoSim.TYPEN).map(([name, typ]) => [typ.code, { name, typ }]));

  /** Die Parameter zu ihren Zahlen, oder null, wenn die Zahlen keine Parameter sind (manipulierte Antwort). */
  function parAus(name, zahlen) {
    if (!zahlen.every(Number.isInteger)) return null;
    const par = LogoZeit.zahlenZuPar(name, zahlen);
    if (LogoZeit.pruefePar(name, par).length) return null;
    return JSON.stringify(LogoZeit.parZuZahlen(name, par)) === JSON.stringify(zahlen) ? par : null;
  }

  /** Netz für LogoZeit aus der Antwort [bl, aus], oder null, wenn sie ungültig ist (wie gueltig in logo-pruef.js). */
  function netzAus(art, nAus, antwort) {
    if (!(Array.isArray(antwort) && antwort.length === 2)) return null;
    const [bl, aus] = antwort;
    if (!(Array.isArray(bl) && Array.isArray(aus)) || aus.length !== nAus) return null;
    const m = bl.length;
    const n = art.length;
    const typen = nachCode();
    const plan = [];
    for (const [j, b] of bl.entries()) {
      const eintrag = Array.isArray(b) ? typen.get(b[0]) : undefined;
      if (!eintrag) return null;
      const { name, typ } = eintrag;
      const k = typ.eingaenge;
      if (b.length !== 2 + k + (typ.parZahl || 0)) return null;
      const neg = b[1 + k];
      if (!(Number.isInteger(neg) && neg >= 0 && neg < 2 ** (1 + k))) return null;
      const quellen = [];
      for (let i = 1; i <= k; i++) {
        const q = b[i];
        if (!(Number.isInteger(q) && q >= -(n + 1) && q <= m)) return null;
        quellen.push(q === 0 ? null : q > 0 ? { art: 'b', i: q - 1 } : q === -(n + 1) ? { art: 'x' } : { art: 'e', i: -q - 1 });
      }
      const baustein = { id: 'B' + (j + 1), typ: name, quellen, negEin: quellen.map((q, i) => (neg >> i) & 1), negAus: (neg >> k) & 1 };
      if (typ.parZahl !== undefined) {
        baustein.par = parAus(name, b.slice(2 + k));
        if (baustein.par === null) return null;
      }
      plan.push(baustein);
    }
    for (const j of aus) if (!(Number.isInteger(j) && j >= 1 && j <= m)) return null;
    const quellen = plan.map((b) => b.quellen.filter((q) => q !== null && q.art === 'b').map((q) => q.i));
    if (LogoSim.kreiseOhneMerker(quellen, plan.map((b) => b.typ === 'Q' || b.typ === 'M')).length) return null;
    return { plan, ausgaenge: aus.map((j) => ({ block: j - 1 })) };
  }

  const signale = (art, p) => p.map((x, i) => x ^ (art[i] === 1 ? 1 : 0));
  const mitImpuls = (werte, impuls) => werte.map((w, i) => w | impuls[i]);

  // ------------------------------------------------------------------
  // Maschine für `immer` (ohne Zeitpunkte)
  // ------------------------------------------------------------------
  // Zustand { p: Eingänge betätigt, s: LogoZeit-Zustand, uhr: Werte der Schaltuhren, puls: Impulse, die gerade
  // anstehen, oder null }. Ereignisse: { art: 'e', i } | { art: 'ab', b, was } | { art: 'uhr', werte, impuls } |
  // { art: 'pulsende' }. Während eines Impulses kann nur er enden oder, gleichzeitig fällig, eine Zeit ablaufen.
  const pegel = (uhr, puls) => (puls ? mitImpuls(uhr, puls) : uhr);

  /** Die möglichen Einschaltzeitpunkte der Uhren: jede Stellung, dazu jeder Zeitpunkt genau auf einem Impuls. */
  function uhrStarts(graph) {
    const starts = graph.starts.map((uhr) => ({ uhr, puls: null }));
    const bekannt = new Set();
    for (const folgen of Object.values(graph.folgen)) {
      for (const f of folgen) {
        const k = f.werte.join('') + '*' + f.impuls.join('');
        if (!f.impuls.includes(1) || bekannt.has(k)) continue;
        bekannt.add(k);
        starts.push({ uhr: f.werte, puls: f.impuls });
      }
    }
    return starts;
  }

  function immerMaschine(netz, art, nAus) {
    const graph = LogoZeit.uhrGraph(netz);
    const umwelt = (uhr) => ({ zeit: 0, uhr, keim: 0 });
    const ausgaenge = (z) => netz.ausgaenge.slice(0, nAus).map((a) => z.s.w[a.block]);

    const schalter = [];
    art.forEach((a, i) => { if (a === 2) schalter.push(i); });
    const starts = [];
    for (let k = 0; k < 2 ** schalter.length; k++) {
      const p = art.map(() => 0);
      schalter.forEach((pos, j) => { p[pos] = Math.floor(k / 2 ** j) % 2; });
      for (const u of uhrStarts(graph)) starts.push({ p, uhr: u.uhr, puls: u.puls });
    }

    /** { z, stabil, schwinger } */
    const ergebnis = (r, p, uhr, puls) => ({ z: { p, s: r.zustand, uhr, puls }, stabil: r.stabil, schwinger: r.schwinger });
    const einschalten = (p, uhr, puls) =>
      ergebnis(LogoZeit.einschalten(netz, signale(art, p), umwelt(pegel(uhr, puls))), p, uhr, puls);

    function tue(z, e) {
      let { p, s, uhr, puls } = z;
      if (e.art === 'e') {
        p = p.slice();
        p[e.i] ^= 1;
      } else if (e.art === 'ab') s = LogoZeit.laeuftAb(netz, s, e.b, umwelt(pegel(uhr, puls))).zustand;
      else if (e.art === 'uhr') {
        uhr = e.werte;
        puls = e.impuls.includes(1) ? e.impuls : null;
      } else puls = null;
      return ergebnis(LogoZeit.rechne(netz, s, signale(art, p), umwelt(pegel(uhr, puls))), p, uhr, puls);
    }

    function moegliche(z) {
      const ablaeufe = LogoZeit.ausstehend(netz, z.s).map((a) => ({ art: 'ab', b: a.b, was: a.art }));
      if (z.puls) return [{ art: 'pulsende' }].concat(ablaeufe);
      const liste = z.p.map((x, i) => ({ art: 'e', i })).concat(ablaeufe);
      for (const f of graph.folgen[z.uhr.join('')] || []) liste.push({ art: 'uhr', werte: f.werte, impuls: f.impuls });
      return liste;
    }

    const stabil = (r) => (r.stabil ? r.z : null);
    return {
      startWerte: starts,
      einschalten,
      tue,
      ausgaenge,
      starts: () => starts.map((x) => stabil(einschalten(x.p, x.uhr, x.puls))),
      moegliche,
      schritt: (z, e) => stabil(tue(z, e)),
      schluessel: (z) => z.p.join('') + '|' + LogoZeit.schluessel(netz, z.s) + '|' + z.uhr.join('') +
        (z.puls ? '*' + z.puls.join('') : ''),
      beobachte: (z) => z.p.concat(ausgaenge(z)),
    };
  }

  // ------------------------------------------------------------------
  // Maschine für `zeitablauf` (mit Zeitpunkten, Zufall dreiwertig)
  // ------------------------------------------------------------------
  // Zustand { p, s, uhr: Werte der Schaltuhren, uhrBis: die zuletzt abgearbeitete Kalenderzeit (Schaltpunkte danach
  // stehen aus, auch die zur laufenden Zeit), versatz: Kalenderzeit minus Laufzeit, puls: Impulse oder null }.
  function ablaufMaschine(netz, art, daten, zaehle) {
    const umwelt = (zeit, z) => ({ zeit, uhr: pegel(z.uhr, z.puls), keim: 1, unbestimmt: true });
    const nachher = (z, r) => (r.stabil ? { ...z, s: r.zustand } : null);
    const rechne = (z, zeit) => nachher(z, LogoZeit.rechne(netz, z.s, signale(art, z.p), umwelt(zeit, z)));
    /** Die Impulse, die genau zur Kalenderzeit `uhr` kommen, oder null. */
    const impulsBei = (uhr) => {
      const n = LogoZeit.naechsterSchaltpunkt(netz, uhr - 1);
      return n !== null && n.bei === uhr && n.impuls.includes(1) ? n.impuls : null;
    };
    const uhrNeu = (z, werte, puls, zeit) => rechne({ ...z, uhr: werte, puls }, zeit);
    /** Vor einer Bedienung ist ein anstehender Impuls vorbei. */
    const ohneImpuls = (z, zeit) => (z.puls ? rechne({ ...z, puls: null }, zeit) : z);
    const baeume = new Map();
    const wertVon = (baum, z) => {
      switch (baum.op) {
        case 'konst': return baum.w ? 1 : 0;
        case 'var': return baum.v.art === 'e' ? z.p[baum.v.i] : z.s.w[netz.ausgaenge[baum.v.k].block];
        case 'nicht': { const x = wertVon(baum.x, z); return x === 2 ? 2 : 1 - x; }
        default: {
          const l = wertVon(baum.l, z);
          const r = wertVon(baum.r, z);
          if (baum.op === 'und') return l === 0 || r === 0 ? 0 : l === 2 || r === 2 ? 2 : 1;
          const a = baum.op === '->' && l !== 2 ? 1 - l : l;
          return a === 1 || r === 1 ? 1 : a === 2 || r === 2 ? 2 : 0;
        }
      }
    };

    return {
      einschalten(betaetigt, uhr) {
        const p = art.map(() => 0);
        for (const name of betaetigt) p[daten.bedienbar.get(name)] = 1;
        const z = { p, s: null, uhr: LogoZeit.uhren(netz, uhr), uhrBis: uhr, versatz: uhr, puls: impulsBei(uhr) };
        return [nachher(z, LogoZeit.einschalten(netz, signale(art, p), umwelt(0, z)))];
      },
      stelle(z, namen, wert, zeit) {
        const vorher = ohneImpuls(z, zeit);
        if (vorher === null) return [null];
        const p = vorher.p.slice();
        for (const name of namen) p[daten.bedienbar.get(name)] = wert;
        return [rechne({ ...vorher, p }, zeit)];
      },
      stelleUhr(z, uhr, zeit) {
        // Genau auf einen Schaltpunkt gestellt, gibt es seinen Impuls; übersprungene Impulse gibt es nicht.
        const vorher = ohneImpuls(z, zeit);
        if (vorher === null) return [null];
        return [uhrNeu({ ...vorher, uhrBis: uhr, versatz: uhr - zeit }, LogoZeit.uhren(netz, uhr), impulsBei(uhr), zeit)];
      },
      naechste(z, zeit) {
        const faellig = [];
        const n = LogoZeit.naechsterSchaltpunkt(netz, z.uhrBis);
        if (n !== null) faellig.push({ frist: n.bei - z.versatz, ereignis: { art: 'uhr', punkt: n } });
        for (const a of LogoZeit.ausstehend(netz, z.s)) faellig.push({ frist: a.frist, ereignis: { art: 'ab', b: a.b } });
        if (z.puls) faellig.push({ frist: zeit, ereignis: { art: 'pulsende' } });
        if (!faellig.length) return null;
        const frist = Math.min(...faellig.map((f) => f.frist));
        return { frist, ereignisse: faellig.filter((f) => f.frist === frist).map((f) => f.ereignis) };
      },
      fuehreAus(z, e, zeit) {
        zaehle();
        if (e.art === 'pulsende') return [rechne({ ...z, puls: null }, zeit)];
        if (e.art === 'uhr') {
          const puls = e.punkt.impuls.includes(1) ? e.punkt.impuls : null;
          return [uhrNeu({ ...z, uhrBis: e.punkt.bei }, e.punkt.werte, puls, zeit)];
        }
        return [rechne({ ...z, s: LogoZeit.laeuftAb(netz, z.s, e.b, umwelt(zeit, z)).zustand }, zeit)];
      },
      wert(z, ausdruck) {
        let baum = baeume.get(ausdruck);
        if (baum === undefined) {
          baum = LogoSim.parse(ausdruck, daten.namen);
          baeume.set(ausdruck, baum);
        }
        return wertVon(baum, z);
      },
      // Kanonisch: die nächsten Fristen statt der Startzeiten, aus denen sie entstanden sind. Mit Phase und zuletzt
      // gelesenem Trg legt eine Frist auch alle folgenden fest.
      schluessel: (z) => [z.p.join(''), LogoZeit.schluessel(netz, z.s),
        LogoZeit.ausstehend(netz, z.s).map((a) => a.b + ':' + a.frist).join(','),
        z.versatz, z.uhrBis, z.puls ? z.puls.join('') : ''].join('|'),
    };
  }

  // ------------------------------------------------------------------
  // Bewerten
  // ------------------------------------------------------------------
  /** Die Prüfungen der Suche zu den Anforderungen; je Anforderung ihre Plätze in der Liste. */
  function pruefungenZu(anf, n) {
    const pruefungen = [];
    // Vor dem Einschalten sind die Ausgänge 0; die Eingänge stehen schon so.
    const argumente = (vorher, nachher, e) => [e === null ? nachher.slice(0, n) : vorher.slice(0, n), vorher.slice(n), nachher.slice(0, n), nachher.slice(n)];
    const neu = (art, pruefe) => pruefungen.push({ art, pruefe }) - 1;
    const plaetze = anf.map((a) => {
      if (a.typ === 3) return {};
      if (a.typ === 2) {
        return { f: neu('erreichbar', (v, x) => { const p = x.slice(0, n); const aus = x.slice(n); return a.f(p, aus, p, aus); }) };
      }
      return {
        f: neu('immer', (v, x, e) => a.f(...argumente(v, x, e))),
        bed: a.bed === null ? undefined : neu('erreichbar', (v, x, e) => a.bed(...argumente(v, x, e))),
      };
    });
    return { pruefungen, plaetze };
  }

  /** Spur der Suche → [Eingänge auf Ein beim Einschalten (ab 1), Ablauf, Uhren beim Einschalten]. */
  function wegAus(spur) {
    const p = spur.start.p.slice();
    const ein = [];
    p.forEach((x, i) => { if (x === 1) ein.push(i + 1); });
    const ablauf = spur.ablauf.map((e) => {
      if (e.art === 'e') {
        p[e.i] ^= 1;
        return [e.i + 1, p[e.i]];
      }
      if (e.art === 'ab') return ['ab', e.b + 1];
      if (e.art === 'uhr') return ['uhr', e.werte, e.impuls];
      return ['pulsende'];
    });
    return [ein, ablauf, { uhr: spur.start.uhr, puls: spur.start.puls }];
  }

  function bewerteListe(daten, antwort) {
    const { art, nAus, anf } = daten;
    const netz = netzAus(art, nAus, antwort);
    if (netz === null) return false;
    const m = immerMaschine(netz, art, nAus);
    const { pruefungen, plaetze } = pruefungenZu(anf, art.length);
    const suche = ElektroErkundung.erkunde(m, pruefungen, daten.grenze === undefined ? LogoPruef.GRENZE : daten.grenze);
    suche.laufe();
    const r = suche.ergebnis;
    if (r.status === 'grenze') return false;

    const zeile = (erf, punkte, weg, zusatz) => {
      const z = [erf, punkte, weg ? weg[0] : [], weg ? weg[1] : []];
      if (zusatz) z.push(zusatz);
      return z;
    };
    const uhren = (weg) => (daten.zeit ? { uhren: weg[2].uhr, impuls: weg[2].puls } : null);

    let instab = null;
    if (r.status === 'schwingt') {
      if (r.schwingt.start === null) {
        const start = m.startWerte[r.schwingt.startNr];
        instab = [start.p.map((x, i) => (x === 1 ? i + 1 : 0)).filter((i) => i > 0), [], { uhr: start.uhr, puls: start.puls }];
      } else instab = wegAus(r.schwingt);
      // Schwingt schon das Einschalten, ist nichts prüfbar.
      if (r.schwingt.start === null) return [0, [zeile(0, 0, instab, uhren(instab))].concat(anf.map(() => [1, 0, [], []])), 0];
    }

    const ergebnisse = anf.map((a, k) => {
      if (a.typ === 3) {
        const z = ElektroZeitablauf.pruefe(a.anforderung, ablaufMaschine(netz, art, daten, () => {}));
        return { erf: z.erfuellt ? 1 : 0, zusatz: z.erfuellt ? null : { spur: z.spur, grund: z.grund } };
      }
      const p = r.pruefungen[plaetze[k].f];
      if (a.typ === 2) return { erf: p.erfuellt === true ? 1 : 0 };
      if (p.erfuellt === false) {
        const weg = wegAus(p.spur);
        return { erf: 0, weg, zusatz: uhren(weg) };
      }
      const bed = plaetze[k].bed;
      // 2: nicht verletzt, aber die Bedingung der Implikation tritt nie ein.
      return { erf: bed !== undefined && r.pruefungen[bed].erfuellt !== true ? 2 : 1 };
    });
    const erfl = ergebnisse.map((e) => e.erf);
    const erg = anf.map((a, k) => zeile(erfl[k], instab === null && angerechnet(k, erfl, anf) ? a.punkte : 0, ergebnisse[k].weg, ergebnisse[k].zusatz));
    const stabil = instab === null ? [1, 0, [], []] : zeile(0, 0, instab, uhren(instab));
    return [erg.reduce((s, e) => s + e[1], 0), [stabil].concat(erg), r.zustaende];
  }

  // ------------------------------------------------------------------
  // Gegenbeispiel in Worten
  // ------------------------------------------------------------------
  const zeitText = (schritt) => `Bei ${String(schritt.bei).replace('.', ',')} s` +
    (schritt.uhr === null ? '' : ` (${ElektroKalender.anzeige(schritt.uhr)})`);

  function spurVonAblauf({ spur, grund }) {
    const zeilen = spur.map((s, i) => (i === 0 || s.text === grund ? s.text : `${zeitText(s)}: ${s.text}`));
    if (grund && !spur.some((s) => s.text === grund)) zeilen.push(grund);
    return {
      gegenbeispiel: zeilen,
      spur: spur.map((s) => ({ text: s.text, bei: s.bei, uhr: s.uhr, ein: s.ein, aus: s.aus, stellen: s.stellen })),
    };
  }

  /** Der Weg der Suche auf der Schaltung nachgespielt: je Schritt ein Satz und die Werte danach. */
  function spurDerSuche(aufgabe, netz, zeile) {
    const [, , start, ablauf, zusatz] = zeile;
    const art = aufgabe.eingaenge.map((e) => LogoSim.ARTEN[e.art]);
    const m = immerMaschine(netz, art, aufgabe.ausgaenge.length);
    const uhrIds = netz.plan.filter((b) => b.typ === 'WOCHE' || b.typ === 'JAHR').map((b) => b.id);
    const name = (i) => geraet(aufgabe.eingaenge[i]);
    const zeilen = [];
    const spur = [];
    let schwinger;
    let z;

    const schritt = (r, was, ein, aus) => {
      z = r.z;
      const ausgabe = r.stabil ? ausgabeText(aufgabe, { aus: m.ausgaenge(z) }) : 'Schaltung schwingt';
      zeilen.push(`${was} → ${ausgabe}`);
      spur.push({
        text: zeilen[zeilen.length - 1], ein, aus,
        maske: z.p.reduce((s, x, i) => s | (x << i), 0),
        werte: Object.fromEntries(netz.plan.map((b, j) => [b.id, z.s.w[j]])),
      });
      if (!r.stabil) schwinger = r.schwinger;
      return r.stabil;
    };

    const p0 = art.map((a, i) => (start.includes(i + 1) ? 1 : 0));
    const an = start.map((i) => name(i - 1));
    const uhrAn = uhrIds.filter((id, k) => zusatz.uhren[k] === 1);
    const stand = [];
    if (an.length) stand.push(`${an.join(', ')} steht auf Ein`);
    if (uhrAn.length) stand.push(`Schaltuhr ${uhrAn.join(', ')} ist ein`);
    const impulsAn = uhrIds.filter((id, k) => zusatz.impuls !== null && zusatz.impuls[k] === 1);
    if (impulsAn.length) stand.push(`${impulsAn.join(', ')} gibt einen Impuls`);
    let weiter = schritt(m.einschalten(p0, zusatz.uhren, zusatz.impuls),
      `Einschalten${stand.length ? ` (${stand.join(', ')})` : ''}`, an, []);
    for (const e of ablauf) {
      if (!weiter) break;
      if (typeof e[0] === 'number') {
        const i = e[0] - 1;
        const geschaltet = [name(i)];
        weiter = schritt(m.tue(z, { art: 'e', i }), `${name(i)} ${schrittWort(aufgabe.eingaenge[i], e[1])}`,
          e[1] ? geschaltet : [], e[1] ? [] : geschaltet);
      } else if (e[0] === 'ab') {
        weiter = schritt(m.tue(z, { art: 'ab', b: e[1] - 1 }), `Bei ${netz.plan[e[1] - 1].id} läuft die Zeit ab`, [], []);
      } else if (e[0] === 'uhr') {
        const [, werte, impuls] = e;
        const was = uhrIds.flatMap((id, k) => (impuls[k] ? [`${id} gibt einen Impuls`]
          : werte[k] !== z.uhr[k] ? [`${id} schaltet ${werte[k] ? 'ein' : 'aus'}`] : []));
        weiter = schritt(m.tue(z, { art: 'uhr', werte, impuls }), `Schaltuhr: ${was.join(', ')}`, [], []);
      } else weiter = schritt(m.tue(z, { art: 'pulsende' }), 'Der Impuls ist vorbei', [], []);
    }
    const ergebnis = { gegenbeispiel: zeilen, spur };
    if (schwinger) ergebnis.schwinger = schwinger;
    return ergebnis;
  }

  function gegenbeispiel(aufgabe, netz, zeile, anforderung) {
    return anforderung !== null && anforderung.art === 'zeitablauf' ? spurVonAblauf(zeile[4]) : spurDerSuche(aufgabe, netz, zeile);
  }

  // ------------------------------------------------------------------
  // Prüfung der Aufgabe: Bemerkt eine Anforderung eine andere Zeit?
  // ------------------------------------------------------------------
  const FELDER = { EAV: ['th', 'tl'], TAKT: ['th', 'tl'], ZUFALL: ['th', 'tl'], TREPPE: ['t', 'tv', 'tvl'], KOMFORT: ['t', 'tl', 'tv', 'tvl'] };
  const FELDNAME = { th: 'TH', tl: 'TL', t: 'T', tv: 'T!', tvl: 'T!L' };
  const NOCKE_MINUTEN = 60;
  const DATUM_TAGE = 7;

  function nockeVerschoben(par, i, feld, minuten) {
    const [h, m] = par.nocken[i][feld].split(':').map(Number);
    const neu = (h * 60 + m + minuten + 1440) % 1440;
    const zwei = (x) => String(x).padStart(2, '0');
    const nocken = par.nocken.map((n, k) => (k === i ? { ...n, [feld]: `${zwei(Math.floor(neu / 60))}:${zwei(neu % 60)}` } : n));
    return { ...par, nocken };
  }

  function datumVerschoben(par, feld, tage) {
    const ms = ElektroKalender.ausText(par[feld] + 'T00:00:00') + tage * 86400000;
    return ms < ElektroKalender.MIN || ms > ElektroKalender.MAX ? par : { ...par, [feld]: ElektroKalender.alsText(ms).slice(0, 10) };
  }

  /** Die Änderungen eines Zeitbausteins: je { meldung (Anfang des Satzes), wo, pars: geänderte Parameter }. */
  function aenderungen(typ, par) {
    const andere = 'Keine Anforderung bemerkt eine andere Zeit bei';
    const liste = [];
    if (FELDER[typ]) {
      // Ein kürzeres TH oder TL des Zufallsgenerators ist in jedem Lauf möglich: Bemerkbar ist nur ein längeres.
      const faktoren = typ === 'ZUFALL' ? [1.2] : [1.2, 0.8];
      for (const feld of FELDER[typ]) {
        liste.push({ meldung: andere, wo: FELDNAME[feld], pars: faktoren.map((f) => ({ ...par, [feld]: Math.round(par[feld] * f / 10) * 10 })) });
      }
      if (FELDER[typ][0] === 'th') {
        liste.push({ meldung: 'Keine Anforderung bemerkt vertauschte Zeiten bei', wo: 'TH, TL', pars: [{ ...par, th: par.tl, tl: par.th }] });
      }
    } else if (typ === 'WOCHE') {
      par.nocken.forEach((n, i) => {
        if (n === null || !n.tage.length) return;
        for (const feld of ['ein', 'aus']) {
          if (n[feld] === null) continue;
          liste.push({ meldung: andere, wo: `Nocke ${i + 1} ${feld === 'ein' ? 'Ein' : 'Aus'}`,
            pars: [NOCKE_MINUTEN, -NOCKE_MINUTEN].map((d) => nockeVerschoben(par, i, feld, d)) });
        }
      });
    } else {
      for (const feld of ['ein', 'aus']) {
        liste.push({ meldung: andere, wo: feld === 'ein' ? 'Ein-Datum' : 'Aus-Datum',
          pars: [DATUM_TAGE, -DATUM_TAGE].map((d) => datumVerschoben(par, feld, d)) });
      }
    }
    return liste;
  }

  /**
   * Ändert jeden Zeitparameter der Musterlösung und prüft, ob eine Anforderung `zeitablauf`, die Punkte bringt oder
   * voraussetzt, dann nicht mehr erfüllt ist. `immer` kennt keine Dauer. Setzt eine Musterlösung mit voller Punktzahl
   * voraus.
   */
  function mutationen(aufgabe) {
    const muster = aufgabe.musterloesung;
    if (!muster) return [];
    const netz = LogoPruef.uebersetze(aufgabe, muster);
    if (netz.fehler.length) return [];
    const daten = aufgabeDaten(aufgabe);
    const voraus = daten.anf.map((a) => a.voraus);
    const zaehlt = new Set();
    daten.anf.forEach((a, k) => { if (a.punkte > 0) for (const x of [k].concat(huelle(k, voraus))) zaehlt.add(x); });
    const relevant = daten.anf.filter((a, k) => a.typ === 3 && zaehlt.has(k));

    let rest = PRUEF_EREIGNISSE;
    const zaehle = () => {
      if (--rest < 0) throw { satz: 'Grenze der Prüfung' };
    };
    const saetze = [];
    for (const [j, b] of netz.plan.entries()) {
      if (b.par === undefined) continue;
      for (const { meldung, wo, pars } of aenderungen(b.typ, b.par)) {
        const unbemerkt = pars.some((par) => {
          if (JSON.stringify(LogoZeit.parZuZahlen(b.typ, par)) === JSON.stringify(LogoZeit.parZuZahlen(b.typ, b.par))) return false;
          if (LogoZeit.pruefePar(b.typ, par).length) return false;
          // Ein neuer Plan: LogoZeit merkt sich die Schaltzeiten je Plan.
          const geaendert = { ...netz, plan: netz.plan.map((x, i) => (i === j ? { ...x, par } : x)) };
          return relevant.every((a) => ElektroZeitablauf.pruefe(a.anforderung, ablaufMaschine(geaendert, daten.art, daten, zaehle)).erfuellt);
        });
        if (rest < 0) {
          return saetze.concat(`Die Zeitparameter ließen sich nicht vollständig prüfen (ab ${b.id}): Die Abläufe haben zu viele Ereignisse.`);
        }
        if (unbemerkt) saetze.push(`${meldung} ${b.id} (${wo})`);
      }
    }
    return saetze;
  }

  const zeit = { aufgabeDaten, bewerteListe, gegenbeispiel, mutationen };
  LogoPruef.zeit = zeit;
  return zeit;
});
