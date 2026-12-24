/*
 * Das Feld „Eigenschaften“ des Stromlaufplan-Editors (global PlanEigenschaften): Kennzeichen, freier Text,
 * Anschlussbezeichnungen und die Zeit verzögerter Spulen eines Bauteils, je nach den Stufen der Beschriftung; bei einem
 * Bauteil mit Programm dazu dessen Umfang, „Programm bearbeiten …“ (ruft `k.oeffneProgramm(id)`) und „Zuordnungsliste …“, auch wenn das
 * Bauteil zur gesperrten Vorgabe gehört. Bei Freitext
 * steht für die Anschlüsse ein Bild des Symbols mit einem Feld je Anschluss da, das Kennzeichen schlägt die im Plan
 * vorhandenen vor. Kein Fenster,
 * das die Fläche sperrt: Es steht neben dem Bauteil. Die Regeln dahinter stehen in editor/beschriftung.js; hier ist nur die
 * Oberfläche. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanEigenschaften.baue(k)   gibt zurück:
 *     oeffne(id)                öffnet das Feld für das Bauteil `id`: Enter übernimmt, Esc schließt ohne Änderung, ein Klick
 *                               daneben übernimmt, wenn der Eintrag gilt; die Änderung ist ein Rückgängig-Schritt
 *     schliesse(speichern)      schließt das Feld; mit `speichern` wird übernommen, was gilt (ein ungültiger Eintrag verfällt
 *                               mit einer Meldung)
 *     offen()                   die Kennung des Bauteils, dessen Feld offen ist, sonst null
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const PlanSim = global.PlanSim;
  const Symbole = global.PlanSymbole;
  const Beschriftung = global.PlanBeschriftung;
  const EditorTeile = global.EditorTeile;
  if (!Bib || !PlanSim || !Symbole || !Beschriftung || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanEigenschaften: PlanBibliothek, PlanSim, PlanSymbole, PlanBeschriftung und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h, s } = EditorTeile.dom;

  // ---------------- Felder ----------------
  const feld = (name, ...kinder) => h('label', { class: 'sp-feld' }, h('span', { class: 'sp-feld-name', text: name }), ...kinder);

  /** Ein Auswahlfeld mit den Einträgen `liste` ({ wert, text }); steht `wert` nicht darin, gilt der erste Eintrag. */
  function auswahlFeld(liste, wert, name) {
    const sel = h('select', { class: 'le-feld sp-auswahl', 'aria-label': name }, ...liste.map((o) => h('option', { value: o.wert, text: o.text })));
    sel.value = wert;
    if (sel.selectedIndex < 0) sel.selectedIndex = 0;
    return sel;
  }

  /** Der Name eines Anschlusses für Menschen: seine Lage am Symbol, bei mehreren Polen mit der Nummer des Pols. */
  function anschlussName(b, key) {
    const k = Symbole.begrenzung(b);
    const a = Bib.anschlussLagen(b).find((x) => x.key === key);
    const waagerecht = b.dreh === 90 || b.dreh === 270;
    const wort = waagerecht ? (a.x < (k.x1 + k.x2) / 2 ? 'links' : 'rechts') : (a.y < (k.y1 + k.y2) / 2 ? 'oben' : 'unten');
    const pole = Beschriftung.polPaare(b.typ);
    const pol = pole.find((p) => p.o === key || p.u === key);
    return (pole.length > 1 && pol ? 'Pol ' + pol.pol + ', ' : '') + wort;
  }

  const bmkVon = (b) => (typeof b.bmk === 'string' ? b.bmk : '');

  // ---------------- Kennzeichen ----------------
  // Ein Kennzeichenfeld ist { name, elemente, lies(), formFehler(), fokus }: `lies` gibt das Kennzeichen zurück, das die Felder
  // gerade ergeben, `formFehler` einen Satz, wenn sie keines ergeben (zum Beispiel der Buchstabe ohne Zahl).

  /**
   * Ein Kontakt wählt das Betriebsmittel, zu dem er gehört; eine Hand- oder Sensorbetätigung darf sich das Kennzeichen einer
   * gleichartigen teilen (mehrere Kontakte eines Tasters).
   */
  function kennzeichenAuswahl(k, b, e, aktuellSchluessel) {
    const andere = k.modell.bauteile.filter((o) => o.id !== b.id);
    const liste = e.antrieb === null ? Beschriftung.gehoertZuKandidaten(andere) : Beschriftung.artGleich(andere, b.typ);
    const eintraege = liste.map((x) => ({ wert: x.bmk, text: x.bmk + ' (' + x.name + ')' }));
    if (e.antrieb === null) eintraege.unshift({ wert: '', text: '– keines –' });
    if (aktuellSchluessel !== '' && !eintraege.some((x) => x.wert === aktuellSchluessel)) {
      eintraege.unshift({ wert: aktuellSchluessel, text: aktuellSchluessel + ' (bisher)' });
    }
    const name = e.antrieb === null ? 'Gehört zu' : 'Kennzeichen';
    const sel = auswahlFeld(eintraege, aktuellSchluessel, name);
    return { name: name, elemente: [sel], lies: () => sel.value, formFehler: () => '', fokus: sel };
  }

  /** Kennbuchstabe aus einer Liste und Zählnummer als Zahl. */
  function kennzeichenListe(teile) {
    const buchstabe = auswahlFeld([{ wert: '', text: 'Buchstabe' }].concat(Beschriftung.KENNZEICHEN_BUCHSTABEN.map((x) => ({ wert: x, text: x }))), teile ? teile.buchstabe : '', 'Kennbuchstabe');
    const zahl = h('input', { type: 'text', class: 'le-feld sp-zahl', inputmode: 'numeric', maxlength: 3, 'aria-label': 'Zählnummer', placeholder: 'Nr.' });
    zahl.value = teile ? teile.nummer : '';
    const nummer = () => zahl.value.trim();
    return {
      name: 'Kennzeichen',
      elemente: [buchstabe, zahl],
      lies: () => (buchstabe.value !== '' && nummer() !== '' ? buchstabe.value + nummer() : ''),
      formFehler: () => Beschriftung.kennzeichenFormFehler(buchstabe.value, nummer()),
      fokus: buchstabe,
    };
  }

  function kennzeichenFreitext(k, b, aktuell) {
    const listeId = 'sp-bmk-liste-' + k.kennung;
    const vorschlaege = h('datalist', { id: listeId }, ...Beschriftung.kennzeichenImPlan(k.modell.bauteile, b.id).map((bmk) => h('option', { value: bmk })));
    const eingabe = h('input', { type: 'text', class: 'le-feld', maxlength: 20, list: listeId, autocomplete: 'off', 'aria-label': 'Kennzeichen', placeholder: 'zum Beispiel Q1' });
    eingabe.value = aktuell;
    return { name: 'Kennzeichen', elemente: [eingabe, vorschlaege], lies: () => eingabe.value.trim(), formFehler: () => '', fokus: eingabe };
  }

  function kennzeichenFelder(k, b, e) {
    const stufe = k.stufen().kennzeichen;
    const aktuell = bmkVon(b);
    const schluessel = Beschriftung.kennzeichenSchluessel(aktuell);
    const hand = e.antrieb !== null && Bib.HAND_UND_SENSOR.indexOf(e.antrieb) >= 0;
    if (stufe === 'automatisch' && (e.antrieb === null || hand)) return kennzeichenAuswahl(k, b, e, schluessel);
    if (stufe === 'automatisch') {
      const text = schluessel === '' ? '–' : schluessel + ' (vom Editor vergeben)';
      return { name: 'Kennzeichen', elemente: [h('span', { class: 'sp-festtext', text: text })], lies: () => aktuell, formFehler: () => '', fokus: null };
    }
    const teile = Beschriftung.zerlegeKennzeichen(aktuell);
    const alsListe = schluessel === '' || (teile && schluessel === teile.buchstabe + teile.nummer);
    return stufe === 'auswahlliste' && alsListe ? kennzeichenListe(teile) : kennzeichenFreitext(k, b, aktuell);
  }

  // ---------------- Anschlussbezeichnungen ----------------
  // Ein Anschlussfeld ist { zeilen, werte(bmk), vorschau(bmk), fokus }: `werte` gibt die Bezeichnungen zurück, die zu übernehmen sind
  // (null: nichts ändern), `vorschau` zeigt, was sich mit dem Kennzeichen `bmk` ergäbe.

  const vorschlagFuer = (k, b, bmk) => Beschriftung.anschlussVorschlag(k.modell.bauteile, Object.assign({}, b, { bmk: bmk }));

  /** Stufe „automatisch“: Der Editor vergibt die Bezeichnungen; das Feld zeigt sie nur. */
  function anschlussAutomatisch(k, b, e) {
    const bezeichnungen = b.anschluesse || {};
    const text = h('span', { class: 'sp-festtext' });
    const gesetzt = Object.keys(bezeichnungen).some((x) => bezeichnungen[x] !== '');
    const aktuellerBmk = bmkVon(b);
    const neuVergeben = (bmk) => bmk !== aktuellerBmk || !gesetzt;
    return {
      zeilen: [feld('Anschlüsse', text)],
      werte: (bmk) => (neuVergeben(bmk) ? vorschlagFuer(k, b, bmk) : null),
      vorschau: (bmk) => {
        const m = neuVergeben(bmk) ? vorschlagFuer(k, b, bmk) : bezeichnungen;
        const teile = e.anschluesse.filter((a) => m[a.key]).map((a) => anschlussName(b, a.key) + ' ' + m[a.key]);
        text.textContent = teile.length ? teile.join(', ') + ' (vom Editor vergeben)' : '–';
      },
      fokus: null,
    };
  }

  /** Das Symbol, groß und in der Drehung des Plans, ohne Zustand und Beschriftung. */
  function symbolBild(b, bild) {
    const kopie = Object.assign({}, b, { id: '', x: 0, y: 0 });
    return s('svg', { class: 'sp-anschlussbild-symbol', width: bild.breite, height: bild.hoehe, 'aria-hidden': 'true' },
      s('g', { transform: 'translate(' + bild.versatz[0] + ' ' + bild.versatz[1] + ') scale(' + bild.zoom + ')' }, Symbole.zeichne(kopie, {})));
  }

  /** Stufe „Freitext“: ein Feld je Anschluss dort, wo seine Bezeichnung im Plan steht; Tab folgt den Polen. */
  function anschlussFreitext(k, b, e) {
    const bezeichnungen = b.anschluesse || {};
    const bild = Beschriftung.anschlussBild(b, Symbole.begrenzung(b));
    const eingaben = e.anschluesse.map((a) => {
      const platz = bild.felder.find((f) => f.key === a.key);
      const eingabe = h('input', {
        type: 'text', class: 'sp-anschlussfeld', maxlength: 8, autocomplete: 'off', 'aria-label': 'Anschluss ' + anschlussName(b, a.key),
        title: 'Anschluss ' + anschlussName(b, a.key),
        style: 'left:' + platz.x + 'px;top:' + platz.y + 'px;width:' + platz.breite + 'px;height:' + platz.hoehe + 'px',
      });
      eingabe.value = typeof bezeichnungen[a.key] === 'string' ? bezeichnungen[a.key] : '';
      return eingabe;
    });
    // Im Erstellmodus folgen die Felder dem Vorschlag, wenn das Kennzeichen wechselt, bis die Lehrkraft selbst getippt hat.
    const aktuellerBmk = bmkVon(b);
    let selbstGetippt = false;
    eingaben.forEach((x) => x.addEventListener('input', () => { selbstGetippt = true; }));
    const flaeche = h('div', { class: 'sp-anschlussbild', style: 'width:' + bild.breite + 'px;height:' + bild.hoehe + 'px' }, symbolBild(b, bild), ...eingaben);
    return {
      zeilen: [h('div', { class: 'sp-anschlussgruppe', role: 'group', 'aria-label': 'Anschlüsse' }, h('span', { class: 'sp-feld-name', text: 'Anschlüsse' }), flaeche)],
      werte: () => {
        const aus = {};
        e.anschluesse.forEach((a, i) => { aus[a.key] = eingaben[i].value.trim(); });
        return aus;
      },
      vorschau: (bmk) => {
        if (!k.erstellen || selbstGetippt || bmk === aktuellerBmk) return;
        const v = vorschlagFuer(k, b, bmk);
        e.anschluesse.forEach((a, i) => { if (v[a.key]) eingaben[i].value = v[a.key]; });
      },
      fokus: eingaben[0],
    };
  }

  function anschlussFelder(k, b, e) {
    if (e.rolle === 'text' || e.anschluesse.length === 0 || e.anschlussregel === 'fest') return null;
    if (k.stufen().anschluesse === 'automatisch') return e.anschlussregel ? anschlussAutomatisch(k, b, e) : null;
    return anschlussFreitext(k, b, e);
  }

  // ---------------- Inhalt ----------------
  /** Das Feld für die Zeit einer verzögerten Spule (null bei allen anderen Bauteilen). */
  function zeitFeldFuer(b, e) {
    if (e.rolle !== 'spule' || e.verzoegerung === null) return null;
    const eingabe = h('input', { type: 'text', class: 'le-feld sp-zahl', inputmode: 'decimal', maxlength: 8, 'aria-label': 'Zeit in Sekunden', placeholder: 'Sekunden' });
    eingabe.value = b.zeit === undefined ? '' : String(b.zeit).replace('.', ',');
    return eingabe;
  }

  // ---------------- Programm ----------------
  /** Zeile mit dem Umfang des Programms und dem Knopf, der es öffnet: { element, knopf }. */
  function programmZeile(k, b, oeffnen) {
    const knopf = h('button', { type: 'button', class: 'le-knopf', text: 'Programm bearbeiten …' });
    const hindernis = k.programm.hindernis();
    knopf.disabled = hindernis !== '';
    knopf.title = hindernis || 'Das Programm der LOGO! ansehen und ändern';
    const umfang = PlanSim.umfangInneres(b);
    knopf.addEventListener('click', oeffnen);
    const element = h('div', { class: 'sp-feld sp-feld-programm' }, h('span', { class: 'sp-feld-name', text: 'Programm' }),
      h('span', { class: 'sp-feld-eingabe' }, h('span', { class: 'sp-festtext', text: umfang ? umfang.text : '–' }), knopf));
    return { element: element, knopf: knopf };
  }

  /** Zeile mit dem Knopf, der die Zuordnungsliste öffnet. */
  function listenZeile(oeffnen) {
    const knopf = h('button', { type: 'button', class: 'le-knopf', text: 'Zuordnungsliste …', title: 'Was an welchem Ein- und Ausgang angeschlossen ist' });
    knopf.addEventListener('click', oeffnen);
    return h('div', { class: 'sp-feld' }, h('span', { class: 'sp-feld-name', text: 'Anschlüsse' }), h('span', { class: 'sp-feld-eingabe' }, knopf));
  }

  /** Das Feld eines festen Bauteils mit Programm: Kennzeichen und Lage stehen fest, nur das Programm lässt sich öffnen. */
  function baueFestInhalt(k, b, oeffnen, oeffneListe) {
    const programm = programmZeile(k, b, oeffnen);
    const element = h('div', { class: 'sp-panel-inhalt' },
      h('div', { class: 'sp-feld-hinweis', text: 'Gehört zur gesperrten Vorgabe: Beschriftung und Lage sind fest, das Programm nicht.' }),
      programm.element, listenZeile(oeffneListe));
    return { element: element, fehlerText: () => '', fokus: () => programm.knopf.focus({ preventScroll: true }), anwenden: () => ({ ok: false, fehler: '' }) };
  }

  /** Der Inhalt des Feldes „Eigenschaften“ für das Bauteil `b`: { element, anwenden(), fehlerText(), fokus() }. */
  function baueInhalt(k, b, uebernehmenKnopf, oeffneProgramm, oeffneListe) {
    const e = Bib.eintrag(b.typ);
    const nurText = e.rolle === 'text';
    const kennzeichen = nurText ? null : kennzeichenFelder(k, b, e);
    const anschluesse = nurText ? null : anschlussFelder(k, b, e);
    const kennzeichenFehlerZeile = h('div', { class: 'sp-feld-fehler' });
    const textFeld = h('textarea', { class: 'le-feld sp-textfeld', rows: nurText ? 3 : 2, 'aria-label': nurText ? 'Text' : 'Freier Text' });
    textFeld.maxLength = Bib.TEXT_ZEICHEN;
    textFeld.value = typeof b.text === 'string' ? b.text : '';
    const zeitFeld = zeitFeldFuer(b, e);
    const zeitFehlerZeile = h('div', { class: 'sp-feld-fehler' });

    const liesBmk = () => (kennzeichen ? kennzeichen.lies() : '');
    const liesZeit = () => (zeitFeld ? Beschriftung.zeitLesen(zeitFeld.value) : { wert: undefined, fehler: '' });
    const kennzeichenFehler = () => (kennzeichen ? kennzeichen.formFehler() || k.modell.kennzeichenFehler(liesBmk(), b.typ, b.id) || '' : '');
    const fehlerText = () => kennzeichenFehler() || liesZeit().fehler;
    const aktualisiere = () => {
      kennzeichenFehlerZeile.textContent = kennzeichenFehler();
      zeitFehlerZeile.textContent = liesZeit().fehler;
      if (anschluesse) anschluesse.vorschau(liesBmk());
      uebernehmenKnopf.disabled = fehlerText() !== '';
    };

    const zeilen = [];
    if (kennzeichen) zeilen.push(feld(kennzeichen.name, h('span', { class: 'sp-feld-eingabe' }, ...kennzeichen.elemente)), kennzeichenFehlerZeile);
    zeilen.push(feld(nurText ? 'Text' : 'Freier Text', textFeld));
    if (anschluesse) zeilen.push(...anschluesse.zeilen);
    if (zeitFeld) zeilen.push(feld('Zeit (Sekunden)', zeitFeld), zeitFehlerZeile);
    if (e.rolle === 'inneres') zeilen.push(programmZeile(k, b, oeffneProgramm).element, listenZeile(oeffneListe));
    const element = h('div', { class: 'sp-panel-inhalt' }, ...zeilen);
    element.addEventListener('input', aktualisiere);
    element.addEventListener('change', aktualisiere);
    aktualisiere();

    const erstes = kennzeichen && kennzeichen.fokus ? kennzeichen.fokus : anschluesse && anschluesse.fokus && !kennzeichen ? anschluesse.fokus : textFeld;
    /** Schreibt die Felder ins Modell; gibt { ok, fehler } zurück. */
    function anwenden() {
      const fehler = fehlerText();
      if (fehler) return { ok: false, fehler: fehler };
      const felder = { text: textFeld.value.replace(/\s+$/, '') };
      const bmk = liesBmk();
      if (kennzeichen && kennzeichen.lies() !== bmkVon(b)) felder.bmk = bmk;
      const werte = anschluesse ? anschluesse.werte(bmk) : null;
      if (werte) felder.anschluesse = werte;
      const z = liesZeit();
      if (z.wert !== undefined) felder.zeit = z.wert;
      const r = k.modell.beschrifte(b.id, felder);
      return { ok: !!r.ok, fehler: r.fehler || '' };
    }
    return { element: element, fehlerText: fehlerText, fokus: () => erstes.focus({ preventScroll: true }), anwenden: anwenden };
  }

  // ---------------- Lage ----------------
  /** Das Rechteck um Symbol und Beschriftung in Planlagen: Das Feld soll auch das Kennzeichen nicht verdecken. */
  function rechteckMitBeschriftung(k, b) {
    const aus = Object.assign({}, Symbole.begrenzung(b));
    k.markenListe.filter((m) => m.id === b.id).forEach((m) => {
      aus.x1 = Math.min(aus.x1, m.x1);
      aus.y1 = Math.min(aus.y1, m.y1);
      aus.x2 = Math.max(aus.x2, m.x2);
      aus.y2 = Math.max(aus.y2, m.y2);
    });
    return aus;
  }

  /** Stellt das Feld rechts neben das Bauteil, sonst links, darunter oder darüber, wo Platz ist, und hält es im Editor. */
  function positioniereNeben(k, element, b) {
    const { LINKS, OBEN } = k.masse;
    const kb = rechteckMitBeschriftung(k, b);
    const r = k.svg.getBoundingClientRect();
    const hr = k.haupt.getBoundingClientRect();
    const z = k.ansicht.zoom;
    const rechts = r.left + (kb.x2 + LINKS) * z - hr.left + 16;
    const links = r.left + (kb.x1 + LINKS) * z - hr.left - 16;
    const oben = r.top + (kb.y1 + OBEN) * z - hr.top;
    const unten = r.top + (kb.y2 + OBEN) * z - hr.top;
    const breite = element.offsetWidth;
    const hoehe = element.offsetHeight;
    let x = rechts;
    let y = oben;
    if (rechts + breite > hr.width - 8) {
      x = links - breite;
      // Neben einem breiten Symbol (der LOGO!) ist oft auf keiner Seite Platz, darunter oder darüber aber schon.
      if (x < 8) y = unten + 16 + hoehe <= hr.height - 8 || oben - 16 - hoehe < 8 ? unten + 16 : oben - 16 - hoehe;
    }
    element.style.left = Math.max(8, Math.min(x, hr.width - breite - 8)) + 'px';
    element.style.top = Math.max(8, Math.min(y, hr.height - hoehe - 8)) + 'px';
  }

  /** Rückt das Feld nach oben, wenn es unten aus dem Editor ragt. */
  function halteImEditor(k, element) {
    const oben = element.offsetTop;
    const soll = Math.max(8, Math.min(oben, k.haupt.clientHeight - element.offsetHeight - 8));
    if (soll !== oben) element.style.top = soll + 'px';
  }

  // ---------------- Das Feld ----------------
  function baue(k) {
    // Das offene Feld { id, element, anwenden, bauteil, beobachter } oder null.
    let panel = null;

    function schliesse(speichern) {
      if (!panel) return;
      const p = panel;
      panel = null;
      if (p.beobachter) p.beobachter.disconnect();
      const ergebnis = speichern ? p.anwenden() : { ok: false, fehler: '' };
      const hatteFokus = p.element.contains(document.activeElement);
      p.element.remove();
      if (hatteFokus) k.wurzel.focus({ preventScroll: true });
      if (ergebnis.fehler) k.zeigeMeldung('Die Eigenschaften von ' + p.bauteil + ' wurden nicht übernommen: ' + ergebnis.fehler, true);
      else if (ergebnis.ok) k.geaendert();
    }

    function baueFeld(b, inhalt, uebernehmen) {
      const schliessen = h('button', { type: 'button', class: 'le-knopf', title: 'Schließen, ohne etwas zu ändern (Esc)', text: 'Schließen' });
      const zu = h('button', { type: 'button', class: 'le-dialog-zu', 'aria-label': 'Schließen', title: 'Schließen (Esc)', text: '×' });
      const element = h('div', { class: 'sp-panel', role: 'group', 'aria-label': 'Eigenschaften' },
        h('div', { class: 'sp-panel-kopf' }, h('strong', { text: 'Eigenschaften: ' + k.bauteilName(b) }), zu),
        inhalt.element,
        h('div', { class: 'le-form-knoepfe sp-panel-knoepfe' }, ...(uebernehmen ? [uebernehmen, schliessen] : [schliessen])));
      const versuche = () => { if (!inhalt.fehlerText()) schliesse(true); };
      element.addEventListener('keydown', (ev) => {
        ev.stopPropagation();
        if (ev.key === 'Escape') {
          ev.preventDefault();
          schliesse(false);
        } else if (ev.key === 'Enter' && ev.target.tagName !== 'BUTTON' && !(ev.shiftKey && ev.target.tagName === 'TEXTAREA')) {
          ev.preventDefault();
          versuche();
        }
      });
      zu.addEventListener('click', () => schliesse(false));
      schliessen.addEventListener('click', () => schliesse(false));
      if (uebernehmen) uebernehmen.addEventListener('click', versuche);
      return element;
    }

    function oeffne(id) {
      const b = k.bauteilMitId(id);
      const e = b ? Bib.eintrag(b.typ) : null;
      if (k.lesen || k.sim || !e || e.typ === 'schiene') return;
      const fest = k.modell.istFest(id);
      if (fest && e.rolle !== 'inneres') {
        k.waehle([id]);
        k.zeichne();
        k.zeigeMeldung(k.modell.festSatz([id], 'umbeschriften'), true);
        return;
      }
      schliesse(true);
      k.strompfade.schliesse(true);
      k.schliesseMenue();
      k.waehle([id]);
      k.status.meldung = '';
      k.zeichne();
      const uebernehmen = fest ? null : h('button', { type: 'button', class: 'le-knopf le-knopf-ok', title: 'Übernehmen und schließen (Enter)', text: 'Übernehmen' });
      // Erst übernehmen, was in den Feldern steht; ein ungültiger Eintrag hält das Feld offen.
      const programm = () => {
        if (inhalt.fehlerText()) return;
        schliesse(true);
        k.oeffneProgramm(id);
      };
      const liste = () => {
        if (inhalt.fehlerText()) return;
        schliesse(true);
        k.zuordnung.oeffne(id);
      };
      const inhalt = fest ? baueFestInhalt(k, b, programm, liste) : baueInhalt(k, b, uebernehmen, programm, liste);
      const element = baueFeld(b, inhalt, uebernehmen);
      k.haupt.append(element);
      positioniereNeben(k, element, b);
      // Ein Fehlersatz im Feld macht es höher; es bleibt trotzdem ganz im Editor, die Knöpfe unten bleiben sichtbar.
      const beobachter = global.ResizeObserver ? new global.ResizeObserver(() => halteImEditor(k, element)) : null;
      if (beobachter) beobachter.observe(element);
      panel = { id: id, element: element, anwenden: inhalt.anwenden, bauteil: k.bauteilName(b), beobachter: beobachter };
      inhalt.fokus();
      // Ein gesperrter Knopf nimmt den Fokus nicht; ohne ihn im Feld schlösse Esc es nicht.
      if (!element.contains(document.activeElement)) element.querySelector('.le-dialog-zu').focus({ preventScroll: true });
    }

    // Ein Druck außerhalb übernimmt, was gilt. Der Hörer lebt so lange wie der Editor und geht mit ihm.
    const ausserhalb = (ev) => { if (panel && !panel.element.contains(ev.target)) schliesse(true); };
    document.addEventListener('pointerdown', ausserhalb, true);
    k.aufraeumer.push(() => document.removeEventListener('pointerdown', ausserhalb, true));
    k.aufraeumer.push(() => schliesse(false));

    return { oeffne, schliesse, offen: () => (panel ? panel.id : null) };
  }

  global.PlanEigenschaften = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
