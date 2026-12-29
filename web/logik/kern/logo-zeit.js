/*
 * Zeitfunktionen der LOGO!: die sieben Bausteine mit Zeit als reine Funktionen (docs/adr/0029, docs/adr/0030).
 *
 * Läuft unverändert in Node (require) und im Browser und in QuickJS (global LogoZeit); davor müssen
 * gemeinsam/kern/kalender.js und kern/logo-sim.js geladen sein. Das Laden trägt die Bausteintypen bei LogoSim ein.
 * Keine Uhr und kein Zufall der Umgebung: Jede Zeit und jeder Keim kommen mit dem Aufruf.
 *
 * Zwei Zeiten: Die Laufzeit (umwelt.zeit, ms) treibt die Bausteine mit Eingängen, die Kalenderzeit (ElektroKalender)
 * nur die Schaltuhren. Deren Ausgänge stehen deshalb in umwelt.uhr; wer die Uhr führt, holt sie mit `uhren` und
 * `naechsterSchaltpunkt`.
 *
 *   einschalten(netz, ein, umwelt), rechne(netz, zustand, ein, umwelt) → { zustand, werte, stabil, schwinger }
 *   laeuftAb(netz, zustand, b, umwelt) → { zustand }   die ausstehende Schwelle des Bausteins b läuft ab; danach rechne
 *   ausstehend(netz, zustand) → [{ b, kennung, frist, art }]
 *   zeitAenderungen(typ, par) → [{ meldung, wo, varianten: [{ par, name }] }]   für die Prüfung der Aufgabe: womit sie
 *       misst, ob eine Anforderung einen Parameter bemerkt (Satz dazu: ElektroZeitablauf.unbemerktSatz)
 *
 * netz wie von LogoSim.uebersetze (gebraucht wird nur netz.plan mit `par` an den Zeitbausteinen), ein = Signale je
 * Eingang, b = Planindex, kennung = Bezeichnung des Bausteins, frist = Laufzeit in ms,
 * umwelt = { zeit, uhr: [0|1 je Schaltuhr in Planreihenfolge], keim }.
 * zustand = { w: [Werte aller Bausteine], p: [je Zeitbaustein in Planreihenfolge { phase, start, trg, r, d? }], keim }:
 *
 * Mit umwelt.unbestimmt = true (nur für `zeitablauf`) rechnet rechne dreiwertig: 0, 1 und 2 (unbestimmt). Der
 * Zufallsgenerator zieht dann nicht; seine Ausgabe ist von der Flanke bis zum vollen TH oder TL unbestimmt. Ein
 * Zeitbaustein, der einen unbestimmten Eingang liest, bleibt unbestimmt (phase 'unbestimmt'). So ist ein Wert 0 oder 1
 * bei jedem Keim derselbe. Ob eine Schaltung nur bei manchen Zeiten schwingt, sagt diese Rechnung nicht; das findet
 * die Suche der Bewertung, die jede Reihenfolge der Abläufe geht.
 *
 * trg und r sind die zuletzt gelesenen Eingänge 1 und 2 (Flankenerkennung), start der Sollzeitpunkt, ab dem die
 * Schwellen zählen, d die gezogene Zeit des Zufallsgenerators.
 *
 * Aufrufer führen Fälliges vor einer Eingabe zum selben Zeitpunkt aus, und setzen dabei umwelt.zeit auf die Frist.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) {
    module.exports = fabrik(require('./logo-sim.js'), require('../../gemeinsam/kern/kalender.js'));
  } else wurzel.LogoZeit = fabrik(wurzel.LogoSim, wurzel.ElektroKalender);
})(typeof self !== 'undefined' ? self : this, function (LogoSim, ElektroKalender) {
  'use strict';

  if (!LogoSim) throw new Error('LogoZeit: LogoSim (logik/kern/logo-sim.js) muss vorher geladen sein.');
  if (!ElektroKalender) throw new Error('LogoZeit: ElektroKalender (gemeinsam/kern/kalender.js) muss vorher geladen sein.');

  const RASTER = 10;
  /** Der dritte Wert: 0 oder 1, je nach Zufall. */
  const UNBESTIMMT = 2;
  const negiert = (v, neg) => (v === UNBESTIMMT ? v : v ^ neg);
  const HOECHSTZEIT = (99 * 60 + 59) * 60000;
  const MINUTE = 60000;
  const TAG = 1440 * MINUTE;
  const WOCHE = 7 * TAG;
  /** Ein Montag, 00:00: Von hier zählt die Wochenschaltuhr ihre Wochen. */
  const MONTAG = ElektroKalender.ausText('2000-01-03T00:00:00');
  const NOCKEN = 3;

  const istObjekt = (v) => typeof v === 'object' && v !== null && !Array.isArray(v);
  const rest = (a, n) => ((a % n) + n) % n;

  // ------------------------------------------------------------------
  // Parameter
  // ------------------------------------------------------------------
  /** Sätze zu den Zeiten `felder` ([Schlüssel, Name, Mindestzeit]); nur ohne Sätze gelten Beziehungen zwischen ihnen. */
  function pruefeZeiten(par, felder) {
    const saetze = [];
    for (const [schluessel, name, mindestens = 0] of felder) {
      const t = par[schluessel];
      if (!Number.isInteger(t) || t < 0 || t % RASTER !== 0 || t > HOECHSTZEIT) saetze.push(name + ' muss eine Zeit im Raster 10 ms bis 99 h 59 min sein.');
      else if (t < mindestens) saetze.push(name + ' muss mindestens ' + mindestens + ' ms sein.');
    }
    return saetze;
  }

  function pruefeVorwarnung(par) {
    const saetze = [];
    if (par.tvl > par.tv) saetze.push('Die Vorwarndauer T!L darf nicht länger sein als die Vorwarnzeit T!.');
    if (par.tv > par.t) saetze.push('Die Vorwarnzeit T! darf nicht länger sein als T.');
    return saetze;
  }

  /** Ein Typ, dessen Parameter nur Zeiten sind; die Zahlen stehen in der Reihenfolge von `felder`. */
  function zeitTyp(code, eingaenge, felder, beziehungen) {
    return {
      code, eingaenge, offen: 0, parZahl: felder.length,
      pruefePar(par) {
        if (!istObjekt(par)) return ['Die Parameter fehlen.'];
        const saetze = pruefeZeiten(par, felder);
        return saetze.length || !beziehungen ? saetze : beziehungen(par);
      },
      parZuZahlen: (par) => felder.map(([schluessel]) => par[schluessel]),
      zahlenZuPar: (zahlen) => Object.fromEntries(felder.map(([schluessel], i) => [schluessel, zahlen[i] ])),
    };
  }

  const UHRZEIT = /^([01]\d|2[0-3]):([0-5]\d)$/;
  const minuteAus = (text) => (text === null ? -1 : Number(text.slice(0, 2)) * 60 + Number(text.slice(3)));
  const zwei = (n) => String(n).padStart(2, '0');
  const uhrzeitAus = (minute) => (minute < 0 ? null : zwei(Math.floor(minute / 60)) + ':' + zwei(minute % 60));
  const istUhrzeit = (v) => v === null || (typeof v === 'string' && UHRZEIT.test(v));

  function istNocke(n) {
    return n === null || (istObjekt(n) && Array.isArray(n.tage) && n.tage.every((t, i) => Number.isInteger(t) && t >= 1 && t <= 7 && n.tage.indexOf(t) === i) &&
      istUhrzeit(n.ein) && istUhrzeit(n.aus));
  }

  const wochenTyp = {
    code: 11, eingaenge: 0, offen: 0, parZahl: 3 * NOCKEN + 1,
    pruefePar(par) {
      if (!istObjekt(par) || !Array.isArray(par.nocken) || par.nocken.length !== NOCKEN) return ['Die Wochenschaltuhr braucht drei Nocken.'];
      const saetze = [];
      par.nocken.forEach((n, i) => {
        if (!istNocke(n)) saetze.push('Nocken ' + (i + 1) + ' braucht Wochentage (1 = Montag) und Uhrzeiten wie 08:00 oder keine.');
      });
      if (typeof par.impuls !== 'boolean') saetze.push('Die Impulsausgabe ist ja oder nein.');
      return saetze;
    },
    parZuZahlen: (par) => par.nocken.flatMap((n) => (n === null
      ? [0, -1, -1]
      : [n.tage.reduce((m, t) => m | (1 << (t - 1)), 0), minuteAus(n.ein), minuteAus(n.aus)])).concat([par.impuls ? 1 : 0]),
    zahlenZuPar(zahlen) {
      const nocken = [];
      for (let i = 0; i < NOCKEN; i++) {
        const [maske, ein, aus] = zahlen.slice(3 * i, 3 * i + 3);
        const tage = [1, 2, 3, 4, 5, 6, 7].filter((t) => maske & (1 << (t - 1)));
        nocken.push(!tage.length && ein < 0 && aus < 0 ? null : { tage, ein: uhrzeitAus(ein), aus: uhrzeitAus(aus) });
      }
      return { nocken, impuls: zahlen[3 * NOCKEN] === 1 };
    },
  };

  const datumMs = (text) => (typeof text === 'string' ? ElektroKalender.ausText(text + 'T00:00:00') : null);
  const datumZahl = (text) => Number(text.replace(/-/g, ''));
  const datumText = (zahl) => String(zahl).replace(/^(\d{4})(\d\d)(\d\d)$/, '$1-$2-$3');
  const JAHR_SCHALTER = ['jaehrlich', 'monatlich', 'impuls'];

  const jahresTyp = {
    code: 12, eingaenge: 0, offen: 0, parZahl: 3,
    pruefePar(par) {
      if (!istObjekt(par)) return ['Die Parameter fehlen.'];
      const saetze = [];
      if (datumMs(par.ein) === null) saetze.push('Das Ein-Datum muss ein Datum von 2000 bis 2099 sein.');
      if (datumMs(par.aus) === null) saetze.push('Das Aus-Datum muss ein Datum von 2000 bis 2099 sein.');
      if (!JAHR_SCHALTER.every((s) => typeof par[s] === 'boolean')) saetze.push('Jährlich, monatlich und Impulsausgabe sind ja oder nein.');
      else if (par.monatlich && !par.jaehrlich) saetze.push('Monatlich geht nur zusammen mit jährlich.');
      return saetze;
    },
    parZuZahlen: (par) => [datumZahl(par.ein), datumZahl(par.aus), JAHR_SCHALTER.reduce((m, s, i) => m | (par[s] ? 1 << i : 0), 0)],
    zahlenZuPar: (zahlen) => Object.assign({ ein: datumText(zahlen[0]), aus: datumText(zahlen[1]) },
      Object.fromEntries(JAHR_SCHALTER.map((s, i) => [s, ((zahlen[2] >> i) & 1) === 1]))),
  };

  // ------------------------------------------------------------------
  // Bausteine mit Eingängen
  // ------------------------------------------------------------------
  // Jeder Typ hat
  //   lies(p, e, par, zeit, ziehe)  die gelesenen Eingänge e verarbeiten (Flanken gegen p.trg); ziehe(max) → Zufallszeit
  //   naechst(p, par)               die nächste Schwelle { nach (ms ab p.start), phase, art, sofort, neu? } oder null
  //   ausgang(p)                    Q vor der Negation
  // `sofort` heißt: Die Zeit ist auf 0 parametriert und wirkt im selben Schritt. Eine gezogene 0 bleibt dagegen eine
  // ausstehende Schwelle, damit die Suche der Bewertung nicht vom Keim abhängt. `neu` verschiebt start um `nach`.
  function starte(p, phase, zeit) {
    p.phase = phase;
    p.start = zeit;
    delete p.d;
  }

  const stoppe = (p, phase) => starte(p, phase, null);

  /**
   * Ein-/Ausschaltverzögerung; mit `zufall` wird die Zeit an der Flanke aus 0 bis TH oder TL gezogen. Ohne `ziehe`
   * (dreiwertig) ist unbekannt, wann er schaltet: Er wartet die volle Zeit ab und ist bis dahin unbestimmt (p.offen).
   * Eine Flanke vor deren Ende lässt offen, ob er schon geschaltet hatte, also beginnt wieder eine unbestimmte Zeit.
   */
  function verzoegerung(zufall) {
    const laufe = (p, phase, max, zeit, ziehe) => {
      starte(p, phase, zeit);
      if (!zufall) return;
      if (ziehe) p.d = ziehe(max);
      else {
        p.d = max;
        p.offen = 1;
      }
    };
    return {
      lies(p, [trg], par, zeit, ziehe) {
        const offen = zufall && !ziehe;
        if (trg && !p.trg) {
          if (p.phase === 'tl') {
            if (offen) laufe(p, 'th', par.th, zeit, ziehe);
            else stoppe(p, 'an');
          } else if (p.phase !== 'an') laufe(p, 'th', par.th, zeit, ziehe);
        } else if (!trg && p.trg) {
          if (p.phase === 'th' && !offen) stoppe(p, 'aus');
          else if (p.phase === 'th' || p.phase === 'an') laufe(p, 'tl', par.tl, zeit, ziehe);
        }
      },
      naechst(p, par) {
        if (p.phase !== 'th' && p.phase !== 'tl') return null;
        const max = p.phase === 'th' ? par.th : par.tl;
        const ein = p.phase === 'th';
        return { nach: zufall ? p.d : max, phase: ein ? 'an' : 'aus', art: ein ? 'ein' : 'aus', sofort: max === 0 };
      },
      ausgang: (p) => (p.offen && (p.phase === 'th' || p.phase === 'tl') ? UNBESTIMMT : p.phase === 'an' || p.phase === 'tl' ? 1 : 0),
    };
  }

  const impulsgeber = {
    lies(p, [en, inv], par, zeit) {
      p.r = inv;
      if (!en) stoppe(p, 'aus');
      else if (p.phase === 'aus') starte(p, 'h', zeit);
    },
    naechst(p, par) {
      if (p.phase === 'aus') return null;
      const h = p.phase === 'h';
      return { nach: h ? par.th : par.tl, phase: h ? 'l' : 'h', art: h ? 'pause' : 'puls', sofort: false, neu: true };
    },
    ausgang: (p) => (p.phase === 'aus' ? 0 : (p.phase === 'h' ? 1 : 0) ^ p.r),
  };

  /** Ende und Vorwarnung von Treppenlicht und Komfortschalter, gezählt ab p.start. */
  function ablauf(p, par) {
    const warnt = par.tv > 0 && par.tvl > 0;
    const warnung = par.t - par.tv;
    const schwelle = (nach, phase, art) => ({ nach, phase, art, sofort: nach === 0 });
    const ende = schwelle(par.t, 'aus', 'ende');
    if (p.phase === 'an') return warnt ? schwelle(warnung, 'vor', 'vorwarnung') : ende;
    if (p.phase === 'vor') return warnung + par.tvl < par.t ? schwelle(warnung + par.tvl, 'nach', 'vorwarnende') : ende;
    return p.phase === 'nach' ? ende : null;
  }

  const leuchtet = (p) => (p.phase === 'aus' || p.phase === 'vor' ? 0 : 1);

  const treppenlicht = {
    lies(p, [trg], par, zeit) {
      if (trg && !p.trg) stoppe(p, 'gehalten');
      else if (!trg && p.trg && p.phase === 'gehalten') starte(p, 'an', zeit);
    },
    naechst: ablauf,
    ausgang: leuchtet,
  };

  const komfort = {
    lies(p, [trg, r], par, zeit) {
      p.r = r;
      if (r) stoppe(p, 'aus');
      else if (trg && !p.trg) {
        if (p.phase === 'aus') starte(p, 'an', zeit);
        else stoppe(p, 'aus');
      }
    },
    naechst(p, par) {
      const n = ablauf(p, par);
      // Solange der Druck anhält, der eingeschaltet hat (jeder spätere schaltet aus), läuft auch TL.
      if (n === null || !p.trg || par.tl > n.nach) return n;
      return { nach: par.tl, phase: 'dauer', art: 'dauer', sofort: par.tl === 0 };
    },
    ausgang: leuchtet,
  };

  const TYPEN = {
    EAV: Object.assign(zeitTyp(10, 1, [ ['th', 'TH'], ['tl', 'TL'] ]), verzoegerung(false)),
    WOCHE: wochenTyp,
    JAHR: jahresTyp,
    KOMFORT: Object.assign(zeitTyp(13, 2, [ ['t', 'T', 100], ['tl', 'TL'], ['tv', 'T!'], ['tvl', 'T!L'] ],
      (par) => (par.tl < par.t ? [] : ['TL muss kürzer sein als T.']).concat(pruefeVorwarnung(par))), komfort),
    TAKT: Object.assign(zeitTyp(14, 2, [ ['th', 'TH', 100], ['tl', 'TL', 100] ]), impulsgeber),
    ZUFALL: Object.assign(zeitTyp(15, 1, [ ['th', 'TH'], ['tl', 'TL'] ]), verzoegerung(true)),
    TREPPE: Object.assign(zeitTyp(16, 1, [ ['t', 'T', 100], ['tv', 'T!'], ['tvl', 'T!L'] ], pruefeVorwarnung), treppenlicht),
  };
  const istUhr = (typ) => typ === 'WOCHE' || typ === 'JAHR';

  function typDaten(typ) {
    if (!Object.prototype.hasOwnProperty.call(TYPEN, typ)) throw new Error('LogoZeit: unbekannter Zeitbaustein ' + typ + '.');
    return TYPEN[typ];
  }
  const pruefePar = (typ, par) => typDaten(typ).pruefePar(par);
  const parZuZahlen = (typ, par) => typDaten(typ).parZuZahlen(par);
  const zahlenZuPar = (typ, zahlen) => typDaten(typ).zahlenZuPar(zahlen);

  // ------------------------------------------------------------------
  // Netz
  // ------------------------------------------------------------------
  const NETZE = new WeakMap();

  /**
   * Was sich je Plan einmal bilden lässt: die Zeitbausteine, die Schaltuhren und der Plan, mit dem LogoSim die
   * Verknüpfungen bei festgehaltenen Zeitausgängen einschwingt (jeder Zeitbaustein liest als Q-Baustein ein eigenes
   * Signal hinter den Eingängen).
   */
  function netzDaten(netz) {
    let daten = NETZE.get(netz.plan);
    if (daten) return daten;
    const plan = netz.plan;
    const zeit = [];
    plan.forEach((b, j) => { if (Object.prototype.hasOwnProperty.call(TYPEN, b.typ)) zeit.push(j); });
    const signale = plan.reduce((n, b) => b.quellen.reduce((m, q) => (q !== null && q.art === 'e' ? Math.max(m, q.i + 1) : m), n), 0);
    const kombi = plan.slice();
    zeit.forEach((j, n) => {
      kombi[j] = { id: plan[j].id, typ: 'Q', quellen: [{ art: 'e', i: signale + n }], negEin: [0], negAus: 0 };
    });
    const uhren = zeit.filter((j) => istUhr(plan[j].typ)).map((j) => schaltplan(plan[j].typ, plan[j].par));
    daten = { zeit, signale, kombi, uhren, zufall: plan.some((b) => b.typ === 'ZUFALL') };
    NETZE.set(netz.plan, daten);
    return daten;
  }

  // ------------------------------------------------------------------
  // Zufall
  // ------------------------------------------------------------------
  /** mulberry32: aus dem Keim die Zahl in [0, 1) und der nächste Keim. */
  function zufallszahl(keim) {
    const s = (keim + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), s | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return { wert: ((t ^ (t >>> 14)) >>> 0) / 4294967296, keim: s };
  }

  // ------------------------------------------------------------------
  // Rechnen
  // ------------------------------------------------------------------
  /** Ein unbestimmter Zeitbaustein hat keine Schwelle mehr. */
  const naechsteSchwelle = (typ, p, par) => (p.phase === 'unbestimmt' ? null : typ.naechst(p, par));
  const ausgangVon = (typ, p) => (p.phase === 'unbestimmt' ? UNBESTIMMT : typ.ausgang(p));

  /**
   * Ein Baustein dreiwertig: über alle Belegungen der unbestimmten Eingänge (und eines unbestimmten Speichers) dasselbe
   * Ergebnis, sonst unbestimmt. So gilt für jeden Typ die Funktion aus LogoSim.
   */
  function wertDrei(typ, e, alt) {
    const offen = [];
    e.forEach((x, k) => { if (x === UNBESTIMMT) offen.push(k); });
    const speicher = typ.speichernd && alt === UNBESTIMMT ? 1 : 0;
    let ergebnis = null;
    for (let m = 0; m < 1 << (offen.length + speicher); m++) {
      const b = e.slice();
      offen.forEach((k, i) => { b[k] = (m >> i) & 1; });
      const a = speicher ? (m >> offen.length) & 1 : alt;
      const r = typ.speichernd ? (b[1] === 1 ? 0 : b[0] === 1 ? 1 : a) : typ.f(b) ? 1 : 0;
      if (ergebnis !== null && r !== ergebnis) return UNBESTIMMT;
      ergebnis = r;
    }
    return ergebnis;
  }

  /** LogoSim.einschwingen mit drei Werten (dieselbe Reihenfolge und Grenze). */
  function einschwingenDrei(plan, sig, werteAlt) {
    const w = werteAlt.slice();
    const grenze = 2 * plan.length + 4;
    let zuletzt = [];
    for (let zyklus = 0; zyklus < grenze; zyklus++) {
      zuletzt = [];
      plan.forEach((b, j) => {
        const typ = LogoSim.TYPEN[b.typ];
        const e = b.quellen.map((q, k) => (q === null ? typ.offen : negiert(q.art === 'e' ? sig[q.i] : q.art === 'x' ? 0 : w[q.i], b.negEin[k])));
        const neu = negiert(wertDrei(typ, e, negiert(w[j], b.negAus)), b.negAus);
        if (neu !== w[j]) {
          w[j] = neu;
          zuletzt.push(b.id);
        }
      });
      if (!zuletzt.length) return { werte: w, stabil: true };
    }
    return { werte: w, stabil: false, schwinger: zuletzt };
  }

  function uebernimm(p, n) {
    if (n.neu) p.start += n.nach;
    p.phase = n.phase;
    delete p.d;
  }

  const kopie = (p) => p.map((x) => Object.assign({}, x));

  /**
   * Eine Rechenrunde: Die Verknüpfungen schwingen bei festgehaltenen Zeitausgängen ein, dann lesen alle Zeitbausteine
   * gleichzeitig ihre Eingänge; bis sich kein Zeitausgang mehr ändert. So erzeugen Zwischenwerte keine Flanken.
   */
  function rechne(netz, zustand, ein, umwelt) {
    const { zeit, signale, kombi, zufall } = netzDaten(netz);
    const drei = umwelt.unbestimmt === true;
    // Unbestimmtes entsteht nur an einem Zufallsgenerator; ohne ihn ist die zweiwertige Rechnung dieselbe.
    const schwinge = drei && zufall ? einschwingenDrei : LogoSim.einschwingen;
    const plan = netz.plan;
    const p = kopie(zustand.p);
    let keim = zustand.keim;
    const ziehe = (max) => {
      const z = zufallszahl(keim);
      keim = z.keim;
      return Math.floor(z.wert * (max / RASTER + 1)) * RASTER;
    };
    const ausgaenge = () => {
      let uhr = 0;
      return zeit.map((j, n) => {
        const b = plan[j];
        const q = istUhr(b.typ) ? (umwelt.uhr && umwelt.uhr[uhr++]) || 0 : ausgangVon(TYPEN[b.typ], p[n]);
        return negiert(q, b.negAus);
      });
    };
    const ergebnis = (w, stabil, schwinger) => ({ zustand: { w, p, keim }, werte: w, stabil, schwinger: schwinger || [] });

    let w = zustand.w.slice();
    let schwinger = [];
    const grenze = 2 * plan.length + 4;
    for (let runde = 0; runde < grenze; runde++) {
      const halte = ausgaenge();
      const vorher = w.slice();
      zeit.forEach((j, n) => { w[j] = halte[n]; });
      const sig = Array.from({ length: signale }, (x, i) => ein[i] || 0).concat(halte);
      const r = schwinge(kombi, sig, w);
      w = r.werte;
      if (!r.stabil) return ergebnis(w, false, r.schwinger);

      zeit.forEach((j, n) => {
        const b = plan[j];
        if (istUhr(b.typ)) return;
        const typ = TYPEN[b.typ];
        const e = b.quellen.map((q, k) => (q === null ? 0 : negiert(q.art === 'e' ? ein[q.i] || 0 : q.art === 'x' ? 0 : w[q.i], b.negEin[k])));
        if (p[n].phase === 'unbestimmt') return;
        if (e.includes(UNBESTIMMT)) {
          p[n] = { phase: 'unbestimmt', start: null, trg: 0, r: 0 };
          return;
        }
        typ.lies(p[n], e, b.par, umwelt.zeit, drei ? null : ziehe);
        p[n].trg = e[0];
        for (let s = naechsteSchwelle(typ, p[n], b.par); s !== null && s.sofort; s = naechsteSchwelle(typ, p[n], b.par)) uebernimm(p[n], s);
      });
      if (ausgaenge().every((q, n) => q === w[zeit[n] ])) return ergebnis(w, true);
      schwinger = plan.filter((b, j) => w[j] !== vorher[j]).map((b) => b.id);
    }
    return ergebnis(w, false, schwinger);
  }

  /** Einschalten ist ein Schritt aus lauter Nullen: Ein Eingang, der schon 1 ist, zählt als steigende Flanke. */
  function einschalten(netz, ein, umwelt) {
    const start = {
      w: netz.plan.map((b) => b.negAus),
      p: netzDaten(netz).zeit.map(() => ({ phase: 'aus', start: null, trg: 0, r: 0 })),
      keim: umwelt.keim >>> 0,
    };
    return rechne(netz, start, ein, umwelt);
  }

  /** Die ausstehenden Schwellen, je Zeitbaustein höchstens eine, in Planreihenfolge. */
  function ausstehend(netz, zustand) {
    const liste = [];
    netzDaten(netz).zeit.forEach((j, n) => {
      const b = netz.plan[j];
      const s = istUhr(b.typ) ? null : naechsteSchwelle(TYPEN[b.typ], zustand.p[n], b.par);
      if (s !== null) liste.push({ b: j, kennung: b.id, frist: zustand.p[n].start + s.nach, art: s.art });
    });
    return liste;
  }

  /** Die ausstehende Schwelle des Bausteins am Planplatz b läuft ab; ohne eine bleibt alles. Danach rechne(). */
  function laeuftAb(netz, zustand, b) {
    const n = netzDaten(netz).zeit.indexOf(b);
    const p = kopie(zustand.p);
    if (n >= 0 && !istUhr(netz.plan[b].typ)) {
      const s = naechsteSchwelle(TYPEN[netz.plan[b].typ], p[n], netz.plan[b].par);
      if (s !== null) uebernimm(p[n], s);
    }
    return { zustand: { w: zustand.w.slice(), p, keim: zustand.keim } };
  }

  /** Was die Zukunft bestimmt, ohne Zeitpunkte, gezogene Zeiten und Keim: für die Suche der Bewertung. */
  function schluessel(netz, zustand) {
    return zustand.w.join('') + '|' + zustand.p.map((p) => p.phase + '.' + p.trg + p.r).join(',');
  }

  // ------------------------------------------------------------------
  // Schaltuhren
  // ------------------------------------------------------------------
  // Ein Schaltplan hat impuls, wert(ms) (Pegel ohne Impulsausgabe), naechster(ms) (nächster Zeitpunkt nach ms, an dem
  // die Uhr etwas tut: Pegelwechsel oder Impuls), pulsBei(ms) und zeitpunkte (für uhrGraph).

  /** Schaltereignisse einer Woche als [{t (ms ab Montag), w}]; in derselben Minute gilt der höhere Nocken, Aus vor Ein. */
  function wochenplan(par) {
    const minuten = new Map();
    for (const n of par.nocken) {
      if (n === null) continue;
      // Erst Ein, dann Aus: In derselben Minute desselben Nockens bleibt Aus.
      for (const w of [1, 0]) {
        const text = w ? n.ein : n.aus;
        if (text === null) continue;
        for (const tag of n.tage) minuten.set((tag - 1) * 1440 + minuteAus(text), w);
      }
    }
    const liste = [...minuten].sort((a, b) => a[0] - b[0]).map(([minute, w]) => ({ t: minute * MINUTE, w }));
    const inWoche = (ms) => rest(ms - MONTAG, WOCHE);
    // Das letzte Ereignis der vergangenen sieben Tage; vor dem ersten der Woche ist es das letzte der Vorwoche.
    const wert = (ms) => {
      const m = inWoche(ms);
      let letztes = liste[liste.length - 1];
      for (const e of liste) { if (e.t > m) break; letztes = e; }
      return letztes ? letztes.w : 0;
    };
    const naechster = (ms) => {
      const m = inWoche(ms);
      const jetzt = wert(ms);
      let bester = null;
      for (const e of liste) {
        if (par.impuls ? e.w !== 1 : e.w === jetzt) continue;
        const dauer = rest(e.t - m - 1, WOCHE) + 1;
        if (bester === null || dauer < bester) bester = dauer;
      }
      return bester === null ? null : ms + bester;
    };
    const pulse = new Set(liste.filter((e) => e.w === 1).map((e) => e.t));
    return { impuls: par.impuls, wert, naechster, pulsBei: (ms) => pulse.has(inWoche(ms)), zeitpunkte: liste.map((e) => MONTAG + WOCHE + e.t) };
  }

  const NULLPUNKT = Date.UTC(2000, 0, 1);
  /** Kalenderzeit um 00:00; monat darf über 12 laufen. */
  const tagMs = (jahr, monat, tag) => Date.UTC(jahr, monat - 1, tag) - NULLPUNKT;
  const tageImMonat = (jahr, monat) => new Date(Date.UTC(jahr, monat, 0)).getUTCDate();
  /** Der Ausschalttag; fehlt er in dem Monat, der Erste des Folgemonats. */
  const ausschaltMs = (jahr, monat, tag) => (tag <= tageImMonat(jahr, monat) ? tagMs(jahr, monat, tag) : tagMs(jahr, monat + 1, 1));

  /**
   * Die Einschaltzeiträume [von, bis) der Jahresschaltuhr, aufsteigend und ohne Überlappung. Monatlich zählen von den
   * Daten nur Tag und Jahr. Ein Zeitraum über Neujahr beginnt nur, wenn er noch im Aus-Jahr endet. Mit Impulsausgabe
   * gibt es kein Ausschalten: bis ist null, und vom Aus-Datum zählt nur das Jahr.
   */
  function zeitraeume(par) {
    const [eJ, eM, eT] = par.ein.split('-').map(Number);
    const [aJ, aM, aT] = par.aus.split('-').map(Number);
    const beginne = [];
    if (par.monatlich) {
      for (let j = eJ; j <= aJ; j++) for (let m = 1; m <= 12; m++) beginne.push([j, m]);
    } else if (par.jaehrlich) {
      for (let j = eJ; j <= aJ; j++) beginne.push([j, eM]);
    } else {
      beginne.push([eJ, eM]);
    }
    /** Jahr und Monat des Ausschaltens; der Monat darf 13 sein. */
    const endeZu = (j, m) => {
      if (par.monatlich) return [j, aT > eT ? m : m + 1];
      if (par.jaehrlich) return [aM > eM || (aM === eM && aT >= eT) ? j : j + 1, aM];
      return [aJ, aM];
    };
    const liste = [];
    for (const [j, m] of beginne) {
      // Fehlt der Einschalttag in dem Monat, entfällt das Einschalten.
      if (eT > tageImMonat(j, m)) continue;
      const von = tagMs(j, m, eT);
      if (par.impuls) {
        liste.push([von, null]);
        continue;
      }
      if (par.monatlich && aT === eT) continue;
      const [bJ, bM] = endeZu(j, m);
      const bis = ausschaltMs(bJ, bM, aT);
      if (von < bis && bis < tagMs(aJ + 1, 1, 1)) liste.push([von, bis]);
    }
    return liste;
  }

  function jahresplan(par) {
    const liste = zeitraeume(par);
    const pulse = new Set(liste.map((z) => z[0]));
    // Fällt ein Ausschalten auf das nächste Einschalten, bleibt der Ausgang an: Beide Ränder heben sich auf.
    const raender = [];
    for (const [von, bis] of liste) {
      if (raender[raender.length - 1] === von) raender.pop();
      else raender.push(von);
      if (!par.impuls) raender.push(bis);
    }
    const danach = (ms) => {
      let a = 0;
      let b = raender.length;
      while (a < b) {
        const mitte = (a + b) >> 1;
        if (raender[mitte] > ms) b = mitte;
        else a = mitte + 1;
      }
      return a;
    };
    return {
      impuls: par.impuls,
      wert: (ms) => (par.impuls ? 0 : danach(ms) % 2),
      naechster: (ms) => { const i = danach(ms); return i < raender.length ? raender[i] : null; },
      pulsBei: (ms) => pulse.has(ms),
      zeitpunkte: raender,
    };
  }

  const schaltplan = (typ, par) => (typ === 'WOCHE' ? wochenplan(par) : jahresplan(par));

  /** Die Werte der Schaltuhren zur Kalenderzeit; eine Uhr mit Impulsausgabe ist außerhalb ihres Impulses 0. */
  function uhren(netz, kalenderMs) {
    return netzDaten(netz).uhren.map((u) => (u.impuls ? 0 : u.wert(kalenderMs)));
  }

  /**
   * Der erste Zeitpunkt nach kalenderMs, an dem eine Schaltuhr umschaltet oder einen Impuls gibt: { bei, werte (ab
   * dann), impuls (je Uhr 0|1) }, oder null. Für den Impuls rechnet der Aufrufer erst mit „werte oder impuls“, dann mit
   * werte. Ob beim Stellen der Uhr genau auf t ein Impuls kommt, sagt naechsterSchaltpunkt(netz, t - 1).
   */
  function naechsterSchaltpunkt(netz, kalenderMs) {
    const liste = netzDaten(netz).uhren;
    const naechste = liste.map((u) => u.naechster(kalenderMs));
    const zeiten = naechste.filter((t) => t !== null);
    if (!zeiten.length) return null;
    const bei = Math.min(...zeiten);
    return { bei, werte: uhren(netz, bei), impuls: liste.map((u, i) => (u.impuls && naechste[i] === bei ? 1 : 0)) };
  }

  /**
   * Die Übergänge der Schaltuhren für `immer`, ohne Zeitpunkte: { starts: [Werte je Uhr], folgen: { Werte als Text
   * (join('')): [{ werte, impuls }] } }. Alle Wochenschaltuhren schalten gemeinsam nach ihren echten Schaltpunkten,
   * ebenso alle Jahresschaltuhren; beide Gruppen sind unabhängig voneinander, nur um 00:00 auch gleichzeitig. Start
   * ist jede Kombination.
   */
  function uhrGraph(netz) {
    const { zeit, uhren: liste } = netzDaten(netz);
    const typen = zeit.map((j) => netz.plan[j].typ).filter(istUhr);

    // Eine Gruppe: ihre Zustände und Übergänge, je Uhr der Gruppe ein Wert.
    const gruppe = (typ) => {
      const stellen = typen.map((t, i) => i).filter((i) => typen[i] === typ);
      const eigene = stellen.map((i) => liste[i]);
      const werte = (ms) => eigene.map((u) => (u.impuls ? 0 : u.wert(ms)));
      const zeiten = [...new Set(eigene.flatMap((u) => u.zeitpunkte))];
      const zustaende = new Map();
      const merke = (w) => zustaende.set(w.join(''), w);
      const uebergaenge = new Map();
      merke(werte(typ === 'WOCHE' ? MONTAG + WOCHE : 0));
      for (const t of zeiten) {
        const u = { vor: werte(t - 1), nach: werte(t), impuls: eigene.map((x) => (x.impuls && x.pulsBei(t) ? 1 : 0)), mitternacht: rest(t, TAG) === 0 };
        merke(u.vor);
        merke(u.nach);
        if (u.vor.join('') !== u.nach.join('') || u.impuls.includes(1)) {
          uebergaenge.set([u.vor.join(''), u.nach.join(''), u.impuls.join(''), u.mitternacht].join(':'), u);
        }
      }
      return { stellen, zustaende: [...zustaende.values()], uebergaenge: [...uebergaenge.values()] };
    };

    const wochen = gruppe('WOCHE');
    const jahre = gruppe('JAHR');
    const setze = (wt, jt) => {
      const w = new Array(typen.length).fill(0);
      wochen.stellen.forEach((i, k) => { w[i] = wt[k]; });
      jahre.stellen.forEach((i, k) => { w[i] = jt[k]; });
      return w;
    };
    const starts = wochen.zustaende.flatMap((w) => jahre.zustaende.map((j) => setze(w, j)));
    const folgen = {};
    for (const s of starts) folgen[s.join('')] = [];
    const gesehen = new Set();
    const kante = (vor, werte, impuls) => {
      const k = [vor.join(''), werte.join(''), impuls.join('')].join(':');
      if (gesehen.has(k)) return;
      gesehen.add(k);
      folgen[vor.join('')].push({ werte, impuls });
    };
    const ohne = (g) => g.stellen.map(() => 0);
    for (const u of wochen.uebergaenge) {
      for (const j of jahre.zustaende) kante(setze(u.vor, j), setze(u.nach, j), setze(u.impuls, ohne(jahre)));
      if (!u.mitternacht) continue;
      for (const v of jahre.uebergaenge) kante(setze(u.vor, v.vor), setze(u.nach, v.nach), setze(u.impuls, v.impuls));
    }
    for (const v of jahre.uebergaenge) {
      for (const w of wochen.zustaende) kante(setze(w, v.vor), setze(w, v.nach), setze(ohne(wochen), v.impuls));
    }
    return { starts, folgen };
  }

  // ------------------------------------------------------------------
  // Änderungen der Parameter für die Prüfung der Aufgabe
  // ------------------------------------------------------------------
  const ZEITFELDER = { EAV: ['th', 'tl'], TAKT: ['th', 'tl'], ZUFALL: ['th', 'tl'], TREPPE: ['t', 'tv', 'tvl'], KOMFORT: ['t', 'tl', 'tv', 'tvl'] };
  const FELDNAME = { th: 'TH', tl: 'TL', t: 'T', tv: 'T!', tvl: 'T!L' };
  const SCHALTERNAME = { jaehrlich: 'jährlich', monatlich: 'monatlich', impuls: 'Impulsausgabe' };
  const TAGNAMEN = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
  const NOCKE_MINUTEN = 60;
  const DATUM_TAGE = 7;
  const ANDERE_ZEIT = 'Keine Anforderung bemerkt eine andere Zeit bei';
  const ANDERE_EINSTELLUNG = 'Keine Anforderung bemerkt eine andere Einstellung bei';

  const mitNocke = (par, i, aenderung) =>
    Object.assign({}, par, { nocken: par.nocken.map((n, k) => (k === i ? Object.assign({}, n, aenderung) : n)) });

  function datumVerschoben(par, feld, tage) {
    const ms = datumMs(par[feld]) + tage * TAG;
    return ms < ElektroKalender.MIN || ms > ElektroKalender.MAX ? par
      : Object.assign({}, par, { [feld]: ElektroKalender.alsText(ms).slice(0, 10) });
  }

  /**
   * Die Änderungen der Parameter eines Zeitbausteins, jede ein gültiger, anderer Parametersatz. `name` ist null, wenn
   * die Meldung schon mit einer unbemerkten Variante gilt; sonst nennt sie die Namen aller unbemerkten.
   */
  function zeitAenderungen(typ, par) {
    const liste = [];
    const jetzt = JSON.stringify(parZuZahlen(typ, par));
    const neu = (meldung, wo, varianten) => {
      const gueltig = varianten.filter((v) => pruefePar(typ, v.par).length === 0 && JSON.stringify(parZuZahlen(typ, v.par)) !== jetzt);
      if (gueltig.length) liste.push({ meldung, wo, varianten: gueltig });
    };
    const eine = (p) => ({ par: p, name: null });
    const schalter = (s) => neu(ANDERE_EINSTELLUNG, SCHALTERNAME[s], [eine(Object.assign({}, par, { [s]: !par[s] }))]);

    if (Object.prototype.hasOwnProperty.call(ZEITFELDER, typ)) {
      // Ein kürzeres TH oder TL des Zufallsgenerators ist in jedem Lauf möglich: Bemerkbar ist nur ein längeres.
      const faktoren = typ === 'ZUFALL' ? [1.2] : [1.2, 0.8];
      // Ohne Vorwarnung (T! oder T!L ist 0) wirkt eine Änderung des anderen der beiden nicht.
      const ohneVorwarnung = par.tv === 0 || par.tvl === 0;
      for (const feld of ZEITFELDER[typ]) {
        if (ohneVorwarnung && (feld === 'tv' || feld === 'tvl')) continue;
        neu(ANDERE_ZEIT, FELDNAME[feld],
          faktoren.map((f) => eine(Object.assign({}, par, { [feld]: Math.round(par[feld] * f / RASTER) * RASTER }))));
      }
      if (ZEITFELDER[typ][0] === 'th') {
        neu('Keine Anforderung bemerkt vertauschte Zeiten bei', 'TH, TL', [eine(Object.assign({}, par, { th: par.tl, tl: par.th }))]);
      }
    } else if (typ === 'WOCHE') {
      par.nocken.forEach((n, i) => {
        if (n === null || (n.ein === null && n.aus === null)) return;
        const nocken = 'Nocken ' + (i + 1);
        if (n.tage.length) {
          for (const feld of ['ein', 'aus']) {
            if (n[feld] === null) continue;
            neu(ANDERE_ZEIT, nocken + (feld === 'ein' ? ' Ein' : ' Aus'), [NOCKE_MINUTEN, -NOCKE_MINUTEN]
              .map((d) => eine(mitNocke(par, i, { [feld]: uhrzeitAus(rest(minuteAus(n[feld]) + d, 1440)) }))));
          }
        }
        neu('Keine Anforderung bemerkt andere Wochentage bei', 'Nocken ' + (i + 1), TAGNAMEN.map((name, k) => {
          const tag = k + 1;
          const tage = n.tage.includes(tag) ? n.tage.filter((t) => t !== tag) : n.tage.concat(tag).sort();
          return { par: mitNocke(par, i, { tage }), name };
        }));
      });
      schalter('impuls');
    } else if (typ === 'JAHR') {
      // Mit Impulsausgabe zählt vom Aus-Datum nur das Jahr.
      for (const feld of par.impuls ? ['ein'] : ['ein', 'aus']) {
        neu(ANDERE_ZEIT, feld === 'ein' ? 'Ein-Datum' : 'Aus-Datum',
          [DATUM_TAGE, -DATUM_TAGE].map((d) => eine(datumVerschoben(par, feld, d))));
      }
      schalter('jaehrlich');
      neu(ANDERE_EINSTELLUNG, SCHALTERNAME.monatlich, [eine(Object.assign({}, par, { jaehrlich: true, monatlich: !par.monatlich }))]);
      schalter('impuls');
    }
    return liste;
  }

  LogoSim.ergaenzeTypen(TYPEN);

  return {
    TYPEN, pruefePar, parZuZahlen, zahlenZuPar, einschalten, rechne, laeuftAb, ausstehend, schluessel, uhren, naechsterSchaltpunkt, uhrGraph,
    zeitAenderungen,
  };
});
