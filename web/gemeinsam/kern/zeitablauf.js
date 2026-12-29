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
 * pruefe(anforderung, maschine, optionen) setzt eine Anforderung ohne Formfehler voraus und liefert
 * { erfuellt, spur, grund }. optionen (freiwillig): `ereignisse`, weniger ausgeführte Ereignisse als die Grenze unten.
 * schritte(anforderung, maschine, optionen) rechnet dasselbe als Generator, der vor jedem Ereignis und nach jedem
 * Zweig eines Schritts anhält und am Ende das Ergebnis liefert; so lässt sich ein Ablauf in Scheiben rechnen. Erfüllt: spur [] und grund null. Sonst ist grund ein Satz und spur der Ablauf bis
 * dahin: Einträge { bei (s), uhr (Kalenderzeit in ms oder null), text, ein, aus, stellen (Kalenderzeit in ms oder
 * null) }. Scheitert eine Erwartung, ist der letzte Eintrag der Satz selbst mit fenster: die Erwartung samt ihrer
 * Nummer ab 0.
 *
 * unbemerktSatz({ meldung, wo, varianten: [{ name, … }] }, kennung, unbemerkt) → der Satz der Prüfung der Aufgabe zu
 * einer Änderung einer Zeit, die keine Anforderung bemerkt, sonst null. unbemerkt(variante) sagt, ob mit ihr alle
 * Abläufe erfüllt bleiben. Ohne Namen genügt eine solche Variante; mit Namen nennt der Satz alle.
 *
 * Maschine (Zustände sind Sache der Maschine; der Kern reicht sie nur weiter und verändert sie nie). Zeiten sind
 * Millisekunden Laufzeit seit dem Einschalten; jeder Aufruf, der [Zustand] liefert, liefert eingeschwungene
 * Zustände, mehrere bei mehreren Endständen (Wettlauf). Eine leere Liste oder null darin heißt: schwingt.
 *   einschalten(betaetigt, uhr)    betaetigt: Namen; uhr: Kalenderzeit oder null
 *   stelle(z, namen, wert, zeit)   wert 1 betätigt, 0 losgelassen
 *   stelleUhr(z, uhr, zeit)        uhr: die neue Kalenderzeit
 *   naechste(z, zeit)              { frist, ereignisse: [ereignis] } mit allen Ereignissen der frühesten Frist
 *                                  (nie leer) oder null; ihre Reihenfolge ist gleichgültig. Ein nur augenblicklicher
 *                                  Zustand (Impuls) braucht ein Ereignis mit frist = zeit, das ihn beendet.
 *   fuehreAus(z, ereignis, zeit)   führt genau eines davon aus; danach fragt der Kern erneut
 *   wert(z, ausdruck, zeit)        ausdruck: der Text aus `gilt`; 0, 1 oder 2 (unbestimmt). zeit ist der Zeitpunkt, zu
 *                                  dem gefragt wird: z kann von einem früheren sein, und was nur augenblicklich war
 *                                  (ein Kurzschluss), gilt dann nicht mehr
 *   zusatz(z)                      freiwillig: Text oder null, was im Satz einer verletzten Erwartung hinter dem Befund in
 *                                  Klammern steht (was diesen Zweig von anderen unterscheidet)
 *   schluessel(z)                  Text, der Zustände nur dann gleich nennt, wenn sie sich ab jetzt nie
 *                                  unterscheiden, also auch mit allen ausstehenden Fristen
 * Wirft die Maschine etwas mit einem Text `satz`, ist die Anforderung nicht erfüllt und satz der Grund; alles
 * andere ist ein Programmfehler und geht weiter.
 *
 * Zu jedem Zeitpunkt laufen nacheinander: das Fällige, dann die Schritte des Ablaufs in ihrer Reihenfolge (je
 * Schritt uhr, ein, aus), dann alles, was dadurch zum selben Zeitpunkt fällig wird. Gleichzeitig Fälliges wird in
 * jeder Reihenfolge verfolgt; jede ist wie ein Wettlauf ein eigener Zweig. Erst danach wird `gilt` beurteilt, und
 * jeder Zweig muss jede Erwartung erfüllen. Für `einmal` zählt auch jeder Zustand dazwischen, in jedem Zweig ein
 * eigener; genau bei `von` aber nur, wenn der Ausdruck vor diesem Zeitpunkt oder seitdem einmal sicher 0 war: Was
 * dort nur vom alten Zustand übrig ist, liegt nicht im Fenster, und ein unbestimmter Wert beweist das Gegenteil
 * nicht.
 *
 * Grenzen: 10 000 Zeitpunkte mit Ereignissen je Zweig, 50 000 ausgeführte Ereignisse über alle Zweige, 1000 Zweige,
 * 100 Jahre.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik(require('./ausdruck.js'), require('./kalender.js'));
  else wurzel.ElektroZeitablauf = fabrik(wurzel.ElektroAusdruck, wurzel.ElektroKalender);
})(typeof self !== 'undefined' ? self : this, function (ElektroAusdruck, ElektroKalender) {
  'use strict';

  const ZEITPUNKTE_MAX = 10000;
  const EREIGNISSE_MAX = 50000;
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
    // Die Rechenungenauigkeit wächst mit dem Wert, deshalb auch die Toleranz. Dieselbe Regel steht in Dart.
    const raster = wert * 1000 / RASTER_MS;
    const toleranz = Math.max(1e-6, raster * 1e-15);
    if (typeof wert !== 'number' || !(wert >= 0 && Number.isFinite(raster) && Math.abs(raster - Math.round(raster)) <= toleranz)) {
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
      if (von !== null && bis !== null && inMs(bis) <= inMs(von)) fehler.push(stelle + '.bis muss größer als von sein.');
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
  function befund(e, maschine, z, zeit) {
    const zusatz = typeof maschine.zusatz === 'function' ? maschine.zusatz(z) : null;
    return befundText(e, maschine, z, zeit) + (zusatz ? ' (' + zusatz + ')' : '');
  }

  function befundText(e, maschine, z, zeit) {
    const einfach = /^\s*(nicht\s+)?([^\s]+)\s*$/.exec(e.gilt);
    const soll = einfach && einfach[1] ? 0 : 1;
    if (e.einmal) {
      const zeitraum = 'Zwischen ' + sekundenText(e.von) + ' und ' + sekundenText(e.bis);
      return einfach ? zeitraum + ' war ' + einfach[2] + ' nie sicher ' + soll : zeitraum + ' war „' + e.gilt + '“ nie sicher erfüllt';
    }
    if (einfach) {
      const ist = maschine.wert(z, einfach[2], zeit);
      return einfach[2] + ' ist ' + (ist === 2 ? 'unbestimmt' : ist) + ', erwartet war ' + soll;
    }
    return '„' + e.gilt + '“ ist ' + (maschine.wert(z, e.gilt, zeit) === 2 ? 'unbestimmt' : 'nicht erfüllt');
  }

  function schrittText(ein, aus, stellen) {
    const teile = [];
    if (stellen !== null) teile.push('Uhr gestellt auf ' + ElektroKalender.anzeige(stellen));
    if (ein.length) teile.push(ein.join(', ') + ' betätigt');
    if (aus.length) teile.push(aus.join(', ') + ' losgelassen');
    return teile.join(', ');
  }

  /** Eine Zahl mit Leerzeichen zwischen den Tausendern. */
  const tausender = (n) => String(n).replace(/\B(?=(\d{3})+$)/g, ' ');

  function pruefe(anforderung, maschine, optionen) {
    const lauf = schritte(anforderung, maschine, optionen);
    let s = lauf.next();
    while (!s.done) s = lauf.next();
    return s.value;
  }

  function* schritte(anforderung, maschine, optionen) {
    const hoechstens = Math.min(EREIGNISSE_MAX, optionen && optionen.ereignisse !== undefined ? optionen.ereignisse : EREIGNISSE_MAX);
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
    const folgeSchritte = (anforderung.ablauf || []).map((s, nr) => (
      { nr: nr, bei: inMs(s.bei), ein: s.ein || [], aus: s.aus || [], uhr: fehlt(s.uhr) ? null : ElektroKalender.ausText(s.uhr) }
    )).sort((a, b) => a.bei - b.bei || a.nr - b.nr);
    const einmalige = erwartet.filter((e) => e.einmal).sort((a, b) => a.bis - b.bis || a.nr - b.nr);
    const letzterSchritt = folgeSchritte.length ? folgeSchritte[folgeSchritte.length - 1].bei : -1;
    const ende = Math.max(letzterSchritt, ...erwartet.map((e) => e.bis));

    // Ein Zweig: { z, marken, ohne, mit, naechste }. marken hat je einmaliger Erwartung ein Zeichen: '1' dieser Zweig
    // hat seinen Zeugen, 'n' genau bei `von` war der Ausdruck schon einmal sicher 0, sonst '0'. ohne und mit zählen
    // seine Zeitpunkte mit Ereignissen, falls zum laufenden keines mehr kommt und falls doch.
    let zeit = 0;
    let ereignisse = 0;

    function beobachte(z, marken) {
      let neu = '';
      einmalige.forEach((e, i) => {
        let marke = marken[i];
        if (marke !== '1' && e.von <= zeit && zeit < e.bis) {
          const trifft = maschine.wert(z, e.gilt, zeit) === 1;
          if (zeit > e.von) marke = trifft ? '1' : marke;
          else if (!trifft) marke = maschine.wert(z, e.gilt, zeit) === 0 ? 'n' : marke;
          else if (marke === 'n') marke = '1';
        }
        neu += marke;
      });
      return neu;
    }

    /** Vor allem, was zu diesem Zeitpunkt geschieht: War der Ausdruck eines hier beginnenden Fensters sicher 0? */
    function beginneZeitpunkt(w) {
      let marken = '';
      einmalige.forEach((e, i) => {
        marken += e.von === zeit && maschine.wert(w.z, e.gilt, zeit) === 0 ? 'n' : w.marken[i];
      });
      return Object.assign({}, w, { marken: marken });
    }

    /** Der eingeschwungene Zustand zählt immer. */
    function beendeZeitpunkt(w) {
      let marken = '';
      einmalige.forEach((e, i) => {
        const zeuge = w.marken[i] === '1' || (e.von <= zeit && zeit < e.bis && maschine.wert(w.z, e.gilt, zeit) === 1);
        marken += zeuge ? '1' : '0';
      });
      return { z: w.z, marken: marken, ohne: w.ohne, mit: w.ohne + 1 };
    }

    function folgen(zustaende, marken, ohne, mit) {
      if (zustaende.length === 0 || zustaende.some(fehlt)) throw abbruch(SCHWINGT);
      return zustaende.map((z) => ({ z: z, marken: beobachte(z, marken), ohne: ohne, mit: mit }));
    }

    // Zweige werden nur zusammengelegt, wenn auch ihre Marken gleich sind: Sonst erbte einer den Zeugen des anderen.
    // Von den Zählern bleibt der größere, das ist der Zweig, der die Grenze zuerst erreicht.
    function lege(menge, w) {
      const schluessel = JSON.stringify([w.marken, w.naechste ? w.naechste.frist : null, maschine.schluessel(w.z)]);
      const da = menge.get(schluessel);
      if (!da) {
        menge.set(schluessel, w);
        return;
      }
      da.ohne = Math.max(da.ohne, w.ohne);
      da.mit = Math.max(da.mit, w.mit);
    }

    function begrenze(anzahl) {
      if (anzahl > ZWEIGE_MAX) throw abbruch('Bei ' + zeitText(zeit) + ' gibt es mehr als 1000 mögliche Verläufe.');
    }

    function vereine(zweige) {
      const menge = new Map();
      zweige.forEach((w) => {
        w.naechste = maschine.naechste(w.z, zeit);
        lege(menge, w);
      });
      begrenze(menge.size);
      return Array.from(menge.values());
    }

    const faellig = (w) => !!w.naechste && w.naechste.frist <= zeit;

    /**
     * Führt alles Fällige aus, rundenweise je ein Ereignis, bis in keinem Zweig mehr etwas fällig ist. Jedes der
     * gleichzeitig fälligen ergibt einen Folgezweig. Weil gleiche Zustände nach jeder Runde eins werden, wachsen die
     * Zweige nur mit den Teilmengen der Ereignisse, nicht mit ihren Reihenfolgen.
     */
    function* erledige(zweige) {
      const ruhig = new Map();
      let offen = new Map();
      const sortiere = (w, weiter) => {
        w.naechste = maschine.naechste(w.z, zeit);
        lege(faellig(w) ? weiter : ruhig, w);
        begrenze(ruhig.size + weiter.size);
      };
      zweige.forEach((w) => sortiere(w, offen));
      while (offen.size) {
        const weiter = new Map();
        for (const w of offen.values()) {
          // Ohne Ereignis fiele der Zweig weg, und übrig bliebe nichts, was eine Erwartung verletzen könnte.
          if (w.naechste.ereignisse.length === 0) throw new Error('ElektroZeitablauf: fällig, aber ohne Ereignis.');
          for (const ereignis of w.naechste.ereignisse) {
            if (++ereignisse > hoechstens) {
              throw abbruch('Bis ' + zeitText(zeit) + ' hat der Ablauf mehr als ' + tausender(hoechstens) + ' Ereignisse.');
            }
            yield;
            if (w.mit > ZEITPUNKTE_MAX) {
              throw abbruch('Bis ' + zeitText(zeit) + ' hat der Ablauf an mehr als 10 000 Zeitpunkten Ereignisse.');
            }
            folgen(maschine.fuehreAus(w.z, ereignis, zeit), w.marken, w.mit, w.mit).forEach((f) => sortiere(f, weiter));
          }
        }
        offen = weiter;
      }
      return Array.from(ruhig.values());
    }

    function* wende(zweige, schritt) {
      let ergebnis = zweige;
      function* jede(tue) {
        const neu = [];
        for (const w of ergebnis) {
          neu.push(...folgen(tue(w.z), w.marken, w.ohne, w.mit));
          yield;
        }
        ergebnis = vereine(neu);
      }
      if (schritt.uhr !== null) {
        versatz = schritt.uhr - zeit;
        yield* jede((z) => maschine.stelleUhr(z, schritt.uhr, zeit));
      }
      if (schritt.ein.length) yield* jede((z) => maschine.stelle(z, schritt.ein, 1, zeit));
      if (schritt.aus.length) yield* jede((z) => maschine.stelle(z, schritt.aus, 0, zeit));
      spur.push(eintrag(zeit, schrittText(schritt.ein, schritt.aus, schritt.uhr), schritt.ein, schritt.aus, schritt.uhr));
      return ergebnis;
    }

    function verletzt(e, satz, t) {
      const grund = 'Bei ' + zeitText(t) + ': ' + satz;
      spur.push(Object.assign(eintrag(t, grund, [], [], null), {
        fenster: { nr: e.nr, von: e.von / 1000, bis: e.bis / 1000, gilt: e.gilt, einmal: e.einmal },
      }));
      return nichtErfuellt(grund);
    }

    function* rechne() {
      if (ende > DAUER_MAX) return nichtErfuellt('Der Ablauf dauert länger als 100 Jahre.');
      const betaetigt = anforderung.ein || [];
      spur.push(eintrag(0, ['Einschalten', schrittText(betaetigt, [], null)].filter(Boolean).join(', '), betaetigt, [], null));
      // Vor dem Einschalten ist nichts 1.
      const marken = einmalige.map((e) => (e.von === 0 ? 'n' : '0')).join('');
      let zweige = folgen(maschine.einschalten(betaetigt, uhrBei(0)), marken, 0, 1);
      let naechsterSchritt = 0;
      let geschlossen = 0;
      for (;;) {
        zweige = yield* erledige(zweige);
        while (naechsterSchritt < folgeSchritte.length && folgeSchritte[naechsterSchritt].bei === zeit) {
          zweige = yield* wende(zweige, folgeSchritte[naechsterSchritt++]);
        }
        zweige = vereine((yield* erledige(zweige)).map(beendeZeitpunkt));

        for (const e of erwartet) {
          if (e.einmal || zeit < e.von || zeit >= e.bis) continue;
          const falsch = zweige.filter((w) => maschine.wert(w.z, e.gilt, zeit) !== 1);
          // Welcher Zweig zuerst kommt, hängt an der Maschine; der Satz soll es nicht.
          if (falsch.length) return verletzt(e, falsch.map((w) => befund(e, maschine, w.z, zeit)).sort()[0], zeit);
        }

        let weiter = Infinity;
        for (const w of zweige) {
          if (w.naechste) weiter = Math.min(weiter, w.naechste.frist);
        }
        if (naechsterSchritt < folgeSchritte.length) weiter = Math.min(weiter, folgeSchritte[naechsterSchritt].bei);
        for (const e of erwartet) {
          if (e.von > zeit) weiter = Math.min(weiter, e.von);
        }
        // Am Ende wird nur noch gerechnet, wenn dort ein Schritt steht: Beurteilt wird dort nichts mehr.
        const fertig = weiter > ende || (weiter === ende && letzterSchritt !== ende);

        // Ein `einmal`-Fenster ohne Zeugen scheitert an seinem Ende, bevor dort etwas geschieht.
        while (geschlossen < einmalige.length && (fertig || einmalige[geschlossen].bis <= weiter)) {
          const i = geschlossen++;
          const ohne = zweige.find((w) => w.marken[i] !== '1');
          if (ohne) return verletzt(einmalige[i], befund(einmalige[i], maschine, ohne.z, zeit), einmalige[i].bis);
        }
        if (fertig) return { erfuellt: true, spur: [], grund: null };
        zeit = weiter;
        zweige = zweige.map(beginneZeitpunkt);
      }
    }

    try {
      return yield* rechne();
    } catch (e) {
      if (!e || typeof e.satz !== 'string') throw e;
      return nichtErfuellt(e.satz);
    }
  }

  function unbemerktSatz(aenderung, kennung, unbemerkt) {
    const satz = (zusatz) => aenderung.meldung + ' ' + kennung + ' (' + aenderung.wo + zusatz + ')';
    if (aenderung.varianten.every((v) => v.name === null)) return aenderung.varianten.some(unbemerkt) ? satz('') : null;
    const namen = aenderung.varianten.filter(unbemerkt).map((v) => v.name);
    return namen.length ? satz(': ' + namen.join(', ')) : null;
  }

  return { pruefeForm: pruefeForm, pruefe: pruefe, schritte: schritte, unbemerktSatz: unbemerktSatz };
});
