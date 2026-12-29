/*
 * Was in den Debug-Informationen des Stromlaufplan-Editors steht (global PlanDebug): die Kopfzeilen, die Abschnitte aus dem
 * Zustand des Editors und die Felder der Aufgabe, die eine Seite für Lernende nennen darf. Zusammensetzen, Schwärzen,
 * Knopf und Freischalten macht gemeinsam/editor/debug.js. Ohne DOM; wird von editor/editor.js geladen.
 *
 *   PlanDebug.text(k)              der Text zum Kopieren; `k` ist der Kontext des Editors (siehe editor/editor.js)
 *   PlanDebug.debugAufgabe(a)      die Aufgabe, wie eine Seite für Lernende sie nennen darf
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  if (!EditorTeile || !EditorTeile.debug) throw new Error('PlanDebug: gemeinsam/editor/debug.js muss vorher geladen sein.');
  const debug = EditorTeile.debug;

  const KOPF = ['# Debug-Informationen Stromlaufplan-Editor', 'Jeder Abschnitt ist JSON. Pläne („schaltung“) stehen im Dateiformat des Editors (Bauteile, Leitungen, Strompfadnummern, Lage x/y); „antwort“ ist der Fingerabdruck, den die STACK-Frage als ans1 sendet.'];

  // Dieselben Felder, die die STACK-Frage in ihren Editor gibt (lib/features/stromlaufplan/data/plan_stack_bloecke.dart,
  // ADR 0008). Ein Element trägt die ganze Aufgabe; ohne diese Listen stünde sie im Text.
  const FELDER = ['titel', 'aufgabentext', 'betriebsmittel', 'anforderungen', 'zeitbausteine', 'beschriftung', 'vorgabe_gesperrt', 'anzeige', 'ausgangsstellung'];
  const BETRIEBSMITTEL = ['kennzeichen', 'art', 'auch_zulaessig', 'text', 'zeit'];
  const ANFORDERUNG = ['id', 'art', 'ausdruck', 'regel', 'punkte', 'kategorie', 'setzt_voraus', 'beginn', 'ein', 'ablauf', 'erwartet'];
  const BESCHRIFTUNG = ['kennzeichen', 'anschluesse', 'strompfade'];
  const ANZEIGE = ['feedback', 'musterloesung', 'export', 'zwischenablage', 'vollbild'];
  const PLAN = ['bauteile', 'leitungen', 'strompfade'];

  /** Nur die Felder `namen` eines Objekts; alles andere bleibt, wie es ist. */
  function nur(wert, namen) {
    if (!wert || typeof wert !== 'object') return wert;
    const ergebnis = {};
    namen.forEach((n) => { if (wert[n] !== undefined) ergebnis[n] = wert[n]; });
    return ergebnis;
  }

  function debugAufgabe(aufgabe) {
    const anzeige = aufgabe.anzeige || {};
    if (anzeige.musterloesung === true) return aufgabe;
    const o = debug.nurErlaubte(aufgabe, FELDER);
    // Die Texte der Anforderungen zeigt nur die Rückmeldung.
    const anforderung = anzeige.feedback === true ? ANFORDERUNG.concat('text') : ANFORDERUNG;
    if (Array.isArray(o.betriebsmittel)) o.betriebsmittel = o.betriebsmittel.map((b) => nur(b, BETRIEBSMITTEL));
    if (Array.isArray(o.anforderungen)) o.anforderungen = o.anforderungen.map((a) => nur(a, anforderung));
    if (o.beschriftung !== undefined) o.beschriftung = nur(o.beschriftung, BESCHRIFTUNG);
    if (o.anzeige !== undefined) o.anzeige = nur(o.anzeige, ANZEIGE);
    if (o.ausgangsstellung !== undefined) o.ausgangsstellung = nur(o.ausgangsstellung, PLAN);
    return o;
  }

  /** Die Rückmeldung einer Seite, soweit die Seite sie gerechnet und damit gezeigt hat. */
  function bewertungVon(seite) {
    const rm = seite.rueckmeldung;
    const bewertung = rm ? { veraltet: !!rm.veraltet, rechnet: !!rm.rechnet, abgebrochen: !!rm.abgebrochen, bericht: rm.bericht } : null;
    // Die Formverstöße der Musterlösung, die nur der Erstellmodus laufend rechnet.
    return seite.formen ? { pruefung: bewertung, formregelnLaufend: seite.formen } : bewertung;
  }

  const seitenInfo = (s) => ({
    id: s.id, titel: s.titel || null, nurLesen: s.modell.nurLesen,
    schaltung: debug.versuche(() => s.modell.schaltung()),
    antwort: debug.versuche(() => global.PlanPruefung.antwort(s.modell.schaltung())),
  });

  function simulation(k) {
    const sim = k.sim;
    if (!sim) return { laeuft: false };
    const steuerung = sim.steuerung;
    const a = steuerung.anzeige();
    return {
      laeuft: true,
      seite: k.seite.id,
      betaetigt: a.betriebsmittel.filter((b) => b.betaetigt).map((b) => b.name),
      gehalten: Array.from(sim.halten.values()).map((info) => info.kennzeichen),
      zustand: steuerung.zustand(),
      geraete: a.betriebsmittel,
      innenleben: a.innenleben,
      restzeiten: a.restzeiten,
      schwingt: steuerung.schwingt(),
      schwingende: steuerung.schwingendeNamen(),
      schwingtImmer: steuerung.schwingtImmer(),
      schwingBedingungen: steuerung.schwingBedingungen(),
      zuGross: steuerung.zuGross(),
      wettlauf: steuerung.wettlauf(),
      ausgeloest: a.ausgeloest,
      kurzschluss: a.ks || a.kurzschlussBleibt,
      kurzschlussAusloeser: a.kurzschlussAusloeser,
      diagnosen: a.diagnosen,
      hinweise: sim.anlage.hinweise,
    };
  }

  function abschnitte(k) {
    const ansicht = k.erstellen ? 'Erstellmodus (Aufgabe erstellen oder ändern)' : k.lesen ? 'Abgegebene Lösung (nur lesen)' : 'Schülermodus';
    return [
      ['Allgemein', () => Object.assign({ ansicht }, debug.umgebung(k.optionen.version), {
        editorModus: k.sim ? 'simulation' : 'bearbeiten',
        angezeigteSeite: k.seite.id,
        nurLesen: k.lesen,
        zoom: k.ansicht.zoom,
        statusmeldung: k.status.meldung || null,
      }, k.erstellen ? { veraendertSeitSpeichern: k.datei.veraendert() } : {})],
      ['Aufgabe', () => (k.erstellen ? k.entwurf.exportiere() : debugAufgabe(k.aufgabe))],
      ['Angezeigte Seite: Schaltung', () => seitenInfo(k.seite)],
      ['Weitere Seiten', () => k.satz.liste.filter((s) => s !== k.seite).map((s) => Object.assign(seitenInfo(s), { bewertung: bewertungVon(s) }))],
      ['Beschriftungsstufen', () => k.stufen()],
      ['Simulation', () => simulation(k)],
      ['Bewertung der angezeigten Seite', () => bewertungVon(k.seite)],
      ['Letzte Fehler der Seite', () => debug.letzteFehler.slice()],
    ];
  }

  const text = (k) => debug.debugText(KOPF, abschnitte(k));

  global.PlanDebug = { text, debugAufgabe };
})(typeof window !== 'undefined' ? window : globalThis);
