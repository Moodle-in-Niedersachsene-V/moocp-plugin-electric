/*
 * Erstellmodus des Stromlaufplan-Editors (global PlanErstellen): Lehrkräfte bauen Vorgabe und Musterlösung einer Aufgabe
 * und probieren sie aus. Nur die Seite des Erstellmodus (erstellen.html) lädt diese Datei samt aufgabenkopf.js und
 * erstellen.css, nach editor.js; STACK-Frage, Element und Papierfassung kommen ohne sie aus und sind dafür kleiner. Ohne sie
 * bietet `PlanEditor.starte` keinen Erstellmodus an.
 *
 *   PlanErstellen.baue(k)            die Teile der Oberfläche zum Editor mit dem Kontext `k` (siehe editor.js)
 *   PlanErstellen.datei(k, dienste)  Neu, Öffnen, Speichern und „Fertig – an die KI geben“ für editor/datei.js
 *
 * Hängt an PlanEntwurf den Entwurf der Lehrkraft (`Entwurf`, `EntwurfFehler`) und an PlanEditor `Entwurf` und `hilfeThemen`.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const PlanEntwurf = global.PlanEntwurf;
  const PlanModell = global.PlanModell;
  const Bib = global.PlanBibliothek;
  if (!EditorTeile || !EditorTeile.dom || !EditorTeile.Seiten || !PlanEntwurf || !PlanModell || !Bib) {
    throw new Error('PlanErstellen: PlanEntwurf, PlanModell, PlanBibliothek und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { klon, Seiten, dateiname, formatiereJson, ablage, dom } = EditorTeile;
  const { h } = dom;
  const { leererPlan, neuesModell } = PlanEntwurf;
  const istObjekt = Bib.istObjekt;
  const fehlerText = (f) => (f && f.message ? f.message : f);

  // ==================================================================
  // Entwurf (reine Logik, ohne DOM)
  // ==================================================================
  /** Felder, die der Erstellmodus selbst bearbeitet; alle anderen Felder einer geladenen Aufgabe gehen unverändert durch. */
  const ENTWURF_FELDER = ['titel', 'aufgabentext', 'betriebsmittel', 'anzeige', 'beschriftung', 'vorgabe_gesperrt', 'zeitbausteine', 'ausgangsstellung', 'musterloesung'];

  /** Die Seiten des Entwurfs mit ihrer Feldkennung in der Datei und ihrem Namen in Meldungen. */
  const ENTWURF_SEITEN = [
    { id: 'eigen', feld: 'ausgangsstellung', name: 'Vorgabe' },
    { id: 'muster', feld: 'musterloesung', name: 'Musterlösung' },
  ];

  /** Die LOGO! eines Plans (Schaltung wie in der Datei oder die Bauteile eines Modells). */
  const logosIn = (bauteile) => (Array.isArray(bauteile) ? bauteile : []).filter((b) => istObjekt(b) && b.typ === 'logo');

  /** Die Zeitbausteine im Programm der LOGO! `b`; ohne den Zeitkern (LogoZeit) gibt es keine. */
  function zeitBausteineIn(b) {
    const bloecke = istObjekt(b.inneres) && Array.isArray(b.inneres.bloecke) ? b.inneres.bloecke : [];
    return bloecke.filter((x) => istObjekt(x) && !!global.LogoZeit && Object.prototype.hasOwnProperty.call(global.LogoZeit.TYPEN, x.typ));
  }

  const hatZeitbaustein = (plan) => istObjekt(plan) && logosIn(plan.bauteile).some((b) => zeitBausteineIn(b).length > 0);
  const SEITE_BEI = { eigen: 'der Vorgabe', muster: 'der Musterlösung', probe: 'der Seite „Ausprobieren“' };

  /** Die Quelle eines Entwurfs lässt sich nicht laden (eine Seite wird vom Modell abgelehnt): ein Fehler der Datei, keiner des Programms. */
  class EntwurfFehler extends Error {}

  /**
   * Ein Entwurf der Lehrkraft: Titel, Aufgabentext, die Betriebsmittel, die Schalter für Lernende, die Stufen der
   * Beschriftung (auch als `aufgabe.beschriftung`, soweit sie gesetzt ist), `vorgabe_gesperrt`, die Freigabe
   * `zeitbausteine` (eine Quelle, die schon Zeitbausteine enthält, ist freigegeben) und die zwei Seiten (Vorgabe = 'eigen', Musterlösung = 'muster'). Alle übrigen Felder
   * der Quelle (anforderungen, gegenproben …) gehen unverändert durch (`rest`).
   */
  class Entwurf {
    constructor(quelle) {
      const { ausgang, muster } = this._liesFelder(quelle);
      const entwurf = this;
      const aufgabe = {};
      Object.defineProperties(aufgabe, {
        titel: { enumerable: true, get: () => entwurf.titel },
        aufgabentext: { enumerable: true, get: () => entwurf.aufgabentext },
        betriebsmittel: { enumerable: true, get: () => entwurf.betriebsmittel },
        anzeige: { enumerable: true, get: () => entwurf.anzeige },
        // Die Prüfung liest die Stufen der Beschriftung aus der Aufgabe; ohne Angabe gelten ihre Vorgaben.
        beschriftung: { enumerable: true, get: () => (entwurf.beschriftung === null ? undefined : entwurf.beschriftung) },
        zeitbausteine: { enumerable: true, get: () => entwurf.zeitbausteine },
      });
      Object.assign(aufgabe, this.rest);
      this.aufgabe = aufgabe;
      this.seiten = new Seiten(aufgabe, true, {
        name: 'PlanEditor',
        neuesModell: neuesModell,
        leererAnfang: leererPlan,
        titel: { eigen: 'Vorgabe', muster: 'Musterlösung' },
        anfaenge: { eigen: ausgang || undefined, muster: muster || undefined },
      });
    }

    /** Liest die Felder einer Quelle, ohne die Seiten anzufassen; gibt die Pläne der beiden Seiten zurück ({ausgang, muster}). */
    _liesFelder(quelle) {
      const q = istObjekt(quelle) ? quelle : {};
      const text = (v) => (typeof v === 'string' ? v : '');
      const schalter = (v) => v === true;
      const anz = istObjekt(q.anzeige) ? q.anzeige : {};
      this.titel = text(q.titel);
      this.aufgabentext = text(q.aufgabentext);
      this.betriebsmittel = Array.isArray(q.betriebsmittel) ? klon(q.betriebsmittel) : [];
      this.anzeige = { feedback: schalter(anz.feedback), musterloesung: schalter(anz.musterloesung), export: schalter(anz.export), zwischenablage: schalter(anz.zwischenablage) };
      if (typeof anz.vollbild === 'boolean') this.anzeige.vollbild = anz.vollbild;
      this.beschriftung = istObjekt(q.beschriftung) ? klon(q.beschriftung) : null;
      this.vorgabeGesperrt = typeof q.vorgabe_gesperrt === 'boolean' ? q.vorgabe_gesperrt : null;
      this.zeitbausteine = q.zeitbausteine === true || hatZeitbaustein(q.ausgangsstellung) || hatZeitbaustein(q.musterloesung);
      this.rest = {};
      Object.keys(q).forEach((k) => {
        if (k !== 'entwurf' && ENTWURF_FELDER.indexOf(k) < 0) this.rest[k] = klon(q[k]);
      });
      return { ausgang: istObjekt(q.ausgangsstellung) ? q.ausgangsstellung : null, muster: istObjekt(q.musterloesung) ? q.musterloesung : null };
    }

    /**
     * Ersetzt den ganzen Stand durch einen neuen Entwurf (Aufbau wie die Quelle des Konstruktors). Jede Seite bekommt
     * ihren Plan als ein Rückgängig-Schritt. Wirft, ohne etwas zu ändern, wenn eine Seite nicht geladen werden kann.
     * Gibt { felder: [Namen der geänderten Felder], seiten: { eigen, muster: Plan geändert? } } zurück.
     */
    uebernimm(quelle) {
      ENTWURF_SEITEN.forEach((art) => {
        const q = istObjekt(quelle) ? quelle[art.feld] : null;
        const fehler = istObjekt(q) ? this.seiten.finde(art.id).modell.ladeFehler(q) : null;
        if (fehler) throw new EntwurfFehler(art.name + ': ' + fehler);
      });
      const vorher = JSON.stringify(this.felder());
      const alteRest = Object.keys(this.rest);
      const plaene = this._liesFelder(quelle);
      alteRest.forEach((k) => {
        delete this.aufgabe[k];
      });
      Object.assign(this.aufgabe, this.rest);
      const ergebnis = { felder: [], seiten: {} };
      if (vorher !== JSON.stringify(this.felder())) ergebnis.felder.push('felder');
      ENTWURF_SEITEN.forEach((art) => {
        const modell = this.seiten.finde(art.id).modell;
        const alt = JSON.stringify(modell.schaltung());
        modell.lade((art.id === 'eigen' ? plaene.ausgang : plaene.muster) || leererPlan());
        ergebnis.seiten[art.id] = alt !== JSON.stringify(modell.schaltung());
      });
      return ergebnis;
    }

    /** Setzt die Stufe der Beschriftung einer Gruppe (kennzeichen, anschluesse, strompfade). */
    setzeStufe(gruppe, wert) {
      this.beschriftung = Object.assign({}, this.beschriftung || {}, { [gruppe]: wert });
    }

    /** Setzt den Text des Betriebsmittels an `index`; ein leerer Text löscht ihn. */
    setzeBetriebsmitteltext(index, text) {
      const bm = this.betriebsmittel[index];
      if (!istObjekt(bm)) return;
      if (text === '') delete bm.text;
      else bm.text = text;
    }

    /** Setzt die Arten, die beim Betriebsmittel an `index` neben seiner eigenen zulässig sind; ohne solche entfällt das Feld. */
    setzeAuchZulaessig(index, arten) {
      const bm = this.betriebsmittel[index];
      if (!istObjekt(bm)) return;
      if (arten.length === 0) delete bm.auch_zulaessig;
      else bm.auch_zulaessig = arten.slice();
    }

    /** Ob die Aufgabe eine LOGO! anbietet: auf einer Seite oder in einer Gegenprobe. Nur dann hat die Freigabe einen Sinn. */
    bietetLogo() {
      const gegenproben = Array.isArray(this.rest.gegenproben) ? this.rest.gegenproben : [];
      return this.seiten.liste.some((s) => logosIn(s.modell.bauteile).length > 0)
        || gegenproben.some((g) => istObjekt(g) && istObjekt(g.schaltung) && logosIn(g.schaltung.bauteile).length > 0);
    }

    /** Warum sich die Zeitfunktionen nicht abschalten lassen; leer, wenn es geht (oder sie aus sind). */
    zeitGesperrtGrund() {
      if (!this.zeitbausteine) return '';
      const liegende = this.seiten.liste.flatMap((s) => logosIn(s.modell.bauteile).flatMap((logo) => zeitBausteineIn(logo).map((x) => (
        x.id + ' in ' + (logo.bmk ? logo.bmk : 'der LOGO!') + ' auf ' + SEITE_BEI[s.id]))));
      return liegende.length ? '„Zeitfunktionen“ lässt sich nicht ausschalten, solange ein Zeitbaustein in einem Programm liegt: ' + liegende.join(', ') + '.' : '';
    }

    /** Alles außer den Plänen, was der Entwurf trägt (für den Vergleich vorher und nachher). */
    felder() {
      return [this.titel, this.aufgabentext, this.betriebsmittel, this.anzeige, this.beschriftung, this.vorgabeGesperrt, this.zeitbausteine, this.rest];
    }

    /** Die Entwurfsdatei: eine aufgabe.json mit `entwurf: true`, die Pläne mit Positionen. */
    exportiere() {
      const o = { entwurf: true, titel: this.titel, aufgabentext: this.aufgabentext, betriebsmittel: klon(this.betriebsmittel) };
      Object.assign(o, klon(this.rest));
      o.anzeige = klon(this.anzeige);
      if (this.beschriftung !== null) o.beschriftung = klon(this.beschriftung);
      if (this.vorgabeGesperrt !== null) o.vorgabe_gesperrt = this.vorgabeGesperrt;
      if (this.zeitbausteine) o.zeitbausteine = true;
      o.ausgangsstellung = this.seiten.finde('eigen').modell.schaltung();
      o.musterloesung = this.seiten.finde('muster').modell.schaltung();
      return o;
    }

    /** Text des ganzen Stands (für „seit dem Speichern geändert?“). */
    schluessel() {
      return JSON.stringify(this.exportiere());
    }
  }

  Object.assign(PlanEntwurf, { Entwurf, EntwurfFehler });

  // ==================================================================
  // Hilfe
  // ==================================================================
  /** Die Themen der Hilfe in der Reihenfolge der Datei; die zur LOGO! nur, wenn der gezeigte Plan eine enthält. */
  const hilfeThemen = (hilfe, mitLogo) => Object.keys(hilfe || {}).map((name) => hilfe[name]).filter((t) => mitLogo || !t.mitLogo);

  /** Hilfe für die Lehrkraft aus der Option `hilfe` (PLAN_HILFE aus editor/hilfe.js, freiwillig). */
  function zeigeHilfe(k) {
    const themen = hilfeThemen(k.optionen.hilfe, k.programm.bauteile().length > 0);
    const inhalt = h('div', { class: 'le-dialog-inhalt' });
    if (!themen.length) inhalt.append(h('p', { text: 'Es gibt keinen Hilfetext.' }));
    themen.forEach((thema) => {
      inhalt.append(h('h3', { class: 'le-hilfe-unter', text: thema.titel }), h('p', { class: 'le-hilfe-kurz', text: thema.kurz }));
      if (thema.schritte && thema.schritte.length) inhalt.append(h('ol', null, ...thema.schritte.map((t) => h('li', { text: t }))));
    });
    k.dialoge.oeffne('Hilfe zum Erstellmodus', inhalt, true).focus({ preventScroll: true });
  }

  // ==================================================================
  // Oberfläche
  // ==================================================================
  const textKnopf = (klasse, titel, text, mehr) => h('button', Object.assign({ type: 'button', class: ('le-knopf ' + klasse).trim(), title: titel, text: text }, mehr));
  const SEITENNAME = { eigen: 'Vorgabe', muster: 'Musterlösung', probe: 'Ausprobieren' };
  const ERSTELLBAND_NAME = { eigen: 'Du bearbeitest: Vorgabe', muster: 'Du bearbeitest: Musterlösung', probe: 'Ausprobieren – gehört nicht zur Aufgabe' };
  const ERSTELLBAND_TEXT = {
    eigen: 'Damit beginnen die Lernenden (leer oder vorbereitet).',
    muster: 'So soll der Plan am Ende aussehen.',
    probe: 'Zeichne einen Plan wie die Lernenden. „Fertig“ gibt ihn nicht weiter; nach dem Schließen ist er weg.',
  };

  /** Die Knöpfe, die es nur im Erstellmodus gibt; die, die hier fehlen, sind null. */
  function baueKnoepfe(k) {
    const { anKi, optionen } = k;
    const nur = (bedingung, erzeuge) => (bedingung ? erzeuge() : null);
    const seiteKnopf = (art, titel, text, an) => textKnopf('sp-knopf-seite sp-knopf-seite-' + art, titel, text, { 'aria-pressed': an ? 'true' : 'false' });
    return {
      seiteVorgabe: seiteKnopf('vorgabe', 'Vorgabe bearbeiten: damit beginnen die Lernenden', 'Vorgabe', true),
      seiteMuster: seiteKnopf('muster', 'Musterlösung bearbeiten: so soll der Plan am Ende aussehen', 'Musterlösung', false),
      seiteProbe: seiteKnopf('probe', 'Einen beliebigen Plan zeichnen wie die Lernenden; gehört nicht zur Aufgabe', 'Ausprobieren', false),
      vorgabeInMuster: textKnopf('', 'Den Plan der Vorgabe als Musterlösung übernehmen (Kopie)', 'Vorgabe in Musterlösung übernehmen'),
      musterAlsVorgabe: textKnopf('', 'Den Plan der Musterlösung als Vorgabe übernehmen (Kopie)', 'Musterlösung als Vorgabe'),
      probeVonVorgabe: textKnopf('', 'Die Seite mit einer Kopie der Vorgabe neu beginnen (Strg+Z nimmt es zurück)', 'Von der Vorgabe beginnen'),
      probeVonMuster: textKnopf('', 'Die Seite mit einer Kopie der Musterlösung neu beginnen (Strg+Z nimmt es zurück)', 'Von der Musterlösung beginnen'),
      hilfe: textKnopf('', 'Was die Seiten Vorgabe, Musterlösung und Ausprobieren sind und wie man setzt, verdrahtet, beschriftet und simuliert', 'Hilfe'),
      abbrechen: nur(typeof optionen.beiAbbruch === 'function', () => textKnopf('', 'Schließt den Editor, ohne der KI einen Entwurf zu geben', 'Abbrechen')),
      fertig: nur(anKi, () => textKnopf('le-knopf-ok', 'Gibt den Entwurf an die KI und beendet den Editor (Strg+S)', 'Fertig – an die KI geben')),
    };
  }

  /** Die bearbeitete Seite: Seitenwahl, Band und die Knöpfe zum Übernehmen. */
  function aktualisiereErstellband(k, simuliert) {
    const { knoepfe } = k;
    const id = k.seite.id;
    const wahl = { eigen: knoepfe.seiteVorgabe, muster: knoepfe.seiteMuster, probe: knoepfe.seiteProbe };
    Object.keys(wahl).forEach((name) => {
      wahl[name].classList.toggle('sp-aktiv', id === name);
      wahl[name].setAttribute('aria-pressed', id === name ? 'true' : 'false');
    });
    k.erstellBand.classList.toggle('sp-erstellband-muster', id === 'muster');
    k.erstellBand.classList.toggle('sp-erstellband-probe', id === 'probe');
    k.erstellBandName.textContent = ERSTELLBAND_NAME[id];
    k.erstellBandText.textContent = ERSTELLBAND_TEXT[id];
    knoepfe.vorgabeInMuster.hidden = id === 'probe';
    knoepfe.musterAlsVorgabe.hidden = id === 'probe';
    knoepfe.probeVonVorgabe.hidden = id !== 'probe';
    knoepfe.probeVonMuster.hidden = id !== 'probe';
    [knoepfe.vorgabeInMuster, knoepfe.musterAlsVorgabe, knoepfe.probeVonVorgabe, knoepfe.probeVonMuster].forEach((x) => { x.disabled = simuliert; });
  }

  /**
   * „Lösung prüfen“: im Erstellmodus nur auf Musterlösung und Ausprobieren. Ohne Anforderungen bleibt der Knopf sichtbar, aber
   * aria-disabled, und der Hinweis daneben sagt, warum (ein gesperrter Knopf könnte das nicht).
   */
  function aktualisierePruefen(k) {
    const { knoepfe } = k;
    const verfuegbar = k.seite.id !== 'eigen';
    const moeglich = k.rueckmeldung.kannPruefen();
    knoepfe.pruefen.hidden = !verfuegbar;
    knoepfe.pruefen.setAttribute('aria-disabled', moeglich ? 'false' : 'true');
    knoepfe.pruefen.classList.toggle('sp-nicht-moeglich', !moeglich);
    k.pruefHinweis.hidden = !verfuegbar || moeglich;
  }

  /** Kopiert den Plan der Seite `von` auf die Seite `nach` und zeigt diese. Strg+Z nimmt es zurück, deshalb fragt nichts nach. */
  function uebernehmen(k, von, nach) {
    if (!k.satz.uebernimm(von, nach)) return;
    k.wechsleSeite(nach);
    k.auswahl.leere();
    k.geaendert();
    k.passeEin();
    k.zeigeMeldung('Die ' + SEITENNAME[von] + ' ist jetzt auch die ' + SEITENNAME[nach] + '. Strg+Z nimmt es zurück.', false);
  }

  /** Die Teile der Oberfläche zum Editor mit dem Kontext `k`. */
  function baue(k) {
    const knoepfe = baueKnoepfe(k);
    const erstellBandName = h('strong', { class: 'sp-seitenband-name' });
    const erstellBandText = h('span', { class: 'le-seitenband-text' });
    const { seitenband } = EditorTeile.leiste;
    const band = seitenband('sp-erstellband', null, erstellBandName, erstellBandText, h('span', { class: 'le-abstand' }), knoepfe.vorgabeInMuster, knoepfe.musterAlsVorgabe, knoepfe.probeVonVorgabe, knoepfe.probeVonMuster);
    Object.assign(k, { erstellBand: band, erstellBandName, erstellBandText });
    return {
      knoepfe, band,
      seitenwahl: h('span', { class: 'le-leistengruppe sp-seitenwahl', role: 'group', 'aria-label': 'Seite' }, h('span', { class: 'sp-seitenwahl-titel', text: 'Seite:' }), knoepfe.seiteVorgabe, knoepfe.seiteMuster, knoepfe.seiteProbe),
      /** Baut den Kopf der Aufgabe (nach der Rückmeldung, die er anspricht) und gibt den Hinweis neben „Lösung prüfen“ zurück. */
      baueKopf() {
        const hinweis = h('span', {
          class: 'sp-hinweis-pruefen', hidden: true, text: k.rueckmeldung.ohneAnforderungen,
          title: 'Bewertet wird gegen Anforderungen, die die KI aus Aufgabentext und Musterlösung ableitet. Erst danach lässt sich hier prüfen.',
        });
        k.kopf = global.PlanAufgabenkopf.baue(k);
        return hinweis;
      },
      /** „Ausprobieren“ beginnt beim ersten Mal als Kopie der Vorgabe. */
      legeProbeAn() {
        if (!k.satz.finde('probe')) k.oberflaeche(k.satz.fuegeHinzu('probe', 'Ausprobieren', klon(k.eigen.modell.schaltung())));
      },
      aktualisiere(simuliert) {
        if (k.kopf) k.kopf.aktualisiere();
        k.wurzel.classList.toggle('sp-seite-vorgabe', k.seite.id === 'eigen');
        k.wurzel.classList.toggle('sp-seite-probe', k.seite.id === 'probe');
        if (k.knoepfe.pruefen) aktualisierePruefen(k);
        aktualisiereErstellband(k, simuliert);
      },
      verdrahte() {
        k.knoepfe.hilfe.addEventListener('click', () => zeigeHilfe(k));
        knoepfe.seiteVorgabe.addEventListener('click', () => k.wechsleSeite('eigen'));
        knoepfe.seiteMuster.addEventListener('click', () => k.wechsleSeite('muster'));
        knoepfe.seiteProbe.addEventListener('click', () => k.wechsleSeite('probe'));
        knoepfe.vorgabeInMuster.addEventListener('click', () => uebernehmen(k, 'eigen', 'muster'));
        knoepfe.musterAlsVorgabe.addEventListener('click', () => uebernehmen(k, 'muster', 'eigen'));
        knoepfe.probeVonVorgabe.addEventListener('click', () => uebernehmen(k, 'eigen', 'probe'));
        knoepfe.probeVonMuster.addEventListener('click', () => uebernehmen(k, 'muster', 'probe'));
      },
    };
  }

  // ==================================================================
  // Datei: der Entwurf
  // ==================================================================
  /**
   * Neu, Öffnen, Speichern, „Fertig – an die KI geben“ und Abbrechen. Hängt die Hörer an und gibt { eintraege,
   * uebernimmEntwurf, veraendert } zurück; `dienste` sind die des Menüs „Datei“ aus editor/datei.js.
   */
  function datei(k, dienste) {
    const { optionen, ablageUi, entwurf } = k;
    const { leseDatei, kopiereStand, ladeAusZwischenablage } = dienste;
    // Der Entwurf zum Zeitpunkt des letzten Speicherns oder Ladens; verglichen damit gilt er als verändert.
    let basis = entwurf.schluessel();
    let anKiLaeuft = false;
    const veraendert = () => entwurf.schluessel() !== basis;

    /** Führt `tu` aus; gibt es Ungespeichertes, fragt vorher ein Fenster. */
    function frageWennVeraendert(tu) {
      if (!veraendert()) { tu(); return; }
      k.dialoge.frage('Ungespeicherte Änderungen', 'Die Änderungen seit dem letzten Speichern gehen verloren, wenn du jetzt weitermachst.', 'Verwerfen und weitermachen', tu);
    }

    function uebernimmEntwurf(quelle) {
      const r = entwurf.uebernimm(quelle);
      k.auswahl.leere();
      k.kopf.zeige();
      k.geaendert();
      return r;
    }

    /** „Neu“ und „Öffnen“: lädt `quelle` als neuen Stand, der als gespeichert gilt. */
    function neustart(quelle, meldung) {
      try {
        uebernimmEntwurf(quelle);
      } catch (fehler) {
        // Der Entwurf meldet eine Quelle, die er nicht lesen kann, als EntwurfFehler; alles andere ist ein Programmfehler.
        if (!(fehler instanceof PlanEntwurf.EntwurfFehler)) throw fehler;
        k.zeigeMeldung('Nicht geladen: ' + fehlerText(fehler), true);
        return;
      }
      basis = entwurf.schluessel();
      // Der zuletzt gewählte Dateiname gehört zur vorigen Aufgabe.
      ablageUi.vergissDateiname();
      k.passeEin();
      k.zeigeMeldung(meldung, false);
    }

    // Die Frage nach Ungespeichertem kommt erst, wenn die Datei gewählt ist: Wer die Auswahl abbricht, wird nie gefragt, und gefragt wird nur einmal.
    function leseEntwurf(datei) {
      leseDatei(datei, (text) => {
        let quelle;
        try { quelle = JSON.parse(text); } catch (fehler) { k.zeigeMeldung('„' + datei.name + '“ ist keine gültige JSON-Datei.', true); return; }
        if (!istObjekt(quelle)) { k.zeigeMeldung('„' + datei.name + '“ enthält keine Aufgabe.', true); return; }
        frageWennVeraendert(() => neustart(quelle, '„' + datei.name + '“ ist geladen. Strg+Z nimmt die Pläne je Seite zurück; Titel, Texte und Einstellungen im Kopf ändert es nicht.'));
      });
    }

    function gibAnKi() {
      if (!k.anKi || anKiLaeuft) return;
      // Stand und Schlüssel werden vor dem Aufruf genommen: Was während der Übergabe geändert wird, gilt danach als ungespeichert.
      const quelle = entwurf.exportiere();
      const schluessel = entwurf.schluessel();
      anKiLaeuft = true;
      k.zeigeMeldung('Der Entwurf wird an die KI gegeben …', false);
      aktualisiereFertig();
      Promise.resolve().then(() => optionen.beiFertig(quelle)).then(
        () => { basis = schluessel; k.zeigeMeldung('Der Entwurf ist bei der KI. Sag ihr im Chat Bescheid.', false); },
        (fehler) => k.zeigeMeldung('Der Entwurf konnte nicht an die KI gegeben werden: ' + fehlerText(fehler) + ' Er bleibt hier erhalten; versuche es noch einmal.', true),
      ).then(() => { anKiLaeuft = false; aktualisiereFertig(); k.aktualisiereAnzeige(); });
    }

    /** Während der Übergabe sind der Knopf und der Menüeintrag „Fertig“ gesperrt: ein zweiter Klick gäbe den Entwurf doppelt ab. */
    function aktualisiereFertig() {
      if (k.knoepfe.fertig) k.knoepfe.fertig.disabled = anKiLaeuft;
    }

    function schreibeEntwurf() {
      // Stand und Schlüssel gehören zusammen: Was während des Speicherdialogs geändert wird, gilt als ungespeichert.
      const schluessel = entwurf.schluessel();
      const datei = { name: dateiname(entwurf.titel), text: formatiereJson(entwurf.exportiere()) + '\n', mime: 'application/json' };
      ablageUi.speichereUnterNamen(datei, {
        erstellen: true,
        gespeichert: (name, heruntergeladen) => {
          basis = schluessel;
          k.zeigeMeldung('Gespeichert als ' + name + (heruntergeladen ? ' im Download-Ordner.' : '.'), false);
        },
        misslungen: () => k.zeigeMeldung('Das Speichern ist nicht gelungen.', true),
      });
    }

    function brecheAb() {
      const tu = () => Promise.resolve().then(() => optionen.beiAbbruch()).catch((f) => k.zeigeMeldung('Das Abbrechen ist nicht gelungen: ' + fehlerText(f), true));
      if (!veraendert()) { tu(); return; }
      k.dialoge.frage('Abbrechen', 'Die Änderungen gehen verloren, und die KI bekommt keinen Entwurf.', 'Verwerfen und abbrechen', tu);
    }

    function eintraege() {
      return [
        { text: 'Neu', titel: 'Eine leere Aufgabe beginnen', tu: () => frageWennVeraendert(() => neustart({}, 'Neue, leere Aufgabe.')) },
        { text: 'Öffnen …', kuerzel: 'Strg+O', titel: 'Einen Entwurf (*.entwurf.json) oder eine aufgabe.json öffnen', tu: () => k.entwurfWahl.click() },
        { trenner: true },
        k.anKi
          ? { text: 'Fertig – an die KI geben', kuerzel: 'Strg+S', titel: 'Gibt den Entwurf an die KI', aus: anKiLaeuft, grund: 'Der Entwurf wird gerade an die KI gegeben.', tu: gibAnKi }
          : { text: 'Speichern', kuerzel: 'Strg+S', titel: 'Speichert den Entwurf als Datei *.entwurf.json', tu: schreibeEntwurf },
        { trenner: true },
        ...ablage.dateiEintraegeZwischenablage({ angezeigteSeite: true, sim: k.sim !== null, kopieren: kopiereStand, laden: ladeAusZwischenablage }),
      ];
    }

    // ---------------- Hörer ----------------
    k.entwurfWahl.addEventListener('change', () => {
      const datei = k.entwurfWahl.files && k.entwurfWahl.files[0];
      k.entwurfWahl.value = '';
      if (datei) leseEntwurf(datei);
    });
    if (k.knoepfe.abbrechen) k.knoepfe.abbrechen.addEventListener('click', brecheAb);
    if (k.knoepfe.fertig) k.knoepfe.fertig.addEventListener('click', gibAnKi);
    if (optionen.warnungBeimVerlassen === true) {
      const vorVerlassen = (e) => {
        if (!veraendert()) return undefined;
        e.preventDefault();
        e.returnValue = '';
        return '';
      };
      global.addEventListener('beforeunload', vorVerlassen);
      k.aufraeumer.push(() => global.removeEventListener('beforeunload', vorVerlassen));
    }

    return { eintraege, uebernimmEntwurf, veraendert };
  }

  global.PlanErstellen = { baue, datei, hilfeThemen };
  if (global.PlanEditor) Object.assign(global.PlanEditor, { Entwurf, hilfeThemen });
})(typeof window !== 'undefined' ? window : globalThis);
