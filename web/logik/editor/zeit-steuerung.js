/*
 * Die Simulation der LOGO! mit Zeit (global LogoZeitSteuerung): Sie verbindet die Zeitfunktionen (kern/logo-zeit.js) mit der
 * einen Zeitbasis (gemeinsam/editor/zeitbasis.js, docs/adr/0030). Kein DOM. Nur Seiten mit Zeitfunktionen laden sie.
 * editor.js benutzt sie statt LogoSim, sobald die Aufgabe Zeitbausteine anbietet; Takt, Ereignisschleife und Uhr kommen
 * aus der Zeitbasis, eine zweite Schleife gibt es nicht.
 *
 *   const s = new LogoZeitSteuerung(netz, optionen);
 *     maske     beim Einschalten betätigte Eingänge (Bit i = Eingang i)
 *     beginn    Kalenderzeit beim Start (ElektroKalender)
 *     keim      Keim des Zufallsgenerators, jedes Einschalten beginnt damit; ohne ihn kommt jedes Mal einer aus der Umgebung
 *     jetzt, takt   wie bei EditorTeile.Zeitbasis
 *     melde     Funktion (art) nach jedem Takt ('schritt' | 'takt')
 *   s.zustand()      { maske, werte, aus, stabil, schwinger } wie bei LogoSim
 *   s.restzeiten()   { Id: ms bis zur nächsten Schwelle }, leer, solange die Schaltung schwingt
 *
 * Vor jeder Bedienung, jedem Zurücksetzen und jedem Stellen der Uhr läuft alles bis dahin Fällige: Das Ergebnis hängt nie
 * vom Takt ab. Ein Beginn oder eine gestellte Uhr genau auf einem Einschaltzeitpunkt gibt den Impuls. Solange die Schaltung schwingt, steht sie (wie ohne Zeit), die
 * Uhr läuft weiter; die nächste Bedienung liest die Schaltuhren neu und gibt für Übersprungenes keinen Impuls.
 */
(function (global) {
  'use strict';

  /** So viele Ereignisse rechnet die Wiedergabe je Schritt höchstens (Grenze des Ablaufs in ElektroZeitablauf). */
  const WIEDERGABE_TAKTE = 10;

  class LogoZeitSteuerung {
    constructor(netz, optionen) {
      const o = optionen || {};
      const Zeitbasis = global.EditorTeile && global.EditorTeile.Zeitbasis;
      if (!global.LogoZeit || !Zeitbasis) {
        throw new Error('LogoZeitSteuerung: LogoZeit (kern/logo-zeit.js) und EditorTeile.Zeitbasis (gemeinsam/editor/zeitbasis.js) müssen vorher geladen sein.');
      }
      this._netz = netz;
      this._keim = o.keim;
      this._versatz = o.beginn || 0;
      this._gestoppt = false;
      // Die Laufzeit beginnt bei 0: Das Einschalten geschieht, bevor die Zeitbasis den Takt startet.
      this._schalteEin(o.maske || 0, 0);
      this._gibImpuls(0);
      this._basis = new Zeitbasis({
        jetzt: o.jetzt,
        takt: o.takt,
        beginn: this._versatz,
        naechstes: () => this._naechstes(),
        fuehreAus: (kennung, frist) => this._fuehreAus(kennung, frist),
        melde: o.melde,
      });
    }

    _signale() {
      return global.LogoSim.signale(this._netz.eingaenge, this._maske);
    }

    _nimm(ergebnis) {
      this._z = ergebnis.zustand;
      this._stabil = ergebnis.stabil;
      this._schwinger = ergebnis.schwinger;
      return ergebnis.stabil;
    }

    _leseUhren(zeit) {
      this._uhrStand = zeit + this._versatz;
      this._uhr = global.LogoZeit.uhren(this._netz, this._uhrStand);
    }

    _schalteEin(maske, zeit) {
      this._maske = maske;
      this._leseUhren(zeit);
      const keim = typeof this._keim === 'number' ? this._keim : Math.floor(Math.random() * 0x100000000);
      this._nimm(global.LogoZeit.einschalten(this._netz, this._signale(), { zeit, uhr: this._uhr, keim }));
    }

    /**
     * Steht die Kalenderzeit genau auf einem Einschaltzeitpunkt, rechnet die Schaltung den Impuls; naechsterSchaltpunkt
     * sucht nur echt danach, deshalb von einer Millisekunde davor.
     */
    _gibImpuls(zeit) {
      const punkt = this._stabil ? global.LogoZeit.naechsterSchaltpunkt(this._netz, this._uhrStand - 1) : null;
      this._rechne(zeit, punkt && punkt.bei === this._uhrStand ? punkt.impuls : null);
    }

    /** Eine Rechenrunde; mit `impuls` (je Schaltuhr 0|1) erst mit dem Impuls, dann ohne. */
    _rechne(zeit, impuls) {
      const rechne = (uhr) => this._nimm(global.LogoZeit.rechne(this._netz, this._z, this._signale(), { zeit, uhr }));
      if (impuls && impuls.includes(1) && !rechne(this._uhr.map((w, i) => w | impuls[i]))) return;
      rechne(this._uhr);
    }

    _naechstes() {
      if (!this._stabil) return null;
      // Gleichzeitig Fälliges: erst die Schaltuhren, dann die Zeitbausteine nach ihrem Platz im Programm.
      const offen = global.LogoZeit.ausstehend(this._netz, this._z).map((a) => ({ frist: a.frist, kennung: { b: a.b }, rang: [1, a.b] }));
      const punkt = global.LogoZeit.naechsterSchaltpunkt(this._netz, this._uhrStand);
      if (punkt) offen.push({ frist: punkt.bei - this._versatz, kennung: { punkt }, rang: [0] });
      return global.EditorTeile.Zeitbasis.frueheste(offen);
    }

    _fuehreAus(kennung, frist) {
      if (kennung.punkt) {
        this._uhrStand = kennung.punkt.bei;
        this._uhr = kennung.punkt.werte;
        this._rechne(frist, kennung.punkt.impuls);
        return;
      }
      this._z = global.LogoZeit.laeuftAb(this._netz, this._z, kennung.b, { zeit: frist }).zustand;
      this._rechne(frist);
    }

    /** Bedient die Schaltung: erst Fälliges, dann `tu(zeit)`, dann, was dadurch sofort fällig wird. */
    _bediene(tu) {
      if (this._gestoppt) return;
      this._basis.holeNach();
      tu(this._basis.laufzeit());
      this._basis.holeNach();
    }

    _setzeMaske(maske) {
      this._bediene((zeit) => {
        if (!this._stabil) this._leseUhren(zeit);
        this._maske = maske;
        this._rechne(zeit);
      });
    }

    /** Eingang i (ab 0) wechselt. */
    kippe(i) {
      this._setzeMaske(this._maske ^ (1 << i));
    }

    /** Die Eingänge `stellen` (ab 0) gemeinsam auf `wert` (1 betätigt). */
    setze(stellen, wert) {
      const bits = stellen.reduce((m, i) => m | (1 << i), 0);
      this._setzeMaske(wert ? this._maske | bits : this._maske & ~bits);
    }

    /** Stellt die Kalenderzeit; laufende Zeiten bleiben. Genau auf einen Einschaltzeitpunkt gestellt, kommt der Impuls. */
    stelleUhr(kalender) {
      this._bediene((zeit) => {
        this._basis.stelleUhr(kalender);
        this._versatz = kalender - zeit;
        this._leseUhren(zeit);
        this._gibImpuls(zeit);
      });
    }

    /** Wie Neueinschalten: alle Eingänge in Ruhe, alle Bausteine neu; die gestellte Uhr bleibt. */
    zuruecksetzen() {
      this._bediene((zeit) => this._schalteEin(0, zeit));
    }

    zustand() {
      const werte = this._z.w;
      return { maske: this._maske, werte, aus: this._netz.ausgaenge.map((a) => werte[a.block]), stabil: this._stabil, schwinger: this._schwinger };
    }

    restzeiten() {
      const rest = {};
      if (!this._stabil) return rest;
      const jetzt = this._basis.laufzeit();
      for (const a of global.LogoZeit.ausstehend(this._netz, this._z)) rest[a.kennung] = Math.max(0, a.frist - jetzt);
      return rest;
    }

    kalender() {
      return this._basis.kalender();
    }

    /** Führt alles Fällige aus und meldet (im Betrieb ruft das der Takt). */
    tick() {
      this._basis.tick();
    }

    /** Hält den Takt an; danach ändert sich nichts mehr. */
    stoppe() {
      if (this._gestoppt) return;
      this._gestoppt = true;
      this._basis.stoppe();
    }

    /**
     * Die Zustände eines Gegenbeispiels mit Zeitpunkten ({ bei (s), uhr, text, ein, aus, stellen } wie von
     * ElektroZeitablauf.pruefe), einer je Eintrag, mit `rest` (wie restzeiten) und `uhr` (Kalenderzeit oder null). Die
     * Zeit läuft dabei nur von Eintrag zu Eintrag; der erste ist das Einschalten.
     * @param namen LogoSim.namensraum(aufgabe): Name eines Eingangs → { art: 'e', i }
     */
    static spiele(netz, spur, namen, keim) {
      const stellen = (liste) => (liste || []).map((n) => namen.get(n)).filter((v) => v && v.art === 'e').map((v) => v.i);
      let jetzt = 0;
      const erster = spur[0];
      const s = new LogoZeitSteuerung(netz, {
        maske: stellen(erster.ein).reduce((m, i) => m | (1 << i), 0),
        beginn: erster.uhr === null || erster.uhr === undefined ? 0 : erster.uhr,
        keim: keim === undefined ? 1 : keim,
        jetzt: () => jetzt,
        takt: null,
      });
      const holeAuf = () => {
        for (let n = 0; n < WIEDERGABE_TAKTE && s._basis.holeNach(); n++);
      };
      const zustaende = spur.map((e, k) => {
        jetzt = Math.round(e.bei * 1000);
        holeAuf();
        if (k > 0) {
          if (e.stellen !== null && e.stellen !== undefined) s.stelleUhr(e.stellen);
          const ein = stellen(e.ein), aus = stellen(e.aus);
          if (ein.length) s.setze(ein, 1);
          if (aus.length) s.setze(aus, 0);
        }
        holeAuf();
        return Object.assign(s.zustand(), { rest: s.restzeiten(), uhr: e.uhr === undefined ? null : e.uhr });
      });
      s.stoppe();
      return zustaende;
    }
  }

  global.LogoZeitSteuerung = LogoZeitSteuerung;
})(typeof window !== 'undefined' ? window : globalThis);
