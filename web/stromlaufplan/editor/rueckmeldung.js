/*
 * Das Ansichtsmodell der Rückmeldung im Stromlaufplan-Editor (global PlanRueckmeldung, reine Logik ohne DOM, läuft im Browser
 * und in QuickJS): macht aus dem Bericht des Prüfkerns (PlanPruef.bericht) oder aus den Formregeln (PlanPruef.formregeln) das,
 * was der Editor zeigt, in der Reihenfolge, in der er es zeigt. Die Texte der Sätze „kann nicht geprüft werden“, „im Plan fehlt“
 * und der Vermutungen dazu stehen hier; die Punkte rechnet der Kern, hier wird nichts bewertet. Wird nach editor/sim-anzeige.js
 * geladen.
 *
 *   anzeige(bericht, plan, aufgabe)  Ansicht eines Berichts (siehe unten). `plan` (die geprüfte Schaltung) ist freiwillig und lässt
 *                          Kontakte weg, deren Spule oder Schaltgerät im Plan noch fehlt (sie stehen bei „fehlt“, kein
 *                          Beschriftungsfehler). Mit `plan` und `aufgabe` nennt die Ansicht zu fehlenden Betriebsmitteln die
 *                          Bauteile des Plans, die gemeint sein könnten.
 *   formAnzeige(regeln)    Ansicht der Formregeln allein (Ergebnis von PlanPruef.formregeln), für die Musterlösung der Lehrkraft;
 *                          dieselbe Gestalt wie anzeige, ohne Punkte
 *   ungueltigText          der Anfang des Satzes, wenn sich die Lösung nicht prüfen lässt
 *   KATEGORIEN             Kennung → Titel der Gruppen in ihrer Reihenfolge
 *
 * Ansicht: {
 *   gueltig, fehlerKopf, fehler: [Satz]     ein Plan mit Fehlern: der Satz davor und die Sätze des Kerns; sonst fehler leer
 *   summe                                   „Punkte: 12 von 17“, null ohne Punkte (schwingt, Formregeln allein)
 *   schwingt: null | { text, schwingend, schritte }   der Satz des Kerns, was schwingt und der Ablauf bis dahin
 *   gruppen: [{ kategorie, titel, zeilen }] nach `kategorie` der Zeile (Formzeilen ohne Kategorie nach ihrer Regel), in der
 *                                           Reihenfolge von KATEGORIEN, unbekannte danach; nur Gruppen mit sichtbaren Zeilen
 *   fehlt                                   Satz „Im Plan fehlt: Schütz Q1 (so nennt es die Aufgabe).“ über alle Zeilen oder null
 *   fehltHinweise: [{ text, bauteile }]     was zu den fehlenden Betriebsmitteln im Plan steht: der genauere Satz des Kerns (andere
 *                                           Art, nur Kontakte) und die Bauteile gleicher Art, die keines der Aufgabe sind
 *   sperre                                  Satz, dass weitere Zeilen erst danach zählen, oder null
 *   hinweise: [Satz]                        die übrigen Hinweise des Kerns, ohne die, die `fehlt` und `fehltHinweise` schon sagen
 * }
 * Zeile: {
 *   k, id, art, text, form                  k ist der Index in bericht.ergebnisse; art 'ok' | 'falsch' | 'offen' (erfüllt, aber
 *                                           nicht angerechnet); form: Zeile einer Formregel
 *   punkte                                  „2/3“ oder null ohne Punkte
 *   grund, grundK                           bei einer verletzten Zeile, die fehlende Betriebsmittel nennt, die Ursache („Nicht
 *                                           prüfbar …“); bei 'offen' der Satz des Kerns („Zählt erst, wenn …“) und der Index der Zeile, die er nennt
 *                                           (null, wenn es sie nicht gibt oder sie ausgeblendet ist); bei einer Formzeile, die
 *                                           nichts beurteilt hat, der Satz des Kerns als grund; bei einer, deren Verstöße nur
 *                                           Kontakte fehlender Spulen betreffen, ein Satz, dass sie auf diese wartet
 *   schritte                                das Gegenbeispiel als Schritte „S1 betätigen → Q1 zieht an“ (leer ohne)
 *   verstoesse                              [{ text, bauteile: [Kennungen] }] der Formzeile
 * }
 * Sichtbar sind alle Zeilen außer der eingebauten „stabil“ und den erfüllten mit 0 Punkten (wie in der Logikaufgabe).
 */
(function (global) {
  'use strict';

  const Anzeige = global.PlanSimAnzeige;
  const Bib = global.PlanBibliothek;
  const Sim = global.PlanSim;
  if (!Anzeige || !Bib || !Sim) throw new Error('PlanRueckmeldung: PlanSimAnzeige (editor/sim-anzeige.js), PlanBibliothek und PlanSim müssen vorher geladen sein.');

  const KATEGORIEN = {
    funktion: 'Funktion',
    sicherheit: 'Sicherheit',
    absicherung: 'Absicherung',
    kennzeichen: 'Kennzeichen',
    anschluesse: 'Anschlüsse',
    strompfade: 'Strompfade',
    zeitrelais: 'Zeitrelais',
  };
  const REIHENFOLGE = Object.keys(KATEGORIEN);
  const UNGUELTIG_TEXT = 'Die Lösung kann nicht geprüft werden:';
  const NICHTS_ZU_BEURTEILEN = 'Im Plan gibt es nichts, was diese Regel beurteilen könnte.';
  const WARTET_AUF_FEHLENDES = 'Wartet auf die fehlenden Betriebsmittel (siehe oben).';
  const SPERRE = 'Anforderungen, die darauf aufbauen, zählen erst, wenn das behoben ist.';
  /** Wie die Regeln in der Anzeige der Lehrkraft heißen; die Reihenfolge ist die der Anzeige. */
  const REGELTEXT = {
    absicherung: 'Absicherung der Stromkreise',
    kennzeichen: 'Betriebsmittelkennzeichen',
    anschluesse: 'Anschlussbezeichnungen',
    strompfade: 'Strompfadnummern',
    zeitrelais: 'Zeitrelais und ihre Kontakte',
  };

  const sichtbar = (r, k) => !(k === 0 && r.erfuellt) && !(k > 0 && r.erfuellt && r.punkte === 0);

  function titelVon(kategorie) {
    return KATEGORIEN[kategorie] || kategorie.charAt(0).toUpperCase() + kategorie.slice(1);
  }

  function kategorieVon(r) {
    if (typeof r.kategorie === 'string' && r.kategorie !== '') return r.kategorie;
    return r.art === 'form' && typeof r.regel === 'string' ? r.regel : 'funktion';
  }

  /** Die Betriebsmittel, die der Plan nicht hat und die Zeilen nennen: [{ name, art }] in der Reihenfolge des ersten Auftretens. */
  function fehlendeBetriebsmittel(bericht) {
    const gesehen = new Map();
    bericht.ergebnisse.forEach((r) => {
      const arten = Array.isArray(r.fehlt_arten) ? r.fehlt_arten : [];
      (Array.isArray(r.fehlt) ? r.fehlt : []).forEach((name, i) => {
        if (!gesehen.has(name)) gesehen.set(name, arten[i] || '');
      });
    });
    return Array.from(gesehen, (e) => ({ name: e[0], art: e[1] }));
  }

  /** Der eine Satz über alle fehlenden Betriebsmittel oder null. */
  function fehltSatz(fehlende) {
    if (fehlende.length === 0) return null;
    const mitArt = fehlende.map((f) => (f.art ? f.art + ' ' : '') + f.name);
    return fehlende.length === 1
      ? 'Im Plan fehlt: ' + mitArt[0] + ' (so nennt es die Aufgabe).'
      : 'Im Plan fehlen: ' + Anzeige.namenListe(mitArt) + ' (so nennt die Aufgabe sie).';
  }

  const FEHLT_ENDE = ' fehlt im Plan.';

  /**
   * Die Hinweise des Kerns, die mehr sagen als „X fehlt im Plan.“ (andere Art, nur Kontakte): Kennzeichen → Satz. „Steht nicht im
   * Plan“ wäre dort falsch, denn unter dem Kennzeichen steht etwas.
   */
  function genaueSaetze(bericht, fehlende) {
    const saetze = new Map();
    fehlende.forEach((f) => {
      const satz = bericht.hinweise.find((h) => h.indexOf(f.name + ' ist in der Aufgabe ') === 0 || h.indexOf(f.name + ' fehlt im Plan: ') === 0);
      if (satz !== undefined) saetze.set(f.name, satz);
    });
    return saetze;
  }

  /** Die Ursache in der Zeile: erst die Betriebsmittel, die schlicht fehlen, dann die genaueren Sätze des Kerns. */
  function ursacheVon(r, genaue) {
    const arten = Array.isArray(r.fehlt_arten) ? r.fehlt_arten : [];
    const schlicht = [];
    const saetze = [];
    r.fehlt.forEach((name, i) => {
      if (genaue.has(name)) saetze.push(genaue.get(name));
      else schlicht.push((arten[i] ? arten[i] + ' ' : '') + name);
    });
    if (schlicht.length === 0) return 'Nicht prüfbar: ' + saetze.join(' ');
    const anfang = schlicht.length === 1 ? 'Nicht prüfbar, im Plan fehlt: ' : 'Nicht prüfbar, im Plan fehlen: ';
    return [anfang + Anzeige.namenListe(schlicht) + '.'].concat(saetze).join(' ');
  }

  /**
   * Die Hauptsymbole des Plans, deren Antrieb die Art `art` ist (so ordnet auch der Kern zu) und deren Kennzeichen die Aufgabe nicht
   * kennt: { ohne: [Kennungen ohne Kennzeichen], fremd: Map Kennzeichen → [Kennungen] }.
   */
  function kandidaten(plan, art, aufgabenKennzeichen) {
    const ohne = [];
    const fremd = new Map();
    plan.bauteile.forEach((b) => {
      const e = Bib.eintrag(b.typ);
      if (!e || e.antrieb !== art) return;
      const name = Bib.kennzeichenSchluessel(b.bmk);
      if (name === '') ohne.push(b.id);
      else if (!aufgabenKennzeichen.has(name)) {
        if (!fremd.has(name)) fremd.set(name, []);
        fremd.get(name).push(b.id);
      }
    });
    return { ohne: ohne, fremd: fremd };
  }

  const oderListe = (namen) => (namen.length < 2 ? namen.join('') : namen.slice(0, -1).join(', ') + ' oder ' + namen[namen.length - 1]);

  /**
   * Die Vermutungen zu den fehlenden Betriebsmitteln, je Art eine für die Bauteile ohne Kennzeichen und eine je fremdem
   * Kennzeichen. Sie behaupten nicht, dass ein Bauteil das gesuchte ist.
   */
  function vermutungen(fehlende, plan, aufgabe) {
    if (!plan || !aufgabe || !Array.isArray(aufgabe.betriebsmittel)) return [];
    const artVon = new Map(aufgabe.betriebsmittel.map((b) => [Bib.kennzeichenSchluessel(b.kennzeichen), b.art]));
    const nachArt = new Map();
    fehlende.forEach((f) => {
      const art = artVon.get(f.name);
      if (art === undefined) return;
      if (!nachArt.has(art)) nachArt.set(art, []);
      nachArt.get(art).push(f.name);
    });
    const liste = [];
    nachArt.forEach((namen, art) => {
      const k = kandidaten(plan, art, artVon);
      const was = Sim.artName(art);
      if (k.ohne.length > 0) {
        const eins = k.ohne.length === 1;
        liste.push({
          text: 'Im Plan steht ' + (eins ? '' : k.ohne.length + '-mal ') + was + ' ohne Kennzeichen. Soll ' + (eins ? 'das ' : 'eines davon ') +
            oderListe(namen) + ' sein, trag dort dieses Kennzeichen ein.',
          bauteile: k.ohne,
        });
      }
      k.fremd.forEach((ids, name) => {
        liste.push({ text: 'Im Plan heißt ' + was + ' ' + name + '; die Aufgabe nennt ' + Anzeige.namenListe(namen) + '.', bauteile: ids });
      });
    });
    return liste;
  }

  /** Die genaueren Sätze des Kerns, je mit den Bauteilen unter dem Kennzeichen. */
  function genaueHinweise(genaue, plan) {
    return Array.from(genaue, (e) => ({
      text: e[1],
      bauteile: plan ? plan.bauteile.filter((b) => Bib.kennzeichenSchluessel(b.bmk) === e[0]).map((b) => b.id) : [],
    }));
  }

  /** Hängen Punkte an einer Zeile, die an fehlenden Betriebsmitteln scheitert: alle Punkte oder die meisten Zeilen? */
  function gesperrtDurchFehlendes(bericht, nachId) {
    const ursprung = (r) => {
      const vorher = r.nicht_angerechnet && nachId.has(r.grund_id) ? bericht.ergebnisse[nachId.get(r.grund_id)] : null;
      return vorher && vorher !== r ? ursprung(vorher) : r;
    };
    const wartende = bericht.ergebnisse.filter((r) => {
      if (!r.nicht_angerechnet) return false;
      const wurzel = ursprung(r);
      return !wurzel.erfuellt && Array.isArray(wurzel.fehlt) && wurzel.fehlt.length > 0;
    });
    const mitPunkten = bericht.ergebnisse.filter((r) => r.punkte > 0);
    return wartende.length > 0 && (bericht.punkte === 0 || wartende.length * 2 > mitPunkten.length);
  }

  /** Gehören alle Bauteile des Verstoßes zu Kontakten, deren Spule oder Schaltgerät (`fehlende`) im Plan nicht steht? */
  function nurFehlendeKontakte(v, plan, fehlende) {
    if (!plan || v.bauteile.length === 0) return false;
    return v.bauteile.every((id) => {
      const b = plan.bauteile.find((x) => x.id === id);
      const e = b ? Bib.eintrag(b.typ) : null;
      return !!e && e.antrieb === null && fehlende.has(Bib.kennzeichenSchluessel(b.bmk));
    });
  }

  const verstoesseVon = (liste) => (Array.isArray(liste) ? liste : []).map((v) => ({ text: v.text, bauteile: v.bauteile.slice() }));

  function zeileVon(r, k, art, nachId, bericht, kontext) {
    const alle = verstoesseVon(r.verstoesse);
    const verstoesse = alle.filter((v) => !nurFehlendeKontakte(v, kontext.plan, kontext.fehlendeNamen));
    const z = {
      k: k,
      id: r.id,
      art: art,
      text: r.text || r.id,
      form: r.art === 'form',
      punkte: r.punkte > 0 ? r.erreicht + '/' + r.punkte : null,
      grund: null,
      grundK: null,
      // Zu einer Anforderung, die ein fehlendes Betriebsmittel nennt, sagt ein Gegenbeispiel nichts: Es fehlt ja das Bauteil.
      schritte: Array.isArray(r.gegenbeispiel) && !(Array.isArray(r.fehlt) && r.fehlt.length > 0) ? r.gegenbeispiel.slice() : [],
      verstoesse: verstoesse,
    };
    if (art === 'falsch' && Array.isArray(r.fehlt) && r.fehlt.length > 0) {
      z.grund = ursacheVon(r, kontext.genaue);
    } else if (art === 'offen') {
      z.grund = r.grund;
      if (r.grund_id && nachId.has(r.grund_id) && sichtbar(bericht.ergebnisse[nachId.get(r.grund_id)], nachId.get(r.grund_id))) z.grundK = nachId.get(r.grund_id);
    } else if (art === 'falsch' && z.form && z.verstoesse.length === 0) {
      // Entweder hat die Regel nichts beurteilt (Satz des Kerns), oder ihre Verstöße betreffen nur Kontakte, deren Spule noch fehlt.
      if (alle.length > 0) z.grund = WARTET_AUF_FEHLENDES;
      else if (r.grund) z.grund = r.grund;
    }
    return z;
  }

  /** Ordnet Zeilen nach Kategorie: erst die bekannten in ihrer Reihenfolge, dann die übrigen in der Reihenfolge ihres Auftretens. */
  function gruppiere(zeilen) {
    const nach = new Map();
    zeilen.forEach((e) => {
      if (!nach.has(e.kategorie)) nach.set(e.kategorie, []);
      nach.get(e.kategorie).push(e.zeile);
    });
    const namen = Array.from(nach.keys());
    const bekannte = REIHENFOLGE.filter((n) => nach.has(n));
    return bekannte.concat(namen.filter((n) => REIHENFOLGE.indexOf(n) < 0)).map((n) => ({ kategorie: n, titel: titelVon(n), zeilen: nach.get(n) }));
  }

  /** Die Hinweise des Kerns ohne die, die der Satz `fehlt` und `fehltHinweise` schon sagen. */
  function hinweiseOhneWiederholung(bericht, fehlende, genaue) {
    const gesagt = new Set(fehlende.map((f) => f.name + FEHLT_ENDE).concat(Array.from(genaue.values())));
    return bericht.hinweise.filter((satz) => !gesagt.has(satz));
  }

  function leere() {
    return { gueltig: true, fehlerKopf: '', fehler: [], summe: null, schwingt: null, gruppen: [], fehlt: null, fehltHinweise: [], sperre: null, hinweise: [] };
  }

  /** Die Ansicht eines Berichts (siehe oben). */
  function anzeige(bericht, plan, aufgabe) {
    const a = leere();
    a.summe = 'Punkte: ' + bericht.punkte + ' von ' + bericht.hoechstpunkte;
    if (!bericht.gueltig) {
      a.gueltig = false;
      a.fehlerKopf = UNGUELTIG_TEXT;
      a.fehler = bericht.fehler.slice();
      a.summe = null;
      return a;
    }
    const fehlende = fehlendeBetriebsmittel(bericht);
    const genaue = genaueSaetze(bericht, fehlende);
    a.fehlt = fehltSatz(fehlende);
    a.fehltHinweise = genaueHinweise(genaue, plan).concat(vermutungen(fehlende, plan, aufgabe));
    a.hinweise = hinweiseOhneWiederholung(bericht, fehlende, genaue);
    const erste = bericht.ergebnisse[0];
    if (bericht.schwingt && erste) {
      a.summe = null;
      a.schwingt = {
        text: erste.text,
        schwingend: Array.isArray(erste.schwingend) ? erste.schwingend.slice() : [],
        schritte: Array.isArray(erste.gegenbeispiel) ? erste.gegenbeispiel.slice() : [],
      };
      return a;
    }
    const nachId = new Map(bericht.ergebnisse.map((r, k) => [r.id, k]));
    if (gesperrtDurchFehlendes(bericht, nachId)) a.sperre = SPERRE;
    const kontext = { plan: plan || null, fehlendeNamen: new Set(fehlende.map((f) => f.name)), genaue: genaue };
    const zeilen = [];
    bericht.ergebnisse.forEach((r, k) => {
      if (!sichtbar(r, k)) return;
      const art = !r.erfuellt ? 'falsch' : r.nicht_angerechnet ? 'offen' : 'ok';
      zeilen.push({ kategorie: kategorieVon(r), zeile: zeileVon(r, k, art, nachId, bericht, kontext) });
    });
    a.gruppen = gruppiere(zeilen);
    return a;
  }

  function formZeile(name, ergebnis, k) {
    const f = ergebnis.regeln[name];
    const art = f.verstoesse.length > 0 ? 'falsch' : f.beurteilt > 0 ? 'ok' : 'offen';
    return {
      k: k,
      id: name,
      art: art,
      text: REGELTEXT[name],
      form: true,
      punkte: null,
      grund: art === 'offen' ? NICHTS_ZU_BEURTEILEN : null,
      grundK: null,
      schritte: [],
      verstoesse: verstoesseVon(f.verstoesse),
    };
  }

  /** Die Ansicht der Formregeln allein: eine Gruppe mit einer Zeile je Regel. */
  function formAnzeige(ergebnis) {
    const a = leere();
    if (!ergebnis.gueltig) {
      a.gueltig = false;
      a.fehlerKopf = 'Die Musterlösung kann nicht geprüft werden:';
      a.fehler = ergebnis.fehler.slice();
      return a;
    }
    const zeilen = Object.keys(REGELTEXT).filter((name) => ergebnis.regeln[name]).map((name, k) => formZeile(name, ergebnis, k));
    const anzahl = zeilen.reduce((n, z) => n + z.verstoesse.length, 0);
    a.summe = anzahl === 0 ? 'Keine Formverstöße' : anzahl === 1 ? 'Ein Formverstoß' : anzahl + ' Formverstöße';
    a.gruppen = [{ kategorie: 'form', titel: 'Form der Musterlösung', zeilen: zeilen }];
    return a;
  }

  global.PlanRueckmeldung = { anzeige, formAnzeige, ungueltigText: UNGUELTIG_TEXT, KATEGORIEN };
})(typeof window !== 'undefined' ? window : globalThis);
