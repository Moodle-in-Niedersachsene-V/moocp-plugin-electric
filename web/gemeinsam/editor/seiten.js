/*
 * Die Seiten eines Editors (global EditorTeile.Seiten, reine Logik ohne DOM): die eigene Lösung und, wenn die
 * Aufgabe es erlaubt, die Musterlösung. Jede Seite hat ein eigenes Modell mit eigenem Rückgängig-Verlauf. Das Modell
 * muss `ladeFehler(anfang)`, `lade(anfang)`, `vergissVerlauf()`, `strukturSchluessel()`, `schaltung()` und `sperre()`
 * haben. Was nur eine Aufgabenart braucht (etwa das Schaltergedächtnis des Logikeditors), kommt in eine Unterklasse.
 * Wird nach grund.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

  /**
   * `original` einer Seite ist der Aufbau, mit dem sie begann (ohne Positionen): Daran erkennt `veraendert`, ob jemand
   * die Seite angefasst hat. `zuruecksetzen` stellt diesen Anfang wieder her (rückgängig-fähig). Der Editor hängt jeder
   * Seite weitere Felder an (Zoom, Ausschnitt, Rückmeldung). Der Erstellmodus (Entwurf) benutzt dieselbe Klasse: 'eigen'
   * ist dort die Ausgangsstellung, 'muster' die Musterlösung; über `optionen` gibt er eigene Modelle (neuesModell),
   * Titel und Anfänge (anfaenge: {eigen, muster}) mit. Die Seite „Ausprobieren“ des Erstellmodus kommt mit
   * `fuegeHinzu` dazu. `optionen.neuesModell(aufgabe)` ist Pflicht; `optionen.name` steht in der Fehlermeldung.
   * Eine Seite ohne Anfang beginnt mit `optionen.leererAnfang()`, der leeren Schaltung im Format des Editors (Pflicht).
   */
  class Seiten {
    constructor(aufgabe, mitMuster, optionen) {
      const o = optionen || {};
      const titel = o.titel || {};
      const anfang = o.anfaenge || { eigen: aufgabe.ausgangsstellung, muster: aufgabe.musterloesung };
      this.aufgabe = aufgabe;
      this._name = o.name || 'Editor';
      this._neuesModell = o.neuesModell;
      if (typeof o.leererAnfang !== 'function') throw new Error(this._name + ': optionen.leererAnfang (die leere Schaltung) fehlt.');
      this._leererAnfang = o.leererAnfang;
      this.liste = [this._neu('eigen', titel.eigen || 'Eigene Lösung', anfang.eigen)];
      if (mitMuster) this.liste.push(this._neu('muster', titel.muster || 'Musterlösung', anfang.muster));
      this.aktuell = this.liste[0];
      if (o.nurLesen) this.sperre();
    }
    /** Sperrt alle Seiten gegen Änderungen (Lesemodus); Simulation und Ansicht bleiben möglich. */
    sperre() { for (const s of this.liste) s.modell.sperre(); }
    _neu(id, titel, anfang, eigenesModell) {
      const modell = eigenesModell || this._neuesModell(this.aufgabe);
      // Die Aufgabe selbst bringt eine Schaltung mit, die der Editor nie halten darf: Der Fehler liegt bei ihr, nicht bei
      // den Lernenden, und der Editor startet nicht.
      const start = anfang || this._leererAnfang();
      const fehler = modell.ladeFehler(start);
      if (fehler) throw new Error(`${this._name}: „${titel}“ wird nicht geladen: ${fehler}`);
      modell.lade(start);
      modell.vergissVerlauf();
      return { id, titel, modell, anfang: start, original: modell.strukturSchluessel() };
    }
    finde(id) { return this.liste.find((s) => s.id === id) || null; }
    /** Legt eine Seite mit der Schaltung `anfang` an (hinten); `modell` ersetzt das Modell, das neuesModell gäbe. */
    fuegeHinzu(id, titel, anfang, modell) {
      const s = this._neu(id, titel, anfang, modell);
      this.liste.push(s);
      return s;
    }
    wechsle(id) {
      const s = this.finde(id);
      if (!s) return false;
      this.aktuell = s;
      return true;
    }
    veraendert(seite) {
      const s = seite || this.aktuell;
      return s.modell.strukturSchluessel() !== s.original;
    }
    zuruecksetzen(id) {
      const s = this.finde(id);
      if (!s) return false;
      return s.modell.lade(s.anfang);
    }
    /** Kopiert die Schaltung der Seite `von` samt Positionen in die Seite `nach` (ein Rückgängig-Schritt auf `nach`). */
    uebernimm(von, nach) {
      const a = this.finde(von), b = this.finde(nach);
      if (!a || !b || a === b) return false;
      b.modell.lade(JSON.parse(JSON.stringify(a.modell.schaltung())));
      return true;
    }
  }

  EditorTeile.Seiten = Seiten;
})(typeof window !== 'undefined' ? window : globalThis);
