/*
 * Stromlaufplan-Editor (global PlanEditor): Lernende zeichnen einen Stromlaufplan aus Bauteilen der Bibliothek, Lehrkräfte
 * bauen im Erstellmodus die Vorgabe und die Musterlösung einer Aufgabe. Diese Datei setzt den Editor zusammen (Werkzeugleiste,
 * Zeichnung, Tastatur, Seiten, Schnittstelle); die Teile stehen in eigenen Dateien (docs/design.md, „Stromlaufplan-Editor“).
 *
 * Zu laden, in dieser Reihenfolge: gemeinsam/kern/ausdruck.js, auswertung.js, erkundung.js, kern/plan-bibliothek.js,
 * kern/plan-sim.js, kern/plan-pruef.js (nur für die Rückmeldung nötig), gemeinsam/editor/*.js, editor/leitungen.js,
 * editor/beschriftung.js, editor/symbole.js, editor/modell.js, editor/einrasten.js, editor/entwurf.js, editor/sim-steuerung.js,
 * editor/sim-anzeige.js, editor/rueckmeldung.js, editor/pruefung.js, editor/debug-abschnitte.js, dann die Teile mit Oberfläche (zeiger.js, palette.js,
 * eigenschaften.js, strompfade.js, sim-modus.js, rueckmeldung-ansicht.js, datei.js) und zuletzt diese Datei. Für eine Aufgabe
 * mit LOGO! dahinter andockfeld.js, zuordnung.js, programm.js, programm-anzeige.js und der Editor der Logikaufgabe. Stile:
 * gemeinsam/editor/teile.css und editor/plan.css. Alle eigenen Klassen beginnen mit „sp-“.
 *
 * Schnittstelle:
 *   const editor = PlanEditor.starte(container, aufgabe, optionen);
 *   editor.schaltung(id)   die Schaltung der eigenen Lösung (mit `id` einer anderen Seite deren Schaltung), Format wie
 *                          PlanModell.schaltung
 *   editor.stand()         der Stand der eigenen Lösung zum Speichern { plan_stand, titel, schaltung };
 *                          editor.ladeStand(text, name) liest ihn (oder eine bloße Schaltung als JSON) und lädt ihn (im
 *                          Erstellmodus auf die gezeigte Seite, auf der auch „In Zwischenablage kopieren“ arbeitet)
 *   editor.lade(s, id)     Schaltung in die eigene Lösung (oder die Seite `id`) laden und zeigen; false mit Meldung, wenn
 *                          PlanSim.lies sie ablehnt
 *   editor.seite(id)       'eigen' | 'muster' (im Erstellmodus 'eigen' = Vorgabe, 'muster' = Musterlösung, dazu 'probe' =
 *                          Ausprobieren) zeigen; ohne Argument die angezeigte Seite lesen
 *   editor.modus(m)        'bearbeiten' | 'simulation' einschalten; ohne Argument den Modus lesen. Lässt sich der Plan nicht
 *                          übersetzen, bleibt der Modus 'bearbeiten' und die Statuszeile nennt den Grund.
 *   editor.zoom(z)         Zoomstufe setzen (1 = 100 %); ohne Argument lesen
 *   editor.einpassen()     Zoom und Ausschnitt so wählen, dass der ganze Plan sichtbar ist
 *   editor.nurLesen()      Lesemodus aktiv?   editor.sperre()  schaltet in den Lesemodus (nicht umkehrbar); mit anzeige.feedback
 *                          öffnet sich die Rückmeldung
 *   editor.antwort()       der Fingerabdruck der eigenen Lösung als Text, z. B. "[1,12,14,123,456]" (ans1 der STACK-Frage);
 *                          wirft bei einem Plan, der sich nicht lesen lässt. Die Auswertung dazu rechnet PlanPruef.auswerter.
 *   editor.pruefe()        wie der Knopf „Lösung prüfen“ (nur mit anzeige.feedback, im Lesemodus auch ohne ihn, wenn die Aufgabe
 *                          Anforderungen hat); gibt den Bericht zurück, oder null, wenn es nichts zu prüfen gibt oder die Suche
 *                          länger als 100 ms dauert (sie rechnet dann in Scheiben weiter und zeigt das Ergebnis, wenn sie fertig ist)
 *   editor.meldung(text, fehler)  zeigt eine Meldung in der Statuszeile (fehler: true als Fehler); die STACK-Frage sagt damit, wenn die
 *                          Auswertung scheitert oder eine gespeicherte Lösung nicht lädt
 *   editor.beende()        baut den Editor ab: nimmt alle Hörer an Dokument und Fenster ab
 * Nur im Erstellmodus: editor.entwurf() (die Entwurfsdatei als Objekt), editor.veraendert() (Ungespeichertes?),
 *   editor.zieht() (läuft gerade ein Ziehen oder ist das Programm eines Bauteils offen? Dann wartet eine Änderung der KI), editor.uebernimmEntwurf(quelle) (ersetzt Felder und beide Seiten, je Seite ein
 *   Rückgängig-Schritt).
 * PlanEditor.standErzeugen, PlanEditor.standLesen und PlanEditor.Entwurf sind die von editor/entwurf.js.
 *
 * Optionen von starte (alle freiwillig):
 *   modus 'erstellen'     Erstellmodus: `aufgabe` ist dann eine Entwurfsdatei, eine aufgabe.json oder leer
 *   nurLesen              Lesemodus: nichts lässt sich ändern, Ansicht und Zoom bleiben
 *   lesenHinweis          Text des Bandes oben im Lesemodus
 *   stand                 Schaltung, mit der die eigene Lösung beginnt (statt der Vorgabe)
 *   fuellen               true: der Editor füllt die Höhe seines Behälters (sonst eine feste Höhe)
 *   vollbild              true: Knopf „Vollbild“ (nur Lösungsmodus, nur wo der Browser Vollbild erlaubt)
 *   dateiErzeugen         Funktion (stand) → { name, text, mime } für „Speichern“; null: Speichern geht hier nicht. Den
 *                         Dateinamen wählt die Person selbst, aus `name` kommt nur die Endung (gemeinsam/editor/ablage.js)
 *   beiDownload           Funktion ({ ok, fehler }) nach jedem Speicherversuch, nicht nach einem Abbruch
 *   beiAenderung          Funktion (editor, seite) nach jeder Änderung des Plans
 *   beiStart              Erstellmodus: Funktion (editor), wenn der Editor steht
 *   startMeldung          Erstellmodus: Text, den die Statuszeile beim Start zeigt
 *   beiFertig, beiAbbruch Erstellmodus: Funktionen für „Fertig – an die KI geben“ (Argument: der Entwurf) und „Abbrechen“
 *   hilfe                 Erstellmodus: die Hilfethemen { name: { titel, kurz, schritte? } } für den Knopf „Hilfe“ (editor/hilfe.js: PLAN_HILFE)
 *   warnungBeimVerlassen  Erstellmodus: true lässt den Browser vor dem Verlassen mit Ungespeichertem warnen
 *   version               Text, den die Debug-Informationen nennen
 *   programmAnzeige       Wo die Simulation das Programm der LOGO! zeigt: 'feld' (Vorgabe) unter der Fläche oder 'symbol' im
 *                         Symbol (nur die Entwicklerseite, zum Vergleich)
 *
 * Knopf „Debug-Informationen kopieren“ (rechts in der Statuszeile): im Erstellmodus sichtbar, auf Seiten für Lernende erst
 * nach fünfmaligem Betätigen der Statuszeile (gemeinsam/editor/debug.js); den Inhalt bestimmt editor/debug-abschnitte.js.
 *
 * Der Kontext `k` verbindet die Teile: Er hält den Zustand, den mehrere Teile lesen und ändern (`modell`, `seite`, `aktion`,
 * `sim`, `lesen` …), die Elemente der Oberfläche und die Dienste, die ein Teil vom anderen braucht (`zeichne`, `geaendert`,
 * `zeigeMeldung` …). Jeder Teil wird mit ihm gebaut und gibt sein eigenes Objekt zurück, das unter seinem Namen am Kontext
 * hängt (`k.zeiger`, `k.palette`, `k.eigenschaften`, `k.andockfeld`, `k.zuordnung`, `k.programm`,
 * `k.programmAnzeige`, `k.strompfade`, `k.simModus`, `k.rueckmeldung`, `k.datei`).
 * `k.huelle` umschließt die Wurzel des Plans und die Programmansicht (programm.js), die ihren Platz einnimmt; sie ist das
 * Element des Vollbilds. `k.oeffneProgramm(id)` öffnet das Programm eines Bauteils mit Innenleben.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const Bib = global.PlanBibliothek;
  const Leitungen = global.PlanLeitungen;
  const Symbole = global.PlanSymbole;
  const Beschriftung = global.PlanBeschriftung;
  const Entwurf = global.PlanEntwurf;
  const Einrasten = global.PlanEinrasten;
  const NOETIG = {
    EditorTeile, PlanBibliothek: Bib, PlanLeitungen: Leitungen, PlanSymbole: Symbole, PlanBeschriftung: Beschriftung, PlanEntwurf: Entwurf,
    PlanEinrasten: Einrasten, PlanSim: global.PlanSim, SimSteuerung: global.SimSteuerung, PlanSimAnzeige: global.PlanSimAnzeige,
    PlanZeiger: global.PlanZeiger, PlanPalette: global.PlanPalette, PlanEigenschaften: global.PlanEigenschaften,
    PlanStrompfade: global.PlanStrompfade, PlanSimModus: global.PlanSimModus, PlanDatei: global.PlanDatei,
    PlanRueckmeldung: global.PlanRueckmeldung, PlanPruefung: global.PlanPruefung, PlanRueckmeldungAnsicht: global.PlanRueckmeldungAnsicht,
    PlanDebug: global.PlanDebug,
  };
  const fehlend = Object.keys(NOETIG).filter((name) => !NOETIG[name]);
  if (fehlend.length) throw new Error('PlanEditor: Diese Dateien müssen vorher geladen sein: ' + fehlend.join(', ') + '.');
  const { klemme, textBreite, klon, dom, debug, Auswahl, Ansicht, Menue, Dialog, AblageOberflaeche } = EditorTeile;
  const EditorSeiten = EditorTeile.Seiten;
  if (!dom || !debug || !EditorSeiten || !Menue || !Dialog || !Ansicht || !Auswahl || !AblageOberflaeche || !EditorTeile.leiste) {
    throw new Error('PlanEditor: Die gemeinsamen Editor-Dateien (gemeinsam/editor/) müssen vorher geladen sein.');
  }
  const { h, s, pfad } = dom;
  const { symbolKnopf, bearbeitenKnoepfe, ansichtKnoepfe, gruppe, werkzeugleiste: baueWerkzeugleiste, seitenband, statusleiste, Statuszeile } = EditorTeile.leiste;

  const MASSE = {
    RASTER: Bib.RASTER,
    // Freier Raum über dem Plan für Texte und Nummern, die über der obersten Schiene stehen (zwei Zeilen Strompfadnummern);
    // ein Vielfaches von 2 * RASTER.
    OBEN: 40,
    // Freier Raum rechts und unten neben dem Plan.
    RAND: 60,
    // Freier Raum links vom Plan: Hier stehen die Texte der ersten Spalte, die links vom Symbol beginnen.
    LINKS: 80,
    // Eine Nummer gehört zu dem Zweig, in dessen Ausdehnung (plus diesem Spielraum) ihre Stelle liegt.
    ZWEIG_SPIELRAUM: 10,
    SCHRIFT_STROMPFAD: 14,
    // Trefferradius für Anschlüsse in Bildschirmpixeln (in jeder Zoomstufe).
    TREFFER_PX: 9,
    // So weit muss der Zeiger gezogen sein, bevor aus einem Druck ein Ziehen wird (Bildschirmpixel).
    ZIEH_PX: 4,
    // Halbe Kantenlänge der Griffe an den Enden einer gewählten Schiene (Bildschirmpixel).
    GRIFF: 5,
    // Größe der Symbole in der Leiste (Bildschirmpixel, längste Seite).
    LEISTE_PX: 44,
  };

  const SEITENNAME = { eigen: 'Vorgabe', muster: 'Musterlösung', probe: 'Ausprobieren' };
  const PFEILE = { ArrowLeft: [-MASSE.RASTER, 0], ArrowRight: [MASSE.RASTER, 0], ArrowUp: [0, -MASSE.RASTER], ArrowDown: [0, MASSE.RASTER] };

  /**
   * Was die Teile der LOGO! dem Editor sagen, wenn sie nicht geladen sind: Eine Frage ohne LOGO! trägt sie nicht, und ohne
   * plan-logo.js gibt es auch das Bauteil nicht (siehe planLogoEditorDateien in plan_quellen.dart).
   */
  const OHNE_LOGO = {
    element: null, bauteile: () => [], hat: () => false, offen: () => null, hindernis: () => '',
    schliesse: () => {}, uebernimm: () => {}, zeige: () => {}, schalte: () => {}, oeffne: () => {}, beginne: () => {},
  };
  const teilDerLogo = (name, k) => (global[name] ? global[name].baue(k) : OHNE_LOGO);

  // ==================================================================
  // Oberfläche aufbauen
  // ==================================================================
  const textKnopf = (klasse, titel, text, mehr) => h('button', Object.assign({ type: 'button', class: ('le-knopf ' + klasse).trim(), title: titel, text: text }, mehr));

  /** Alle Knöpfe der Werkzeugleiste und der Bänder; die, die es im Modus nicht gibt, sind null. */
  function baueKnoepfe(k) {
    const { erstellen, mitMuster, anKi, optionen } = k;
    const nur = (bedingung, erzeuge) => (bedingung ? erzeuge() : null);
    const seiteKnopf = (art, titel, text, an) => textKnopf('sp-knopf-seite sp-knopf-seite-' + art, titel, text, { 'aria-pressed': an ? 'true' : 'false' });
    return {
      ...bearbeitenKnoepfe(),
      ...ansichtKnoepfe(k.mitVollbild),
      drehen: symbolKnopf('le-nur-bearbeiten', 'Auswahl um 90° drehen (R)', 'Drehen', '⟳'),
      eigenschaften: symbolKnopf('le-nur-bearbeiten', 'Eigenschaften des gewählten Bauteils: Kennzeichen, Text, Anschlüsse (Enter oder Doppelklick)', 'Eigenschaften', '✎'),
      programm: symbolKnopf('sp-knopf-programm', '', 'Programm', '▤'),
      zuordnung: textKnopf('sp-knopf-zuordnung', 'Was an welchem Ein- und Ausgang der LOGO! angeschlossen ist', 'Zuordnungsliste', { 'aria-pressed': 'false' }),
      muster: nur(mitMuster, () => textKnopf('sp-knopf-muster', 'Zwischen deiner Lösung und der Musterlösung umschalten', 'Musterlösung', { 'aria-pressed': 'false' })),
      musterZurueck: nur(mitMuster, () => textKnopf('', 'Die Musterlösung wieder so herstellen, wie sie war (Strg+Z macht das rückgängig)', 'Musterlösung zurücksetzen', { hidden: true })),
      seiteVorgabe: nur(erstellen, () => seiteKnopf('vorgabe', 'Vorgabe bearbeiten: damit beginnen die Lernenden', 'Vorgabe', true)),
      seiteMuster: nur(erstellen, () => seiteKnopf('muster', 'Musterlösung bearbeiten: so soll der Plan am Ende aussehen', 'Musterlösung', false)),
      seiteProbe: nur(erstellen, () => seiteKnopf('probe', 'Einen beliebigen Plan zeichnen wie die Lernenden; gehört nicht zur Aufgabe', 'Ausprobieren', false)),
      vorgabeInMuster: nur(erstellen, () => textKnopf('', 'Den Plan der Vorgabe als Musterlösung übernehmen (Kopie)', 'Vorgabe in Musterlösung übernehmen')),
      musterAlsVorgabe: nur(erstellen, () => textKnopf('', 'Den Plan der Musterlösung als Vorgabe übernehmen (Kopie)', 'Musterlösung als Vorgabe')),
      probeVonVorgabe: nur(erstellen, () => textKnopf('', 'Die Seite mit einer Kopie der Vorgabe neu beginnen (Strg+Z nimmt es zurück)', 'Von der Vorgabe beginnen')),
      probeVonMuster: nur(erstellen, () => textKnopf('', 'Die Seite mit einer Kopie der Musterlösung neu beginnen (Strg+Z nimmt es zurück)', 'Von der Musterlösung beginnen')),
      hilfe: nur(erstellen, () => textKnopf('', 'Was die Seiten Vorgabe, Musterlösung und Ausprobieren sind und wie man setzt, verdrahtet, beschriftet und simuliert', 'Hilfe')),
      abbrechen: nur(erstellen && typeof optionen.beiAbbruch === 'function', () => textKnopf('', 'Schließt den Editor, ohne der KI einen Entwurf zu geben', 'Abbrechen')),
      fertig: nur(anKi, () => textKnopf('le-knopf-ok', 'Gibt den Entwurf an die KI und beendet den Editor (Strg+S)', 'Fertig – an die KI geben')),
      pruefen: nur(k.mitFeedback || k.mitFormLive, () => textKnopf('sp-knopf-pruefen', 'Prüft die angezeigte Lösung und zeigt rechts, was stimmt und was nicht', 'Lösung prüfen')),
      simulation: textKnopf('sp-knopf-sim', 'Den Plan ausprobieren: Taster drücken, Schalter umlegen, Schutzorgane auslösen', 'Simulation starten'),
      zuruecksetzen: textKnopf('', 'Wie Neueinschalten: alle Taster und Schalter in Ruhelage, nichts ausgelöst', 'Zurücksetzen'),
    };
  }

  function werkzeugleisteFuer(k) {
    const { knoepfe, erstellen } = k;
    const seitenwahl = erstellen
      ? h('span', { class: 'le-leistengruppe sp-seitenwahl', role: 'group', 'aria-label': 'Seite' }, h('span', { class: 'sp-seitenwahl-titel', text: 'Seite:' }), knoepfe.seiteVorgabe, knoepfe.seiteMuster, knoepfe.seiteProbe)
      : null;
    return baueWerkzeugleiste(
      k.dateiKnopf,
      gruppe('Bearbeiten', knoepfe.rueckgaengig, knoepfe.wiederholen, knoepfe.drehen, knoepfe.eigenschaften, knoepfe.loeschen, knoepfe.programm, knoepfe.zuordnung),
      gruppe('Ansicht', knoepfe.kleiner, knoepfe.stufe, knoepfe.groesser, knoepfe.einpassen, knoepfe.vollbild),
      seitenwahl,
      knoepfe.muster || knoepfe.pruefen ? gruppe('Prüfen', knoepfe.muster, knoepfe.pruefen) : null,
      // Erstellmodus ohne Anforderungen: sagen, warum es (noch) kein „Lösung prüfen“ gibt.
      k.pruefHinweis,
      h('span', { class: 'le-abstand' }),
      knoepfe.hilfe, knoepfe.simulation, knoepfe.abbrechen, knoepfe.fertig);
  }

  /** Die Bänder über der Fläche: Musterlösung, Erstellmodus (Seite, Kopieren) und Lesemodus. */
  function baueBaender(k) {
    const { knoepfe, erstellen, mitMuster, lesen, optionen } = k;
    const musterText = h('span', { class: 'le-seitenband-text' });
    const erstellBandName = erstellen ? h('strong', { class: 'sp-seitenband-name' }) : null;
    const erstellBandText = erstellen ? h('span', { class: 'le-seitenband-text' }) : null;
    return {
      musterText: musterText,
      musterBand: mitMuster ? seitenband('', { hidden: true }, musterText, knoepfe.musterZurueck) : null,
      erstellBandName: erstellBandName,
      erstellBandText: erstellBandText,
      erstellBand: erstellen
        ? seitenband('sp-erstellband', null, erstellBandName, erstellBandText, h('span', { class: 'le-abstand' }), knoepfe.vorgabeInMuster, knoepfe.musterAlsVorgabe, knoepfe.probeVonVorgabe, knoepfe.probeVonMuster)
        : null,
      lesenBand: seitenband('sp-lesenband', { role: 'status', hidden: !lesen }, h('strong', { text: optionen.lesenHinweis || 'Abgegeben – nur Ansicht' })),
    };
  }

  /** Die Zeichenfläche: Raster und Plan in Ebenen (Leitungen, Verbindungspunkte, Bauteile, Beschriftung, Strompfadnummern, Vorschau). */
  function baueFlaeche(k) {
    const { RASTER, OBEN, LINKS } = k.masse;
    const rasterId = 'sp-raster-' + k.kennung;
    const rasterMuster = s('pattern', { id: rasterId, width: RASTER, height: RASTER, patternUnits: 'userSpaceOnUse' },
      s('circle', { class: 'sp-rasterpunkt', cx: 0.5, cy: 0.5, r: 0.7 }));
    const leitungsEbene = s('g', { class: 'sp-ebene-leitungen' });
    const punktEbene = s('g', { class: 'sp-ebene-punkte' });
    const bauteilEbene = s('g', { class: 'sp-ebene-bauteile' });
    const textEbene = s('g', { class: 'sp-ebene-beschriftung' });
    const vorschauEbene = s('g', { class: 'sp-ebene-vorschau' });
    const pinMarke = s('circle', { class: 'sp-pinmarke', r: 7, display: 'none' });
    const strompfadEbene = s('g', { class: 'sp-ebene-strompfade' });
    const planEbene = s('g', { class: 'sp-plan', transform: 'translate(' + LINKS + ' ' + OBEN + ')' }, leitungsEbene, punktEbene, bauteilEbene, textEbene, strompfadEbene, vorschauEbene, pinMarke);
    const welt = s('g', { class: 'sp-welt' }, planEbene);
    const svg = s('svg', { class: 'sp-svg', width: 800, height: 500 },
      s('defs', null, rasterMuster),
      s('rect', { class: 'sp-hintergrund', width: '100%', height: '100%', fill: 'url(#' + rasterId + ')' }),
      welt);
    const flaeche = h('div', { class: 'sp-flaeche' }, svg);
    Object.assign(k, { rasterMuster, leitungsEbene, punktEbene, bauteilEbene, textEbene, vorschauEbene, pinMarke, strompfadEbene, welt, svg, flaeche });
    k.ansicht = new Ansicht(flaeche, svg, { zeichne: () => k.zeichne(), inhalt: () => k.groesse, rand: 0 });
  }

  /** Die Wurzel des Editors im Behälter und die Dienste, die an ihr hängen (Menüs, Fenster, Ablage). */
  function baueWurzel(k, container) {
    const { knoepfe, erstellen, lesen, optionen } = k;
    k.dateiWahl = k.mitExport ? h('input', { type: 'file', accept: '.json,application/json', hidden: true, 'aria-hidden': 'true', tabindex: '-1' }) : null;
    k.entwurfWahl = erstellen ? h('input', { type: 'file', accept: '.json,application/json', hidden: true, 'aria-hidden': 'true', tabindex: '-1' }) : null;
    k.haupt = h('div', { class: 'sp-haupt' }, k.palette.rahmen, k.flaeche, k.rueckmeldung.rahmen);
    // Auf Seiten für Lernende fokussierbar, damit der versteckte Debug-Knopf auch mit der Tastatur erscheint; ohne Hinweis.
    k.statusZeile = h('div', { class: 'le-status', role: 'status', tabindex: erstellen ? null : '0' });
    // Er steht rechts in der Statuszeile: In der Werkzeugleiste ist kein Platz, und dort unten fällt er nicht auf.
    k.debugKnopf = debug.baueKnopf();
    k.status = new Statuszeile(k.statusZeile, () => k.aktualisiereAnzeige());
    k.simBand = global.PlanSimModus.band(knoepfe.zuruecksetzen);
    const klassen = 'le-wurzel sp-wurzel' + (erstellen ? ' sp-erstellen' : '') + (optionen.fuellen ? ' sp-fuellen' : '') + (lesen ? ' sp-lesen' : '');
    k.andockfeld = teilDerLogo('PlanAndockfeld', k);
    k.wurzel = h('div', { class: klassen, tabindex: '0' },
      k.lesenBand, k.kopf ? k.kopf.rahmen : null, werkzeugleisteFuer(k), k.erstellBand, k.musterBand, k.simBand.element, k.haupt, k.andockfeld.element, statusleiste(k.statusZeile, k.debugKnopf), k.entwurfWahl, k.dateiWahl);
    k.huelle = h('div', { class: 'sp-huelle' + (optionen.fuellen ? ' sp-fuellen' : '') }, k.wurzel);
    container.textContent = '';
    container.appendChild(k.huelle);
    k.menues = new Menue(k.wurzel, k.kennung, k.aufraeumer);
    k.dialoge = new Dialog(k.wurzel, () => k.menues.schliesse());
    k.ablageUi = new AblageOberflaeche(k.wurzel, k.dialoge, k.aufraeumer);
  }

  // ==================================================================
  // Zeichnen
  // ==================================================================
  const leitungsPfad = (punkte) => pfad(punkte.map((q) => ({ x: q[0], y: q[1] })));
  const markenKnoten = (m) => m.zeilen.map((zeile, i) => s('text', { class: m.klasse, x: m.x, y: m.y + i * m.abstand, 'text-anchor': m.anker, text: zeile }));

  /** Die Knoten der Leitungen; ein Plan ohne Simulation und Auswahl zeichnet sie in Ruhe. */
  function leitungsKnoten(modell, sim, gewaehlt) {
    const leitungen = [];
    modell.leitungen.forEach((l) => {
      if (!Array.isArray(l.punkte) || l.punkte.length < 2) return;
      const art = sim ? sim.leitung(l.id) : null;
      const klasse = 'sp-leitung' + (gewaehlt.has(l.id) ? ' sp-gewaehlt' : '') + (art && art.klasse ? ' ' + art.klasse : '');
      leitungen.push(s('path', { class: klasse, d: leitungsPfad(l.punkte), 'data-id': l.id }, art ? s('title', { text: 'Leitung: ' + art.text }) : null));
    });
    return leitungen;
  }

  /** Die Knoten der Verbindungspunkte: dort, wo eine Leitung auf einem Anschluss, einer Schiene oder einer Leitung abzweigt. */
  function verbindungspunktKnoten(modell) {
    const anschluesse = [];
    const schienen = [];
    modell.bauteile.forEach((b) => {
      if (b.typ === 'schiene') schienen.push(Bib.schienenLinie(b));
      else if (Bib.eintrag(b.typ) && Bib.eintrag(b.typ).anschluesse.length) Bib.anschlussLagen(b).forEach((a) => anschluesse.push([a.x, a.y]));
    });
    const punkte = Leitungen.verzweigungspunkte(modell.leitungen.filter((l) => Array.isArray(l.punkte)), anschluesse, schienen);
    return punkte.map((q) => s('circle', { class: 'sp-punkt', cx: q[0], cy: q[1], r: 3 }));
  }

  /**
   * Die Knoten der Bauteile und ihrer Beschriftung, dazu die Plätze der Beschriftungen (`marken`) und die Ausdehnung
   * { breit, hoch } des Inhalts einschließlich der Beschriftung.
   */
  function bauteilKnoten(modell, sim, gewaehlt) {
    const koerper = [];
    const texte = [];
    const marken = [];
    const ausdehnung = modell.ausdehnung();
    let breit = ausdehnung ? ausdehnung.x2 : 0;
    let hoch = ausdehnung ? ausdehnung.y2 : 0;
    modell.bauteile.forEach((b) => {
      const g = Symbole.zeichne(b, sim ? sim.zustand(b) : {});
      const kb = Symbole.begrenzung(b);
      if (sim) sim.markiere(g, b);
      if (sim && sim.betaetigt(b)) koerper.push(haloUm(b, 'sp-geraet-betaetigt'));
      if (gewaehlt.has(b.id)) {
        g.classList.add('sp-ausgewaehlt');
        koerper.push(s('rect', { class: 'sp-halo', x: kb.x1 - 4, y: kb.y1 - 4, width: kb.x2 - kb.x1 + 8, height: kb.y2 - kb.y1 + 8 }));
      }
      koerper.push(g);
      Beschriftung.marken(b, kb, textBreite).forEach((m) => {
        m.id = b.id;
        marken.push(m);
        markenKnoten(m).forEach((n) => texte.push(n));
        breit = Math.max(breit, m.x2);
        hoch = Math.max(hoch, m.y2);
      });
    });
    return { koerper, texte, marken, breit, hoch };
  }

  function zeichneLeitungen(k, sim, gewaehlt) {
    k.leitungsEbene.replaceChildren(...leitungsKnoten(k.modell, sim, gewaehlt));
  }

  function zeichneVerbindungspunkte(k) {
    k.punktEbene.replaceChildren(...verbindungspunktKnoten(k.modell));
  }

  /** Zeichnet Bauteile und ihre Beschriftung; gibt die Ausdehnung { breit, hoch } des Inhalts zurück. */
  function zeichneBauteile(k, sim, gewaehlt) {
    const teile = bauteilKnoten(k.modell, sim, gewaehlt);
    const texte = teile.texte;
    k.markenListe = teile.marken;
    if (sim) sim.texte().forEach((n) => texte.push(n));
    k.bauteilEbene.replaceChildren(...teile.koerper);
    k.textEbene.replaceChildren(...texte);
    return { breit: teile.breit, hoch: teile.hoch };
  }

  /** Passt Größe der Fläche, Zoom und Raster dem Inhalt an. */
  function passeGroesseAn(k, inhalt) {
    const { LINKS, OBEN, RAND, RASTER } = k.masse;
    k.groesse = { x: LINKS + inhalt.breit + RAND, y: inhalt.hoch + OBEN + RAND };
    k.svg.setAttribute('width', Math.ceil(k.groesse.x * k.ansicht.zoom));
    k.svg.setAttribute('height', Math.ceil(k.groesse.y * k.ansicht.zoom));
    k.welt.setAttribute('transform', 'scale(' + k.ansicht.zoom + ')');
    k.strompfade.positioniere();
    const rasterSchritt = (k.ansicht.zoom >= 0.6 ? RASTER : 2 * RASTER) * k.ansicht.zoom;
    k.rasterMuster.setAttribute('width', rasterSchritt);
    k.rasterMuster.setAttribute('height', rasterSchritt);
  }

  /** Zeichnet den Plan ganz neu; in der Simulation zeigt er den Zustand der Anlage (die Auswahl bleibt, wird aber nicht gezeigt). */
  function zeichne(k) {
    const sim = k.simModus.beginneZeichnen();
    const gewaehlt = new Set(sim ? [] : k.auswahl.ids());
    zeichneLeitungen(k, sim, gewaehlt);
    zeichneVerbindungspunkte(k);
    const inhalt = zeichneBauteile(k, sim, gewaehlt);
    if (sim) sim.fokusWieder();
    k.strompfade.zeichne();
    passeGroesseAn(k, inhalt);
    zeichneVorschau(k);
    k.aktualisiereAnzeige();
    k.zuordnung.zeige();
    k.programmAnzeige.zeige();
  }

  const haloUm = (b, klasse) => {
    const kb = Symbole.begrenzung(b);
    return s('rect', { class: klasse, x: kb.x1 - 4, y: kb.y1 - 4, width: kb.x2 - kb.x1 + 8, height: kb.y2 - kb.y1 + 8 });
  };

  const rahmenUm = (k, ids, klasse) => ids.map((id) => k.bauteilMitId(id)).filter(Boolean).map((b) => haloUm(b, klasse));

  /** Ein Rahmen um alle Symbole der Betriebsmittel unter dem Zeiger und mit dem Tastaturfokus. */
  function vorschauBedienung(k) {
    return rahmenUm(k, k.simModus.hervorgehoben(), 'sp-halo sp-bedienhalo');
  }

  /** Beim Bearbeiten: ein zurückhaltender Rahmen um die übrigen Symbole der gewählten und gezeigten Betriebsmittel. */
  function vorschauZugehoerige(k) {
    const ids = Beschriftung.zugehoerigeSymbole(k.modell.bauteile, k.auswahl.ids(), k.zeiger.bauteilVonTreffer(k.hover));
    return rahmenUm(k, ids, 'sp-zugehoerig');
  }

  /** Mögliche Ziele einer Leitung: alle Anschlüsse; das Ziel unter dem Zeiger stärker, dazu die Schiene oder Leitung, auf der es liegt. */
  function vorschauLeitung(k, a) {
    const teile = [];
    k.modell.bauteile.forEach((b) => {
      const e = Bib.eintrag(b.typ);
      if (!e || !e.anschluesse.length) return;
      Bib.anschlussLagen(b).forEach((p) => teile.push(s('circle', { class: 'sp-ziel-kandidat', cx: p.x, cy: p.y, r: 4 })));
    });
    const ziel = a.ziel;
    if (ziel) {
      const l = ziel.art === 'leitung' ? k.leitungMitId(ziel.id) : null;
      const b = ziel.art === 'schiene' ? k.bauteilMitId(ziel.id) : null;
      if (l) teile.push(s('path', { class: 'sp-zielleitung', d: leitungsPfad(l.punkte) }));
      if (b) {
        const li = Bib.schienenLinie(b);
        teile.push(s('path', { class: 'sp-zielleitung', d: leitungsPfad([ [li.x1, li.y1], [li.x2, li.y2] ]) }));
      }
      teile.push(s('circle', { class: 'sp-ziel', cx: ziel.punkt[0], cy: ziel.punkt[1], r: 8 }));
    }
    if (a.weg) {
      const art = a.grund ? ' sp-vorschau-verboten' : ziel ? '' : ' sp-vorschau-frei';
      teile.push(s('path', { class: 'sp-vorschau' + art, d: leitungsPfad(a.weg) }));
    }
    teile.push(s('circle', { class: 'sp-start', cx: a.vonPunkt[0], cy: a.vonPunkt[1], r: 5 }));
    return teile;
  }

  /** Die Griffe an den Enden einer gewählten Schiene; während des Ziehens nur der aktive. */
  function vorschauGriffe(k) {
    const halbe = k.masse.GRIFF / k.ansicht.zoom;
    const griff = (x, y, klasse) => s('rect', { class: klasse, x: x - halbe, y: y - halbe, width: 2 * halbe, height: 2 * halbe });
    const a = k.aktion;
    if (!k.sim && !k.lesen && !a) {
      const teile = k.zeiger.schienenGriffe().map((g) => griff(g.x, g.y, 'sp-griff'));
      const st = k.zeiger.gewaehltesStueck();
      if (st && !k.modell.istFest(st.id)) teile.push(s('line', { class: 'sp-stueck', x1: st.a[0], y1: st.a[1], x2: st.b[0], y2: st.b[1] }));
      return teile;
    }
    const b = a && a.art === 'schienenende' ? k.bauteilMitId(a.id) : null;
    if (!b) return [];
    const li = Bib.schienenLinie(b);
    return [griff(a.ende === 'anfang' ? li.x1 : li.x2, li.y1, 'sp-griff sp-griff-aktiv')];
  }

  /**
   * Zusammengehörige Symbole, Vorschau beim Ziehen einer Leitung und beim Setzen eines Bauteils, Auswahlrahmen, Hilfslinie
   * und Griffe (billig, ohne alles neu zu zeichnen).
   */
  function zeichneVorschau(k) {
    const a = k.aktion;
    let teile = [];
    if (k.sim) teile = vorschauBedienung(k);
    else if (a && a.art === 'leitung' && a.bewegt) teile = vorschauLeitung(k, a);
    else if (a && a.art === 'rahmen' && a.bewegt) {
      teile = [s('rect', { class: 'sp-rahmen', x: Math.min(a.x0, a.x1), y: Math.min(a.y0, a.y1), width: Math.abs(a.x1 - a.x0), height: Math.abs(a.y1 - a.y0) })];
    }
    const setzen = k.sim ? null : k.palette.vorschau();
    if (setzen) teile.push(setzen.knoten);
    const fuehrung = setzen ? setzen.fuehrung : k.fuehrung;
    if (fuehrung) teile.push(s('line', { class: 'sp-fuehrung', x1: fuehrung.x, y1: fuehrung.y1, x2: fuehrung.x, y2: fuehrung.y2 }));
    const zugehoerige = k.sim ? [] : vorschauZugehoerige(k);
    k.vorschauEbene.replaceChildren(...zugehoerige.concat(teile, vorschauGriffe(k)));
  }

  // ==================================================================
  // Anzeige
  // ==================================================================
  function statusText(k) {
    if (k.status.meldung) return k.status.meldung;
    if (k.sim) {
      return k.sim.hinweis || 'Taster mit gedrückter Maustaste betätigen (beim Loslassen springen sie zurück), Schalter und Schutzorgane anklicken. '
        + 'Mit Tab und den Pfeiltasten ein Bauteil wählen, Leertaste oder Enter betätigt es.';
    }
    if (k.lesen) return 'Nur Ansicht: Der Plan lässt sich nicht mehr ändern. ' + (k.programm.bauteile().length ? 'Ein Doppelklick auf die LOGO! zeigt ihr Programm. ' : '') + 'Ziehen mit der Maus verschiebt die Ansicht, Strg+Mausrad zoomt, „Simulation starten“ probiert den Plan aus.';
    const setzen = k.palette.vorschau();
    if (setzen && setzen.grund) return setzen.grund;
    if (k.platzEintrag) return k.platzEintrag.titel + ' platzieren: auf die Zeichenfläche klicken (Esc bricht ab).';
    if (k.aktion && k.aktion.art === 'leitung' && k.aktion.bewegt) return k.aktion.grund || 'Leitung ziehen: auf einem Anschluss, einer Schiene oder einer Leitung loslassen (Esc bricht ab).';
    const stueck = k.zeiger.hinweis() ? null : k.zeiger.gewaehltesStueck();
    if (stueck && !k.modell.istFest(stueck.id)) {
      return 'Leitung gewählt: ' + (stueck.waagerecht ? '↑ und ↓' : '← und →') + ' verschieben das markierte Stück, Entf löscht die Leitung.';
    }
    // Die LOGO! dreht sich nicht, und ein Doppelklick öffnet ihr Programm statt der Eigenschaften.
    const gewaehlt = k.auswahl.ids();
    const drehen = !gewaehlt.length || auswahlDrehbar(k) ? 'R dreht, ' : '';
    const doppelklick = gewaehlt.length === 1 && k.programm.hat(gewaehlt[0]) ? 'Doppelklick öffnet das Programm, Enter die Eigenschaften, ' : 'Doppelklick auf ein Bauteil beschriftet es, ';
    return k.zeiger.hinweis()
      || 'Bauteile aus der Leiste auf die Fläche ziehen. Leitung: von einem Anschluss, einer Schiene oder Leitung zu einem Anschluss, einer Schiene oder Leitung ziehen. '
      + 'Rahmen aufziehen oder Umschalt+Klick wählt mehrere Teile, ' + doppelklick + drehen + 'Entf löscht, Strg+Mausrad zoomt.';
  }

  /** Die Kennung des einen gewählten Bauteils, dessen Eigenschaften sich öffnen lassen, sonst null. */
  function auswahlEigenschaften(k) {
    const ids = k.auswahl.ids().filter(k.bauteilMitId);
    if (ids.length !== 1 || k.auswahl.ids().length !== 1) return null;
    const e = Bib.eintrag(k.bauteilMitId(ids[0]).typ);
    return e && e.typ !== 'schiene' ? ids[0] : null;
  }

  /** Das Bauteil, dessen Programm der Knopf „Programm“ öffnet: das gewählte, sonst das einzige; null, wenn beides nicht zutrifft. */
  function programmBauteil(k) {
    const ids = k.programm.bauteile();
    const gewaehlt = ids.filter((id) => k.auswahl.enthaelt(id));
    return gewaehlt.length === 1 ? gewaehlt[0] : ids.length === 1 ? ids[0] : null;
  }

  /** Das Bauteil, dessen Programm der Knopf in der Simulation zeigt: das gezeigte, sonst das des Bearbeitens, sonst das erste. */
  const anzeigeBauteil = (k) => k.programmAnzeige.offen() || programmBauteil(k) || k.programm.bauteile()[0];

  /** Beim Bearbeiten öffnet der Knopf das Programm; in der Simulation schaltet er seine Anzeige ein und aus. */
  function aktualisiereProgrammknopf(k) {
    const knopf = k.knoepfe.programm;
    const an = k.programmAnzeige.offen() !== null;
    knopf.classList.toggle('sp-aktiv', an);
    if (k.sim) {
      knopf.setAttribute('aria-pressed', an ? 'true' : 'false');
      knopf.hidden = k.programm.bauteile().length === 0;
      knopf.disabled = false;
      knopf.title = an ? 'Das Programm der LOGO! ausblenden' : 'Das Programm der LOGO! mit den Signalen der Simulation zeigen (Doppelklick auf die LOGO!)';
      return;
    }
    knopf.removeAttribute('aria-pressed');
    const grund = k.programm.hindernis() || (programmBauteil(k) === null ? 'Wähle zuerst das Bauteil, dessen Programm du öffnen willst.' : '');
    knopf.hidden = k.programm.bauteile().length === 0;
    knopf.disabled = grund !== '';
    knopf.title = grund || (k.lesen ? 'Das Programm der LOGO! ansehen (Doppelklick auf die LOGO!)' : 'Das Programm der LOGO! ansehen und ändern (Doppelklick auf die LOGO!)');
  }

  function auswahlDrehbar(k) {
    return k.auswahl.ids().some((id) => {
      const b = k.bauteilMitId(id);
      const e = b ? Bib.eintrag(b.typ) : null;
      return !!e && e.rolle !== 'quelle' && e.rolle !== 'inneres' && e.anschluesse.length > 0;
    });
  }

  /** Knöpfe, Bänder und Klassen der Wurzel dem Zustand anpassen. */
  function aktualisiereKnoepfe(k, simuliert) {
    const { knoepfe, ansicht } = k;
    const gesperrt = k.lesen || simuliert;
    knoepfe.rueckgaengig.disabled = !k.modell.kannRueckgaengig() || gesperrt;
    knoepfe.wiederholen.disabled = !k.modell.kannWiederholen() || gesperrt;
    knoepfe.loeschen.disabled = !k.auswahl.ids().some(k.gibtEs) || gesperrt;
    knoepfe.drehen.disabled = !auswahlDrehbar(k) || gesperrt;
    knoepfe.eigenschaften.disabled = auswahlEigenschaften(k) === null || gesperrt;
    aktualisiereProgrammknopf(k);
    knoepfe.zuordnung.hidden = k.zuordnung.bauteile().length === 0;
    knoepfe.zuordnung.setAttribute('aria-pressed', k.zuordnung.offen() !== null ? 'true' : 'false');
    knoepfe.zuordnung.classList.toggle('sp-aktiv', k.zuordnung.offen() !== null);
    if (knoepfe.pruefen) aktualisierePruefen(k, simuliert);
    knoepfe.simulation.textContent = simuliert ? 'Simulation beenden' : 'Simulation starten';
    knoepfe.simulation.classList.toggle('sp-knopf-sim-an', simuliert);
    k.simBand.element.hidden = !simuliert;
    if (simuliert) k.simModus.aktualisiereBand();
    k.palette.eintraege.forEach((x) => {
      x.knopf.disabled = simuliert;
      x.knopf.classList.toggle('sp-aktiv', k.platzEintrag === x);
    });
    knoepfe.kleiner.disabled = ansicht.zoom <= Ansicht.ZOOM_MIN + 1e-6;
    knoepfe.groesser.disabled = ansicht.zoom >= Ansicht.ZOOM_MAX - 1e-6;
    knoepfe.stufe.textContent = Math.round(ansicht.zoom * 100) + ' %';
    k.dateiKnopf.hidden = !k.datei.eintraege().length;
    const istMuster = k.seite.id === 'muster';
    k.wurzel.classList.toggle('sp-simulation', simuliert);
    k.wurzel.classList.toggle('sp-lesen', k.lesen);
    k.wurzel.classList.toggle('sp-platzieren', !!k.platzEintrag);
    k.wurzel.classList.toggle('sp-seite-muster', istMuster);
    k.wurzel.classList.toggle('sp-seite-vorgabe', k.erstellen && k.seite.id === 'eigen');
    k.wurzel.classList.toggle('sp-seite-probe', k.erstellen && k.seite.id === 'probe');
    k.lesenBand.hidden = !k.lesen;
    k.debugKnopf.hidden = !debug.debugKnopfSichtbar({ erstellen: k.erstellen, freigeschaltet: k.debugFrei });
  }

  /**
   * „Lösung prüfen“: im Erstellmodus nur auf Musterlösung und Ausprobieren. Ohne Anforderungen bleibt der Knopf sichtbar, aber
   * aria-disabled, und der Hinweis daneben sagt, warum (ein gesperrter Knopf könnte das nicht).
   */
  function aktualisierePruefen(k, simuliert) {
    const { knoepfe } = k;
    knoepfe.pruefen.disabled = simuliert;
    if (!k.erstellen) return;
    const verfuegbar = k.seite.id !== 'eigen';
    const moeglich = k.rueckmeldung.kannPruefen();
    knoepfe.pruefen.hidden = !verfuegbar;
    knoepfe.pruefen.setAttribute('aria-disabled', moeglich ? 'false' : 'true');
    knoepfe.pruefen.classList.toggle('sp-nicht-moeglich', !moeglich);
    k.pruefHinweis.hidden = !verfuegbar || moeglich;
  }

  function aktualisiereMusterband(k, simuliert) {
    const { knoepfe } = k;
    const istMuster = k.seite.id === 'muster';
    const verandert = istMuster && k.satz.veraendert(k.seite);
    knoepfe.muster.classList.toggle('sp-aktiv', istMuster);
    knoepfe.muster.setAttribute('aria-pressed', istMuster ? 'true' : 'false');
    k.musterBand.hidden = !istMuster;
    k.musterText.textContent = verandert ? 'Musterlösung – verändert' : 'Musterlösung – Original';
    k.musterBand.classList.toggle('sp-veraendert', verandert);
    knoepfe.musterZurueck.hidden = !verandert || k.lesen || simuliert;
  }

  const ERSTELLBAND_NAME = { eigen: 'Du bearbeitest: Vorgabe', muster: 'Du bearbeitest: Musterlösung', probe: 'Ausprobieren – gehört nicht zur Aufgabe' };
  const ERSTELLBAND_TEXT = {
    eigen: 'Damit beginnen die Lernenden (leer oder vorbereitet).',
    muster: 'So soll der Plan am Ende aussehen.',
    probe: 'Zeichne einen Plan wie die Lernenden. „Fertig“ gibt ihn nicht weiter; nach dem Schließen ist er weg.',
  };

  function aktualisiereErstellband(k, simuliert) {
    const { knoepfe } = k;
    const id = k.seite.id;
    const wahl = { eigen: knoepfe.seiteVorgabe, muster: knoepfe.seiteMuster, probe: knoepfe.seiteProbe };
    Object.keys(wahl).forEach((name) => {
      wahl[name].classList.toggle('sp-aktiv', id === name);
      wahl[name].setAttribute('aria-pressed', id === name ? 'true' : 'false');
    });
    k.erstellBand.classList.toggle('sp-erstellband-muster', id === 'muster');
    k.erstellBand.classList.toggle('sp-erstellband-probe', id === 'probe');
    k.erstellBandName.textContent = ERSTELLBAND_NAME[id];
    k.erstellBandText.textContent = ERSTELLBAND_TEXT[id];
    knoepfe.vorgabeInMuster.hidden = id === 'probe';
    knoepfe.musterAlsVorgabe.hidden = id === 'probe';
    knoepfe.probeVonVorgabe.hidden = id !== 'probe';
    knoepfe.probeVonMuster.hidden = id !== 'probe';
    [knoepfe.vorgabeInMuster, knoepfe.musterAlsVorgabe, knoepfe.probeVonVorgabe, knoepfe.probeVonMuster].forEach((x) => { x.disabled = simuliert; });
  }

  function aktualisiereAnzeige(k) {
    const simuliert = k.sim !== null;
    aktualisiereKnoepfe(k, simuliert);
    k.status.klassen(false);
    if (k.knoepfe.muster) aktualisiereMusterband(k, simuliert);
    if (k.erstellen) aktualisiereErstellband(k, simuliert);
    k.statusZeile.textContent = statusText(k);
  }

  /** Nach jeder Änderung des Plans: Auswahl bereinigen, neu zeichnen, beiAenderung aufrufen. */
  function geaendert(k) {
    // Eine Simulation gilt nur für den Plan, mit dem sie begann: Ändert er sich, endet sie.
    const warSim = k.sim !== null;
    if (warSim) k.simModus.stoppe();
    k.status.meldung = '';
    k.hover = null;
    if (k.auswahl.wert && k.auswahl.wert.art === 'knoten') k.auswahl.behalteKnoten(k.gibtEs);
    const offen = k.eigenschaften.offen();
    if (offen !== null && !k.bauteilMitId(offen)) k.eigenschaften.schliesse(false);
    k.zeichne();
    if (warSim) k.zeigeMeldung('Der Plan hat sich geändert, die Simulation ist beendet.', false);
    k.rueckmeldung.nachAenderung();
    if (typeof k.optionen.beiAenderung === 'function') {
      try { k.optionen.beiAenderung(k.editor, k.seite.id); } catch (fehler) { console.error('PlanEditor: beiAenderung', fehler); }
    }
  }

  // ==================================================================
  // Bearbeiten
  // ==================================================================
  /** Zeigt den Satz zu einer abgelehnten Bearbeitung in der Statuszeile (nie als Fenster); gibt zurück, ob sie ging. */
  function ergebnisAnzeigen(k, r) {
    if (r.fehler) k.zeigeMeldung(r.fehler, true);
    return !!r.ok;
  }

  /**
   * Teilt `ids` in die Teile, die sich ändern lassen, und die der gesperrten Vorgabe. Sind nur feste gewählt, sagt der Satz
   * dem Modell nach, warum nichts geschieht; sind beide gewählt, bleiben die festen unberührt und der Satz folgt der Änderung.
   */
  function ohneFeste(k, ids, tat) {
    const fest = ids.filter((id) => k.modell.istFest(id));
    return { frei: ids.filter((id) => fest.indexOf(id) < 0), satz: k.modell.festSatz(fest, tat) };
  }

  function loescheAuswahl(k) {
    if (k.lesen || !k.auswahl.ids().length) return;
    const t = ohneFeste(k, k.auswahl.ids(), 'löschen');
    if (t.satz !== '' && t.frei.length === 0) { k.zeigeMeldung(t.satz, true); return; }
    if (!ergebnisAnzeigen(k, k.modell.loesche(t.frei))) return;
    k.auswahl.leere();
    k.geaendert();
    if (t.satz !== '') k.zeigeMeldung(t.satz + ' Sie bleiben stehen.', true);
  }

  function dreheAuswahl(k) {
    if (k.lesen) return;
    const t = ohneFeste(k, k.auswahl.ids().filter(k.bauteilMitId), 'drehen');
    if (t.satz !== '' && t.frei.length === 0) { k.zeigeMeldung(t.satz, true); return; }
    if (!ergebnisAnzeigen(k, k.modell.drehe(t.frei, 90))) return;
    k.geaendert();
    if (t.satz !== '') k.zeigeMeldung(t.satz + ' Es bleibt stehen.', true);
  }

  /** Nach einem Schritt im Verlauf: Eine laufende Aktion und eine offene Eingabe einer Strompfadnummer enden, der Plan wird neu gezeigt. */
  function nachSchritt(k, gelungen) {
    if (!gelungen) return;
    k.aktion = null;
    k.strompfade.schliesse(false);
    k.geaendert();
  }

  function zurueck(k) {
    k.zuordnung.uebernimm();
    if (!k.lesen) nachSchritt(k, k.modell.rueckgaengig());
  }

  function wieder(k) {
    k.zuordnung.uebernimm();
    if (!k.lesen) nachSchritt(k, k.modell.wiederholen());
  }

  /** Wie weit die Bauteile `ids` nach links und nach oben noch rücken dürfen, bis sie den Rand der Fläche berühren. */
  function untereGrenze(k, ids) {
    let x = Infinity;
    let y = Infinity;
    ids.forEach((id) => {
      const b = k.bauteilMitId(id);
      if (!b) return;
      const kb = Symbole.begrenzung(b);
      x = Math.min(x, kb.x1);
      y = Math.min(y, kb.y1);
    });
    return { x: Math.max(0, x), y: Math.max(0, y) };
  }

  /** Verschiebt die Auswahl um (dx, dy); ein Schritt je Tastendruck. */
  function schiebeAuswahl(k, dx, dy) {
    if (k.lesen) return;
    const alle = k.auswahl.ids().filter((id) => k.bauteilMitId(id));
    if (!alle.length) return;
    const t = ohneFeste(k, alle, 'verschieben');
    if (t.satz !== '' && t.frei.length === 0) { k.zeigeMeldung(t.satz, true); return; }
    const ids = t.frei;
    const grenze = untereGrenze(k, ids);
    const r = k.modell.buche(() => {
      const ergebnis = k.modell.verschiebe(ids, Math.max(dx, -grenze.x), Math.max(dy, -grenze.y));
      if (ergebnis.ok) k.modell.legeAb(ids);
      return ergebnis;
    });
    if (ergebnisAnzeigen(k, r)) {
      k.geaendert();
      if (t.satz !== '') k.zeigeMeldung(t.satz + ' Es bleibt stehen.', true);
    }
  }

  /** Verschiebt das angeklickte Stück der allein gewählten Leitung um ein Raster; gibt zurück, ob eines gewählt ist. */
  function schiebeStueck(k, dx, dy) {
    const stueck = k.zeiger.gewaehltesStueck();
    if (k.lesen || !stueck) return false;
    if (k.modell.istFest(stueck.id)) {
      k.zeigeMeldung(k.modell.festSatz([stueck.id], 'verschieben'), true);
    } else if (stueck.waagerecht ? dy === 0 : dx === 0) {
      k.zeigeMeldung('Das markierte Stück ist ' + (stueck.waagerecht ? 'waagerecht: Es lässt sich mit ↑ und ↓' : 'senkrecht: Es lässt sich mit ← und →') + ' verschieben.', false);
    } else {
      const ziel = [Math.max(stueck.a[0] + dx, 0), Math.max(stueck.a[1] + dy, 0)];
      const r = k.modell.verschiebeAbschnitt(stueck.id, stueck.index, ziel);
      if (ergebnisAnzeigen(k, r)) {
        if (r.stueck) k.stueck = { id: stueck.id, a: r.stueck[0], b: r.stueck[1] };
        k.geaendert();
      }
    }
    return true;
  }

  // ==================================================================
  // Tastatur
  // ==================================================================
  /** Strg+O und Strg+S stehen im Menü „Datei“; sie gelten, solange der Fokus im Editor ist. Gibt zurück, ob die Taste verbraucht ist. */
  function dateiTaste(k, e) {
    if (!(e.ctrlKey || e.metaKey) || e.altKey || e.shiftKey || k.dialoge.offen || k.menues.offen || e.defaultPrevented) return false;
    const kuerzel = 'Strg+' + e.key.toUpperCase();
    const eintrag = kuerzel === 'Strg+O' || kuerzel === 'Strg+S' ? k.datei.eintraege().find((x) => x.kuerzel === kuerzel) : null;
    if (eintrag) {
      e.preventDefault();
      if (eintrag.aus) k.zeigeMeldung(eintrag.grund, false); else eintrag.tu();
      return true;
    }
    if (kuerzel !== 'Strg+S') return false;
    e.preventDefault();
    return true;
  }

  /** Esc schließt ein offenes Menü oder Fenster. */
  function schliesseOffenes(k, e) {
    e.preventDefault();
    if (k.menues.offen) {
      const hatAnker = !!k.menues.offen.anker;
      k.schliesseMenue(true);
      if (!hatAnker) k.wurzel.focus({ preventScroll: true });
    } else {
      k.dialoge.schliesse();
    }
  }

  /** Mitten in einem Ziehen wirkt keine Bearbeitungstaste: Der nächste Zeigerschritt überschriebe sie wieder. Esc bricht das Ziehen ab. */
  function zieheTaste(k, e) {
    if (e.key === 'Escape') { e.preventDefault(); k.zeiger.brichAb(); }
    else if (e.key.length > 1 || e.ctrlKey || e.metaKey || /^[rRyYzZaA]$/.test(e.key)) e.preventDefault();
  }

  function bearbeitenTaste(k, e) {
    const strg = e.ctrlKey || e.metaKey;
    const taste = e.key.toLowerCase();
    // Die Pfeiltasten verschieben nur, wenn der Fokus auf der Wurzel oder der Fläche liegt, nicht auf einem Knopf.
    const aufFlaeche = e.target === k.wurzel || e.target === k.flaeche || e.target === k.svg;
    if (strg && taste === 'z') { e.preventDefault(); if (e.shiftKey) wieder(k); else zurueck(k); }
    else if (strg && taste === 'y') { e.preventDefault(); wieder(k); }
    else if (strg && taste === 'a') { e.preventDefault(); k.waehle(k.alleIds()); k.zeichne(); }
    else if (!strg && !e.altKey && taste === 'r') { e.preventDefault(); dreheAuswahl(k); }
    else if (taste === 'delete' || taste === 'backspace') { e.preventDefault(); loescheAuswahl(k); }
    else if (aufFlaeche && !strg && PFEILE[e.key]) {
      e.preventDefault();
      if (!schiebeStueck(k, PFEILE[e.key][0], PFEILE[e.key][1])) schiebeAuswahl(k, PFEILE[e.key][0], PFEILE[e.key][1]);
    }
    else if (aufFlaeche && !strg && !e.altKey && taste === 'enter') {
      const id = auswahlEigenschaften(k);
      if (id !== null) { e.preventDefault(); k.eigenschaften.oeffne(id); }
    } else if (taste === 'escape') {
      if (k.platzEintrag) k.platzEintrag = null; else k.auswahl.leere();
      k.status.meldung = '';
      k.zeichne();
    }
  }

  function beiTaste(k, e) {
    if (e.key === 'Escape' && (k.menues.offen || k.dialoge.offen)) { schliesseOffenes(k, e); return; }
    if (e.key === 'Escape' && k.leistenZug) { e.preventDefault(); k.palette.brichZiehenAb(); return; }
    if (dateiTaste(k, e)) return;
    if (k.sim) {
      if (!k.dialoge.offen && !k.menues.offen && !e.defaultPrevented) k.simModus.taste(e);
      return;
    }
    if (k.dialoge.offen || k.menues.offen || k.lesen || e.defaultPrevented) return;
    if (e.target && /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName)) return;
    if (k.aktion) zieheTaste(k, e);
    else bearbeitenTaste(k, e);
  }

  // ==================================================================
  // Seiten
  // ==================================================================
  /** Zeigt den ganzen Plan, in Breite und Höhe, höchstens in Originalgröße: Beim Öffnen fehlt nichts am Rand. */
  function passeEin(k) {
    k.ansicht.einpassen(false);
    if (k.ansicht.zoom > 1) {
      k.ansicht.zoom = 1;
      k.zeichne();
      k.flaeche.scrollLeft = 0;
      k.flaeche.scrollTop = 0;
    }
  }

  /** Die Seite mit `id`; „Ausprobieren“ beginnt beim ersten Mal als Kopie der Vorgabe. */
  function findeSeite(k, id) {
    if (id === 'probe' && k.erstellen && !k.satz.finde('probe')) k.oberflaeche(k.satz.fuegeHinzu('probe', 'Ausprobieren', klon(k.eigen.modell.schaltung())));
    return k.satz.finde(id);
  }

  function wechsleSeite(k, id) {
    const neu = findeSeite(k, id);
    if (!neu) throw new Error('Unbekannte Seite „' + id + '“ (' + k.satz.liste.map((x) => x.id).join(', ') + ').');
    if (neu === k.seite) return;
    k.programm.schliesse(true);
    k.zuordnung.uebernimm();
    // Eine laufende Simulation beginnt auf der neuen Seite von vorn.
    const warSim = k.sim !== null;
    if (warSim) k.simModus.stoppe();
    k.schliesseMenue();
    k.dialoge.schliesse();
    k.eigenschaften.schliesse(true);
    k.strompfade.schliesse(true);
    k.seite.zoom = k.ansicht.zoom;
    k.seite.scroll = { x: k.flaeche.scrollLeft, y: k.flaeche.scrollTop };
    k.satz.wechsle(id);
    k.seite = k.satz.aktuell;
    k.modell = k.seite.modell;
    k.auswahl.leere();
    k.platzEintrag = null;
    k.aktion = null;
    k.hover = null;
    k.status.meldung = '';
    k.ansicht.zoom = k.seite.zoom;
    k.zeichne();
    k.flaeche.scrollLeft = k.seite.scroll.x;
    k.flaeche.scrollTop = k.seite.scroll.y;
    if (!k.seite.gezeigt) { k.seite.gezeigt = true; passeEin(k); }
    k.rueckmeldung.nachSeitenwechsel();
    if (warSim) k.simModus.starte();
  }

  /** Kopiert den Plan der Seite `von` auf die Seite `nach` und zeigt diese. Strg+Z nimmt es zurück, deshalb fragt nichts nach. */
  function uebernehmen(k, von, nach) {
    if (!k.satz.uebernimm(von, nach)) return;
    wechsleSeite(k, nach);
    k.auswahl.leere();
    k.geaendert();
    passeEin(k);
    k.zeigeMeldung('Die ' + SEITENNAME[von] + ' ist jetzt auch die ' + SEITENNAME[nach] + '. Strg+Z nimmt es zurück.', false);
  }

  // ==================================================================
  // Hörer an den Knöpfen
  // ==================================================================
  function verdrahteSeiten(k) {
    const { knoepfe } = k;
    if (k.erstellen) {
      knoepfe.seiteVorgabe.addEventListener('click', () => wechsleSeite(k, 'eigen'));
      knoepfe.seiteMuster.addEventListener('click', () => wechsleSeite(k, 'muster'));
      knoepfe.seiteProbe.addEventListener('click', () => wechsleSeite(k, 'probe'));
      knoepfe.vorgabeInMuster.addEventListener('click', () => uebernehmen(k, 'eigen', 'muster'));
      knoepfe.musterAlsVorgabe.addEventListener('click', () => uebernehmen(k, 'muster', 'eigen'));
      knoepfe.probeVonVorgabe.addEventListener('click', () => uebernehmen(k, 'eigen', 'probe'));
      knoepfe.probeVonMuster.addEventListener('click', () => uebernehmen(k, 'muster', 'probe'));
    }
    if (knoepfe.muster) {
      knoepfe.muster.addEventListener('click', () => wechsleSeite(k, k.seite.id === 'muster' ? 'eigen' : 'muster'));
      knoepfe.musterZurueck.addEventListener('click', () => {
        if (k.seite.id !== 'muster') return;
        k.satz.zuruecksetzen('muster');
        k.auswahl.leere();
        k.geaendert();
      });
    }
  }

  function verdrahteVollbild(k) {
    const knopf = k.knoepfe.vollbild;
    if (!knopf) return;
    const textSpan = knopf.querySelector('.le-knopf-text');
    const symbolSpan = knopf.querySelector('.le-knopf-symbol');
    const zeigeZustand = () => {
      const an = document.fullscreenElement === k.huelle;
      knopf.setAttribute('aria-pressed', an ? 'true' : 'false');
      knopf.title = an ? 'Vollbild beenden (Esc)' : 'Editor im Vollbild zeigen (Esc beendet es)';
      knopf.setAttribute('aria-label', an ? 'Vollbild beenden' : 'Vollbild');
      textSpan.textContent = an ? 'Vollbild beenden' : 'Vollbild';
      symbolSpan.textContent = an ? '⤡' : '⛶';
    };
    const fehler = (f) => k.zeigeMeldung('Vollbild ist hier nicht möglich' + (f && f.message ? ': ' + f.message : '.'), true);
    knopf.setAttribute('aria-pressed', 'false');
    knopf.addEventListener('click', () => {
      try {
        const antwort = document.fullscreenElement === k.huelle ? document.exitFullscreen() : k.huelle.requestFullscreen();
        if (antwort && typeof antwort.catch === 'function') antwort.catch(fehler);
      } catch (f) { fehler(f); }
    });
    document.addEventListener('fullscreenchange', zeigeZustand);
    k.aufraeumer.push(() => document.removeEventListener('fullscreenchange', zeigeZustand));
  }

  /** Die Themen der Hilfe in der Reihenfolge der Datei; die zur LOGO! nur, wenn der gezeigte Plan eine enthält. */
  const hilfeThemen = (hilfe, mitLogo) => Object.keys(hilfe || {}).map((name) => hilfe[name]).filter((t) => mitLogo || !t.mitLogo);

  /** Hilfe für die Lehrkraft aus der Option `hilfe` (PLAN_HILFE aus editor/hilfe.js, freiwillig). */
  function zeigeHilfe(k) {
    const themen = hilfeThemen(k.optionen.hilfe, k.programm.bauteile().length > 0);
    const inhalt = h('div', { class: 'le-dialog-inhalt' });
    if (!themen.length) inhalt.append(h('p', { text: 'Es gibt keinen Hilfetext.' }));
    themen.forEach((thema) => {
      inhalt.append(h('h3', { class: 'le-hilfe-unter', text: thema.titel }), h('p', { class: 'le-hilfe-kurz', text: thema.kurz }));
      if (thema.schritte && thema.schritte.length) inhalt.append(h('ol', null, ...thema.schritte.map((t) => h('li', { text: t }))));
    });
    k.dialoge.oeffne('Hilfe zum Erstellmodus', inhalt, true).focus({ preventScroll: true });
  }

  function verdrahteKnoepfe(k) {
    const { knoepfe, ansicht } = k;
    k.flaeche.addEventListener('wheel', (e) => ansicht.rad(e), { passive: false });
    knoepfe.groesser.addEventListener('click', () => ansicht.setzeZoom(ansicht.zoom * 1.25));
    knoepfe.kleiner.addEventListener('click', () => ansicht.setzeZoom(ansicht.zoom / 1.25));
    knoepfe.stufe.addEventListener('click', () => ansicht.setzeZoom(1));
    knoepfe.einpassen.addEventListener('click', () => ansicht.einpassen(false));
    knoepfe.rueckgaengig.addEventListener('click', () => zurueck(k));
    knoepfe.wiederholen.addEventListener('click', () => wieder(k));
    knoepfe.drehen.addEventListener('click', () => dreheAuswahl(k));
    knoepfe.loeschen.addEventListener('click', () => loescheAuswahl(k));
    knoepfe.eigenschaften.addEventListener('click', () => {
      const id = auswahlEigenschaften(k);
      if (id !== null) k.eigenschaften.oeffne(id);
    });
    knoepfe.zuordnung.addEventListener('click', () => {
      if (k.zuordnung.offen() !== null) k.zuordnung.schliesse(false);
      else k.zuordnung.oeffne();
    });
    knoepfe.programm.addEventListener('click', () => {
      if (k.sim) { k.programmAnzeige.schalte(anzeigeBauteil(k)); return; }
      const id = programmBauteil(k);
      if (id !== null) k.oeffneProgramm(id);
    });
    if (knoepfe.hilfe) knoepfe.hilfe.addEventListener('click', () => zeigeHilfe(k));
    k.wurzel.addEventListener('keydown', (e) => beiTaste(k, e));
    verdrahteSeiten(k);
    verdrahteVollbild(k);
  }

  // ==================================================================
  // Schnittstelle
  // ==================================================================
  /** Lesemodus nachträglich einschalten. */
  function sperreEditor(k) {
    if (k.lesen || k.erstellen) return;
    k.programm.schliesse(true);
    k.zuordnung.uebernimm();
    k.lesen = true;
    k.satz.sperre();
    k.aktion = null;
    k.platzEintrag = null;
    k.leistenZug = null;
    k.auswahl.leere();
    k.status.meldung = '';
    k.schliesseMenue();
    k.dialoge.schliesse();
    k.eigenschaften.schliesse(false);
    k.strompfade.schliesse(false);
    k.zeichne();
    if (k.rueckmeldung.kannPruefen()) k.rueckmeldung.pruefe();
  }

  /** Baut den Editor ab: alle Hörer an Dokument und Fenster, offenes Menü und Fenster. */
  function beende(k) {
    k.programm.schliesse(true);
    k.zuordnung.uebernimm();
    k.simModus.stoppe();
    k.eigenschaften.schliesse(false);
    k.strompfade.schliesse(false);
    k.aufraeumer.splice(0).forEach((aufraeumen) => aufraeumen());
    k.dialoge.schliesse();
  }

  function baueSchnittstelle(k) {
    const seiteMitId = (id) => {
      const x = id === undefined ? k.eigen : findeSeite(k, id);
      if (!x) throw new Error('Unbekannte Seite „' + id + '“ (' + k.satz.liste.map((y) => y.id).join(', ') + ').');
      return x;
    };
    return {
      aufgabe: k.aufgabe,
      /** Die Schaltung der eigenen Lösung (mit `id` einer anderen Seite deren Schaltung). */
      schaltung: (id) => seiteMitId(id).modell.schaltung(),
      stand: k.datei.stand,
      ladeStand: k.datei.ladeStand,
      nurLesen: () => k.lesen,
      sperre: () => sperreEditor(k),
      /** Der Fingerabdruck der eigenen Lösung als Text (nie der der Musterlösung); wirft bei einem Plan, der sich nicht lesen lässt. */
      antwort: () => global.PlanPruefung.antwort(k.eigen.modell.schaltung()),
      /** Wie der Knopf „Lösung prüfen“; gibt den Bericht zurück, null wenn es nichts zu prüfen gibt oder die Suche noch läuft. */
      pruefe: () => k.rueckmeldung.pruefe(),
      /** Lädt eine Schaltung in die eigene Lösung (mit `id` in eine andere Seite) und zeigt sie; false mit Meldung, wenn sie abgelehnt wird. */
      lade(schaltung, id) {
        if (k.lesen) return false;
        const ziel = seiteMitId(id);
        const abgelehnt = ziel.modell.ladeFehler(schaltung);
        if (abgelehnt) { k.zeigeMeldung('Nicht geladen: ' + abgelehnt, true); return false; }
        // Die Vorgabe gilt nur für die eigene Lösung; ein Stand, der sie verändert, wird abgelehnt.
        const vorgabe = ziel === k.eigen ? ziel.modell.pruefeVorgabe(schaltung) : { schaltung: schaltung };
        if (vorgabe.fehler) { k.zeigeMeldung('Nicht geladen: ' + vorgabe.fehler, true); return false; }
        k.programm.schliesse(true);
        wechsleSeite(k, ziel.id);
        k.modell.lade(vorgabe.schaltung);
        k.auswahl.leere();
        k.ansicht.zoom = 1;
        k.flaeche.scrollLeft = 0;
        k.flaeche.scrollTop = 0;
        k.geaendert();
        passeEin(k);
        return true;
      },
      modus(neu) {
        if (neu !== undefined) {
          if (neu !== 'bearbeiten' && neu !== 'simulation') throw new Error('Unbekannter Modus „' + neu + '“ (bearbeiten, simulation).');
          if (neu === 'simulation') {
            k.programm.schliesse(true);
            k.status.meldung = '';
            k.simModus.starte();
          } else {
            k.simModus.beende();
          }
        }
        return k.sim ? 'simulation' : 'bearbeiten';
      },
      /** Die angezeigte Seite: 'eigen', 'muster' oder im Erstellmodus 'probe'; mit Argument umschalten. */
      seite(neu) {
        if (neu !== undefined) wechsleSeite(k, neu);
        return k.seite.id;
      },
      zoom(neu) {
        if (neu !== undefined) k.ansicht.setzeZoom(neu);
        return k.ansicht.zoom;
      },
      einpassen: () => k.ansicht.einpassen(false),
      entwurf: () => (k.erstellen ? k.entwurf.exportiere() : null),
      veraendert: k.datei.veraendert,
      zieht: () => !!k.aktion || !!k.leistenZug || k.programm.offen() !== null,
      uebernimmEntwurf: k.datei.uebernimmEntwurf,
      meldung: (text, fehler) => k.zeigeMeldung(text, fehler),
      beende: () => beende(k),
    };
  }

  // ==================================================================
  // Start
  // ==================================================================
  /** Die Seiten des Editors: im Erstellmodus die des Entwurfs, sonst die eigene Lösung und, wenn erlaubt, die Musterlösung. */
  function erzeugeSeiten(k) {
    const { aufgabe, optionen } = k;
    const satzOptionen = { name: 'PlanEditor', neuesModell: Entwurf.neuesModell, leererAnfang: Entwurf.leererPlan, nurLesen: k.lesen };
    // Mit gesperrter Vorgabe beginnt die eigene Lösung mit festen Teilen. Ein gespeicherter Stand bringt sein `fest` mit:
    // Er wird immer gezeigt, auch wenn die Vorgabe der Aufgabe sich seither geändert hat (siehe `meldeAbweichung`).
    const sperre = !k.erstellen && aufgabe.vorgabe_gesperrt === true;
    const vorgabe = sperre && !optionen.stand && aufgabe.ausgangsstellung ? global.PlanModell.mitFestenTeilen(aufgabe.ausgangsstellung) : null;
    if (optionen.stand || vorgabe) satzOptionen.anfaenge = { eigen: optionen.stand || vorgabe, muster: aufgabe.musterloesung };
    k.satz = k.erstellen ? k.entwurf.seiten : new EditorSeiten(aufgabe, k.mitMuster, satzOptionen);
    k.oberflaeche = (x) => Object.assign(x, { zoom: 1, scroll: { x: 0, y: 0 }, gezeigt: false });
    k.satz.liste.forEach(k.oberflaeche);
    k.eigen = k.satz.finde('eigen');
    k.seite = k.satz.aktuell;
    k.modell = k.seite.modell;
  }

  /** Der Kontext: die Einstellungen aus Aufgabe und Optionen, der Zustand und die Dienste, die die Teile voneinander brauchen. */
  function erzeugeKontext(aufgabe, optionen) {
    const erstellen = optionen.modus === 'erstellen';
    const entwurf = erstellen ? new Entwurf.Entwurf(aufgabe) : null;
    const eigentlich = erstellen ? entwurf.aufgabe : aufgabe;
    const anzeige = eigentlich.anzeige || {};
    const k = {
      erstellen: erstellen, entwurf: entwurf, aufgabe: eigentlich, optionen: optionen, masse: MASSE,
      kennung: EditorTeile.naechsteKennung(),
      // Jeder Hörer an `document` oder `window` läuft über diese Liste; `beende` führt sie aus (mehrere Editoren auf einer Seite).
      aufraeumer: [],
      anKi: erstellen && typeof optionen.beiFertig === 'function',
      mitMuster: !erstellen && anzeige.musterloesung === true,
      mitExport: !erstellen && anzeige.export === true,
      mitZwischenablage: !erstellen && anzeige.zwischenablage === true,
      mitVollbild: !erstellen && optionen.vollbild === true && document.fullscreenEnabled === true,
      lesen: !erstellen && optionen.nurLesen === true,
      // Die Rückmeldung: „Lösung prüfen“ mit dem Schalter feedback; ohne ihn rechnet nur der Lesemodus einer abgegebenen Lösung
      // (Nachbewerten durch die Lehrkraft); im Erstellmodus zeigt die Musterlösung ihre Formverstöße live.
      mitFeedback: !erstellen && anzeige.feedback === true,
      mitNachbewertung: !erstellen && anzeige.feedback !== true && !!global.PlanPruef && Array.isArray(eigentlich.anforderungen) && eigentlich.anforderungen.length > 0,
      mitFormLive: erstellen && !!global.PlanPruef,
      // Im Erstellmodus gibt es „Lösung prüfen“ auf Musterlösung und Ausprobieren; ob es möglich ist, sagt `rueckmeldung.kannPruefen`.
      // Der Zustand der Oberfläche:
      aktion: null,          // laufende Mausaktion (siehe zeiger.js)
      platzEintrag: null,    // in der Leiste angeklickter Eintrag, wartet auf den Klick in die Fläche
      leistenZug: null,      // laufendes Ziehen aus der Leiste
      fuehrung: null,        // Hilfslinie beim Verschieben: { x, y1, y2 } auf der Achse, an der ein Bauteil einrastet
      hover: null,           // was unter dem Zeiger liegt (nur für die Statuszeile und die Markierung)
      markenListe: [],       // die Beschriftungen der letzten Zeichnung mit Rechteck: { id, name, x1, y1, x2, y2, … }
      groesse: { x: 0, y: 0 },
      debugFrei: false,      // Seiten für Lernende: Der Debug-Knopf ist freigeschaltet
      sim: null,             // die laufende Simulation (siehe sim-modus.js) oder null im Bearbeitungsmodus
      auswahl: new Auswahl(), // Kennungen: Bauteile (B…) und Leitungen (V…) gemischt
      stueck: null,          // zuletzt angeklicktes Leitungsstück { id, a, b } (siehe zeiger.js, gewaehltesStueck)
    };
    if (k.mitMuster && !k.aufgabe.musterloesung) throw new Error('PlanEditor: anzeige.musterloesung ist true, aber die Aufgabe hat keine musterloesung.');
    if (k.mitFeedback && !global.PlanPruef) throw new Error('PlanEditor: Für anzeige.feedback muss PlanPruef (kern/plan-pruef.js) vorher geladen sein.');
    erzeugeSeiten(k);
    return k;
  }

  /** Abfragen und Dienste am Kontext. */
  function ergaenzeDienste(k) {
    const { aufgabe, erstellen, entwurf } = k;
    const bauteilMitId = (id) => k.modell.bauteile.find((b) => b.id === id) || null;
    const leitungMitId = (id) => k.modell.leitungen.find((l) => l.id === id) || null;
    Object.assign(k, {
      bauteilMitId, leitungMitId,
      alleIds: () => k.modell.bauteile.map((b) => b.id).concat(k.modell.leitungen.map((l) => l.id)),
      gibtEs: (id) => bauteilMitId(id) !== null || leitungMitId(id) !== null,
      bauteilName: (b) => {
        const e = Bib.eintrag(b.typ);
        const name = e ? e.name : b.typ;
        return typeof b.bmk === 'string' && b.bmk !== '' ? name + ' ' + b.bmk : name;
      },
      stufen: () => Beschriftung.stufen(erstellen ? entwurf.beschriftung : aufgabe.beschriftung, erstellen),
      punkt: (e) => {
        const p = k.ansicht.punkt(e);
        return { x: p.x - k.masse.LINKS, y: p.y - k.masse.OBEN };
      },
      zeichne: () => zeichne(k),
      zeichneVorschau: () => zeichneVorschau(k),
      aktualisiereAnzeige: () => aktualisiereAnzeige(k),
      geaendert: () => geaendert(k),
      statusText: () => statusText(k),
      zeigeMeldung: (text, fehler) => k.status.zeige(text, fehler),
      ergebnisAnzeigen: (r) => ergebnisAnzeigen(k, r),
      waehle: (ids) => k.auswahl.waehleKnoten(ids),
      untereGrenze: (ids) => untereGrenze(k, ids),
      passeEin: () => passeEin(k),
      schliesseMenue: (fokus) => k.menues.schliesse(fokus),
      oeffneMenue: (e, eintraege, anker) => k.menues.oeffne(e, eintraege, anker),
      auswahlEigenschaften: () => auswahlEigenschaften(k),
      auswahlDrehbar: () => auswahlDrehbar(k),
      dreheAuswahl: () => dreheAuswahl(k),
      loescheAuswahl: () => loescheAuswahl(k),
      zurueck: () => zurueck(k),
      wieder: () => wieder(k),
    });
  }

  /**
   * Ein gespeicherter Stand wird immer gezeigt; weicht er von der gesperrten Vorgabe ab (die Lehrkraft hat sie seither geändert),
   * sagt die Statuszeile, was anders ist. Die festen Teile bleiben so fest, wie der Stand sie hat.
   */
  function meldeAbweichung(k) {
    if (k.erstellen || !k.optionen.stand) return;
    const abweichung = k.eigen.modell.vorgabeAbweichung(k.optionen.stand);
    if (abweichung) k.zeigeMeldung(abweichung + ' Dein Stand wird so gezeigt, wie du ihn gespeichert hast.', true);
  }

  function starte(container, aufgabe, optionen) {
    optionen = optionen || {};
    const k = erzeugeKontext(aufgabe, optionen);
    ergaenzeDienste(k);
    k.knoepfe = baueKnoepfe(k);
    k.dateiKnopf = h('button', { type: 'button', class: 'le-knopf le-datei-knopf', 'aria-haspopup': 'menu', 'aria-expanded': 'false', 'aria-label': 'Datei', title: 'Datei: Öffnen und Speichern', text: 'Datei ▾' });
    Object.assign(k, baueBaender(k));
    baueFlaeche(k);
    k.palette = global.PlanPalette.baue(k);
    k.rueckmeldung = global.PlanRueckmeldungAnsicht.baue(k);
    k.pruefHinweis = k.erstellen ? h('span', {
      class: 'sp-hinweis-pruefen', hidden: true, text: k.rueckmeldung.ohneAnforderungen,
      title: 'Bewertet wird gegen Anforderungen, die die KI aus Aufgabentext und Musterlösung ableitet. Erst danach lässt sich hier prüfen.',
    }) : null;
    k.kopf = k.erstellen ? global.PlanAufgabenkopf.baue(k) : null;
    baueWurzel(k, container);
    k.zeiger = global.PlanZeiger.baue(k);
    k.eigenschaften = global.PlanEigenschaften.baue(k);
    k.zuordnung = teilDerLogo('PlanZuordnung', k);
    k.programm = teilDerLogo('PlanProgramm', k);
    k.programmAnzeige = teilDerLogo('PlanProgrammAnzeige', k);
    k.oeffneProgramm = k.programm.oeffne;
    k.strompfade = global.PlanStrompfade.baue(k);
    k.simModus = global.PlanSimModus.baue(k, k.simBand);
    k.datei = global.PlanDatei.baue(k);
    verdrahteKnoepfe(k);
    debug.verdrahteKnopf({
      knopf: k.debugKnopf, statusZeile: k.statusZeile, erstellen: k.erstellen, ablageUi: k.ablageUi,
      text: () => global.PlanDebug.text(k),
      melde: (satz) => k.zeigeMeldung(satz, false),
      freischalten: () => { k.debugFrei = true; k.aktualisiereAnzeige(); },
    });
    if (k.knoepfe.pruefen) k.knoepfe.pruefen.addEventListener('click', () => k.rueckmeldung.pruefeVomKnopf());
    k.editor = baueSchnittstelle(k);

    k.zeichne();
    passeEin(k);
    k.seite.gezeigt = true;
    k.rueckmeldung.nachSeitenwechsel();
    if (k.lesen && k.rueckmeldung.kannPruefen()) k.rueckmeldung.pruefe();
    if (optionen.startMeldung) k.zeigeMeldung(optionen.startMeldung, false);
    meldeAbweichung(k);
    if (k.erstellen && typeof optionen.beiStart === 'function') {
      try { optionen.beiStart(k.editor); } catch (fehler) { console.error('PlanEditor: beiStart', fehler); }
    }
    return k.editor;
  }

  // ==================================================================
  // Papierfassung: SVG zum Ausdrucken (Schwarz auf Weiß, ohne Browser)
  // ==================================================================
  // Dieselben Figuren wie auf dem Bildschirm (Symbole, Leitungen, Beschriftung, Strompfadnummern); nur der Stil ist ein
  // anderer (Symbole.DRUCK_STIL) und es gibt weder Auswahl noch Simulation. Die Datei steht als Bild auf einer Seite
  // ohne plan.css und bringt ihre Stile mit. Den SVG-Namensraum setzt der Aufrufer (siehe SVG_NS in gemeinsam/editor/dom.js).
  const DRUCK_RAND = 12;
  const DRUCK_SPALTEN = 5;
  const DRUCK_ZELLE = 150;
  const DRUCK_SCHRIFT = 11;
  const DRUCK_ZEILE = 13;

  const druckSvg = (titel, breite, hoehe, inhalt) => dom.druckSvg(Symbole.DRUCK_STIL, titel, breite, hoehe, inhalt);

  /** Der Name teilt sich an Leerzeichen und Bindestrichen in Zeilen, die in eine Zelle des Bogens passen. */
  function zeilenFuer(name) {
    const breite = Math.floor((DRUCK_ZELLE - 8) / (DRUCK_SCHRIFT * 0.58));
    const zeilen = [];
    let zeile = '';
    name.split(' ').forEach((wort) => {
      if (zeile !== '' && (zeile + ' ' + wort).length > breite) {
        zeilen.push(zeile);
        zeile = wort;
      } else {
        zeile = zeile === '' ? wort : zeile + ' ' + wort;
      }
    });
    if (zeile !== '') zeilen.push(zeile);
    return zeilen;
  }

  /**
   * Der Bauteilbogen: alle Bauteile der Leiste nach Gruppen, je das Symbol, wie die Leiste es zeigt (nie mit Anschluss-
   * bezeichnungen), und darunter sein Name (SVG als Text, ohne Namensraum). Die Schiene steht einmal; Lernende schreiben
   * ihren Namen selbst daneben.
   */
  function druckBauteile() {
    return dom.ohneBrowser(() => {
      const inhalt = [];
      let y = DRUCK_RAND;
      Bib.gruppen().forEach((gruppe) => {
        const typen = Bib.typenDerGruppe(gruppe);
        if (!typen.length) return;
        inhalt.push(s('text', { class: 'sp-text sp-fett', x: DRUCK_RAND, y: y + 12, 'font-size': 14, text: gruppe }));
        y += 20;
        for (let i = 0; i < typen.length; i += DRUCK_SPALTEN) {
          const reihe = typen.slice(i, i + DRUCK_SPALTEN);
          const hoehe = Math.max(...reihe.map((e) => Symbole.paletteMass(e.typ).hoehe));
          const zeilen = Math.max(...reihe.map((e) => zeilenFuer(e.name).length));
          reihe.forEach((e, j) => {
            const mass = Symbole.paletteMass(e.typ);
            const x = DRUCK_RAND + j * DRUCK_ZELLE;
            inhalt.push(s('g', { transform: 'translate(' + (x + (DRUCK_ZELLE - mass.breite) / 2) + ' ' + (y + (hoehe - mass.hoehe)) + ')' }, Symbole.palette(e.typ)));
            zeilenFuer(e.name).forEach((z, n) => {
              inhalt.push(s('text', { class: 'sp-text', x: x + DRUCK_ZELLE / 2, y: y + hoehe + 12 + n * DRUCK_ZEILE, 'text-anchor': 'middle', 'font-size': DRUCK_SCHRIFT, text: z }));
            });
          });
          y += hoehe + 12 + zeilen * DRUCK_ZEILE + 6;
        }
        y += 4;
      });
      return druckSvg('Bauteile zum Zeichnen von Hand', DRUCK_RAND * 2 + DRUCK_SPALTEN * DRUCK_ZELLE, y + DRUCK_RAND - 6, inhalt);
    });
  }

  /**
   * Die Vorgabe der Aufgabe, wie der Editor sie beim Start zeigt, ohne Simulation und Bedienelemente (SVG als Text,
   * ohne Namensraum); null, wenn sie keine Bauteile hat. Die Strompfadnummern stehen wie im Editor an ihren Strompfaden. Die Zeichnung
   * ist so groß wie der Plan; ein breiter Plan wird beim Einbinden verkleinert, nie beschnitten.
   */
  function druckVorlage(aufgabe) {
    const stand = aufgabe && aufgabe.ausgangsstellung;
    if (!stand || !(stand.bauteile || []).length) return null;
    return dom.ohneBrowser(() => {
      const modell = new global.PlanModell(aufgabe);
      if (!modell.lade(stand) || !modell.bauteile.length) return null;
      const keine = new Set();
      const teile = bauteilKnoten(modell, null, keine);
      const stufen = Beschriftung.stufen(aufgabe.beschriftung, false);
      const strompfade = global.PlanStrompfade.nummern(MASSE, stufen.strompfade, modell);
      // Der Ausschnitt reicht über alles, was gezeichnet wird: Symbole samt Schrift (der Leiter links einer Schiene), Leitungen,
      // Beschriftungen und Strompfadnummern.
      const punkte = strompfade.punkte.slice();
      modell.bauteile.forEach((b) => {
        const kb = Symbole.begrenzung(b);
        punkte.push([kb.x1, kb.y1], [kb.x2, kb.y2]);
      });
      modell.leitungen.forEach((l) => (l.punkte || []).forEach((q) => punkte.push(q)));
      teile.marken.forEach((m) => punkte.push([m.x1, m.y1], [m.x2, m.y2]));
      const links = Math.min(...punkte.map((q) => q[0]));
      const oben = Math.min(...punkte.map((q) => q[1]));
      const rechts = Math.max(...punkte.map((q) => q[0]));
      const unten = Math.max(...punkte.map((q) => q[1]));
      const dx = DRUCK_RAND - links;
      const dy = DRUCK_RAND - oben;
      const breite = Math.ceil(dx + rechts + DRUCK_RAND);
      const hoehe = Math.ceil(dy + unten + DRUCK_RAND);
      const inhalt = [];
      inhalt.push(s('g', { transform: 'translate(' + dx + ' ' + dy + ')' },
        ...leitungsKnoten(modell, null, keine), ...verbindungspunktKnoten(modell), ...teile.koerper, ...teile.texte, ...strompfade.teile));
      return druckSvg('Vorgegebener Stromlaufplan', breite, hoehe, inhalt);
    });
  }

  global.PlanEditor = {
    starte: starte,
    // Für die Papierfassung (plan_druck_fassung.dart)
    druckBauteile, druckVorlage,
    hilfeThemen,
    standErzeugen: Entwurf.standErzeugen,
    standLesen: Entwurf.standLesen,
    Entwurf: Entwurf.Entwurf,
  };
})(typeof window !== 'undefined' ? window : globalThis);
