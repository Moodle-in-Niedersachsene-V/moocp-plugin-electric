/*
 * Rückgängig und Wiederholen für Editor-Modelle (global EditorTeile.Verlauf). Der Verlauf kennt den Zustand
 * des Modells nicht, sondern nur zwei Rückrufe: `momentaufnahme()` liefert den Zustand als Text, `stelleWieder(text)`
 * setzt ihn wieder ein. Wird nach grund.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

  const MAX_VERLAUF = 200;  // so viele Schritte merkt sich „Rückgängig“

  // Eine Momentaufnahme ist ein Text (der JSON-Text des ganzen Zustands). Für Aktionen mit vielen
  // Zwischenschritten (Verschieben) merkt sich die Oberfläche am Anfang `merke()` und ruft am Ende `verbuche(vorher)`.
  class Verlauf {
    constructor(momentaufnahme, stelleWieder) {
      this.momentaufnahme = momentaufnahme;
      this.stelleWieder = stelleWieder;
      this.vergangenheit = [];
      this.zukunft = [];
    }
    merke() { return this.momentaufnahme(); }
    /** Trägt `vorher` als Rückgängig-Schritt ein, falls sich etwas geändert hat. */
    verbuche(vorher) {
      if (vorher === this.momentaufnahme()) return false;
      this.vergangenheit.push(vorher);
      if (this.vergangenheit.length > MAX_VERLAUF) this.vergangenheit.shift();
      this.zukunft = [];
      return true;
    }
    buche(aenderung) {
      const vorher = this.merke();
      const ergebnis = aenderung();
      this.verbuche(vorher);
      return ergebnis;
    }
    /** Vergisst den Verlauf (nach dem Start mit der Ausgangsstellung). */
    vergiss() { this.vergangenheit = []; this.zukunft = []; }
    kannRueckgaengig() { return this.vergangenheit.length > 0; }
    kannWiederholen() { return this.zukunft.length > 0; }
    rueckgaengig() {
      if (!this.vergangenheit.length) return false;
      this.zukunft.push(this.momentaufnahme());
      this.stelleWieder(this.vergangenheit.pop());
      return true;
    }
    wiederholen() {
      if (!this.zukunft.length) return false;
      this.vergangenheit.push(this.momentaufnahme());
      this.stelleWieder(this.zukunft.pop());
      return true;
    }
  }

  EditorTeile.Verlauf = Verlauf;
  Verlauf.MAX_VERLAUF = MAX_VERLAUF;
})(typeof window !== 'undefined' ? window : globalThis);
