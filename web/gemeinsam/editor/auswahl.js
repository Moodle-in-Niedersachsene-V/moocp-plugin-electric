/*
 * Die Auswahl eines Editors (global EditorTeile.Auswahl): eine Menge von Knoten-Ids oder ein anderes einzelnes Ziel,
 * dazu die Regeln für Klick, Umschalt-Klick und Auswahlrahmen. Was ein anderes Ziel ist (etwa eine Leitung), bestimmt der
 * Editor; er setzt es mit `setze`. Wird nach grund.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

  class Auswahl {
    constructor() {
      this.wert = null;      // {art:'knoten', ids:[…]} | ein anderes Ziel des Editors, etwa {art:'leitung', …} | null
    }

    /** Hebt die Auswahl auf. */
    leere() { this.wert = null; }

    /** Setzt ein Ziel, das keine Knotenmenge ist. */
    setze(wert) { this.wert = wert; }

    waehleKnoten(ids) {
      this.wert = ids.length ? { art: 'knoten', ids } : null;
    }

    /** Die gewählten Knoten-Ids (leer, wenn nichts oder etwas anderes gewählt ist). */
    ids() { return this.wert && this.wert.art === 'knoten' ? this.wert.ids : []; }

    enthaelt(id) { return this.ids().includes(id); }

    /** Behält nur die gewählten Knoten, für die `gibtEs(id)` gilt. */
    behalteKnoten(gibtEs) {
      this.waehleKnoten(this.wert.ids.filter(gibtEs));
    }

    /**
     * Klick auf einen Knoten: mit `umschalten` (Umschalt-Taste) kommt er zur Auswahl hinzu oder fällt heraus, sonst
     * bleibt eine Mehrfachauswahl, die ihn enthält, bestehen und alles andere wird zu ihm allein. Gibt die neue Auswahl zurück.
     */
    klick(id, umschalten) {
      const ids = this.ids();
      let neu;
      if (umschalten) neu = ids.includes(id) ? ids.filter((x) => x !== id) : ids.concat(id);
      else neu = ids.includes(id) ? ids : [id];
      this.waehleKnoten(neu);
      return neu;
    }

    /** Beginn eines Auswahlrahmens: mit Umschalt-Taste bleibt die bisherige Auswahl die Grundlage. Gibt diese Grundlage zurück. */
    rahmenBasis(umschalten) {
      return umschalten ? this.ids().slice() : [];
    }

    /** Die Auswahl während des Aufziehens: die Grundlage plus die Treffer im Rahmen. */
    rahmenAuswahl(basis, treffer) {
      this.waehleKnoten(basis.concat(treffer.filter((id) => !basis.includes(id))));
    }
  }

  EditorTeile.Auswahl = Auswahl;
})(typeof window !== 'undefined' ? window : globalThis);
