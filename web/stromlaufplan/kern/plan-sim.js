/*
 * Simulation des Stromlaufplans: liest eine Schaltung, bildet Netze, wertet Stellungen aus und schwingt ein.
 * Dieser Stand kann lesen, Netze bilden, den Plan in eine Anlage übersetzen und eine Stellung auswerten.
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
 *   auswerten(anlage, stellung) → ergebnis
 *       Wertet eine Stellung aus: erregte Spulen, Leuchten, Motoren, Kurzschluss, auslösende Schutzorgane,
 *       Diagnosen und Potentiale je Netz. Die Form von Stellung und Ergebnis steht an der Funktion.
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

  // ------------------------------------------------------------------
  // Auswertung einer Stellung
  // ------------------------------------------------------------------
  const PHASEN = ['L1', 'L2', 'L3'];

  /** Die einzige Phase, wenn die Potentialmenge genau ein Außenleiter ist, sonst null. */
  function einePhase(potentiale) {
    return potentiale.length === 1 && PHASEN.indexOf(potentiale[0]) >= 0 ? potentiale[0] : null;
  }

  function nurN(potentiale) {
    return potentiale.length === 1 && potentiale[0] === 'N';
  }

  /** Zwei verschiedene Potentiale in einem Knoten sind ein Kurzschluss, außer dem Paar N und PE. */
  function istKurzschluss(potentiale) {
    if (potentiale.length < 2) return false;
    return !(potentiale.length === 2 && potentiale.indexOf('N') >= 0 && potentiale.indexOf('PE') >= 0);
  }

  /** Ob zwischen den Potentialen zweier Enden ein Strom fließen kann: zwei verschiedene, aber nicht N und PE. */
  function treibtKurzschluss(pa, pb) {
    for (let i = 0; i < pa.length; i++) {
      for (let j = 0; j < pb.length; j++) {
        if (pa[i] === pb[j]) continue;
        const nUndPe = (pa[i] === 'N' && pb[j] === 'PE') || (pa[i] === 'PE' && pb[j] === 'N');
        if (nUndPe) continue;
        return true;
      }
    }
    return false;
  }

  /** Drehrichtung aus den Phasen an U1, V1, W1: L1-L2-L3 und seine zyklischen Drehungen laufen rechts. */
  function richtungVon(u, v, w) {
    const i = PHASEN.indexOf(u);
    return PHASEN[(i + 1) % 3] === v && PHASEN[(i + 2) % 3] === w ? 'rechts' : 'links';
  }

  function alleVerschieden(liste) {
    return liste.every((x, i) => x !== null && liste.indexOf(x) === i);
  }

  /**
   * Union-Find über die Netze: Knoten sind die Netze, verbunden durch die Kanten {a, b} (Netznummern) ohne `ausser`
   * und `extra`. Liefert zu jedem Netz seinen Knoten (`wurzel`) und die Potentiale der Schienen im Knoten.
   */
  function bildeKnoten(anzahl, leiter, kanten, ausser, extra) {
    const eltern = [];
    for (let i = 0; i < anzahl; i++) eltern.push(i);
    const finde = (k) => {
      let c = k;
      while (eltern[c] !== c) {
        const vater = eltern[c];
        eltern[c] = eltern[vater];
        c = eltern[c];
      }
      return c;
    };
    const vereine = (a, b) => {
      const x = finde(a);
      const y = finde(b);
      if (x === y) return;
      if (x < y) eltern[y] = x;
      else eltern[x] = y;
    };
    kanten.forEach((k) => {
      if (k !== ausser) vereine(k.a, k.b);
    });
    (extra || []).forEach((k) => vereine(k.a, k.b));
    const proWurzel = [];
    for (let i = 0; i < anzahl; i++) proWurzel.push([]);
    for (let n = 0; n < anzahl; n++) {
      const liste = proWurzel[finde(n)];
      (leiter[n] || []).forEach((l) => {
        if (liste.indexOf(l) < 0) liste.push(l);
      });
    }
    proWurzel.forEach((liste) => liste.sort(vergleiche));
    return {
      wurzel: (n) => (n === undefined ? -1 : finde(n)),
      potentiale: (n) => (n === undefined ? [] : proWurzel[finde(n)]),
    };
  }

  function polSchluessel(e, k) {
    return e.anschluesse.some((a) => a.key === 'o') ? ['o', 'u'] : ['o' + k, 'u' + k];
  }

  function kennungVon(b) {
    return b.bmk !== '' ? b.bmk : b.id;
  }

  /**
   * Verbraucher, die ein nicht erregter Verbraucher c in Reihe vor sich hat: Von den Anschlüssen von c ohne Potential
   * aus wird über Verbraucher weitergegangen, solange der Knoten dahinter kein Potential hat.
   */
  function reihenPartner(c, verbraucher, ohneVerbraucher) {
    const besucht = new Set([c.id]);
    const knotenBesucht = new Set();
    const namen = [];
    const warteschlange = [];
    ['o', 'u'].forEach((key) => {
      const n = c.netze[key];
      if (n !== undefined && ohneVerbraucher.potentiale(n).length === 0) warteschlange.push(ohneVerbraucher.wurzel(n));
    });
    while (warteschlange.length > 0) {
      const wurzel = warteschlange.shift();
      if (knotenBesucht.has(wurzel)) continue;
      knotenBesucht.add(wurzel);
      verbraucher.forEach((d) => {
        if (besucht.has(d.id)) return;
        const keys = ['o', 'u'];
        const hier = keys.filter((k) => d.netze[k] !== undefined && ohneVerbraucher.wurzel(d.netze[k]) === wurzel);
        if (hier.length === 0) return;
        besucht.add(d.id);
        namen.push(kennungVon(d));
        keys.forEach((k) => {
          const n = d.netze[k];
          if (n !== undefined && ohneVerbraucher.potentiale(n).length === 0) warteschlange.push(ohneVerbraucher.wurzel(n));
        });
      });
    }
    return namen.filter((x, i) => namen.indexOf(x) === i).sort(vergleiche);
  }

  /**
   * Wertet eine Stellung aus (Architektur 3.3): rein, ohne Gedächtnis; das Zwischenspeichern nach Stellung gehört zum
   * Aufrufer.
   *
   * stellung = { bet, ausg, an }   je ein Feld aus 0 und 1, so lang wie die Liste gleichen Namens in der Anlage:
   *                 bet: Hand- und Sensorbetätigung betätigt, ausg: Schutzorgan ausgelöst, an: Spule angezogen.
   *                 Ein fehlendes Feld oder Element gilt als 0 (Ruhelage).
   *
   * Ein Kontakt folgt dem „betätigt“ seines Betriebsmittels: Schließer geschlossen bei 1, Öffner bei 0. Ein Kontakt
   * ohne Betriebsmittel oder zu einem abwesenden bleibt in Ruhelage. Die Pole von Sicherung, Leitungsschutz- und
   * Motorschutzschalter leiten, solange sie nicht ausgelöst sind; die des Motorschutzrelais leiten immer. Ein
   * Schutzorgan ohne Kennzeichen oder ein abwesendes kann nicht auslösen und leitet immer.
   *
   * Ergebnis = {
   *   erregt        je Eintrag von `an` der Anlage 0/1: Die Spule liegt zwischen einem Außenleiter und N
   *   leuchtet      je Betriebsmittel der Anlage 0/1 (0 bei allem, was keine Leuchte ist)
   *   motor         je Betriebsmittel der Anlage null oder { laeuft: true/false, richtung: 'rechts' | 'links' | null,
   *                 schaltung: 'stern' | 'dreieck' | null }; schaltung nur beim Motor mit sechs Klemmen
   *   kurzschluss   true, wenn irgendwo zwei verschiedene Potentiale (außer N und PE) in einem Knoten liegen
   *   loestAus      Indizes in `ausg` der Schutzorgane, die jetzt auslösen, aufsteigend
   *   ungeschuetzt  true bei Kurzschluss, wenn kein Schutzorgan auslöst
   *   diagnosen     [{ kennzeichen, text }] zu nicht erregten Verbrauchern (Spule, Leuchte), die nach ihrem Anschluss
   *                 eigentlich Spannung haben könnten; nur zur Anzeige und für den Bericht, ohne Wirkung. Das
   *                 Kennzeichen ist bei einem Verbraucher ohne Kennzeichen seine id. Sortiert.
   *   potentiale    je Netz die Leiter (L1, L2, L3, N, PE, sortiert), die im Knoten des Netzes liegen
   * }
   *
   * Hat ein Betriebsmittel mehrere Hauptsymbole (nur bei Hand- und Sensorbetätigung erlaubt), gilt für Spule,
   * Leuchte und Motor das erste nach id; die übrigen werden nicht ausgewertet.
   */
  function auswerten(anlage, stellung) {
    const st = stellung || {};
    const anzahl = anlage.netze.anzahl;
    const leiter = anlage.netze.leiter;

    const betaetigt = (bmIndex) => {
      const bm = bmIndex >= 0 ? anlage.betriebsmittel[bmIndex] : null;
      if (!bm || bm.abwesend || bm.liste === null) return 0;
      const feld = st[bm.liste];
      return feld && feld[bm.platz] ? 1 : 0;
    };

    const kanten = [];
    const verbraucher = [];
    const motoren = [];
    anlage.bauteile.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e) return;
      if (e.rolle === 'kontakt' || e.rolle === 'schutz') {
        const wert = betaetigt(b.bm);
        for (let k = 1; k <= e.pole; k++) {
          const keys = polSchluessel(e, k);
          const oben = keys[0];
          const unten = keys[1];
          const a = b.netze[oben];
          const z = b.netze[unten];
          if (a === undefined || z === undefined || a === z) continue;
          let leitet;
          if (e.rolle === 'kontakt') leitet = e.ruhe === 's' ? wert === 1 : wert === 0;
          else leitet = e.antrieb === 'motorschutzrelais' || wert === 0;
          if (leitet) kanten.push({ a: a, b: z, schutz: e.rolle === 'schutz' ? b : null });
        }
      } else if (e.rolle === 'spule' || e.typ === 'leuchte') {
        verbraucher.push(b);
      } else if (e.typ === 'motor3' || e.typ === 'motor6') {
        motoren.push(b);
      }
    });

    const knoten = bildeKnoten(anzahl, leiter, kanten, null, null);
    const potentiale = [];
    let kurzschluss = false;
    for (let n = 0; n < anzahl; n++) {
      potentiale.push(knoten.potentiale(n).slice());
      if (istKurzschluss(knoten.potentiale(n))) kurzschluss = true;
    }

    // Welche Schutzorgane auslösen: Ein Pol führt Kurzschlussstrom, wenn seine beiden Enden ohne ihn verschiedene
    // Potentiale erreichen.
    const ausloesend = new Set();
    kanten.forEach((kante) => {
      const g = kante.schutz;
      if (!g || PlanBibliothek.eintrag(g.typ).antrieb === 'motorschutzrelais') return;
      const bm = g.bm >= 0 ? anlage.betriebsmittel[g.bm] : null;
      if (!bm || bm.abwesend || bm.liste !== 'ausg') return;
      const ohne = bildeKnoten(anzahl, leiter, kanten, kante, null);
      if (treibtKurzschluss(ohne.potentiale(kante.a), ohne.potentiale(kante.b))) ausloesend.add(bm.platz);
    });
    const loestAus = Array.from(ausloesend).sort((x, y) => x - y);

    const ergebnis = {
      erregt: anlage.an.map(() => 0),
      leuchtet: anlage.betriebsmittel.map(() => 0),
      motor: anlage.betriebsmittel.map(() => null),
      kurzschluss: kurzschluss,
      loestAus: loestAus,
      ungeschuetzt: kurzschluss && loestAus.length === 0,
      diagnosen: [],
      potentiale: potentiale,
    };

    // Das Betriebsmittel eines Bauteils, wenn es dessen maßgebliches Hauptsymbol ist.
    const massgeblich = (b) => {
      const bm = b.bm >= 0 ? anlage.betriebsmittel[b.bm] : null;
      return bm && !bm.abwesend && bm.haupt[0] === b.id ? bm : null;
    };

    const erregtVon = (b) => {
      const pa = knoten.potentiale(b.netze.o);
      const pb = knoten.potentiale(b.netze.u);
      return (einePhase(pa) !== null && nurN(pb)) || (einePhase(pb) !== null && nurN(pa));
    };

    const erregteIds = new Set();
    verbraucher.forEach((b) => {
      if (erregtVon(b)) erregteIds.add(b.id);
      const bm = massgeblich(b);
      if (!bm) return;
      const index = anlage.betriebsmittel.indexOf(bm);
      if (PlanBibliothek.eintrag(b.typ).rolle === 'spule') {
        if (bm.liste === 'an') ergebnis.erregt[bm.platz] = erregteIds.has(b.id) ? 1 : 0;
      } else {
        ergebnis.leuchtet[index] = erregteIds.has(b.id) ? 1 : 0;
      }
    });

    motoren.forEach((b) => {
      const bm = massgeblich(b);
      if (!bm) return;
      const index = anlage.betriebsmittel.indexOf(bm);
      const klemme = (key) => knoten.potentiale(b.netze[key]);
      const phase = (key) => einePhase(klemme(key));
      const oben = [phase('u1'), phase('v1'), phase('w1')];
      const aus = { laeuft: false, richtung: null, schaltung: null };
      if (b.typ === 'motor3') {
        if (alleVerschieden(oben)) {
          aus.laeuft = true;
          aus.richtung = richtungVon(oben[0], oben[1], oben[2]);
        }
      } else if (alleVerschieden(oben)) {
        const unten = [phase('u2'), phase('v2'), phase('w2')];
        const sternpunkt = b.netze.u2 !== undefined && knoten.wurzel(b.netze.u2) === knoten.wurzel(b.netze.v2) &&
          knoten.wurzel(b.netze.u2) === knoten.wurzel(b.netze.w2);
        const sternPotential = klemme('u2');
        if (sternpunkt && (sternPotential.length === 0 || nurN(sternPotential))) aus.schaltung = 'stern';
        else if (
          alleVerschieden(unten) && unten[0] !== oben[0] && unten[1] !== oben[1] && unten[2] !== oben[2]
        ) aus.schaltung = 'dreieck';
        if (aus.schaltung !== null) {
          aus.laeuft = true;
          aus.richtung = richtungVon(oben[0], oben[1], oben[2]);
        }
      }
      ergebnis.motor[index] = aus;
    });

    // Diagnose: Jeder nicht erregte Verbraucher wird einzeln betrachtet, die anderen Verbraucher leiten dabei.
    verbraucher.forEach((c) => {
      if (erregteIds.has(c.id) || c.netze.o === undefined || c.netze.u === undefined) return;
      const andere = verbraucher.filter((d) => d !== c && d.netze.o !== undefined && d.netze.u !== undefined);
      const extra = andere.map((d) => ({ a: d.netze.o, b: d.netze.u }));
      const mit = bildeKnoten(anzahl, leiter, kanten, null, extra);
      const pa = mit.potentiale(c.netze.o);
      const pb = mit.potentiale(c.netze.u);
      if (istKurzschluss(pa) || istKurzschluss(pb)) return;
      const art = PlanBibliothek.eintrag(c.typ).name;
      const phaseA = einePhase(pa);
      const phaseB = einePhase(pb);
      let text = null;
      if ((phaseA !== null && nurN(pb)) || (phaseB !== null && nurN(pa))) {
        const namen = reihenPartner(c, verbraucher, knoten);
        if (namen.length > 0) {
          text = 'Liegt in Reihe mit ' + namen.join(', ') + ': Die Spannung teilt sich auf, keiner bekommt die volle.';
        }
      } else if (phaseA !== null && phaseB !== null) {
        if (phaseA !== phaseB) {
          text = 'Liegt zwischen zwei Außenleitern (' + [phaseA, phaseB].sort(vergleiche).join(' und ') +
            '); ' + art + ' gehört zwischen einen Außenleiter und N.';
        }
      } else if ((phaseA !== null && pb.length === 0) || (phaseB !== null && pa.length === 0)) {
        text = 'Rückleiter fehlt: Auf der anderen Seite ist kein Neutralleiter N angeschlossen.';
      } else if ((phaseA !== null && pb[0] === 'PE' && pb.length === 1) || (phaseB !== null && pa[0] === 'PE' && pa.length === 1)) {
        text = 'PE ist kein Rückleiter: Der Rückleiter gehört an N, nicht an PE.';
      }
      if (text !== null) ergebnis.diagnosen.push({ kennzeichen: kennungVon(c), text: text });
    });
    ergebnis.diagnosen.sort((x, y) => vergleiche(x.kennzeichen, y.kennzeichen) || vergleiche(x.text, y.text));
    return ergebnis;
  }

  return { lies, netze, uebersetze, auswerten };
});
