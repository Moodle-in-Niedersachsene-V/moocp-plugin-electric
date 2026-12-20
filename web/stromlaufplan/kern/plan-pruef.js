/*
 * Prüfkern des Stromlaufplans: bewertet einen Plan nach seinem Verhalten. Die Aufgabe nennt Betriebsmittel und
 * Anforderungen; die Suche (ElektroErkundung) geht über alle Zustände, die der Simulationskern (PlanSim) erreicht, und
 * der Bericht hat die Form des Berichts der Logikaufgabe. Punkte gibt es nur für das, was der Plan tut
 * (docs/adr/0009-punkte-nur-nach-verhalten.md); keine Regel kennt eine Lösung oder eine Aufgabe.
 *
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanPruef; dort müssen
 * kern/plan-bibliothek.js, kern/plan-sim.js, gemeinsam/kern/erkundung.js und gemeinsam/kern/ausdruck.js vorher
 * geladen sein). Rein und deterministisch: keine Uhr, kein Zufall, kein DOM.
 *
 * Fehlerarten wie in plan-sim.js: Eine Aufgabe, die sich nicht bewerten lässt, ist ein Eingabefehler und liefert
 * { fehler: 'Satz' } statt eines Ergebnisses; ein Plan mit Fehlern ist keiner, er bekommt einen Bericht mit
 * gueltig false und 0 Punkten. Ein Verhalten, das niemand angemeldet hat, wirft eine Ausnahme mit dem Präfix
 * `PlanPruef:`.
 *
 *   pruefeAufgabe(aufgabe) → [Satz]
 *       Was die Bewertung an der Aufgabe nicht lesen kann: Betriebsmittel ohne Kennzeichen oder Art, doppelte oder
 *       unlesbare Kennzeichen, das reservierte Wort `kurzschluss` als Kennzeichen, mehr als 10 Quellen, keine
 *       Anforderungen, Anforderungen, die sich nicht lesen lassen (unbekannter Name, unbekannte Voraussetzung).
 *   quellen(aufgabe) → [{ kennzeichen, art, ort }]
 *       Die Ereignisquellen in der Reihenfolge der Betriebsmittel der Aufgabe. `ort` ist 'bet' (Taster, Schalter,
 *       Not-Halt, Grenztaster, Näherungsschalter: umschalten), 'ausg' (Schutzorgan: auslösen oder zurücksetzen) oder
 *       'zeit' (Zeitrelais: Ablauf der Zeit). Die Nummern in Start und Ablauf eines Gegenbeispiels zählen ab 1 in dieser
 *       Liste. Bei einer Aufgabe mit Fehlern ist die Liste leer.
 *   aufgabeDaten(aufgabe) → daten oder { fehler }
 *       Die gelesene Aufgabe; sie darf für mehrere Pläne derselben Aufgabe wiederverwendet werden.
 *   bericht(aufgabe, schaltung, optionen) → bericht oder { fehler }
 *       Bewertet einen Plan in einem Zug (für QuickJS).
 *   starteBewertung(aufgabe, schaltung, optionen) → suche oder { fehler }
 *       Dieselbe Bewertung als Suche, die sich in Scheiben rechnen lässt: suche.laufe(bisMs, jetzt),
 *       suche.laufeSchritte(anzahl) (beide wie bei ElektroErkundung, sie liefern true, wenn die Suche fertig ist),
 *       suche.fertig und suche.bericht (null, bis die Suche fertig ist).
 *       optionen: { daten (aus aufgabeDaten), grenze (größte Zahl verschiedener Zustände, Standard GRENZE) }.
 *   maschine(daten, anlage) → Maschine für ElektroErkundung über PlanSim (zum Beispiel für den Vergleich zweier Pläne)
 *
 * Beobachtungsgrößen: der Name einer Größe ist das Kennzeichen des Betriebsmittels der Aufgabe.
 *   taster, schalter, not_halt, grenztaster, naeherungsschalter   betätigt; oeffner(X), schliesser(X)
 *   sicherung, leitungsschutzschalter, motorschutzschalter, motorschutzrelais   ausgelöst
 *   schuetz, zeitrelais_anzug, zeitrelais_abfall                  angezogen (Kontakte umgeschaltet)
 *   leuchte                                                       leuchtet
 *   motor3                                                        läuft; rechts(X), links(X)
 *   motor6                                                        läuft; rechts(X), links(X), stern(X), dreieck(X)
 *   kurzschluss (reserviert)                                      im Schritt trat ein Kurzschluss auf oder er besteht
 * oeffner(X) und schliesser(X) sind je Plan konstant: X hat mindestens ein Kontaktsymbol, dessen Anschlüsse alle
 * angeschlossen sind, und alle solchen Symbole sind Öffner (Schließer). Ein Betriebsmittel der Aufgabe, das der Plan
 * nicht hat (oder mit anderer Art hat), liefert immer 0. Betriebsmittel, die der Plan zusätzlich hat, betätigt die
 * Suche nie und die Anforderungen sehen sie nicht. Eine Anforderung, die ein solches fehlendes Betriebsmittel nennt,
 * ist nie erfüllt (Bericht: `fehlt`): Was es nicht gibt, hält nichts ein, auch nicht, weil es immer 0 bleibt.
 *
 * Bericht: { gueltig, fehler, punkte, hoechstpunkte, schwingt, zustaende, ms (immer 0: der Kern liest keine Uhr),
 *            hinweise [Satz], ergebnisse: [{ id, text, punkte, art, kategorie?, regel?, erfuellt, erreicht,
 *              nicht_angerechnet, grund, grund_id,        // erfüllt, aber 0 Punkte
 *              start, ablauf, gegenbeispiel,              // nur bei verletzter „immer“-Anforderung
 *              fehlt,                                     // nur wenn die Zeile ein Betriebsmittel nennt, das der Plan nicht hat
 *              verstoesse }] }                            // nur bei Formregeln
 *   ergebnisse[0] ist die eingebaute Anforderung „stabil“. start ist die Liste der Quellennummern (ab 1) der Schalter
 *   und Sensoren, die beim Einschalten auf Ein stehen, ablauf die Liste von [Quellennummer, Wert]: Wert 1 betätigt,
 *   eingeschaltet, ausgelöst oder abgelaufen, Wert 0 losgelassen, ausgeschaltet oder zurückgesetzt.
 *   Formregeln (art 'form') wertet dieser Kern nicht aus: Ihre Zeilen stehen im Bericht mit erfuellt false und
 *   0 Punkten.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) {
    module.exports = fabrik(
      require('./plan-bibliothek.js'),
      require('./plan-sim.js'),
      require('../../gemeinsam/kern/erkundung.js'),
      require('../../gemeinsam/kern/ausdruck.js')
    );
  } else wurzel.PlanPruef = fabrik(wurzel.PlanBibliothek, wurzel.PlanSim, wurzel.ElektroErkundung, wurzel.ElektroAusdruck);
})(typeof self !== 'undefined' ? self : this, function (PlanBibliothek, PlanSim, ElektroErkundung, ElektroAusdruck) {
  'use strict';

  if (!PlanBibliothek) throw new Error('PlanPruef: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');
  if (!PlanSim) throw new Error('PlanPruef: PlanSim (kern/plan-sim.js) muss vorher geladen sein.');
  if (!ElektroErkundung) throw new Error('PlanPruef: ElektroErkundung (gemeinsam/kern/erkundung.js) muss vorher geladen sein.');
  if (!ElektroAusdruck) throw new Error('PlanPruef: ElektroAusdruck (gemeinsam/kern/ausdruck.js) muss vorher geladen sein.');

  /** Höchstzahl untersuchter Zustände, wie bei der Logikaufgabe. */
  const GRENZE = 100000;
  /** Mehr Quellen machen den Zustandsraum zu groß, die Prüfung zu langsam (Messung im Ticket 26). */
  const MAX_QUELLEN = 10;
  /** Der Name der Größe „Kurzschluss“; kein Betriebsmittel darf so heißen. */
  const KURZSCHLUSS = 'kurzschluss';
  const SCHALTEND = ['schalter', 'not_halt', 'grenztaster', 'naeherungsschalter'];
  /** Namen in Anforderungen: Buchstabe mit Ziffern, davor darf eine Anlagenziffer stehen (`Q1`, `1Q1`). */
  const NAMENMUSTER = '[0-9]*[A-Za-z][A-Za-z0-9_]*';
  /**
   * Aus so vielen Zuständen (die ersten der Breitensuche) werden die Diagnosen der Verbraucher gesammelt: Sie sollen
   * den Aufbau erklären, nicht jeden Zustand untersuchen.
   */
  const MAX_DIAGNOSESTELLUNGEN = 200;
  const MELDUNG_ZU_VIELE_QUELLEN = 'Mehr als ' + MAX_QUELLEN + ' Betätigungen und Schutzorgane: Die Prüfung wird zu langsam.';

  const STABIL = { id: 'stabil', text: 'Die Schaltung schwingt nicht (kein Ausgang schaltet ständig hin und her).', punkte: 0 };
  /** Grund einer „immer“-Anforderung `A -> B`, deren Bedingung A im Plan nie eintritt. */
  const GRUND_NIE = 'Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung nie vor.';

  // ------------------------------------------------------------------
  // Allgemeines
  // ------------------------------------------------------------------
  function istObjekt(v) {
    return v !== null && typeof v === 'object' && !Array.isArray(v);
  }

  function istText(v) {
    return typeof v === 'string' && v.trim() !== '';
  }

  function leererPlan() {
    return { bauteile: [], leitungen: [] };
  }

  /** Die Arten der Betriebsmittel (`antrieb` der Bibliothek), deren Zeile `passt`, ohne Doppelte. */
  function antriebe(passt) {
    const arten = [];
    PlanBibliothek.typen().forEach((e) => {
      if (typeof e.antrieb === 'string' && passt(e) && arten.indexOf(e.antrieb) < 0) arten.push(e.antrieb);
    });
    return arten;
  }

  /** Wo die Quelle einer Art im Zustand liegt: 'bet', 'ausg' oder 'zeit'; null bei einer Art ohne Quelle. */
  function ortDerArt(art) {
    if (PlanBibliothek.HAND_UND_SENSOR.indexOf(art) >= 0) return 'bet';
    if (antriebe((e) => e.rolle === 'schutz').indexOf(art) >= 0) return 'ausg';
    if (antriebe((e) => e.rolle === 'spule' && e.verzoegerung !== null).indexOf(art) >= 0) return 'zeit';
    return null;
  }

  /** Der Platz der Liste des Zustands, in der die Quelle eines Orts steht. */
  function listeDesOrts(ort) {
    return ort === 'zeit' ? 'an' : ort;
  }

  // ------------------------------------------------------------------
  // Aufgabe lesen
  // ------------------------------------------------------------------
  const FUNKTIONEN = {
    oeffner: PlanBibliothek.HAND_UND_SENSOR,
    schliesser: PlanBibliothek.HAND_UND_SENSOR,
    rechts: ['motor3', 'motor6'],
    links: ['motor3', 'motor6'],
    stern: ['motor6'],
    dreieck: ['motor6'],
  };

  function pruefeBetriebsmittelEintrag(a, nr, arten, fehler) {
    if (!istObjekt(a)) {
      fehler.push('Betriebsmittel Nr. ' + nr + ': Es fehlen Kennzeichen und Art.');
      return;
    }
    if (!istText(a.kennzeichen)) fehler.push('Betriebsmittel Nr. ' + nr + ': Es fehlt das Kennzeichen.');
    if (arten.indexOf(a.art) < 0) {
      const wer = istText(a.kennzeichen) ? a.kennzeichen.trim() : 'Nr. ' + nr;
      fehler.push('Betriebsmittel ' + wer + ': Die Art „' + a.art + '“ gibt es nicht.');
    }
  }

  /** Die Betriebsmittel der Aufgabe, wie `uebersetze` sie nach Kennzeichen ordnet; `fehler` bekommt, was fehlt. */
  function liesBetriebsmittel(aufgabe, fehler) {
    const roh = Array.isArray(aufgabe.betriebsmittel) ? aufgabe.betriebsmittel : [];
    if (roh.length === 0) fehler.push('Die Aufgabe nennt keine Betriebsmittel.');
    const arten = antriebe(() => true);
    roh.forEach((a, i) => pruefeBetriebsmittelEintrag(a, i + 1, arten, fehler));
    if (fehler.length > 0) return [];
    const gelesen = PlanSim.uebersetze(aufgabe, leererPlan()).betriebsmittel.map((bm) => ({
      kennzeichen: bm.kennzeichen,
      art: bm.art,
    }));
    if (gelesen.length < roh.length) {
      fehler.push('Jedes Betriebsmittel braucht ein eigenes Kennzeichen: nicht leer und nicht doppelt.');
      return [];
    }
    return gelesen;
  }

  function quellenAus(betriebsmittel) {
    const liste = [];
    betriebsmittel.forEach((b) => {
      const ort = ortDerArt(b.art);
      if (ort !== null) liste.push({ kennzeichen: b.kennzeichen, art: b.art, ort: ort });
    });
    return liste;
  }

  /**
   * Der Namensraum der Aufgabe für den Parser und die Beobachtungsgrößen. `slots[k]` erklärt die Stelle k des
   * Beobachtungsvektors: { wie, kennzeichen, art }; wie ist 'wert' (die Größe des Betriebsmittels), 'kurzschluss' oder
   * der Name der Funktion (oeffner, rechts, …). Die ersten Stellen gehören den Betriebsmitteln in der Reihenfolge der
   * Aufgabe, danach kommt der Kurzschluss, danach die Funktionsaufrufe in der Reihenfolge, in der der Parser sie liest.
   */
  function baueNamensraum(betriebsmittel) {
    const namen = new Map();
    const slots = [];
    const nachName = new Map();
    betriebsmittel.forEach((b) => {
      nachName.set(b.kennzeichen, b);
      slots.push({ wie: 'wert', kennzeichen: b.kennzeichen, art: b.art });
      namen.set(b.kennzeichen, { art: 'a', k: slots.length - 1 });
    });
    const aufrufe = new Map();
    const slotFuer = (funktion, name) => {
      const schluessel = funktion + '(' + name + ')';
      if (!aufrufe.has(schluessel)) {
        slots.push({ wie: funktion, kennzeichen: name, art: nachName.get(name).art });
        aufrufe.set(schluessel, { art: 'a', k: slots.length - 1 });
      }
      return aufrufe.get(schluessel);
    };
    slots.push({ wie: 'kurzschluss', kennzeichen: KURZSCHLUSS, art: null });
    if (!namen.has(KURZSCHLUSS)) namen.set(KURZSCHLUSS, { art: 'a', k: slots.length - 1 });
    const funktionen = {};
    Object.keys(FUNKTIONEN).forEach((f) => {
      funktionen[f] = (arg) => (nachName.has(arg) && FUNKTIONEN[f].indexOf(nachName.get(arg).art) >= 0 ? slotFuer(f, arg) : null);
    });
    return { namen: namen, slots: slots, optionen: { funktionen: funktionen, muster: NAMENMUSTER } };
  }

  /** Meldet jedes Kennzeichen, das der Parser nicht als genau diesen Namen liest (Stichwort, Funktion, falsche Zeichen). */
  function pruefeKennzeichen(betriebsmittel, raum, fehler) {
    betriebsmittel.forEach((b) => {
      if (b.kennzeichen === KURZSCHLUSS) {
        fehler.push('„' + KURZSCHLUSS + '“ ist ein reservierter Name und darf kein Kennzeichen sein.');
        return;
      }
      let baum = null;
      // Ein Kennzeichen, das der Parser ablehnt, ist die Meldung selbst; die Ausnahme sagt nichts Weiteres.
      try {
        baum = ElektroAusdruck.parse(b.kennzeichen, raum.namen, raum.optionen);
      } catch (e) {
        baum = null;
      }
      if (baum === null || baum.op !== 'var' || baum.v !== raum.namen.get(b.kennzeichen)) {
        fehler.push(
          'Betriebsmittel ' + b.kennzeichen + ': Das Kennzeichen lässt sich in Anforderungen nicht schreiben ' +
            '(ein Buchstabe mit Ziffern, davor darf eine Anlagenziffer stehen, und kein Stichwort der Sprache).'
        );
      }
    });
  }

  function zeilenName(a, nr) {
    return 'Anforderung ' + (istText(a.id) ? a.id : 'Nr. ' + nr);
  }

  function pruefePunkte(a, name, fehler) {
    if (a.punkte !== undefined && !(Number.isInteger(a.punkte) && a.punkte >= 0)) {
      fehler.push(name + ': Die Punkte müssen eine ganze Zahl ab 0 sein.');
    }
  }

  /** Die Kennzeichen der Betriebsmittel, die ein Ausdruck liest (ohne den Kurzschluss), ohne Doppelte, in Leserichtung. */
  function betriebsmittelIn(baum, slots) {
    const namen = [];
    const lies = (b) => {
      if (b === undefined || b === null) return;
      if (b.v !== undefined && slots[b.v.k].wie !== 'kurzschluss' && namen.indexOf(slots[b.v.k].kennzeichen) < 0) {
        namen.push(slots[b.v.k].kennzeichen);
      }
      [b.x, b.l, b.r].forEach(lies);
    };
    lies(baum);
    return namen;
  }

  /** Liest den Ausdruck einer Verhaltensanforderung; bei einem Fehler im Ausdruck null und ein Satz in `fehler`. */
  function liesAusdruck(a, name, raum, fehler) {
    if (typeof a.ausdruck !== 'string') {
      fehler.push(name + ': Es fehlt der Ausdruck.');
      return null;
    }
    try {
      return ElektroAusdruck.parse(a.ausdruck, raum.namen, raum.optionen);
    } catch (e) {
      fehler.push(name + ': ' + e.message);
      return null;
    }
  }

  /** Die gelesene Zeile einer Anforderung (ohne die Voraussetzungen, die erst nach allen Zeilen aufgelöst werden). */
  function liesZeile(a, nr, raum, fehler) {
    const name = zeilenName(a, nr);
    if (!istText(a.id)) fehler.push(name + ': Es fehlt die Kennung (id).');
    if (['immer', 'erreichbar', 'form'].indexOf(a.art) < 0) fehler.push(name + ': Die Art „' + a.art + '“ gibt es nicht.');
    pruefePunkte(a, name, fehler);
    const zeile = {
      id: a.id,
      art: a.art,
      text: typeof a.text === 'string' ? a.text : undefined,
      kategorie: typeof a.kategorie === 'string' ? a.kategorie : undefined,
      regel: a.art === 'form' ? a.regel : undefined,
      punkte: Number.isInteger(a.punkte) && a.punkte >= 0 ? a.punkte : 0,
      baum: null,
      bedingung: null,
      genannt: [],
      voraus: [],
    };
    if (a.art === 'form' && !istText(a.regel)) fehler.push(name + ': Es fehlt die Regel.');
    if (a.art === 'immer' || a.art === 'erreichbar') {
      zeile.baum = liesAusdruck(a, name, raum, fehler);
      if (zeile.baum !== null) zeile.genannt = betriebsmittelIn(zeile.baum, raum.slots);
      // Eine Implikation auf oberster Ebene zählt nur, wenn ihre Bedingung im Plan eintreten kann.
      if (zeile.baum !== null && a.art === 'immer' && zeile.baum.op === '->') zeile.bedingung = zeile.baum.l;
    }
    return zeile;
  }

  function loeseVoraussetzungen(roh, zeilen, fehler) {
    const index = new Map();
    zeilen.forEach((z, k) => {
      if (istText(z.id)) {
        if (index.has(z.id)) fehler.push('Die Kennung ' + z.id + ' kommt bei mehreren Anforderungen vor.');
        else index.set(z.id, k);
      }
    });
    roh.forEach((a, k) => {
      if (a.setzt_voraus === undefined) return;
      const name = zeilenName(a, k + 1);
      if (!Array.isArray(a.setzt_voraus)) {
        fehler.push(name + ': setzt_voraus muss eine Liste von Kennungen sein.');
        return;
      }
      a.setzt_voraus.forEach((v) => {
        if (index.has(v)) zeilen[k].voraus.push(index.get(v));
        else fehler.push(name + ': Die Voraussetzung ' + v + ' gibt es nicht.');
      });
    });
  }

  function liesAnforderungen(aufgabe, raum, fehler) {
    const roh = Array.isArray(aufgabe.anforderungen) ? aufgabe.anforderungen : [];
    if (roh.length === 0) {
      fehler.push('Die Aufgabe hat keine Anforderungen.');
      return [];
    }
    if (!roh.every(istObjekt)) {
      fehler.push('Jede Anforderung muss ein Objekt sein.');
      return [];
    }
    const zeilen = roh.map((a, k) => liesZeile(a, k + 1, raum, fehler));
    loeseVoraussetzungen(roh, zeilen, fehler);
    return zeilen;
  }

  /**
   * Die Prüfungen der Suche: je Verhaltensanforderung eine, bei einer „immer“-Anforderung `A -> B` dazu eine
   * „erreichbar“-Prüfung der Bedingung. `stelle[k]` sagt, welche Prüfung zur Zeile k gehört: { haupt, bedingung }.
   * Eine „erreichbar“-Anforderung sieht den Zustand, in den der Schritt führt (vorher und nachher sind dort gleich).
   */
  function baueSuchpruefungen(zeilen) {
    const pruefungen = [];
    const stelle = zeilen.map((z) => {
      if (z.baum === null) return null;
      const s = { haupt: pruefungen.length, bedingung: null };
      pruefungen.push(sucheZu(z));
      if (z.bedingung !== null) {
        s.bedingung = pruefungen.length;
        pruefungen.push(bedingungZu(z.bedingung));
      }
      return s;
    });
    return { pruefungen: pruefungen, stelle: stelle };
  }

  function gilt(baum, vorher, nachher) {
    return ElektroAusdruck.werte(baum, { aus: vorher }, { aus: nachher }) === 1;
  }

  function sucheZu(zeile) {
    if (zeile.art === 'immer') return { art: 'immer', pruefe: (vorher, nachher) => gilt(zeile.baum, vorher, nachher) };
    return { art: 'erreichbar', pruefe: (vorher, nachher) => gilt(zeile.baum, nachher, nachher) };
  }

  function bedingungZu(baum) {
    return { art: 'erreichbar', pruefe: (vorher, nachher) => gilt(baum, vorher, nachher) };
  }

  /** Liest die Aufgabe: { fehler: [Satz], daten }; ohne Fehler ist `daten` die gelesene Aufgabe. */
  function liesAufgabe(aufgabe) {
    const fehler = [];
    if (!istObjekt(aufgabe)) return { fehler: ['Die Aufgabe ist kein Objekt.'], daten: null };
    const betriebsmittel = liesBetriebsmittel(aufgabe, fehler);
    const raum = baueNamensraum(betriebsmittel);
    pruefeKennzeichen(betriebsmittel, raum, fehler);
    const quellen = quellenAus(betriebsmittel);
    if (quellen.length > MAX_QUELLEN) fehler.push(MELDUNG_ZU_VIELE_QUELLEN);
    const zeilen = liesAnforderungen(aufgabe, raum, fehler);
    if (fehler.length > 0) return { fehler: fehler, daten: null };
    const such = baueSuchpruefungen(zeilen);
    return {
      fehler: [],
      daten: {
        betriebsmittel: betriebsmittel,
        quellen: quellen,
        slots: raum.slots,
        zeilen: zeilen,
        pruefungen: such.pruefungen,
        stelle: such.stelle,
        hoechstpunkte: zeilen.reduce((s, z) => s + z.punkte, 0),
      },
    };
  }

  function pruefeAufgabe(aufgabe) {
    return liesAufgabe(aufgabe).fehler;
  }

  function aufgabeDaten(aufgabe) {
    const g = liesAufgabe(aufgabe);
    return g.fehler.length > 0 ? { fehler: g.fehler.join(' ') } : g.daten;
  }

  function quellen(aufgabe) {
    const g = liesAufgabe(aufgabe);
    return g.fehler.length > 0 ? [] : g.daten.quellen.map((q) => ({ kennzeichen: q.kennzeichen, art: q.art, ort: q.ort }));
  }

  // ------------------------------------------------------------------
  // Beobachten
  // ------------------------------------------------------------------
  function bmIndexDerAufgabe(anlage, kennzeichen) {
    return anlage.betriebsmittel.findIndex((b) => !b.fremd && b.kennzeichen === kennzeichen);
  }

  /** Ob alle Anschlüsse des Bauteils b mit etwas anderem verbunden sind: einem weiteren Anschluss oder einer Schiene. */
  function alleAngeschlossen(anlage, b) {
    return PlanBibliothek.eintrag(b.typ).anschluesse.every((a) => {
      const netz = b.netze[a.key];
      return netz !== undefined && (anlage.netzAnschluesse[netz].length >= 2 || anlage.netze.leiter[netz].length > 0);
    });
  }

  /** Die Kontaktsymbole des Betriebsmittels bmIndex, deren Anschlüsse alle angeschlossen sind. */
  function wirksameKontakte(anlage, bmIndex) {
    return anlage.bauteile.filter((b) => {
      const e = PlanBibliothek.eintrag(b.typ);
      return b.bm === bmIndex && e.rolle === 'kontakt' && alleAngeschlossen(anlage, b);
    });
  }

  /** 1, wenn es wirksame Kontakte gibt und alle die Ruhelage `ruhe` ('s' oder 'oe') haben, sonst 0. */
  function nurKontakteMit(anlage, bmIndex, ruhe) {
    const kontakte = wirksameKontakte(anlage, bmIndex);
    const alle = kontakte.every((b) => PlanBibliothek.eintrag(b.typ).ruhe === ruhe);
    return kontakte.length > 0 && alle ? 1 : 0;
  }

  /** Wie ein Motor läuft, als Zahl: 1, wenn er läuft und `passt` auf seine Lage zutrifft. */
  function motorLiest(index, passt) {
    return (z, a) => {
      const m = a.motor[index];
      return m !== null && m.laeuft && passt(m) ? 1 : 0;
    };
  }

  function leserDesBetriebsmittels(anlage, index, art) {
    const bm = anlage.betriebsmittel[index];
    if (bm.abwesend) return () => 0;
    if (bm.liste !== null) return (z) => (z[bm.liste][bm.platz] === 1 ? 1 : 0);
    if (art === 'leuchte') return (z, a) => (a.leuchtet[index] === 1 ? 1 : 0);
    return motorLiest(index, () => true);
  }

  function leserDerFunktion(anlage, slot, index) {
    const bm = anlage.betriebsmittel[index];
    if (bm.abwesend) return () => 0;
    const wert = { oeffner: nurKontakteMit(anlage, index, 'oe'), schliesser: nurKontakteMit(anlage, index, 's') };
    if (slot.wie === 'oeffner' || slot.wie === 'schliesser') return () => wert[slot.wie];
    if (slot.wie === 'rechts' || slot.wie === 'links') return motorLiest(index, (m) => m.richtung === slot.wie);
    return motorLiest(index, (m) => m.schaltung === slot.wie);
  }

  /** Je Stelle des Beobachtungsvektors eine Funktion (zustand, auswertung) → 0 oder 1. */
  function leserDerSlots(daten, anlage) {
    return daten.slots.map((slot) => {
      if (slot.wie === 'kurzschluss') return (z) => (z.ks === 1 ? 1 : 0);
      const index = bmIndexDerAufgabe(anlage, slot.kennzeichen);
      if (slot.wie === 'wert') return leserDesBetriebsmittels(anlage, index, slot.art);
      return leserDerFunktion(anlage, slot, index);
    });
  }

  /** Die Ausgänge aller Bauteile mit Innenleben hintereinander, wie PlanSim sie in der Stellung erwartet. */
  function ausgaengeFlach(anlage, z) {
    const aus = [];
    anlage.inneres.forEach((c) => {
      for (let k = 0; k < c.ausgaenge.length; k++) aus.push(z.inneres[c.id].aus[k]);
    });
    return aus;
  }

  function stellungVon(anlage, z) {
    return { bet: z.bet, ausg: z.ausg, an: z.an, aus: ausgaengeFlach(anlage, z) };
  }

  /** Gibt `wert` zurück, wirft aber bei einem Eingabefehler des Simulationskerns: Die Suche gibt ihm nur Gültiges. */
  function ohneFehler(wert) {
    if (wert !== null && typeof wert === 'object' && typeof wert.fehler === 'string') throw new Error('PlanPruef: ' + wert.fehler);
    return wert;
  }

  // ------------------------------------------------------------------
  // Die Maschine für die Suche
  // ------------------------------------------------------------------
  /** Die Quellen der Aufgabe mit ihrem Betriebsmittel im Plan; `vorhanden`: Der Plan hat es mit der Art der Aufgabe. */
  function quellenDerAnlage(daten, anlage) {
    return daten.quellen.map((q, i) => {
      const bm = anlage.betriebsmittel[bmIndexDerAufgabe(anlage, q.kennzeichen)];
      return {
        nr: i + 1,
        kennzeichen: q.kennzeichen,
        art: q.art,
        ort: q.ort,
        bm: bm,
        vorhanden: bm.liste === listeDesOrts(q.ort),
      };
    });
  }

  /** Die Ereignisse eines Zustands in der Reihenfolge der Quellen: Umschalten, Auslösen, ablaufende Zeit. */
  function moeglicheEreignisse(anlage, quellen, z) {
    const ausstehend = new Set(ohneFehler(PlanSim.ereignisse(anlage, z)).map((e) => e.k));
    const liste = [];
    quellen.forEach((q) => {
      if (!q.vorhanden) return;
      if (q.ort === 'zeit') {
        if (ausstehend.has(q.bm.platz)) liste.push({ q: q.nr, art: 'zeit', k: q.bm.platz, wert: 1 });
      } else {
        liste.push({ q: q.nr, art: 'eingang', liste: q.ort, i: q.bm.platz, wert: 1 - z[q.ort][q.bm.platz] });
      }
    });
    return liste;
  }

  /** Das Ereignis der Suche als Ereignis von PlanSim. */
  function simEreignis(e) {
    return e.art === 'zeit' ? { art: 'zeit', k: e.k } : { art: 'eingang', liste: e.liste, i: e.i };
  }

  /**
   * Die Startstellungen: Taster losgelassen, Schutzorgane nicht ausgelöst, jede Kombination der Schalter, des
   * Not-Halts und der Sensoren, der erste Schalter als niedrigstes Bit. Nummer k der Startstellung kennt die
   * Quellen, die bei ihr auf Ein stehen.
   */
  function startSchalter(quellen) {
    return quellen.filter((q) => q.vorhanden && SCHALTEND.indexOf(q.art) >= 0);
  }

  function eingeschalteteQuellen(schalter, k) {
    return schalter.filter((q, j) => Math.floor(k / Math.pow(2, j)) % 2 === 1);
  }

  function startBet(anlage, schalter, k) {
    const bet = anlage.bet.map(() => 0);
    eingeschalteteQuellen(schalter, k).forEach((q) => { bet[q.bm.platz] = 1; });
    return bet;
  }

  function startZustaende(anlage, schalter) {
    const liste = [];
    for (let k = 0; k < Math.pow(2, schalter.length); k++) {
      const r = ohneFehler(PlanSim.einschalten(anlage, { bet: startBet(anlage, schalter, k) }));
      liste.push(r.stabil ? r.zustand : null);
    }
    return liste;
  }

  /**
   * Hält fest, welche Verbraucher je irgendwo aktiv waren, und sammelt die Diagnosen der ersten Stellungen; beides
   * für die Hinweise im Bericht.
   */
  function neuerBeobachter(daten, anlage) {
    const aktiv = daten.slots.map(() => 0);
    const gesehen = new Set();
    const diagnosen = [];
    return {
      beobachtet: (vektor) => vektor.forEach((v, k) => { if (v === 1) aktiv[k] = 1; }),
      stellung: (schluessel, z) => {
        if (gesehen.size >= MAX_DIAGNOSESTELLUNGEN || gesehen.has(schluessel)) return;
        gesehen.add(schluessel);
        const d = ohneFehler(PlanSim.diagnosen(anlage, stellungVon(anlage, z)));
        d.forEach((x) => diagnosen.push(x));
      },
      nieAktiv: (kennzeichen) => aktiv[daten.betriebsmittel.findIndex((b) => b.kennzeichen === kennzeichen)] === 0,
      diagnosen: () => diagnosen,
    };
  }

  /**
   * Die Maschine für ElektroErkundung (Schnittstelle dort beschrieben) über einer Anlage aus `PlanSim.uebersetze`.
   * Zustand der Maschine ist der Zustand von PlanSim; der Schlüssel enthält `ks`, weil `vorher(kurzschluss)` den
   * Schritt davor sieht. Zusätzlich: `quellenListe` (die Quellen mit Betriebsmittel im Plan), `startQuellen(k)` (die
   * Quellen, die in der Startstellung k auf Ein stehen), `beobachter` (siehe neuerBeobachter).
   */
  function maschine(daten, anlage) {
    const quellenListe = quellenDerAnlage(daten, anlage);
    const schalter = startSchalter(quellenListe);
    const leser = leserDerSlots(daten, anlage);
    const beobachter = neuerBeobachter(daten, anlage);
    return {
      quellen: daten.quellen.map((q) => ({ kennzeichen: q.kennzeichen, art: q.art })),
      quellenListe: quellenListe,
      beobachter: beobachter,
      startQuellen: (k) => eingeschalteteQuellen(schalter, k),
      starts: () => startZustaende(anlage, schalter),
      moegliche: (z) => moeglicheEreignisse(anlage, quellenListe, z),
      schritt: (z, e) => {
        const r = ohneFehler(PlanSim.schritt(anlage, z, simEreignis(e)));
        return r.stabil ? r.zustand : null;
      },
      schluessel: (z) => {
        const s = ohneFehler(PlanSim.zustandsSchluessel(anlage, z));
        beobachter.stellung(s, z);
        return s + '|' + z.ks;
      },
      beobachte: (z) => {
        const a = ohneFehler(PlanSim.auswerten(anlage, stellungVon(anlage, z)));
        const vektor = leser.map((l) => l(z, a));
        beobachter.beobachtet(vektor);
        return vektor;
      },
    };
  }

  // ------------------------------------------------------------------
  // Gegenbeispiel in Worten
  // ------------------------------------------------------------------
  function ereignisText(q, e) {
    if (e.art === 'zeit') return 'Die Zeit von ' + q.kennzeichen + ' läuft ab';
    if (q.ort === 'ausg') return q.kennzeichen + (e.wert === 1 ? ' auslösen' : ' zurücksetzen');
    if (q.art === 'schalter') return q.kennzeichen + (e.wert === 1 ? ' einschalten' : ' ausschalten');
    if (q.art === 'not_halt') return q.kennzeichen + (e.wert === 1 ? ' betätigen' : ' entriegeln');
    return q.kennzeichen + (e.wert === 1 ? ' betätigen' : ' loslassen');
  }

  function motorText(m) {
    if (m === null || !m.laeuft) return 'steht';
    return 'läuft ' + m.richtung + (m.schaltung === null ? '' : ' (' + (m.schaltung === 'stern' ? 'Stern' : 'Dreieck') + ')');
  }

  /** Die Betriebsmittel der Aufgabe, die der Plan hat, mit ihrer Anzeige (Index in der Anlage). */
  function sichtbare(anlage, anzeige) {
    const liste = [];
    anlage.betriebsmittel.forEach((bm, i) => {
      if (!bm.fremd && !bm.abwesend) liste.push({ bm: bm, name: bm.kennzeichen, jetzt: anzeige.betriebsmittel[i] });
    });
    return liste;
  }

  /** Was in einem Zustand an ist, in Worten: angezogene Schütze, Leuchten, laufende Motoren, ausgelöste Schutzorgane. */
  function zustandText(anlage, anzeige) {
    const teile = [];
    sichtbare(anlage, anzeige).forEach((s) => {
      if (s.jetzt.angezogen) teile.push(s.name + ' angezogen');
      if (s.jetzt.ausgeloest) teile.push(s.name + ' ausgelöst');
      if (s.jetzt.leuchtet) teile.push(s.name + ' leuchtet');
      if (s.jetzt.motor !== null && s.jetzt.motor.laeuft) teile.push(s.name + ' ' + motorText(s.jetzt.motor));
    });
    if (anzeige.ks) teile.push('Kurzschluss');
    return teile.length > 0 ? teile.join(', ') : 'alles aus';
  }

  function aenderungVon(name, vorher, nachher, e, bm) {
    const teile = [];
    if (vorher.angezogen !== nachher.angezogen) teile.push(name + (nachher.angezogen ? ' zieht an' : ' fällt ab'));
    if (vorher.leuchtet !== nachher.leuchtet) teile.push(name + (nachher.leuchtet ? ' leuchtet' : ' erlischt'));
    if (motorText(vorher.motor) !== motorText(nachher.motor)) teile.push(name + ' ' + motorText(nachher.motor));
    const selbst = e.art === 'eingang' && e.liste === 'ausg' && e.i === bm.platz;
    if (!vorher.ausgeloest && nachher.ausgeloest && !selbst) teile.push(name + ' löst aus');
    return teile;
  }

  /** Was sich durch einen Schritt geändert hat, als Satzteil; ein Kurzschluss steht voran. */
  function aenderungenText(anlage, vorher, nachher, e) {
    const davor = sichtbare(anlage, vorher);
    const teile = [];
    sichtbare(anlage, nachher).forEach((s, k) => {
      aenderungVon(s.name, davor[k].jetzt, s.jetzt, e, s.bm).forEach((t) => teile.push(t));
    });
    const rest = teile.join(', ');
    if (nachher.ks) return rest === '' ? 'Kurzschluss' : 'Kurzschluss: ' + rest;
    return rest === '' ? 'nichts ändert sich' : rest;
  }

  function einschaltenText(m, k) {
    const an = m.startQuellen(k).map((q) => q.kennzeichen);
    return 'Einschalten' + (an.length > 0 ? ' (' + an.join(', ') + ' steht auf Ein)' : '');
  }

  /**
   * Spielt Start und Ablauf eines Gegenbeispiels mit dem Simulationskern nach und beschreibt jeden Schritt. Das
   * Ergebnis: { zeilen, schwingend }; `schwingend` nennt, was ständig hin- und herschaltet, wenn der Ablauf in ein
   * Schwingen führt (der Ablauf endet dann dort).
   */
  function spieleNach(anlage, m, spur) {
    const schalter = startSchalter(m.quellenListe);
    let r = ohneFehler(PlanSim.einschalten(anlage, { bet: startBet(anlage, schalter, spur.startNr) }));
    const zeilen = [];
    let davor = null;
    const buche = (text, e) => {
      if (!r.stabil) {
        zeilen.push(text + ' → Schaltung schwingt');
        return;
      }
      const jetzt = ohneFehler(PlanSim.anzeige(anlage, r.zustand));
      zeilen.push(text + ' → ' + (davor === null ? zustandText(anlage, jetzt) : aenderungenText(anlage, davor, jetzt, e)));
      davor = jetzt;
    };
    buche(einschaltenText(m, spur.startNr), null);
    for (let i = 0; i < spur.ablauf.length && r.stabil; i++) {
      const e = spur.ablauf[i];
      r = ohneFehler(PlanSim.schritt(anlage, r.zustand, simEreignis(e)));
      buche(ereignisText(m.quellenListe[e.q - 1], e), e);
    }
    return { zeilen: zeilen, schwingend: r.stabil ? [] : r.schwingend.slice() };
  }

  // ------------------------------------------------------------------
  // Punkte und Bericht
  // ------------------------------------------------------------------
  /**
   * Hülle der Voraussetzungen von k: alle direkt oder über andere vorausgesetzten Zeilen; Kreise sind erlaubt.
   * `voraus[k]` sind die Indizes der Voraussetzungen von Zeile k.
   */
  function huelle(k, voraus) {
    const h = new Set();
    const offen = voraus[k].slice();
    while (offen.length > 0) {
      const v = offen.shift();
      if (!h.has(v)) {
        h.add(v);
        voraus[v].forEach((x) => offen.push(x));
      }
    }
    return Array.from(h);
  }

  /** Angerechnet: erfüllt (1), und jede Zeile in der Hülle der Voraussetzungen ist erfüllt. */
  function angerechnet(k, erfuellt, voraus) {
    return erfuellt[k] === 1 && huelle(k, voraus).every((v) => erfuellt[v] === 1);
  }

  /** Die Betriebsmittel, die die Zeile nennt und die der Plan nicht (oder mit anderer Art) hat. */
  function fehlendeBetriebsmittel(zeile, anlage) {
    return zeile.genannt.filter((name) => anlage.betriebsmittel[bmIndexDerAufgabe(anlage, name)].abwesend);
  }

  /**
   * Das Urteil über eine Verhaltenszeile: 0 verletzt, 1 erfüllt, 2 nicht verletzt, aber die Bedingung der Implikation
   * tritt nie ein (zählt nicht). Was ein Betriebsmittel nennt, das der Plan nicht hat, ist nie erfüllt: Ein
   * Betriebsmittel, das es nicht gibt, hält nichts ein, auch nicht zufällig (es bleibt immer 0).
   */
  function urteilVon(zeile, stelle, ergebnis, anlage) {
    if (fehlendeBetriebsmittel(zeile, anlage).length > 0) return 0;
    const haupt = ergebnis.pruefungen[stelle.haupt].erfuellt;
    if (zeile.art === 'erreichbar') return haupt ? 1 : 0;
    if (!haupt) return 0;
    return stelle.bedingung !== null && !ergebnis.pruefungen[stelle.bedingung].erfuellt ? 2 : 1;
  }

  /** Das Urteil über alle Zeilen aus dem Ergebnis der Suche; Formregeln wertet dieser Kern nicht aus (0). */
  function urteile(daten, anlage, ergebnis) {
    return daten.zeilen.map((z, k) => (daten.stelle[k] === null ? 0 : urteilVon(z, daten.stelle[k], ergebnis, anlage)));
  }

  function anfName(zeile) {
    return zeile.text || zeile.id;
  }

  /** Die Zeile des Berichts ohne Urteil: was die Aufgabe über die Anforderung sagt. */
  function basisZeile(zeile) {
    const r = { id: zeile.id, text: zeile.text, punkte: zeile.punkte, art: zeile.art };
    if (zeile.kategorie !== undefined) r.kategorie = zeile.kategorie;
    if (zeile.art === 'form') {
      r.regel = zeile.regel;
      r.verstoesse = [];
    }
    return r;
  }

  /** Warum eine erfüllte Zeile mit Punkten nichts zählt: die erste nicht erfüllte Voraussetzung, sonst die Zeile selbst. */
  function grundOhnePunkte(daten, k, erfl) {
    const voraus = daten.zeilen.map((z) => z.voraus);
    const fehlend = huelle(k, voraus).filter((v) => erfl[v] !== 1).sort((x, y) => x - y)[0];
    if (fehlend === undefined) return { grund: erfl[k] === 2 ? GRUND_NIE : 'Voraussetzung fehlt' };
    const z = daten.zeilen[fehlend];
    const grund = erfl[fehlend] === 2
      ? 'Die Situation, die „' + anfName(z) + '“ prüft, kommt in dieser Schaltung nie vor.'
      : '„' + anfName(z) + '“ ist nicht erfüllt.';
    return { grund: grund, grund_id: z.id };
  }

  function mitGegenbeispiel(r, anlage, m, spur) {
    const nachgespielt = spieleNach(anlage, m, spur);
    r.start = m.startQuellen(spur.startNr).map((q) => q.nr);
    r.ablauf = spur.ablauf.map((e) => [e.q, e.wert]);
    r.gegenbeispiel = nachgespielt.zeilen;
    return nachgespielt;
  }

  function stabilZeile(anlage, m, schwingtSpur) {
    const r = Object.assign({ erfuellt: schwingtSpur === null, erreicht: 0 }, STABIL);
    if (schwingtSpur !== null) {
      const nachgespielt = mitGegenbeispiel(r, anlage, m, schwingtSpur);
      r.schwingend = nachgespielt.schwingend;
      r.text = 'Keine Bewertung möglich: Die Schaltung schwingt. ' + (r.schwingend.length > 0
        ? r.schwingend.join(', ') + (r.schwingend.length === 1 ? ' schaltet' : ' schalten') + ' ständig hin und her.'
        : 'Ein Ausgang schaltet ständig hin und her.');
    }
    return r;
  }

  function verhaltensZeile(daten, k, urteil, ergebnis, anlage, m) {
    const zeile = daten.zeilen[k];
    const erfl = urteil.erfl;
    const r = basisZeile(zeile);
    r.erfuellt = erfl[k] !== 0;
    r.erreicht = urteil.schwingt === null && angerechnet(k, erfl, daten.zeilen.map((z) => z.voraus)) ? zeile.punkte : 0;
    const spur = daten.stelle[k] === null ? null : ergebnis.pruefungen[daten.stelle[k].haupt].spur;
    if (zeile.art === 'immer' && erfl[k] === 0 && spur !== null) mitGegenbeispiel(r, anlage, m, spur);
    const fehlt = fehlendeBetriebsmittel(zeile, anlage);
    if (fehlt.length > 0) r.fehlt = fehlt;
    if (r.erfuellt && r.erreicht === 0 && r.punkte > 0) {
      r.nicht_angerechnet = true;
      if (urteil.schwingt !== null) r.grund = 'Die Schaltung schwingt, deshalb ist nichts sicher prüfbar.';
      else Object.assign(r, grundOhnePunkte(daten, k, erfl));
    }
    return r;
  }

  function formZeile(daten, k) {
    return Object.assign(basisZeile(daten.zeilen[k]), { erfuellt: false, erreicht: 0 });
  }

  /** Das Urteil über alle Zeilen; schwingt der Plan, ist nichts prüfbar und jede Verhaltenszeile gilt als erfüllt ohne Punkte. */
  function gesamtUrteil(daten, anlage, ergebnis) {
    const schwingt = ergebnis.status === 'schwingt' ? ergebnis.schwingt : null;
    const erfl = schwingt === null ? urteile(daten, anlage, ergebnis) : daten.zeilen.map((z) => (z.art === 'form' ? 0 : 1));
    return { schwingt: schwingt, erfl: erfl };
  }

  /** Die Hinweise: was der Abgleich mit der Aufgabe meldet, dazu Diagnosen von Verbrauchern, die nie aktiv werden. */
  function hinweiseVon(anlage, m) {
    const texte = anlage.hinweise.slice();
    m.beobachter.diagnosen().forEach((d) => {
      const satz = d.kennzeichen + ': ' + d.text;
      if (m.beobachter.nieAktiv(d.kennzeichen) && texte.indexOf(satz) < 0) texte.push(satz);
    });
    return texte;
  }

  function berichtUngueltig(daten, fehler, zustaende) {
    return {
      gueltig: false,
      fehler: fehler,
      punkte: 0,
      hoechstpunkte: daten.hoechstpunkte,
      schwingt: false,
      zustaende: zustaende,
      ms: 0,
      hinweise: [],
      ergebnisse: [],
    };
  }

  function berichtAusErgebnis(daten, anlage, m, ergebnis) {
    const urteil = gesamtUrteil(daten, anlage, ergebnis);
    const zeilen = daten.zeilen.map((z, k) => (z.art === 'form' ? formZeile(daten, k) : verhaltensZeile(daten, k, urteil, ergebnis, anlage, m)));
    const ergebnisse = [stabilZeile(anlage, m, urteil.schwingt)].concat(zeilen);
    return {
      gueltig: true,
      fehler: [],
      punkte: ergebnisse.reduce((s, r) => s + r.erreicht, 0),
      hoechstpunkte: daten.hoechstpunkte,
      schwingt: urteil.schwingt !== null,
      zustaende: ergebnis.zustaende,
      ms: 0,
      hinweise: hinweiseVon(anlage, m),
      ergebnisse: ergebnisse,
    };
  }

  function berichtZuGrosse(daten, grenze, ergebnis) {
    const satz = 'Prüfkern: Die Schaltung hat mehr als ' + grenze + ' Zustände und lässt sich nicht prüfen.';
    return berichtUngueltig(daten, [satz], ergebnis.zustaende);
  }

  // ------------------------------------------------------------------
  // Bewertung als Suche
  // ------------------------------------------------------------------
  /** Eine Suche, die schon fertig ist, mit diesem Bericht. */
  function fertigeSuche(bericht) {
    return {
      fertig: true,
      laufe: () => true,
      laufeSchritte: () => true,
      bericht: bericht,
    };
  }

  function laufendeSuche(daten, grenze, anlage, m) {
    const s = ElektroErkundung.erkunde(m, daten.pruefungen, grenze);
    const suche = {
      laufe: (bisMs, jetzt) => s.laufe(bisMs, jetzt),
      laufeSchritte: (anzahl) => s.laufeSchritte(anzahl),
    };
    let bericht = null;
    Object.defineProperty(suche, 'fertig', { get: () => s.fertig });
    Object.defineProperty(suche, 'bericht', {
      get: () => {
        if (!s.fertig) return null;
        if (bericht === null) {
          const ergebnis = s.ergebnis;
          bericht = ergebnis.status === 'grenze' ? berichtZuGrosse(daten, grenze, ergebnis) : berichtAusErgebnis(daten, anlage, m, ergebnis);
        }
        return bericht;
      },
    });
    return suche;
  }

  function starteBewertung(aufgabe, schaltung, optionen) {
    const daten = optionen && optionen.daten ? optionen.daten : aufgabeDaten(aufgabe);
    if (daten.fehler !== undefined) return { fehler: daten.fehler };
    const grenze = optionen && Number.isInteger(optionen.grenze) ? optionen.grenze : GRENZE;
    const anlage = PlanSim.uebersetze(aufgabe, schaltung);
    if (anlage.fehler.length > 0) return fertigeSuche(berichtUngueltig(daten, anlage.fehler, 0));
    return laufendeSuche(daten, grenze, anlage, maschine(daten, anlage));
  }

  function bericht(aufgabe, schaltung, optionen) {
    const suche = starteBewertung(aufgabe, schaltung, optionen);
    if (suche.fehler !== undefined) return suche;
    suche.laufe();
    return suche.bericht;
  }

  return { GRENZE, MAX_QUELLEN, KURZSCHLUSS, STABIL, pruefeAufgabe, quellen, aufgabeDaten, maschine, starteBewertung, bericht };
});
