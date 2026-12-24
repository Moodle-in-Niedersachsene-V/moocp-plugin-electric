/*
 * Der Stand eines Stromlaufplans als Datei und der Entwurf der Lehrkraft (global PlanEntwurf, reine Logik ohne DOM, läuft
 * im Browser und in QuickJS). Wird nach editor/modell.js geladen.
 *
 *   leererPlan()                   die leere Schaltung { bauteile: [], leitungen: [] }
 *   neuesModell(aufgabe)           ein PlanModell für eine Seite (mit der Sperre der Vorgabe, wenn die Aufgabe sie verlangt)
 *   standErzeugen(aufgabe, s)      der Stand der eigenen Lösung für Datei und Zwischenablage { plan_stand, titel, schaltung }
 *   standLesen(text)               liest einen Stand (JSON) oder eine bloße Schaltung; { schaltung } oder { fehler }
 *   Entwurf                        der Entwurf der Lehrkraft im Erstellmodus (Klasse, siehe unten)
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const PlanModell = global.PlanModell;
  if (!EditorTeile || !EditorTeile.Seiten || !PlanModell) {
    throw new Error('PlanEntwurf: EditorTeile.Seiten (gemeinsam/editor/seiten.js) und PlanModell müssen vorher geladen sein.');
  }
  const { klon, Seiten } = EditorTeile;
  const istObjekt = global.PlanBibliothek.istObjekt;

  function leererPlan() {
    return { bauteile: [], leitungen: [] };
  }

  // Das Modell liest `vorgabe_gesperrt` der Aufgabe; die Aufgabe eines Entwurfs hat das Feld nie, die Lehrkraft darf alles ändern.
  const neuesModell = (aufgabe) => new PlanModell(aufgabe || {});

  /** Der Stand der eigenen Lösung für Datei und Zwischenablage. */
  function standErzeugen(aufgabe, schaltung) {
    return { plan_stand: 1, titel: aufgabe && typeof aufgabe.titel === 'string' ? aufgabe.titel : '', schaltung: klon(schaltung) };
  }

  /** Liest einen Stand (JSON) oder eine bloße Schaltung; gibt { schaltung } oder { fehler } zurück. */
  function standLesen(text) {
    let wert;
    try {
      wert = JSON.parse(String(text));
    } catch (fehler) {
      return { fehler: 'Das ist keine Datei mit einem Stromlaufplan (kein gültiges JSON).' };
    }
    const schaltung = istObjekt(wert) ? (wert.plan_stand !== undefined ? wert.schaltung : Array.isArray(wert.bauteile) ? wert : null) : null;
    if (!istObjekt(schaltung)) return { fehler: 'Die Datei enthält keinen Stromlaufplan.' };
    return { schaltung: schaltung };
  }

  /** Felder, die der Erstellmodus selbst bearbeitet; alle anderen Felder einer geladenen Aufgabe gehen unverändert durch. */
  const ENTWURF_FELDER = ['titel', 'aufgabentext', 'betriebsmittel', 'anzeige', 'beschriftung', 'vorgabe_gesperrt', 'ausgangsstellung', 'musterloesung'];

  /** Die Seiten des Entwurfs mit ihrer Feldkennung in der Datei und ihrem Namen in Meldungen. */
  const ENTWURF_SEITEN = [
    { id: 'eigen', feld: 'ausgangsstellung', name: 'Vorgabe' },
    { id: 'muster', feld: 'musterloesung', name: 'Musterlösung' },
  ];

  /** Die Quelle eines Entwurfs lässt sich nicht laden (eine Seite wird vom Modell abgelehnt): ein Fehler der Datei, keiner des Programms. */
  class EntwurfFehler extends Error {}

  /**
   * Ein Entwurf der Lehrkraft: Titel, Aufgabentext, die Betriebsmittel, die Schalter für Lernende, die Stufen der
   * Beschriftung (auch als `aufgabe.beschriftung`, soweit sie gesetzt ist), `vorgabe_gesperrt` und die zwei Seiten (Vorgabe = 'eigen', Musterlösung = 'muster'). Alle übrigen Felder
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

    /** Alles außer den Plänen, was der Entwurf trägt (für den Vergleich vorher und nachher). */
    felder() {
      return [this.titel, this.aufgabentext, this.betriebsmittel, this.anzeige, this.beschriftung, this.vorgabeGesperrt, this.rest];
    }

    /** Die Entwurfsdatei: eine aufgabe.json mit `entwurf: true`, die Pläne mit Positionen. */
    exportiere() {
      const o = { entwurf: true, titel: this.titel, aufgabentext: this.aufgabentext, betriebsmittel: klon(this.betriebsmittel) };
      Object.assign(o, klon(this.rest));
      o.anzeige = klon(this.anzeige);
      if (this.beschriftung !== null) o.beschriftung = klon(this.beschriftung);
      if (this.vorgabeGesperrt !== null) o.vorgabe_gesperrt = this.vorgabeGesperrt;
      o.ausgangsstellung = this.seiten.finde('eigen').modell.schaltung();
      o.musterloesung = this.seiten.finde('muster').modell.schaltung();
      return o;
    }

    /** Text des ganzen Stands (für „seit dem Speichern geändert?“). */
    schluessel() {
      return JSON.stringify(this.exportiere());
    }
  }

  global.PlanEntwurf = { leererPlan, neuesModell, standErzeugen, standLesen, Entwurf, EntwurfFehler };
})(typeof window !== 'undefined' ? window : globalThis);
