/*
 * LOGO-Simulation und Anforderungsausdrücke in JavaScript.
 *
 * Läuft unverändert in Node (require) und im Browser (window.LogoSim).
 * Der Editor simuliert damit, die Werkzeuge übersetzen damit Schaltungen und
 * Anforderungen für den Prüfkern und spielen dessen Gegenbeispiele nach.
 * Bewertet wird im Maxima-Prüfkern (kern/logo-kern.mac, maßgeblich für STACK)
 * und, wo kein Maxima läuft, im JS-Prüfkern (kern/logo-pruef.js), der darauf
 * aufbaut. Diese Simulation muss genauso einschwingen wie der Maxima-Kern;
 * test/orakel.test.js prüft das.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik();
  else wurzel.LogoSim = fabrik();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // ------------------------------------------------------------------
  // Bausteine
  // ------------------------------------------------------------------
  // `offen` ist der Wert eines unbeschalteten Eingangs. AND/NAND: 1, OR/NOR/XOR: 0
  // wie bei LOGO, damit Schüler wie dort nur einen Teil der Eingänge belegen
  // können. Für NOT und Q gibt es bei LOGO keinen sinnvollen offenen Fall; 0.
  // `code` ist die Nummer im Maxima-Prüfkern.
  const TYPEN = {
    AND:  { code: 1, eingaenge: 4, offen: 1, f: (e) => e.every((x) => x === 1) },
    NAND: { code: 2, eingaenge: 4, offen: 1, f: (e) => !e.every((x) => x === 1) },
    OR:   { code: 3, eingaenge: 4, offen: 0, f: (e) => e.some((x) => x === 1) },
    NOR:  { code: 4, eingaenge: 4, offen: 0, f: (e) => !e.some((x) => x === 1) },
    XOR:  { code: 5, eingaenge: 2, offen: 0, f: (e) => e[0] !== e[1] },
    NOT:  { code: 6, eingaenge: 1, offen: 0, f: (e) => e[0] === 0 },
    // Eingänge [S, R]. Wie bei LOGO hat Rücksetzen Vorrang (S=R=1 → 0).
    RS:   { code: 7, eingaenge: 2, offen: 0, speichernd: true },
    Q:    { code: 8, eingaenge: 1, offen: 0, f: (e) => e[0] === 1 },
  };

  // ------------------------------------------------------------------
  // Eingangsarten
  // ------------------------------------------------------------------
  // Wie in der LOGO!Soft-Simulation. Im Editor muss man einen Taster
  // festhalten, beim Loslassen springt er zurück; ein Schalter wechselt bei
  // jedem Klick. Für die Prüfung zählt nur: Taster-Öffner liefern in
  // Ruhestellung 1, und ein Schalter kann beim Einschalten schon auf „Ein“
  // stehen. „betätigt“ heißt beim Schalter „eingeschaltet“.
  // `code` ist die Nummer im Maxima-Prüfkern.
  const ARTEN = { taster_schliesser: 0, taster_oeffner: 1, schalter: 2 };

  // ------------------------------------------------------------------
  // Übersetzen
  // ------------------------------------------------------------------
  /**
   * Prüft die Schaltung gegen die Aufgabe und baut den Auswerteplan.
   * Ausgänge der Aufgabe, die die Schaltung nicht enthält, werden als
   * unbeschaltete Q-Bausteine angehängt (sie bleiben dann 0).
   * Eingangsbausteine (typ 'I') werden auf ihren Eingang aufgelöst.
   *
   * Mit `fremde` (Lösung von Lernenden) darf die Schaltung auch Ein- und Ausgänge enthalten, die die Aufgabe nicht
   * hat (Nummern I1, Q3 …), wie in LOGO!Soft Comfort: Ein fremder Eingang wird nie betätigt (Signal 0, Quelle
   * {art:'x'}); ein fremder Ausgang bleibt als Q-Baustein im Plan (er kann Quelle einer Rückführung sein), gehört aber
   * nicht zu `ausgaenge` und zählt bei keiner Anforderung. Ohne `fremde` (Prüfung von Schaltungen der Lehrkraft)
   * sind sie ein Fehler, damit ein Tippfehler in einer Musterlösung auffällt.
   * @returns {{fehler: string[], plan: object[], eingaenge: object[], ausgaenge: object[]}}
   *   plan[j] = {id, typ, quellen: [null | {art:'e', i} | {art:'b', i}]}, ausgaenge[k].block = Planindex
   */
  function uebersetze(aufgabe, schaltung, fremde) {
    const fehler = [];
    const eingaenge = aufgabe.eingaenge || [];
    const eIndex = new Map(eingaenge.map((e, i) => [e.id, i]));
    const ausgabeIds = new Set((aufgabe.ausgaenge || []).map((a) => a.id));
    eingaenge.forEach((e) => {
      if (!(e.art in ARTEN)) fehler.push(`Eingang ${e.id}: Art „${e.art}“ unbekannt (${Object.keys(ARTEN).join(', ')}).`);
    });

    // Eingangsbausteine {id, typ:'I', eingang:'I1'} sind nur Stellvertreter eines
    // Eingangs der Aufgabe (derselbe Eingang darf in Dateien mehrfach liegen). Sie kommen
    // nicht in den Plan; eine Quelle, die auf sie zeigt, liest direkt den Eingang.
    // Quellen dürfen auch die Eingangs-Id selbst nennen.
    const alle = (schaltung && schaltung.bloecke) || [];
    const fremderEingang = (name) => fremde === true && /^I\d+$/.test(name) && !eIndex.has(name);
    const eAlias = new Map();
    for (const b of alle.filter((x) => x.typ === 'I')) {
      if (eAlias.has(b.id) || eIndex.has(b.id)) fehler.push(`Bezeichnung ${b.id} kommt doppelt vor.`);
      if (eIndex.has(b.eingang)) eAlias.set(b.id, { art: 'e', i: eIndex.get(b.eingang) });
      else if (fremderEingang(b.eingang)) eAlias.set(b.id, { art: 'x' });
      else fehler.push(`${b.id}: Eingang „${b.eingang}“ gibt es in der Aufgabe nicht.`);
    }

    const bloecke = alle.filter((x) => x.typ !== 'I');
    for (const a of aufgabe.ausgaenge || []) {
      if (!bloecke.some((b) => b.id === a.id)) bloecke.push({ id: a.id, typ: 'Q', ein: [] });
    }

    const bIndex = new Map();
    bloecke.forEach((b, i) => {
      if (bIndex.has(b.id) || eIndex.has(b.id) || eAlias.has(b.id)) fehler.push(`Bezeichnung ${b.id} kommt doppelt vor.`);
      bIndex.set(b.id, i);
    });

    const plan = bloecke.map((b) => {
      const typ = TYPEN[b.typ];
      if (!typ) {
        fehler.push(`${b.id}: unbekannter Baustein „${b.typ}“.`);
        return { id: b.id, typ: 'Q', quellen: [null] };
      }
      if (b.typ === 'Q' && !ausgabeIds.has(b.id) && !(fremde === true && /^Q\d+$/.test(b.id))) fehler.push(`${b.id}: Ausgang gibt es in der Aufgabe nicht.`);
      if (b.typ !== 'Q' && ausgabeIds.has(b.id)) fehler.push(`${b.id}: Name eines Ausgangs für einen ${b.typ}-Baustein.`);
      const ein = b.ein || [];
      if (ein.length > typ.eingaenge) fehler.push(`${b.id}: ${b.typ} hat höchstens ${typ.eingaenge} Eingänge.`);
      // Negationen: neg_ein = Pinnummern ab 1, neg_aus = true/false.
      const negEin = new Array(typ.eingaenge).fill(0);
      for (const k of b.neg_ein || []) {
        if (Number.isInteger(k) && k >= 1 && k <= typ.eingaenge) negEin[k - 1] = 1;
        else fehler.push(`${b.id}: negierter Eingang ${k} gibt es bei ${b.typ} nicht.`);
      }
      const negAus = b.neg_aus ? 1 : 0;
      const quellen = [];
      for (let k = 0; k < typ.eingaenge; k++) {
        const q = ein[k];
        if (q === undefined || q === null || q === '') quellen.push(null);
        else if (eIndex.has(q)) quellen.push({ art: 'e', i: eIndex.get(q) });
        else if (eAlias.has(q)) quellen.push(eAlias.get(q));
        else if (bIndex.has(q)) quellen.push({ art: 'b', i: bIndex.get(q) });
        else if (fremderEingang(q)) quellen.push({ art: 'x' });
        else {
          fehler.push(`${b.id}: Eingang ${k + 1} ist mit unbekanntem ${q} verbunden.`);
          quellen.push(null);
        }
      }
      return { id: b.id, typ: b.typ, quellen, negEin, negAus };
    });

    const ausgaenge = (aufgabe.ausgaenge || []).map((a) => ({ ...a, block: bIndex.get(a.id) }));
    return { fehler, plan, eingaenge, ausgaenge };
  }

  // ------------------------------------------------------------------
  // Antwort für den Prüfkern
  // ------------------------------------------------------------------
  /**
   * Übersetztes Netz → Zahlenliste [bl, aus], wie sie lk_bewerte (kern/logo-kern.mac)
   * und bewerteListe (kern/logo-pruef.js) erwarten; dasselbe schreibt der Editor.
   * Je Baustein [typcode, q1, …, qK, neg] mit q: 0 unbeschaltet, -i Eingang i, j Baustein j (ab 1) und neg als
   * Bitmaske (Bit k-1 = Eingang k, Bit K = Ausgang). Ein fremder Eingang (Quelle {art:'x'}, immer 0) ist ein
   * beschalteter Pin und steht als -(n+1) für „Eingang n+1“, den es in der Aufgabe nicht gibt und der nie betätigt
   * wird. Er darf nicht als unbeschaltet stehen: Ein freier Pin wirkt nicht mit, auch nicht negiert, ein fremder
   * Eingang liefert dagegen 0 (negiert 1). So ist die Antwort eine gewöhnliche Zahlenliste, und beide Prüfkerne
   * rechnen sie mit einem Signal mehr (immer 0) ohne Sonderfall gleich.
   */
  function antwortAusNetz(netz) {
    const fremd = -(netz.eingaenge.length + 1);
    const bl = netz.plan.map((b) => {
      const neg = b.negEin.reduce((m, x, k) => m + (x << k), 0) + (b.negAus << b.negEin.length);
      return [TYPEN[b.typ].code].concat(b.quellen.map((s) => (s === null ? 0 : s.art === 'x' ? fremd : s.art === 'e' ? -(s.i + 1) : s.i + 1)), [neg]);
    });
    return [bl, netz.ausgaenge.map((a) => a.block + 1)];
  }

  /** Schaltung → [bl, aus] als JS-Wert; wirft bei ungültiger Schaltung. `fremde` wie bei uebersetze. */
  function antwortListe(aufgabe, schaltung, fremde) {
    const netz = uebersetze(aufgabe, schaltung, fremde);
    if (netz.fehler.length) throw new Error('Schaltung ungültig: ' + netz.fehler.join(' '));
    return antwortAusNetz(netz);
  }

  // ------------------------------------------------------------------
  // Simulation
  // ------------------------------------------------------------------
  /** LOGO-Signal je Eingang aus der Maske „betätigt“ (Bit i = Eingang i+1). */
  function signale(eingaenge, maske) {
    return eingaenge.map((e, i) => ((maske >> i) & 1) ^ (e.art === 'taster_oeffner' ? 1 : 0));
  }

  /**
   * Rechnet die Bausteine in Planreihenfolge immer wieder durch, bis ein
   * Durchlauf nichts mehr ändert; jeder Baustein sieht die aktuellsten Werte.
   * Ohne ruhigen Durchlauf in 2m+4 Durchläufen schwingt die Schaltung.
   * Bewusste Abweichung von LOGO (ein Durchlauf je Zyklus): Bewertet wird der
   * Ruhezustand nach einem Schritt, nicht einzelne Zyklen.
   */
  function einschwingen(plan, sig, werteAlt) {
    const w = werteAlt.slice();
    const grenze = 2 * plan.length + 4;
    let zuletzt = [];
    for (let zyklus = 0; zyklus < grenze; zyklus++) {
      let geaendert = false;
      zuletzt = [];
      for (let j = 0; j < plan.length; j++) {
        const b = plan[j];
        const typ = TYPEN[b.typ];
        // Negierte Eingänge kehren den ankommenden Wert um, ein negierter Ausgang
        // den Ausgang; w[j] ist der Ausgang nach der Negation, der gespeicherte
        // RS-Zustand also w[j] ^ negAus. Ein freier Pin wirkt nicht mit: Er
        // bekommt den neutralen Wert, auch wenn seine Negation gesetzt ist.
        const e = b.quellen.map((q, k) => (q === null ? typ.offen : (q.art === 'e' ? sig[q.i] : q.art === 'x' ? 0 : w[q.i]) ^ b.negEin[k]));
        const alt = w[j] ^ b.negAus;
        const roh = typ.speichernd ? (e[1] === 1 ? 0 : e[0] === 1 ? 1 : alt) : typ.f(e) ? 1 : 0;
        const neu = roh ^ b.negAus;
        if (neu !== w[j]) { w[j] = neu; geaendert = true; zuletzt.push(plan[j].id); }
      }
      if (!geaendert) return { werte: w, stabil: true };
    }
    // Schwingt: die Bausteine, die sich im letzten Durchlauf noch geändert
    // haben, bilden die schwingende Rückkopplung (für Meldung und Markierung).
    return { werte: w, stabil: false, schwinger: zuletzt };
  }

  /** Zustand {maske, werte, aus (Ausgänge in Aufgabenreihenfolge), stabil}. */
  function zustand(netz, maske, r) {
    return { maske, werte: r.werte, aus: netz.ausgaenge.map((a) => r.werte[a.block]), stabil: r.stabil, schwinger: r.schwinger || [] };
  }

  /**
   * Einschalten: Taster in Ruhestellung, die in `start` genannten Eingänge
   * (Nummern ab 1, Schalter) auf „Ein“, alle Bausteine im Zustand 0 (ein
   * negierter Ausgang zeigt also 1), eingeschwungen.
   */
  function einschalten(netz, start) {
    const maske = (start || []).reduce((m, i) => m | (1 << (i - 1)), 0);
    return zustand(netz, maske, einschwingen(netz.plan, signale(netz.eingaenge, maske), netz.plan.map((b) => b.negAus)));
  }

  /** Ein Schritt: Eingang i (ab 1) wechselt, danach einschwingen. */
  function schritt(netz, z, i) {
    const maske = z.maske ^ (1 << (i - 1));
    return zustand(netz, maske, einschwingen(netz.plan, signale(netz.eingaenge, maske), z.werte));
  }

  /** Masken aller Einschaltzustände (Schalter in jeder Stellung), aufsteigend wie im Prüfkern. */
  function startMasken(eingaenge) {
    const pos = [];
    eingaenge.forEach((e, i) => { if (e.art === 'schalter') pos.push(i); });
    const masken = [];
    for (let k = 0; k < 1 << pos.length; k++) masken.push(pos.reduce((m, p, j) => m | (((k >> j) & 1) << p), 0));
    return masken;
  }

  // ------------------------------------------------------------------
  // Anforderungsausdrücke
  // ------------------------------------------------------------------
  // Grammatik (schwächste Bindung zuerst):
  //   folge := oder ['->' folge]
  //   oder  := und {'oder' und}
  //   und   := nicht {'und' nicht}
  //   nicht := 'nicht' nicht | atom
  //   atom  := '(' folge ')' | ('vorher'|'steigt'|'faellt') '(' NAME ')' | NAME | 0 | 1 | wahr | falsch
  // NAME ist ein Eingang (Id oder Gerät, Wert „betätigt“/„eingeschaltet“) oder
  // ein Ausgang (Id oder Gerät, Wert nach dem Schritt).
  const SCHLUESSELWORTE = new Set(['und', 'oder', 'nicht', 'vorher', 'steigt', 'faellt', 'fällt', 'wahr', 'falsch']);

  function zerlege(text) {
    const tokens = [];
    const re = /\s*(->|\(|\)|[A-Za-zÄÖÜäöüß_][A-Za-z0-9ÄÖÜäöüß_]*|[01])/y;
    let pos = 0;
    text = text.trim();
    while (pos < text.length) {
      re.lastIndex = pos;
      const m = re.exec(text);
      if (!m) throw new Error(`Unerwartetes Zeichen bei „${text.slice(pos)}“`);
      tokens.push(m[1]);
      pos = re.lastIndex;
      while (pos < text.length && /\s/.test(text[pos])) pos++;
    }
    return tokens;
  }

  /** Namen der Aufgabe → {art:'e', i} (Eingang) bzw. {art:'a', k} (Ausgang), jeweils ab 0. */
  function namensraum(aufgabe) {
    const namen = new Map();
    const setze = (n, v) => { if (n) namen.set(n, v); };
    (aufgabe.eingaenge || []).forEach((e, i) => { setze(e.id, { art: 'e', i }); setze(e.name, { art: 'e', i }); });
    (aufgabe.ausgaenge || []).forEach((a, k) => { setze(a.id, { art: 'a', k }); setze(a.name, { art: 'a', k }); });
    return namen;
  }

  function parse(text, namen) {
    const t = zerlege(text);
    let p = 0;
    const sieh = () => t[p];
    const nimm = (erwartet) => {
      if (erwartet !== undefined && t[p] !== erwartet) throw new Error(`„${erwartet}“ erwartet in „${text}“`);
      return t[p++];
    };
    const name = () => {
      const n = nimm();
      if (n === undefined || SCHLUESSELWORTE.has(n) || !namen.has(n)) throw new Error(`Unbekannter Name „${n}“ in „${text}“`);
      return namen.get(n);
    };
    function folge() {
      const l = oder();
      if (sieh() === '->') { nimm(); return { op: '->', l, r: folge() }; }
      return l;
    }
    function oder() {
      let l = und();
      while (sieh() === 'oder') { nimm(); l = { op: 'oder', l, r: und() }; }
      return l;
    }
    function und() {
      let l = nicht();
      while (sieh() === 'und') { nimm(); l = { op: 'und', l, r: nicht() }; }
      return l;
    }
    function nicht() {
      if (sieh() === 'nicht') { nimm(); return { op: 'nicht', x: nicht() }; }
      return atom();
    }
    function atom() {
      const s = sieh();
      if (s === '(') { nimm(); const x = folge(); nimm(')'); return x; }
      if (s === '1' || s === 'wahr') { nimm(); return { op: 'konst', w: 1 }; }
      if (s === '0' || s === 'falsch') { nimm(); return { op: 'konst', w: 0 }; }
      if (s === 'vorher' || s === 'steigt' || s === 'faellt' || s === 'fällt') {
        nimm(); nimm('('); const v = name(); nimm(')');
        return { op: s === 'fällt' ? 'faellt' : s, v };
      }
      return { op: 'var', v: name() };
    }
    const baum = folge();
    if (p !== t.length) throw new Error(`Überzähliges „${t[p]}“ in „${text}“`);
    return baum;
  }

  /** Wert einer Größe in einem Zustand: Eingang = betätigt, Ausgang = Wert. */
  function wert(v, z) {
    return v.art === 'e' ? (z.maske >> v.i) & 1 : z.aus[v.k];
  }

  /** Wertet einen Ausdrucksbaum für den Schritt vor → nach aus (1/0). */
  function werte(baum, vor, nach) {
    switch (baum.op) {
      case 'konst': return baum.w;
      case 'var': return wert(baum.v, nach);
      case 'vorher': return wert(baum.v, vor);
      case 'steigt': return wert(baum.v, vor) === 0 && wert(baum.v, nach) === 1 ? 1 : 0;
      case 'faellt': return wert(baum.v, vor) === 1 && wert(baum.v, nach) === 0 ? 1 : 0;
      case 'nicht': return werte(baum.x, vor, nach) ? 0 : 1;
      case 'und': return werte(baum.l, vor, nach) && werte(baum.r, vor, nach) ? 1 : 0;
      case 'oder': return werte(baum.l, vor, nach) || werte(baum.r, vor, nach) ? 1 : 0;
      case '->': return !werte(baum.l, vor, nach) || werte(baum.r, vor, nach) ? 1 : 0;
    }
    throw new Error('Unbekannter Knoten ' + baum.op);
  }

  return {
    TYPEN, ARTEN, uebersetze, antwortAusNetz, antwortListe, signale, einschwingen, einschalten, schritt,
    startMasken, namensraum, parse, werte,
  };
});
