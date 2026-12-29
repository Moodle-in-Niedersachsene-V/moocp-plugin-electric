/*
 * Das Programm eines Bauteils mit Innenleben (der LOGO!) während der Simulation des Plans (global PlanProgrammAnzeige): im
 * Editor der Logikaufgabe, nur zum Ansehen, mit den Signalen, die die Simulation des Plans gerade rechnet. Der Plan bleibt
 * daneben bedienbar. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort).
 *
 *   PlanProgrammAnzeige.baue(k)   gibt zurück:
 *     beginne()                   vor dem ersten Zeichnen einer Simulation: Das Programm des ersten Bauteils mit Innenleben
 *                                 soll sich von selbst zeigen, außer jemand hat es in dieser Sitzung geschlossen
 *     schalte(id)                 zeigt das Programm des Bauteils oder blendet es wieder aus; nur in der Simulation
 *     offen()                     die Kennung des Bauteils, dessen Programm zu sehen ist, sonst null
 *     zeige()                     gleicht die Anzeige mit der Simulation ab (nach jedem Zeichnen des Plans): Signale, Lage; ohne
 *                                 Simulation verschwindet sie, mit der nächsten kommt sie wieder
 *     takt()                      nur die Restzeiten der Zeitbausteine neu (ein Takt ohne Schritt)
 *
 * Die Anzeige rechnet nichts und hat weder Uhr noch Takt (ADR 0030): Signale und Restzeiten kommen von der Simulation
 * des Plans.
 *
 * Die Option `programmAnzeige` des Editors wählt den Ort: 'feld' (Vorgabe) ist das Andockfeld unter der Fläche, 'symbol' der
 * Platz der Anzeige im Symbol der LOGO!. Der Inhalt ist an beiden Orten derselbe.
 */
(function (global) {
  'use strict';

  const PlanSim = global.PlanSim;
  const Symbole = global.PlanSymbole;
  const SimAnzeige = global.PlanSimAnzeige;
  const EditorTeile = global.EditorTeile;
  if (!PlanSim || !Symbole || !SimAnzeige || !global.PlanProgramm || !EditorTeile || !EditorTeile.dom || !EditorTeile.leiste) {
    throw new Error('PlanProgrammAnzeige: PlanSim, PlanSymbole, PlanSimAnzeige, PlanProgramm und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h } = EditorTeile.dom;

  const ID = 'programm';
  const ZOOM_SCHRITT = 1.25;
  const PFEILE = { ArrowLeft: [-40, 0], ArrowRight: [40, 0], ArrowUp: [0, -40], ArrowDown: [0, 40] };
  const LEGENDE = 'Rot ist 1, blau ist 0. Nur Ansicht.';
  const OHNE_PROGRAMM = 'Das Programm ist leer.';

  /**
   * Die Anzeige des Programms von `b` in ihrem Halter. Sie passt es ein und bleibt eingepasst, wenn sich ihre Größe ändert, bis
   * jemand selbst zoomt; `passeEin` stellt das wieder her. `setze(werte, reste)` zeigt die Signale (null: das Programm läuft nicht)
   * und die Restzeiten { Baustein-Id: ms }.
   */
  function baueInhalt(k, b, beiEsc) {
    const programm = h('div', { class: 'sp-pa-programm' });
    const halter = h('div', { class: 'sp-pa' }, programm);
    let logik = null;
    let vonHand = false;
    let gezeigt = '';
    let signale = null;
    let beobachter = null;

    const flaeche = () => programm.querySelector('.le-flaeche');
    function passeEin() {
      vonHand = false;
      logik.einpassen();
    }
    function zoome(faktor) {
      vonHand = true;
      logik.zoom(logik.zoom() * faktor);
    }

    /** Erst wenn der Halter in der Seite steht: Der Editor misst ihn. */
    function starte() {
      logik = global.PlanProgramm.starteProgrammeditor(k, programm, b, b.inneres, { fremdeWerte: true });
      passeEin();
      beobachter = new ResizeObserver(() => { if (!vonHand) logik.einpassen(); });
      beobachter.observe(halter);
    }

    function setze(werte, reste) {
      signale = werte;
      const text = JSON.stringify([werte, reste]);
      if (text === gezeigt) return;
      gezeigt = text;
      halter.classList.toggle('sp-pa-aus', werte === null);
      logik.setzeWerte(werte, reste);
    }

    /** Ein Takt ohne Schritt: Die Signale bleiben. */
    function setzeReste(reste) {
      if (signale !== null) setze(signale, reste);
    }

    function beende() {
      beobachter.disconnect();
      logik.beende();
      halter.remove();
    }

    // Das Rad gilt der Anzeige, nicht dem Plan darunter.
    halter.addEventListener('wheel', (e) => {
      if (e.ctrlKey) vonHand = true;
      e.stopPropagation();
    }, { passive: true });

    /** Die Tasten gelten der Anzeige; mit Strg (Speichern, Öffnen) dem ganzen Editor, am Griff des Feldes diesem. */
    function beiTaste(e) {
      if (k.dialoge.offen || k.menues.offen || e.defaultPrevented || e.ctrlKey || e.metaKey) return;
      e.stopPropagation();
      const tasten = { '+': () => zoome(ZOOM_SCHRITT), '-': () => zoome(1 / ZOOM_SCHRITT), 0: passeEin, Escape: beiEsc };
      const weg = PFEILE[e.key];
      if (weg) flaeche().scrollBy(weg[0], weg[1]);
      else if (tasten[e.key]) tasten[e.key]();
      else return;
      e.preventDefault();
    }

    return { halter, starte, setze, setzeReste, beende, zoome, passeEin, beiTaste };
  }

  /** Der Ort im Andockfeld: Überschrift, Legende und die Knöpfe für den Zoom im Kopf des Feldes. */
  function ortFeld(k, inhalt, titel, schliesse, verdraenge) {
    const hinweis = h('span', { class: 'sp-pa-hinweis' });
    const alle = EditorTeile.leiste.ansichtKnoepfe(false);
    alle.kleiner.title = 'Verkleinern (Strg+Mausrad, −)';
    alle.groesser.title = 'Vergrößern (Strg+Mausrad, +)';
    alle.einpassen.title = 'Das ganze Programm sichtbar machen (0)';
    alle.kleiner.addEventListener('click', () => inhalt.zoome(1 / ZOOM_SCHRITT));
    alle.groesser.addEventListener('click', () => inhalt.zoome(ZOOM_SCHRITT));
    alle.einpassen.addEventListener('click', inhalt.passeEin);
    k.andockfeld.zeige({ id: ID, titel: titel, kopf: [hinweis, alle.kleiner, alle.groesser, alle.einpassen], inhalt: inhalt.halter, taste: inhalt.beiTaste, schliessen: schliesse, verdraengt: verdraenge });
    return {
      lege: () => {},
      sage: (text, wichtig) => {
        hinweis.textContent = text;
        hinweis.classList.toggle('sp-pa-wichtig', wichtig);
      },
      raeume: () => { if (k.andockfeld.offen() === ID) k.andockfeld.schliesse(); },
    };
  }

  /** Der Ort im Symbol: über der Fläche an der Stelle der Anzeige der LOGO!, mit dem Plan gezoomt und verschoben. */
  function ortSymbol(k, inhalt, titel, id) {
    const hinweis = h('div', { class: 'sp-pa-ueber' });
    const rahmen = h('div', { class: 'sp-pa-symbol', role: 'group', 'aria-label': titel }, inhalt.halter, hinweis);
    rahmen.addEventListener('keydown', inhalt.beiTaste);
    function lege() {
      const b = k.bauteilMitId(id);
      const f = Symbole.anzeigeFlaeche(b);
      const z = k.ansicht.zoom;
      rahmen.style.left = (k.masse.LINKS + b.x + f.x) * z + 'px';
      rahmen.style.top = (k.masse.OBEN + b.y + f.y) * z + 'px';
      rahmen.style.width = f.breite * z + 'px';
      rahmen.style.height = f.hoehe * z + 'px';
    }
    lege();
    k.flaeche.append(rahmen);
    return {
      lege,
      sage: (text, wichtig) => {
        hinweis.textContent = wichtig ? text : '';
        rahmen.title = text;
      },
      raeume: () => rahmen.remove(),
    };
  }

  function baue(k) {
    const imSymbol = k.optionen.programmAnzeige === 'symbol';
    // Das Bauteil, dessen Programm in der Simulation zu sehen sein soll; bleibt über das Ende einer Simulation hinaus.
    let gewuenscht = null;
    // Die aufgebaute Anzeige { id, inhalt, ort } oder null.
    let anzeige = null;
    // Jemand hat die Anzeige geschlossen: Sie drängt sich in dieser Sitzung nicht wieder auf.
    let zugemacht = false;

    function baueAb() {
      if (!anzeige) return;
      const alt = anzeige;
      anzeige = null;
      alt.inhalt.beende();
      alt.ort.raeume();
      k.wurzel.classList.remove('sp-mit-anzeige');
    }

    /** Die Anzeige weicht, etwa weil ein anderes Feld ihren Platz bekommt; beim nächsten Start darf sie wiederkommen. */
    function weiche() {
      gewuenscht = null;
      baueAb();
      k.aktualisiereAnzeige();
    }

    function schliesse(fokus) {
      zugemacht = true;
      weiche();
      if (fokus) k.wurzel.focus({ preventScroll: true });
    }

    function baueAuf(b) {
      const titel = global.PlanProgramm.titelFuer(b);
      const inhalt = baueInhalt(k, b, () => schliesse(true));
      const ort = imSymbol ? ortSymbol(k, inhalt, titel, b.id) : ortFeld(k, inhalt, titel, () => schliesse(true), weiche);
      inhalt.starte();
      anzeige = { id: b.id, inhalt, ort };
      k.wurzel.classList.add('sp-mit-anzeige');
    }

    /** Die Restzeiten der Zeitbausteine dieses Bauteils in ms, je Kennung des Bausteins. */
    function reste(id) {
      const innen = k.sim.steuerung.restzeiten().innen.filter((e) => e.id === id);
      return Object.fromEntries(innen.map((e) => [e.kennung, Math.round(e.rest * 1000)]));
    }

    function takt() {
      if (anzeige && k.sim) anzeige.inhalt.setzeReste(reste(anzeige.id));
    }

    function zeige() {
      if (!k.sim) { baueAb(); return; }
      if (gewuenscht === null) return;
      const b = k.bauteilMitId(gewuenscht);
      // Eine andere Seite hat ihre eigene LOGO!; ein Feld, das inzwischen offen ist, bleibt.
      if (!b || !k.programm.hat(b.id) || (!anzeige && !imSymbol && k.andockfeld.offen() !== null)) {
        gewuenscht = null;
        baueAb();
        return;
      }
      if (!anzeige) baueAuf(b);
      const werte = PlanSim.werteInneres(b, k.sim.letzte);
      anzeige.inhalt.setze(werte, werte === null ? {} : reste(b.id));
      const hinweis = !b.inneres || b.inneres.bloecke.length === 0 ? OHNE_PROGRAMM : werte === null ? SimAnzeige.OHNE_VERSORGUNG : '';
      anzeige.ort.sage(hinweis || LEGENDE, hinweis !== '');
      anzeige.ort.lege();
    }

    function schalte(id) {
      if (!k.sim) return;
      if (gewuenscht === id) { schliesse(false); return; }
      baueAb();
      if (!imSymbol) k.zuordnung.schliesse(false);
      zugemacht = false;
      gewuenscht = id;
      zeige();
      k.aktualisiereAnzeige();
    }

    function beginne() {
      // Die gemerkte Kennung kann von einer anderen Seite stammen.
      if (!zugemacht && (gewuenscht === null || !k.programm.hat(gewuenscht))) gewuenscht = k.programm.bauteile()[0] || null;
    }

    k.aufraeumer.push(baueAb);
    return { beginne, schalte, offen: () => (anzeige ? anzeige.id : null), zeige, takt };
  }

  global.PlanProgrammAnzeige = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
