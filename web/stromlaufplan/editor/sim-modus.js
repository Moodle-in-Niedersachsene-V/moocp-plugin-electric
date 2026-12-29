/*
 * Der Simulationsmodus des Stromlaufplan-Editors (global PlanSimModus): Beginn und Ende, Bedienung mit Zeiger und Tastatur,
 * Hilfen für das Zeichnen des Anlagenzustands und das Band über der Fläche. Die Uhr und der Zustand gehören der SimSteuerung
 * (editor/sim-steuerung.js), was die Anzeige sagt und in welcher Reihenfolge sie die Bauteile zeigt, steht in
 * editor/sim-anzeige.js; hier ist nur die Oberfläche. Wird von editor/editor.js geladen und mit dem Kontext des Editors
 * gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanSimModus.band(zuruecksetzen)  das Band { element, kurz, info, uhr } mit Legende, Platz für die Uhr und dem Knopf
 *                               „Zurücksetzen“
 *   PlanSimModus.baue(k, band)        hängt die Hörer an und gibt zurück:
 *     starte()                   übersetzt den Plan der angezeigten Seite und beginnt die Simulation; gibt zurück, ob sie läuft
 *                                (sonst steht der Grund in der Statuszeile)
 *     stoppe()                   hält die Uhr an und verwirft die Simulation, ohne neu zu zeichnen
 *     beende()                   zurück zur Bearbeitung: Plan, Auswahl, Zoom und Ausschnitt sind, wie sie waren
 *     beginneZeichnen()          null im Bearbeitungsmodus; sonst die Hilfen für ein Zeichnen des Anlagenzustands
 *                                { leitung(id), zustand(b), markiere(g, b), betaetigt(b), texte(), fokusWieder() }
 *     hervorgehoben()            die Symbole der Betriebsmittel unter dem Zeiger und mit dem Tastaturfokus
 *     warnung()                  was die Statuszeile ohne Meldung über den Stand der Anlage sagt (fehlende Versorgung), sonst ''
 *     aktualisiereBand()         Kurzschluss, Wettlauf, Auslösungen, Diagnosen und Hinweise der Anlage im Band
 *     hover(e), zeigerRunter(e), lasse(schluessel), pruefeHalten(e)   Zeigereingaben (siehe zeiger.js)
 *     taste(e)                   Leertaste und Enter bedienen das fokussierte Betriebsmittel, die Pfeiltasten wechseln es
 *
 * Die laufende Simulation steht in `k.sim`: { steuerung, anlage, eintrag, bedienbar, reihenfolge, halten, zaehler, fokus, hover,
 * ueber, scroll (Ausschnitt beim Beginn), hinweis, letzte, countdown, kurzschlussFrueher, kurzNetze, uhr } oder null im
 * Bearbeitungsmodus.
 *
 * `uhr` (EditorTeile.Uhr, sonst null) gibt es, wenn die Aufgabe Zeitbausteine anbietet (`zeitbausteine: true`) und der Plan
 * eine LOGO! hat (ADR 0030); in einem reinen Relaisplan wirkt das Datum auf nichts. Sie zeigt die Kalenderzeit der
 * SimSteuerung; die Programmansicht hat keine eigene.
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const PlanSim = global.PlanSim;
  const Anzeige = global.PlanSimAnzeige;
  const Symbole = global.PlanSymbole;
  const Beschriftung = global.PlanBeschriftung;
  const EditorTeile = global.EditorTeile;
  if (!PlanSim || !Anzeige || !global.SimSteuerung || !Symbole || !Beschriftung || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanSimModus: PlanSim, PlanSimAnzeige, SimSteuerung, PlanSymbole, PlanBeschriftung und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h, s, fange } = EditorTeile.dom;
  const SCHRITTE = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 };

  /** Das Band der Simulation: Legende der Leitungsfarben, Zurücksetzen, darunter der Kurzschluss und die Hinweise. */
  function band(zuruecksetzen) {
    const eintrag = (klasse, text, titel) => h('span', { class: 'sp-legende-eintrag', title: titel }, h('span', { class: 'sp-legende-farbe ' + klasse }), text);
    const kurz = h('div', { class: 'sp-sim-kurz' });
    const info = h('div', { class: 'sp-sim-info' });
    const uhr = h('span', { class: 'sp-sim-uhr' });
    const element = h('div', { class: 'sp-simband', hidden: true },
      h('div', { class: 'sp-sim-zeile' },
        h('strong', { text: 'Simulation' }),
        h('span', { class: 'sp-legende', role: 'group', 'aria-label': 'Farben der Leitungen' },
          eintrag('sp-pot-phase', 'Außenleiter', 'Die Leitung führt einen Außenleiter (L1, L2 oder L3)'),
          eintrag('sp-pot-n', 'N', 'Die Leitung führt den Neutralleiter N'),
          eintrag('sp-pot-pe', 'PE', 'Die Leitung führt den Schutzleiter PE'),
          eintrag('sp-pot-aus', 'ohne Spannung', 'Die Leitung ist mit keiner Schiene verbunden'),
          eintrag('sp-pot-kurz', 'Kurzschluss', 'Zwei verschiedene Leiter sind verbunden')),
        h('span', { class: 'le-abstand' }), uhr, zuruecksetzen),
      kurz, info);
    return { element, kurz, info, uhr };
  }

  const meldeFehlerFuer = (k) => (f) => { if (f) k.zeigeMeldung(f.fehler, true); };

  /** Das Zeichnen des Anlagenzustands: Farben, Rahmen für die Bedienung, Restzeiten und der Fokus. */
  function zeichnungFuer(k) {
    function potentialDerLeitung(id, a) {
      const netz = k.sim.anlage.netze.leitung[id];
      return Anzeige.potentialArt(netz === undefined ? [] : a.netze[netz], netz === undefined ? null : k.sim.kurzNetze.get(netz) || null);
    }

    /** Rahmt das gezeichnete Bauteil für die Bedienung: Farbe der Schiene, Hinweis beim Zeigen, Platz in der Tab-Reihenfolge. */
    function markiere(g, b, a) {
      if (b.typ === 'schiene' && !g.classList.contains('sp-kurzschluss')) {
        const art = Anzeige.potentialArt(typeof b.leiter === 'string' ? [b.leiter] : []);
        if (art.klasse) g.classList.add(art.klasse);
      }
      const stoerung = Anzeige.diagnoseZu(b.id, a);
      if (stoerung) g.appendChild(s('title', { text: PlanSim.diagnoseSatz(stoerung) }));
      const info = k.sim.bedienbar.get(b.id);
      if (!info) return;
      g.classList.add('sp-bedienbar');
      g.appendChild(s('title', { text: Anzeige.bedienText(info, a) }));
      if (b.id === info.haupt) {
        const aktuell = k.sim.fokus !== null ? k.sim.fokus : k.sim.reihenfolge[0].haupt;
        g.setAttribute('tabindex', b.id === aktuell ? '0' : '-1');
      }
    }

    /** Die Restzeiten an den laufenden Zeitrelais als Textknoten; merkt sie für den Takt. */
    function countdownKnoten(a) {
      const sim = k.sim;
      sim.countdown = [];
      const knoten = [];
      a.ereignisse.forEach((ev) => {
        if (typeof a.restzeiten[ev.k] !== 'number') return;
        const index = sim.anlage.an[ev.k];
        const bm = sim.anlage.betriebsmittel[index];
        const haupt = k.bauteilMitId(bm.haupt[0]);
        if (!haupt) return;
        const kb = Symbole.begrenzung(haupt);
        const n = s('text', { class: 'sp-countdown', x: (kb.x1 + kb.x2) / 2, y: kb.y2 + 17, 'text-anchor': 'middle', text: Anzeige.restText(a.restzeiten[ev.k]) });
        sim.countdown.push({ k: ev.k, knoten: n });
        knoten.push(n);
      });
      return knoten;
    }

    /** „✕ ausgelöst“ neben jedem Symbol eines ausgelösten Schutzorgans; die Farbe des Symbols sagt nur, was Spannung führt. */
    function ausgeloestKnoten(a) {
      const knoten = [];
      k.sim.anlage.bauteile.forEach((eintrag) => {
        if (eintrag.bm < 0 || !a.betriebsmittel[eintrag.bm].ausgeloest || Bib.eintrag(eintrag.typ).rolle !== 'schutz') return;
        const b = k.bauteilMitId(eintrag.id);
        const kennzeichen = k.markenListe.find((m) => m.id === eintrag.id && m.name === 'bmk') || null;
        const platz = Anzeige.ausgeloestPlatz(b.dreh, Symbole.begrenzung(b), kennzeichen);
        knoten.push(s('text', { class: 'sp-ausgeloestmarke', x: platz.x, y: platz.y, 'text-anchor': platz.anker, text: '✕ ausgelöst' }));
      });
      return knoten;
    }

    /** Nach dem Zeichnen: Der Fokus gehört wieder dem Bauteil, das ihn vor dem Zeichnen hatte (die Knoten sind neu). */
    function stelleFokusWieder() {
      if (k.sim.fokus === null) return;
      const n = k.bauteilEbene.querySelector('[data-id="' + k.sim.fokus + '"]');
      if (n && document.activeElement !== n) n.focus({ preventScroll: true });
    }

    function beginneZeichnen() {
      const sim = k.sim;
      if (!sim) return null;
      const a = sim.steuerung.anzeige();
      sim.letzte = a;
      sim.kurzNetze = Anzeige.kurzNetze(a);
      const betaetigt = new Set(Anzeige.betaetigteSymbole(sim.bedienbar, a));
      return {
        leitung: (id) => potentialDerLeitung(id, a),
        zustand: (b) => Anzeige.zustandFuer(b, a, sim.eintrag.get(b.id), sim.kurzNetze),
        markiere: (g, b) => markiere(g, b, a),
        betaetigt: (b) => betaetigt.has(b.id),
        texte: () => countdownKnoten(a).concat(ausgeloestKnoten(a)),
        fokusWieder: stelleFokusWieder,
      };
    }

    /** Ein Takt der Uhr ohne Schritt: nur die Zahlen an den Zeitrelais ändern sich. */
    function aktualisiereCountdown() {
      const z = k.sim.steuerung.restzeiten();
      k.sim.countdown.forEach((c) => {
        if (z.rest[c.k] !== undefined) c.knoten.textContent = Anzeige.restText(z.rest[c.k]);
      });
    }

    return { beginneZeichnen, aktualisiereCountdown };
  }

  /** Der Inhalt des Bandes über der Fläche: Kurzschluss, Auslösungen, Diagnosen, Hinweise. */
  function bandFuer(k, bandTeile) {
    function aktualisiereBand() {
      const sim = k.sim;
      const inhalt = Anzeige.bandInhalt(sim.letzte, sim.steuerung, sim.kurzschlussFrueher, sim.anlage.hinweise);
      sim.kurzschlussFrueher = inhalt.frueher;
      bandTeile.kurz.textContent = inhalt.kurz;
      bandTeile.kurz.classList.toggle('sp-leer', inhalt.kurz === '');
      const zeilen = inhalt.infos.map((t) => h('div', { text: t }));
      if (inhalt.mehr > 0) zeilen.push(h('div', { text: '… und ' + inhalt.mehr + ' weitere Hinweise.' }));
      bandTeile.info.replaceChildren(...zeilen);
    }

    return { aktualisiereBand };
  }

  /** Beginn und Ende der Simulation. */
  function ablaufFuer(k, zeichnung, bandTeile) {
    const { svg } = k;
    const { aktualisiereCountdown } = zeichnung;
    const meldeFehler = meldeFehlerFuer(k);

    /** Ein Takt ('takt') ändert nur Zahlen: den Plan neu zu zeichnen wäre zu teuer. */
    function beiAenderung(art) {
      if (!k.sim) return;
      if (art === 'schritt') k.zeichne();
      else {
        aktualisiereCountdown();
        k.programmAnzeige.takt();
      }
      if (k.sim.uhr) k.sim.uhr.zeichne();
    }

    /** Hängt die Uhr ins Band, wenn die Aufgabe Zeitbausteine anbietet und eine LOGO! im Plan ist. */
    function baueUhr() {
      const sim = k.sim;
      if (!k.aufgabe || k.aufgabe.zeitbausteine !== true || !sim.anlage.inneres.length) return;
      sim.uhr = new EditorTeile.Uhr({
        dialog: k.dialoge,
        kennung: k.kennung,
        lies: () => sim.steuerung.kalender(),
        // Das Fenster kann länger offen sein als die Simulation.
        stelle: (kalenderMs) => { if (k.sim === sim) meldeFehler(sim.steuerung.stelleUhr(kalenderMs)); },
      });
      bandTeile.uhr.replaceChildren(sim.uhr.element);
    }

    function starte() {
      if (k.sim) return true;
      const anlage = PlanSim.uebersetze(k.aufgabe, k.modell.schaltung());
      if (anlage.fehler.length) {
        k.zeigeMeldung(Anzeige.startFehler(anlage.fehler), true);
        return false;
      }
      const steuerung = new global.SimSteuerung(anlage, { beiAenderung: beiAenderung });
      k.aktion = null;
      k.platzEintrag = null;
      k.palette.verwirfZug();
      k.hover = null;
      k.schliesseMenue();
      k.dialoge.schliesse();
      k.eigenschaften.schliesse(false);
      k.strompfade.schliesse(false);
      k.status.meldung = '';
      svg.style.cursor = '';
      k.pinMarke.setAttribute('display', 'none');
      const eintrag = new Map(anlage.bauteile.map((b) => [b.id, b]));
      const bedienbar = Anzeige.bedienbar(anlage, eintrag);
      k.sim = {
        steuerung: steuerung, anlage: anlage, eintrag: eintrag, bedienbar: bedienbar,
        reihenfolge: Anzeige.reihenfolge(bedienbar, (id) => k.bauteilMitId(id) || { x: 0, y: 0 }),
        scroll: { x: k.flaeche.scrollLeft, y: k.flaeche.scrollTop },
        halten: new Map(), zaehler: {}, fokus: null, hover: null, ueber: null, hinweis: '', letzte: null, countdown: [], kurzschlussFrueher: null, kurzNetze: new Map(), uhr: null,
      };
      baueUhr();
      k.programmAnzeige.beginne();
      k.zeichne();
      return true;
    }

    function stoppe() {
      if (!k.sim) return;
      const alt = k.sim;
      k.sim = null;
      alt.steuerung.stoppe();
      alt.halten.clear();
      if (alt.uhr) {
        // Auch das Fenster „Uhr stellen“ gehört zur Simulation.
        k.dialoge.schliesse();
        bandTeile.uhr.replaceChildren();
      }
      svg.style.cursor = '';
      if (k.wurzel.contains(document.activeElement) && document.activeElement !== k.wurzel) k.wurzel.focus({ preventScroll: true });
    }

    function beende() {
      if (!k.sim) return;
      const { scroll } = k.sim;
      stoppe();
      k.status.meldung = '';
      k.zeichne();
      // Ohne die Leiste war die Fläche breiter; die Bildlaufleiste kann dabei auf 0 gerutscht sein.
      k.flaeche.scrollLeft = scroll.x;
      k.flaeche.scrollTop = scroll.y;
    }

    return { starte, stoppe, beende };
  }

  /**
   * Die Warnung für die Statuszeile zum Stand der laufenden Anlage, sonst ''; eine Meldung und der Hinweis unter dem Zeiger
   * gehen vor. Sie folgt jedem Zeichnen und verschwindet so mit ihrem Grund, wie auch immer er wegfällt. Ohne Versorgung
   * läuft nichts, und am Gerät ist das bei kleinem Zoom kaum zu lesen.
   */
  function warnungFuer(k) {
    if (!k.sim || k.status.meldung || k.sim.hinweis) return '';
    const innen = Object.values((k.sim.letzte && k.sim.letzte.innenleben) || {});
    return innen.some((i) => !i.versorgt) ? Anzeige.OHNE_VERSORGUNG : '';
  }

  /** Die Bedienung der laufenden Simulation mit Zeiger und Tastatur. */
  function bedienungFuer(k) {
    const { svg } = k;
    const meldeFehler = meldeFehlerFuer(k);

    const bauteilBei = (e) => k.zeiger.bauteilVonTreffer(k.zeiger.trefferBei(k.punkt(e)));

    /** Das Betriebsmittel unter dem Zeiger, das sich bedienen lässt, sonst null. */
    function infoBei(e) {
      const id = bauteilBei(e);
      return id ? k.sim.bedienbar.get(id) || null : null;
    }

    function hover(e) {
      const sim = k.sim;
      const ueber = e && e.pointerType !== 'touch' ? bauteilBei(e) : null;
      const info = ueber ? sim.bedienbar.get(ueber) || null : null;
      svg.style.cursor = info ? 'pointer' : '';
      const zeigtProgramm = !info && !!ueber && k.programm.hat(ueber);
      const hinweis = info ? Anzeige.bedienText(info, sim.letzte) : zeigtProgramm ? k.bauteilName(k.bauteilMitId(ueber)) + ': Doppelklick zeigt oder schließt das Programm.' : '';
      if (hinweis === sim.hinweis && info === sim.hover && ueber === sim.ueber) return;
      sim.hover = info;
      sim.ueber = ueber;
      sim.hinweis = hinweis;
      k.zeichneVorschau();
      k.aktualisiereAnzeige();
    }

    /**
     * Die Symbole der Betriebsmittel unter dem Zeiger und mit dem Fokus. Der Fokus zählt nur, wenn der Browser ihn sichtbar
     * macht (Tastatur): Nach einem Klick bliebe die Hervorhebung sonst stehen, obwohl der Zeiger längst woanders ist.
     */
    function hervorgehoben() {
      const n = document.activeElement;
      const fokus = n && k.bauteilEbene.contains(n) && n.matches(':focus-visible') ? n.getAttribute('data-id') : null;
      const ids = new Set();
      [k.sim.ueber, fokus].forEach((id) => {
        if (!id) return;
        // Ein bedienbares Betriebsmittel ohne Kennzeichen ist sein eigenes; die Zuordnung nach Kennzeichen kennt es nicht.
        const info = k.sim.bedienbar.get(id);
        (info ? info.ids : Beschriftung.betriebsmittelSymbole(k.modell.bauteile, id)).forEach((x) => ids.add(x));
      });
      return Array.from(ids);
    }

    /** Ein Taster ist betätigt, solange mindestens ein Zeiger oder eine Taste ihn hält (`schluessel` nennt den Halter). */
    function halte(schluessel, info) {
      const sim = k.sim;
      if (sim.halten.has(schluessel)) return;
      sim.halten.set(schluessel, info);
      sim.zaehler[info.platz] = (sim.zaehler[info.platz] || 0) + 1;
      if (sim.zaehler[info.platz] === 1) meldeFehler(sim.steuerung.setze('bet', info.platz, 1));
    }

    function lasse(schluessel) {
      const sim = k.sim;
      if (!sim || !sim.halten.has(schluessel)) return;
      const info = sim.halten.get(schluessel);
      sim.halten.delete(schluessel);
      sim.zaehler[info.platz] -= 1;
      if (sim.zaehler[info.platz] === 0) meldeFehler(sim.steuerung.setze('bet', info.platz, 0));
    }

    /** Ein Taster, der gehalten wird, springt zurück, sobald der Zeiger sein Betriebsmittel verlässt. */
    function pruefeHalten(e) {
      const schluessel = 'z' + e.pointerId;
      const unter = infoBei(e);
      if (!unter || unter.bm !== k.sim.halten.get(schluessel).bm) lasse(schluessel);
    }

    /** Schalter, Not-Halt, Grenztaster, Näherungsschalter und Schutzorgane kippen bei jedem Klick; ein Taster gibt false zurück (er wird gehalten). */
    function bedienung(info) {
      k.sim.fokus = info.haupt;
      if (info.liste === 'bet' && info.art === 'taster') return false;
      meldeFehler(k.sim.steuerung.kippe(info.liste, info.platz));
      return true;
    }

    function zeigerRunter(e) {
      if (k.status.meldung) { k.status.meldung = ''; k.aktualisiereAnzeige(); }
      const info = infoBei(e);
      if (!info) {
        k.sim.fokus = null;
        k.zeiger.beginneSchieben(e);
        return;
      }
      if (bedienung(info)) return;
      fange(svg, e);
      halte('z' + e.pointerId, info);
    }

    function taste(e) {
      const sim = k.sim;
      const id = e.target && e.target.getAttribute ? e.target.getAttribute('data-id') : null;
      const info = id ? sim.bedienbar.get(id) : null;
      if (!info) return;
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        if (e.repeat) return;
        if (!bedienung(info)) halte('t' + info.haupt, info);
        return;
      }
      if (!SCHRITTE[e.key]) return;
      e.preventDefault();
      const n = sim.reihenfolge.length;
      sim.fokus = sim.reihenfolge[(sim.reihenfolge.indexOf(info) + SCHRITTE[e.key] + n) % n].haupt;
      k.zeichne();
    }

    return { hover, hervorgehoben, zeigerRunter, lasse, pruefeHalten, taste };
  }

  function baue(k, bandTeile) {
    const { svg } = k;
    const meldeFehler = meldeFehlerFuer(k);
    const zeichnung = zeichnungFuer(k);
    const { aktualisiereBand } = bandFuer(k, bandTeile);
    const { starte, stoppe, beende } = ablaufFuer(k, zeichnung, bandTeile);
    const { hover, hervorgehoben, zeigerRunter, lasse, pruefeHalten, taste } = bedienungFuer(k);
    const { beginneZeichnen } = zeichnung;


    const lasseTasten = () => Array.from(k.sim.halten.keys()).filter((x) => x.charAt(0) === 't').forEach(lasse);
    k.wurzel.addEventListener('keyup', (e) => {
      if (k.sim && (e.key === 'Enter' || e.key === ' ')) lasseTasten();
    });
    k.wurzel.addEventListener('focusout', (e) => {
      // Ein Zeichnen ersetzt die Knoten und nimmt dem alten den Fokus ohne Ziel; wer wirklich woanders hin wechselt, gibt die Tasten frei.
      if (!k.sim || !e.relatedTarget || svg.contains(e.relatedTarget)) return;
      k.sim.fokus = null;
      lasseTasten();
    });

    const zeigeFokus = () => { if (k.sim) k.zeichneVorschau(); };
    svg.addEventListener('focusin', zeigeFokus);
    svg.addEventListener('focusout', zeigeFokus);

    // Verliert das Fenster den Fokus, während eine Taste gehalten wird, kommt kein keyup an; ohne das hielte der Taster weiter.
    const beiFensterBlur = () => { if (k.sim) lasseTasten(); };
    global.addEventListener('blur', beiFensterBlur);
    k.aufraeumer.push(() => global.removeEventListener('blur', beiFensterBlur));

    k.knoepfe.simulation.addEventListener('click', () => {
      if (k.sim) { beende(); return; }
      k.status.meldung = '';
      starte();
      k.aktualisiereAnzeige();
    });
    k.knoepfe.zuruecksetzen.addEventListener('click', () => {
      if (!k.sim) return;
      k.sim.halten.clear();
      k.sim.zaehler = {};
      meldeFehler(k.sim.steuerung.zuruecksetze());
    });

    k.aufraeumer.push(stoppe);
    const warnung = () => warnungFuer(k);
    return { starte, stoppe, beende, beginneZeichnen, aktualisiereBand, warnung, hover, hervorgehoben, zeigerRunter, lasse, pruefeHalten, taste };
  }

  global.PlanSimModus = { band, baue };
})(typeof window !== 'undefined' ? window : globalThis);
