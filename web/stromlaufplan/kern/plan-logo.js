/*
 * Die Kleinsteuerung LOGO! 230RCE im Stromlaufplan: ihre Zeile in der Bauteilbibliothek und ihr Verhalten für die Naht
 * zu Bauteilen mit Innenleben (PlanSim.registriereInneres, docs/adr/0020-editoren-sind-komponenten.md). Gerechnet wird
 * mit der Simulation der Logikaufgabe (LogoSim); hier steht nur die Übersetzung zwischen beiden.
 *
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanLogo; dort müssen
 * kern/plan-bibliothek.js, kern/plan-sim.js und logik/kern/logo-sim.js vorher geladen sein). Rein und deterministisch.
 * Programme mit Zeitbausteinen rechnet LogoZeit; dafür müssen gemeinsam/kern/kalender.js und logik/kern/logo-zeit.js
 * vor dieser Datei geladen sein. Ohne sie sind die Zeitbausteine unbekannt.
 * Das Laden der Datei trägt das Bauteil ein; ein zweites Mal in derselben Umgebung ist ein Programmierfehler.
 *
 *   TYP          der Bauteiltyp und der Name des Verhaltens
 *   aufgabe()    { eingaenge: I1 bis I8, ausgaenge: Q1 bis Q4 }: die Klemmen, wie LogoSim und der Logikeditor sie lesen
 *   leer()       das leere Programm; alle Ausgänge bleiben 0
 *   ausgelassen(daten, geladen)   die Kennungen der Teile des lesbaren Programms `daten`, die in `geladen` fehlen (was der
 *                Programmeditor beim Laden nicht kannte)
 *   EDITOR       der globale Name des Editors, der das Programm zeigt (logik/editor/editor.js). Er steht hier und nicht im
 *                Stromlaufplan-Editor, weil eine Frage ohne LOGO! nichts von ihm trägt.
 *
 * Das Programm steht in `bauteil.inneres` als Schaltung der Logikaufgabe: { bloecke, einstellungen? }. Fehlt es oder ist es
 * null, gilt das leere. Die Lagen der Bausteine zählen nicht (`pruefform`), und `einstellungen` liest hier niemand: Die
 * Schalterstellungen kommen aus dem Plan.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) {
    module.exports = fabrik(require('./plan-bibliothek.js'), require('./plan-sim.js'), require('../../logik/kern/logo-sim.js'),
      require('../../logik/kern/logo-zeit.js'), require('../../gemeinsam/kern/kalender.js'));
  } else wurzel.PlanLogo = fabrik(wurzel.PlanBibliothek, wurzel.PlanSim, wurzel.LogoSim, wurzel.LogoZeit, wurzel.ElektroKalender);
})(typeof self !== 'undefined' ? self : this, function (PlanBibliothek, PlanSim, LogoSim, LogoZeit, ElektroKalender) {
  'use strict';

  if (!PlanBibliothek) throw new Error('PlanLogo: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');
  if (!PlanSim) throw new Error('PlanLogo: PlanSim (kern/plan-sim.js) muss vorher geladen sein.');
  if (!LogoSim) throw new Error('PlanLogo: LogoSim (logik/kern/logo-sim.js) muss vorher geladen sein.');

  const TYP = 'logo';
  const EDITOR = 'LogoEditor';
  const EINGAENGE = [1, 2, 3, 4, 5, 6, 7, 8];
  const AUSGAENGE = [1, 2, 3, 4];
  /** Wie die Klemmen im Programm und in der Zuordnungsliste heißen. */
  const ADRESSEN = { eingaenge: EINGAENGE.map((n) => 'I' + n), ausgaenge: AUSGAENGE.map((n) => 'Q' + n) };
  const { hat, istObjekt } = PlanBibliothek;

  /**
   * Jeder Eingang ist ein Schließer, gleich was außen angeschlossen ist: So ist das Signal im Programm 1, wenn an der
   * Klemme Spannung liegt. Ein Öffner im Plan kehrt es schon durch seine Verdrahtung um.
   */
  function aufgabe() {
    return {
      eingaenge: ADRESSEN.eingaenge.map((id) => ({ id: id, art: 'taster_schliesser' })),
      ausgaenge: ADRESSEN.ausgaenge.map((id) => ({ id: id })),
    };
  }

  function leer() {
    return { bloecke: [] };
  }

  // ------------------------------------------------------------------
  // Bibliothek
  // ------------------------------------------------------------------
  function klemme(key, x, y) {
    return { key: key, x: x, y: y };
  }

  PlanBibliothek.ergaenze(TYP, {
    gruppe: 'Steuergeräte',
    name: 'LOGO! 230RCE',
    symbol: 'logo',
    rolle: 'inneres',
    antrieb: 'logo',
    buchstaben: ['K', 'A'],
    anschlussregel: 'fest',
    anschluesse: [klemme('l1', 0, 0), klemme('n', 20, 0)]
      .concat(EINGAENGE.map((n) => klemme('i' + n, 40 + 20 * n, 0)))
      .concat(AUSGAENGE.reduce((liste, n) => (
        liste.concat([klemme('q' + n + '1', 60 * (n - 1), 140), klemme('q' + n + '2', 60 * (n - 1) + 20, 140)])
      ), [])),
    inneres: TYP,
    versorgung: { leiter: 'l1', neutral: 'n' },
    eingaenge: EINGAENGE.map((n) => 'i' + n),
    ausgaenge: AUSGAENGE.map((n) => ['q' + n + '1', 'q' + n + '2']),
    adressen: ADRESSEN,
  });

  // ------------------------------------------------------------------
  // Verhalten
  // ------------------------------------------------------------------
  // Der Zustand ist { k, w }: das Programm als Text seiner Zahlenliste (LogoSim.antwortAusNetz) und die Werte seiner
  // Bausteine. Bei einem Programm mit Zeitbausteinen hängen an der Zahlenliste die Kennungen der Bausteine (für die
  // ausstehenden Abläufe), und seit dem Einschalten trägt der Zustand auch p und keim von LogoZeit.
  // Der Kern kopiert Zustände in jedem Durchlauf mehrfach; den Auswerteplan mitzukopieren kostete mehr als die
  // Rechnung selbst. Er steht deshalb in einer Merktabelle. Sie ist nur ein Zwischenspeicher: Was fehlt, entsteht aus k
  // neu, und `schritt` hängt weiter allein von seinen Argumenten ab.
  const NETZE = new Map();
  /** So viele Programme behält die Tabelle; beim Bearbeiten entsteht mit jeder Änderung ein neues. */
  const MAX_NETZE = 50;

  const TYP_ZU_CODE = new Map(Object.keys(LogoSim.TYPEN).map((typ) => [LogoSim.TYPEN[typ].code, typ]));

  /** Eine Quelle der Zahlenliste: 0 unbeschaltet, -i Eingang i, j Baustein j (beide ab 1). */
  function quelle(q) {
    if (q === 0) return null;
    return q < 0 ? { art: 'e', i: -q - 1 } : { art: 'b', i: q - 1 };
  }

  const istZeitTyp = (typ) => LogoZeit !== undefined && hat(LogoZeit.TYPEN, typ);
  /** Die Schaltuhren sind die Zeitbausteine ohne Eingänge. */
  const istUhr = (typ) => istZeitTyp(typ) && LogoZeit.TYPEN[typ].eingaenge === 0;

  /** Eine Zeile [Typcode, Quellen, Negationen, Parameter] der Zahlenliste als Baustein für LogoSim und LogoZeit. */
  function bausteinAus(zeile) {
    const typ = TYP_ZU_CODE.get(zeile[0]);
    const pins = LogoSim.TYPEN[typ].eingaenge;
    const quellen = zeile.slice(1, 1 + pins).map(quelle);
    const neg = zeile[1 + pins];
    const baustein = {
      typ: typ,
      quellen: quellen,
      negEin: quellen.map((q, i) => (neg >> i) & 1),
      negAus: (neg >> quellen.length) & 1,
    };
    if (istZeitTyp(typ)) baustein.par = LogoZeit.zahlenZuPar(typ, zeile.slice(2 + pins));
    return baustein;
  }

  /** Das Programm k als { plan, ausgaenge: Platz jedes Ausgangs im Plan, zeit: ob es Zeitbausteine hat }. */
  function netzZu(k) {
    let netz = NETZE.get(k);
    if (netz === undefined) {
      const liste = JSON.parse(k);
      const zeit = liste.length > 2;
      const plan = liste[0].map(bausteinAus);
      if (zeit) plan.forEach((b, j) => { b.id = liste[2][j]; });
      netz = { plan: plan, ausgaenge: liste[1].map((j) => j - 1), zeit: zeit };
      if (NETZE.size >= MAX_NETZE) NETZE.clear();
      NETZE.set(k, netz);
    }
    return netz;
  }

  /** Das Programm aus `bauteil.inneres`, null, wenn LogoSim es nicht lesen kann. */
  function programmAus(daten) {
    const programm = daten === undefined || daten === null ? leer() : daten;
    return istObjekt(programm) && Array.isArray(programm.bloecke) && programm.bloecke.every(istBaustein) ? programm : null;
  }

  function istListeOderFehlt(v) {
    return v === undefined || v === null || Array.isArray(v);
  }

  /**
   * Ob LogoSim den Baustein lesen kann, ohne eine Ausnahme zu werfen. Das Programm kommt mit der Abgabe von Lernenden; was
   * darin inhaltlich falsch ist, meldet LogoSim als Satz.
   */
  function istBaustein(b) {
    return istObjekt(b) && typeof b.id === 'string' && typeof b.typ === 'string' &&
      (hat(LogoSim.TYPEN, b.typ) || !(b.typ in LogoSim.TYPEN)) && istListeOderFehlt(b.ein) && istListeOderFehlt(b.neg_ein);
  }

  function erzeuge(daten) {
    const programm = programmAus(daten);
    if (programm === null) return { fehler: ['Das Programm ist nicht lesbar.'] };
    const netz = LogoSim.uebersetze(aufgabe(), programm, false);
    if (netz.fehler.length > 0) return { fehler: netz.fehler };
    const zeit = netz.plan.some((b) => istZeitTyp(b.typ));
    const liste = LogoSim.antwortAusNetz(netz);
    // Beim Einschalten sind alle Bausteine im Zustand 0; ein negierter Ausgang zeigt dann 1.
    return {
      fehler: [],
      zeit: zeit,
      zustand: {
        k: JSON.stringify(zeit ? liste.concat([netz.plan.map((b) => b.id)]) : liste),
        w: netz.plan.map((b) => b.negAus),
      },
    };
  }

  function schritt(z, ein, umwelt) {
    const netz = netzZu(z.k);
    if (!netz.zeit) {
      const r = LogoSim.einschwingen(netz.plan, ein, z.w);
      return { zustand: { k: z.k, w: r.werte }, aus: netz.ausgaenge.map((i) => r.werte[i]), stabil: r.stabil };
    }
    // Ohne `p` ist das Programm noch nicht eingeschaltet. Der Zeitpunkt geht in den Keim ein, damit nach einer
    // Wiederkehr der Versorgung nicht dieselben Zufallszeiten kommen.
    const r = z.p === undefined
      ? LogoZeit.einschalten(netz, ein, { zeit: umwelt.zeit, uhr: umwelt.uhr, keim: (umwelt.keim + umwelt.zeit) >>> 0 })
      : LogoZeit.rechne(netz, { w: z.w, p: z.p, keim: z.keim }, ein, umwelt);
    return {
      zustand: { k: z.k, w: r.zustand.w, p: r.zustand.p, keim: r.zustand.keim },
      aus: netz.ausgaenge.map((i) => r.werte[i]),
      stabil: r.stabil,
    };
  }

  function schluessel(z) {
    return z.p === undefined ? z.w.join('') : LogoZeit.schluessel(netzZu(z.k), z);
  }

  function ereignisse(z) {
    return z.p === undefined ? [] : LogoZeit.ausstehend(netzZu(z.k), z);
  }

  function laeuftAb(z, b) {
    const r = LogoZeit.laeuftAb(netzZu(z.k), { w: z.w, p: z.p, keim: z.keim }, b);
    return { zustand: { k: z.k, w: r.zustand.w, p: r.zustand.p, keim: r.zustand.keim } };
  }

  function uhren(z, kalenderMs) {
    return LogoZeit.uhren(netzZu(z.k), kalenderMs);
  }

  function naechsterSchaltpunkt(z, kalenderMs) {
    return LogoZeit.naechsterSchaltpunkt(netzZu(z.k), kalenderMs);
  }

  /** Die Schaltuhren aller LOGO! schalten gemeinsam: LogoZeit sieht sie wie die eines einzigen Programms. */
  function uhrGraph(zustaende) {
    const je = zustaende.map((z) => netzZu(z.k).plan.filter((b) => istUhr(b.typ)));
    const g = LogoZeit.uhrGraph({ plan: je.reduce((alle, liste) => alle.concat(liste), []) });
    const teile = (werte) => {
      let ab = 0;
      return je.map((liste) => werte.slice(ab, (ab += liste.length)));
    };
    const folgen = {};
    g.starts.forEach((start) => {
      folgen[teile(start).map((liste) => liste.join('')).join(',')] = g.folgen[start.join('')].map((x) => (
        { werte: teile(x.werte), impuls: teile(x.impuls) }));
    });
    return { starts: g.starts.map(teile), folgen: folgen };
  }

  /**
   * Die Zahlenliste des Programms: Sie enthält Bausteine, Verbindungen und Negationen, aber keine Lagen. Ein Programm mit
   * Fehlern hat keine; dann zählt alles, was darin steht.
   */
  function pruefform(daten) {
    const programm = programmAus(daten);
    const netz = programm === null ? null : LogoSim.uebersetze(aufgabe(), programm, false);
    return netz === null || netz.fehler.length > 0 ? ['ungueltig', daten] : LogoSim.antwortAusNetz(netz);
  }

  /** Wie groß das Programm ist; Ein- und Ausgänge zählen nicht als Bausteine. */
  function umfang(daten) {
    const programm = programmAus(daten);
    if (programm === null) return { lesbar: false, text: 'nicht lesbar' };
    if (programm.bloecke.length === 0) return { lesbar: true, text: 'leer' };
    const n = programm.bloecke.filter((b) => b.typ !== 'I' && b.typ !== 'Q').length;
    return { lesbar: true, text: n === 0 ? 'nur Ein- und Ausgänge' : n === 1 ? '1 Baustein' : n + ' Bausteine' };
  }

  function ausgelassen(daten, geladen) {
    const da = geladen.bloecke.map((b) => b.id);
    return programmAus(daten).bloecke.map((b) => b.id).filter((id) => da.indexOf(id) < 0);
  }

  function klemmen(z) {
    const plan = netzZu(z.k).plan;
    const ausgaenge = netzZu(z.k).ausgaenge.map((i) => plan[i]);
    const liest = (i) => plan.some((b) => b.quellen.some((q) => q !== null && q.art === 'e' && q.i === i));
    return {
      // Ein negierter Ausgang ohne Verbindung ist 1: Wer nur ihn setzt, hat etwas programmiert.
      leer: plan.every((b) => ausgaenge.indexOf(b) >= 0 && b.quellen[0] === null && b.negAus === 0),
      eingaenge: ADRESSEN.eingaenge.map((name, i) => ({ name: name, verwendet: liest(i) })),
      ausgaenge: ADRESSEN.ausgaenge.map((name, i) => ({ name: name, angesteuert: ausgaenge[i].quellen[0] !== null })),
    };
  }

  /** Die Signale je Eingang (I1 …) und je Baustein (seine Kennung). `w` hält sie in der Reihenfolge des übersetzten Programms. */
  function werte(daten, z, ein) {
    const aus = {};
    ADRESSEN.eingaenge.forEach((name, i) => { aus[name] = ein[i]; });
    LogoSim.uebersetze(aufgabe(), programmAus(daten), false).plan.forEach((b, i) => { aus[b.id] = z.w[i]; });
    return aus;
  }

  // Dieselben Änderungen wie bei der Logikaufgabe (mutationen in logik/kern/logo-zeitpruef.js).
  const ZEITFELDER = { EAV: ['th', 'tl'], TAKT: ['th', 'tl'], ZUFALL: ['th', 'tl'], TREPPE: ['t', 'tv', 'tvl'], KOMFORT: ['t', 'tl', 'tv', 'tvl'] };
  const FELDNAME = { th: 'TH', tl: 'TL', t: 'T', tv: 'T!', tvl: 'T!L' };
  const NOCKE_MINUTEN = 60;
  const DATUM_TAGE = 7;
  const ANDERE_ZEIT = 'Keine Anforderung bemerkt eine andere Zeit bei';

  const zweistellig = (x) => String(x).padStart(2, '0');

  function nockeVerschoben(par, i, feld, minuten) {
    const teile = par.nocken[i][feld].split(':').map(Number);
    const neu = (teile[0] * 60 + teile[1] + minuten + 1440) % 1440;
    const uhrzeit = zweistellig(Math.floor(neu / 60)) + ':' + zweistellig(neu % 60);
    const nocken = par.nocken.map((n, k) => (k === i ? Object.assign({}, n, { [feld]: uhrzeit }) : n));
    return Object.assign({}, par, { nocken: nocken });
  }

  function datumVerschoben(par, feld, tage) {
    const kalender = ElektroKalender;
    const ms = kalender.ausText(par[feld] + 'T00:00:00') + tage * 86400000;
    return ms < kalender.MIN || ms > kalender.MAX ? par : Object.assign({}, par, { [feld]: kalender.alsText(ms).slice(0, 10) });
  }

  /** Die Änderungen eines Zeitbausteins: je { meldung (Anfang des Satzes), wo, pars: geänderte Parameter }. */
  function aenderungenDerZeit(typ, par) {
    const liste = [];
    if (hat(ZEITFELDER, typ)) {
      // Ein kürzeres TH oder TL des Zufallsgenerators ist in jedem Lauf möglich: Bemerkbar ist nur ein längeres.
      const faktoren = typ === 'ZUFALL' ? [1.2] : [1.2, 0.8];
      ZEITFELDER[typ].forEach((feld) => liste.push({
        meldung: ANDERE_ZEIT, wo: FELDNAME[feld],
        pars: faktoren.map((f) => Object.assign({}, par, { [feld]: Math.round(par[feld] * f / 10) * 10 })),
      }));
      if (ZEITFELDER[typ][0] === 'th') {
        liste.push({ meldung: 'Keine Anforderung bemerkt vertauschte Zeiten bei', wo: 'TH, TL',
          pars: [Object.assign({}, par, { th: par.tl, tl: par.th })] });
      }
    } else if (typ === 'WOCHE') {
      par.nocken.forEach((n, i) => {
        if (n === null || n.tage.length === 0) return;
        ['ein', 'aus'].forEach((feld) => {
          if (n[feld] === null) return;
          liste.push({ meldung: ANDERE_ZEIT, wo: 'Nocke ' + (i + 1) + (feld === 'ein' ? ' Ein' : ' Aus'),
            pars: [NOCKE_MINUTEN, -NOCKE_MINUTEN].map((d) => nockeVerschoben(par, i, feld, d)) });
        });
      });
    } else if (typ === 'JAHR') {
      ['ein', 'aus'].forEach((feld) => liste.push({ meldung: ANDERE_ZEIT, wo: feld === 'ein' ? 'Ein-Datum' : 'Aus-Datum',
        pars: [DATUM_TAGE, -DATUM_TAGE].map((d) => datumVerschoben(par, feld, d)) }));
    }
    return liste;
  }

  /** Siehe PlanSim.zeitAenderungenInneres; ein Programm, das nicht lesbar ist, hat keine Zeiten. */
  function zeitAenderungen(daten) {
    if (!istObjekt(daten) || !Array.isArray(daten.bloecke)) return [];
    const liste = [];
    daten.bloecke.forEach((block, j) => {
      if (!istObjekt(block) || !istObjekt(block.par)) return;
      const mit = (par) => Object.assign({}, daten, { bloecke: daten.bloecke.map((y, i) => (i === j ? Object.assign({}, y, { par: par }) : y)) });
      aenderungenDerZeit(block.typ, block.par).forEach((x) => liste.push({
        id: block.id, meldung: x.meldung, wo: x.wo,
        varianten: x.pars.filter((par) => JSON.stringify(par) !== JSON.stringify(block.par)).map(mit),
      }));
    });
    return liste;
  }

  PlanSim.registriereInneres(TYP, {
    erzeuge: erzeuge,
    schritt: schritt,
    // Das Programm ändert sich in einem Lauf nie; verschieden sind nur die Werte und die Stände der Zeiten.
    schluessel: schluessel,
    ereignisse: ereignisse,
    laeuftAb: laeuftAb,
    uhren: uhren,
    naechsterSchaltpunkt: naechsterSchaltpunkt,
    uhrGraph: uhrGraph,
    pruefform: pruefform,
    zeitAenderungen: zeitAenderungen,
    klemmen: klemmen,
    umfang: umfang,
    werte: werte,
  });

  return { TYP, EDITOR, aufgabe, leer, ausgelassen };
});
