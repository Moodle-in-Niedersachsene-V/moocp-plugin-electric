/*
 * Die Programmansicht des Stromlaufplan-Editors (global PlanProgramm): Sie zeigt das Programm eines Bauteils mit Innenleben
 * (der LOGO!) im Editor der Logikaufgabe, an der Stelle des Plans und in dessen Größe. Darüber steht ein Band mit „Aus Datei
 * laden …“, „Fertig“ und „Abbrechen“. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort).
 * Den Editor der Logikaufgabe und PlanLogo sucht sie erst beim Öffnen: Eine Frage ohne LOGO! trägt beide nicht.
 *
 *   PlanProgramm.baue(k)      gibt zurück:
 *     bauteile()              die Kennungen der Bauteile der gezeigten Seite, die ein Programm haben
 *     hat(id)                 ob das Bauteil eines hat
 *     hindernis()             der Satz, warum sich jetzt kein Programm öffnen lässt; '' wenn es geht
 *     oeffne(id)              zeigt das Programm statt des Plans, im Lesemodus nur zum Ansehen
 *     offen()                 die Kennung des Bauteils, dessen Programm offen ist, sonst null
 *     schliesse(uebernehmen)  zeigt den Plan wieder; mit `uebernehmen` bleibt das Programm, sonst kommt das von vorher zurück
 *   PlanProgramm.Sitzung      was dabei mit dem Plan geschieht (ohne DOM, siehe unten)
 *   PlanProgramm.starteProgrammeditor(k, behaelter, bauteil, programm, zusatz)   der Editor der Logikaufgabe im Behälter;
 *                           `zusatz` sind seine weiteren Optionen (auch für programm-anzeige.js)
 *   PlanProgramm.titelFuer(bauteil)         „Programm von K1“
 *   PlanProgramm.aufgabeMitNamen(bauteil)   die Klemmen, benannt nach der Zuordnungsliste (ohne DOM, siehe unten)
 *   PlanProgramm.druck(vorgabe)   Zuordnungsliste und Programm für die Papierfassung (ohne Browser, siehe unten)
 *
 * Bietet die Aufgabe Zeitbausteine an (`zeitbausteine: true`), kennt der Editor sie auch. Seine eigene Simulation hat dann
 * ihre eigene Uhr und endet mit der Ansicht.
 *
 * Jede Änderung steht sofort im Plan (und damit in Stand, Antwort und Entwurf), damit nichts verloren geht, wenn die Seite
 * bei offenem Programm verlassen oder abgegeben wird. Zusammen sind sie ein Rückgängig-Schritt des Plans.
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const PlanSim = global.PlanSim;
  const Entwurf = global.PlanEntwurf;
  const EditorTeile = global.EditorTeile;
  if (!Bib || !PlanSim || !Entwurf || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanProgramm: PlanBibliothek, PlanSim, PlanEntwurf und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h } = EditorTeile.dom;

  /**
   * Das Bearbeiten eines Programms am PlanModell. `schreibe(programm)` trägt den Stand des Programmeditors ein; entspricht er
   * dem, mit dem der Editor begann (`anfang`), steht wieder das im Plan, was vorher da war: Der Editor ergänzt beim Laden
   * Lagen, und das ist keine Änderung. `beginneLeer` ersetzt ein unlesbares Programm durch ein leeres.
   */
  class Sitzung {
    constructor(modell, id) {
      this.modell = modell;
      this.id = id;
      this.vorher = modell.merke();
      this.leer = false;
      this.anfang = '';
      this.text = '';
    }

    beginneLeer() {
      this.leer = true;
      this._stelleAnfangHer();
    }

    beginne(programm) {
      this.anfang = JSON.stringify(programm);
      this.text = this.anfang;
    }

    schreibe(programm) {
      this.text = JSON.stringify(programm);
      if (this.text === this.anfang) this._stelleAnfangHer();
      else this.modell.setzeInneres(this.id, programm, this.vorher);
    }

    _stelleAnfangHer() {
      if (this.leer) this.modell.setzeInneres(this.id, null, this.vorher);
      else this.modell.stelleWieder(this.vorher);
    }

    /** Ob seit dem Öffnen im Programmeditor etwas geändert wurde. */
    veraendert() {
      return this.text !== this.anfang;
    }

    /** Macht aus allen Änderungen einen Rückgängig-Schritt; false, wenn der Plan ist wie vorher. */
    uebernimm() {
      return this.modell.verbuche(this.vorher);
    }

    /** Stellt den Plan von vorher wieder her; false, wenn er schon so ist. */
    verwirf() {
      if (this.modell.merke() === this.vorher) return false;
      this.modell.stelleWieder(this.vorher);
      return true;
    }
  }

  const SEITE = { eigen: 'Vorgabe', muster: 'Musterlösung', probe: 'Ausprobieren' };

  const bezugFuer = (b) => (typeof b.bmk === 'string' && b.bmk !== '' ? 'von ' + b.bmk : 'der ' + Bib.eintrag(b.typ).name);
  const titelFuer = (b) => 'Programm ' + bezugFuer(b);

  /**
   * Die Klemmen der LOGO! mit den Namen aus ihrer Zuordnungsliste: `name` sind die Kennzeichen der Zeilen einer Adresse, mit
   * „/“ verbunden, `text` der erste Kommentar. Ein Eingang mit genau einem Betriebsmittel bekommt dessen Schaltverhalten,
   * das der Programmeditor in seiner eigenen Simulation nachbildet; die Simulation des Plans liest es nicht.
   */
  function aufgabeMitNamen(b) {
    const aufgabe = global.PlanLogo.aufgabe();
    const zeilen = Array.isArray(b.zuordnung) ? b.zuordnung : [];
    const benenne = (eingang) => (klemme) => {
      const hier = zeilen.filter((z) => z && z.adresse === klemme.id);
      const mit = hier.filter((z) => Bib.kennzeichenSchluessel(z.bmk) !== '');
      const namen = Array.from(new Set(mit.map((z) => Bib.kennzeichenSchluessel(z.bmk))));
      if (namen.length) klemme.name = namen.join('/');
      const kommentar = hier.find((z) => typeof z.kommentar === 'string' && z.kommentar.trim() !== '');
      if (kommentar) klemme.text = kommentar.kommentar.trim();
      if (eingang && mit.length === 1) klemme.art = mit[0].verhalten === 'oeffner' ? 'taster_oeffner' : 'taster_schliesser';
    };
    aufgabe.eingaenge.forEach(benenne(true));
    aufgabe.ausgaenge.forEach(benenne(false));
    return aufgabe;
  }

  /**
   * Was die Papierfassung (plan_druck_fassung.dart) neben dem Plan zeigt: { bausteine, geraete: [{ bezug, zeilen, programm }] },
   * `bezug` ist „von K1“.
   * Die Zeichnungen (SVG als Text, ohne Namensraum) kommen vom Editor der Logikaufgabe; `programm` ist null, wenn die Vorgabe
   * keines hat. Steht in der Vorgabe keine LOGO!, setzen die Lernenden sie selbst und bekommen eine leere Liste.
   */
  function druck(vorgabe) {
    const logik = global[global.PlanLogo.EDITOR];
    const typ = global.PlanLogo.TYP;
    const da = ((vorgabe && vorgabe.bauteile) || []).filter((b) => b.typ === typ);
    return {
      bausteine: logik.druckBausteine(),
      geraete: (da.length ? da : [{ typ: typ }]).map((b) => ({
        bezug: bezugFuer(b),
        zeilen: global.PlanZuordnung.druckZeilen(b),
        // Zeitbausteine der Vorgabe erscheinen, wenn die Seite ihre Dateien trägt; ohne sie bleibt die Angabe ohne Wirkung.
        programm: logik.druckVorlage(Object.assign(aufgabeMitNamen(b), { ausgangsstellung: b.inneres, zeitbausteine: true })),
      })),
    };
  }

  /**
   * Die Aufgabe, mit der der Programmeditor startet: die benannten Klemmen, ohne Datei-Menü, Prüfung und Musterlösung, mit
   * der Freigabe der Zeitbausteine aus der Aufgabe des Plans.
   */
  function aufgabeFuer(k, b) {
    return Object.assign(aufgabeMitNamen(b), { titel: titelFuer(b), anzeige: {}, zeitbausteine: k.aufgabe.zeitbausteine === true });
  }

  /** Startet den Editor der Logikaufgabe im Behälter; nur hier entsteht er. Er passt den Zoom an, der Behälter muss sichtbar sein. */
  function starteProgrammeditor(k, behaelter, b, programm, zusatz) {
    return global[global.PlanLogo.EDITOR].starte(behaelter, aufgabeFuer(k, b), Object.assign({ fuellen: true, stand: programm, version: k.optionen.version }, zusatz));
  }

  /** Das Band über dem Programmeditor: { element, melde(text, fehler), laden, fertig, abbrechen }; Knöpfe, die es nicht gibt, sind null. */
  function baueBand(k, titel) {
    const knopf = (klasse, name, tipp) => h('button', { type: 'button', class: ('le-knopf ' + klasse).trim(), title: tipp, text: name });
    // Speichern und Öffnen gibt für Lernende die Aufgabe frei (anzeige.export); das gilt auch für ein Programm aus einer Datei.
    const mitDatei = !k.lesen && (k.erstellen || k.mitExport);
    const laden = mitDatei ? knopf('', 'Aus Datei laden …', 'Ein gespeichertes Programm aus einer Logikaufgabe laden (.json oder .html)') : null;
    const fertig = k.lesen ? knopf('le-knopf-ok', 'Zurück zum Plan', 'Die Programmansicht schließen (Esc)') : knopf('le-knopf-ok', 'Fertig', 'Das Programm in die LOGO! übernehmen und zurück zum Plan');
    const abbrechen = k.lesen ? null : knopf('', 'Abbrechen', 'Zurück zum Plan; die LOGO! behält das Programm von vorher (Esc)');
    const meldung = h('span', { class: 'sp-programm-meldung', role: 'status' });
    const element = h('div', { class: 'sp-programm-band', role: 'group', 'aria-label': titel }, h('strong', { text: titel }), meldung, laden, fertig, abbrechen);
    const melde = (text, fehler) => {
      meldung.textContent = text;
      meldung.classList.toggle('sp-fehler', !!fehler);
    };
    return { element, melde, laden, fertig, abbrechen };
  }

  function baue(k) {
    // Die offene Ansicht { id, sitzung, logik, element, dialoge, scroll } oder null.
    let ansicht = null;

    const hat = (id) => {
      const b = k.bauteilMitId(id);
      const e = b ? Bib.eintrag(b.typ) : null;
      return !!e && !!global.PlanLogo && e.inneres === global.PlanLogo.TYP;
    };
    const bauteile = () => k.modell.bauteile.map((b) => b.id).filter(hat);

    function hindernis() {
      if (k.sim) return 'Beende zuerst die Simulation, dann lässt sich das Programm öffnen.';
      return global.PlanLogo && global[global.PlanLogo.EDITOR] ? '' : 'Die Programmansicht ist auf dieser Seite nicht geladen.';
    }

    /** Setzt die Ansicht in die Hülle; ohne `fuellen` bekommt sie die Höhe, die der Plan gerade hat, damit die Seite nicht springt. */
    function zeigeStattPlan(element) {
      if (!k.optionen.fuellen) element.style.height = k.wurzel.offsetHeight + 'px';
      const scroll = { x: k.flaeche.scrollLeft, y: k.flaeche.scrollTop };
      k.wurzel.hidden = true;
      k.huelle.append(element);
      return scroll;
    }

    function zeigePlan(a) {
      a.logik.beende();
      a.element.remove();
      k.wurzel.hidden = false;
      k.waehle([a.id]);
      k.zeichne();
      k.flaeche.scrollLeft = a.scroll.x;
      k.flaeche.scrollTop = a.scroll.y;
      k.wurzel.focus({ preventScroll: true });
    }

    function schliesse(uebernehmen) {
      if (!ansicht) return;
      const a = ansicht;
      ansicht = null;
      const zurueckgesetzt = !k.lesen && !uebernehmen && a.sitzung.verwirf();
      const gebucht = !k.lesen && uebernehmen && a.sitzung.uebernimm();
      zeigePlan(a);
      if (zurueckgesetzt) k.geaendert();
      if (gebucht) k.zeigeMeldung('Das ' + a.titel + ' ist übernommen. Strg+Z nimmt es zurück.', false);
    }

    function brichAb() {
      const a = ansicht;
      if (k.lesen || !a.sitzung.veraendert()) { schliesse(false); return; }
      a.dialoge.frage('Änderungen verwerfen?', 'Das ' + a.titel + ' ist dann wieder so, wie es beim Öffnen war.', 'Verwerfen', () => schliesse(false), null, 'Weiter bearbeiten');
    }

    /** Lädt ein Programm aus dem Text einer Datei; was nicht geht, steht im Band. */
    function ladeText(text, name, melde) {
      const wer = '„' + name + '“';
      if (Entwurf.standLesen(text).schaltung) {
        melde(wer + ' enthält einen Stromlaufplan, kein Programm. Gebraucht wird eine Datei, die in einer Logikaufgabe gespeichert wurde.', true);
        return;
      }
      const aufgabe = Object.assign(global.PlanLogo.aufgabe(), { zeitbausteine: k.aufgabe.zeitbausteine === true });
      const r = global[global.PlanLogo.EDITOR].standLesen(text, aufgabe, { andereAufgabe: true });
      if (r.fehler) { melde(wer + ' wurde nicht geladen: ' + r.fehler, true); return; }
      if (!PlanSim.umfangInneres({ typ: global.PlanLogo.TYP, inneres: r.schaltung }).lesbar) {
        melde(wer + ' wurde nicht geladen: Das Programm darin ist nicht lesbar.', true);
        return;
      }
      if (!ansicht.logik.lade(r.schaltung)) { melde(wer + ' wurde nicht geladen; der Grund steht unten in der Statuszeile.', true); return; }
      const fehlt = global.PlanLogo.ausgelassen(r.schaltung, ansicht.logik.schaltung());
      melde(wer + ' ist geladen. ' + (fehlt.length ? 'Unbekannt und ausgelassen: ' + fehlt.join(', ') + '. ' : '') + 'Strg+Z holt das vorige Programm zurück.', fehlt.length > 0);
    }

    function verdrahteBand(band, element) {
      band.fertig.addEventListener('click', () => schliesse(true));
      if (band.abbrechen) band.abbrechen.addEventListener('click', brichAb);
      if (!band.laden) return;
      const wahl = h('input', { type: 'file', accept: '.json,.html,.htm,application/json,text/html', hidden: true, 'aria-hidden': 'true', tabindex: '-1' });
      element.append(wahl);
      band.laden.addEventListener('click', () => k.ablageUi.waehleDatei(wahl, () => band.melde('Die Dateiauswahl lässt sich hier nicht öffnen.', true)));
      wahl.addEventListener('change', () => {
        const datei = wahl.files && wahl.files[0];
        wahl.value = '';
        if (datei) k.datei.leseDatei(datei, (text) => { if (ansicht) ladeText(text, datei.name, band.melde); }, band.melde);
      });
    }

    /** Esc schließt erst ein offenes Fenster, auf den Knöpfen des Bandes dann die Ansicht; im Programmeditor gehört es diesem. */
    function beiTaste(e, band) {
      if (e.key !== 'Escape') return;
      if (ansicht.dialoge.offen) { e.preventDefault(); ansicht.dialoge.schliesse(); }
      else if (band.element.contains(e.target)) { e.preventDefault(); brichAb(); }
    }

    function zeige(b, unlesbar) {
      const id = b.id;
      const sitzung = new Sitzung(k.modell, id);
      if (unlesbar) sitzung.beginneLeer();
      const programm = unlesbar ? null : b.inneres;
      const titel = titelFuer(b);
      const band = baueBand(k, titel + (k.erstellen || k.seite.id === 'muster' ? ' (' + SEITE[k.seite.id] + ')' : ''));
      const halter = h('div', { class: 'sp-programm-halter' });
      const element = h('div', { class: 'le-wurzel sp-programm' + (k.optionen.fuellen ? ' sp-fuellen' : ''), tabindex: '-1' }, band.element, halter);
      const scroll = zeigeStattPlan(element);
      const logik = starteProgrammeditor(k, halter, b, programm || undefined, {
        nurLesen: k.lesen, lesenHinweis: 'Nur Ansicht: Das Programm lässt sich nicht ändern, aber ausprobieren.',
        beiAenderung: (editor) => {
          band.melde('', false);
          sitzung.schreibe(editor.schaltung());
          k.geaendert();
        },
      });
      sitzung.beginne(logik.schaltung());
      ansicht = { id, titel, sitzung, logik, element, scroll, dialoge: new EditorTeile.Dialog(element) };
      verdrahteBand(band, element);
      element.addEventListener('keydown', (e) => beiTaste(e, band));
      const fokussiere = () => halter.firstElementChild.focus({ preventScroll: true });
      // Ein geschlossenes Fenster gibt den Fokus an die Wurzel der Ansicht; bedient wird der Programmeditor.
      element.addEventListener('focus', fokussiere);
      fokussiere();
      if (unlesbar) k.geaendert();
      const fehlt = global.PlanLogo.ausgelassen(programm, logik.schaltung());
      if (fehlt.length) band.melde('Unbekannt und hier ausgelassen: ' + fehlt.join(', ') + '. In der LOGO! bleiben sie, bis du etwas änderst.', true);
    }

    function oeffne(id) {
      if (ansicht || !hat(id)) return;
      const grund = hindernis();
      if (grund) { k.zeigeMeldung(grund, true); return; }
      k.eigenschaften.schliesse(true);
      k.zuordnung.uebernimm();
      k.strompfade.schliesse(true);
      k.schliesseMenue();
      k.dialoge.schliesse();
      k.platzEintrag = null;
      const b = k.bauteilMitId(id);
      if (PlanSim.umfangInneres(b).lesbar) { zeige(b, false); return; }
      const satz = 'Das ' + titelFuer(b) + ' lässt sich nicht lesen.';
      if (k.lesen) { k.zeigeMeldung(satz, true); return; }
      k.dialoge.frage('Programm nicht lesbar', satz + ' Du kannst mit einem leeren Programm neu beginnen. Das bisherige holst du danach mit „Abbrechen“ oder im Plan mit Strg+Z zurück.',
        'Leer beginnen', () => zeige(b, true), null, 'Zurück zum Plan');
    }

    return { bauteile, hat, hindernis, oeffne, offen: () => (ansicht ? ansicht.id : null), schliesse };
  }

  global.PlanProgramm = { baue, Sitzung, aufgabeMitNamen, titelFuer, starteProgrammeditor, druck };
})(typeof window !== 'undefined' ? window : globalThis);
