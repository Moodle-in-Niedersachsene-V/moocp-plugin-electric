/*
 * Simulation des Stromlaufplans: liest eine Schaltung, bildet Netze, wertet Stellungen aus und schwingt ein.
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
 *       Das Ergebnis wird je Stellung im Zwischenspeicher der Anlage gehalten und darf nicht verändert werden.
 *   einschalten(anlage, start) → { zustand, stabil, schwingend, durchlaeufe }
 *   schritt(anlage, zustand, ereignis) → { zustand, stabil, schwingend, durchlaeufe } oder { fehler }
 *   ereignisse(anlage, zustand) → [{ art: 'zeit', k, kennzeichen, verzoegerung, zeit }, { art: 'innen', bauteil, ereignis }]
 *   anzeige(anlage, zustand) → was eine Anzeige braucht
 *   zustandsSchluessel(anlage, zustand) → Text
 *       Der Zustand als Schlüssel für die Suche der Bewertung (ohne `ks`); die Form steht an der Funktion.
 *   registriereInneres(name, { erzeuge, schritt, schluessel, ereignisse })
 *       Meldet das Verhalten eines Bauteils mit Innenleben an (Architektur 2.5); die Verträge stehen an der Funktion.
 *       Die Bibliothek erklärt zu einem Typ mit `inneres: '<name>'` die Klemmen (siehe plan-bibliothek.js).
 *       Die Formen stehen an den Funktionen. Der Zustand:
 *         zustand = { bet[], ausg[], an[], ks, inneres{} }
 *           bet   je Hand- oder Sensorbetätigung der Anlage (Reihenfolge von `anlage.bet`) 1 = betätigt
 *           ausg  je Schutzorgan (`anlage.ausg`) 1 = ausgelöst
 *           an    je spulengetriebenes Betriebsmittel (`anlage.an`) 1 = angezogen
 *           ks    1, wenn in dem Schritt (oder beim Einschalten), der den Zustand erzeugt hat, ein Kurzschluss auftrat
 *                 (auch einer, den ein Schutzorgan im selben Schritt beendet hat, und der in der Überlappungsprobe
 *                 gefundene) oder ein ungeschützter im Endzustand besteht; sonst 0. Anforderungen lesen „Kurzschluss“
 *                 genau so.
 *           inneres  je Bauteil mit Innenleben (Schlüssel: seine Kennung) { zustand, aus }: `zustand` ist der undurchsichtige
 *                 JSON-Wert des Innenlebens, `aus` seine Ausgänge 0/1 in der Reihenfolge der Bibliothek. Ohne solche
 *                 Bauteile ist es leer.
 *       Alle Spulen werden aus derselben Stellung beurteilt und schalten gemeinsam; eine Reihenfolge in Plan oder
 *       Kennungen gibt es nicht. Verzögerte Relais brauchen keinen Zusatzzustand: Den Ablauf liefert `ereignisse`.
 *
 * Bauteile mit Innenleben (Naht nach Architektur 2.5; die Verträge stehen an `registriereInneres`):
 *   - `uebersetze` ruft `erzeuge` einmal je Bauteil auf; dessen Fehler und ein Name, den niemand angemeldet hat, sind
 *     Gültigkeitsfehler mit dem Namen des Bauteils. Der Anfangszustand liegt in `anlage.inneres[i].start`.
 *   - Elektrisch gilt dieselbe Regel wie bei jedem Verbraucher: Das Bauteil ist versorgt, wenn am Knoten seiner
 *     Leiterklemme genau ein Außenleiter und am Knoten seiner Neutralklemme genau N liegt. Eingang i ist erregt, wenn
 *     es versorgt ist und am Knoten der Eingangsklemme genau ein Außenleiter liegt. Versorgungs- und Eingangsklemmen
 *     leiten nie; ein Ausgangskontakt leitet genau dann, wenn sein Ausgang 1 ist.
 *   - Die Ausgänge gehören zur Stellung, die `auswerten` beurteilt (Feld `aus`, alle Ausgänge aller Bauteile in der
 *     Reihenfolge der Kennungen hintereinander) und stehen im Schlüssel des Zwischenspeichers. Im Zustand liegen sie
 *     mit dem inneren Zustand unter `inneres[bauteilId]`.
 *   - Im Durchlauf von Architektur 3.4 ruft der Kern `schritt` für jedes versorgte Bauteil aus derselben Auswertung wie
 *     die Beurteilung der Spulen auf; die neuen Ausgänge gelten zusammen mit AN und AB. Ein Ausgang, der auf 1 geht,
 *     zählt als AN, einer, der auf 0 geht, als AB, auch für die Überlappungsprobe. Ein Durchlauf „schaltet“ auch, wenn
 *     sich der Schlüssel des inneren Zustands ändert oder das Bauteil `stabil: false` meldet.
 *   - Ein Bauteil ohne Versorgung hat alle Ausgänge auf 0 und seinen Zustand wieder so, wie `erzeuge` ihn lieferte;
 *     kehrt die Versorgung zurück, beginnt es dort.
 *   - `einschalten` startet jedes Bauteil mit dem Zustand aus `erzeuge` und Ausgängen 0.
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
  // Bauteile mit Innenleben
  // ------------------------------------------------------------------
  const INNERES = new Map();

  /** Innere Zustände sind JSON-Werte; eine Kopie hält sie von dem Wert fern, den die Komponente später ändert. */
  function kopiereJson(wert) {
    return wert === undefined ? undefined : JSON.parse(JSON.stringify(wert));
  }

  function nullen(n) {
    const liste = [];
    for (let i = 0; i < n; i++) liste.push(0);
    return liste;
  }

  /**
   * Meldet das Verhalten eines Bauteils mit Innenleben an (Architektur 2.5). Die Bibliothek nennt es mit dem Feld
   * `inneres` einer Zeile. Alle vier Funktionen sind rein und sehen nie etwas anderes als ihre Argumente: keine Uhr,
   * kein Zufall. Zustände sind undurchsichtige JSON-Werte; der Kern gibt der Komponente immer eine Kopie.
   *
   *   erzeuge(daten)         daten ist `bauteil.inneres` des Plans (zum Beispiel die Schaltung eines Logikprogramms).
   *                          → { fehler: [Sätze], zustand }. Einmal je Bauteil beim Übersetzen. Fehler werden
   *                          Gültigkeitsfehler des Plans; der Kern setzt den Namen des Bauteils davor.
   *   schritt(zustand, ein)  ein[i] = 0 oder 1: „Eingangsklemme i ist erregt“. → { zustand, aus: [0 oder 1 je
   *                          Ausgang], stabil }. Der Kern ruft es in jedem Durchlauf, solange das Bauteil versorgt ist,
   *                          auch wenn sich nichts geändert hat: Dieselben Eingänge im selben Zustand müssen
   *                          denselben Zustand und dieselben Ausgänge ergeben (was die Komponente sich merken muss,
   *                          etwa die letzten Eingänge für Flankenerkennung, liegt in ihrem Zustand), sonst kommt der
   *                          Plan nie zur Ruhe. `stabil: false` heißt: Das Bauteil rechnet noch; der Durchlauf zählt
   *                          dann als „etwas hat geschaltet“.
   *   schluessel(zustand)    → Text; zwei Zustände mit gleichem Schlüssel sind für die Suche der Bewertung gleich.
   *   ereignisse(zustand)    → Liste ausstehender Zeitereignisse, [] wenn es keine gibt. Innere Bauteile besitzen keine
   *                          Zeitgeber; die Steuerung des Editors plant ihre Ereignisse wie die der Relais.
   */
  function registriereInneres(name, verhalten) {
    if (typeof name !== 'string' || name === '') throw new Error('PlanSim: Der Name eines Innenlebens muss ein Text sein.');
    ['erzeuge', 'schritt', 'schluessel', 'ereignisse'].forEach((f) => {
      if (!verhalten || typeof verhalten[f] !== 'function') {
        throw new Error('PlanSim: Dem Innenleben „' + name + '“ fehlt die Funktion „' + f + '“.');
      }
    });
    INNERES.set(name, {
      erzeuge: verhalten.erzeuge,
      schritt: verhalten.schritt,
      schluessel: verhalten.schluessel,
      ereignisse: verhalten.ereignisse,
    });
  }

  /** Das Verhalten zu einem Bauteil der Anlage; fehlt es in dieser Umgebung, ist das ein Fehler des Aufrufers. */
  function verhaltenVon(c) {
    const v = INNERES.get(c.verhalten);
    if (!v) throw new Error('PlanSim: Das Innenleben „' + c.verhalten + '“ ist in dieser Umgebung nicht angemeldet.');
    return v;
  }

  function pruefeSchrittErgebnis(c, r) {
    const gut = istObjekt(r) && r.zustand !== undefined && Array.isArray(r.aus) && r.aus.length === c.ausgaenge.length;
    if (!gut) {
      throw new Error(
        'PlanSim: Das Innenleben von ' + c.bezeichnung + ' muss { zustand, aus } mit ' + c.ausgaenge.length +
          ' Ausgängen liefern.'
      );
    }
  }

  /**
   * Die Bauteile mit Innenleben der Anlage, nach Kennung sortiert. Ein unbekannter Name und jeder Fehler von `erzeuge`
   * ist ein Gültigkeitsfehler.
   */
  function uebersetzeInneres(g, anlage, fehler) {
    let erster = 0;
    g.bauteile
      .filter((b) => !keinKennungsText(b.id) && PlanBibliothek.eintrag(b.typ) && PlanBibliothek.eintrag(b.typ).inneres !== null)
      .sort(nachId)
      .forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        const name = bauteilName(b, 0);
        const v = INNERES.get(e.inneres);
        if (!v) {
          fehler.push(name + ': Das Innenleben „' + e.inneres + '“ ist nicht bekannt.');
          return;
        }
        let r;
        try {
          r = v.erzeuge(kopiereJson(b.inneres));
        } catch (x) {
          fehler.push(name + ': ' + (x && x.message ? x.message : String(x)));
          return;
        }
        if (!istObjekt(r) || r.zustand === undefined) {
          fehler.push(name + ': Das Innenleben liefert keinen Anfangszustand.');
          return;
        }
        const meldungen = Array.isArray(r.fehler) ? r.fehler : [];
        meldungen.forEach((m) => fehler.push(name + ': ' + m));
        if (meldungen.length > 0) return;
        const bt = anlage.bauteile.find((x) => x.id === b.id);
        const netz = (key) => (bt && bt.netze[key] !== undefined ? bt.netze[key] : -1);
        anlage.inneres.push({
          id: b.id,
          verhalten: e.inneres,
          bezeichnung: kennzeichenVon(b.bmk) !== '' ? kennzeichenVon(b.bmk) : b.id,
          start: r.zustand,
          erster: erster,
          leiter: netz(e.versorgung.leiter),
          neutral: netz(e.versorgung.neutral),
          eingaenge: e.eingaenge.map(netz),
          ausgaenge: e.ausgaenge.map((p) => [netz(p[0]), netz(p[1])]),
        });
        erster += e.ausgaenge.length;
      });
  }

  /** Die Ausgänge aller Bauteile mit Innenleben hintereinander, 0/1, wie sie der Zustand z hält. */
  function ausgaengeFlach(anlage, z) {
    const aus = [];
    anlage.inneres.forEach((c) => {
      const e = z.inneres && z.inneres[c.id];
      for (let k = 0; k < c.ausgaenge.length; k++) aus.push(e && e.aus && e.aus[k] ? 1 : 0);
    });
    return aus;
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

  /**
   * Ordnet die Symbole der Plan-Bauteile ihren Kennzeichen zu. Ein Kontakt ohne Kennzeichen gehört zu keinem
   * Betriebsmittel. Ein Hauptsymbol ohne Kennzeichen ist ein Betriebsmittel für sich (`anonym`, nach id sortiert):
   * Was gezeichnet und verdrahtet ist, muss wirken, bevor es beschriftet ist.
   */
  function gruppiere(bauteile) {
    const gruppen = new Map();
    const anonym = [];
    bauteile.slice().sort(nachId).forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || e.rolle === 'quelle' || e.rolle === 'text') return;
      const k = kennzeichenVon(b.bmk);
      if (k === '') {
        if (e.antrieb !== null) anonym.push({ kennzeichen: '', anonymId: b.id, haupt: [b], abhaengige: [] });
        return;
      }
      if (!gruppen.has(k)) gruppen.set(k, { kennzeichen: k, haupt: [], abhaengige: [] });
      const g = gruppen.get(k);
      if (e.antrieb !== null) g.haupt.push(b);
      else g.abhaengige.push(b);
    });
    return { gruppen: gruppen, anonym: anonym };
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
      anonymId: g.anonymId === undefined ? null : g.anonymId,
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
  function gleicheAb(aufgabe, gruppen, anonym, fremde, fehler, hinweise) {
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
    // Namenlose Betriebsmittel stehen hinter den benannten fremden und gelten wie diese als fremd.
    anonym.forEach((g) => {
      const art = PlanBibliothek.eintrag(g.haupt[0].typ).antrieb;
      if (eintraege) {
        if (fremde !== true) {
          fehler.push(symbolName(g.haupt[0]) + ' hat kein Betriebsmittelkennzeichen.');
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
   *   betriebsmittel  Reihenfolge der Aufgabe, dann fremde nach Kennzeichen, dann namenlose nach id; je Eintrag
   *                 { kennzeichen ('' bei einem namenlosen), anonymId (id des Hauptsymbols eines namenlosen
   *                   Betriebsmittels, sonst null), art (der Aufgabe, bei fremden die des Plans), planArt (Antrieb des Hauptsymbols
   *                   im Plan oder null), haupt [ids], abhaengige [ids], abwesend, fremd, liste, platz, text?, zeit? }
   *                 abwesend: Der Plan hat kein passendes Hauptsymbol; das Betriebsmittel wirkt nie, seine Kontakte
   *                 bleiben in Ruhelage. liste ist 'bet', 'ausg', 'an' oder null, platz der Index darin.
   *   bet, ausg, an   Indizes in betriebsmittel: Hand- und Sensorbetätigungen, Schutzorgane, spulengetriebene
   *                 (Schütz, Zeitrelais), jeweils nur die wirkenden. Der Zustand hält je Liste einen Wert pro Platz.
   *   anschluesse   Tabelle Anschluss -> Netz: { bauteil, anschluss, netz, bmk, text }, nach Bauteil und Anschluss
   *   netzAnschluesse  Netz -> Liste derselben Einträge (Querverweis, Architektur 2.5)
   *   inneres       je Bauteil mit Innenleben, nach Kennung sortiert: { id, verhalten (Name bei registriereInneres),
   *                 bezeichnung (Kennzeichen oder Kennung, für Meldungen), start (Zustand aus erzeuge), erster (Platz
   *                 des ersten Ausgangs in `aus` der Stellung), leiter, neutral (Netze der Versorgungsklemmen),
   *                 eingaenge [Netz je Eingang], ausgaenge [je Ausgang ein Paar Netz, Netz] }; ein fehlendes Netz ist -1
   * }
   */
  function uebersetze(aufgabe, schaltung, fremde) {
    const g = lies(schaltung);
    const fehler = g.fehler.slice();
    const hinweise = [];
    const netz = bildeNetze(g);
    const gruppiert = gruppiere(g.bauteile.filter((b) => !keinKennungsText(b.id)));
    const gruppen = gruppiert.gruppen;
    gruppen.forEach((gr) => pruefeHauptsymbole(gr, fehler));

    const betriebsmittel = gleicheAb(aufgabe, gruppen, gruppiert.anonym, fremde, fehler, hinweise);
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
      inneres: [],
    };
    for (let n = 0; n < netz.anzahl; n++) anlage.netzAnschluesse.push([]);

    // Ein namenloses Betriebsmittel wird nur über die id seines Hauptsymbols gefunden, nie über ein leeres Kennzeichen.
    const indexVon = new Map();
    const anonymIndexVon = new Map();
    betriebsmittel.forEach((bm, i) => {
      if (bm.anonymId !== null) anonymIndexVon.set(bm.anonymId, i);
      else indexVon.set(bm.kennzeichen, i);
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
        let bmIndex = -1;
        if (anonymIndexVon.has(b.id)) bmIndex = anonymIndexVon.get(b.id);
        else if (k !== '' && indexVon.has(k)) bmIndex = indexVon.get(k);
        const eintrag = { id: b.id, typ: b.typ, bmk: k, bm: bmIndex, netze: {} };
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
    uebersetzeInneres(g, anlage, fehler);
    return anlage;
  }

  // ------------------------------------------------------------------
  // Auswertung einer Stellung
  // ------------------------------------------------------------------
  const PHASEN = ['L1', 'L2', 'L3'];
  const ZWISCHENSPEICHER = '_auswertungen';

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

  /** Der „betätigt“-Wert (0/1) des Betriebsmittels mit Index bmIndex in der Stellung st; bmIndex -1 gibt 0. */
  function betaetigtIn(anlage, st, bmIndex) {
    const bm = bmIndex >= 0 ? anlage.betriebsmittel[bmIndex] : null;
    if (!bm || bm.abwesend || bm.liste === null) return 0;
    const feld = st[bm.liste];
    return feld && feld[bm.platz] ? 1 : 0;
  }

  /** Ob ein Pol oder Kontakt des Bibliothekseintrags e bei dem „betätigt“-Wert leitet. */
  function leitetPol(e, wert) {
    if (e.rolle === 'kontakt') return e.ruhe === 's' ? wert === 1 : wert === 0;
    return e.antrieb === 'motorschutzrelais' || wert === 0;
  }

  /**
   * Wertet eine Stellung aus (Architektur 3.3): rein; die Rechnung steht in `rechne`, `auswerten` merkt sich das
   * Ergebnis je Stellung (siehe dort). Das Ergebnis darf der Aufrufer nicht verändern.
   *
   * stellung = { bet, ausg, an, aus }   je ein Feld aus 0 und 1, so lang wie die Liste gleichen Namens in der Anlage:
   *                 bet: Hand- und Sensorbetätigung betätigt, ausg: Schutzorgan ausgelöst, an: Spule angezogen,
   *                 aus: Ausgang eines Bauteils mit Innenleben 1 (alle Ausgänge hintereinander, siehe Dateikopf).
   *                 Ein fehlendes Feld oder Element gilt als 0 (Ruhelage).
   *
   * Ein Kontakt folgt dem „betätigt“ seines Betriebsmittels: Schließer geschlossen bei 1, Öffner bei 0. Ein Kontakt
   * ohne Betriebsmittel oder zu einem abwesenden bleibt in Ruhelage. Die Pole von Sicherung, Leitungsschutz- und
   * Motorschutzschalter leiten, solange sie nicht ausgelöst sind; die des Motorschutzrelais leiten immer. Ein
   * abwesendes Schutzorgan kann nicht auslösen und leitet immer; ein Schutzorgan ohne Kennzeichen ist ein namenloses
   * Betriebsmittel und löst aus wie jedes andere.
   *
   * Ergebnis = {
   *   innere        je Eintrag von `inneres` der Anlage { versorgt (0/1), ein [0/1 je Eingang] }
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
  function rechne(anlage, st) {
    const anzahl = anlage.netze.anzahl;
    const leiter = anlage.netze.leiter;
    const betaetigt = (bmIndex) => betaetigtIn(anlage, st, bmIndex);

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
          if (leitetPol(e, wert)) kanten.push({ a: a, b: z, schutz: e.rolle === 'schutz' ? b : null });
        }
      } else if (e.rolle === 'spule' || e.typ === 'leuchte') {
        verbraucher.push(b);
      } else if (e.typ === 'motor3' || e.typ === 'motor6') {
        motoren.push(b);
      }
    });
    anlage.inneres.forEach((c) => {
      c.ausgaenge.forEach((p, k) => {
        if (p[0] < 0 || p[1] < 0 || p[0] === p[1]) return;
        if (st.aus && st.aus[c.erster + k]) kanten.push({ a: p[0], b: p[1], schutz: null });
      });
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

    const innere = anlage.inneres.map((c) => {
      const versorgt = c.leiter >= 0 && c.neutral >= 0 && einePhase(knoten.potentiale(c.leiter)) !== null &&
        nurN(knoten.potentiale(c.neutral));
      return {
        versorgt: versorgt ? 1 : 0,
        ein: c.eingaenge.map((n) => (versorgt && n >= 0 && einePhase(knoten.potentiale(n)) !== null ? 1 : 0)),
      };
    });

    const ergebnis = {
      innere: innere,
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

  /**
   * Das Ergebnis je Stellung wird im Zwischenspeicher der Anlage gehalten: Die Suche der Bewertung besucht dieselben
   * Stellungen sehr oft. Der Speicher hängt als nicht aufzählbares Feld an der Anlage und nicht in einer Closure aus
   * `uebersetze`: Die Anlage wird als Datenwert weitergereicht (JSON-Umweg, Kopien), eine Closure ginge dabei
   * verloren, ein aufzählbares Feld würde mitserialisiert. Fehlt der Speicher, wird er hier neu angelegt.
   */
  function zwischenspeicher(anlage) {
    if (!Object.prototype.hasOwnProperty.call(anlage, ZWISCHENSPEICHER)) {
      Object.defineProperty(anlage, ZWISCHENSPEICHER, { value: new Map(), enumerable: false });
    }
    return anlage[ZWISCHENSPEICHER];
  }

  /** Die Stellung auf die Längen der Listen der Anlage normiert (fehlend gilt 0) und als Text. */
  function stellungsSchluessel(anlage, st) {
    const teil = (name) => {
      const feld = st[name] || [];
      return anlage[name].map((x, i) => (feld[i] ? '1' : '0')).join('');
    };
    const aus = st.aus || [];
    const nAus = anlage.inneres.reduce((summe, c) => summe + c.ausgaenge.length, 0);
    let ausText = '';
    for (let i = 0; i < nAus; i++) ausText += aus[i] ? '1' : '0';
    return teil('bet') + '|' + teil('ausg') + '|' + teil('an') + '|' + ausText;
  }

  function auswerten(anlage, stellung) {
    const st = stellung || {};
    const speicher = zwischenspeicher(anlage);
    const schluessel = stellungsSchluessel(anlage, st);
    if (!speicher.has(schluessel)) speicher.set(schluessel, rechne(anlage, st));
    return speicher.get(schluessel);
  }

  // ------------------------------------------------------------------
  // Einschwingen, Schritt, Ereignisse, Anzeige
  // ------------------------------------------------------------------
  function nameVon(bm) {
    return bm.kennzeichen !== '' ? bm.kennzeichen : bm.anonymId;
  }

  /** Der Name des spulengetriebenen Betriebsmittels mit dem Platz k in `an`. */
  function spulenName(anlage, k) {
    const bmIndex = anlage.an[k];
    return nameVon(anlage.betriebsmittel[bmIndex]);
  }

  function stellungVon(anlage, z) {
    return { bet: z.bet, ausg: z.ausg, an: z.an, aus: ausgaengeFlach(anlage, z) };
  }

  /** Eine Kopie, tief genug, dass kein Schritt den übergebenen Zustand berührt (innere Zustände sind JSON). */
  function kopiere(z) {
    const inneres = {};
    Object.keys(z.inneres).forEach((id) => {
      const e = z.inneres[id];
      inneres[id] = { zustand: kopiereJson(e.zustand), aus: e.aus.slice() };
    });
    return { bet: z.bet.slice(), ausg: z.ausg.slice(), an: z.an.slice(), ks: z.ks, inneres: inneres };
  }

  function sortiert(namen) {
    return namen.filter((x, i) => namen.indexOf(x) === i).sort(vergleiche);
  }

  /**
   * Was die Bauteile mit Innenleben in diesem Durchlauf täten: je Bauteil der neue Zustand, die neuen Ausgänge und ob
   * sich etwas geändert hat (ein Ausgang, der Schlüssel des Zustands oder `stabil: false`). Ohne Versorgung gilt der
   * Zustand von `erzeuge` mit allen Ausgängen 0.
   */
  function innereSoll(anlage, z, a) {
    return anlage.inneres.map((c, i) => {
      const v = verhaltenVon(c);
      const alt = z.inneres[c.id];
      const info = a.innere[i];
      let zustand;
      let aus;
      let unruhig = false;
      if (info.versorgt === 1) {
        const r = v.schritt(kopiereJson(alt.zustand), info.ein.slice());
        pruefeSchrittErgebnis(c, r);
        zustand = r.zustand;
        aus = r.aus.map((x) => (x ? 1 : 0));
        unruhig = r.stabil === false;
      } else {
        zustand = kopiereJson(c.start);
        aus = nullen(c.ausgaenge.length);
      }
      const geaendert = unruhig || aus.some((x, k) => x !== (alt.aus[k] ? 1 : 0)) ||
        v.schluessel(zustand) !== v.schluessel(alt.zustand);
      return { zustand: zustand, aus: aus, geaendert: geaendert };
    });
  }

  /**
   * Welche spulengetriebenen Betriebsmittel (Indizes in `an`) in diesem Durchlauf anziehen und abfallen, und was die
   * Bauteile mit Innenleben tun (`innere`; `ausAn` und `ausAb` sind die Plätze der Ausgänge in `aus`, die auf 1 und auf
   * 0 gehen und wie anziehen und abfallen zählen). Alle werden aus derselben Stellung beurteilt, die Reihenfolge der
   * Liste spielt keine Rolle. `ruhig`: Nichts davon ändert etwas.
   */
  function sollAenderungen(anlage, z, a) {
    const anziehen = [];
    const abfallen = [];
    anlage.an.forEach((bmIndex, k) => {
      const art = anlage.betriebsmittel[bmIndex].art;
      const erregt = a.erregt[k] === 1;
      const ist = z.an[k] ? 1 : 0;
      let soll;
      if (art === 'zeitrelais_anzug') soll = erregt ? ist : 0;
      else if (art === 'zeitrelais_abfall') soll = erregt ? 1 : ist;
      else soll = erregt ? 1 : 0;
      if (soll === 1 && ist === 0) anziehen.push(k);
      if (soll === 0 && ist === 1) abfallen.push(k);
    });
    const innere = innereSoll(anlage, z, a);
    const ausAn = [];
    const ausAb = [];
    anlage.inneres.forEach((c, i) => {
      innere[i].aus.forEach((soll, k) => {
        const ist = z.inneres[c.id].aus[k] ? 1 : 0;
        if (soll === 1 && ist === 0) ausAn.push(c.erster + k);
        if (soll === 0 && ist === 1) ausAb.push(c.erster + k);
      });
    });
    const ruhig = anziehen.length === 0 && abfallen.length === 0 && !innere.some((x) => x.geaendert);
    return { anziehen: anziehen, abfallen: abfallen, ausAn: ausAn, ausAb: ausAb, innere: innere, ruhig: ruhig };
  }

  /** Setzt die auslösenden Schutzorgane auf ausgelöst und meldet ihre Betriebsmittel in `geaendert`. */
  function loeseAus(anlage, z, loestAus, geaendert) {
    loestAus.forEach((platz) => {
      z.ausg[platz] = 1;
      const bmIndex = anlage.ausg[platz];
      geaendert.push(nameVon(anlage.betriebsmittel[bmIndex]));
    });
    z.ks = 1;
  }

  /**
   * Schaltet den Zustand z (wird verändert) bis nichts mehr schaltet (Architektur 3.4).
   *
   * `z.ks` heißt danach genau: In diesem Aufruf trat ein Kurzschluss auf (ungeschützt, auslösend oder in der
   * Überlappung) oder ein ungeschützter besteht im Endzustand. Ein Kurzschluss, den ein Schutzorgan im selben Schritt
   * beendet hat, zählt; im Folgeschritt ist `ks` wieder 0.
   *
   * Ergebnis { stabil, schwingend, durchlaeufe }: `durchlaeufe` zählt die Durchläufe, in denen etwas geschaltet hat.
   * Bei Flattern (mehr als 2·Betriebsmittel + 4 Durchläufe) enthält `schwingend` die Namen der Betriebsmittel, die in
   * den letzten zwei Durchläufen geschaltet haben, und die Bezeichnungen der Bauteile mit Innenleben, die sich geändert
   * haben.
   */
  function einschwingen(anlage, z) {
    const grenze = 2 * (anlage.betriebsmittel.length + anlage.inneres.length) + 4;
    const verlauf = [];
    z.ks = 0;
    for (;;) {
      const a = auswerten(anlage, stellungVon(anlage, z));
      const w = sollAenderungen(anlage, z, a);
      if (a.loestAus.length === 0 && w.ruhig) {
        if (a.ungeschuetzt) z.ks = 1;
        return { stabil: true, schwingend: [], durchlaeufe: verlauf.length };
      }
      if (verlauf.length >= grenze) {
        const letzte = verlauf.slice(-2).reduce((summe, liste) => summe.concat(liste), []);
        return {
          stabil: false,
          schwingend: sortiert(letzte),
          durchlaeufe: verlauf.length,
        };
      }
      const geaendert = [];
      verlauf.push(geaendert);
      if (a.loestAus.length > 0) {
        // Der Schutz greift zuerst; danach wird neu beurteilt.
        loeseAus(anlage, z, a.loestAus, geaendert);
        continue;
      }
      if (a.ungeschuetzt) z.ks = 1;
      if (w.anziehen.length + w.ausAn.length > 0 && w.abfallen.length + w.ausAb.length > 0) {
        // Überlappungsprobe: Der Augenblick, in dem das neue Schütz schon zu und das alte noch nicht auf ist; ebenso
        // bei den Ausgängen eines Bauteils mit Innenleben.
        const probe = { bet: z.bet, ausg: z.ausg, an: z.an.slice(), aus: ausgaengeFlach(anlage, z) };
        w.anziehen.forEach((k) => {
          probe.an[k] = 1;
        });
        w.ausAn.forEach((i) => {
          probe.aus[i] = 1;
        });
        const p = auswerten(anlage, probe);
        if (p.loestAus.length > 0) loeseAus(anlage, z, p.loestAus, geaendert);
        else if (p.ungeschuetzt) z.ks = 1;
      }
      w.anziehen.forEach((k) => {
        z.an[k] = 1;
        geaendert.push(spulenName(anlage, k));
      });
      w.abfallen.forEach((k) => {
        z.an[k] = 0;
        geaendert.push(spulenName(anlage, k));
      });
      anlage.inneres.forEach((c, i) => {
        if (!w.innere[i].geaendert) return;
        z.inneres[c.id] = { zustand: w.innere[i].zustand, aus: w.innere[i].aus };
        geaendert.push(c.bezeichnung);
      });
    }
  }

  function abschluss(anlage, z) {
    const r = einschwingen(anlage, z);
    return { zustand: z, stabil: r.stabil, schwingend: r.schwingend, durchlaeufe: r.durchlaeufe };
  }

  /**
   * Der Zustand nach dem Einschalten: alle Spulen abgefallen, nichts ausgelöst, Hand- und Sensorbetätigungen wie in
   * start.bet (Feld aus 0 und 1 je Platz in `bet`; fehlt es, ist alles in Ruhelage), dann eingeschwungen.
   * Jedes Bauteil mit Innenleben beginnt mit dem Zustand aus `erzeuge` und Ausgängen 0. Ergebnis wie bei `schritt`.
   */
  function einschalten(anlage, start) {
    const bet = start && Array.isArray(start.bet) ? start.bet : [];
    const inneres = {};
    anlage.inneres.forEach((c) => {
      inneres[c.id] = { zustand: kopiereJson(c.start), aus: nullen(c.ausgaenge.length) };
    });
    const z = {
      bet: anlage.bet.map((x, i) => (bet[i] ? 1 : 0)),
      ausg: anlage.ausg.map(() => 0),
      an: anlage.an.map(() => 0),
      ks: 0,
      inneres: inneres,
    };
    return abschluss(anlage, z);
  }

  function zustandFehler(anlage, z) {
    if (!istObjekt(z)) return 'Der Zustand ist kein Objekt.';
    const gleichLang = ['bet', 'ausg', 'an'].every((n) => Array.isArray(z[n]) && z[n].length === anlage[n].length);
    if (!gleichLang) return 'Der Zustand passt nicht zur Anlage: bet, ausg und an müssen so lang sein wie in der Anlage.';
    if (!istObjekt(z.inneres)) return 'Dem Zustand fehlt das Feld inneres.';
    const fehlt = anlage.inneres.find((c) => {
      const e = z.inneres[c.id];
      return !istObjekt(e) || e.zustand === undefined || !Array.isArray(e.aus) || e.aus.length !== c.ausgaenge.length;
    });
    if (fehlt) return 'Dem Zustand fehlt das Innenleben von ' + fehlt.bezeichnung + '.';
    return null;
  }

  function eingeschwungen(anlage, z) {
    const a = auswerten(anlage, stellungVon(anlage, z));
    return a.loestAus.length === 0 && sollAenderungen(anlage, z, a).ruhig;
  }

  /** Die Zeit in Sekunden, die im Plan am Hauptsymbol der Spule steht, sonst die der Aufgabe, sonst null. */
  function zeitVon(anlage, bm) {
    const haupt = anlage.bauteile.find((b) => b.id === bm.haupt[0]);
    if (haupt && typeof haupt.zeit === 'number') return haupt.zeit;
    return typeof bm.zeit === 'number' ? bm.zeit : null;
  }

  /**
   * Die Zeitabläufe, die gerade ausstehen, nach k sortiert: anzugverzögert, wenn erregt und nicht angezogen,
   * abfallverzögert, wenn nicht erregt und angezogen. „Erregt“ ist, was `auswerten` für den Zustand sagt. Jeder
   * Eintrag lässt sich unverändert an `schritt` geben: { art: 'zeit', k, kennzeichen, verzoegerung, zeit }.
   * Danach folgen die Ereignisse der versorgten Bauteile mit Innenleben, nach Kennung: { art: 'innen', bauteil,
   * ereignis }, `ereignis` so, wie das Bauteil es liefert. Ein Bauteil ohne Versorgung hat keine.
   */
  function ereignisse(anlage, zustand) {
    const a = auswerten(anlage, stellungVon(anlage, zustand));
    const liste = [];
    anlage.an.forEach((bmIndex, k) => {
      const bm = anlage.betriebsmittel[bmIndex];
      const erregt = a.erregt[k] === 1;
      const ist = zustand.an[k] ? 1 : 0;
      let verzoegerung = null;
      if (bm.art === 'zeitrelais_anzug' && erregt && ist === 0) verzoegerung = 'anzug';
      if (bm.art === 'zeitrelais_abfall' && !erregt && ist === 1) verzoegerung = 'abfall';
      if (verzoegerung !== null) {
        liste.push({ art: 'zeit', k: k, kennzeichen: nameVon(bm), verzoegerung: verzoegerung, zeit: zeitVon(anlage, bm) });
      }
    });
    anlage.inneres.forEach((c, i) => {
      if (a.innere[i].versorgt !== 1) return;
      const offen = verhaltenVon(c).ereignisse(kopiereJson(zustand.inneres[c.id].zustand));
      if (!Array.isArray(offen)) throw new Error('PlanSim: Das Innenleben von ' + c.bezeichnung + ' muss eine Liste liefern.');
      offen.forEach((e) => liste.push({ art: 'innen', bauteil: c.id, ereignis: e }));
    });
    return liste;
  }

  /**
   * Genau ein Ereignis, dann einschwingen. Der übergebene Zustand bleibt unverändert.
   *
   *   ereignis { art: 'eingang', liste: 'bet' | 'ausg', i }   kippt eine Hand- oder Sensorbetätigung oder löst ein
   *                 Schutzorgan aus beziehungsweise setzt es zurück; ein ausgelöstes bleibt es, bis es zurückgesetzt wird
   *   ereignis { art: 'zeit', k }   nur solange der Ablauf aussteht (siehe `ereignisse`): setzt an[k] auf 1
   *                 (anzugverzögert) oder 0 (abfallverzögert)
   *
   * Ergebnis { zustand, stabil, schwingend, durchlaeufe } (Zustand siehe Dateikopf). Ein Schritt aus einem nicht
   * eingeschwungenen Zustand oder mit einem unzulässigen Ereignis ist ein Fehler des Aufrufers und liefert
   * { fehler: 'Satz' } ohne Zustand.
   */
  function schritt(anlage, zustand, ereignis) {
    const f = zustandFehler(anlage, zustand);
    if (f !== null) return { fehler: f };
    if (!eingeschwungen(anlage, zustand)) {
      return { fehler: 'Der Zustand ist nicht eingeschwungen; ein Schritt geht nur von einem stabilen Zustand aus.' };
    }
    if (!istObjekt(ereignis)) return { fehler: 'Das Ereignis muss ein Objekt mit art sein.' };
    const z = kopiere(zustand);
    if (ereignis.art === 'eingang') {
      if (ereignis.liste !== 'bet' && ereignis.liste !== 'ausg') {
        return { fehler: 'Ein Eingang liegt in der Liste „bet“ oder „ausg“.' };
      }
      const i = ereignis.i;
      if (!Number.isInteger(i) || i < 0 || i >= z[ereignis.liste].length) {
        return { fehler: 'Der Eingang ' + i + ' gibt es in der Liste „' + ereignis.liste + '“ nicht.' };
      }
      z[ereignis.liste][i] = z[ereignis.liste][i] ? 0 : 1;
    } else if (ereignis.art === 'zeit') {
      const offen = ereignisse(anlage, zustand).find((e) => e.art === 'zeit' && e.k === ereignis.k);
      if (!offen) return { fehler: 'Für ' + ereignis.k + ' steht kein Zeitablauf aus.' };
      z.an[offen.k] = offen.verzoegerung === 'anzug' ? 1 : 0;
    } else if (ereignis.art === 'innen') {
      // Hier kommen später die Zeitereignisse einer Logikeinheit an; bis dahin kennt der Kern keine Wirkung.
      return { fehler: 'Ein Zeitereignis eines Bauteils mit Innenleben kann der Kern noch nicht ausführen.' };
    } else {
      return { fehler: 'Die Art des Ereignisses muss „eingang“ oder „zeit“ sein.' };
    }
    return abschluss(anlage, z);
  }

  /**
   * Was eine Anzeige braucht, abgeleitet aus `auswerten` und dem Zustand; ohne Uhr, ohne Sekunden (der Ablauf der Zeit
   * gehört zum Editor). Nur lesen, nichts davon verändern.
   *
   * anzeige = {
   *   netze            je Netz die Leiter im Knoten (Potentiale, wie bei `auswerten`)
   *   kontakte         { '<bauteilId>': [geschlossen je Pol] } für Kontakte, Schutzorgane (Pole) und Hilfskontakte
   *   betriebsmittel   je Eintrag der Anlage: { name (Kennzeichen oder id), art, anwesend, betaetigt, ausgeloest,
   *                    angezogen, erregt, leuchtet (alles true/false), motor (null oder { laeuft, richtung, schaltung }) }
   *   ausgeloest       Namen der ausgelösten Schutzorgane, sortiert
   *   ereignisse       die ausstehenden Zeitabläufe (siehe `ereignisse`)
   *   ks               true: In diesem Schritt trat ein Kurzschluss auf oder er besteht (wie `zustand.ks`)
   *   kurzschlussBleibt  true: In der Stellung des Zustands besteht ein Kurzschluss
   *   ungeschuetzt     true: Er besteht und kein Schutzorgan löst aus
   *   diagnosen        wie bei `auswerten`
   *   inneres          `zustand.inneres`, unverändert
   *   innenleben       je Bauteil mit Innenleben (Schlüssel: Kennung) { versorgt (true/false), ein [0/1 je Eingang],
   *                    aus [0/1 je Ausgang] }
   * }
   */
  function anzeige(anlage, zustand) {
    const st = stellungVon(anlage, zustand);
    const a = auswerten(anlage, st);
    const kontakte = {};
    anlage.bauteile.forEach((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      if (!e || (e.rolle !== 'kontakt' && e.rolle !== 'schutz')) return;
      const wert = betaetigtIn(anlage, st, b.bm);
      const poleListe = [];
      for (let k = 0; k < e.pole; k++) poleListe.push(leitetPol(e, wert));
      kontakte[b.id] = poleListe;
    });
    const betriebsmittel = anlage.betriebsmittel.map((bm, i) => ({
      name: nameVon(bm),
      art: bm.art,
      anwesend: !bm.abwesend,
      betaetigt: bm.liste === 'bet' && betaetigtIn(anlage, st, i) === 1,
      ausgeloest: bm.liste === 'ausg' && betaetigtIn(anlage, st, i) === 1,
      angezogen: bm.liste === 'an' && betaetigtIn(anlage, st, i) === 1,
      erregt: bm.liste === 'an' && a.erregt[bm.platz] === 1,
      leuchtet: a.leuchtet[i] === 1,
      motor: a.motor[i],
    }));
    const innenleben = {};
    anlage.inneres.forEach((c, i) => {
      innenleben[c.id] = {
        versorgt: a.innere[i].versorgt === 1,
        ein: a.innere[i].ein.slice(),
        aus: st.aus.slice(c.erster, c.erster + c.ausgaenge.length),
      };
    });
    return {
      netze: a.potentiale,
      kontakte: kontakte,
      betriebsmittel: betriebsmittel,
      ausgeloest: sortiert(betriebsmittel.filter((b) => b.ausgeloest).map((b) => b.name)),
      ereignisse: ereignisse(anlage, zustand),
      ks: zustand.ks === 1,
      kurzschlussBleibt: a.kurzschluss,
      ungeschuetzt: a.ungeschuetzt,
      diagnosen: a.diagnosen,
      inneres: zustand.inneres,
      innenleben: innenleben,
    };
  }

  /**
   * Der Zustand als Schlüssel für die Suche der Bewertung: Zwei Zustände mit gleichem Schlüssel verhalten sich gleich.
   * Er enthält `bet`, `ausg`, `an`, die Ausgänge aller Bauteile mit Innenleben und je Bauteil dessen `schluessel`; `ks`
   * gehört nicht dazu (es beschreibt den Schritt, nicht den Zustand).
   */
  function zustandsSchluessel(anlage, zustand) {
    const teile = [stellungsSchluessel(anlage, stellungVon(anlage, zustand))];
    anlage.inneres.forEach((c) => {
      const e = zustand.inneres && zustand.inneres[c.id];
      teile.push(JSON.stringify(verhaltenVon(c).schluessel(kopiereJson(e ? e.zustand : c.start))));
    });
    return teile.join('|');
  }

  return {
    lies, netze, uebersetze, auswerten, einschalten, schritt, ereignisse, anzeige, zustandsSchluessel, registriereInneres,
  };
});
