/*
 * Die Rückmeldung im Stromlaufplan-Editor (global PlanRueckmeldungAnsicht): die Spalte rechts neben dem Plan, die Prüfung („Lösung
 * prüfen“, in Scheiben, abbrechbar) und die Formverstöße der Musterlösung, die die Lehrkraft live sieht. Was die Spalte zeigt, sagt
 * das Ansichtsmodell (editor/rueckmeldung.js), wie die Suche läuft, sagt editor/pruefung.js; hier stehen nur Oberfläche und Zustand.
 * Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanRueckmeldungAnsicht.baue(k)   gibt zurück:
 *     rahmen                die Spalte (null, wo der Editor keine Rückmeldung hat)
 *     kannPruefen()         gibt es „Lösung prüfen“? (mit anzeige.feedback; ohne den Schalter nur im Lesemodus einer abgegebenen
 *                           Lösung, damit die Lehrkraft nachbewerten kann)
 *     pruefe()              prüft die angezeigte Seite und öffnet die Rückmeldung; gibt den Bericht zurück, null wenn die Suche noch
 *                           läuft (sie rechnet in Scheiben weiter, nach 0,4 s mit Fortschritt und Knopf zum Abbrechen)
 *     nachAenderung()       der Plan der angezeigten Seite hat sich geändert: eine Prüfung der alten Lösung endet, die Rückmeldung
 *                           gilt als veraltet; auf der Musterlösung der Lehrkraft werden die Formverstöße neu gerechnet
 *     nachSeitenwechsel()   zeigt die Rückmeldung der neuen Seite
 *     zeige()               zeichnet die Spalte neu
 *
 * Jede Seite hat ihre eigene Rückmeldung (`seite.rueckmeldung`); ein Klick auf einen Verstoß wählt die Bauteile, die er nennt, und
 * rückt sie ins Bild. Die Seite „Ausprobieren“ gehört nicht zur Aufgabe und wird nie geprüft. Jeder Zeitgeber läuft über die Liste
 * `k.aufraeumer`.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const Modell = global.PlanRueckmeldung;
  const Pruefung = global.PlanPruefung;
  const Symbole = global.PlanSymbole;
  if (!EditorTeile || !EditorTeile.dom || !Modell || !Pruefung || !Symbole) {
    throw new Error('PlanRueckmeldungAnsicht: EditorTeile.dom, PlanRueckmeldung, PlanPruefung und PlanSymbole müssen vorher geladen sein.');
  }
  const { h } = EditorTeile.dom;

  const ZEICHEN = { ok: '✓', falsch: '✗', offen: '○' };
  /** So lange läuft eine Prüfung, bevor die Spalte Fortschritt und den Knopf zum Abbrechen zeigt. */
  const FORTSCHRITT_NACH_MS = 400;
  const TAKT_MS = 500;
  /** So lange wartet die Anzeige der Formverstöße nach der letzten Änderung. */
  const LIVE_MS = 250;
  /** Ein Verstoß, der näher als so viele Bildschirmpixel am Rand der Fläche liegt, wird in die Mitte gerückt. */
  const RAND_PX = 24;
  const MAX_HINWEISE = 5;

  const liste = (klasse, texte) => h('ul', { class: klasse }, ...texte.map((t) => h('li', { text: t })));

  /** Der Ablauf eines Gegenbeispiels als eingeklappte Liste. */
  function ablaufKnoten(titel, schritte) {
    return h('details', { class: 'sp-fb-ablauf' }, h('summary', { text: titel }), h('ol', { class: 'sp-fb-schritte' }, ...schritte.map((t) => h('li', { text: t }))));
  }

  function verstoesseKnoten(zeile, gesperrt) {
    return h('ul', { class: 'sp-fb-verstoesse' }, ...zeile.verstoesse.map((v, i) => h('li', null, h('button', {
      type: 'button',
      class: 'sp-fb-verstoss',
      'data-bauteile': v.bauteile.join(' '),
      'data-nr': zeile.k + ':' + i,
      disabled: gesperrt || v.bauteile.length === 0,
      title: 'Die genannten Bauteile im Plan zeigen',
      text: v.text,
    }))));
  }

  function zeileKnoten(z, alt) {
    const grund = z.grund === null ? null : z.grundK === null
      ? h('span', { class: 'sp-fb-grund', text: z.grund })
      : h('button', { type: 'button', class: 'sp-fb-grund sp-fb-grundlink', 'data-grund': z.grundK, title: 'Zur genannten Anforderung springen', text: z.grund });
    const text = h('span', { class: 'sp-fb-zeilentext' },
      h('span', { class: 'sp-fb-text', text: z.text }),
      grund,
      z.fehlt === null ? null : h('span', { class: 'sp-fb-grund', text: z.fehlt }),
      z.verstoesse.length ? verstoesseKnoten(z, alt) : null,
      z.schritte.length ? ablaufKnoten('Gegenbeispiel: So wird die Anforderung verletzt', z.schritte) : null);
    const zeile = h('div', { class: 'sp-fb-zeile sp-fb-' + z.art + (alt ? ' sp-fb-alt' : '') },
      h('span', { class: 'sp-fb-zeichen', 'aria-hidden': 'true', text: ZEICHEN[z.art] }), text,
      z.punkte === null ? null : h('span', { class: 'sp-fb-pkt', text: z.punkte }));
    return h('li', { 'data-k': z.k }, zeile);
  }

  function gruppeKnoten(g, alt) {
    return h('section', { class: 'sp-fb-gruppe' },
      h('h3', { class: 'sp-fb-gruppentitel', text: g.titel }),
      h('ul', { class: 'sp-fb-liste' }, ...g.zeilen.map((z) => zeileKnoten(z, alt))));
  }

  /** Der Inhalt der Spalte zu einer Ansicht des Ansichtsmodells; `alt`: die Lösung hat sich seither geändert. */
  function ansichtKnoten(an, alt) {
    if (!an.gueltig) {
      return [h('div', { class: 'sp-fb-fehler' }, h('strong', { text: an.fehlerKopf }), liste('sp-fb-fehlerliste', an.fehler))];
    }
    if (an.schwingt) {
      return [h('div', { class: 'sp-fb-schwingt' },
        h('strong', { class: 'sp-fb-schwingt-kopf', text: 'Die Schaltung schwingt' }),
        h('span', { class: 'sp-fb-schwingt-text', text: an.schwingt.text }),
        an.schwingt.schritte.length ? ablaufKnoten('Ablauf, der zum Schwingen führt', an.schwingt.schritte) : null)];
    }
    const teile = [];
    if (an.summe) teile.push(h('div', { class: 'sp-fb-summe' }, h('span', { class: 'sp-fb-punkte', text: an.summe })));
    an.gruppen.forEach((g) => teile.push(gruppeKnoten(g, alt)));
    if (an.hinweise.length) {
      const mehr = an.hinweise.length - MAX_HINWEISE;
      teile.push(h('div', { class: 'sp-fb-hinweise' }, h('strong', { text: 'Hinweise' }),
        liste('sp-fb-hinweisliste', an.hinweise.slice(0, MAX_HINWEISE).concat(mehr > 0 ? ['… und ' + mehr + ' weitere'] : []))));
    }
    return teile;
  }

  function baue(k) {
    const kannPruefen = () => k.mitFeedback || (k.mitNachbewertung && k.lesen);
    const aktiv = k.mitFeedback || k.mitNachbewertung || k.mitFormLive;
    if (!aktiv) {
      return { rahmen: null, kannPruefen: () => false, pruefe: () => null, nachAenderung() {}, nachSeitenwechsel() {}, zeige() {} };
    }
    const jetzt = () => Date.now();
    const zeitgeber = new Set();
    let abgebaut = false;
    let zu = false;
    let liveAbbruch = null;

    /** Ruft `fn` nach `ms` auf; gibt eine Funktion zurück, die den Aufruf zurücknimmt. */
    function plane(fn, ms) {
      const id = global.setTimeout(() => { zeitgeber.delete(id); if (!abgebaut) fn(); }, ms);
      zeitgeber.add(id);
      return () => { global.clearTimeout(id); zeitgeber.delete(id); };
    }
    k.aufraeumer.push(() => {
      abgebaut = true;
      zeitgeber.forEach((id) => global.clearTimeout(id));
      zeitgeber.clear();
    });

    const fbZu = h('button', { type: 'button', class: 'sp-fb-zu' });
    const inhalt = h('div', { class: 'sp-fb-inhalt' });
    const titel = h('span', { class: 'sp-fb-titel', text: 'Rückmeldung' });
    const rahmen = h('div', { class: 'sp-rueckmeldung', hidden: true }, h('div', { class: 'sp-fb-innen' }, h('div', { class: 'sp-fb-kopf' }, titel, fbZu), inhalt));

    /** Die Seite zeigt die Formverstöße der Musterlösung live (nur der Erstellmodus). */
    const liveSeite = (s) => k.mitFormLive && s.id === 'muster';

    // ---------------- Prüfung ----------------
    function beendeLauf(rm) {
      if (rm.lauf) rm.lauf.bricheAb();
      rm.rechnet = false;
    }

    function fertigMit(s, rm, bericht) {
      if (s.rueckmeldung !== rm || rm.abgebrochen) return;
      rm.bericht = bericht;
      rm.rechnet = false;
      if (k.seite === s) zeichneRueckmeldung();
    }

    /** Zeigt nach einer kurzen Zeit, dass noch gerechnet wird, und hält die Sekunden aktuell, solange die Suche läuft. */
    function fortschritt(s, rm) {
      if (!rm.rechnet || s.rueckmeldung !== rm) return;
      rm.fortschritt = true;
      if (k.seite === s) zeichneRueckmeldung();
      plane(() => fortschritt(s, rm), TAKT_MS);
    }

    function pruefe() {
      if (!kannPruefen() || k.sim) return null;
      const s = k.seite;
      if (s.rueckmeldung) beendeLauf(s.rueckmeldung);
      const schaltung = k.modell.schaltung();
      const rm = { bericht: null, an: null, schluessel: Pruefung.schluessel(schaltung), veraltet: false, rechnet: true, abgebrochen: false, fortschritt: false, fbAktiv: null, lauf: null };
      s.rueckmeldung = rm;
      rm.lauf = Pruefung.starte(Pruefung.bewertung(k.aufgabe, schaltung), {
        jetzt: jetzt,
        plane: (fn) => plane(fn, 0),
        beiFertig: (bericht) => fertigMit(s, rm, bericht),
      });
      if (rm.lauf.fertig) {
        rm.bericht = rm.lauf.bericht;
        rm.rechnet = false;
      } else {
        plane(() => fortschritt(s, rm), FORTSCHRITT_NACH_MS);
      }
      zu = false;
      k.status.meldung = '';
      k.zeichne();
      zeichneRueckmeldung();
      return rm.bericht;
    }

    function bricheAb() {
      const rm = k.seite.rueckmeldung;
      if (!rm || !rm.rechnet) return;
      beendeLauf(rm);
      rm.abgebrochen = true;
      zeichneRueckmeldung();
    }

    // ---------------- Formverstöße der Musterlösung ----------------
    function berechneLive() {
      liveAbbruch = null;
      const s = k.seite;
      if (!liveSeite(s)) return;
      let ergebnis;
      try {
        ergebnis = global.PlanPruef.formregeln({ beschriftung: k.entwurf.beschriftung, betriebsmittel: k.entwurf.betriebsmittel }, k.modell.schaltung());
      } catch (fehler) {
        ergebnis = { fehler: fehler.message };
      }
      s.formen = ergebnis.regeln === undefined ? { gueltig: false, fehler: [ergebnis.fehler], regeln: {} } : ergebnis;
      s.formAn = Modell.formAnzeige(s.formen);
      zeichneRueckmeldung();
    }

    function planeLive() {
      if (liveAbbruch) liveAbbruch();
      liveAbbruch = plane(berechneLive, LIVE_MS);
    }

    // ---------------- Zeichnen ----------------
    function fortschrittKnoten(rm) {
      if (!rm.fortschritt) return h('div', { class: 'sp-fb-veraltet', text: 'Wird bewertet …' });
      return h('div', { class: 'sp-fb-fortschritt' },
        h('span', { text: 'Wird geprüft … ' + Math.floor(rm.lauf.vergangen() / 1000) + ' s' }),
        h('progress', { class: 'sp-fb-balken' }),
        h('button', { type: 'button', class: 'sp-fb-abbruch', 'data-abbruch': '1', title: 'Beendet die Prüfung, ohne ein Ergebnis zu zeigen', text: 'Prüfung abbrechen' }));
    }

    function zeichneRueckmeldung() {
      const s = k.seite;
      const live = liveSeite(s);
      const rm = live ? null : s.rueckmeldung;
      rahmen.hidden = live ? !s.formAn : !rm;
      if (rahmen.hidden) return;
      rahmen.classList.toggle('sp-zu', zu);
      fbZu.textContent = zu ? '◂' : '▸';
      fbZu.title = zu ? 'Rückmeldung ausklappen' : 'Rückmeldung einklappen';
      fbZu.setAttribute('aria-label', fbZu.title);
      titel.textContent = live ? 'Formverstöße' : 'Rückmeldung';
      const teile = [];
      let an = null;
      let alt = false;
      if (live) {
        an = s.formAn;
        teile.push(h('p', { class: 'sp-fb-notiz', text: 'Die Musterlösung darf gegen keine dieser Regeln verstoßen. Die Liste folgt deinen Änderungen.' }));
      } else {
        if (rm.abgebrochen) teile.push(h('div', { class: 'sp-fb-veraltet', text: 'Die Prüfung wurde abgebrochen. Mit „Lösung prüfen“ startest du sie neu.' }));
        else if (rm.rechnet) teile.push(fortschrittKnoten(rm));
        else if (rm.veraltet) teile.push(h('div', { class: 'sp-fb-veraltet', text: 'Lösung geändert – neu prüfen' }));
        alt = rm.veraltet;
        if (rm.bericht) an = rm.an || (rm.an = Modell.anzeige(rm.bericht));
      }
      if (an) ansichtKnoten(an, alt).forEach((n) => teile.push(n));
      inhalt.replaceChildren(...teile);
      markiereAktiven((live ? s : rm).fbAktiv);
    }

    function markiereAktiven(nr) {
      inhalt.querySelectorAll('.sp-fb-verstoss').forEach((knopf) => knopf.classList.toggle('sp-fb-aktiv', knopf.getAttribute('data-nr') === nr));
    }

    // ---------------- Bedienung ----------------
    /** Rückt die Bauteile in die Mitte der Fläche, wenn sie nicht ganz zu sehen sind. */
    function zeigeImBild(ids) {
      let x1 = Infinity;
      let y1 = Infinity;
      let x2 = -Infinity;
      let y2 = -Infinity;
      ids.forEach((id) => {
        const kb = Symbole.begrenzung(k.bauteilMitId(id));
        x1 = Math.min(x1, kb.x1);
        y1 = Math.min(y1, kb.y1);
        x2 = Math.max(x2, kb.x2);
        y2 = Math.max(y2, kb.y2);
      });
      const f = k.flaeche;
      const z = k.ansicht.zoom;
      const links = (k.masse.LINKS + x1) * z;
      const rechts = (k.masse.LINKS + x2) * z;
      const oben = (k.masse.STREIFEN + y1) * z;
      const unten = (k.masse.STREIFEN + y2) * z;
      if (links < f.scrollLeft + RAND_PX || rechts > f.scrollLeft + f.clientWidth - RAND_PX) f.scrollLeft = Math.max(0, (links + rechts) / 2 - f.clientWidth / 2);
      if (oben < f.scrollTop + RAND_PX || unten > f.scrollTop + f.clientHeight - RAND_PX) f.scrollTop = Math.max(0, (oben + unten) / 2 - f.clientHeight / 2);
    }

    function waehleVerstoss(knopf) {
      if (k.sim) { k.zeigeMeldung('Beende die Simulation, um die Bauteile im Plan zu zeigen.', false); return; }
      const ids = knopf.getAttribute('data-bauteile').split(' ').filter(k.bauteilMitId);
      if (!ids.length) { k.zeigeMeldung('Diese Bauteile gibt es im Plan nicht mehr.', true); return; }
      const s = k.seite;
      (liveSeite(s) ? s : s.rueckmeldung).fbAktiv = knopf.getAttribute('data-nr');
      k.waehle(ids);
      k.zeichne();
      zeigeImBild(ids);
      markiereAktiven(knopf.getAttribute('data-nr'));
    }

    /** Klick auf den Grund einer nicht angerechneten Zeile: zur genannten Anforderung blättern und sie kurz hervorheben. */
    function zeigeZeile(nr) {
      const eintrag = inhalt.querySelector('li[data-k="' + nr + '"]');
      if (!eintrag) return;
      eintrag.scrollIntoView({ block: 'nearest' });
      eintrag.classList.add('sp-fb-blitz');
      plane(() => eintrag.classList.remove('sp-fb-blitz'), 1600);
    }

    inhalt.addEventListener('click', (e) => {
      const ziel = (name) => (e.target.closest ? e.target.closest('[' + name + ']') : null);
      if (ziel('data-abbruch')) { bricheAb(); return; }
      const grund = ziel('data-grund');
      if (grund) { zeigeZeile(Number(grund.getAttribute('data-grund'))); return; }
      const verstoss = ziel('data-bauteile');
      if (verstoss) waehleVerstoss(verstoss);
    });
    fbZu.addEventListener('click', () => { zu = !zu; zeichneRueckmeldung(); });

    // ---------------- Vom Editor aufgerufen ----------------
    function nachAenderung() {
      const s = k.seite;
      if (liveSeite(s)) { planeLive(); return; }
      const rm = s.rueckmeldung;
      if (!rm) return;
      rm.veraltet = Pruefung.schluessel(k.modell.schaltung()) !== rm.schluessel;
      if (rm.veraltet && rm.rechnet) beendeLauf(rm);
      zeichneRueckmeldung();
    }

    function nachSeitenwechsel() {
      if (liveSeite(k.seite)) berechneLive();
      else zeichneRueckmeldung();
    }

    return { rahmen: rahmen, kannPruefen: kannPruefen, pruefe: pruefe, nachAenderung: nachAenderung, nachSeitenwechsel: nachSeitenwechsel, zeige: zeichneRueckmeldung };
  }

  global.PlanRueckmeldungAnsicht = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
