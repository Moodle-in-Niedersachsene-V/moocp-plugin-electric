/*
 * Simulation des Stromlaufplans: liest eine Schaltung, bildet Netze, wertet Stellungen aus und schwingt ein.
 * Dieser Stand kann lesen, Netze bilden und den Plan in eine Anlage übersetzen.
 *
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanSim; dort muss
 * kern/plan-bibliothek.js vorher geladen sein). Rein und deterministisch: keine Uhr, kein Zufall, kein DOM.
 *
 *   lies(schaltung) → { fehler, bauteile, leitungen, strompfade }
 *       Die Schaltung mit Vorgabewerten (dreh 0, bmk leer, anschluesse und lage leer; unbekannte Felder bleiben
 *       unverändert) und die Fehler, die ohne Netzbildung erkennbar sind, als Sätze für Lehrkräfte und Lernende.
 *       Eine Schaltung mit Fehlern bekommt keine Punkte. Bei Fehlern enthalten die Listen, was sich lesen ließ.
 *   netze(schaltung) → { anzahl, anschluss, leitung, schiene, leiter }
 *       Die elektrischen Netze nach der einen Verbindungsregel (Architektur 1.1). Netznummern 0 bis anzahl-1, vergeben
 *       in der Reihenfolge der sortierten Schlüssel, also unabhängig von der Reihenfolge der Eingabe.
 *         anschluss  { '<bauteilId>.<anschluss>': Netz }
 *         leitung    { '<leitungsId>': Netz }
 *         schiene    { '<schienenId>': Netz }
 *         leiter     je Netz die Leiter der Schienen darin, sortiert (zum Beispiel ['L1'], oder ['L1', 'N'] im Kurzschluss)
 *   uebersetze(aufgabe, schaltung, fremde) → anlage
 *       Betriebsmittel (Symbole mit gleichem Kennzeichen), Abgleich mit der Aufgabe und Netze je Anschluss; die
 *       Form der Anlage steht an der Funktion.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik(require('./plan-bibliothek.js'));
  else wurzel.PlanSim = fabrik(wurzel.PlanBibliothek);
})(typeof self !== 'undefined' ? self : this, function (PlanBibliothek) {
  'use strict';

  if (!PlanBibliothek) throw new Error('PlanSim: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');

  const RASTER = PlanBibliothek.RASTER;

  // ------------------------------------------------------------------
  // Lesen und Prüfen
  // ------------------------------------------------------------------
  function istObjekt(v) {
    return v !== null && typeof v === 'object' && !Array.isArray(v);
  }

  function aufRaster(v) {
    return Number.isInteger(v) && v % RASTER === 0;
  }

  function keinKennungsText(id) {
    return typeof id !== 'string' || id === '';
  }

  /** Wie ein Bauteil in Meldungen heißt: sein Kennzeichen, sonst Typname und Kennung. */
  function bauteilName(b, nr) {
    const e = PlanBibliothek.eintrag(b.typ);
    const art = e ? e.name : 'Bauteil';
    const bmk = typeof b.bmk === 'string' ? b.bmk.trim() : '';
    if (bmk) return bmk + ' (' + art + ')';
    if (typeof b.id === 'string' && b.id !== '') return art + ' ' + b.id;
    return 'Bauteil Nr. ' + nr;
  }

  function leitungName(l, nr) {
    return typeof l.id === 'string' && l.id !== '' ? 'Leitung ' + l.id : 'Leitung Nr. ' + nr;
  }

  function punktText(p) {
    return '(' + p[0] + ', ' + p[1] + ')';
  }

  function pruefeBauteil(b, nr, fehler) {
    const name = bauteilName(b, nr);
    const e = PlanBibliothek.eintrag(b.typ);
    if (!e) fehler.push(name + ': Den Bauteiltyp „' + b.typ + '“ gibt es nicht.');
    if (!aufRaster(b.x) || !aufRaster(b.y)) {
      fehler.push(name + ': Die Lage muss aus ganzen Zahlen auf dem Raster von ' + RASTER + ' Pixeln bestehen.');
    }
    if (b.dreh !== undefined && PlanBibliothek.DREHUNGEN.indexOf(b.dreh) < 0) {
      fehler.push(name + ': Die Drehung muss 0, 90, 180 oder 270 Grad betragen.');
    }
    if (b.bmk !== undefined && typeof b.bmk !== 'string') fehler.push(name + ': Das Kennzeichen muss ein Text sein.');
    if (b.text !== undefined && typeof b.text !== 'string') fehler.push(name + ': Der Text muss ein Text sein.');
    if (b.anschluesse !== undefined) {
      if (!istObjekt(b.anschluesse)) {
        fehler.push(name + ': Die Anschlussbezeichnungen müssen als Liste von Anschluss und Bezeichnung angegeben werden.');
      } else if (Object.keys(b.anschluesse).some((k) => typeof b.anschluesse[k] !== 'string')) {
        fehler.push(name + ': Jede Anschlussbezeichnung muss ein Text sein.');
      }
    }
    if (b.lage !== undefined && !istObjekt(b.lage)) {
      fehler.push(name + ': Die Verschiebung der Beschriftungen muss als Liste angegeben werden.');
    }
    if (e && e.typ === 'schiene') {
      if (PlanBibliothek.LEITER.indexOf(b.leiter) < 0) {
        fehler.push(name + ': Der Leiter muss L1, L2, L3, N oder PE sein.');
      }
      if (!aufRaster(b.laenge) || b.laenge <= 0) {
        fehler.push(name + ': Die Länge muss eine positive ganze Zahl auf dem Raster von ' + RASTER + ' Pixeln sein.');
      }
    }
    if (b.zeit !== undefined && e) {
      if (e.rolle !== 'spule' || e.verzoegerung === null) {
        fehler.push(name + ': Eine Zeit gibt es nur bei einer verzögerten Spule.');
      } else if (typeof b.zeit !== 'number' || !isFinite(b.zeit) || b.zeit <= 0) {
        fehler.push(name + ': Die Zeit muss eine Zahl größer als 0 sein (Sekunden).');
      }
    }
  }

  function pruefePunkte(l, name, fehler) {
    if (!Array.isArray(l.punkte) || l.punkte.length < 2) {
      fehler.push(name + ': Eine Leitung braucht mindestens zwei Punkte.');
      return;
    }
    let heil = true;
    l.punkte.forEach((p, i) => {
      if (!Array.isArray(p) || p.length !== 2 || !Number.isInteger(p[0]) || !Number.isInteger(p[1])) {
        fehler.push(name + ': Punkt Nr. ' + (i + 1) + ' muss aus zwei ganzen Zahlen bestehen.');
        heil = false;
      } else if (!aufRaster(p[0]) || !aufRaster(p[1])) {
        fehler.push(name + ': Der Punkt ' + punktText(p) + ' liegt nicht auf dem Raster von ' + RASTER + ' Pixeln.');
      }
    });
    if (!heil) return;
    for (let i = 1; i < l.punkte.length; i++) {
      const a = l.punkte[i - 1];
      const b = l.punkte[i];
      if (a[0] !== b[0] && a[1] !== b[1]) {
        fehler.push(
          name + ': Die Leitung verläuft schräg von ' + punktText(a) + ' nach ' + punktText(b) +
            '; erlaubt sind nur waagerechte und senkrechte Stücke.'
        );
      }
    }
  }

  const ENDE_SYNTAX = /^[^.\s]+(\.[^.\s]+)?$/;

  /** Prüft ein Ende `von` oder `nach` einer Leitung: Bauteil.Anschluss, eine Schiene oder eine Leitung. */
  function pruefeEnde(wert, seite, name, bauteileNachId, leitungenNachId, fehler) {
    if (typeof wert !== 'string' || !ENDE_SYNTAX.test(wert)) {
      fehler.push(
        name + ': Der ' + seite + ' der Leitung ist nicht lesbar. Erwartet wird „Bauteil.Anschluss“, der Name einer ' +
          'Schiene oder der Name einer Leitung.'
      );
      return;
    }
    const punkt = wert.indexOf('.');
    if (punkt < 0) {
      const b = bauteileNachId.get(wert);
      if (b) {
        if (b.typ !== 'schiene') {
          fehler.push(
            name + ': Der ' + seite + ' „' + wert + '“ ist keine Schiene; ein Bauteil wird mit seinem Anschluss ' +
              'angegeben, zum Beispiel „' + wert + '.o“.'
          );
        }
      } else if (!leitungenNachId.has(wert)) {
        fehler.push(name + ': Der ' + seite + ' „' + wert + '“ ist weder ein Bauteil noch eine Leitung des Plans.');
      }
      return;
    }
    const id = wert.slice(0, punkt);
    const anschluss = wert.slice(punkt + 1);
    const b = bauteileNachId.get(id);
    if (!b) {
      fehler.push(name + ': Der ' + seite + ' „' + wert + '“ nennt das Bauteil „' + id + '“, das es im Plan nicht gibt.');
      return;
    }
    const e = PlanBibliothek.eintrag(b.typ);
    if (!e) return;
    if (!e.anschluesse.some((a) => a.key === anschluss)) {
      const vorhanden = e.anschluesse.map((a) => a.key).join(', ');
      fehler.push(
        name + ': Das Bauteil ' + bauteilName(b, 0) + ' hat keinen Anschluss „' + anschluss + '“' +
          (vorhanden ? ' (vorhanden: ' + vorhanden + ').' : '.')
      );
    }
  }

  function pruefeStrompfade(liste, fehler) {
    const aus = [];
    liste.forEach((s, i) => {
      if (!istObjekt(s)) {
        fehler.push('Strompfadnummer Nr. ' + (i + 1) + ': Es fehlen die Lage x und die Nummer.');
        return;
      }
      if (typeof s.x !== 'number' || !isFinite(s.x) || typeof s.nr !== 'string') {
        fehler.push('Strompfadnummer Nr. ' + (i + 1) + ': Die Lage x muss eine Zahl und die Nummer ein Text sein.');
      }
      aus.push(Object.assign({}, s));
    });
    return aus;
  }

  function normalisiere(b) {
    const n = Object.assign({}, b);
    if (n.dreh === undefined) n.dreh = 0;
    if (n.bmk === undefined) n.bmk = '';
    if (n.anschluesse === undefined) n.anschluesse = {};
    if (n.lage === undefined) n.lage = {};
    return n;
  }

  function lies(schaltung) {
    const fehler = [];
    const ergebnis = { fehler: fehler, bauteile: [], leitungen: [], strompfade: [] };
    if (!istObjekt(schaltung)) {
      fehler.push('Die Schaltung muss ein Objekt mit den Listen „bauteile“ und „leitungen“ sein.');
      return ergebnis;
    }
    if (!Array.isArray(schaltung.bauteile)) fehler.push('Der Schaltung fehlt die Liste „bauteile“.');
    if (!Array.isArray(schaltung.leitungen)) fehler.push('Der Schaltung fehlt die Liste „leitungen“.');
    if (schaltung.strompfade !== undefined && !Array.isArray(schaltung.strompfade)) {
      fehler.push('Die Liste „strompfade“ der Schaltung ist keine Liste.');
    }
    const rohBauteile = Array.isArray(schaltung.bauteile) ? schaltung.bauteile : [];
    const rohLeitungen = Array.isArray(schaltung.leitungen) ? schaltung.leitungen : [];

    // Kennungen gelten über Bauteile und Leitungen hinweg; bei doppelter Kennung gilt für Verweise die erste.
    const bauteileNachId = new Map();
    const leitungenNachId = new Map();
    const gesehen = new Set();
    const merke = (id) => {
      if (gesehen.has(id)) fehler.push('Die Kennung „' + id + '“ kommt mehrfach vor.');
      gesehen.add(id);
    };

    rohBauteile.forEach((b, i) => {
      const nr = i + 1;
      if (!istObjekt(b)) {
        fehler.push('Bauteil Nr. ' + nr + ' ist kein gültiger Eintrag.');
        return;
      }
      const n = normalisiere(b);
      ergebnis.bauteile.push(n);
      if (keinKennungsText(b.id)) fehler.push(bauteilName(b, nr) + ': Es fehlt die Kennung (id).');
      else {
        merke(b.id);
        if (!bauteileNachId.has(b.id)) bauteileNachId.set(b.id, n);
      }
      pruefeBauteil(n, nr, fehler);
    });

    rohLeitungen.forEach((l, i) => {
      const nr = i + 1;
      if (!istObjekt(l)) {
        fehler.push('Leitung Nr. ' + nr + ' ist kein gültiger Eintrag.');
        return;
      }
      const n = Object.assign({}, l);
      ergebnis.leitungen.push(n);
      if (keinKennungsText(l.id)) fehler.push(leitungName(l, nr) + ': Es fehlt die Kennung (id).');
      else {
        merke(l.id);
        if (!leitungenNachId.has(l.id)) leitungenNachId.set(l.id, n);
      }
    });

    // Die Enden werden erst geprüft, wenn alle Kennungen bekannt sind: Eine Leitung darf auf später genannte zeigen.
    ergebnis.leitungen.forEach((l, i) => {
      const name = leitungName(l, i + 1);
      if (l.punkte !== undefined) pruefePunkte(l, name, fehler);
      else if (l.von === undefined || l.nach === undefined) {
        fehler.push(name + ': Eine Leitung braucht entweder Punkte oder Anfang und Ende (von und nach).');
      }
      if (l.von !== undefined) pruefeEnde(l.von, 'Anfang', name, bauteileNachId, leitungenNachId, fehler);
      if (l.nach !== undefined) pruefeEnde(l.nach, 'Ende', name, bauteileNachId, leitungenNachId, fehler);
    });

    if (Array.isArray(schaltung.strompfade)) ergebnis.strompfade = pruefeStrompfade(schaltung.strompfade, fehler);
    return ergebnis;
  }

  // ------------------------------------------------------------------
  // Netzbildung
  // ------------------------------------------------------------------
  function vergleiche(a, b) {
    return a < b ? -1 : a > b ? 1 : 0;
  }

  function anschlussSchluessel(id, key) {
    return 'A:' + id + '.' + key;
  }

  function leitungSchluessel(id) {
    return 'L:' + id;
  }

  function schieneSchluessel(id) {
    return 'S:' + id;
  }

  function istPunkt(p) {
    return Array.isArray(p) && p.length === 2 && Number.isInteger(p[0]) && Number.isInteger(p[1]);
  }

  function streckeVon(a, b, schluessel) {
    return {
      x1: Math.min(a[0], b[0]),
      y1: Math.min(a[1], b[1]),
      x2: Math.max(a[0], b[0]),
      y2: Math.max(a[1], b[1]),
      k: schluessel,
    };
  }

  function punktAufStrecke(p, s) {
    return p.x >= s.x1 && p.x <= s.x2 && p.y >= s.y1 && p.y <= s.y2;
  }

  /** Zwei Strecken auf derselben Geraden, die ein Stück gemeinsam haben (eine Berührung in einem Punkt zählt nicht). */
  function ueberlappen(s, t) {
    if (s.y1 === s.y2 && t.y1 === t.y2 && s.x1 < s.x2 && t.x1 < t.x2 && s.y1 === t.y1) {
      return Math.max(s.x1, t.x1) < Math.min(s.x2, t.x2);
    }
    if (s.x1 === s.x2 && t.x1 === t.x2 && s.y1 < s.y2 && t.y1 < t.y2 && s.x1 === t.x1) {
      return Math.max(s.y1, t.y1) < Math.min(s.y2, t.y2);
    }
    return false;
  }

  /**
   * Die Netze eines gelesenen Plans (Ergebnis von lies). Hängt weder von der Reihenfolge der Bauteile noch der
   * Leitungen ab: Die Netznummern folgen der sortierten Reihenfolge der Schlüssel.
   */
  function bildeNetze(gelesen) {
    const eltern = new Map();
    const finde = (k) => {
      let wurzel = k;
      while (eltern.get(wurzel) !== wurzel) wurzel = eltern.get(wurzel);
      let c = k;
      while (eltern.get(c) !== wurzel) {
        const weiter = eltern.get(c);
        eltern.set(c, wurzel);
        c = weiter;
      }
      return wurzel;
    };
    const knoten = (k) => {
      if (!eltern.has(k)) eltern.set(k, k);
    };
    const vereine = (a, b) => {
      const x = finde(a);
      const y = finde(b);
      if (x === y) return;
      if (x < y) eltern.set(y, x);
      else eltern.set(x, y);
    };

    const bauteileNachId = new Map();
    const leitungenNachId = new Map();
    const punkte = [];
    const strecken = [];
    const schienen = [];

    gelesen.bauteile.forEach((b) => {
      if (keinKennungsText(b.id)) return;
      if (!bauteileNachId.has(b.id)) bauteileNachId.set(b.id, b);
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || !Number.isInteger(b.x) || !Number.isInteger(b.y)) return;
      if (e.typ === 'schiene') {
        if (!Number.isInteger(b.laenge) || b.laenge <= 0) return;
        const k = schieneSchluessel(b.id);
        knoten(k);
        schienen.push(b);
        const l = PlanBibliothek.schienenLinie(b);
        strecken.push({ x1: l.x1, y1: l.y1, x2: l.x2, y2: l.y2, k: k });
        return;
      }
      if (PlanBibliothek.DREHUNGEN.indexOf(b.dreh) < 0) return;
      PlanBibliothek.anschlussLagen(b).forEach((a) => {
        const k = anschlussSchluessel(b.id, a.key);
        knoten(k);
        punkte.push({ x: a.x, y: a.y, k: k });
      });
    });

    gelesen.leitungen.forEach((l) => {
      if (keinKennungsText(l.id)) return;
      if (!leitungenNachId.has(l.id)) leitungenNachId.set(l.id, l);
      const k = leitungSchluessel(l.id);
      knoten(k);
      if (!Array.isArray(l.punkte) || l.punkte.length < 2 || !l.punkte.every(istPunkt)) return;
      for (let i = 1; i < l.punkte.length; i++) {
        const a = l.punkte[i - 1];
        const b = l.punkte[i];
        if (a[0] === b[0] || a[1] === b[1]) strecken.push(streckeVon(a, b, k));
      }
      const erster = l.punkte[0];
      const letzter = l.punkte[l.punkte.length - 1];
      punkte.push({ x: erster[0], y: erster[1], k: k });
      punkte.push({ x: letzter[0], y: letzter[1], k: k });
    });

    // Ein Punkt verbindet sich mit jeder Linie, auf der er liegt.
    punkte.forEach((p) => {
      strecken.forEach((s) => {
        if (punktAufStrecke(p, s)) vereine(p.k, s.k);
      });
    });
    // Anschlüsse auf demselben Rasterpunkt sind verbunden.
    const amPunkt = new Map();
    punkte.forEach((p) => {
      if (p.k.charAt(0) !== 'A') return;
      const ort = p.x + ',' + p.y;
      if (amPunkt.has(ort)) vereine(amPunkt.get(ort), p.k);
      else amPunkt.set(ort, p.k);
    });
    // Leitungen und Schienen, die ein Stück übereinanderliegen, sind verbunden; bloßes Kreuzen verbindet nicht.
    for (let i = 0; i < strecken.length; i++) {
      for (let j = i + 1; j < strecken.length; j++) {
        if (ueberlappen(strecken[i], strecken[j])) vereine(strecken[i].k, strecken[j].k);
      }
    }

    // Die Enden von und nach verbinden logisch.
    const loese = (wert) => {
      if (typeof wert !== 'string' || !ENDE_SYNTAX.test(wert)) return null;
      const punkt = wert.indexOf('.');
      if (punkt < 0) {
        const b = bauteileNachId.get(wert);
        if (b) return b.typ === 'schiene' ? schieneSchluessel(wert) : null;
        return leitungenNachId.has(wert) ? leitungSchluessel(wert) : null;
      }
      const b = bauteileNachId.get(wert.slice(0, punkt));
      const e = b ? PlanBibliothek.eintrag(b.typ) : null;
      const key = wert.slice(punkt + 1);
      if (!e || !e.anschluesse.some((a) => a.key === key)) return null;
      return anschlussSchluessel(b.id, key);
    };
    leitungenNachId.forEach((l, id) => {
      [l.von, l.nach].forEach((wert) => {
        const ziel = wert === undefined ? null : loese(wert);
        if (ziel !== null && eltern.has(ziel)) vereine(leitungSchluessel(id), ziel);
      });
    });

    const alle = Array.from(eltern.keys()).sort(vergleiche);
    const nummer = new Map();
    const zahl = (k) => {
      const w = finde(k);
      if (!nummer.has(w)) nummer.set(w, nummer.size);
      return nummer.get(w);
    };
    const ergebnis = { anzahl: 0, anschluss: {}, leitung: {}, schiene: {}, leiter: [] };
    alle.forEach((k) => {
      const n = zahl(k);
      const name = k.slice(2);
      if (k.charAt(0) === 'A') ergebnis.anschluss[name] = n;
      else if (k.charAt(0) === 'L') ergebnis.leitung[name] = n;
      else ergebnis.schiene[name] = n;
    });
    ergebnis.anzahl = nummer.size;
    for (let n = 0; n < ergebnis.anzahl; n++) ergebnis.leiter.push([]);
    schienen.forEach((b) => {
      const n = ergebnis.schiene[b.id];
      const liste = ergebnis.leiter[n];
      if (PlanBibliothek.LEITER.indexOf(b.leiter) >= 0 && liste.indexOf(b.leiter) < 0) liste.push(b.leiter);
    });
    ergebnis.leiter.forEach((liste) => liste.sort(vergleiche));
    return ergebnis;
  }

  function netze(schaltung) {
    return bildeNetze(lies(schaltung));
  }

  // ------------------------------------------------------------------
  // Übersetzung in eine Anlage
  // ------------------------------------------------------------------
  const HAND_UND_SENSOR = ['taster', 'schalter', 'not_halt', 'grenztaster', 'naeherungsschalter'];
  const SCHUTZ = ['sicherung', 'leitungsschutzschalter', 'motorschutzschalter', 'motorschutzrelais'];
  const SPULENGETRIEBEN = ['schuetz', 'zeitrelais_anzug', 'zeitrelais_abfall'];

  /** Wie die Art eines Betriebsmittels in Hinweisen heißt, mit unbestimmtem Artikel. */
  const ARTNAMEN = {
    taster: 'ein Taster',
    schalter: 'ein Schalter',
    not_halt: 'ein Not-Halt',
    grenztaster: 'ein Grenztaster',
    naeherungsschalter: 'ein Näherungsschalter',
    sicherung: 'eine Sicherung',
    leitungsschutzschalter: 'ein Leitungsschutzschalter',
    motorschutzschalter: 'ein Motorschutzschalter',
    motorschutzrelais: 'ein Motorschutzrelais',
    schuetz: 'ein Schütz',
    zeitrelais_anzug: 'ein anzugverzögertes Zeitrelais',
    zeitrelais_abfall: 'ein abfallverzögertes Zeitrelais',
    leuchte: 'eine Leuchte',
    motor3: 'ein Drehstrommotor mit drei Klemmen',
    motor6: 'ein Drehstrommotor mit sechs Klemmen',
  };

  function artName(art) {
    return Object.prototype.hasOwnProperty.call(ARTNAMEN, art) ? ARTNAMEN[art] : 'ein Betriebsmittel „' + art + '“';
  }

  /** Das Kennzeichen ohne umgebende Leerzeichen und ohne ein führendes „-“ (DIN EN 81346 schreibt es so). */
  function kennzeichenVon(text) {
    if (typeof text !== 'string') return '';
    let k = text.trim();
    if (k.charAt(0) === '-') k = k.slice(1).trim();
    return k;
  }

  function nachId(a, b) {
    return vergleiche(a.id, b.id);
  }

  function symbolName(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    return (e ? e.name : 'Bauteil') + ' ' + b.id;
  }

  /** Ordnet die Symbole der Plan-Bauteile ihren Kennzeichen zu; Symbole ohne Kennzeichen gehören zu keinem Betriebsmittel. */
  function gruppiere(bauteile) {
    const gruppen = new Map();
    bauteile.slice().sort(nachId).forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || e.rolle === 'quelle' || e.rolle === 'text') return;
      const k = kennzeichenVon(b.bmk);
      if (k === '') return;
      if (!gruppen.has(k)) gruppen.set(k, { kennzeichen: k, haupt: [], abhaengige: [] });
      const g = gruppen.get(k);
      if (e.antrieb !== null) g.haupt.push(b);
      else g.abhaengige.push(b);
    });
    return gruppen;
  }

  /** Mehrere Hauptsymbole unter einem Kennzeichen sind nur bei gleicher Hand- oder Sensorbetätigung erlaubt. */
  function pruefeHauptsymbole(g, fehler) {
    if (g.haupt.length < 2) return;
    const antrieb = PlanBibliothek.eintrag(g.haupt[0].typ).antrieb;
    const gleich = g.haupt.every((b) => PlanBibliothek.eintrag(b.typ).antrieb === antrieb);
    if (gleich && HAND_UND_SENSOR.indexOf(antrieb) >= 0) return;
    fehler.push(
      g.kennzeichen + ': Dieses Kennzeichen steht an mehreren Betriebsmitteln (' + g.haupt.map(symbolName).join(', ') +
        '). Ein Kennzeichen darf nur ein Betriebsmittel bezeichnen; mehrere Kontakte eines Tasters sind erlaubt.'
    );
  }

  function listeFuer(antrieb) {
    if (HAND_UND_SENSOR.indexOf(antrieb) >= 0) return 'bet';
    if (SCHUTZ.indexOf(antrieb) >= 0) return 'ausg';
    if (SPULENGETRIEBEN.indexOf(antrieb) >= 0) return 'an';
    return null;
  }

  /** Das Betriebsmittel zu einer Gruppe; art ist die Art der Aufgabe oder bei einem fremden die des Plans. */
  function betriebsmittelVon(g, art, aufgabeEintrag, fremd, abwesend) {
    const erster = g.haupt.length > 0 ? PlanBibliothek.eintrag(g.haupt[0].typ) : null;
    const bm = {
      kennzeichen: g.kennzeichen,
      art: art,
      planArt: erster ? erster.antrieb : null,
      haupt: g.haupt.map((b) => b.id),
      abhaengige: g.abhaengige.map((b) => b.id),
      abwesend: abwesend,
      fremd: fremd,
      liste: null,
      platz: -1,
    };
    if (aufgabeEintrag) {
      if (typeof aufgabeEintrag.text === 'string') bm.text = aufgabeEintrag.text;
      if (typeof aufgabeEintrag.zeit === 'number') bm.zeit = aufgabeEintrag.zeit;
    }
    return bm;
  }

  /**
   * Gleicht den Plan mit der Aufgabe ab. Das Ergebnis `bm` ist die Liste der Betriebsmittel in fester Reihenfolge,
   * `hinweise` und `fehler` sind Sätze für Lehrkräfte und Lernende.
   */
  function gleicheAb(aufgabe, gruppen, fremde, fehler, hinweise) {
    const liste = [];
    const beruehrt = new Set();
    const eintraege = aufgabe ? (Array.isArray(aufgabe.betriebsmittel) ? aufgabe.betriebsmittel : []) : null;
    if (eintraege) {
      eintraege.forEach((a) => {
        const kennzeichen = kennzeichenVon(a && a.kennzeichen);
        if (kennzeichen === '' || beruehrt.has(kennzeichen)) return;
        beruehrt.add(kennzeichen);
        const g = gruppen.get(kennzeichen) || { kennzeichen: kennzeichen, haupt: [], abhaengige: [] };
        const planArt = g.haupt.length > 0 ? PlanBibliothek.eintrag(g.haupt[0].typ).antrieb : null;
        const passt = planArt !== null && planArt === a.art;
        if (!passt) {
          if (planArt !== null) {
            hinweise.push(kennzeichen + ' ist in der Aufgabe ' + artName(a.art) + ', im Plan ' + artName(planArt) + '.');
          } else if (g.abhaengige.length > 0) {
            hinweise.push(kennzeichen + ' fehlt im Plan: Es gibt nur Kontakte mit diesem Kennzeichen.');
          } else {
            hinweise.push(kennzeichen + ' fehlt im Plan.');
          }
        }
        liste.push(betriebsmittelVon(g, a.art, a, false, !passt));
      });
    }
    const fremdeNamen = Array.from(gruppen.keys()).filter((k) => !beruehrt.has(k)).sort(vergleiche);
    fremdeNamen.forEach((k) => {
      const g = gruppen.get(k);
      // Kontakte allein, deren Kennzeichen niemand bezeichnet, bleiben in Ruhelage und sind kein Betriebsmittel.
      if (g.haupt.length === 0) return;
      const art = PlanBibliothek.eintrag(g.haupt[0].typ).antrieb;
      if (eintraege) {
        if (fremde !== true) {
          fehler.push(k + ' (' + g.haupt.map(symbolName).join(', ') + '): Dieses Betriebsmittel gibt es in der Aufgabe nicht.');
          return;
        }
        liste.push(betriebsmittelVon(g, art, null, true, false));
      } else {
        liste.push(betriebsmittelVon(g, art, null, false, false));
      }
    });
    return liste;
  }

  /**
   * Übersetzt einen Plan in die Anlage, mit der Auswertung und Schritt später arbeiten.
   * aufgabe darf null sein: Dann gilt alles im Plan, nichts ist fremd oder fehlt. Ein Betriebsmittel der Aufgabe gilt
   * nur, wenn der Plan ein Hauptsymbol mit seinem Kennzeichen und derselben Art hat. Fremde Betriebsmittel (der Plan
   * hat mehr als die Aufgabe) werden mitsimuliert und sind markiert; ist `fremde` nicht true, sind sie ein Fehler.
   *
   * anlage = {
   *   fehler        Sätze: Fehler aus lies, Kennzeichenkonflikte, fremde Betriebsmittel ohne Erlaubnis
   *   hinweise      Sätze zu fehlenden oder falschen Betriebsmitteln der Aufgabe (keine Fehler)
   *   netze         Ergebnis von bildeNetze, siehe oben
   *   bauteile      je Bauteil mit Bibliothekseintrag außer Text, nach id sortiert:
   *                 { id, typ, bmk (Kennzeichen ohne Leerraum und führendes -), bm (Index in betriebsmittel oder -1),
   *                   netze { Anschluss: Netz } (bei einer Schiene { s: Netz }), leiter, zeit }
   *   betriebsmittel  Reihenfolge der Aufgabe, dann fremde nach Kennzeichen; je Eintrag
   *                 { kennzeichen, art (der Aufgabe, bei fremden die des Plans), planArt (Antrieb des Hauptsymbols
   *                   im Plan oder null), haupt [ids], abhaengige [ids], abwesend, fremd, liste, platz, text?, zeit? }
   *                 abwesend: Der Plan hat kein passendes Hauptsymbol; das Betriebsmittel wirkt nie, seine Kontakte
   *                 bleiben in Ruhelage. liste ist 'bet', 'ausg', 'an' oder null, platz der Index darin.
   *   bet, ausg, an   Indizes in betriebsmittel: Hand- und Sensorbetätigungen, Schutzorgane, spulengetriebene
   *                 (Schütz, Zeitrelais), jeweils nur die wirkenden. Der Zustand hält je Liste einen Wert pro Platz.
   *   anschluesse   Tabelle Anschluss -> Netz: { bauteil, anschluss, netz, bmk, text }, nach Bauteil und Anschluss
   *   netzAnschluesse  Netz -> Liste derselben Einträge (Querverweis, Architektur 2.5)
   * }
   */
  function uebersetze(aufgabe, schaltung, fremde) {
    const g = lies(schaltung);
    const fehler = g.fehler.slice();
    const hinweise = [];
    const netz = bildeNetze(g);
    const gruppen = gruppiere(g.bauteile.filter((b) => !keinKennungsText(b.id)));
    gruppen.forEach((gr) => pruefeHauptsymbole(gr, fehler));

    const betriebsmittel = gleicheAb(aufgabe, gruppen, fremde, fehler, hinweise);
    const anlage = {
      fehler: fehler,
      hinweise: hinweise,
      netze: netz,
      bauteile: [],
      betriebsmittel: betriebsmittel,
      bet: [],
      ausg: [],
      an: [],
      anschluesse: [],
      netzAnschluesse: [],
    };
    for (let n = 0; n < netz.anzahl; n++) anlage.netzAnschluesse.push([]);

    const indexVon = new Map();
    betriebsmittel.forEach((bm, i) => {
      indexVon.set(bm.kennzeichen, i);
      const liste = bm.abwesend || bm.haupt.length === 0 ? null : listeFuer(bm.art);
      if (liste !== null) {
        bm.liste = liste;
        bm.platz = anlage[liste].length;
        anlage[liste].push(i);
      }
    });

    g.bauteile
      .filter((b) => !keinKennungsText(b.id) && PlanBibliothek.eintrag(b.typ) && PlanBibliothek.eintrag(b.typ).rolle !== 'text')
      .sort(nachId)
      .forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        const k = kennzeichenVon(b.bmk);
        const eintrag = { id: b.id, typ: b.typ, bmk: k, bm: indexVon.has(k) ? indexVon.get(k) : -1, netze: {} };
        if (e.typ === 'schiene') {
          eintrag.netze.s = netz.schiene[b.id];
          eintrag.leiter = b.leiter;
        } else {
          e.anschluesse.forEach((a) => {
            const n = netz.anschluss[b.id + '.' + a.key];
            if (n === undefined) return;
            eintrag.netze[a.key] = n;
            const zeile = {
              bauteil: b.id,
              anschluss: a.key,
              netz: n,
              bmk: k,
              text: typeof b.text === 'string' ? b.text : '',
            };
            anlage.anschluesse.push(zeile);
            anlage.netzAnschluesse[n].push(zeile);
          });
        }
        if (typeof b.zeit === 'number') eintrag.zeit = b.zeit;
        anlage.bauteile.push(eintrag);
      });
    return anlage;
  }

  return { lies, netze, uebersetze };
});
