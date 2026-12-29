/*
 * Steuerung der Simulation im Stromlaufplan-Editor (global SimSteuerung): hält den Zustand der Anlage und führt Eingriffe der
 * Bedienung und ablaufende Zeiten als Schritte von PlanSim aus. Die Zeit liefert die Zeitbasis (EditorTeile.Zeitbasis), die
 * einzige Zeitquelle des Editors. Sie kennt kein DOM; Uhr und Takt lassen sich von außen vorgeben, sodass Tests die Zeit
 * von Hand weiterstellen. Bauteile mit Innenleben haben keine eigenen Zeitgeber: Ihre ausstehenden Ereignisse kommen über
 * dieselbe Schnittstelle (PlanSim.ereignisse) und laufen auf derselben Uhr. Gleichzeitig Fälliges läuft nacheinander:
 * Schaltpunkte der Schaltuhren, Relais, Zeitbausteine. Vor jeder Bedienung, jedem Zurücksetzen und jedem Stellen der Uhr
 * läuft alles bis dahin Fällige ab; das Ergebnis hängt so nie vom Takt ab. Dabei steht die Zeit: Das Fällige und die
 * Bedienung gelten zum selben Zeitpunkt. Fristen sind ganze Millisekunden.
 *
 * Abhängigkeit: kern/plan-sim.js (und damit plan-bibliothek.js) und gemeinsam/editor/zeitbasis.js müssen vorher geladen sein.
 *
 *   const steuerung = new SimSteuerung(anlage, optionen);   anlage = PlanSim.uebersetze(aufgabe, schaltung) ohne Fehler
 *   optionen (alle freiwillig)
 *     jetzt, takt    Uhr und Takt, wie bei EditorTeile.Zeitbasis
 *     beginn         Kalenderzeit beim Start (ElektroKalender), Vorgabe: die Ortszeit des Rechners
 *     keim           Keim des Zufallsgenerators, Vorgabe: zufällig
 *     beiAenderung   Funktion (art) nach jeder Änderung: 'schritt' (der Zustand hat sich geändert) oder 'takt' (nur die
 *                    Restzeiten haben sich geändert). 'takt' kommt, solange eine Zeit läuft, und mit einer LOGO! in jedem
 *                    Takt, auch wenn die Anlage steht: Die Uhr der Simulation läuft weiter
 *   steuerung.zustand()              der Zustand (nach PlanSim.einschalten), nie verändern
 *   steuerung.anzeige()              PlanSim.anzeige des Zustands, dazu `restzeiten` { k: Sekunden }, `ohneZeit` ([k] der
 *                                    Relais, deren Zeit der Plan nicht nennt; sie laufen mit SimSteuerung.STANDARD_ZEIT),
 *                                    `kurzschlussNetze` (die Potentiale aller Knoten, bevor ein Kurzschluss Schutzorgane
 *                                    ausgelöst hat; leer, wenn keines) und `kurzschlussAusloeser` (die Namen der
 *                                    Schutzorgane, die ein Kurzschluss ausgelöst hat und die noch ausgelöst sind; ein von
 *                                    Hand ausgelöstes gehört nicht dazu). `ereignisse` enthält nur Abläufe mit Restzeit: Steht
 *                                    die Anlage still (sie schwingt oder ist zu groß), läuft keine Zeit mehr. Bei einer
 *                                    Anlage mit Zeit außerdem `innenZeiten` (wie `innen` bei `restzeiten`).
 *   steuerung.restzeiten()           { rest: { k: Sekunden }, ohneZeit: [k], innen: [{ id (Bauteil), c, b, kennung
 *                                    (Baustein), was, rest (Sekunden) }] } ohne die Anzeige zu rechnen (für den Takt)
 *   steuerung.kalender()             die Kalenderzeit in ms (ElektroKalender)
 *   steuerung.stelleUhr(kalender)    stellt die Kalenderzeit; laufende Zeiten bleiben, nur die Schaltuhren reagieren sofort
 *                                    (ein Impuls nur, wenn genau sein Zeitpunkt gestellt wird). Gibt { fehler } oder null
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
 * gestoppt ist, sonst null. `zuruecksetze` behält die gestellte Uhr.
 */
(function (global) {
  'use strict';

  /** Sekunden für ein Zeitrelais, dessen Zeit weder im Plan noch in der Aufgabe steht. */
  const STANDARD_ZEIT = 5;
  /** Ränge gleichzeitig fälliger Ereignisse. */
  const RANG_UHR = 0;
  const RANG_RELAIS = 1;
  const RANG_BAUSTEIN = 2;

  class SimSteuerung {
    constructor(anlage, optionen) {
      const o = optionen || {};
      this._sim = global.PlanSim;
      if (!this._sim) throw new Error('SimSteuerung: PlanSim (kern/plan-sim.js) muss vorher geladen sein.');
      if (anlage && Array.isArray(anlage.fehler) && anlage.fehler.length) {
        throw new Error('SimSteuerung: Die Anlage hat Fehler: ' + anlage.fehler.join(' '));
      }
      const Zeitbasis = global.EditorTeile && global.EditorTeile.Zeitbasis;
      if (!Zeitbasis) throw new Error('SimSteuerung: EditorTeile.Zeitbasis (gemeinsam/editor/zeitbasis.js) muss vorher geladen sein.');
      this._anlage = anlage;
      this._beiAenderung = typeof o.beiAenderung === 'function' ? o.beiAenderung : null;
      // Je ausstehendem Ablauf (Schlüssel k aus PlanSim.ereignisse): { verzoegerung, frist (ms), ohneZeit }
      this._fristen = new Map();
      this._gestoppt = false;
      this._quelle = typeof o.jetzt === 'function' ? o.jetzt : () => Date.now();
      // Während einer Bedienung steht die Zeit auf diesem Wert, sonst null.
      this._fest = null;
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
      this._innen = [];
      this._mitZeit = anlage.inneres.some((c) => c.zeit === true);
      const kalender = global.ElektroKalender;
      const beginn = typeof o.beginn === 'number' ? o.beginn : kalender ? kalender.vonOrtszeit(new Date()) : 0;
      this._keim = typeof o.keim === 'number' ? o.keim : Math.floor(Math.random() * 4294967296);
      // Bis zu dieser Kalenderzeit sind die Schaltpunkte der Uhren abgearbeitet.
      this._uhrBis = beginn;
      // Die Laufzeit beginnt bei 0: Das Einschalten geschieht, bevor die Zeitbasis den Takt startet.
      this._nimm(this._sim.einschalten(anlage, this._start(0, beginn)), 0);
      // Beginnt die Simulation genau auf einer Einschaltzeit, gibt eine Schaltuhr mit Impulsausgang ihren Impuls.
      if (this._mitZeit) {
        const p = this._punktAuf(beginn);
        if (p !== null && Object.keys(p.impuls).some((id) => p.impuls[id].indexOf(1) >= 0)) this._gibUhr(p.werte, p.impuls, 0);
      }
      this._basis = new Zeitbasis({
        jetzt: () => (this._fest === null ? this._quelle() : this._fest),
        takt: o.takt,
        beginn: beginn,
        naechstes: () => this._naechstes(),
        fuehreAus: (ereignis, frist) => this._laufeAb(ereignis, frist),
        // Ohne laufende Zeit und ohne LOGO! (deren Uhr in der Anzeige steht) ändert ein Takt nichts an der Anzeige.
        melde: (art) => { if (art === 'schritt' || this._fristen.size || anlage.inneres.length) this._melde(art); },
      });
    }

    _start(zeit, kalenderMs) {
      if (!this._mitZeit) return null;
      return { umwelt: { zeit: zeit, keim: this._keim, uhr: this._pruefe(this._sim.uhren(this._anlage, kalenderMs)) } };
    }

    /** Führt `tu` zu einem einzigen Zeitpunkt aus: Sonst liefe die Uhr zwischen dem Fälligen und der Bedienung weiter. */
    _zuEinemZeitpunkt(tu) {
      if (this._fest !== null) return tu();
      this._fest = this._quelle();
      try {
        return tu();
      } finally {
        this._fest = null;
      }
    }

    _pruefe(wert) {
      if (wert && wert.fehler) throw new Error('SimSteuerung: ' + wert.fehler);
      return wert;
    }

    /** Übernimmt das Ergebnis eines Schrittes; `zeitpunkt` ist die Zeit, zu der der Schritt als geschehen gilt. */
    _nimm(ergebnis, zeitpunkt) {
      this._pruefe(ergebnis);
      // Während eines Impulses kann eine Zeit abbrechen und neu beginnen.
      if (ergebnis.zwischen) {
        this._zustand = ergebnis.zwischen;
        this._schwingend = false;
        this._zuGross = false;
        this._gleicheFristenAb(zeitpunkt);
      }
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
      const offen = this._steht() ? [] : this._pruefe(this._sim.ereignisse(this._anlage, this._zustand));
      this._innen = offen.filter((e) => e.art === 'innen');
      offen.filter((e) => e.art === 'zeit').forEach((e) => {
        const alt = this._fristen.get(e.k);
        if (alt && alt.verzoegerung === e.verzoegerung) {
          neu.set(e.k, alt);
          return;
        }
        const ohneZeit = typeof e.zeit !== 'number';
        const sekunden = ohneZeit ? STANDARD_ZEIT : e.zeit;
        // 4,03 s · 1000 ist etwas mehr als 4030: Ohne Runden wäre ein Zeitbaustein mit 4030 ms zuerst dran.
        neu.set(e.k, { verzoegerung: e.verzoegerung, frist: zeitpunkt + Math.round(sekunden * 1000), ohneZeit: ohneZeit });
      });
      this._fristen = neu;
    }

    _melde(art) {
      if (this._beiAenderung) this._beiAenderung(art);
    }

    /** Führt aus, was fällig ist: Eine Bedienung zum selben Zeitpunkt geschieht danach. */
    _holeNach() {
      if (this._basis.holeNach()) this._melde('schritt');
    }

    /** Der Schaltpunkt der Uhren genau zu `kalenderMs`, sonst null. */
    _punktAuf(kalenderMs) {
      const p = this._pruefe(this._sim.naechsterSchaltpunkt(this._anlage, kalenderMs - 1));
      return p !== null && p.bei === kalenderMs ? p : null;
    }

    _gibUhr(werte, impuls, zeitpunkt) {
      if (this._steht()) return;
      const uhr = { art: 'uhr', werte: werte, impuls: impuls, zeitpunkt: zeitpunkt };
      this._nimm(this._sim.schritt(this._anlage, this._zustand, uhr), zeitpunkt);
    }

    _fuehreAus(ereignis) {
      if (this._gestoppt) return { fehler: 'Die Simulation ist beendet.' };
      if (this._schwingend) return { fehler: 'Die Schaltung schwingt. Mit „Zurücksetzen“ beginnt die Simulation neu.' };
      if (this._zuGross) return { fehler: 'Die Simulation steht still. Mit „Zurücksetzen“ beginnt sie neu.' };
      const zeitpunkt = this._basis.laufzeit();
      const r = this._sim.schritt(this._anlage, this._zustand, Object.assign({ zeitpunkt: zeitpunkt }, ereignis));
      if (r.fehler) return { fehler: r.fehler };
      this._nimm(r, zeitpunkt);
      this._melde('schritt');
      return null;
    }

    _naechstes() {
      if (this._steht()) return null;
      const offen = [];
      this._fristen.forEach((f, k) => offen.push({ frist: f.frist, kennung: { art: 'zeit', k: k }, rang: [RANG_RELAIS, k] }));
      this._innen.forEach((e, n) => offen.push({ frist: e.frist, kennung: e, rang: [RANG_BAUSTEIN, n] }));
      if (this._mitZeit) {
        const p = this._pruefe(this._sim.naechsterSchaltpunkt(this._anlage, this._uhrBis));
        if (p !== null) {
          const uhr = { art: 'uhr', werte: p.werte, impuls: p.impuls, bei: p.bei };
          offen.push({ frist: p.bei - this._basis.versatz(), kennung: uhr, rang: [RANG_UHR] });
        }
      }
      return global.EditorTeile.Zeitbasis.frueheste(offen);
    }

    _laufeAb(ereignis, frist) {
      if (ereignis.art === 'uhr') this._uhrBis = ereignis.bei;
      // Folgende Zeiten laufen von dem Zeitpunkt, an dem das Ereignis fällig war, nicht von dem des Taktes: Ein Takt, der
      // spät kommt, verschiebt die Kette sonst.
      this._nimm(this._sim.schritt(this._anlage, this._zustand, Object.assign({}, ereignis, { zeitpunkt: frist })), frist);
    }

    kalender() {
      return this._basis.kalender();
    }

    stelleUhr(kalenderMs) {
      return this._zuEinemZeitpunkt(() => this._stelleUhr(kalenderMs));
    }

    _stelleUhr(kalenderMs) {
      if (this._gestoppt) return { fehler: 'Die Simulation ist beendet.' };
      const kalender = global.ElektroKalender;
      if (!Number.isInteger(kalenderMs) || (kalender && (kalenderMs < kalender.MIN || kalenderMs > kalender.MAX))) {
        return { fehler: 'Die Uhr lässt sich nur von 2000 bis 2099 stellen.' };
      }
      this._holeNach();
      this._basis.stelleUhr(kalenderMs);
      this._uhrBis = kalenderMs;
      if (this._mitZeit) {
        // Ein Impuls kommt nur, wenn genau sein Zeitpunkt eingestellt wird.
        const p = this._punktAuf(kalenderMs);
        const werte = this._pruefe(this._sim.uhren(this._anlage, kalenderMs));
        this._gibUhr(werte, p !== null ? p.impuls : {}, this._basis.laufzeit());
      }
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
      const sekundenBis = (frist) => Math.max(0, frist - this._basis.laufzeit()) / 1000;
      this._fristen.forEach((f, k) => {
        rest[k] = sekundenBis(f.frist);
        if (f.ohneZeit) ohneZeit.push(k);
      });
      const innen = this._innen.map((e) => ({ id: e.id, c: e.c, b: e.b, kennung: e.kennung, was: e.was, rest: sekundenBis(e.frist) }));
      return { rest: rest, ohneZeit: ohneZeit, innen: innen };
    }

    anzeige() {
      const a = this._sim.anzeige(this._anlage, this._zustand);
      if (a.fehler) throw new Error('SimSteuerung: ' + a.fehler);
      const z = this.restzeiten();
      a.restzeiten = z.rest;
      a.ereignisse = a.ereignisse.filter((e) => z.rest[e.k] !== undefined);
      a.ohneZeit = z.ohneZeit;
      if (this._mitZeit) a.innenZeiten = z.innen;
      const namen = this._kurzschlussAusloeser.map((index) => this._anlage.betriebsmittel[index].name);
      a.kurzschlussAusloeser = namen.filter((name, i) => namen.indexOf(name) === i);
      a.kurzschlussNetze = this._kurzschlussNetze.map((potentiale) => potentiale.slice());
      return a;
    }

    kippe(liste, i) {
      return this._zuEinemZeitpunkt(() => {
        this._holeNach();
        return this._fuehreAus({ art: 'eingang', liste: liste, i: i });
      });
    }

    setze(liste, i, wert) {
      return this._zuEinemZeitpunkt(() => {
        this._holeNach();
        const feld = this._zustand && this._zustand[liste];
        if (!Array.isArray(feld) || i < 0 || i >= feld.length) return this.kippe(liste, i);
        return (feld[i] ? 1 : 0) === (wert ? 1 : 0) ? null : this.kippe(liste, i);
      });
    }

    tick() {
      this._basis.tick();
    }

    zuruecksetze() {
      return this._zuEinemZeitpunkt(() => this._zuruecksetze());
    }

    _zuruecksetze() {
      if (this._gestoppt) return { fehler: 'Die Simulation ist beendet.' };
      this._holeNach();
      const zeitpunkt = this._basis.laufzeit();
      const kalenderMs = zeitpunkt + this._basis.versatz();
      const r = this._sim.einschalten(this._anlage, this._start(zeitpunkt, kalenderMs));
      if (r.fehler) return { fehler: r.fehler };
      // Steht die Anlage, sind seit dem Stillstand Schaltpunkte liegen geblieben; sonst hat `holeNach` alle ausgeführt.
      if (this._steht()) this._uhrBis = kalenderMs;
      this._fristen = new Map();
      this._ausgeloest = [];
      this._kurzschlussAusloeser = [];
      this._kurzschlussNetze = [];
      this._wettlauf = { einheiten: [], stand: '' };
      this._nimm(r, zeitpunkt);
      this._melde('schritt');
      return null;
    }

    stoppe() {
      if (this._gestoppt) return;
      this._gestoppt = true;
      this._basis.stoppe();
      this._fristen = new Map();
      this._innen = [];
    }
  }

  SimSteuerung.STANDARD_ZEIT = STANDARD_ZEIT;
  global.SimSteuerung = SimSteuerung;
})(typeof window !== 'undefined' ? window : globalThis);
