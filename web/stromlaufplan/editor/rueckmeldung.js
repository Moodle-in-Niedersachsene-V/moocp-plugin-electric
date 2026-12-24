/*
 * Das Ansichtsmodell der Rückmeldung im Stromlaufplan-Editor (global PlanRueckmeldung, reine Logik ohne DOM, läuft im Browser
 * und in QuickJS): macht aus dem Bericht des Prüfkerns (PlanPruef.bericht) oder aus den Formregeln (PlanPruef.formregeln) das,
 * was der Editor zeigt, in der Reihenfolge, in der er es zeigt. Die Sätze zu fehlenden Betriebsmitteln kommen aus
 * PlanPruef.fehlBefund, damit sie im Editor und im Text der Testfrage gleich sind; die Punkte rechnet der Kern, hier wird
 * nichts bewertet. Wird nach editor/sim-anzeige.js geladen; PlanPruef muss erst da sein, wenn es einen Bericht gibt.
 *
 *   anzeige(bericht, plan)  Ansicht eines Berichts (siehe unten). `plan` (die geprüfte Schaltung) ist freiwillig und lässt
 *                          Kontakte weg, deren Spule oder Schaltgerät im Plan noch fehlt (sie stehen bei „fehlt“, kein
 *                          Beschriftungsfehler).
 *   formAnzeige(regeln, namen)  Ansicht der Formregeln `namen` allein (Ergebnis von PlanPruef.formregeln), für die Musterlösung der Lehrkraft;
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
 *   fehltHinweise: [{ text, bauteile }]     was zu den fehlenden Betriebsmitteln im Plan steht: der genauere Satz (andere Art,
 *                                           nur Kontakte) und die Bauteile gleicher Art, die keines der Aufgabe sind
 *   sperre                                  Satz, dass weitere Zeilen erst danach zählen, oder null
 *   hinweise: [Satz]                        die übrigen Hinweise des Kerns, ohne die, die `fehlt` und `fehltHinweise` schon sagen
 * }
 * Zeile: {
 *   k, id, art, text, form                  k ist der Index in bericht.ergebnisse; art 'ok' | 'falsch' | 'offen' (erfüllt, aber
 *                                           nicht angerechnet); form: Zeile einer Formregel
 *   punkte                                  „2/3“ oder null ohne Punkte
 *   grund, grundK                           bei einer verletzten Zeile, die fehlende Betriebsmittel nennt, die Ursache („Nicht
 *                                           prüfbar …“); bei 'offen' der Satz des Kerns („Zählt erst, wenn …“) und der Index der Zeile, die er nennt
 *                                           (null, wenn es sie nicht gibt oder sie ausgeblendet ist); bei einer verletzten Zeile,
 *                                           deren Motor nie läuft, der Satz des Kerns, warum; bei einer Formzeile, die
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
  if (!Anzeige || !Bib) throw new Error('PlanRueckmeldung: PlanSimAnzeige (editor/sim-anzeige.js) und PlanBibliothek müssen vorher geladen sein.');

  const KATEGORIEN = {
    funktion: 'Funktion',
    sicherheit: 'Sicherheit',
    absicherung: 'Absicherung',
    motorschutz: 'Motorschutz',
    geraeteart: 'Geforderte Geräte',
    kennzeichen: 'Kennzeichen',
    anschluesse: 'Anschlüsse',
    strompfade: 'Strompfade',
    zeitrelais: 'Zeitrelais',
    zuordnung: 'Zuordnungsliste',
  };
  const REIHENFOLGE = Object.keys(KATEGORIEN);
  const UNGUELTIG_TEXT = 'Die Lösung kann nicht geprüft werden:';
  const NICHTS_ZU_BEURTEILEN = 'Im Plan gibt es nichts, was diese Regel beurteilen könnte.';
  const WARTET_AUF_FEHLENDES = 'Wartet auf die fehlenden Betriebsmittel (siehe oben).';
  /** Wie die Regeln in der Anzeige der Lehrkraft heißen; die Reihenfolge ist die der Anzeige. */
  const REGELTEXT = {
    absicherung: 'Absicherung der Stromkreise',
    motorschutz: 'Motorschutz jedes Motors',
    geraeteart: 'Geforderte Geräte',
    kennzeichen: 'Betriebsmittelkennzeichen',
    anschluesse: 'Anschlussbezeichnungen',
    strompfade: 'Strompfadnummern',
    zeitrelais: 'Zeitrelais und ihre Kontakte',
    zuordnung: 'Zuordnungsliste',
  };

  const sichtbar = (r, k) => !(k === 0 && r.erfuellt) && !(k > 0 && r.erfuellt && r.punkte === 0);

  function titelVon(kategorie) {
    return KATEGORIEN[kategorie] || kategorie.charAt(0).toUpperCase() + kategorie.slice(1);
  }

  function kategorieVon(r) {
    if (typeof r.kategorie === 'string' && r.kategorie !== '') return r.kategorie;
    return r.art === 'form' && typeof r.regel === 'string' ? r.regel : 'funktion';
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
      z.grund = kontext.ursachen[k];
    } else if (art === 'offen') {
      z.grund = r.grund;
      if (r.grund_id && nachId.has(r.grund_id) && sichtbar(bericht.ergebnisse[nachId.get(r.grund_id)], nachId.get(r.grund_id))) z.grundK = nachId.get(r.grund_id);
    } else if (art === 'falsch' && !z.form && r.grund) {
      z.grund = r.grund;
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

  /** Die Hinweise des Kerns ohne die, die `fehlt`, `fehltHinweise` oder der Grund einer verletzten Zeile schon sagen. */
  function hinweiseOhneWiederholung(bericht, befund) {
    const gesagt = new Set(befund.namen.map((name) => name + ' fehlt im Plan.').concat(befund.hinweise.map((h) => h.text)));
    const gruende = bericht.ergebnisse.filter((r) => !r.erfuellt && r.grund).map((r) => r.grund);
    return bericht.hinweise.filter((satz) => !gesagt.has(satz) && !gruende.some((grund) => grund.indexOf(satz) >= 0));
  }

  function leere() {
    return { gueltig: true, fehlerKopf: '', fehler: [], summe: null, schwingt: null, gruppen: [], fehlt: null, fehltHinweise: [], sperre: null, hinweise: [] };
  }

  /** Die Ansicht eines Berichts (siehe oben). */
  function anzeige(bericht, plan) {
    const a = leere();
    a.summe = 'Punkte: ' + bericht.punkte + ' von ' + bericht.hoechstpunkte;
    if (!bericht.gueltig) {
      a.gueltig = false;
      a.fehlerKopf = UNGUELTIG_TEXT;
      a.fehler = bericht.fehler.slice();
      a.summe = null;
      return a;
    }
    const befund = global.PlanPruef.fehlBefund(bericht);
    a.fehlt = befund.fehlt;
    a.fehltHinweise = befund.hinweise.map((h) => ({ text: h.text, bauteile: h.bauteile.slice() }));
    a.hinweise = hinweiseOhneWiederholung(bericht, befund);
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
    a.sperre = befund.sperre;
    const kontext = { plan: plan || null, fehlendeNamen: new Set(befund.namen), ursachen: befund.ursachen };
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

  /** Die Ansicht der Formregeln allein: eine Gruppe mit einer Zeile je Regel aus `namen`. */
  function formAnzeige(ergebnis, namen) {
    const a = leere();
    if (!ergebnis.gueltig) {
      a.gueltig = false;
      a.fehlerKopf = 'Die Musterlösung kann nicht geprüft werden:';
      a.fehler = ergebnis.fehler.slice();
      return a;
    }
    const zeilen = Object.keys(REGELTEXT).filter((name) => namen.indexOf(name) >= 0 && ergebnis.regeln[name]).map((name, k) => formZeile(name, ergebnis, k));
    const anzahl = zeilen.reduce((n, z) => n + z.verstoesse.length, 0);
    a.summe = anzahl === 0 ? 'Keine Formverstöße' : anzahl === 1 ? 'Ein Formverstoß' : anzahl + ' Formverstöße';
    a.gruppen = [{ kategorie: 'form', titel: 'Form der Musterlösung', zeilen: zeilen }];
    return a;
  }

  global.PlanRueckmeldung = { anzeige, formAnzeige, ungueltigText: UNGUELTIG_TEXT, KATEGORIEN };
})(typeof window !== 'undefined' ? window : globalThis);
