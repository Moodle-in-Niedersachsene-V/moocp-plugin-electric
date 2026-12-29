/*
 * Anforderungen der Art `zeitablauf`: Ein beschriebener Ablauf mit Zeitpunkten wird exakt nachgerechnet.
 *
 * Läuft unverändert in Node (require) und im Browser und in QuickJS (global ElektroZeitablauf);
 * gemeinsam/kern/ausdruck.js und gemeinsam/kern/kalender.js müssen davor geladen sein.
 * Der Kern kennt weder LOGO! noch Relais: Er bekommt eine Maschine und fragt sie.
 *
 * pruefeForm(anforderung, namen) → Sätze (leer: in Ordnung), ohne Kennung der Anforderung davor. namen:
 *   bedienbar  Set oder Map der Namen, die `ein` und `aus` nennen dürfen
 *   groessen   Namensraum für `gilt` (Map wie für ElektroAusdruck.parse)
 *   optionen   freiwillig, das dritte Argument von ElektroAusdruck.parse
 * Ob `beginn` Pflicht ist, weiß nur die Aufgabe; das prüft der Aufrufer.
 *
 * pruefe(anforderung, maschine) setzt eine Anforderung ohne Formfehler voraus und liefert
 * { erfuellt, spur, grund }. Erfüllt: spur [] und grund null. Sonst ist grund ein Satz und spur der Ablauf bis
 * dahin: Einträge { bei (s), uhr (Kalenderzeit in ms oder null), text, ein, aus, stellen (Kalenderzeit in ms oder
 * null) }. Scheitert eine Erwartung, ist der letzte Eintrag der Satz selbst mit fenster: die Erwartung samt ihrer
 * Nummer ab 0.
 *
 * Maschine (Zustände sind Sache der Maschine; der Kern reicht sie nur weiter und verändert sie nie). Zeiten sind
 * Millisekunden Laufzeit seit dem Einschalten; jeder Aufruf, der [Zustand] liefert, liefert eingeschwungene
 * Zustände, mehrere bei mehreren Endständen (Wettlauf). Eine leere Liste oder null darin heißt: schwingt.
 *   einschalten(betaetigt, uhr)    betaetigt: Namen; uhr: Kalenderzeit oder null
 *   stelle(z, namen, wert, zeit)   wert 1 betätigt, 0 losgelassen
 *   stelleUhr(z, uhr, zeit)        uhr: die neue Kalenderzeit
 *   naechstes(z, zeit)             { frist, ereignis } des nächsten Fälligen (in der Reihenfolge der Maschine) oder
 *                                  null. Ein nur augenblicklicher Zustand (Impuls) braucht ein Ereignis mit
 *                                  frist = zeit, das ihn beendet.
 *   fuehreAus(z, ereignis, zeit)
 *   wert(z, ausdruck)              ausdruck: der Text aus `gilt`; 0, 1 oder 2 (unbestimmt)
 *   schluessel(z)                  Text, der Zustände nur dann gleich nennt, wenn sie sich ab jetzt nie
 *                                  unterscheiden, also auch mit allen ausstehenden Fristen
 * Wirft die Maschine etwas mit einem Text `satz`, ist die Anforderung nicht erfüllt und satz der Grund; alles
 * andere ist ein Programmfehler und geht weiter.
 *
 * Zu jedem Zeitpunkt laufen nacheinander: das Fällige, dann die Schritte des Ablaufs in ihrer Reihenfolge (je
 * Schritt uhr, ein, aus), dann alles, was dadurch zum selben Zeitpunkt fällig wird. Erst dann wird `gilt` beurteilt.
 * Für `einmal` zählt dagegen auch jeder Zustand dazwischen, und jeder Zweig eines Wettlaufs braucht seinen eigenen.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik(require('./ausdruck.js'), require('./kalender.js'));
  else wurzel.ElektroZeitablauf = fabrik(wurzel.ElektroAusdruck, wurzel.ElektroKalender);
})(typeof self !== 'undefined' ? self : this, function (ElektroAusdruck, ElektroKalender) {
  'use strict';

  const EREIGNISSE_MAX = 10000;
  const ZWEIGE_MAX = 1000;
  const DAUER_MAX = 36525 * 86400000;
  const RASTER_MS = 10;
  const SCHWINGT = 'Die Schaltung kommt nicht zur Ruhe (sie schwingt).';

  // Sekunden werden genau einmal in ganze Millisekunden gewandelt; danach wird nur noch ganzzahlig gerechnet.
  const inMs = (sekunden) => Math.round(sekunden * 1000 / RASTER_MS) * RASTER_MS;
  const sekundenText = (ms) => String(ms / 1000).replace('.', ',') + ' s';
  const abbruch = (satz) => ({ satz: satz });

  // ------------------------------------------------------------------
  // Form (dieselben Regeln wie lib/features/logik/domain/zeitablauf.dart)
  // ------------------------------------------------------------------

  const istObjekt = (w) => w !== null && typeof w === 'object' && !Array.isArray(w);
  const fehlt = (w) => w === undefined || w === null;

  function liste(wert, stelle, fehler) {
    if (fehlt(wert)) return [];
    if (Array.isArray(wert)) return wert;
    fehler.push(stelle + ' muss eine Liste sein.');
    return [];
  }

  function pruefeNamen(wert, stelle, bedienbar, fehler) {
    liste(wert, stelle, fehler).forEach((n, i) => {
      if (typeof n !== 'string') fehler.push(stelle + '[' + i + '] muss ein Text sein.');
      else if (!bedienbar.has(n)) fehler.push(stelle + ': „' + n + '“ kann man nicht betätigen.');
    });
  }

  function pruefeZeitpunkt(wert, stelle, fehler) {
    if (!fehlt(wert) && ElektroKalender.ausText(wert) === null) {
      fehler.push(stelle + ' muss ein Zeitpunkt JJJJ-MM-TTTHH:MM:SS von 2000 bis 2099 sein.');
    }
  }

  /** Meldet einen Fehler und liefert null, sonst die Sekunden. */
  function pruefeSekunden(wert, stelle, fehler) {
    if (fehlt(wert)) {
      fehler.push(stelle + ' fehlt.');
      return null;
    }
    const raster = wert * 1000 / RASTER_MS;
    if (typeof wert !== 'number' || !(wert >= 0 && Math.abs(raster - Math.round(raster)) <= 1e-6)) {
      fehler.push(stelle + ' muss eine Zahl von Sekunden ab 0 im Raster 10 ms sein.');
      return null;
    }
    return wert;
  }

  const nenntVorher = (baum) => !!baum && (baum.op === 'vorher' || baum.op === 'steigt' || baum.op === 'faellt' ||
    nenntVorher(baum.l) || nenntVorher(baum.r) || nenntVorher(baum.x));

  function pruefeGilt(text, stelle, namen, fehler) {
    if (typeof text !== 'string') {
      fehler.push(stelle + (fehlt(text) ? ' fehlt.' : ' muss ein Text sein.'));
      return;
    }
    let baum;
    try {
      baum = ElektroAusdruck.parse(text, namen.groessen, namen.optionen);
    } catch (e) {
      // Der Parser meldet Fehler im Text mit einem einfachen Error; alles andere ist ein Programmfehler.
      if (!(e instanceof Error) || e.constructor !== Error) throw e;
      fehler.push(stelle + ': ' + e.message);
      return;
    }
    if (nenntVorher(baum)) fehler.push(stelle + ' darf weder vorher noch steigt noch faellt verwenden.');
  }

  function pruefeForm(anforderung, namen) {
    const fehler = [];
    pruefeZeitpunkt(anforderung.beginn, 'beginn', fehler);
    pruefeNamen(anforderung.ein, 'ein', namen.bedienbar, fehler);
    liste(anforderung.ablauf, 'ablauf', fehler).forEach((s, i) => {
      const stelle = 'ablauf[' + i + ']';
      if (!istObjekt(s)) {
        fehler.push(stelle + ' muss ein Objekt sein.');
        return;
      }
      pruefeSekunden(s.bei, stelle + '.bei', fehler);
      pruefeNamen(s.ein, stelle + '.ein', namen.bedienbar, fehler);
      pruefeNamen(s.aus, stelle + '.aus', namen.bedienbar, fehler);
      pruefeZeitpunkt(s.uhr, stelle + '.uhr', fehler);
    });
    const erwartet = liste(anforderung.erwartet, 'erwartet', fehler);
    if (erwartet.length === 0) fehler.push('erwartet fehlt.');
    erwartet.forEach((e, i) => {
      const stelle = 'erwartet[' + i + ']';
      if (!istObjekt(e)) {
        fehler.push(stelle + ' muss ein Objekt sein.');
        return;
      }
      const von = pruefeSekunden(e.von, stelle + '.von', fehler);
      const bis = pruefeSekunden(e.bis, stelle + '.bis', fehler);
      if (von !== null && bis !== null && bis <= von) fehler.push(stelle + '.bis muss größer als von sein.');
      pruefeGilt(e.gilt, stelle + '.gilt', namen, fehler);
      if (!fehlt(e.einmal) && typeof e.einmal !== 'boolean') fehler.push(stelle + '.einmal muss wahr oder falsch sein.');
    });
    return fehler;
  }

  // ------------------------------------------------------------------
  // Nachrechnen
  // ------------------------------------------------------------------

  /**
   * Der Satz zu einer verletzten Erwartung. Bei „X“ und „nicht X“ nennt er den Wert von X, sonst den Ausdruck; für
   * die Klammern und Verknüpfungen dazwischen gäbe es keinen Wert, den man an der Schaltung ablesen kann.
   */
  function befund(e, maschine, z) {
    const einfach = /^\s*(nicht\s+)?([^\s]+)\s*$/.exec(e.gilt);
    const soll = einfach && einfach[1] ? 0 : 1;
    if (e.einmal) {
      const zeitraum = 'Zwischen ' + sekundenText(e.von) + ' und ' + sekundenText(e.bis);
      return einfach ? zeitraum + ' war ' + einfach[2] + ' nie sicher ' + soll : zeitraum + ' war „' + e.gilt + '“ nie sicher erfüllt';
    }
    if (einfach) {
      const ist = maschine.wert(z, einfach[2]);
      return einfach[2] + ' ist ' + (ist === 2 ? 'unbestimmt' : ist) + ', erwartet war ' + soll;
    }
    return '„' + e.gilt + '“ ist ' + (maschine.wert(z, e.gilt) === 2 ? 'unbestimmt' : 'nicht erfüllt');
  }

  function schrittText(ein, aus, stellen) {
    const teile = [];
    if (stellen !== null) teile.push('Uhr gestellt auf ' + ElektroKalender.anzeige(stellen));
    if (ein.length) teile.push(ein.join(', ') + ' betätigt');
    if (aus.length) teile.push(aus.join(', ') + ' losgelassen');
    return teile.join(', ');
  }

  function pruefe(anforderung, maschine) {
    const spur = [];
    let versatz = fehlt(anforderung.beginn) ? null : ElektroKalender.ausText(anforderung.beginn);
    const uhrBei = (t) => (versatz === null ? null : versatz + t);
    const zeitText = (t) => sekundenText(t) + (versatz === null ? '' : ' (' + ElektroKalender.anzeige(versatz + t) + ')');
    const eintrag = (t, text, ein, aus, stellen) => ({ bei: t / 1000, uhr: uhrBei(t), text: text, ein: ein, aus: aus, stellen: stellen });
    const nichtErfuellt = (grund) => ({ erfuellt: false, spur: spur, grund: grund });

    const erwartet = (anforderung.erwartet || []).map((e, nr) => (
      { nr: nr, von: inMs(e.von), bis: inMs(e.bis), gilt: e.gilt, einmal: e.einmal === true }
    ));
    // Ohne Erwartung wäre alles erfüllt.
    if (erwartet.length === 0) return nichtErfuellt('Die Anforderung nennt keine Erwartung.');
    const schritte = (anforderung.ablauf || []).map((s, nr) => (
      { nr: nr, bei: inMs(s.bei), ein: s.ein || [], aus: s.aus || [], uhr: fehlt(s.uhr) ? null : ElektroKalender.ausText(s.uhr) }
    )).sort((a, b) => a.bei - b.bei || a.nr - b.nr);
    const einmalige = erwartet.filter((e) => e.einmal).sort((a, b) => a.bis - b.bis || a.nr - b.nr);
    const letzterSchritt = schritte.length ? schritte[schritte.length - 1].bei : -1;
    const ende = Math.max(letzterSchritt, ...erwartet.map((e) => e.bis));

    // Ein Zweig: { z, gesehen }; gesehen hat je einmaliger Erwartung eine 1, sobald dieser Zweig ihren Zeugen hat.
    let zeit = 0;
    let ereignisse = 0;

    function beobachte(z, gesehen) {
      let neu = '';
      einmalige.forEach((e, i) => {
        const trifft = gesehen[i] === '1' || (e.von <= zeit && zeit < e.bis && maschine.wert(z, e.gilt) === 1);
        neu += trifft ? '1' : '0';
      });
      return { z: z, gesehen: neu };
    }

    function folgen(zustaende, gesehen) {
      if (zustaende.length === 0 || zustaende.some(fehlt)) throw abbruch(SCHWINGT);
      return zustaende.map((z) => beobachte(z, gesehen));
    }

    // Zweige werden nur zusammengelegt, wenn auch ihre Zeugen gleich sind: Sonst erbte einer den Zeugen des anderen.
    function vereine(zweige) {
      const bekannt = new Map();
      zweige.forEach((w) => {
        const n = maschine.naechstes(w.z, zeit);
        const k = JSON.stringify([w.gesehen, n ? n.frist : null, maschine.schluessel(w.z)]);
        if (!bekannt.has(k)) bekannt.set(k, w);
      });
      return Array.from(bekannt.values());
    }

    function begrenze(anzahl) {
      if (anzahl > ZWEIGE_MAX) throw abbruch('Bei ' + zeitText(zeit) + ' gibt es mehr als 1000 mögliche Verläufe.');
    }

    /** Führt alles Fällige aus, rundenweise je ein Ereignis, bis in keinem Zweig mehr etwas fällig ist. */
    function erledige(zweige) {
      const ruhig = [];
      let offen = zweige;
      while (offen.length) {
        const weiter = [];
        for (const w of offen) {
          const n = maschine.naechstes(w.z, zeit);
          if (!n || n.frist > zeit) {
            ruhig.push(w);
            continue;
          }
          ereignisse++;
          if (ereignisse > EREIGNISSE_MAX) throw abbruch('Bis ' + zeitText(zeit) + ' hat der Ablauf mehr als 10 000 Ereignisse.');
          weiter.push(...folgen(maschine.fuehreAus(w.z, n.ereignis, zeit), w.gesehen));
          begrenze(ruhig.length + weiter.length);
        }
        offen = vereine(weiter);
        begrenze(ruhig.length + offen.length);
      }
      return vereine(ruhig);
    }

    function wende(zweige, schritt) {
      let ergebnis = zweige;
      const jede = (tue) => {
        const neu = [];
        for (const w of ergebnis) {
          neu.push(...folgen(tue(w.z), w.gesehen));
          begrenze(neu.length);
        }
        ergebnis = vereine(neu);
      };
      if (schritt.uhr !== null) {
        versatz = schritt.uhr - zeit;
        jede((z) => maschine.stelleUhr(z, schritt.uhr, zeit));
      }
      if (schritt.ein.length) jede((z) => maschine.stelle(z, schritt.ein, 1, zeit));
      if (schritt.aus.length) jede((z) => maschine.stelle(z, schritt.aus, 0, zeit));
      spur.push(eintrag(zeit, schrittText(schritt.ein, schritt.aus, schritt.uhr), schritt.ein, schritt.aus, schritt.uhr));
      return ergebnis;
    }

    function verletzt(e, z, t) {
      const grund = 'Bei ' + zeitText(t) + ': ' + befund(e, maschine, z);
      spur.push(Object.assign(eintrag(t, grund, [], [], null), {
        fenster: { nr: e.nr, von: e.von / 1000, bis: e.bis / 1000, gilt: e.gilt, einmal: e.einmal },
      }));
      return nichtErfuellt(grund);
    }

    function rechne() {
      if (ende > DAUER_MAX) return nichtErfuellt('Der Ablauf dauert länger als 100 Jahre.');
      const betaetigt = anforderung.ein || [];
      spur.push(eintrag(0, ['Einschalten', schrittText(betaetigt, [], null)].filter(Boolean).join(', '), betaetigt, [], null));
      let zweige = folgen(maschine.einschalten(betaetigt, uhrBei(0)), '0'.repeat(einmalige.length));
      begrenze(zweige.length);
      let naechsterSchritt = 0;
      let geschlossen = 0;
      for (;;) {
        zweige = erledige(zweige);
        while (naechsterSchritt < schritte.length && schritte[naechsterSchritt].bei === zeit) {
          zweige = wende(zweige, schritte[naechsterSchritt++]);
        }
        zweige = vereine(erledige(zweige).map((w) => beobachte(w.z, w.gesehen)));

        for (const e of erwartet) {
          if (e.einmal || zeit < e.von || zeit >= e.bis) continue;
          const falsch = zweige.find((w) => maschine.wert(w.z, e.gilt) !== 1);
          if (falsch) return verletzt(e, falsch.z, zeit);
        }

        let weiter = Infinity;
        for (const w of zweige) {
          const n = maschine.naechstes(w.z, zeit);
          if (n) weiter = Math.min(weiter, n.frist);
        }
        if (naechsterSchritt < schritte.length) weiter = Math.min(weiter, schritte[naechsterSchritt].bei);
        for (const e of erwartet) {
          if (e.von > zeit) weiter = Math.min(weiter, e.von);
        }
        // Am Ende wird nur noch gerechnet, wenn dort ein Schritt steht: Beurteilt wird dort nichts mehr.
        const fertig = weiter > ende || (weiter === ende && letzterSchritt !== ende);

        // Ein `einmal`-Fenster ohne Zeugen scheitert an seinem Ende, bevor dort etwas geschieht.
        while (geschlossen < einmalige.length && (fertig || einmalige[geschlossen].bis <= weiter)) {
          const i = geschlossen++;
          const ohne = zweige.find((w) => w.gesehen[i] !== '1');
          if (ohne) return verletzt(einmalige[i], ohne.z, einmalige[i].bis);
        }
        if (fertig) return { erfuellt: true, spur: [], grund: null };
        zeit = weiter;
      }
    }

    try {
      return rechne();
    } catch (e) {
      if (!e || typeof e.satz !== 'string') throw e;
      return nichtErfuellt(e.satz);
    }
  }

  return { pruefeForm: pruefeForm, pruefe: pruefe };
});
