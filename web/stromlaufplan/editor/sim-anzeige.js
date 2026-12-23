/*
 * Was die Simulation im Stromlaufplan-Editor dem Menschen sagt und in welcher Reihenfolge sie ihm die Bauteile zeigt
 * (global PlanSimAnzeige, reine Logik ohne DOM, läuft im Browser und in QuickJS). Die Daten kommen aus PlanSim.anzeige
 * (dazu die Felder der SimSteuerung: restzeiten, ohneZeit, kurzschlussNetze, kurzschlussAusloeser). Wird nach
 * kern/plan-sim.js, editor/sim-steuerung.js und kern/plan-bibliothek.js geladen.
 *
 *   MAX_HINWEISE                       so viele Hinweise zeigt das Band; die übrigen werden gezählt
 *   namenListe(namen)                  „L1, L2 und N“
 *   potentialArt(potentiale, frueher)  { klasse, text }: Farbe der Leitung und Hinweis beim Zeigen für einen Knoten;
 *                                      `frueher` sind die Leiter eines Kurzschlusses, der schon vorbei ist, oder null
 *   kurzschlussKnoten(a)               die Leiter der Knoten mit Kurzschluss, je Knoten als „L1 und N“
 *   kurzschlussText(a, frueher)        der Satz des Kurzschlussbandes, leer ohne Kurzschluss
 *   restText(sekunden)                 „noch 2,5 s“
 *   bedienText(info, a)                was ein Klick oder Druck auf das Betriebsmittel `info` bewirkt
 *   bedienbar(anlage, eintraege)       Kennung eines Bauteils → Eintrag seines Betriebsmittels (alle seine Teile teilen ihn)
 *   reihenfolge(bedienbar, lageVon)    die bedienbaren Betriebsmittel von links nach rechts, in einer Spalte von oben nach
 *                                      unten (die Reihenfolge von Tab und Pfeiltasten); `lageVon(id)` gibt { x, y }
 *   kurzNetze(a)                       Map Knoten → Leiter für alle Knoten, in denen ein Kurzschluss war
 *   zustandFuer(b, a, eintrag, kurzNetze)  der Zustand für das Symbol des Bauteils b (siehe symbole.js)
 *   bandInhalt(a, ctx)                 { frueher, kurz, infos, mehr }: der Text des Kurzschlussbandes und die Hinweise
 *   startFehler(fehler)                der Satz, wenn die Simulation nicht startet
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const PlanSim = global.PlanSim;
  if (!Bib || !PlanSim) throw new Error('PlanSimAnzeige: PlanBibliothek und PlanSim (kern/) müssen vorher geladen sein.');

  const MAX_HINWEISE = 5;
  const MAX_STARTFEHLER = 3;
  const istKurzschlussKnoten = PlanSim.istKurzschluss;

  /** „L1, L2 und N“ aus einer Liste von Namen. */
  function namenListe(namen) {
    if (namen.length < 2) return namen.join('');
    return namen.slice(0, -1).join(', ') + ' und ' + namen[namen.length - 1];
  }

  /** Klasse (Farbe der Leitung) und Text (Hinweis beim Zeigen) für einen Knoten mit diesen Potentialen. */
  function potentialArt(potentiale, fruehererKurzschluss) {
    if (fruehererKurzschluss) return { klasse: 'sp-pot-kurz', text: 'Kurzschluss, hier waren ' + namenListe(fruehererKurzschluss) + ' verbunden' };
    if (istKurzschlussKnoten(potentiale)) return { klasse: 'sp-pot-kurz', text: 'Kurzschluss, hier sind ' + namenListe(potentiale) + ' verbunden' };
    if (!potentiale.length) return { klasse: '', text: 'ohne Spannung' };
    if (potentiale.length === 1 && PlanSim.PHASEN.indexOf(potentiale[0]) >= 0) return { klasse: 'sp-pot-phase', text: 'Außenleiter ' + potentiale[0] };
    if (potentiale.length === 1 && potentiale[0] === 'PE') return { klasse: 'sp-pot-pe', text: 'Schutzleiter PE' };
    return { klasse: 'sp-pot-n', text: potentiale.length === 1 ? 'Neutralleiter N' : 'Neutralleiter N, mit PE verbunden' };
  }

  /** Die Leiter der Knoten, in denen die Anzeige a einen Kurzschluss zeigt, je Knoten als „L1 und N“. */
  function kurzschlussKnoten(a) {
    const knoten = [];
    a.netze.concat(a.kurzschlussNetze || []).forEach((potentiale) => {
      const text = namenListe(potentiale);
      if (istKurzschlussKnoten(potentiale) && knoten.indexOf(text) < 0) knoten.push(text);
    });
    return knoten;
  }

  /**
   * Der Satz des Kurzschlussbandes; leer, wenn es keinen gibt. Ein Kurzschluss, der Schutzorgane ausgelöst hat, bleibt im
   * Band, solange sie ausgelöst sind: `frueher` ist, zwischen welchen Leitern er war (oder ''), null, wenn es keinen gab.
   * Genannt werden nur die Schutzorgane, die der Kurzschluss ausgelöst hat (`kurzschlussAusloeser`), nicht ein von Hand
   * ausgelöstes.
   */
  function kurzschlussText(a, frueher) {
    const jetzt = a.ks || a.kurzschlussBleibt;
    const ursache = a.kurzschlussAusloeser || [];
    if (!jetzt && !(frueher !== null && ursache.length)) return '';
    const knoten = kurzschlussKnoten(a);
    const zwischen = knoten.length ? knoten[0] : frueher !== null ? frueher : '';
    const text = 'Kurzschluss' + (zwischen !== '' ? ' zwischen ' + zwischen : '');
    if (a.ungeschuetzt) return text + ': Kein Schutzorgan löst aus, die Verbindung bleibt bestehen.';
    if (ursache.length) return text + ': ' + namenListe(ursache) + (ursache.length === 1 ? ' hat' : ' haben') + ' ausgelöst. Anklicken setzt zurück.';
    return text + '.';
  }

  /** Die Restzeit eines laufenden Zeitrelais, mit einer Nachkommastelle: Ob es anzieht oder abfällt, zeigen Symbol und Verhalten. */
  function restText(sekunden) {
    return 'noch ' + (Math.round(sekunden * 10) / 10).toFixed(1).replace('.', ',') + ' s';
  }

  /** Was ein Klick oder Druck auf das Betriebsmittel `info` bewirkt, mit seinem Stand in der Anzeige `a`. */
  function bedienText(info, a) {
    const bm = a.betriebsmittel[info.bm];
    const wer = info.kennzeichen !== '' ? info.typName + ' ' + info.kennzeichen : info.typName;
    if (info.liste === 'ausg') return wer + ': ' + (bm.ausgeloest ? 'ausgelöst. Anklicken setzt es zurück.' : 'Anklicken löst es aus.');
    const ein = bm.betaetigt;
    switch (info.art) {
      case 'taster': return wer + ': Gedrückt halten betätigt ihn, beim Loslassen springt er zurück.';
      case 'schalter': return wer + (ein ? ': eingeschaltet. Anklicken schaltet aus.' : ': ausgeschaltet. Anklicken schaltet ein.');
      case 'not_halt': return wer + (ein ? ': betätigt. Anklicken gibt ihn frei.' : ': Anklicken betätigt ihn.');
      case 'grenztaster': return wer + (ein ? ': betätigt. Anklicken gibt ihn frei.' : ': Anklicken betätigt ihn, als führe etwas dagegen.');
      default: return wer + (ein ? ': schaltet, Metall ist nah. Anklicken nimmt es weg.' : ': schaltet nicht. Anklicken bringt Metall in die Nähe.');
    }
  }

  /** Die Teile der Anlage, die sich bedienen lassen: Kennung eines Bauteils → Eintrag seines Betriebsmittels. */
  function bedienbar(anlage, eintraege) {
    const karte = new Map();
    anlage.betriebsmittel.forEach((bm, index) => {
      if (bm.abwesend || (bm.liste !== 'bet' && bm.liste !== 'ausg') || !bm.haupt.length) return;
      const hauptEintrag = eintraege.get(bm.haupt[0]);
      const info = {
        bm: index, liste: bm.liste, platz: bm.platz, art: bm.art, kennzeichen: bm.kennzeichen, haupt: bm.haupt[0],
        typName: Bib.eintrag(hauptEintrag.typ).name, ids: bm.haupt.concat(bm.abhaengige),
      };
      info.ids.forEach((id) => karte.set(id, info));
    });
    return karte;
  }

  /** Die bedienbaren Betriebsmittel in der Reihenfolge, in der Tab und die Pfeiltasten sie durchlaufen. */
  function reihenfolge(karte, lageVon) {
    const infos = Array.from(new Set(karte.values()));
    infos.sort((p, q) => (lageVon(p.haupt).x - lageVon(q.haupt).x) || (lageVon(p.haupt).y - lageVon(q.haupt).y));
    return infos;
  }

  /**
   * Die Knoten, in denen ein Kurzschluss war, solange das Band ihn noch nennt: Löst ein Schutzorgan aus, ist der
   * Kurzschluss vorbei, die Anlage aber nicht ohne Folgen; die Leitungen bleiben in der Farbe des Kurzschlusses.
   */
  function kurzNetze(a) {
    const karte = new Map();
    (a.kurzschlussNetze || []).forEach((potentiale, index) => {
      if (istKurzschlussKnoten(potentiale)) karte.set(index, potentiale.slice());
    });
    return karte;
  }

  /** Der Zustand für das Symbol des Bauteils b aus der Anzeige a (siehe symbole.js). */
  function zustandFuer(b, a, eintrag, kurz) {
    const z = {};
    if (!eintrag) return z;
    const kontakt = a.kontakte[b.id];
    if (kontakt) z.geschlossen = kontakt[0] === true;
    if (eintrag.bm >= 0) {
      const bm = a.betriebsmittel[eintrag.bm];
      z.betaetigt = bm.betaetigt || bm.angezogen;
      z.erregt = bm.erregt;
      z.leuchtet = bm.leuchtet;
      z.ausgeloest = bm.ausgeloest;
      if (bm.motor) z.motor = bm.motor;
    }
    const knoten = Object.keys(eintrag.netze).map((k) => eintrag.netze[k]);
    if (knoten.some((n) => istKurzschlussKnoten(a.netze[n] || [])) || knoten.some((n) => kurz.has(n))) z.kurzschluss = true;
    return z;
  }

  /**
   * Kurzschlussband und Hinweise. `ctx`: { frueher (zwischen welchen Leitern ein Kurzschluss war, oder null), schwingt,
   * schwingendeNamen, wettlauf (die Namen derer, die um die Wette geschaltet haben; darf fehlen), hinweise (die Hinweise
   * der Anlage) }. Gibt { frueher, kurz, infos, mehr } zurück: `infos` sind die
   * gezeigten Hinweise, `mehr` die Zahl der weiteren.
   */
  function bandInhalt(a, ctx) {
    let frueher = ctx.frueher;
    if (a.ks || a.kurzschlussBleibt) frueher = kurzschlussKnoten(a)[0] || '';
    else if (!(a.kurzschlussAusloeser || []).length) frueher = null;
    let kurz = kurzschlussText(a, frueher);
    if (ctx.schwingt) {
      const namen = ctx.schwingendeNamen;
      kurz = 'Die Schaltung schwingt' + (namen.length ? ': ' + namenListe(namen) + ' schalten ständig um' : '') + ' und steht still. „Zurücksetzen“ beginnt von vorn.';
    }
    const infos = [];
    const wettlauf = ctx.wettlauf || [];
    if (wettlauf.length) infos.push(namenListe(wettlauf) + ': Wer hier zuerst schaltet, steht nicht fest. Die Simulation zeigt einen der möglichen Ausgänge.');
    if (a.ausgeloest.length && kurz === '') infos.push('Ausgelöst: ' + namenListe(a.ausgeloest) + '. Anklicken setzt zurück.');
    a.diagnosen.forEach((d) => infos.push(d.kennzeichen + ': ' + d.text));
    a.ohneZeit.forEach((k) => {
      const ev = a.ereignisse.find((e) => e.k === k);
      if (ev) infos.push(ev.kennzeichen + ': Für dieses Zeitrelais ist keine Zeit eingetragen, die Simulation rechnet mit ' + global.SimSteuerung.STANDARD_ZEIT + ' Sekunden.');
    });
    ctx.hinweise.forEach((t) => infos.push(t));
    return { frueher: frueher, kurz: kurz, infos: infos.slice(0, MAX_HINWEISE), mehr: Math.max(0, infos.length - MAX_HINWEISE) };
  }

  /** Der Satz, wenn die Simulation nicht startet: die ersten Fehler der Anlage. */
  function startFehler(fehler) {
    const zeigen = fehler.slice(0, MAX_STARTFEHLER);
    const rest = fehler.length - zeigen.length;
    return 'Die Simulation startet nicht: ' + zeigen.join(' ') + (rest > 0 ? ' … und ' + rest + ' weitere Fehler.' : '');
  }

  global.PlanSimAnzeige = {
    MAX_HINWEISE, namenListe, potentialArt, kurzschlussKnoten, kurzschlussText, restText, bedienText, bedienbar,
    reihenfolge, kurzNetze, zustandFuer, bandInhalt, startFehler,
  };
})(typeof window !== 'undefined' ? window : globalThis);
