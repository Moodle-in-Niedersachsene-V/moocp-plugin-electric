/*
 * Steuerung der Simulation im Stromlaufplan-Editor (global SimSteuerung): hält den Zustand der Anlage, führt Eingriffe der
 * Bedienung und ablaufende Zeiten als Schritte von PlanSim aus und ist die einzige Zeitquelle des Editors. Sie kennt kein
 * DOM; Uhr und Takt lassen sich von außen vorgeben, sodass Tests die Zeit von Hand weiterstellen. Bauteile mit Innenleben
 * haben keine eigenen Zeitgeber: Ihre ausstehenden Ereignisse kommen über dieselbe Schnittstelle (PlanSim.ereignisse) und
 * laufen auf derselben Uhr.
 *
 * Abhängigkeit: kern/plan-sim.js (und damit plan-bibliothek.js) muss vorher geladen sein.
 *
 *   const steuerung = new SimSteuerung(anlage, optionen);   anlage = PlanSim.uebersetze(aufgabe, schaltung) ohne Fehler
 *   optionen (alle freiwillig)
 *     jetzt          Funktion () → Millisekunden (Vorgabe: Date.now)
 *     takt           { starte(f, ms) → Kennung, stoppe(Kennung) } (Vorgabe: setInterval und clearInterval; fehlen sie,
 *                    gibt es keinen Takt, und der Aufrufer ruft `tick()` selbst)
 *     beiAenderung   Funktion (art) nach jeder Änderung: 'schritt' (der Zustand hat sich geändert) oder 'takt' (nur die
 *                    Restzeiten haben sich geändert)
 *   steuerung.zustand()              der Zustand (nach PlanSim.einschalten), nie verändern
 *   steuerung.anzeige()              PlanSim.anzeige des Zustands, dazu `restzeiten` { k: Sekunden }, `ohneZeit` ([k] der
 *                                    Relais, deren Zeit der Plan nicht nennt; sie laufen mit SimSteuerung.STANDARD_ZEIT),
 *                                    `kurzschlussNetze` (die Potentiale aller Knoten, bevor ein Kurzschluss Schutzorgane
 *                                    ausgelöst hat; leer, wenn keines) und `kurzschlussAusloeser` (die Namen der
 *                                    Schutzorgane, die ein Kurzschluss ausgelöst hat und die noch ausgelöst sind; ein von
 *                                    Hand ausgelöstes gehört nicht dazu). `ereignisse` enthält nur Abläufe mit Restzeit: Steht
 *                                    die Anlage still (sie schwingt oder ist zu groß), läuft keine Zeit mehr.
 *   steuerung.restzeiten()           { rest: { k: Sekunden }, ohneZeit: [k] } ohne die Anzeige zu rechnen (für den Takt)
 *   steuerung.schwingt()             Die Anlage kommt nicht zur Ruhe: Sie steht, bis `zuruecksetze` sie neu einschaltet
 *   steuerung.schwingendeNamen()     die Namen der Betriebsmittel, die dabei umschalten
 *   steuerung.schwingtImmer()        beim Schwingen: Sie käme in keinem Verlauf zur Ruhe
 *   steuerung.schwingBedingungen()   worauf es sonst ankommt, als Nebensätze nach „wenn“ (PlanSim.bedingungText); leer, wenn
 *                                    sich das nicht kurz sagen lässt
 *   steuerung.zuGross()              Der letzte Schritt ließ sich nicht durchrechnen (PlanSim.schritt, `zuGross`): Die Anlage
 *                                    steht, bis `zuruecksetze` sie neu einschaltet
 *   steuerung.wettlauf()             die Namen derer, die zuletzt um die Wette geschaltet haben (PlanSim.schritt, `wettlauf`),
 *                                    solange sie so stehen wie danach: Es hätte auch anders ausgehen können. Sonst leer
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
  /** Sekunden für ein Zeitrelais, dessen Zeit weder im Plan noch in der Aufgabe steht. */
  const STANDARD_ZEIT = 5;
  const TAKT_MS = 100;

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
      this._sim = global.PlanSim;
      if (!this._sim) throw new Error('SimSteuerung: PlanSim (kern/plan-sim.js) muss vorher geladen sein.');
      if (anlage && Array.isArray(anlage.fehler) && anlage.fehler.length) {
        throw new Error('SimSteuerung: Die Anlage hat Fehler: ' + anlage.fehler.join(' '));
      }
      this._anlage = anlage;
      this._jetzt = typeof o.jetzt === 'function' ? o.jetzt : () => Date.now();
      this._beiAenderung = typeof o.beiAenderung === 'function' ? o.beiAenderung : null;
      // Je ausstehendem Ablauf (Schlüssel k aus PlanSim.ereignisse): { verzoegerung, frist (ms), ohneZeit }
      this._fristen = new Map();
      this._gestoppt = false;
      this._zustand = null;
      this._schwingend = false;
      this._schwingendNamen = [];
      this._schwingtImmer = false;
      this._schwingBedingungen = [];
      this._zuGross = false;
      // Indizes in `betriebsmittel`: Namen sind nicht eindeutig, wenn ein Kennzeichen fehlt.
      this._ausgeloest = [];
      this._kurzschlussAusloeser = [];
      this._kurzschlussNetze = [];
      this._wettlauf = { einheiten: [], stand: '' };
      this._nimm(this._sim.einschalten(anlage, null), this._jetzt());
      this._takt = o.takt === undefined ? standardTakt() : o.takt;
      this._taktKennung = null;
      if (this._takt) this._taktKennung = this._takt.starte(() => this.tick(), TAKT_MS);
    }

    /** Übernimmt das Ergebnis eines Schrittes; `zeitpunkt` ist die Zeit, zu der der Schritt als geschehen gilt. */
    _nimm(ergebnis, zeitpunkt) {
      if (ergebnis.fehler) throw new Error('SimSteuerung: ' + ergebnis.fehler);
      this._zustand = ergebnis.zustand;
      this._zuGross = ergebnis.zuGross;
      this._schwingend = !ergebnis.stabil && !ergebnis.zuGross;
      this._schwingendNamen = ergebnis.schwingend.slice();
      this._schwingtImmer = ergebnis.immer;
      this._schwingBedingungen = ergebnis.ordnung.map(this._sim.bedingungText);
      this._merkeKurzschluss();
      this._merkeWettlauf(ergebnis.wettlauf);
      this._gleicheFristenAb(zeitpunkt);
    }

    /**
     * Der Wettlauf bleibt gemeldet, bis einer der Beteiligten wieder schaltet: Wer einen Taster antippt, löst mit dem Loslassen
     * gleich den nächsten Schritt aus und sähe die Meldung sonst nie.
     */
    _merkeWettlauf(einheiten) {
      const standVon = (liste) => liste.map((u) => (u.bm !== null
        ? this._zustand.an[this._anlage.betriebsmittel[u.bm].platz]
        : this._zustand.inneres[this._anlage.inneres[u.inneres].id].aus.join(''))).join('|');
      if (einheiten.length) this._wettlauf = { einheiten: einheiten, stand: standVon(einheiten) };
      else if (standVon(this._wettlauf.einheiten) !== this._wettlauf.stand) this._wettlauf = { einheiten: [], stand: '' };
    }

    /** Die Anlage schwingt oder ist zu groß: Es gibt keinen Zustand der Ruhe, von dem ein Schritt ausgehen könnte. */
    _steht() {
      return this._schwingend || this._zuGross;
    }

    /**
     * Merkt, welche Schutzorgane ein Kurzschluss ausgelöst hat: die in einem Schritt mit Kurzschluss neu ausgelösten, bis sie
     * wieder eingeschaltet werden. Was von Hand ausgelöst wurde, war nicht die Folge.
     */
    _merkeKurzschluss() {
      const a = this._sim.anzeige(this._anlage, this._zustand);
      if (a.fehler) throw new Error('SimSteuerung: ' + a.fehler);
      const ausgeloest = this._anlage.ausg.filter((index) => a.betriebsmittel[index].ausgeloest);
      const noch = this._kurzschlussAusloeser.filter((index) => ausgeloest.indexOf(index) >= 0);
      const neu = a.ks ? ausgeloest.filter((index) => this._ausgeloest.indexOf(index) < 0 && noch.indexOf(index) < 0) : [];
      this._kurzschlussAusloeser = noch.concat(neu);
      this._ausgeloest = ausgeloest;
      if (neu.length) this._kurzschlussNetze = this._netzeVorDemAusloesen(neu);
      else if (!this._kurzschlussAusloeser.length) this._kurzschlussNetze = [];
    }

    /**
     * Die Potentiale der Knoten, wie sie waren, bevor die Schutzorgane `indizes` ausgelöst haben: Danach ist der Kurzschluss
     * vorbei, und die Anzeige könnte nicht mehr zeigen, zwischen welchen Leitern er war und über welchen Weg.
     */
    _netzeVorDemAusloesen(indizes) {
      const z = JSON.parse(JSON.stringify(this._zustand));
      indizes.forEach((index) => { z.ausg[this._anlage.betriebsmittel[index].platz] = 0; });
      const vorher = this._sim.anzeige(this._anlage, z);
      return vorher.fehler ? [] : vorher.netze;
    }

    /**
     * Vergleicht die ausstehenden Abläufe mit den bisherigen Fristen: Ein neuer bekommt seine Frist aus der Zeit des
     * Relais, einer, der nicht mehr aussteht, wird verworfen, einer, der weiter aussteht, behält seine Frist.
     */
    _gleicheFristenAb(zeitpunkt) {
      const neu = new Map();
      const offen = this._steht() ? [] : this._sim.ereignisse(this._anlage, this._zustand);
      if (offen.fehler) throw new Error('SimSteuerung: ' + offen.fehler);
      offen.forEach((e) => {
        const alt = this._fristen.get(e.k);
        if (alt && alt.verzoegerung === e.verzoegerung) {
          neu.set(e.k, alt);
          return;
        }
        const ohneZeit = typeof e.zeit !== 'number';
        const sekunden = ohneZeit ? STANDARD_ZEIT : e.zeit;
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
      if (this._zuGross) return { fehler: 'Die Simulation steht still. Mit „Zurücksetzen“ beginnt sie neu.' };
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

    schwingtImmer() {
      return this._schwingtImmer;
    }

    schwingBedingungen() {
      return this._schwingBedingungen.slice();
    }

    zuGross() {
      return this._zuGross;
    }

    wettlauf() {
      return this._wettlauf.einheiten.map((u) => u.name);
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
      a.ohneZeit = z.ohneZeit;
      const namen = this._kurzschlussAusloeser.map((index) => this._anlage.betriebsmittel[index].name);
      a.kurzschlussAusloeser = namen.filter((name, i) => namen.indexOf(name) === i);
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
      if (this._gestoppt || this._steht()) return;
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
        if (r.fehler) throw new Error('SimSteuerung: ' + r.fehler);
        // Folgende Zeiten laufen von dem Zeitpunkt, an dem das Relais abgelaufen ist, nicht von dem des Taktes: Ein Takt, der
        // spät kommt, verschiebt die Kette sonst.
        this._nimm(r, faellig.frist);
        geschaltet = true;
        if (this._steht()) break;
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
      this._wettlauf = { einheiten: [], stand: '' };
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

  SimSteuerung.STANDARD_ZEIT = STANDARD_ZEIT;
  global.SimSteuerung = SimSteuerung;
})(typeof window !== 'undefined' ? window : globalThis);
