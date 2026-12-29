/*
 * Die eine Zeitbasis einer Simulation (global EditorTeile.Zeitbasis): Laufzeit, Kalenderzeit, Takt und die Schleife der
 * fälligen Ereignisse (docs/adr/0030-eine-zeitbasis.md). Sie kennt weder DOM noch Bauteile; was fällig ist und was dabei
 * geschieht, gibt der Aufrufer hinein. Uhr und Takt lassen sich von außen vorgeben, sodass Tests die Zeit von Hand
 * weiterstellen.
 *
 * Laufzeit (ms seit dem Start) läuft nur vorwärts und treibt alle Zeiten. Kalenderzeit ist Laufzeit plus Versatz; Uhr
 * stellen ändert nur den Versatz, laufende Zeiten laufen also ungestört weiter.
 *
 *   const basis = new EditorTeile.Zeitbasis(optionen);
 *     jetzt       Funktion () → Millisekunden (Vorgabe: Date.now)
 *     takt        { starte(f, ms) → Kennung, stoppe(Kennung) } (Vorgabe: setInterval und clearInterval; null oder fehlen
 *                 diese, gibt es keinen Takt, und der Aufrufer ruft `tick()` selbst)
 *     beginn      Kalenderzeit beim Start in ms (ElektroKalender), Vorgabe 0
 *     naechstes   Funktion () → { frist (Laufzeit in ms), kennung, rang } | null: das früheste ausstehende Ereignis.
 *                 Unter mehreren wählt `Zeitbasis.frueheste`: die kleinste Frist, bei gleicher der kleinste Rang (Zahl oder
 *                 Liste von Zahlen, elementweise verglichen)
 *     fuehreAus   Funktion (kennung, frist): führt das Ereignis aus. `frist` ist der Zeitpunkt, zu dem es als geschehen
 *                 gilt, nicht der des Taktes: Folgezeiten beginnen dort
 *     melde       Funktion (art) nach jedem Takt: 'schritt' (Ereignisse ausgeführt) oder 'takt' (nur die Zeit lief)
 *   basis.laufzeit()            ms seit dem Start
 *   basis.kalender()            Kalenderzeit in ms
 *   basis.versatz()             Kalenderzeit minus Laufzeit
 *   basis.stelleUhr(kalender)   führt erst alles Fällige aus, dann stellt es die Kalenderzeit; die Laufzeit bleibt
 *   basis.holeNach()            führt alles Fällige aus (höchstens 1000 Ereignisse), meldet nichts und sagt, ob etwas
 *                               lief. Wer etwas bedient, ruft es vorher: Das Ergebnis hängt so nie vom Takt ab
 *   basis.tick()                `holeNach` und dann melden (der Takt ruft es)
 *   basis.stoppe()              hält den Takt an; danach tun `holeNach` und `tick` nichts mehr
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

  /** So viele Ereignisse führt ein Takt höchstens aus: Eine Schaltung, die Zeiten ständig neu startet, hält ihn nicht auf. */
  const EREIGNISSE_JE_TAKT = 1000;
  const TAKT_MS = 100;

  function standardTakt() {
    if (typeof global.setInterval !== 'function' || typeof global.clearInterval !== 'function') return null;
    return {
      starte: (f, ms) => global.setInterval(f, ms),
      stoppe: (kennung) => global.clearInterval(kennung),
    };
  }

  function vergleiche(a, b) {
    if (a.frist !== b.frist) return a.frist < b.frist ? -1 : 1;
    const x = [].concat(a.rang);
    const y = [].concat(b.rang);
    for (let i = 0; i < x.length && i < y.length; i++) {
      if (x[i] !== y[i]) return x[i] < y[i] ? -1 : 1;
    }
    return x.length - y.length;
  }

  class Zeitbasis {
    constructor(optionen) {
      const o = optionen || {};
      this._jetzt = typeof o.jetzt === 'function' ? o.jetzt : () => Date.now();
      this._naechstes = o.naechstes;
      this._fuehreAus = o.fuehreAus;
      this._melde = o.melde || (() => {});
      this._laufzeit = 0;
      this._zuletzt = this._jetzt();
      this._versatz = o.beginn || 0;
      this._gestoppt = false;
      this._takt = o.takt === undefined ? standardTakt() : o.takt;
      this._taktKennung = null;
      if (this._takt) this._taktKennung = this._takt.starte(() => this.tick(), TAKT_MS);
    }

    static frueheste(ereignisse) {
      return ereignisse.reduce((beste, e) => (beste === null || vergleiche(e, beste) < 0 ? e : beste), null);
    }

    laufzeit() {
      // Nur Zuwächse zählen: Wird die Uhr des Rechners zurückgestellt, läuft die Laufzeit nicht rückwärts.
      const jetzt = this._jetzt();
      if (jetzt > this._zuletzt) this._laufzeit += jetzt - this._zuletzt;
      this._zuletzt = jetzt;
      return this._laufzeit;
    }

    kalender() {
      return this.laufzeit() + this._versatz;
    }

    versatz() {
      return this._versatz;
    }

    stelleUhr(kalenderMs) {
      this.holeNach();
      this._versatz = kalenderMs - this.laufzeit();
    }

    holeNach() {
      if (this._gestoppt) return false;
      const bis = this.laufzeit();
      let geschaltet = false;
      for (let n = 0; n < EREIGNISSE_JE_TAKT && !this._gestoppt; n++) {
        const e = this._naechstes();
        if (!e || e.frist > bis) break;
        this._fuehreAus(e.kennung, e.frist);
        geschaltet = true;
      }
      return geschaltet;
    }

    tick() {
      if (this._gestoppt) return;
      const geschaltet = this.holeNach();
      if (!this._gestoppt) this._melde(geschaltet ? 'schritt' : 'takt');
    }

    stoppe() {
      if (this._gestoppt) return;
      this._gestoppt = true;
      if (this._takt && this._taktKennung !== null) this._takt.stoppe(this._taktKennung);
      this._taktKennung = null;
    }
  }

  EditorTeile.Zeitbasis = Zeitbasis;
})(typeof window !== 'undefined' ? window : globalThis);
