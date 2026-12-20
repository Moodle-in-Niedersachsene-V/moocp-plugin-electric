/*
 * Steuerung der Simulation im Stromlaufplan-Editor (global SimSteuerung): hält den Zustand der Anlage, führt Eingriffe der
 * Bedienung und ablaufende Zeiten als Schritte von PlanSim aus und ist die einzige Zeitquelle des Editors. Sie kennt kein
 * DOM; Uhr und Takt lassen sich von außen vorgeben, sodass Tests die Zeit von Hand weiterstellen. Bauteile mit Innenleben
 * haben keine eigenen Zeitgeber: Ihre ausstehenden Ereignisse kommen über dieselbe Schnittstelle (PlanSim.ereignisse) und
 * laufen auf derselben Uhr.
 *
 * Abhängigkeit: kern/plan-sim.js (und damit plan-bibliothek.js) muss vorher geladen sein, sonst gibt `optionen.sim` PlanSim.
 *
 *   const steuerung = new SimSteuerung(anlage, optionen);   anlage = PlanSim.uebersetze(aufgabe, schaltung) ohne Fehler
 *   optionen (alle freiwillig)
 *     sim            das Objekt mit den Funktionen von PlanSim (Vorgabe: global PlanSim)
 *     jetzt          Funktion () → Millisekunden (Vorgabe: Date.now)
 *     takt           { starte(f, ms) → Kennung, stoppe(Kennung) } (Vorgabe: setInterval und clearInterval; fehlen sie,
 *                    gibt es keinen Takt, und der Aufrufer ruft `tick()` selbst)
 *     taktMs         Länge eines Taktes (Vorgabe 100)
 *     standardZeit   Sekunden für ein Zeitrelais, dessen Zeit weder im Plan noch in der Aufgabe steht (Vorgabe 5)
 *     beiAenderung   Funktion (art) nach jeder Änderung: 'schritt' (der Zustand hat sich geändert) oder 'takt' (nur die
 *                    Restzeiten haben sich geändert)
 *   steuerung.zustand()              der Zustand (nach PlanSim.einschalten), nie verändern
 *   steuerung.anzeige()              PlanSim.anzeige des Zustands, dazu `restzeiten` { k: Sekunden }, `standardZeit`
 *                                    ([k] der Relais, deren Zeit der Plan nicht nennt) `kurzschlussNetze` (die Potentiale aller Knoten, bevor ein Kurzschluss Schutzorgane ausgelöst hat; leer, wenn keines) und `kurzschlussAusloeser` (die Namen
 *                                    der Schutzorgane, die ein Kurzschluss ausgelöst hat und die noch ausgelöst sind; ein von
 *                                    Hand ausgelöstes gehört nicht dazu). `ereignisse` enthält nur Abläufe mit Restzeit: Steht
 *                                    die Anlage, weil sie schwingt, läuft keine Zeit mehr.
 *   steuerung.restzeiten()           { rest: { k: Sekunden }, ohneZeit: [k] } ohne die Anzeige zu rechnen (für den Takt)
 *   steuerung.schwingt()             Die Anlage kommt nicht zur Ruhe: Sie steht, bis `zuruecksetze` sie neu einschaltet
 *   steuerung.schwingendeNamen()     die Namen der Betriebsmittel, die dabei umschalten
 *   steuerung.setze(liste, i, wert)  stellt Betätigung oder Schutzorgan i auf 0 oder 1 (nichts, wenn es schon so steht)
 *   steuerung.kippe(liste, i)        kippt Betätigung oder Schutzorgan i; `liste` ist 'bet' oder 'ausg'
 *   steuerung.tick()                 führt die fälligen Abläufe aus und meldet die Restzeiten (der Takt ruft es)
 *   steuerung.zuruecksetze()         wie Neueinschalten: alle Betätigungen in Ruhelage, nichts ausgelöst, Fristen weg
 *   steuerung.stoppe()               hält den Takt an und verwirft alle Fristen; danach tut nichts mehr etwas
 * `setze`, `kippe` und `zuruecksetze` geben { fehler } zurück, wenn PlanSim den Schritt ablehnt oder die Steuerung
 * gestoppt ist, sonst null.
 */
(function (global) {
  'use strict';

  /** So viele Abläufe führt ein Takt höchstens aus: Ein Plan, der Zeitrelais ständig neu startet, hält ihn nicht auf. */
  const ABLAEUFE_JE_TAKT = 1000;

  function standardTakt() {
    if (typeof global.setInterval !== 'function' || typeof global.clearInterval !== 'function') return null;
    return {
      starte: (f, ms) => global.setInterval(f, ms),
      stoppe: (kennung) => global.clearInterval(kennung),
    };
  }

  class SimSteuerung {
    constructor(anlage, optionen) {
      const o = optionen || {};
      this._sim = o.sim || global.PlanSim;
      if (!this._sim) throw new Error('SimSteuerung: PlanSim (kern/plan-sim.js) muss vorher geladen sein.');
      if (anlage && Array.isArray(anlage.fehler) && anlage.fehler.length) {
        throw new Error('SimSteuerung: Die Anlage hat Fehler: ' + anlage.fehler.join(' '));
      }
      this._anlage = anlage;
      this._jetzt = typeof o.jetzt === 'function' ? o.jetzt : () => Date.now();
      this._standardZeit = typeof o.standardZeit === 'number' ? o.standardZeit : 5;
      this._beiAenderung = typeof o.beiAenderung === 'function' ? o.beiAenderung : null;
      // Je ausstehendem Ablauf (Schlüssel k aus PlanSim.ereignisse): { verzoegerung, frist (ms), ohneZeit }
      this._fristen = new Map();
      this._gestoppt = false;
      this._zustand = null;
      this._schwingend = false;
      this._schwingendNamen = [];
      this._ausgeloest = [];
      this._kurzschlussAusloeser = [];
      this._kurzschlussNetze = [];
      this._nimm(this._sim.einschalten(anlage, null), this._jetzt());
      this._takt = o.takt === undefined ? standardTakt() : o.takt;
      this._taktKennung = null;
      if (this._takt) this._taktKennung = this._takt.starte(() => this.tick(), typeof o.taktMs === 'number' ? o.taktMs : 100);
    }

    /** Übernimmt das Ergebnis eines Schrittes; `zeitpunkt` ist die Zeit, zu der der Schritt als geschehen gilt. */
    _nimm(ergebnis, zeitpunkt) {
      if (ergebnis.fehler) throw new Error('SimSteuerung: ' + ergebnis.fehler);
      this._zustand = ergebnis.zustand;
      this._schwingend = ergebnis.stabil === false;
      this._schwingendNamen = Array.isArray(ergebnis.schwingend) ? ergebnis.schwingend.slice() : [];
      this._merkeKurzschluss();
      this._gleicheFristenAb(zeitpunkt);
    }

    /**
     * Merkt, welche Schutzorgane ein Kurzschluss ausgelöst hat: die in einem Schritt mit Kurzschluss neu ausgelösten, bis sie
     * wieder eingeschaltet werden. Was von Hand ausgelöst wurde, war nicht die Folge.
     */
    _merkeKurzschluss() {
      const a = this._sim.anzeige(this._anlage, this._zustand);
      if (a.fehler) throw new Error('SimSteuerung: ' + a.fehler);
      const noch = this._kurzschlussAusloeser.filter((name) => a.ausgeloest.indexOf(name) >= 0);
      const neu = a.ks ? a.ausgeloest.filter((name) => this._ausgeloest.indexOf(name) < 0 && noch.indexOf(name) < 0) : [];
      this._kurzschlussAusloeser = noch.concat(neu);
      this._ausgeloest = a.ausgeloest;
      if (neu.length) this._kurzschlussNetze = this._netzeVorDemAusloesen(a, neu);
      else if (!this._kurzschlussAusloeser.length) this._kurzschlussNetze = [];
    }

    /**
     * Die Potentiale der Knoten, wie sie waren, bevor die Schutzorgane `namen` ausgelöst haben: Danach ist der Kurzschluss
     * vorbei, und die Anzeige könnte nicht mehr zeigen, zwischen welchen Leitern er war und über welchen Weg.
     */
    _netzeVorDemAusloesen(a, namen) {
      const z = JSON.parse(JSON.stringify(this._zustand));
      a.betriebsmittel.forEach((bm, i) => {
        const eintrag = this._anlage.betriebsmittel[i];
        if (eintrag.liste === 'ausg' && namen.indexOf(bm.name) >= 0) z.ausg[eintrag.platz] = 0;
      });
      const vorher = this._sim.anzeige(this._anlage, z);
      return vorher.fehler ? [] : vorher.netze;
    }

    /**
     * Vergleicht die ausstehenden Abläufe mit den bisherigen Fristen: Ein neuer bekommt seine Frist aus der Zeit des
     * Relais, einer, der nicht mehr aussteht, wird verworfen, einer, der weiter aussteht, behält seine Frist.
     */
    _gleicheFristenAb(zeitpunkt) {
      const neu = new Map();
      const offen = this._schwingend ? [] : this._sim.ereignisse(this._anlage, this._zustand);
      if (offen.fehler) throw new Error('SimSteuerung: ' + offen.fehler);
      offen.forEach((e) => {
        const alt = this._fristen.get(e.k);
        if (alt && alt.verzoegerung === e.verzoegerung) {
          neu.set(e.k, alt);
          return;
        }
        const ohneZeit = typeof e.zeit !== 'number';
        const sekunden = ohneZeit ? this._standardZeit : e.zeit;
        neu.set(e.k, { verzoegerung: e.verzoegerung, frist: zeitpunkt + sekunden * 1000, ohneZeit: ohneZeit });
      });
      this._fristen = neu;
    }

    _melde(art) {
      if (this._beiAenderung) this._beiAenderung(art);
    }

    _fuehreAus(ereignis) {
      if (this._gestoppt) return { fehler: 'Die Simulation ist beendet.' };
      if (this._schwingend) return { fehler: 'Die Schaltung schwingt. Mit „Zurücksetzen“ beginnt die Simulation neu.' };
      const r = this._sim.schritt(this._anlage, this._zustand, ereignis);
      if (r.fehler) return { fehler: r.fehler };
      this._nimm(r, this._jetzt());
      this._melde('schritt');
      return null;
    }

    zustand() {
      return this._zustand;
    }

    schwingt() {
      return this._schwingend;
    }

    /** Die Namen der Betriebsmittel, die beim Schwingen umschalten (leer, solange die Anlage zur Ruhe kommt). */
    schwingendeNamen() {
      return this._schwingendNamen.slice();
    }

    /** Die Restzeit in Sekunden je ausstehendem Ablauf { k: Sekunden } und die k der Relais ohne Zeit im Plan. */
    restzeiten() {
      const rest = {};
      const ohneZeit = [];
      this._fristen.forEach((f, k) => {
        rest[k] = Math.max(0, f.frist - this._jetzt()) / 1000;
        if (f.ohneZeit) ohneZeit.push(k);
      });
      return { rest: rest, ohneZeit: ohneZeit };
    }

    anzeige() {
      const a = this._sim.anzeige(this._anlage, this._zustand);
      if (a.fehler) throw new Error('SimSteuerung: ' + a.fehler);
      const z = this.restzeiten();
      a.restzeiten = z.rest;
      a.ereignisse = a.ereignisse.filter((e) => z.rest[e.k] !== undefined);
      a.standardZeit = z.ohneZeit;
      a.kurzschlussAusloeser = this._kurzschlussAusloeser.slice();
      a.kurzschlussNetze = this._kurzschlussNetze.map((potentiale) => potentiale.slice());
      return a;
    }

    kippe(liste, i) {
      return this._fuehreAus({ art: 'eingang', liste: liste, i: i });
    }

    setze(liste, i, wert) {
      const feld = this._zustand && this._zustand[liste];
      if (!Array.isArray(feld) || i < 0 || i >= feld.length) return this.kippe(liste, i);
      return (feld[i] ? 1 : 0) === (wert ? 1 : 0) ? null : this.kippe(liste, i);
    }

    tick() {
      if (this._gestoppt || this._schwingend) return;
      const jetzt = this._jetzt();
      let geschaltet = false;
      for (let n = 0; n < ABLAEUFE_JE_TAKT; n++) {
        let faellig = null;
        this._fristen.forEach((f, k) => {
          if (f.frist > jetzt) return;
          if (faellig === null || f.frist < faellig.frist || (f.frist === faellig.frist && k < faellig.k)) faellig = { k: k, frist: f.frist };
        });
        if (faellig === null) break;
        const r = this._sim.schritt(this._anlage, this._zustand, { art: 'zeit', k: faellig.k });
        if (r.fehler) {
          // Das Relais steht nicht mehr aus (kann nach einem Schritt von außen nicht vorkommen); die Frist verfällt.
          this._fristen.delete(faellig.k);
          continue;
        }
        // Folgende Zeiten laufen von dem Zeitpunkt, an dem das Relais abgelaufen ist, nicht von dem des Taktes: Ein Takt, der
        // spät kommt, verschiebt die Kette sonst.
        this._nimm(r, faellig.frist);
        geschaltet = true;
        if (this._schwingend) break;
      }
      if (geschaltet) this._melde('schritt');
      else if (this._fristen.size) this._melde('takt');
    }

    zuruecksetze() {
      if (this._gestoppt) return { fehler: 'Die Simulation ist beendet.' };
      const r = this._sim.einschalten(this._anlage, null);
      if (r.fehler) return { fehler: r.fehler };
      this._fristen = new Map();
      this._ausgeloest = [];
      this._kurzschlussAusloeser = [];
      this._kurzschlussNetze = [];
      this._nimm(r, this._jetzt());
      this._melde('schritt');
      return null;
    }

    stoppe() {
      if (this._gestoppt) return;
      this._gestoppt = true;
      if (this._takt && this._taktKennung !== null) this._takt.stoppe(this._taktKennung);
      this._taktKennung = null;
      this._fristen = new Map();
    }
  }

  global.SimSteuerung = SimSteuerung;
})(typeof window !== 'undefined' ? window : globalThis);
