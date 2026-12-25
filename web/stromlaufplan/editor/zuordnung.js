/*
 * Die Zuordnungsliste im Stromlaufplan-Editor (global PlanZuordnung): je Ein- und Ausgang eines Bauteils mit Innenleben (die
 * LOGO!), was daran angeschlossen ist. Die Liste steht im Andockfeld unter der Fläche (andockfeld.js) und ist dieselbe beim
 * Bearbeiten, in der Simulation (mit dem Signal je Klemme, nur zum Ansehen) und im Lesemodus. Wird von editor/editor.js
 * geladen und mit dem Kontext des Editors gebaut (siehe dort).
 *
 *   PlanZuordnung.baue(k)     gibt zurück:
 *     bauteile()               die Kennungen der Bauteile der gezeigten Seite, die eine Liste haben
 *     hat(id)                  ob das Bauteil eine hat
 *     oeffne(id)               zeigt die Liste des Bauteils (ohne `id`: des einzigen) und fokussiert ihr erstes Feld
 *     schliesse(fokus)         blendet sie aus; mit `fokus` geht der Fokus an den Plan
 *     offen()                  die Kennung des Bauteils, dessen Liste zu sehen ist, sonst null
 *     zeige()                  schreibt den Stand des Plans in die Felder (nach jedem Zeichnen)
 *     uebernimm()              macht aus einer begonnenen Eingabe im Kommentar einen Rückgängig-Schritt
 *   PlanZuordnung.ausVerdrahtung(adressen, zeilen, textFuer)   ohne DOM, siehe unten
 *   PlanZuordnung.druckZeilen(bauteil)   die Zeilen der Liste für die Papierfassung (ohne DOM, siehe unten)
 *
 * Wie beim Programm der LOGO! steht jede Eingabe sofort im Plan, damit sie in Stand und Antwort ist, wenn die Seite
 * verlassen oder abgegeben wird; die Eingabe in einem Feld ist zusammen ein Rückgängig-Schritt.
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const PlanSim = global.PlanSim;
  const EditorTeile = global.EditorTeile;
  if (!Bib || !PlanSim || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanZuordnung: PlanBibliothek, PlanSim und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h } = EditorTeile.dom;
  const schluessel = Bib.kennzeichenSchluessel;

  const ID = 'zuordnung';
  const MAX_ZEILEN = 64;
  const VERHALTEN = [ ['', '–'], ['schliesser', 'Schließer (betätigt = 1)'], ['oeffner', 'Öffner (betätigt = 0)'] ];
  const VORGEGEBEN = 'Von der Aufgabe vorgegeben';
  const TEILS_VORGEGEBEN = 'Von der Aufgabe vorgegeben; die leeren Felder füllst du aus';

  /**
   * Die Liste, wie sie zur Verdrahtung passt. `adressen` sind die eines Bauteils aus PlanPruef.zuordnung, `zeilen` die
   * bisherigen, `textFuer(kennzeichen)` der Text der Aufgabe zum Betriebsmittel. Je Adresse kommt eine Zeile für jedes
   * unmittelbar angeschlossene Betriebsmittel; bisherige Zeilen mit einem weiter entfernten (etwa F2 vor dem Eingang) und
   * Zeilen ohne Betriebsmittel bleiben, alles andere fällt weg. Ein bisheriger Kommentar bleibt. Gibt { zeilen, offen }
   * zurück: `offen` sind die Adressen, an denen etwas hängt, das sich nicht bestimmen lässt.
   */
  function ausVerdrahtung(adressen, zeilen, textFuer) {
    const neu = [];
    const offen = [];
    adressen.forEach((a) => {
      const bisher = zeilen.filter((z) => z.adresse === a.adresse);
      const zeileMit = (name) => bisher.find((z) => schluessel(z.bmk) === name);
      const mit = (z, g) => {
        const aus = Object.assign({}, z);
        if (a.eingang && g.verhalten !== null) aus.verhalten = g.verhalten;
        return aus;
      };
      a.unmittelbar.forEach((g) => {
        const zeile = mit(Object.assign({ adresse: a.adresse, bmk: g.kennzeichen }, zeileMit(g.kennzeichen)), g);
        const text = zeile.kommentar || textFuer(g.kennzeichen);
        if (text) zeile.kommentar = text;
        neu.push(zeile);
      });
      let weiter = 0;
      a.mittelbar.forEach((g) => {
        const z = zeileMit(g.kennzeichen);
        if (!z) return;
        neu.push(mit(z, g));
        weiter += 1;
      });
      bisher.filter((z) => schluessel(z.bmk) === '' && (z.kommentar || z.verhalten)).forEach((z) => neu.push(Object.assign({}, z)));
      if (a.unmittelbar.length === 0 && weiter === 0 && a.mittelbar.length > 0) offen.push(a.adresse);
    });
    return { zeilen: neu, offen: offen };
  }

  /**
   * Die Liste zum Ausfüllen auf Papier: je Zeile [Adresse, Kennzeichen, Schaltverhalten, Kommentar], mit einer leeren für
   * jede Adresse ohne Eintrag. Ein Ausgang hat kein Schaltverhalten; dort steht wie im Editor ein Strich.
   */
  function druckZeilen(bauteil) {
    const adressen = Bib.eintrag(bauteil.typ).adressen;
    const liste = bauteil.zuordnung || [];
    const namen = { schliesser: 'Schließer', oeffner: 'Öffner' };
    return adressen.eingaenge.concat(adressen.ausgaenge).flatMap((adresse) => {
      const hier = liste.filter((z) => z.adresse === adresse);
      return (hier.length ? hier : [{}]).map((z) => [
        adresse, schluessel(z.bmk), adressen.ausgaenge.includes(adresse) ? '–' : namen[z.verhalten] || '', z.kommentar || '',
      ]);
    });
  }

  /** Die Betriebsmittel des Plans als Einträge der Auswahl: [ [kennzeichen, „S1 (Taster)“] ], nach dem Kennzeichen geordnet. */
  function betriebsmittelDesPlans(bauteile, ausser) {
    const nachName = new Map();
    bauteile.forEach((b) => {
      const name = schluessel(b.bmk);
      const e = Bib.eintrag(b.typ);
      if (name === '' || !e || b.id === ausser || e.rolle === 'text' || e.rolle === 'quelle') return;
      const haupt = e.antrieb !== null;
      // Ein Hauptsymbol nennt das Gerät; nur mit Kontakten im Plan steht der Name des ersten da.
      if (!nachName.has(name) || (haupt && !nachName.get(name).haupt)) {
        nachName.set(name, { haupt: haupt, art: haupt ? PlanSim.artName(e.antrieb).replace(/^eine? /, '') : e.name });
      }
    });
    return Array.from(nachName.keys()).sort((a, b) => a.localeCompare(b, 'de', { numeric: true }))
      .map((name) => [name, name + ' (' + nachName.get(name).art + ')']);
  }

  function baue(k) {
    // Die offene Liste { id, inhalt, fuellen, zeilen, struktur } oder null.
    let ansicht = null;
    // Die begonnene Eingabe in einem Kommentar: { modell, vorher, letzter } oder null.
    let eingabe = null;

    const hat = (id) => {
      const b = k.bauteilMitId(id);
      const e = b ? Bib.eintrag(b.typ) : null;
      return !!e && e.adressen !== null && e.adressen !== undefined;
    };
    const bauteile = () => k.modell.bauteile.map((b) => b.id).filter(hat);
    const gesperrt = () => k.lesen || !!k.sim;

    function uebernimm() {
      if (!eingabe) return;
      const e = eingabe;
      eingabe = null;
      if (e.modell.verbuche(e.vorher)) k.aktualisiereAnzeige();
    }

    // ---------------- Schreiben ----------------
    /** Die Zeile, wie die Felder sie zeigen; was die Felder nicht zeigen, bleibt. */
    function liesZeile(z) {
      const aus = Object.assign({}, z.roh, { adresse: z.adresse });
      if (z.wahl.value !== schluessel(z.roh.bmk)) aus.bmk = z.wahl.value;
      if (z.verhalten) aus.verhalten = z.verhalten.value;
      aus.kommentar = z.kommentar.value;
      return aus;
    }

    const liesAlle = () => ansicht.zeilen.map(liesZeile);

    /** Trägt `zeilen` als einen Schritt ein. */
    function setze(zeilen) {
      uebernimm();
      const r = k.modell.setzeZuordnung(ansicht.id, zeilen);
      if (r.fehler) k.zeigeMeldung(r.fehler, true);
      if (r.ok) k.geaendert();
      else zeige();
      return r.ok;
    }

    /** Trägt die Eingabe in einem Kommentar ein, ohne für jedes Zeichen einen Schritt zu machen. */
    function tippe() {
      // Hat sich der Plan seit dem letzten Zeichen anders geändert, beginnt ein neuer Schritt.
      if (eingabe && (eingabe.modell !== k.modell || k.modell.merke() !== eingabe.letzter)) uebernimm();
      const vorher = eingabe ? eingabe.vorher : k.modell.merke();
      const r = k.modell.setzeZuordnung(ansicht.id, liesAlle(), vorher);
      if (r.fehler) k.zeigeMeldung(r.fehler, true);
      if (!r.ok) return;
      eingabe = { modell: k.modell, vorher: vorher, letzter: k.modell.merke() };
      k.geaendert();
    }

    function ergaenzeZeile(adresse) {
      const zeilen = liesAlle();
      let stelle = zeilen.length;
      zeilen.forEach((z, i) => { if (z.adresse === adresse) stelle = i + 1; });
      const nummer = zeilen.filter((z) => z.adresse === adresse).length;
      zeilen.splice(stelle, 0, { adresse: adresse });
      if (setze(zeilen)) fokussiere(adresse + '|' + nummer + '|wahl');
    }

    function entferneZeile(zeile) {
      const zeilen = liesAlle();
      zeilen.splice(ansicht.zeilen.indexOf(zeile), 1);
      if (setze(zeilen)) fokussiere(zeile.adresse + '|0|wahl');
    }

    function fuelle() {
      if (gesperrt()) return;
      uebernimm();
      const r = global.PlanPruef.zuordnung(k.modell.schaltung());
      if (!r.gueltig) { k.zeigeMeldung('Die Liste lässt sich nicht füllen: ' + r.fehler.join(' '), true); return; }
      const bezug = r.bauteile.find((x) => x.kennung === ansicht.id);
      if (!bezug) return;
      const texte = k.entwurf ? k.entwurf.betriebsmittel : k.aufgabe.betriebsmittel || [];
      const textFuer = (name) => {
        const bm = texte.find((x) => schluessel(x.kennzeichen) === name);
        return bm && typeof bm.text === 'string' ? bm.text : '';
      };
      const b = k.bauteilMitId(ansicht.id);
      const neu = ausVerdrahtung(bezug.adressen, b.zuordnung || [], textFuer);
      const geaendert = setze(neu.zeilen);
      const offen = neu.offen.length ? ' Bei ' + neu.offen.join(', ') + ' steht nichts unmittelbar an: Trag das Betriebsmittel selbst ein.' : '';
      k.zeigeMeldung((geaendert ? 'Aus der Verdrahtung gefüllt. Strg+Z nimmt es zurück.' : 'Die Liste passt schon zur Verdrahtung.') + offen, false);
    }

    // ---------------- Aufbau ----------------
    const feldSchluessel = () => {
      const a = document.activeElement;
      return a && ansicht && ansicht.inhalt.contains(a) ? a.getAttribute('data-feld') : null;
    };

    function fokussiere(name) {
      const n = ansicht && ansicht.inhalt.querySelector('[data-feld="' + name + '"]');
      if (n) n.focus();
    }

    /** Das erste Feld in `zeilen`, das sich ändern lässt; undefined ohne. */
    const erstesFreie = (zeilen) => zeilen
      .flatMap((z) => [z.wahl, z.verhalten, z.kommentar])
      .find((f) => f && !f.disabled && !f.readOnly);

    /** Weiter zum ersten freien Feld der nächsten Zeilen. */
    function naechsteZeile(zeile) {
      const ziel = erstesFreie(ansicht.zeilen.slice(ansicht.zeilen.indexOf(zeile) + 1));
      if (ziel) ziel.focus();
    }

    const auswahl = (klasse, name, eintraege) => h('select', { class: 'le-feld ' + klasse, 'aria-label': name },
      ...eintraege.map((e) => h('option', { value: e[0], text: e[1] })));

    function baueZeile(adresse, eingang, nummer, eintraege, voll) {
      const zusatz = nummer > 0 ? ', ' + (nummer + 1) + '. Zeile' : '';
      const wahl = auswahl('sp-zl-wahl', adresse + ' Betriebsmittel' + zusatz, eintraege);
      const verhalten = eingang ? auswahl('sp-zl-verhalten', adresse + ' Schaltverhalten' + zusatz, VERHALTEN) : null;
      const kommentar = h('input', { type: 'text', class: 'le-feld sp-zl-kommentar', maxlength: Bib.TEXT_ZEICHEN, autocomplete: 'off', 'aria-label': adresse + ' Kommentar' + zusatz });
      const signal = h('span', { class: 'sp-zl-signal' });
      const knopf = nummer === 0
        ? h('button', { type: 'button', class: 'le-knopf sp-zl-knopf', text: '+', title: 'Noch ein Betriebsmittel an ' + adresse + ' eintragen', 'aria-label': 'Zeile für ' + adresse + ' ergänzen' })
        : h('button', { type: 'button', class: 'le-knopf sp-zl-knopf', text: '×', title: 'Diese Zeile entfernen', 'aria-label': adresse + ', ' + (nummer + 1) + '. Zeile entfernen' });
      const schloss = h('span', { class: 'sp-zl-schloss', 'aria-hidden': 'true', text: '🔒' });
      const element = h('div', { class: 'sp-zl-zeile' },
        h('span', { class: 'sp-zl-adresse', text: nummer === 0 ? adresse : '' }, schloss), signal, wahl,
        verhalten || h('span', { class: 'sp-zl-ohne', text: '–', title: 'Ein Ausgang schaltet immer wie ein Schließer; hier ist nichts anzugeben.' }),
        kommentar, knopf);
      const zeile = { adresse, eingang, nummer, element, wahl, verhalten, kommentar, signal, knopf, roh: {}, voll: voll && nummer === 0 };
      [ [wahl, 'wahl'], [verhalten, 'verhalten'], [kommentar, 'kommentar'], [knopf, 'knopf'] ].forEach((f) => {
        if (f[0]) f[0].setAttribute('data-feld', adresse + '|' + nummer + '|' + f[1]);
      });
      wahl.addEventListener('change', () => setze(liesAlle()));
      if (verhalten) verhalten.addEventListener('change', () => setze(liesAlle()));
      kommentar.addEventListener('input', tippe);
      kommentar.addEventListener('change', uebernimm);
      kommentar.addEventListener('blur', uebernimm);
      kommentar.addEventListener('keydown', (e) => {
        if (e.key !== 'Enter') return;
        e.preventDefault();
        uebernimm();
        naechsteZeile(zeile);
      });
      knopf.addEventListener('click', () => (nummer === 0 ? ergaenzeZeile(adresse) : entferneZeile(zeile)));
      return zeile;
    }

    const spaltenKopf = (eingang) => h('div', { class: 'sp-zl-zeile sp-zl-spaltenkopf', 'aria-hidden': 'true' },
      ...['', '', 'Betriebsmittel', eingang ? 'Schaltverhalten' : '', 'Kommentar', ''].map((t) => h('span', { text: t })));

    /** Baut die Felder neu; gebraucht, wenn sich die Zahl der Zeilen oder die Betriebsmittel des Plans ändern. */
    function baueFelder(adressen, je, eintraege, voll) {
      const fokus = feldSchluessel();
      ansicht.zeilen = [];
      const spalte = (name, liste, eingang) => h('div', { class: 'sp-zl-spalte' + (eingang ? '' : ' sp-zl-ausgaenge'), role: 'group', 'aria-label': name },
        h('div', { class: 'sp-zl-gruppe', text: name }), spaltenKopf(eingang),
        ...liste.map((adresse) => {
          const anzahl = je.get(adresse).length;
          const zeilen = [];
          for (let i = 0; i < anzahl; i++) zeilen.push(baueZeile(adresse, eingang, i, eintraege, voll));
          ansicht.zeilen.push(...zeilen);
          return h('div', { class: 'sp-zl-adressblock' }, ...zeilen.map((z) => z.element));
        }));
      ansicht.inhalt.replaceChildren(spalte('Eingänge', adressen.eingaenge, true), spalte('Ausgänge', adressen.ausgaenge, false));
      if (fokus) fokussiere(fokus);
    }

    function setzeWert(feld, wert) {
      if (feld.value !== wert) feld.value = wert;
    }

    /** Das Signal an der Klemme in der Simulation: '1', '0', '–' ohne Versorgung; null beim Bearbeiten. */
    function signalVon(id, adressen, zeile) {
      if (!k.sim || !k.sim.letzte || !k.sim.letzte.innenleben) return null;
      const innen = k.sim.letzte.innenleben[id];
      if (!innen || !innen.versorgt) return '–';
      const liste = zeile.eingang ? adressen.eingaenge : adressen.ausgaenge;
      return String((zeile.eingang ? innen.ein : innen.aus)[liste.indexOf(zeile.adresse)]);
    }

    function zeige() {
      if (!ansicht) return;
      if (!hat(ansicht.id)) {
        const andere = bauteile();
        if (andere.length === 0) { schliesse(false); return; }
        ansicht.id = andere[0];
      }
      const b = k.bauteilMitId(ansicht.id);
      const adressen = Bib.eintrag(b.typ).adressen;
      const liste = b.zuordnung || [];
      const je = new Map(adressen.eingaenge.concat(adressen.ausgaenge).map((a) => [a, liste.filter((z) => z.adresse === a)]));
      je.forEach((zeilen, a) => { if (zeilen.length === 0) je.set(a, [{ adresse: a }]); });
      const eintraege = [ ['', '– keines –'] ].concat(betriebsmittelDesPlans(k.modell.bauteile, b.id));
      // Ein Kennzeichen der Liste, das der Plan nicht (mehr) hat, bleibt wählbar und heißt so.
      liste.forEach((z) => {
        const name = schluessel(z.bmk);
        if (name !== '' && !eintraege.some((e) => e[0] === name)) eintraege.push([name, name + ' (nicht im Plan)']);
      });
      const voll = liste.length >= MAX_ZEILEN;
      const struktur = JSON.stringify([ansicht.id, Array.from(je.values()).map((z) => z.length), eintraege, voll]);
      if (struktur !== ansicht.struktur) {
        ansicht.struktur = struktur;
        baueFelder(adressen, je, eintraege, voll);
      }
      k.andockfeld.benenne('Zuordnungsliste ' + (schluessel(b.bmk) !== '' ? schluessel(b.bmk) : 'der ' + Bib.eintrag(b.typ).name));
      const festeFelder = k.modell.festeZeilenfelder(b.id);
      const aus = gesperrt();
      const nr = new Map();
      ansicht.zeilen.forEach((zeile) => {
        const i = nr.get(zeile.adresse) || 0;
        nr.set(zeile.adresse, i + 1);
        zeile.roh = je.get(zeile.adresse)[i];
        // Eine Adresse ohne Eintrag zeigt eine leere Zeile, die nicht in der Liste steht.
        const vorgegeben = festeFelder[liste.indexOf(zeile.roh)] || [];
        const fest = vorgegeben.length > 0;
        setzeWert(zeile.wahl, schluessel(zeile.roh.bmk));
        if (zeile.verhalten) setzeWert(zeile.verhalten, zeile.roh.verhalten || '');
        setzeWert(zeile.kommentar, zeile.roh.kommentar || '');
        zeile.wahl.disabled = aus || vorgegeben.includes('bmk');
        if (zeile.verhalten) zeile.verhalten.disabled = aus || vorgegeben.includes('verhalten');
        // Schreibgeschützt statt gesperrt: Ein langer Kommentar bleibt so lesbar.
        zeile.kommentar.readOnly = aus || vorgegeben.includes('kommentar');
        zeile.knopf.disabled = aus || zeile.voll || (fest && zeile.nummer > 0);
        zeile.knopf.style.visibility = k.lesen ? 'hidden' : '';
        zeile.element.classList.toggle('sp-zl-fest', fest);
        const frei = !aus && [zeile.wahl, zeile.verhalten, zeile.kommentar].some((f) => f && !f.disabled && !f.readOnly);
        zeile.element.title = !fest ? '' : frei ? TEILS_VORGEGEBEN : VORGEGEBEN;
        const signal = signalVon(b.id, adressen, zeile);
        zeile.signal.textContent = signal === null || zeile.nummer > 0 ? '' : signal;
        zeile.signal.classList.toggle('sp-zl-eins', signal === '1');
        zeile.signal.title = signal === null ? '' : signal === '–' ? 'Die LOGO! hat keine Versorgung.' : 'Signal an ' + zeile.adresse + ': ' + signal;
      });
      ansicht.inhalt.classList.toggle('sp-zl-sim', !!k.sim);
      if (ansicht.fuellen) ansicht.fuellen.disabled = aus;
    }

    // ---------------- Öffnen und Schließen ----------------
    function schliesse(fokus) {
      if (!ansicht) return;
      uebernimm();
      ansicht = null;
      k.andockfeld.schliesse();
      k.aktualisiereAnzeige();
      if (fokus) k.wurzel.focus({ preventScroll: true });
    }

    /** Die Tasten im Feld gehören ihm: Entf, R oder die Pfeiltasten dürfen den Plan nicht ändern. */
    function beiTaste(e) {
      if (k.dialoge.offen || k.menues.offen) return;
      if (e.key === 'Escape') {
        e.preventDefault();
        e.stopPropagation();
        schliesse(true);
        return;
      }
      const taste = e.key.toLowerCase();
      const strg = e.ctrlKey || e.metaKey;
      // Speichern und Öffnen gelten im ganzen Editor.
      if (strg && (taste === 's' || taste === 'o')) return;
      e.stopPropagation();
      // In einem Textfeld macht der Browser selbst rückgängig.
      if (!strg || (taste !== 'z' && taste !== 'y') || e.target.tagName === 'INPUT') return;
      e.preventDefault();
      if (taste === 'y' || e.shiftKey) k.wieder();
      else k.zurueck();
    }

    function oeffne(id) {
      const ziel = id !== undefined && hat(id) ? id : bauteile()[0];
      if (ziel === undefined) return;
      k.eigenschaften.schliesse(true);
      k.strompfade.schliesse(true);
      k.schliesseMenue();
      if (!ansicht) {
        const inhalt = h('div', { class: 'sp-zl' });
        const fuellen = k.erstellen && global.PlanPruef
          ? h('button', { type: 'button', class: 'le-knopf', text: 'Aus der Verdrahtung füllen', title: 'Die Betriebsmittel so eintragen, wie sie im Plan angeschlossen sind' })
          : null;
        if (fuellen) fuellen.addEventListener('click', fuelle);
        ansicht = { id: ziel, inhalt: inhalt, fuellen: fuellen, zeilen: [], struktur: '' };
        k.andockfeld.zeige({ id: ID, titel: 'Zuordnungsliste', kopf: fuellen ? [fuellen] : [], inhalt: inhalt, taste: beiTaste, schliessen: () => schliesse(true) });
      }
      ansicht.id = ziel;
      // Die Fläche wird kleiner; der Plan wird neu gezeigt und dabei die Liste gefüllt.
      k.zeichne();
      const erstes = erstesFreie(ansicht.zeilen);
      if (erstes) erstes.focus({ preventScroll: true });
      else k.andockfeld.element.querySelector('.sp-dock-zu').focus({ preventScroll: true });
    }

    return { bauteile, hat, oeffne, schliesse, offen: () => (ansicht ? ansicht.id : null), zeige, uebernimm };
  }

  global.PlanZuordnung = { baue, ausVerdrahtung, druckZeilen };
})(typeof window !== 'undefined' ? window : globalThis);
