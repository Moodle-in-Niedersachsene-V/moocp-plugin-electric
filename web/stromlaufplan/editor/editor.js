/*
 * Stromlaufplan-Editor (global PlanEditor): Lernende zeichnen einen Stromlaufplan aus Bauteilen der Bibliothek, Lehrkräfte
 * bauen im Erstellmodus die Vorgabe und die Musterlösung einer Aufgabe. Der Editor kann Bauteile setzen, verschieben,
 * drehen, löschen, Leitungen ziehen, auswählen, zoomen, Rückgängig, Datei und Seiten, und er beschriftet: Kennzeichen,
 * freier Text, Anschlussbezeichnungen und Strompfadnummern, und er simuliert den Plan (Simulationsmodus, siehe unten). Das
 * Prüfen und die Formulare der Lehrkraft folgen in eigenen Paketen.
 *
 * Abhängigkeiten, in dieser Reihenfolge zu laden: kern/plan-bibliothek.js, gemeinsam/editor/*.js, editor/leitungen.js,
 * editor/beschriftung.js, editor/modell.js, editor/sim-steuerung.js, editor/symbole.js; kern/plan-sim.js ist freiwillig
 * (Prüfung geladener Pläne, Netze, automatische Strompfadnummern); ohne kern/plan-sim.js und editor/sim-steuerung.js gibt
 * es keinen Simulationsmodus und keinen Knopf dafür. Stile in gemeinsam/editor/teile.css und editor/plan.css. Alle
 * eigenen Klassen beginnen mit „sp-“.
 *
 * Schnittstelle:
 *   const editor = PlanEditor.starte(container, aufgabe, { beiAenderung(editor, seite) { … } });
 *   editor.schaltung(id)   die Schaltung der eigenen Lösung (mit `id` einer anderen Seite deren Schaltung), Format wie
 *                          PlanModell.schaltung
 *   editor.antwort()       Platzhalter: der Text der Schaltung der eigenen Lösung (der Teil `ans2` der späteren Antwort).
 *                          Fingerabdruck und Auswertung kommen mit dem Prüfkern.
 *   editor.stand()         der Stand der eigenen Lösung zum Speichern { plan_stand, titel, schaltung };
 *                          editor.ladeStand(text, name) liest ihn (oder eine bloße Schaltung als JSON) und lädt ihn
 *   editor.lade(s, id)     Schaltung in die eigene Lösung (oder die Seite `id`) laden und zeigen; false mit Meldung, wenn
 *                          PlanSim.lies sie ablehnt
 *   editor.seite(id)       'eigen' | 'muster' (im Erstellmodus 'eigen' = Vorgabe, 'muster' = Musterlösung, dazu 'probe' =
 *                          Ausprobieren) zeigen; ohne Argument die angezeigte Seite lesen
 *   editor.modus(m)        'bearbeiten' | 'simulation' einschalten; ohne Argument den Modus lesen. 'simulation' übersetzt den
 *                          Plan der angezeigten Seite mit der Aufgabe; lässt er sich nicht übersetzen, bleibt der Modus
 *                          'bearbeiten' und die Statuszeile nennt den Grund. Ohne PlanSim wirft 'simulation'.
 *   editor.zoom(z)         Zoomstufe setzen (1 = 100 %); ohne Argument lesen
 *   editor.einpassen()     Zoom und Ausschnitt so wählen, dass der ganze Plan sichtbar ist
 *   editor.pruefe()        Platzhalter: meldet in der Statuszeile, dass das Prüfen noch fehlt, und gibt null zurück
 *   editor.nurLesen()      Lesemodus aktiv?   editor.sperre()  schaltet in den Lesemodus (nicht umkehrbar)
 *   editor.beende()        baut den Editor ab: nimmt alle Hörer an Dokument und Fenster ab
 * Nur im Erstellmodus: editor.entwurf() (die Entwurfsdatei als Objekt), editor.veraendert() (Ungespeichertes?),
 *   editor.zieht() (läuft gerade ein Ziehen?), editor.uebernimmEntwurf(quelle) (ersetzt Felder und beide Seiten, je Seite ein
 *   Rückgängig-Schritt), editor.meldung(text, fehler) (Meldung in der Statuszeile).
 *
 * Optionen von starte (alle freiwillig):
 *   modus 'erstellen'     Erstellmodus: `aufgabe` ist dann eine Entwurfsdatei, eine aufgabe.json oder leer
 *   nurLesen              Lesemodus: nichts lässt sich ändern, Ansicht und Zoom bleiben
 *   lesenHinweis          Text des Bandes oben im Lesemodus
 *   stand                 Schaltung, mit der die eigene Lösung beginnt (statt der Vorgabe)
 *   fuellen               true: der Editor füllt die Höhe seines Behälters (sonst eine feste Höhe)
 *   vollbild              true: Knopf „Vollbild“ (nur Lösungsmodus, nur wo der Browser Vollbild erlaubt)
 *   dateiErzeugen         Funktion (stand) → { name, text, mime } für „Speichern“; null: Speichern geht hier nicht
 *   beiDownload           Funktion ({ ok, fehler }) nach jedem Download-Versuch
 *   beiFertig, beiAbbruch Erstellmodus: Funktionen für „Fertig – an die KI geben“ (Argument: der Entwurf) und „Abbrechen“
 *   warnungBeimVerlassen  Erstellmodus: true lässt den Browser vor dem Verlassen mit Ungespeichertem warnen
 *
 * Bedienung: Bauteile aus der Leiste auf die Fläche ziehen oder anklicken und dann in die Fläche klicken. Leitung: von
 * einem Anschluss, einer Schiene oder einer Leitung zu einem Anschluss, einer Schiene oder einer Leitung ziehen. Ein
 * Bauteil verschieben: am Körper ziehen. Eine gewählte Schiene verschiebt sich ebenso; zieht man an einer nicht gewählten
 * Schiene oder Leitung, beginnt dort eine Leitung. Ein innerer Abschnitt einer gewählten Leitung lässt sich seitwärts
 * ziehen. R dreht, Entf löscht, die Pfeiltasten verschieben, Strg+A wählt alles.
 *
 * Beschriftung: Jede Beschriftung (Kennzeichen, freier Text, Anschlussbezeichnung) ist ein eigener Text und lässt sich
 * ziehen; der Versatz steht in `lage` des Bauteils. Ein Doppelklick auf ein Bauteil, Enter auf dem gewählten Bauteil, der
 * Knopf „Eigenschaften“ und das Kontextmenü öffnen ein kleines Feld neben dem Bauteil mit Kennzeichen, freiem Text,
 * Anschlussbezeichnungen und bei verzögerten Spulen der Zeit: Enter übernimmt, Esc schließt ohne Änderung, ein Klick
 * daneben übernimmt, wenn der Eintrag gilt. Wie die Felder aussehen, bestimmt `aufgabe.beschriftung` (die Regeln stehen
 * in editor/beschriftung.js): Kennzeichen und Anschlüsse `automatisch`, `auswahlliste` oder `freitext`, Strompfade
 * `automatisch` (Nummern 1 bis n über jedem Zweig, nichts gespeichert) oder `von_hand` (Doppelklick in den Streifen über
 * dem Zweig, gespeichert in `strompfade`; die Nummer lässt sich seitwärts ziehen). Im Erstellmodus gilt für Kennzeichen
 * und Anschlüsse immer „Auswahlliste, vorbelegt“. Links vom Plan bleibt Platz (LINKS) für Texte links der ersten Spalte.
 *
 * Simulationsmodus: Der Knopf „Simulation starten“ übersetzt den Plan (PlanSim.uebersetze mit der Aufgabe) und schaltet ihn
 * ein. Bearbeiten ist dann gesperrt (der Plan und die Auswahl bleiben, wie sie waren); „Simulation beenden“ zeigt wieder
 * die Bearbeitung. Die Zeichnung zeigt PlanSim.anzeige: Leitungen nach Potential gefärbt (die Legende steht im Band
 * darüber), Kontakte nach Stellung, erregte Spulen, leuchtende Leuchten, Motor mit Drehrichtung und Y oder Δ, ausgelöste
 * Schutzorgane, die Restzeit an laufenden Zeitrelais und ein Band für Kurzschluss und Hinweise. Bedienung: Ein Taster ist
 * betätigt, solange der Zeiger auf ihm gedrückt ist (oder Leertaste oder Enter auf dem fokussierten Taster); Schalter,
 * Not-Halt, Grenztaster und Näherungsschalter schalten bei jedem Klick um, Schutzorgane lösen bei jedem Klick aus oder
 * werden zurückgesetzt. Alle Kontakte eines Betriebsmittels (gleiches Kennzeichen) bewegen sich gemeinsam. Die Uhr gehört
 * der SimSteuerung dieses Editors (editor/sim-steuerung.js); jeder Editor hat seine eigene.
 *
 * Aufbau der Datei: 1. Maße, 2. Stand (Datei), 3. Entwurf (Erstellmodus), 4. Beschriftung zeichnen, 5. Simulation
 * (Hilfen ohne Zustand), 6. Editor.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const Bib = global.PlanBibliothek;
  const Leitungen = global.PlanLeitungen;
  const Symbole = global.PlanSymbole;
  const PlanModell = global.PlanModell;
  const PlanBeschriftung = global.PlanBeschriftung;
  if (!EditorTeile) throw new Error('PlanEditor: EditorTeile (gemeinsam/editor/grund.js) muss vorher geladen sein.');
  if (!Bib || !Leitungen || !Symbole || !PlanModell || !PlanBeschriftung) {
    throw new Error('PlanEditor: PlanBibliothek, PlanLeitungen, PlanSymbole, PlanModell und PlanBeschriftung müssen vorher geladen sein.');
  }
  const { klemme, textBreite, klon, dateiname, formatiereJson, dom, Auswahl, Ansicht, Menue, Dialog, AblageOberflaeche, ablage } = EditorTeile;
  const EditorSeiten = EditorTeile.Seiten;
  if (!dom || !EditorSeiten || !ablage || !Menue || !Dialog || !Ansicht || !Auswahl || !AblageOberflaeche || !EditorTeile.leiste) {
    throw new Error('PlanEditor: Die gemeinsamen Editor-Dateien (gemeinsam/editor/) müssen vorher geladen sein.');
  }
  const { h, s, fange, pfad } = dom;
  const { symbolKnopf, bearbeitenKnoepfe, ansichtKnoepfe, gruppe, werkzeugleiste: baueWerkzeugleiste, seitenband, statusleiste, Statuszeile } = EditorTeile.leiste;

  // ==================================================================
  // 1. Maße
  // ==================================================================
  const RASTER = Bib.RASTER;
  /** Höhe des Streifens über dem Plan, der den Strompfadnummern vorbehalten ist; ein Vielfaches von 2 * RASTER. */
  const STREIFEN = 40;
  /** Freier Raum rechts und unten neben dem Plan. */
  const RAND = 60;
  /** Freier Raum links vom Plan: Hier stehen die Texte der ersten Spalte, die links vom Symbol beginnen. */
  const LINKS = 80;
  /** Grundlinie der Strompfadnummern im Streifen. */
  const STROMPFAD_Y = 27;
  /** Eine Nummer gehört zu dem Zweig, in dessen Ausdehnung (plus diesem Spielraum) ihre Stelle liegt. */
  const ZWEIG_SPIELRAUM = 10;
  const DOPPELKLICK_MS = 400;
  const SCHRIFT_STROMPFAD = 14;
  /** Trefferradius für Anschlüsse in Bildschirmpixeln (in jeder Zoomstufe). */
  const TREFFER_PX = 9;
  /** So weit muss der Zeiger gezogen sein, bevor aus einem Druck ein Ziehen wird (Bildschirmpixel). */
  const ZIEH_PX = 4;
  const GRIFF = 5;              // halbe Kantenlänge der Griffe an den Enden einer gewählten Schiene (Pixel auf dem Bildschirm)
  const ACHSE_ABSTAND = 60;     // so weit darf ein Bauteil über oder unter einem anderen stehen, damit es an dessen Achse einrastet
  /** Größe der Symbole in der Leiste (Bildschirmpixel, längste Seite). */
  const LEISTE_PX = 44;

  const istObjekt = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
  const planFehler = (text) => text;

  // ==================================================================
  // 2. Stand (Datei)
  // ==================================================================
  function leererPlan() {
    return { bauteile: [], leitungen: [] };
  }

  /** Der Stand der eigenen Lösung für Datei und Zwischenablage. */
  function standErzeugen(aufgabe, schaltung) {
    return { plan_stand: 1, titel: aufgabe && typeof aufgabe.titel === 'string' ? aufgabe.titel : '', schaltung: klon(schaltung) };
  }

  /** Liest einen Stand (JSON) oder eine bloße Schaltung; gibt { schaltung } oder { fehler } zurück. */
  function standLesen(text) {
    let wert;
    try {
      wert = JSON.parse(String(text));
    } catch (fehler) {
      return { fehler: planFehler('Das ist keine Datei mit einem Stromlaufplan (kein gültiges JSON).') };
    }
    const schaltung = istObjekt(wert) ? (wert.plan_stand !== undefined ? wert.schaltung : Array.isArray(wert.bauteile) ? wert : null) : null;
    if (!istObjekt(schaltung)) return { fehler: 'Die Datei enthält keinen Stromlaufplan.' };
    return { schaltung: schaltung };
  }

  // ==================================================================
  // 3. Entwurf (Erstellmodus)
  // ==================================================================
  /** Felder, die der Erstellmodus selbst bearbeitet; alle anderen Felder einer geladenen Aufgabe gehen unverändert durch. */
  const ENTWURF_FELDER = ['titel', 'aufgabentext', 'betriebsmittel', 'anzeige', 'beschriftung', 'vorgabe_gesperrt', 'ausgangsstellung', 'musterloesung'];

  const neuesModell = () => new PlanModell({}, { koerper: Symbole.begrenzung });

  /**
   * Ein Entwurf der Lehrkraft (reine Logik ohne DOM): Titel, Aufgabentext, die Betriebsmittel, die Schalter für
   * Lernende, die Stufen der Beschriftung, `vorgabe_gesperrt` und die zwei Seiten (Vorgabe = 'eigen', Musterlösung =
   * 'muster'). Alle übrigen Felder der Quelle (anforderungen, gegenproben …) gehen unverändert durch (`rest`).
   */
  class Entwurf {
    constructor(quelle) {
      const { ausgang, muster } = this._liesFelder(quelle);
      const entwurf = this;
      const aufgabe = {};
      Object.defineProperties(aufgabe, {
        titel: { enumerable: true, get: () => entwurf.titel },
        aufgabentext: { enumerable: true, get: () => entwurf.aufgabentext },
        betriebsmittel: { enumerable: true, get: () => entwurf.betriebsmittel },
        anzeige: { enumerable: true, get: () => entwurf.anzeige },
      });
      Object.assign(aufgabe, this.rest);
      this.aufgabe = aufgabe;
      this.seiten = new EditorSeiten(aufgabe, true, {
        name: 'PlanEditor',
        neuesModell: neuesModell,
        leererAnfang: leererPlan,
        titel: { eigen: 'Vorgabe', muster: 'Musterlösung' },
        anfaenge: { eigen: ausgang || undefined, muster: muster || undefined },
      });
    }

    /** Liest die Felder einer Quelle, ohne die Seiten anzufassen; gibt die Pläne der beiden Seiten zurück ({ausgang, muster}). */
    _liesFelder(quelle) {
      const q = istObjekt(quelle) ? quelle : {};
      const text = (v) => (typeof v === 'string' ? v : '');
      const schalter = (v) => v === true;
      const anz = istObjekt(q.anzeige) ? q.anzeige : {};
      this.titel = text(q.titel);
      this.aufgabentext = text(q.aufgabentext);
      this.betriebsmittel = Array.isArray(q.betriebsmittel) ? klon(q.betriebsmittel) : [];
      this.anzeige = { feedback: schalter(anz.feedback), musterloesung: schalter(anz.musterloesung), export: schalter(anz.export), zwischenablage: schalter(anz.zwischenablage) };
      if (typeof anz.vollbild === 'boolean') this.anzeige.vollbild = anz.vollbild;
      this.beschriftung = istObjekt(q.beschriftung) ? klon(q.beschriftung) : null;
      this.vorgabeGesperrt = typeof q.vorgabe_gesperrt === 'boolean' ? q.vorgabe_gesperrt : null;
      this.rest = {};
      Object.keys(q).forEach((k) => {
        if (k !== 'entwurf' && ENTWURF_FELDER.indexOf(k) < 0) this.rest[k] = klon(q[k]);
      });
      return { ausgang: istObjekt(q.ausgangsstellung) ? q.ausgangsstellung : null, muster: istObjekt(q.musterloesung) ? q.musterloesung : null };
    }

    /**
     * Ersetzt den ganzen Stand durch einen neuen Entwurf (Aufbau wie die Quelle des Konstruktors). Jede Seite bekommt
     * ihren Plan als ein Rückgängig-Schritt. Wirft, ohne etwas zu ändern, wenn eine Seite nicht geladen werden kann.
     * Gibt { felder: [Namen der geänderten Felder], seiten: { eigen, muster: Plan geändert? } } zurück.
     */
    uebernimm(quelle) {
      const seiten = [
        { id: 'eigen', feld: 'ausgangsstellung', name: 'Vorgabe' },
        { id: 'muster', feld: 'musterloesung', name: 'Musterlösung' },
      ];
      seiten.forEach((art) => {
        const q = istObjekt(quelle) ? quelle[art.feld] : null;
        const fehler = istObjekt(q) ? this.seiten.finde(art.id).modell.ladeFehler(q) : null;
        if (fehler) throw new Error(art.name + ': ' + fehler);
      });
      const vorher = JSON.stringify(this.felder());
      const alteRest = Object.keys(this.rest);
      const plaene = this._liesFelder(quelle);
      alteRest.forEach((k) => {
        delete this.aufgabe[k];
      });
      Object.assign(this.aufgabe, this.rest);
      const ergebnis = { felder: [], seiten: {} };
      if (vorher !== JSON.stringify(this.felder())) ergebnis.felder.push('felder');
      seiten.forEach((art) => {
        const modell = this.seiten.finde(art.id).modell;
        const alt = JSON.stringify(modell.schaltung());
        modell.lade((art.id === 'eigen' ? plaene.ausgang : plaene.muster) || leererPlan());
        ergebnis.seiten[art.id] = alt !== JSON.stringify(modell.schaltung());
      });
      return ergebnis;
    }

    /** Alles außer den Plänen, was der Entwurf trägt (für den Vergleich vorher und nachher). */
    felder() {
      return [this.titel, this.aufgabentext, this.betriebsmittel, this.anzeige, this.beschriftung, this.vorgabeGesperrt, this.rest];
    }

    /** Die Entwurfsdatei: eine aufgabe.json mit `entwurf: true`, die Pläne mit Positionen. */
    exportiere() {
      const o = { entwurf: true, titel: this.titel, aufgabentext: this.aufgabentext, betriebsmittel: klon(this.betriebsmittel) };
      Object.assign(o, klon(this.rest));
      o.anzeige = klon(this.anzeige);
      if (this.beschriftung !== null) o.beschriftung = klon(this.beschriftung);
      if (this.vorgabeGesperrt !== null) o.vorgabe_gesperrt = this.vorgabeGesperrt;
      o.ausgangsstellung = this.seiten.finde('eigen').modell.schaltung();
      o.musterloesung = this.seiten.finde('muster').modell.schaltung();
      return o;
    }

    /** Text des ganzen Stands (für „seit dem Speichern geändert?“). */
    schluessel() {
      return JSON.stringify(this.exportiere());
    }
  }

  // ==================================================================
  // 4. Beschriftung zeichnen
  // ==================================================================
  // Die Plätze und Rechtecke kommen aus PlanBeschriftung.marken; hier entstehen nur die Textknoten, eine Zeile je Knoten.
  function markenKnoten(m) {
    return m.zeilen.map((zeile, i) => s('text', { class: m.klasse, x: m.x, y: m.y + i * m.abstand, 'text-anchor': m.anker, text: zeile }));
  }

  // ==================================================================
  // 5. Simulation (Hilfen ohne Zustand)
  // ==================================================================
  const PHASEN = ['L1', 'L2', 'L3'];
  const MAX_HINWEISE = 5;

  /** Ob ein Knoten mit diesen Potentialen ein Kurzschluss ist: zwei Potentiale, außer N und PE allein. Wie im Kern. */
  function istKurzschlussKnoten(potentiale) {
    if (potentiale.length < 2) return false;
    return !(potentiale.length === 2 && potentiale.indexOf('N') >= 0 && potentiale.indexOf('PE') >= 0);
  }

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
    if (potentiale.length === 1 && PHASEN.indexOf(potentiale[0]) >= 0) return { klasse: 'sp-pot-phase', text: 'Außenleiter ' + potentiale[0] };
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

  // ==================================================================
  // 6. Editor
  // ==================================================================
  function starte(container, aufgabe, optionen) {
    optionen = optionen || {};
    const kennung = EditorTeile.naechsteKennung();
    // Jeder Hörer an `document` oder `window` läuft über diese Liste; `beende` führt sie aus (mehrere Editoren auf einer Seite).
    const aufraeumer = [];
    const erstellen = optionen.modus === 'erstellen';
    const anKi = erstellen && typeof optionen.beiFertig === 'function';
    const entwurf = erstellen ? new Entwurf(aufgabe) : null;
    if (erstellen) aufgabe = entwurf.aufgabe;
    const anzeige = aufgabe.anzeige || {};
    const mitMuster = !erstellen && anzeige.musterloesung === true;
    const mitExport = !erstellen && anzeige.export === true;
    const mitZwischenablage = !erstellen && anzeige.zwischenablage === true;
    const mitVollbild = !erstellen && optionen.vollbild === true && typeof document !== 'undefined' && document.fullscreenEnabled === true;
    let lesen = !erstellen && optionen.nurLesen === true;
    const mitSim = !!global.PlanSim && typeof global.SimSteuerung === 'function';
    if (mitMuster && !aufgabe.musterloesung) throw new Error('PlanEditor: anzeige.musterloesung ist true, aber die Aufgabe hat keine musterloesung.');

    // ---------------- Seiten ----------------
    const satzOptionen = { name: 'PlanEditor', neuesModell: neuesModell, leererAnfang: leererPlan, nurLesen: lesen };
    if (optionen.stand) satzOptionen.anfaenge = { eigen: optionen.stand, muster: aufgabe.musterloesung };
    const satz = erstellen ? entwurf.seiten : new EditorSeiten(aufgabe, mitMuster, satzOptionen);
    const seiten = satz.liste;
    const eigen = satz.finde('eigen');
    const oberflaeche = (x) => Object.assign(x, { zoom: 1, scroll: { x: 0, y: 0 }, gezeigt: false });
    seiten.forEach(oberflaeche);
    /** Die Seite mit `id`; „Ausprobieren“ beginnt beim ersten Mal als Kopie der Vorgabe. */
    function findeSeite(id) {
      if (id === 'probe' && erstellen && !satz.finde('probe')) oberflaeche(satz.fuegeHinzu('probe', 'Ausprobieren', klon(eigen.modell.schaltung())));
      return satz.finde(id);
    }
    let seite = satz.aktuell;
    let modell = seite.modell;
    const SEITENNAME = { eigen: 'Vorgabe', muster: 'Musterlösung', probe: 'Ausprobieren' };

    // ---------------- Zustand der Oberfläche ----------------
    const auswahl = new Auswahl();      // ids: Bauteile (B…) und Leitungen (V…) gemischt
    let platzEintrag = null;   // in der Leiste angeklickter Eintrag, wartet auf den Klick in die Fläche
    let aktion = null;         // laufende Mausaktion: { art: 'ziehen' | 'leitung' | 'abschnitt' | 'rahmen' | 'schieben', zeiger, … }
    let leistenZug = null;     // laufendes Ziehen aus der Leiste
    let fuehrung = null;       // Hilfslinie beim Setzen und Verschieben: { x, y1, y2 } auf der Achse, an der ein Bauteil einrastet
    let hover = null;          // was unter dem Zeiger liegt (nur für die Statuszeile und die Markierung)
    let markenListe = [];      // die Beschriftungen der letzten Zeichnung mit Rechteck: { id, name, x1, y1, x2, y2, … }
    let strompfadMarken = [];  // die von Hand gesetzten Strompfadnummern der letzten Zeichnung: { index, x1, y1, x2, y2 }
    let panel = null;          // offenes Feld „Eigenschaften“ (siehe oeffneEigenschaften)
    let streifenFeld = null;   // offenes Eingabefeld einer Strompfadnummer
    let groesse = { x: 0, y: 0 };
    let basis = erstellen ? entwurf.schluessel() : '';
    let abgebaut = false;
    // Die laufende Simulation { steuerung, anlage, eintrag, bedienbar, reihenfolge, halten, zaehler, fokus, hover, hinweis, letzte,
    // countdown } oder null im Bearbeitungsmodus.
    let sim = null;
    const veraendert = () => erstellen && entwurf.schluessel() !== basis;

    // ---------------- Oberfläche aufbauen ----------------
    const knoepfe = {
      ...bearbeitenKnoepfe(),
      ...ansichtKnoepfe(mitVollbild),
      drehen: symbolKnopf('le-nur-bearbeiten', 'Auswahl um 90° drehen (R)', 'Drehen', '⟳'),
      eigenschaften: symbolKnopf('le-nur-bearbeiten', 'Eigenschaften des gewählten Bauteils: Kennzeichen, Text, Anschlüsse (Enter oder Doppelklick)', 'Eigenschaften', '✎'),
      muster: mitMuster ? h('button', { type: 'button', class: 'le-knopf sp-knopf-muster', 'aria-pressed': 'false', title: 'Zwischen deiner Lösung und der Musterlösung umschalten', text: 'Musterlösung' }) : null,
      musterZurueck: mitMuster ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Musterlösung wieder so herstellen, wie sie war (Strg+Z macht das rückgängig)', text: 'Musterlösung zurücksetzen', hidden: true }) : null,
      seiteVorgabe: erstellen ? h('button', { type: 'button', class: 'le-knopf sp-knopf-seite sp-knopf-seite-vorgabe', 'aria-pressed': 'true', title: 'Vorgabe bearbeiten: damit beginnen die Lernenden', text: 'Vorgabe' }) : null,
      seiteMuster: erstellen ? h('button', { type: 'button', class: 'le-knopf sp-knopf-seite sp-knopf-seite-muster', 'aria-pressed': 'false', title: 'Musterlösung bearbeiten: so soll der Plan am Ende aussehen', text: 'Musterlösung' }) : null,
      seiteProbe: erstellen ? h('button', { type: 'button', class: 'le-knopf sp-knopf-seite sp-knopf-seite-probe', 'aria-pressed': 'false', title: 'Einen beliebigen Plan zeichnen wie die Lernenden; gehört nicht zur Aufgabe', text: 'Ausprobieren' }) : null,
      vorgabeInMuster: erstellen ? h('button', { type: 'button', class: 'le-knopf', title: 'Den Plan der Vorgabe als Musterlösung übernehmen (Kopie)', text: 'Vorgabe in Musterlösung übernehmen' }) : null,
      musterAlsVorgabe: erstellen ? h('button', { type: 'button', class: 'le-knopf', title: 'Den Plan der Musterlösung als Vorgabe übernehmen (Kopie)', text: 'Musterlösung als Vorgabe' }) : null,
      probeVonVorgabe: erstellen ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Seite mit einer Kopie der Vorgabe neu beginnen (Strg+Z nimmt es zurück)', text: 'Von der Vorgabe beginnen' }) : null,
      probeVonMuster: erstellen ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Seite mit einer Kopie der Musterlösung neu beginnen (Strg+Z nimmt es zurück)', text: 'Von der Musterlösung beginnen' }) : null,
      abbrechen: erstellen && typeof optionen.beiAbbruch === 'function' ? h('button', { type: 'button', class: 'le-knopf', title: 'Schließt den Editor, ohne der KI einen Entwurf zu geben', text: 'Abbrechen' }) : null,
      fertig: anKi ? h('button', { type: 'button', class: 'le-knopf le-knopf-ok', title: 'Gibt den Entwurf an die KI und beendet den Editor (Strg+S)', text: 'Fertig – an die KI geben' }) : null,
      simulation: mitSim ? h('button', { type: 'button', class: 'le-knopf sp-knopf-sim', title: 'Den Plan ausprobieren: Taster drücken, Schalter umlegen, Schutzorgane auslösen', text: 'Simulation starten' }) : null,
      zuruecksetzen: mitSim ? h('button', { type: 'button', class: 'le-knopf', title: 'Wie Neueinschalten: alle Taster und Schalter in Ruhelage, nichts ausgelöst', text: 'Zurücksetzen' }) : null,
    };
    const dateiKnopf = h('button', { type: 'button', class: 'le-knopf le-datei-knopf', 'aria-haspopup': 'menu', 'aria-expanded': 'false', 'aria-label': 'Datei', title: 'Datei: Öffnen und Speichern', text: 'Datei ▾' });
    const werkzeugleiste = baueWerkzeugleiste(
      dateiKnopf,
      gruppe('Bearbeiten', knoepfe.rueckgaengig, knoepfe.wiederholen, knoepfe.drehen, knoepfe.eigenschaften, knoepfe.loeschen),
      gruppe('Ansicht', knoepfe.kleiner, knoepfe.stufe, knoepfe.groesser, knoepfe.einpassen, knoepfe.vollbild),
      erstellen ? h('span', { class: 'le-leistengruppe sp-seitenwahl', role: 'group', 'aria-label': 'Seite' }, h('span', { class: 'sp-seitenwahl-titel', text: 'Seite:' }), knoepfe.seiteVorgabe, knoepfe.seiteMuster, knoepfe.seiteProbe) : null,
      knoepfe.muster ? gruppe('Prüfen', knoepfe.muster) : null,
      h('span', { class: 'le-abstand' }),
      knoepfe.simulation, knoepfe.abbrechen, knoepfe.fertig);

    const musterText = h('span', { class: 'le-seitenband-text' });
    const musterBand = mitMuster ? seitenband('', { hidden: true }, musterText, knoepfe.musterZurueck) : null;
    const erstellBandName = erstellen ? h('strong', { class: 'sp-seitenband-name' }) : null;
    const erstellBandText = erstellen ? h('span', { class: 'le-seitenband-text' }) : null;
    const erstellBand = erstellen
      ? seitenband('sp-erstellband', null, erstellBandName, erstellBandText, h('span', { class: 'le-abstand' }), knoepfe.vorgabeInMuster, knoepfe.musterAlsVorgabe, knoepfe.probeVonVorgabe, knoepfe.probeVonMuster)
      : null;
    const lesenBand = seitenband('sp-lesenband', { role: 'status', hidden: !lesen }, h('strong', { text: optionen.lesenHinweis || 'Abgegeben – nur Ansicht' }));
    // Band der Simulation: Legende der Leitungsfarben, Zurücksetzen, darunter der Kurzschluss und die Hinweise.
    const legendeEintrag = (klasse, text, titel) => h('span', { class: 'sp-legende-eintrag', title: titel }, h('span', { class: 'sp-legende-farbe ' + klasse }), text);
    const simKurz = mitSim ? h('div', { class: 'sp-sim-kurz' }) : null;
    const simInfo = mitSim ? h('div', { class: 'sp-sim-info' }) : null;
    const simBand = mitSim
      ? h('div', { class: 'sp-simband', hidden: true },
        h('div', { class: 'sp-sim-zeile' },
          h('strong', { text: 'Simulation' }),
          h('span', { class: 'sp-legende', role: 'group', 'aria-label': 'Farben der Leitungen' },
            legendeEintrag('sp-pot-phase', 'Außenleiter', 'Die Leitung führt einen Außenleiter (L1, L2 oder L3)'),
            legendeEintrag('sp-pot-n', 'N', 'Die Leitung führt den Neutralleiter N'),
            legendeEintrag('sp-pot-pe', 'PE', 'Die Leitung führt den Schutzleiter PE'),
            legendeEintrag('sp-pot-aus', 'ohne Spannung', 'Die Leitung ist mit keiner Schiene verbunden'),
            legendeEintrag('sp-pot-kurz', 'Kurzschluss', 'Zwei verschiedene Leiter sind verbunden')),
          h('span', { class: 'le-abstand' }), knoepfe.zuruecksetzen),
        simKurz, simInfo)
      : null;

    // Leiste: die Bauteile der Bibliothek nach Gruppen. Eine Schiene gibt es je Leiter; sie unterscheiden sich nur im Feld `leiter`.
    const leiste = h('div', { class: 'sp-bausteine-innen' });
    const leistenEintraege = [];
    Bib.gruppen().forEach((name) => {
      const typen = Bib.typenDerGruppe(name);
      if (!typen.length) return;
      leiste.append(h('div', { class: 'sp-gruppe', text: name }));
      typen.forEach((e) => {
        const varianten = e.typ === 'schiene' ? Bib.LEITER.map((l) => ({ name: l, felder: { leiter: l }, titel: 'Schiene ' + l })) : [{ name: e.name, felder: {}, titel: e.name }];
        varianten.forEach((v) => {
          const eintrag = { schluessel: e.typ + (v.felder.leiter ? ':' + v.felder.leiter : ''), typ: e.typ, felder: v.felder, name: v.name, titel: v.titel };
          const mass = Symbole.paletteMass(e.typ);
          const faktor = Math.min(1, LEISTE_PX / mass.breite, LEISTE_PX / mass.hoehe);
          const mini = s('svg', { class: 'sp-mini', viewBox: '0 0 ' + mass.breite + ' ' + mass.hoehe, width: Math.ceil(mass.breite * faktor), height: Math.ceil(mass.hoehe * faktor) }, Symbole.palette(e.typ));
          eintrag.knopf = h('button', { type: 'button', class: 'sp-eintrag', 'data-schluessel': eintrag.schluessel, title: v.titel + ' (ziehen oder anklicken)' },
            h('span', { class: 'sp-mini-feld' }, mini), h('span', { class: 'sp-eintragtext', text: v.name }));
          leistenEintraege.push(eintrag);
          leiste.append(eintrag.knopf);
        });
      });
    });
    const leisteRahmen = h('div', { class: 'sp-bausteine' }, leiste);

    // Zeichenfläche: Raster, Streifen für die Strompfadnummern, Plan in vier Ebenen (Leitungen, Verbindungspunkte, Bauteile, Vorschau)
    const rasterId = 'sp-raster-' + kennung;
    const rasterMuster = s('pattern', { id: rasterId, width: RASTER, height: RASTER, patternUnits: 'userSpaceOnUse' },
      s('circle', { class: 'sp-rasterpunkt', cx: 0.5, cy: 0.5, r: 0.7 }));
    const streifen = s('rect', { class: 'sp-streifen', x: 0, y: 0, width: 100, height: STREIFEN });
    const leitungsEbene = s('g', { class: 'sp-ebene-leitungen' });
    const punktEbene = s('g', { class: 'sp-ebene-punkte' });
    const bauteilEbene = s('g', { class: 'sp-ebene-bauteile' });
    const textEbene = s('g', { class: 'sp-ebene-beschriftung' });
    const vorschauEbene = s('g', { class: 'sp-ebene-vorschau' });
    const pinMarke = s('circle', { class: 'sp-pinmarke', r: 7, display: 'none' });
    const strompfadEbene = s('g', { class: 'sp-ebene-strompfade', transform: 'translate(' + LINKS + ' 0)' });
    const planEbene = s('g', { class: 'sp-plan', transform: 'translate(' + LINKS + ' ' + STREIFEN + ')' }, leitungsEbene, punktEbene, bauteilEbene, textEbene, vorschauEbene, pinMarke);
    const welt = s('g', { class: 'sp-welt' }, streifen, strompfadEbene, planEbene);
    const svg = s('svg', { class: 'sp-svg', width: 800, height: 500 },
      s('defs', null, rasterMuster),
      s('rect', { class: 'sp-hintergrund', width: '100%', height: '100%', fill: 'url(#' + rasterId + ')' }),
      welt);
    const flaeche = h('div', { class: 'sp-flaeche' }, svg);
    const ansicht = new Ansicht(flaeche, svg, { zeichne: () => zeichne(), inhalt: () => groesse, rand: 0 });

    /** Zeigt den ganzen Plan, in Breite und Höhe, höchstens in Originalgröße: Beim Öffnen fehlt nichts am Rand. */
    function passeEin() {
      ansicht.einpassen(false);
      if (ansicht.zoom > 1) {
        ansicht.zoom = 1;
        zeichne();
        flaeche.scrollLeft = 0;
        flaeche.scrollTop = 0;
      }
    }
    const punkt = (e) => {
      const p = ansicht.punkt(e);
      return { x: p.x - LINKS, y: p.y - STREIFEN };
    };

    const stufen = () => PlanBeschriftung.stufen(erstellen ? entwurf.beschriftung : aufgabe.beschriftung, erstellen);
    const dateiWahl = mitExport ? h('input', { type: 'file', accept: '.json,application/json', hidden: true, 'aria-hidden': 'true', tabindex: '-1' }) : null;
    const entwurfWahl = erstellen ? h('input', { type: 'file', accept: '.json,application/json', hidden: true, 'aria-hidden': 'true', tabindex: '-1' }) : null;
    const haupt = h('div', { class: 'sp-haupt' }, leisteRahmen, flaeche);
    const statusZeile = h('div', { class: 'le-status', role: 'status' });
    const status = new Statuszeile(statusZeile, () => aktualisiereAnzeige());
    const zeigeMeldung = (text, fehler) => status.zeige(text, fehler);
    const wurzel = h('div', { class: 'le-wurzel sp-wurzel' + (erstellen ? ' sp-erstellen' : '') + (optionen.fuellen ? ' sp-fuellen' : '') + (lesen ? ' sp-lesen' : ''), tabindex: '0' },
      lesenBand, werkzeugleiste, erstellBand, musterBand, simBand, haupt, statusleiste(statusZeile, null), entwurfWahl, dateiWahl);
    container.textContent = '';
    container.appendChild(wurzel);

    const menues = new Menue(wurzel, kennung, aufraeumer);
    const dialoge = new Dialog(wurzel, () => menues.schliesse());
    const ablageUi = new AblageOberflaeche(wurzel, dialoge);
    const schliesseMenue = (fokus) => menues.schliesse(fokus);
    const oeffneMenue = (e, eintraege, anker) => menues.oeffne(e, eintraege, anker);

    // ---------------- Abfragen ----------------
    const bauteilMitId = (id) => modell.bauteile.find((b) => b.id === id) || null;
    const leitungMitId = (id) => modell.leitungen.find((l) => l.id === id) || null;
    const alleIds = () => modell.bauteile.map((b) => b.id).concat(modell.leitungen.map((l) => l.id));
    const gibtEs = (id) => bauteilMitId(id) !== null || leitungMitId(id) !== null;
    const bauteilName = (b) => {
      const e = Bib.eintrag(b.typ);
      const name = e ? e.name : b.typ;
      return typeof b.bmk === 'string' && b.bmk !== '' ? name + ' ' + b.bmk : name;
    };

    /** Was unter dem Zeiger liegt, in der Reihenfolge der Vorrangs: Anschluss, Körper, Schiene, Leitung. */
    function trefferBei(p) {
      const toleranz = TREFFER_PX / ansicht.zoom;
      if (p.y < 0) {
        const n = strompfadBei(p);
        return n ? { art: 'strompfad', index: n.index } : null;
      }
      const a = modell.anschlussBei(p.x, p.y, toleranz);
      if (a) return { art: 'anschluss', anschluss: a };
      const m = markeBei(p);
      if (m) return { art: 'marke', id: m.id, name: m.name };
      const id = modell.bauteilBei(p.x, p.y, toleranz * 0.5);
      const b = id ? bauteilMitId(id) : null;
      if (b && b.typ !== 'schiene') return { art: 'bauteil', id: id };
      if (b) return { art: 'schiene', id: id };
      const l = modell.leitungBei(p.x, p.y, toleranz * 0.6);
      if (l) return { art: 'leitung', id: l.leitung, treffer: l };
      return null;
    }

    /** Die Beschriftung unter dem Zeiger (die zuletzt gezeichnete gewinnt) oder null. */
    function markeBei(p) {
      for (let i = markenListe.length - 1; i >= 0; i--) {
        const m = markenListe[i];
        if (p.x >= m.x1 - 2 && p.x <= m.x2 + 2 && p.y >= m.y1 - 2 && p.y <= m.y2 + 2) return m;
      }
      return null;
    }

    /** Die von Hand gesetzte Strompfadnummer unter dem Zeiger (nur im Streifen über dem Plan) oder null. */
    function strompfadBei(p) {
      if (stufen().strompfade !== 'von_hand') return null;
      for (let i = strompfadMarken.length - 1; i >= 0; i--) {
        const m = strompfadMarken[i];
        if (p.x >= m.x1 - 2 && p.x <= m.x2 + 2 && p.y + STREIFEN >= m.y1 - 2 && p.y + STREIFEN <= m.y2 + 2) return m;
      }
      return null;
    }

    /** Das Ende einer neuen Leitung für einen Treffer (Anschluss, Schiene oder Leitung) und der Punkt, an dem es endet; sonst null. */
    function endeFuer(t, p) {
      if (!t) return null;
      if (t.art === 'anschluss') return { ende: { bauteil: t.anschluss.bauteil, key: t.anschluss.key }, punkt: t.anschluss.punkt, id: t.anschluss.bauteil };
      if (t.art === 'schiene') {
        const punktAufSchiene = Leitungen.projiziere([p.x, p.y], Bib.schienenLinie(bauteilMitId(t.id)));
        return { ende: { schiene: t.id, punkt: [p.x, p.y] }, punkt: punktAufSchiene, id: t.id };
      }
      if (t.art === 'leitung') return { ende: { leitung: t.id, punkt: [p.x, p.y] }, punkt: t.treffer.punkt, id: t.id };
      return null;
    }

    // ---------------- Zeichnen ----------------
    function leitungsPfad(punkte) {
      return pfad(punkte.map((q) => ({ x: q[0], y: q[1] })));
    }

    function zeichne() {
      // In der Simulation zeigt die Zeichnung den Zustand der Anlage; die Auswahl bleibt erhalten, wird aber nicht gezeigt.
      const a = sim ? sim.steuerung.anzeige() : null;
      if (sim) { sim.letzte = a; simMerkeKurzschluss(a); }
      const gewaehlt = new Set(sim ? [] : auswahl.ids());
      // Leitungen
      const leitungen = [];
      modell.leitungen.forEach((l) => {
        if (!Array.isArray(l.punkte) || l.punkte.length < 2) return;
        const art = a ? potentialDerLeitung(l.id, a) : null;
        const klasse = 'sp-leitung' + (gewaehlt.has(l.id) ? ' sp-gewaehlt' : '') + (art && art.klasse ? ' ' + art.klasse : '');
        leitungen.push(s('path', { class: klasse, d: leitungsPfad(l.punkte), 'data-id': l.id }, art ? s('title', { text: 'Leitung: ' + art.text }) : null));
      });
      leitungsEbene.replaceChildren(...leitungen);

      // Verbindungspunkte
      const anschluesse = [];
      const schienen = [];
      modell.bauteile.forEach((b) => {
        if (b.typ === 'schiene') schienen.push(Bib.schienenLinie(b));
        else if (Bib.eintrag(b.typ) && Bib.eintrag(b.typ).anschluesse.length) Bib.anschlussLagen(b).forEach((a) => anschluesse.push([a.x, a.y]));
      });
      const punkte = Leitungen.verzweigungspunkte(modell.leitungen.filter((l) => Array.isArray(l.punkte)), anschluesse, schienen);
      punktEbene.replaceChildren(...punkte.map((q) => s('circle', { class: 'sp-punkt', cx: q[0], cy: q[1], r: 3 })));

      // Bauteile und ihre Beschriftung
      const koerper = [];
      const texte = [];
      markenListe = [];
      let breit = 0;
      let hoch = 0;
      const ausdehnung = modell.ausdehnung();
      if (ausdehnung) {
        breit = ausdehnung.x2;
        hoch = ausdehnung.y2;
      }
      modell.bauteile.forEach((b) => {
        const g = Symbole.zeichne(b, a ? simZustand(b, a) : {});
        if (a) simMarkiere(g, b, a);
        const gewaehltB = gewaehlt.has(b.id);
        if (gewaehltB) {
          g.classList.add('sp-ausgewaehlt');
          const k = Symbole.begrenzung(b);
          koerper.push(s('rect', { class: 'sp-halo', x: k.x1 - 4, y: k.y1 - 4, width: k.x2 - k.x1 + 8, height: k.y2 - k.y1 + 8 }));
        }
        koerper.push(g);
        PlanBeschriftung.marken(b, Symbole.begrenzung(b), textBreite).forEach((m) => {
          m.id = b.id;
          markenListe.push(m);
          markenKnoten(m).forEach((n) => texte.push(n));
          breit = Math.max(breit, m.x2);
          hoch = Math.max(hoch, m.y2);
        });
      });
      if (a) countdownKnoten(a).forEach((n) => texte.push(n));
      bauteilEbene.replaceChildren(...koerper);
      textEbene.replaceChildren(...texte);
      if (sim) simStelleFokusWieder();
      zeichneStrompfade();

      groesse = { x: LINKS + breit + RAND, y: hoch + STREIFEN + RAND };
      svg.setAttribute('width', Math.ceil(groesse.x * ansicht.zoom));
      svg.setAttribute('height', Math.ceil(groesse.y * ansicht.zoom));
      welt.setAttribute('transform', 'scale(' + ansicht.zoom + ')');
      streifen.setAttribute('width', Math.max(groesse.x, flaeche.clientWidth / ansicht.zoom));
      if (streifenFeld) streifenFeld.positioniere();
      const rasterSchritt = (ansicht.zoom >= 0.6 ? RASTER : 2 * RASTER) * ansicht.zoom;
      rasterMuster.setAttribute('width', rasterSchritt);
      rasterMuster.setAttribute('height', rasterSchritt);
      zeichneVorschau();
      aktualisiereAnzeige();
    }

    /** Die Strompfadnummern im Streifen: berechnet (automatisch) oder gespeichert (von Hand), nichts anderes. */
    function zeichneStrompfade() {
      const teile = [];
      strompfadMarken = [];
      const zeige = (x, text, klasse) => {
        teile.push(s('text', { class: klasse, x: x, y: STROMPFAD_Y, 'text-anchor': 'middle', text: text }));
        return { x1: x - textBreite(text, SCHRIFT_STROMPFAD, true) / 2, x2: x + textBreite(text, SCHRIFT_STROMPFAD, true) / 2, y1: STROMPFAD_Y - SCHRIFT_STROMPFAD, y2: STROMPFAD_Y + 4 };
      };
      if (stufen().strompfade === 'automatisch') {
        zweigeDesPlans().forEach((z) => zeige((z.x1 + z.x2) / 2, z.nr, 'sp-strompfad'));
      } else {
        modell.strompfade.forEach((n, i) => {
          if (streifenFeld && streifenFeld.index === i) return;
          const m = zeige(n.x, String(n.nr), 'sp-strompfad sp-strompfad-hand');
          m.index = i;
          strompfadMarken.push(m);
        });
        if (!modell.strompfade.length && !lesen && zweigeDesPlans().length) {
          teile.push(s('text', { class: 'sp-streifenhinweis', x: 0, y: STROMPFAD_Y, text: 'Strompfadnummern: Doppelklick über dem Zweig' }));
        }
      }
      strompfadEbene.replaceChildren(...teile);
    }

    /** Die Zweige des Plans von links nach rechts (leer ohne PlanSim). */
    function zweigeDesPlans() {
      return global.PlanSim ? global.PlanSim.zweige({ bauteile: modell.bauteile, leitungen: [] }) : [];
    }

    /** Vorschau beim Ziehen einer Leitung, Auswahlrahmen und Markierung unter dem Zeiger (billig, ohne alles neu zu zeichnen). */
    function zeichneVorschau() {
      const teile = [];
      if (sim) {
        // Unter dem Zeiger: ein Rahmen um alle Teile des Betriebsmittels, das sich bedienen lässt.
        (sim.hover ? sim.hover.ids : []).forEach((id) => {
          const b = bauteilMitId(id);
          if (!b) return;
          const k = Symbole.begrenzung(b);
          teile.push(s('rect', { class: 'sp-halo sp-bedienhalo', x: k.x1 - 4, y: k.y1 - 4, width: k.x2 - k.x1 + 8, height: k.y2 - k.y1 + 8 }));
        });
      } else if (aktion && aktion.art === 'leitung' && aktion.bewegt) {
        // Mögliche Ziele: alle Anschlüsse; das Ziel unter dem Zeiger stärker, dazu die Schiene oder Leitung, auf der es liegt.
        modell.bauteile.forEach((b) => {
          const e = Bib.eintrag(b.typ);
          if (!e || !e.anschluesse.length) return;
          Bib.anschlussLagen(b).forEach((a) => teile.push(s('circle', { class: 'sp-ziel-kandidat', cx: a.x, cy: a.y, r: 4 })));
        });
        const ziel = aktion.ziel;
        if (ziel) {
          const l = ziel.art === 'leitung' ? leitungMitId(ziel.id) : null;
          const b = ziel.art === 'schiene' ? bauteilMitId(ziel.id) : null;
          if (l) teile.push(s('path', { class: 'sp-zielleitung', d: leitungsPfad(l.punkte) }));
          if (b) {
            const li = Bib.schienenLinie(b);
            const enden = [];
            enden.push([li.x1, li.y1]);
            enden.push([li.x2, li.y2]);
            teile.push(s('path', { class: 'sp-zielleitung', d: leitungsPfad(enden) }));
          }
          teile.push(s('circle', { class: 'sp-ziel', cx: ziel.punkt[0], cy: ziel.punkt[1], r: 8 }));
        }
        const weg = modell.vorschauLeitung(aktion.von, ziel ? ziel.ende : { punkt: [aktion.ende.x, aktion.ende.y] });
        if (weg) teile.push(s('path', { class: 'sp-vorschau' + (ziel ? '' : ' sp-vorschau-frei'), d: leitungsPfad(weg) }));
        teile.push(s('circle', { class: 'sp-start', cx: aktion.vonPunkt[0], cy: aktion.vonPunkt[1], r: 5 }));
      } else if (aktion && aktion.art === 'rahmen' && aktion.bewegt) {
        teile.push(s('rect', {
          class: 'sp-rahmen', x: Math.min(aktion.x0, aktion.x1), y: Math.min(aktion.y0, aktion.y1),
          width: Math.abs(aktion.x1 - aktion.x0), height: Math.abs(aktion.y1 - aktion.y0),
        }));
      }
      if (fuehrung) teile.push(s('line', { class: 'sp-fuehrung', x1: fuehrung.x, y1: fuehrung.y1, x2: fuehrung.x, y2: fuehrung.y2 }));
      if (!sim && !lesen && !aktion) schienenGriffe().forEach((g) => teile.push(s('rect', { class: 'sp-griff', x: g.x - GRIFF / ansicht.zoom, y: g.y - GRIFF / ansicht.zoom, width: 2 * GRIFF / ansicht.zoom, height: 2 * GRIFF / ansicht.zoom })));
      else if (aktion && aktion.art === 'schienenende') {
        const b = bauteilMitId(aktion.id);
        if (b) { const li = Bib.schienenLinie(b); teile.push(s('rect', { class: 'sp-griff sp-griff-aktiv', x: (aktion.ende === 'anfang' ? li.x1 : li.x2) - GRIFF / ansicht.zoom, y: li.y1 - GRIFF / ansicht.zoom, width: 2 * GRIFF / ansicht.zoom, height: 2 * GRIFF / ansicht.zoom })); }
      }
      vorschauEbene.replaceChildren(...teile);
    }

    // ---------------- Schienen verlängern ----------------
    /** Die Griffe an den beiden Enden der gewählten Schiene (nur eine gewählte, waagerechte): [{ id, ende, x, y }]. */
    function schienenGriffe() {
      const ids = auswahl.ids();
      if (ids.length !== 1) return [];
      const b = bauteilMitId(ids[0]);
      if (!b || b.typ !== 'schiene') return [];
      const li = Bib.schienenLinie(b);
      if (li.y1 !== li.y2) return [];
      return [{ id: b.id, ende: 'anfang', x: li.x1, y: li.y1 }, { id: b.id, ende: 'ende', x: li.x2, y: li.y2 }];
    }

    /** Der Griff unter dem Punkt p oder null. */
    function griffBei(p) {
      const nah = (GRIFF + 3) / ansicht.zoom;
      return schienenGriffe().find((g) => Math.abs(p.x - g.x) <= nah && Math.abs(p.y - g.y) <= nah) || null;
    }

    // ---------------- Einrasten an der Achse ----------------
    /** Die Achse eines senkrechten Bauteils: Rechtsabstand seines ersten Anschlusses von seiner Lage; null, wenn es waagerecht liegt oder keinen hat. */
    function achsenVersatz(typ, dreh) {
      if (dreh === 90 || dreh === 270) return null;
      const lagen = Bib.anschlussLagen({ typ: typ, x: 0, y: 0, dreh: dreh, laenge: 200, leiter: '', text: '', bmk: '' });
      return lagen.length ? lagen[0].x : null;
    }

    /**
     * Rastet ein Bauteil vom Typ `typ` an der Lage (x, y) an der Achse des Bauteils ein, das senkrecht direkt über oder unter
     * ihm steht, wenn seine Achse höchstens ein Raster daneben liegt; die Hilfslinie zeigt, woran. Gibt { x, fuehrung } zurück.
     */
    function achseFangen(typ, dreh, x, y, ausser) {
      const versatz = achsenVersatz(typ, dreh);
      if (versatz === null) return { x: x, fuehrung: null };
      const k = Symbole.begrenzung({ typ: typ, x: x, y: y, dreh: dreh, laenge: 200, leiter: '', text: '', bmk: '' });
      let bester = null;
      modell.bauteile.forEach((c) => {
        if (c.typ === 'schiene' || ausser.indexOf(c.id) >= 0) return;
        const v = achsenVersatz(c.typ, c.dreh || 0);
        if (v === null) return;
        const kc = Symbole.begrenzung(c);
        const luecke = kc.y1 >= k.y2 ? kc.y1 - k.y2 : kc.y2 <= k.y1 ? k.y1 - kc.y2 : -1;
        if (luecke < 0 || luecke > ACHSE_ABSTAND) return;
        const abweichung = Math.abs(c.x + v - (x + versatz));
        if (abweichung > RASTER) return;
        if (!bester || luecke < bester.luecke) bester = { luecke: luecke, achse: c.x + v, y1: Math.min(k.y1, kc.y1), y2: Math.max(k.y2, kc.y2) };
      });
      if (!bester) return { x: x, fuehrung: null };
      return { x: bester.achse - versatz, fuehrung: { x: bester.achse, y1: bester.y1, y2: bester.y2 } };
    }

    /** Zeigt beim Setzen die Hilfslinie, an der das Bauteil unter dem Zeiger einrasten würde (oder entfernt sie). */
    function zeigePlatzFuehrung(eintrag, p) {
      const lage = platzLage(eintrag, p);
      fuehrung = lage ? lage.fuehrung : null;
      zeichneVorschau();
    }

    // ---------------- Anzeige ----------------
    const istMuster = () => seite.id === 'muster';
    const musterVeraendert = () => istMuster() && satz.veraendert(seite);

    /** Der Hinweis zum Teil unter dem Zeiger. */
    function hoverText() {
      const t = hover;
      if (!t) return '';
      if (t.art === 'anschluss') {
        const b = bauteilMitId(t.anschluss.bauteil);
        const bez = b && b.anschluesse ? b.anschluesse[t.anschluss.key] : '';
        return bauteilName(b) + ', Anschluss ' + (bez ? bez : t.anschluss.key) + ': Ziehen zeichnet eine Leitung von hier.';
      }
      if (t.art === 'bauteil') return bauteilName(bauteilMitId(t.id)) + ': Ziehen verschiebt, Doppelklick öffnet die Eigenschaften, R dreht, Entf löscht.';
      if (t.art === 'marke') return 'Beschriftung: Ziehen verschiebt sie, Doppelklick öffnet die Eigenschaften des Bauteils.';
      if (t.art === 'strompfad') return 'Strompfadnummer: Ziehen verschiebt sie seitwärts, Doppelklick ändert sie (leer löscht sie).';
      if (t.art === 'schiene') {
        const b = bauteilMitId(t.id);
        return 'Schiene ' + (b.leiter || '') + ': anklicken wählt sie; Ziehen zeichnet eine Leitung von der Schiene, eine gewählte Schiene verschiebt sich.';
      }
      return 'Leitung: anklicken wählt sie; Ziehen zeichnet eine Abzweigung, an einer gewählten Leitung verschiebt es den Abschnitt seitwärts.';
    }

    function statusText() {
      if (status.meldung) return status.meldung;
      if (sim) {
        return sim.hinweis || 'Taster mit gedrückter Maustaste betätigen (beim Loslassen springen sie zurück), Schalter und Schutzorgane anklicken. '
          + 'Mit Tab und den Pfeiltasten ein Bauteil wählen, Leertaste oder Enter betätigt es.';
      }
      if (lesen) return 'Nur Ansicht: Der Plan lässt sich nicht mehr ändern. Ziehen mit der Maus verschiebt die Ansicht, Strg+Mausrad zoomt, „Simulation starten“ probiert den Plan aus.';
      if (platzEintrag) return platzEintrag.titel + ' platzieren: auf die Zeichenfläche klicken (Esc bricht ab).';
      if (aktion && aktion.art === 'leitung' && aktion.bewegt) return 'Leitung ziehen: auf einem Anschluss, einer Schiene oder einer Leitung loslassen (Esc bricht ab).';
      const hinweis = hoverText();
      if (hinweis) return hinweis;
      return 'Bauteile aus der Leiste auf die Fläche ziehen. Leitung: von einem Anschluss, einer Schiene oder Leitung zu einem Anschluss, einer Schiene oder Leitung ziehen. '
        + 'Rahmen aufziehen oder Umschalt+Klick wählt mehrere Teile, Doppelklick auf ein Bauteil beschriftet es, R dreht, Entf löscht, Strg+Mausrad zoomt.';
    }

    function auswahlLoeschbar() {
      return auswahl.ids().some(gibtEs);
    }
    /** Die Kennung des einen gewählten Bauteils, dessen Eigenschaften sich öffnen lassen, sonst null. */
    function auswahlEigenschaften() {
      const ids = auswahl.ids().filter(bauteilMitId);
      if (ids.length !== 1 || auswahl.ids().length !== 1) return null;
      const e = Bib.eintrag(bauteilMitId(ids[0]).typ);
      return e && e.typ !== 'schiene' ? ids[0] : null;
    }
    function auswahlDrehbar() {
      return auswahl.ids().some((id) => {
        const b = bauteilMitId(id);
        const e = b ? Bib.eintrag(b.typ) : null;
        return !!e && e.rolle !== 'quelle' && e.anschluesse.length > 0;
      });
    }

    /** Knöpfe und Statuszeile dem Zustand anpassen. */
    function aktualisiereAnzeige() {
      const simuliert = sim !== null;
      knoepfe.rueckgaengig.disabled = !modell.kannRueckgaengig() || lesen || simuliert;
      knoepfe.wiederholen.disabled = !modell.kannWiederholen() || lesen || simuliert;
      knoepfe.loeschen.disabled = !auswahlLoeschbar() || lesen || simuliert;
      knoepfe.drehen.disabled = !auswahlDrehbar() || lesen || simuliert;
      knoepfe.eigenschaften.disabled = auswahlEigenschaften() === null || lesen || simuliert;
      if (mitSim) {
        knoepfe.simulation.textContent = simuliert ? 'Simulation beenden' : 'Simulation starten';
        knoepfe.simulation.classList.toggle('sp-knopf-sim-an', simuliert);
        simBand.hidden = !simuliert;
        if (simuliert) aktualisiereSimBand();
      }
      wurzel.classList.toggle('sp-simulation', simuliert);
      leistenEintraege.forEach((x) => { x.knopf.disabled = simuliert; });
      knoepfe.kleiner.disabled = ansicht.zoom <= Ansicht.ZOOM_MIN + 1e-6;
      knoepfe.groesser.disabled = ansicht.zoom >= Ansicht.ZOOM_MAX - 1e-6;
      knoepfe.stufe.textContent = Math.round(ansicht.zoom * 100) + ' %';
      dateiKnopf.hidden = !dateiEintraege().length;
      wurzel.classList.toggle('sp-lesen', lesen);
      wurzel.classList.toggle('sp-platzieren', !!platzEintrag);
      wurzel.classList.toggle('sp-seite-muster', istMuster());
      wurzel.classList.toggle('sp-seite-vorgabe', erstellen && seite.id === 'eigen');
      wurzel.classList.toggle('sp-seite-probe', erstellen && seite.id === 'probe');
      lesenBand.hidden = !lesen;
      leistenEintraege.forEach((x) => x.knopf.classList.toggle('sp-aktiv', platzEintrag === x));
      status.klassen(false);
      if (knoepfe.muster) {
        knoepfe.muster.classList.toggle('sp-aktiv', istMuster());
        knoepfe.muster.setAttribute('aria-pressed', istMuster() ? 'true' : 'false');
        const verandert = musterVeraendert();
        musterBand.hidden = !istMuster();
        musterText.textContent = verandert ? 'Musterlösung – verändert' : 'Musterlösung – Original';
        musterBand.classList.toggle('sp-veraendert', verandert);
        knoepfe.musterZurueck.hidden = !verandert || lesen || simuliert;
      }
      if (erstellen) {
        const id = seite.id;
        const wahl = { eigen: knoepfe.seiteVorgabe, muster: knoepfe.seiteMuster, probe: knoepfe.seiteProbe };
        Object.keys(wahl).forEach((name) => {
          wahl[name].classList.toggle('sp-aktiv', id === name);
          wahl[name].setAttribute('aria-pressed', id === name ? 'true' : 'false');
        });
        erstellBand.classList.toggle('sp-erstellband-muster', id === 'muster');
        erstellBand.classList.toggle('sp-erstellband-probe', id === 'probe');
        erstellBandName.textContent = { eigen: 'Du bearbeitest: Vorgabe', muster: 'Du bearbeitest: Musterlösung', probe: 'Ausprobieren – gehört nicht zur Aufgabe' }[id];
        erstellBandText.textContent = {
          eigen: 'Damit beginnen die Lernenden (leer oder vorbereitet).',
          muster: 'So soll der Plan am Ende aussehen.',
          probe: 'Zeichne einen Plan wie die Lernenden. „Fertig“ gibt ihn nicht weiter; nach dem Schließen ist er weg.',
        }[id];
        knoepfe.vorgabeInMuster.hidden = id === 'probe';
        knoepfe.musterAlsVorgabe.hidden = id === 'probe';
        knoepfe.probeVonVorgabe.hidden = id !== 'probe';
        knoepfe.probeVonMuster.hidden = id !== 'probe';
        [knoepfe.vorgabeInMuster, knoepfe.musterAlsVorgabe, knoepfe.probeVonVorgabe, knoepfe.probeVonMuster].forEach((k) => { k.disabled = simuliert; });
      }
      statusZeile.textContent = statusText();
    }

    // ---------------- Änderungen melden ----------------
    function pruefeAuswahl() {
      if (auswahl.wert && auswahl.wert.art === 'knoten') auswahl.behalteKnoten(gibtEs);
    }

    /** Nach jeder Änderung des Plans: Auswahl bereinigen, neu zeichnen, beiAenderung aufrufen. */
    function geaendert() {
      // Eine Simulation gilt nur für den Plan, mit dem sie begann: Ändert er sich, endet sie.
      const warSim = sim !== null;
      if (warSim) stoppeSimulation();
      status.meldung = '';
      hover = null;
      pruefeAuswahl();
      if (panel && !bauteilMitId(panel.id)) schliessePanel(false);
      zeichne();
      if (warSim) zeigeMeldung('Der Plan hat sich geändert, die Simulation ist beendet.', false);
      if (typeof optionen.beiAenderung === 'function') {
        try { optionen.beiAenderung(editor, seite.id); } catch (fehler) { console.error('PlanEditor: beiAenderung', fehler); }
      }
    }

    /** Zeigt den Satz zu einer abgelehnten Bearbeitung in der Statuszeile (nie als Fenster); gibt zurück, ob sie ging. */
    function ergebnisAnzeigen(r) {
      if (r.fehler) zeigeMeldung(r.fehler, true);
      return !!r.ok;
    }

    // ---------------- Bearbeiten ----------------
    function waehle(ids) {
      auswahl.waehleKnoten(ids);
    }

    function loescheAuswahl() {
      if (lesen || !auswahl.ids().length) return;
      const r = modell.loesche(auswahl.ids());
      if (!ergebnisAnzeigen(r)) return;
      auswahl.leere();
      geaendert();
    }

    function dreheAuswahl() {
      if (lesen) return;
      const r = modell.drehe(auswahl.ids(), 90);
      if (ergebnisAnzeigen(r)) geaendert();
    }

    function zurueck() { if (!lesen && modell.rueckgaengig()) { aktion = null; schliesseStreifenFeld(false); geaendert(); } }
    function wieder() { if (!lesen && modell.wiederholen()) { aktion = null; schliesseStreifenFeld(false); geaendert(); } }

    /** Verschiebt die Auswahl um (dx, dy) Raster; ein Schritt je Tastendruck. */
    function schiebeAuswahl(dx, dy) {
      if (lesen) return;
      const ids = auswahl.ids().filter((id) => bauteilMitId(id));
      if (!ids.length) return;
      const grenze = untereGrenze(ids);
      const r = modell.buche(() => {
        const ergebnis = modell.verschiebe(ids, Math.max(dx, -grenze.x), Math.max(dy, -grenze.y));
        if (ergebnis.ok) modell.legeAb(ids);
        return ergebnis;
      });
      if (ergebnisAnzeigen(r)) geaendert();
    }

    /** Wie weit die Bauteile `ids` nach links und nach oben noch rücken dürfen, bis sie den Rand der Fläche berühren. */
    function untereGrenze(ids) {
      let x = Infinity;
      let y = Infinity;
      ids.forEach((id) => {
        const b = bauteilMitId(id);
        if (!b) return;
        const k = Symbole.begrenzung(b);
        x = Math.min(x, k.x1);
        y = Math.min(y, k.y1);
      });
      return { x: Math.max(0, x), y: Math.max(0, y) };
    }

    /** Wo ein Bauteil des Eintrags landet, wenn es bei p gesetzt wird: Die Achse (der erste Anschluss) liegt unter dem Zeiger, mittig in der Höhe. */
    function platzLage(eintrag, p) {
      const b = { typ: eintrag.typ, x: 0, y: 0, dreh: 0, laenge: 200, leiter: eintrag.felder.leiter || '', text: '', bmk: '' };
      const k = Symbole.begrenzung(b);
      const versatz = achsenVersatz(eintrag.typ, 0);
      const rund = (v) => Math.round(v / RASTER) * RASTER;
      const x0 = Math.max(rund(versatz !== null ? p.x - versatz : p.x - (k.x1 + k.x2) / 2), -k.x1);
      const y = Math.max(rund(p.y - (k.y1 + k.y2) / 2), -k.y1);
      const f = achseFangen(eintrag.typ, 0, x0, y, []);
      return { x: Math.max(f.x, -k.x1), y: y, fuehrung: f.fuehrung };
    }

    function platziere(eintrag, p) {
      platzEintrag = null;
      fuehrung = null;
      const lage = platzLage(eintrag, p);
      const r = modell.legeAn(eintrag.typ, lage.x, lage.y, Object.assign({}, eintrag.felder, startwerte(eintrag.typ)));
      if (!ergebnisAnzeigen(r)) { aktualisiereAnzeige(); return; }
      waehle([r.id]);
      geaendert();
      fragePassendes(r.id);
    }

    /**
     * Was ein neues Bauteil an Beschriftung mitbekommt: Wo die Stufe „automatisch“ gilt (und im Erstellmodus immer)
     * Kennzeichen und Bezeichnungen nach den Regeln, sonst nichts. Ein Kontakt bekommt das Kennzeichen des zuletzt
     * gesetzten Betriebsmittels; welches er meint, fragt `fragePassendes` bei der Stufe „automatisch“.
     */
    function startwerte(typ) {
      return PlanBeschriftung.startwerte(modell.bauteile, typ, stufen(), erstellen);
    }

    /** Stufe „automatisch“: Ein Kontakt fragt „gehört zu“; ohne Betriebsmittel im Plan sagt die Statuszeile, was fehlt. */
    function fragePassendes(id) {
      const b = bauteilMitId(id);
      const e = b ? Bib.eintrag(b.typ) : null;
      if (!e || e.rolle !== 'kontakt' || e.antrieb !== null || stufen().kennzeichen !== 'automatisch') return;
      if (PlanBeschriftung.gehoertZuKandidaten(modell.bauteile).length > 0) oeffneEigenschaften(id);
      else zeigeMeldung('Der Kontakt gehört zu einem Betriebsmittel, das es im Plan noch nicht gibt. Setze zuerst die Spule oder den Taster, dann wählst du es unter „Gehört zu“.', false);
    }

    // ---------------- Zeigerereignisse der Fläche ----------------
    function setzeHover(e) {
      if (sim) { simHover(e); return; }
      let neu = null;
      let art = '';
      if (e && !lesen && !platzEintrag && e.pointerType !== 'touch') neu = trefferBei(punkt(e));
      if (e && !lesen && !platzEintrag && griffBei(punkt(e))) { neu = null; art = 'ew-resize'; }
      else if (neu) art = neu.art === 'bauteil' || neu.art === 'marke' ? 'move' : neu.art === 'strompfad' ? 'ew-resize' : 'crosshair';
      svg.style.cursor = art;
      const aenderung = JSON.stringify(neu) !== JSON.stringify(hover);
      hover = neu;
      if (neu && neu.art === 'anschluss') {
        pinMarke.setAttribute('cx', neu.anschluss.punkt[0]);
        pinMarke.setAttribute('cy', neu.anschluss.punkt[1]);
        pinMarke.setAttribute('r', 7 / ansicht.zoom + 1);
        pinMarke.removeAttribute('display');
      } else {
        pinMarke.setAttribute('display', 'none');
      }
      if (aenderung) statusZeile.textContent = statusText();
    }

    function beginneSchieben(e) {
      if (aktion) return;
      fange(svg, e);
      aktion = { art: 'schieben', zeiger: e.pointerId, cx: e.clientX, cy: e.clientY, sl: flaeche.scrollLeft, st: flaeche.scrollTop };
      svg.style.cursor = 'grabbing';
    }

    function beiZeigerRunter(e) {
      if (e.pointerType === 'mouse' && e.button !== 0) return;
      wurzel.focus({ preventScroll: true });
      if (sim) { simZeigerRunter(e); return; }
      if (lesen) { beginneSchieben(e); return; }
      if (aktion) return;
      if (status.meldung) { status.meldung = ''; aktualisiereAnzeige(); }
      const p = punkt(e);
      if (platzEintrag) { platziere(platzEintrag, p); return; }
      if (istDoppelklick(e)) {
        // Das Feld, das sich öffnet, nimmt den Fokus; ohne das Abbrechen holte ihn das Drücken zurück.
        e.preventDefault();
        beiDoppelklick(p);
        return;
      }
      const griff = griffBei(p);
      if (griff) {
        fange(svg, e);
        aktion = { art: 'schienenende', zeiger: e.pointerId, id: griff.id, ende: griff.ende, vorher: modell.merke(), cx: e.clientX, cy: e.clientY, bewegt: false };
        return;
      }
      const t = trefferBei(p);
      if (t && t.art === 'strompfad') {
        fange(svg, e);
        const n = modell.strompfade[t.index];
        aktion = { art: 'strompfad', zeiger: e.pointerId, index: t.index, px: p.x, start: n.x, vorher: modell.merke(), cx: e.clientX, cy: e.clientY, bewegt: false };
      } else if (t && t.art === 'marke') {
        beginneMarke(e, p, t);
      } else if (!t) {
        fange(svg, e);
        aktion = { art: 'rahmen', zeiger: e.pointerId, x0: p.x, y0: p.y, x1: p.x, y1: p.y, cx: e.clientX, cy: e.clientY, bewegt: false, basis: auswahl.rahmenBasis(e.shiftKey), shift: e.shiftKey };
      } else if (t.art === 'anschluss') {
        beginneLeitung(e, p, { bauteil: t.anschluss.bauteil, key: t.anschluss.key }, t.anschluss.punkt, t.anschluss.bauteil);
      } else if (t.art === 'bauteil') {
        beginneZiehen(e, p, t.id);
      } else if (t.art === 'schiene') {
        // Eine gewählte Schiene verschiebt sich wie ein Bauteil; sonst beginnt hier eine Leitung.
        if (auswahl.enthaelt(t.id) && !e.shiftKey) beginneZiehen(e, p, t.id);
        else beginneLeitung(e, p, { schiene: t.id, punkt: [p.x, p.y] }, Leitungen.projiziere([p.x, p.y], Bib.schienenLinie(bauteilMitId(t.id))), t.id);
      } else {
        const l = leitungMitId(t.id);
        const index = t.treffer.abschnitt;
        const innen = index >= 1 && index <= l.punkte.length - 3;
        if (auswahl.enthaelt(t.id) && innen && !e.shiftKey) {
          fange(svg, e);
          aktion = { art: 'abschnitt', zeiger: e.pointerId, id: t.id, index: index, vorher: modell.merke(), cx: e.clientX, cy: e.clientY, bewegt: false };
        } else {
          beginneLeitung(e, p, { leitung: t.id, punkt: [p.x, p.y] }, t.treffer.punkt, t.id);
        }
      }
    }

    function beginneZiehen(e, p, id) {
      const neu = auswahl.klick(id, e.shiftKey);
      if (neu.includes(id)) {
        fange(svg, e);
        const ids = neu.filter((x) => bauteilMitId(x));
        aktion = {
          art: 'ziehen', zeiger: e.pointerId, ids: ids, px: p.x, py: p.y, cx: e.clientX, cy: e.clientY,
          vorher: modell.merke(), grenze: untereGrenze(ids), bewegt: false, klickAuf: e.shiftKey ? null : id,
          start: ids.length === 1 && bauteilMitId(ids[0]) ? { typ: bauteilMitId(ids[0]).typ, dreh: bauteilMitId(ids[0]).dreh || 0, x: bauteilMitId(ids[0]).x, y: bauteilMitId(ids[0]).y } : null,
        };
      }
      zeichne();
    }

    function beginneMarke(e, p, t) {
      const m = markenListe.find((x) => x.id === t.id && x.name === t.name);
      const b = bauteilMitId(t.id);
      const lage = b && b.lage && Array.isArray(b.lage[t.name]) ? b.lage[t.name] : [0, 0];
      fange(svg, e);
      aktion = {
        art: 'marke', zeiger: e.pointerId, id: t.id, name: t.name, px: p.x, py: p.y, start: [lage[0], lage[1] ],
        // Die Beschriftung bleibt auf der Fläche: links bis zum Rand von LINKS, oben bis zur Oberkante des Plans.
        kleinster: [2 - LINKS - (m.x1 - lage[0]), -(m.y1 - lage[1])],
        vorher: modell.merke(), cx: e.clientX, cy: e.clientY, bewegt: false,
      };
    }

    function beginneLeitung(e, p, von, vonPunkt, klickId) {
      fange(svg, e);
      aktion = {
        art: 'leitung', zeiger: e.pointerId, von: von, vonPunkt: vonPunkt, ausser: von.leitung || von.schiene || null,
        klickId: klickId, shift: e.shiftKey, cx: e.clientX, cy: e.clientY, bewegt: false, ziel: null, ende: { x: p.x, y: p.y },
      };
    }

    function beiZeigerBewegt(e) {
      if (sim && sim.halten.has('z' + e.pointerId)) simPruefeHalten(e);
      if (!aktion) {
        setzeHover(e);
        if (platzEintrag && e.pointerType !== 'touch') zeigePlatzFuehrung(platzEintrag, punkt(e));
        else if (fuehrung && !leistenZug) { fuehrung = null; zeichneVorschau(); }
        return;
      }
      if (aktion.zeiger !== e.pointerId) return;
      if (aktion.art === 'schieben') {
        flaeche.scrollLeft = aktion.sl - (e.clientX - aktion.cx);
        flaeche.scrollTop = aktion.st - (e.clientY - aktion.cy);
        return;
      }
      const p = punkt(e);
      const weit = Math.hypot(e.clientX - aktion.cx, e.clientY - aktion.cy) > ZIEH_PX;
      if (aktion.art === 'ziehen') {
        if (!aktion.bewegt && !weit) return;
        aktion.bewegt = true;
        let dx = Math.max(p.x - aktion.px, -aktion.grenze.x);
        const dy = Math.max(p.y - aktion.py, -aktion.grenze.y);
        fuehrung = null;
        if (aktion.start && !e.altKey) {
          const f = achseFangen(aktion.start.typ, aktion.start.dreh, aktion.start.x + dx, aktion.start.y + dy, aktion.ids);
          dx = Math.max(f.x - aktion.start.x, -aktion.grenze.x);
          fuehrung = f.fuehrung;
        }
        const r = modell.verschiebe(aktion.ids, dx, dy, aktion.vorher);
        zeichne();
        meldeUngueltig(r.ungueltig || '');
      } else if (aktion.art === 'marke') {
        if (!aktion.bewegt && !weit) return;
        aktion.bewegt = true;
        const dx = Math.max(aktion.start[0] + p.x - aktion.px, aktion.kleinster[0]);
        const dy = Math.max(aktion.start[1] + p.y - aktion.py, aktion.kleinster[1]);
        modell.verschiebeMarke(aktion.id, aktion.name, [dx, dy], aktion.vorher);
        zeichne();
      } else if (aktion.art === 'strompfad') {
        if (!aktion.bewegt && !weit) return;
        aktion.bewegt = true;
        modell.verschiebeStrompfad(aktion.index, Math.max(aktion.start + p.x - aktion.px, 0), aktion.vorher);
        zeichne();
      } else if (aktion.art === 'abschnitt') {
        if (!aktion.bewegt && !weit) return;
        aktion.bewegt = true;
        const r = modell.verschiebeAbschnitt(aktion.id, aktion.index, [Math.max(p.x, 0), Math.max(p.y, 0)], aktion.vorher);
        zeichne();
        meldeUngueltig(r.ungueltig || '');
      } else if (aktion.art === 'schienenende') {
        if (!aktion.bewegt && !weit) return;
        aktion.bewegt = true;
        modell.verlaengereSchiene(aktion.id, aktion.ende, Math.max(p.x, 0), aktion.vorher);
        zeichne();
      } else if (aktion.art === 'rahmen') {
        aktion.x1 = p.x;
        aktion.y1 = p.y;
        if (!aktion.bewegt && weit) aktion.bewegt = true;
        if (aktion.bewegt) {
          const r = modell.imRahmen(aktion.x0, aktion.y0, aktion.x1, aktion.y1);
          auswahl.rahmenAuswahl(aktion.basis, r.bauteile.concat(r.leitungen));
          zeichne();
        }
      } else {
        aktion.ende = { x: p.x, y: p.y };
        if (!aktion.bewegt && !weit) return;
        aktion.bewegt = true;
        const t = trefferBei(p);
        const ziel = endeFuer(t, p);
        aktion.ziel = ziel && ziel.id !== aktion.ausser ? ziel : null;
        if (aktion.ziel) aktion.ziel.art = t.art;
        if (aktion.ziel) aktion.ziel.id = ziel.id;
        zeichneVorschau();
        statusZeile.textContent = statusText();
      }
    }

    /**
     * Eine Lage, die nicht gelten darf (Bauteil auf einem anderen, Leitung über einen fremden Anschluss), gilt nur, solange
     * gezogen wird: Die Fläche färbt die Auswahl rot und die Statuszeile nennt den Grund; beim Loslassen geht es zurück.
     */
    function meldeUngueltig(grund) {
      aktion.ungueltig = grund;
      flaeche.classList.toggle('sp-ungueltig', grund !== '');
      statusZeile.textContent = grund !== '' ? grund : statusText();
    }

    /** Bricht ein Ziehen ab und stellt den Plan von vorher wieder her (Esc). */
    function brichAktionAb() {
      const a = aktion;
      aktion = null;
      fuehrung = null;
      flaeche.classList.remove('sp-ungueltig');
      if (a.art === 'schieben') svg.style.cursor = '';
      if (a.bewegt && a.vorher !== undefined) { modell.stelleWieder(a.vorher); geaendert(); } else zeichne();
      aktualisiereAnzeige();
    }

    /** Ende einer Mausaktion; bei `abbruch` wird nichts Neues angelegt. */
    function beendeAktion(e, abbruch) {
      if (!aktion || aktion.zeiger !== e.pointerId) return;
      const a = aktion;
      aktion = null;
      fuehrung = null;
      flaeche.classList.remove('sp-ungueltig');
      if (a.ungueltig && !abbruch) {
        modell.stelleWieder(a.vorher);
        geaendert();
        zeigeMeldung(a.ungueltig, true);
        return;
      }
      if (a.art === 'schieben') { svg.style.cursor = ''; return; }
      if (a.art === 'ziehen') {
        if (a.bewegt && !abbruch) {
          modell.legeAb(a.ids);
          modell.verbuche(a.vorher);
          geaendert();
        } else if (a.bewegt) {
          modell.stelleWieder(a.vorher);
          geaendert();
        } else {
          if (a.klickAuf && !abbruch && auswahl.ids().length > 1) waehle([a.klickAuf]);
          zeichne();
        }
      } else if (a.art === 'marke' || a.art === 'strompfad') {
        // Endet das Ziehen dort, wo es begann, entsteht kein Schritt (Verlauf.verbuche vergleicht die Zustände).
        if (a.bewegt && !abbruch && modell.verbuche(a.vorher)) geaendert();
        else { if (a.bewegt && abbruch) modell.stelleWieder(a.vorher); zeichne(); }
      } else if (a.art === 'abschnitt' || a.art === 'schienenende') {
        if (a.bewegt && !abbruch) { modell.verbuche(a.vorher); geaendert(); } else { if (a.bewegt) modell.stelleWieder(a.vorher); zeichne(); }
      } else if (a.art === 'rahmen') {
        if (!a.bewegt && !abbruch && !a.shift) auswahl.leere();
        zeichne();
      } else if (!a.bewegt) {
        // Ein Klick auf einen Anschluss, eine Schiene oder eine Leitung wählt sie.
        if (!abbruch && a.klickId) auswahl.klick(a.klickId, a.shift);
        zeichne();
      } else if (abbruch) {
        zeichne();
      } else if (!a.ziel) {
        zeigeMeldung('Eine Leitung endet an einem Anschluss, einer Schiene oder einer Leitung.', false);
        zeichne();
      } else {
        const r = modell.zieheLeitung(a.von, a.ziel.ende);
        if (r.ok) {
          waehle([r.id]);
          geaendert();
        } else {
          zeigeMeldung(r.fehler || 'Zwischen diesen beiden Punkten gibt es nichts zu verlegen.', !!r.fehler);
          zeichne();
        }
      }
    }

    svg.addEventListener('pointerdown', beiZeigerRunter);
    svg.addEventListener('pointermove', beiZeigerBewegt);
    svg.addEventListener('pointerleave', () => { if (!aktion) setzeHover(null); });
    svg.addEventListener('pointerup', (e) => { simLasse('z' + e.pointerId); beendeAktion(e, false); });
    svg.addEventListener('pointercancel', (e) => { simLasse('z' + e.pointerId); beendeAktion(e, true); });
    svg.addEventListener('lostpointercapture', (e) => { simLasse('z' + e.pointerId); beendeAktion(e, true); });

    // ---------------- Leiste (Ziehen oder Klick) ----------------
    function geistFuer(eintrag) {
      const mass = Symbole.paletteMass(eintrag.typ);
      const geist = h('div', { class: 'sp-geist' }, s('svg', { viewBox: '0 0 ' + mass.breite + ' ' + mass.hoehe, width: mass.breite, height: mass.hoehe }, Symbole.palette(eintrag.typ)));
      wurzel.appendChild(geist);
      return geist;
    }

    function imFlaechenbereich(e) {
      const r = flaeche.getBoundingClientRect();
      return e.clientX >= r.left && e.clientX < r.left + flaeche.clientWidth && e.clientY >= r.top && e.clientY < r.top + flaeche.clientHeight;
    }

    function waehlePlatzEintrag(eintrag) {
      platzEintrag = platzEintrag === eintrag ? null : eintrag;
      aktualisiereAnzeige();
    }

    const eintragVon = (ziel) => {
      const knopf = ziel.closest ? ziel.closest('.sp-eintrag') : null;
      return knopf ? leistenEintraege.find((x) => x.knopf === knopf) || null : null;
    };

    leiste.addEventListener('pointerdown', (e) => {
      const eintrag = eintragVon(e.target);
      if (!eintrag || lesen || sim || (e.pointerType === 'mouse' && e.button !== 0)) return;
      e.preventDefault();
      wurzel.focus({ preventScroll: true });
      schliesseMenue();
      status.meldung = '';
      fange(eintrag.knopf, e);
      leistenZug = { eintrag: eintrag, zeiger: e.pointerId, x0: e.clientX, y0: e.clientY, geist: null };
    });
    leiste.addEventListener('pointermove', (e) => {
      if (!leistenZug || leistenZug.zeiger !== e.pointerId) return;
      const z = leistenZug;
      if (!z.geist && Math.hypot(e.clientX - z.x0, e.clientY - z.y0) > 5) z.geist = geistFuer(z.eintrag);
      if (z.geist) {
        const mass = Symbole.paletteMass(z.eintrag.typ);
        z.geist.style.left = (e.clientX - mass.breite / 2) + 'px';
        z.geist.style.top = (e.clientY - mass.hoehe / 2) + 'px';
        if (imFlaechenbereich(e)) zeigePlatzFuehrung(z.eintrag, punkt(e));
        else if (fuehrung) { fuehrung = null; zeichneVorschau(); }
      }
    });
    const leistenEnde = (e, abbruch) => {
      if (!leistenZug || leistenZug.zeiger !== e.pointerId) return;
      const z = leistenZug;
      leistenZug = null;
      fuehrung = null;
      if (z.geist) {
        z.geist.remove();
        if (!abbruch && imFlaechenbereich(e)) { platziere(z.eintrag, punkt(e)); return; }
        zeichneVorschau();
        aktualisiereAnzeige();
      } else if (!abbruch) {
        waehlePlatzEintrag(z.eintrag);
      }
    };
    leiste.addEventListener('pointerup', (e) => leistenEnde(e, false));
    leiste.addEventListener('pointercancel', (e) => leistenEnde(e, true));
    leiste.addEventListener('keydown', (e) => {
      const eintrag = eintragVon(e.target);
      if (eintrag && !lesen && !sim && (e.key === 'Enter' || e.key === ' ')) {
        e.preventDefault();
        status.meldung = '';
        waehlePlatzEintrag(eintrag);
      }
    });

    // ---------------- Kontextmenü ----------------
    /** Rechtsklick auf der Fläche: Menü mit den Befehlen für das Teil unter dem Zeiger (nur eine Abkürzung zu den Knöpfen). */
    function kontextmenue(e) {
      e.preventDefault();
      schliesseMenue();
      if (lesen || sim || aktion || dialoge.offen) return;
      status.meldung = '';
      const t = trefferBei(punkt(e));
      const id = t ? (t.art === 'anschluss' ? t.anschluss.bauteil : t.id) : null;
      if (!id) { zeichne(); return; }
      if (!auswahl.enthaelt(id)) waehle([id]);
      zeichne();
      const eintraege = [];
      const eigenschaftenId = auswahlEigenschaften();
      if (eigenschaftenId !== null) eintraege.push({ text: 'Eigenschaften …', kuerzel: 'Enter', titel: 'Kennzeichen, Text und Anschlüsse eintragen', tu: () => oeffneEigenschaften(eigenschaftenId) });
      if (auswahlDrehbar()) eintraege.push({ text: 'Drehen', kuerzel: 'R', tu: dreheAuswahl });
      eintraege.push({ text: 'Löschen', kuerzel: 'Entf', tu: loescheAuswahl });
      oeffneMenue(e, eintraege);
    }
    svg.addEventListener('contextmenu', kontextmenue);

    // ---------------- Doppelklick: Eigenschaften und Strompfadnummern ----------------
    // Ein Doppelklick wird beim zweiten Drücken erkannt, nicht am Ereignis dblclick: Das erste Drücken zeichnet die Fläche
    // neu, das Element darunter verschwindet, und der Browser meldet dann keinen Doppelklick mehr.
    let letzterDruck = { zeit: -1e9, x: 0, y: 0 };
    function istDoppelklick(e) {
      const doppelt = e.timeStamp - letzterDruck.zeit < DOPPELKLICK_MS && Math.abs(e.clientX - letzterDruck.x) < 5 && Math.abs(e.clientY - letzterDruck.y) < 5;
      letzterDruck = doppelt ? { zeit: -1e9, x: 0, y: 0 } : { zeit: e.timeStamp, x: e.clientX, y: e.clientY };
      return doppelt;
    }

    function beiDoppelklick(p) {
      if (p.y < 0) {
        bearbeiteStrompfadBei(p);
        return;
      }
      const t = trefferBei(p);
      const id = t ? (t.art === 'anschluss' ? t.anschluss.bauteil : t.art === 'bauteil' || t.art === 'marke' ? t.id : null) : null;
      if (id) oeffneEigenschaften(id);
    }
    wurzel.addEventListener('contextmenu', (e) => { if (lesen || sim) e.preventDefault(); });

    // ---------------- Eigenschaften ----------------
    const feld = (name, ...kinder) => h('label', { class: 'sp-feld' }, h('span', { class: 'sp-feld-name', text: name }), ...kinder);
    const optionenFuer = (liste) => liste.map((o) => h('option', { value: o.wert, text: o.text }));

    /** Ein Auswahlfeld mit den Einträgen `liste` ({ wert, text }); steht `wert` nicht darin, gilt der erste Eintrag. */
    function auswahlFeld(liste, wert, name) {
      const sel = h('select', { class: 'le-feld sp-auswahl', 'aria-label': name }, ...optionenFuer(liste));
      sel.value = wert;
      if (sel.selectedIndex < 0) sel.selectedIndex = 0;
      return sel;
    }

    /** Der Name eines Anschlusses für Menschen: seine Lage am Symbol, bei mehreren Polen mit der Nummer des Pols. */
    function anschlussName(b, key) {
      const k = Symbole.begrenzung(b);
      const a = Bib.anschlussLagen(b).find((x) => x.key === key);
      const waagerecht = b.dreh === 90 || b.dreh === 270;
      const wort = waagerecht ? (a.x < (k.x1 + k.x2) / 2 ? 'links' : 'rechts') : (a.y < (k.y1 + k.y2) / 2 ? 'oben' : 'unten');
      const pole = PlanBeschriftung.polPaare(b.typ);
      const pol = pole.find((p) => p.o === key || p.u === key);
      return (pole.length > 1 && pol ? 'Pol ' + pol.pol + ', ' : '') + wort;
    }

    /**
     * Das Kennzeichen-Feld des Bauteils `b` je nach Stufe: { elemente, lies(), formFehler() }. `lies` gibt das Kennzeichen
     * zurück, das die Felder gerade ergeben, `formFehler` einen Satz, wenn sie keines ergeben (zum Beispiel der Buchstabe
     * ohne Zahl).
     */
    function kennzeichenFelder(b, e) {
      const stufe = stufen().kennzeichen;
      const andere = modell.bauteile.filter((o) => o.id !== b.id);
      const aktuell = typeof b.bmk === 'string' ? b.bmk : '';
      const aktuellSchluessel = PlanBeschriftung.kennzeichenSchluessel(aktuell);
      const hand = e.antrieb !== null && Bib.HAND_UND_SENSOR.indexOf(e.antrieb) >= 0;
      if (stufe === 'automatisch' && (e.antrieb === null || hand)) {
        // Ein Kontakt wählt das Betriebsmittel, zu dem er gehört; eine Hand- oder Sensorbetätigung darf sich das
        // Kennzeichen einer gleichartigen teilen (mehrere Kontakte eines Tasters).
        const liste = e.antrieb === null ? PlanBeschriftung.gehoertZuKandidaten(andere) : PlanBeschriftung.artGleich(andere, b.typ);
        const eintraege = liste.map((k) => ({ wert: k.bmk, text: k.bmk + ' (' + k.name + ')' }));
        if (e.antrieb === null) eintraege.unshift({ wert: '', text: '– keines –' });
        if (aktuellSchluessel !== '' && !eintraege.some((x) => x.wert === aktuellSchluessel)) {
          eintraege.unshift({ wert: aktuellSchluessel, text: aktuellSchluessel + ' (bisher)' });
        }
        const sel = auswahlFeld(eintraege, aktuellSchluessel, e.antrieb === null ? 'Gehört zu' : 'Kennzeichen');
        return { name: e.antrieb === null ? 'Gehört zu' : 'Kennzeichen', elemente: [sel], lies: () => sel.value, formFehler: () => '', fokus: sel };
      }
      if (stufe === 'automatisch') {
        return { name: 'Kennzeichen', elemente: [h('span', { class: 'sp-festtext', text: aktuellSchluessel === '' ? '–' : aktuellSchluessel + ' (vom Editor vergeben)' })], lies: () => aktuell, formFehler: () => '', fokus: null };
      }
      const teile = PlanBeschriftung.zerlegeKennzeichen(aktuell);
      const alsListe = aktuellSchluessel === '' || (teile && aktuellSchluessel === teile.buchstabe + teile.nummer);
      if (stufe === 'auswahlliste' && alsListe) {
        const buchstabe = auswahlFeld([{ wert: '', text: 'Buchstabe' }].concat(PlanBeschriftung.KENNZEICHEN_BUCHSTABEN.map((x) => ({ wert: x, text: x }))), teile ? teile.buchstabe : '', 'Kennbuchstabe');
        const zahl = h('input', { type: 'text', class: 'le-feld sp-zahl', inputmode: 'numeric', maxlength: 3, 'aria-label': 'Zählnummer', placeholder: 'Nr.' });
        zahl.value = teile ? teile.nummer : '';
        const nummer = () => zahl.value.trim();
        return {
          name: 'Kennzeichen',
          elemente: [buchstabe, zahl],
          lies: () => (buchstabe.value !== '' && nummer() !== '' ? buchstabe.value + nummer() : ''),
          formFehler: () => {
            if (buchstabe.value === '' && nummer() === '') return '';
            if (buchstabe.value === '') return 'Es fehlt der Kennbuchstabe.';
            if (nummer() === '') return 'Es fehlt die Zählnummer.';
            return /^[0-9]+$/.test(nummer()) ? '' : 'Die Zählnummer besteht nur aus Ziffern.';
          },
          fokus: buchstabe,
        };
      }
      const eingabe = h('input', { type: 'text', class: 'le-feld', maxlength: 20, 'aria-label': 'Kennzeichen', placeholder: 'zum Beispiel Q1' });
      eingabe.value = aktuell;
      return { name: 'Kennzeichen', elemente: [eingabe], lies: () => eingabe.value.trim(), formFehler: () => '', fokus: eingabe };
    }

    /** Die Felder für die Anschlussbezeichnungen: { zeilen, werte(bmk), vorschau(bmk) } oder null, wenn das Bauteil keine hat. */
    function anschlussFelder(b, e) {
      if (e.rolle === 'text' || e.anschluesse.length === 0 || e.anschlussregel === 'fest') return null;
      const stufe = stufen().anschluesse;
      const bezeichnungen = b.anschluesse || {};
      const vorschlag = (bmk) => PlanBeschriftung.anschlussVorschlag(modell.bauteile, Object.assign({}, b, { bmk: bmk }));
      if (stufe === 'automatisch') {
        if (!e.anschlussregel) return null;
        const text = h('span', { class: 'sp-festtext' });
        const gesetzt = Object.keys(bezeichnungen).some((k) => bezeichnungen[k] !== '');
        const aktuellerBmk = typeof b.bmk === 'string' ? b.bmk : '';
        const lies = (bmk) => (bmk !== aktuellerBmk || !gesetzt ? vorschlag(bmk) : bezeichnungen);
        return {
          zeilen: [feld('Anschlüsse', text)],
          werte: (bmk) => (bmk !== aktuellerBmk || !gesetzt ? vorschlag(bmk) : null),
          vorschau: (bmk) => {
            const m = lies(bmk);
            const teile = e.anschluesse.filter((a) => m[a.key]).map((a) => anschlussName(b, a.key) + ' ' + m[a.key]);
            text.textContent = teile.length ? teile.join(', ') + ' (vom Editor vergeben)' : '–';
          },
          fokus: null,
        };
      }
      const pole = PlanBeschriftung.polPaare(b.typ);
      const liste = stufe === 'auswahlliste' && e.auswahl && pole.length > 0;
      if (liste) {
        const sel = pole.map((p) => {
          const eintraege = (PlanBeschriftung.paarAuswahl(b.typ, bezeichnungen, p) || []).map((x) => ({ wert: x, text: x }));
          return auswahlFeld([{ wert: '', text: '– wählen –' }].concat(eintraege), PlanBeschriftung.paarText(bezeichnungen, p), 'Anschlüsse ' + (pole.length > 1 ? 'Pol ' + p.pol : ''));
        });
        // Im Erstellmodus folgt die Auswahl dem Vorschlag, wenn das Kennzeichen wechselt, bis die Lehrkraft selbst gewählt hat.
        const aktuellerBmk = typeof b.bmk === 'string' ? b.bmk : '';
        let selbstGewaehlt = false;
        sel.forEach((x) => x.addEventListener('change', () => { selbstGewaehlt = true; }));
        return {
          zeilen: pole.map((p, i) => feld(pole.length > 1 ? 'Anschlüsse Pol ' + p.pol : 'Anschlüsse', sel[i])),
          werte: () => {
            const aus = {};
            pole.forEach((p, i) => {
              const paar = sel[i].value === '' ? ['', ''] : sel[i].value.split('-');
              aus[p.o] = paar[0];
              aus[p.u] = paar[1] === undefined ? '' : paar[1];
            });
            return aus;
          },
          vorschau: (bmk) => {
            if (!erstellen || selbstGewaehlt || bmk === aktuellerBmk) return;
            const v = vorschlag(bmk);
            pole.forEach((p, i) => {
              const t = PlanBeschriftung.paarText(v, p);
              if (Array.from(sel[i].options).some((o) => o.value === t)) sel[i].value = t;
            });
          },
          fokus: sel[0],
        };
      }
      const eingaben = e.anschluesse.map((a) => {
        const eingabe = h('input', { type: 'text', class: 'le-feld', maxlength: 8, 'aria-label': 'Anschluss ' + anschlussName(b, a.key) });
        eingabe.value = typeof bezeichnungen[a.key] === 'string' ? bezeichnungen[a.key] : '';
        return eingabe;
      });
      return {
        zeilen: e.anschluesse.map((a, i) => feld('Anschluss ' + anschlussName(b, a.key), eingaben[i])),
        werte: () => {
          const aus = {};
          e.anschluesse.forEach((a, i) => {
            aus[a.key] = eingaben[i].value.trim();
          });
          return aus;
        },
        vorschau: () => {},
        fokus: eingaben[0],
      };
    }

    /** Der Inhalt des Feldes „Eigenschaften“ für das Bauteil `b`: { element, anwenden(), fehlerText(), fokus() }. */
    function baueEigenschaften(b, uebernehmenKnopf) {
      const e = Bib.eintrag(b.typ);
      const nurText = e.rolle === 'text';
      const kennzeichen = nurText ? null : kennzeichenFelder(b, e);
      const kennzeichenFehlerZeile = h('div', { class: 'sp-feld-fehler' });
      const textFeld = h('textarea', { class: 'le-feld sp-textfeld', rows: nurText ? 3 : 2, 'aria-label': nurText ? 'Text' : 'Freier Text' });
      textFeld.value = typeof b.text === 'string' ? b.text : '';
      const zeitMoeglich = e.rolle === 'spule' && e.verzoegerung !== null;
      const zeitFeld = zeitMoeglich ? h('input', { type: 'text', class: 'le-feld sp-zahl', inputmode: 'decimal', maxlength: 8, 'aria-label': 'Zeit in Sekunden', placeholder: 'Sekunden' }) : null;
      if (zeitFeld) zeitFeld.value = b.zeit === undefined ? '' : String(b.zeit).replace('.', ',');
      const zeitFehlerZeile = h('div', { class: 'sp-feld-fehler' });
      const anschluesse = nurText ? null : anschlussFelder(b, e);

      const liesBmk = () => (kennzeichen ? kennzeichen.lies() : '');
      const liesZeit = () => {
        if (!zeitFeld) return { wert: undefined, fehler: '' };
        const t = zeitFeld.value.trim().replace(',', '.');
        if (t === '') return { wert: null, fehler: '' };
        const z = Number(t);
        if (!isFinite(z) || z <= 0) return { wert: undefined, fehler: 'Die Zeit ist eine Zahl größer als 0 (Sekunden).' };
        return { wert: z, fehler: '' };
      };
      const fehlerText = () => {
        const k = kennzeichen ? kennzeichen.formFehler() || modell.kennzeichenFehler(liesBmk(), b.typ, b.id) || '' : '';
        return k || liesZeit().fehler;
      };
      const aktualisiere = () => {
        const k = kennzeichen ? kennzeichen.formFehler() || modell.kennzeichenFehler(liesBmk(), b.typ, b.id) || '' : '';
        kennzeichenFehlerZeile.textContent = k;
        zeitFehlerZeile.textContent = liesZeit().fehler;
        if (anschluesse) anschluesse.vorschau(liesBmk());
        uebernehmenKnopf.disabled = fehlerText() !== '';
      };

      const zeilen = [];
      if (kennzeichen) {
        zeilen.push(feld(kennzeichen.name, h('span', { class: 'sp-feld-eingabe' }, ...kennzeichen.elemente)), kennzeichenFehlerZeile);
      }
      zeilen.push(feld(nurText ? 'Text' : 'Freier Text', textFeld));
      if (anschluesse) zeilen.push(...anschluesse.zeilen);
      if (zeitFeld) zeilen.push(feld('Zeit (Sekunden)', zeitFeld), zeitFehlerZeile);
      const element = h('div', { class: 'sp-panel-inhalt' }, ...zeilen);
      element.addEventListener('input', aktualisiere);
      element.addEventListener('change', aktualisiere);
      aktualisiere();

      const erstes = kennzeichen && kennzeichen.fokus ? kennzeichen.fokus : anschluesse && anschluesse.fokus && !kennzeichen ? anschluesse.fokus : textFeld;
      return {
        element: element,
        fehlerText: fehlerText,
        fokus: () => erstes.focus({ preventScroll: true }),
        anwenden() {
          const fehler = fehlerText();
          if (fehler) return { ok: false, fehler: fehler };
          const felder = { text: textFeld.value.replace(/\s+$/, '') };
          const bmk = liesBmk();
          if (kennzeichen) {
            if (kennzeichen.lies() !== (typeof b.bmk === 'string' ? b.bmk : '')) felder.bmk = bmk;
          }
          if (anschluesse) {
            const werte = anschluesse.werte(bmk);
            if (werte) felder.anschluesse = werte;
          }
          const z = liesZeit();
          if (z.wert !== undefined) felder.zeit = z.wert;
          const r = modell.beschrifte(b.id, felder);
          return { ok: !!r.ok, fehler: r.fehler || '' };
        },
      };
    }

    /**
     * Öffnet das Feld „Eigenschaften“ neben dem Bauteil: kein Fenster, das die Fläche sperrt. Enter übernimmt, Esc schließt
     * ohne Änderung, ein Klick daneben übernimmt, wenn der Eintrag gilt. Die Änderung ist ein Rückgängig-Schritt.
     */
    function oeffneEigenschaften(id) {
      const b = bauteilMitId(id);
      const e = b ? Bib.eintrag(b.typ) : null;
      if (lesen || sim || !e || e.typ === 'schiene') return;
      schliessePanel(true);
      schliesseStreifenFeld(true);
      schliesseMenue();
      waehle([id]);
      status.meldung = '';
      zeichne();
      const uebernehmen = h('button', { type: 'button', class: 'le-knopf le-knopf-ok', title: 'Übernehmen und schließen (Enter)', text: 'Übernehmen' });
      const schliessen = h('button', { type: 'button', class: 'le-knopf', title: 'Schließen, ohne etwas zu ändern (Esc)', text: 'Schließen' });
      const inhalt = baueEigenschaften(b, uebernehmen);
      const zu = h('button', { type: 'button', class: 'le-dialog-zu', 'aria-label': 'Schließen', title: 'Schließen (Esc)', text: '×' });
      const element = h('div', { class: 'sp-panel', role: 'group', 'aria-label': 'Eigenschaften' },
        h('div', { class: 'sp-panel-kopf' }, h('strong', { text: 'Eigenschaften: ' + bauteilName(b) }), zu),
        inhalt.element,
        h('div', { class: 'le-form-knoepfe sp-panel-knoepfe' }, uebernehmen, schliessen));
      const versuche = () => {
        if (!inhalt.fehlerText()) schliessePanel(true);
      };
      const ausserhalb = (ev) => {
        if (panel && !element.contains(ev.target)) schliessePanel(true);
      };
      element.addEventListener('keydown', (ev) => {
        ev.stopPropagation();
        if (ev.key === 'Escape') {
          ev.preventDefault();
          schliessePanel(false);
        } else if (ev.key === 'Enter' && ev.target.tagName !== 'BUTTON' && !(ev.shiftKey && ev.target.tagName === 'TEXTAREA')) {
          ev.preventDefault();
          versuche();
        }
      });
      zu.addEventListener('click', () => schliessePanel(false));
      schliessen.addEventListener('click', () => schliessePanel(false));
      uebernehmen.addEventListener('click', versuche);
      haupt.append(element);
      positioniereNeben(element, b);
      // Ein Fehlersatz im Feld macht es höher; es bleibt trotzdem ganz im Editor, die Knöpfe unten bleiben sichtbar.
      const beobachter = global.ResizeObserver ? new global.ResizeObserver(() => halteImEditor(element)) : null;
      if (beobachter) beobachter.observe(element);
      panel = { id: id, element: element, anwenden: inhalt.anwenden, ausserhalb: ausserhalb, bauteil: bauteilName(b), beobachter: beobachter };
      document.addEventListener('pointerdown', ausserhalb, true);
      inhalt.fokus();
    }

    /** Stellt das Feld rechts neben das Bauteil, wenn dort Platz ist, sonst links, und hält es im Editor. */
    function positioniereNeben(element, b) {
      const k = Symbole.begrenzung(b);
      const r = svg.getBoundingClientRect();
      const hr = haupt.getBoundingClientRect();
      const z = ansicht.zoom;
      const rechts = r.left + (k.x2 + LINKS) * z - hr.left + 16;
      const links = r.left + (k.x1 + LINKS) * z - hr.left - 16;
      const oben = r.top + (k.y1 + STREIFEN) * z - hr.top;
      const breite = element.offsetWidth;
      const hoehe = element.offsetHeight;
      let x = rechts;
      if (x + breite > hr.width - 8) x = Math.max(8, links - breite);
      element.style.left = Math.max(8, Math.min(x, hr.width - breite - 8)) + 'px';
      element.style.top = Math.max(8, Math.min(oben, hr.height - hoehe - 8)) + 'px';
    }

    /** Rückt das Feld nach oben, wenn es unten aus dem Editor ragt. */
    function halteImEditor(element) {
      const hoehe = haupt.clientHeight;
      const oben = element.offsetTop;
      const soll = Math.max(8, Math.min(oben, hoehe - element.offsetHeight - 8));
      if (soll !== oben) element.style.top = soll + 'px';
    }

    /** Schließt das Feld „Eigenschaften“; mit `speichern` wird übernommen, was gilt (ein ungültiger Eintrag verfällt mit einer Meldung). */
    function schliessePanel(speichern) {
      if (!panel) return;
      const p = panel;
      panel = null;
      document.removeEventListener('pointerdown', p.ausserhalb, true);
      if (p.beobachter) p.beobachter.disconnect();
      const ergebnis = speichern ? p.anwenden() : { ok: false, fehler: '' };
      const hatteFokus = p.element.contains(document.activeElement);
      p.element.remove();
      if (hatteFokus) wurzel.focus({ preventScroll: true });
      if (ergebnis.fehler) zeigeMeldung('Die Eigenschaften von ' + p.bauteil + ' wurden nicht übernommen: ' + ergebnis.fehler, true);
      else if (ergebnis.ok) geaendert();
    }
    aufraeumer.push(() => schliessePanel(false));

    // ---------------- Strompfadnummern von Hand ----------------
    /** Doppelklick im Streifen (Stufe „von Hand“): ändert die Nummer unter dem Zeiger oder legt eine über dem Zweig an. */
    function bearbeiteStrompfadBei(p) {
      if (stufen().strompfade !== 'von_hand') return;
      const n = strompfadBei(p);
      if (n) {
        oeffneStreifenFeld({ index: n.index, x: modell.strompfade[n.index].x, vorgabe: String(modell.strompfade[n.index].nr) });
        return;
      }
      const zweige = zweigeDesPlans();
      const z = zweige.find((q) => p.x >= q.x1 - ZWEIG_SPIELRAUM && p.x <= q.x2 + ZWEIG_SPIELRAUM);
      if (!z) {
        zeigeMeldung('Hier steht kein Zweig. Die Nummer gehört in den Streifen über einen Zweig, also über ein Bauteil.', false);
        return;
      }
      const vorhanden = modell.strompfade.findIndex((m) => m.x >= z.x1 - ZWEIG_SPIELRAUM && m.x <= z.x2 + ZWEIG_SPIELRAUM);
      if (vorhanden >= 0) {
        oeffneStreifenFeld({ index: vorhanden, x: modell.strompfade[vorhanden].x, vorgabe: String(modell.strompfade[vorhanden].nr) });
        return;
      }
      oeffneStreifenFeld({ index: -1, x: Math.round((z.x1 + z.x2) / 2 / RASTER) * RASTER, vorgabe: z.nr });
    }

    function oeffneStreifenFeld(ziel) {
      schliessePanel(true);
      schliesseStreifenFeld(true);
      const eingabe = h('input', { type: 'text', class: 'sp-strompfad-feld', maxlength: 10, 'aria-label': 'Strompfadnummer', title: 'Enter trägt ein, Esc bricht ab, leer löscht die Nummer' });
      eingabe.value = ziel.vorgabe;
      const f = {
        index: ziel.index, x: ziel.x, eingabe: eingabe,
        positioniere() {
          eingabe.style.left = ((LINKS + ziel.x) * ansicht.zoom - 28) + 'px';
          eingabe.style.top = Math.max(0, (STREIFEN * ansicht.zoom - 26) / 2) + 'px';
        },
      };
      eingabe.addEventListener('keydown', (ev) => {
        ev.stopPropagation();
        if (ev.key === 'Enter') {
          ev.preventDefault();
          schliesseStreifenFeld(true);
        } else if (ev.key === 'Escape') {
          ev.preventDefault();
          schliesseStreifenFeld(false);
        }
      });
      eingabe.addEventListener('blur', () => {
        if (streifenFeld && streifenFeld.eingabe === eingabe) schliesseStreifenFeld(true);
      });
      flaeche.append(eingabe);
      streifenFeld = f;
      f.positioniere();
      zeichne();
      eingabe.focus({ preventScroll: true });
      eingabe.select();
    }

    /** Schließt das Eingabefeld der Strompfadnummer; mit `speichern` wird eingetragen (leer entfernt eine vorhandene Nummer). */
    function schliesseStreifenFeld(speichern) {
      if (!streifenFeld) return;
      const f = streifenFeld;
      streifenFeld = null;
      const wert = f.eingabe.value;
      const hatteFokus = document.activeElement === f.eingabe;
      f.eingabe.remove();
      if (hatteFokus) wurzel.focus({ preventScroll: true });
      let r = { ok: false };
      if (speichern) {
        if (f.index >= 0) r = modell.beschrifteStrompfad(f.index, wert);
        else if (wert.trim() !== '') r = modell.legeStrompfadAn(f.x, wert);
      }
      if (r.fehler) zeigeMeldung(r.fehler, true);
      if (r.ok) geaendert();
      else zeichne();
    }
    aufraeumer.push(() => schliesseStreifenFeld(false));

    // ---------------- Zoom ----------------
    flaeche.addEventListener('wheel', (e) => ansicht.rad(e), { passive: false });
    knoepfe.groesser.addEventListener('click', () => ansicht.setzeZoom(ansicht.zoom * 1.25));
    knoepfe.kleiner.addEventListener('click', () => ansicht.setzeZoom(ansicht.zoom / 1.25));
    knoepfe.stufe.addEventListener('click', () => ansicht.setzeZoom(1));
    knoepfe.einpassen.addEventListener('click', () => ansicht.einpassen(false));

    if (knoepfe.vollbild) {
      const knopf = knoepfe.vollbild;
      const textSpan = knopf.querySelector('.le-knopf-text');
      const symbolSpan = knopf.querySelector('.le-knopf-symbol');
      const zeigeVollbildZustand = () => {
        const an = document.fullscreenElement === wurzel;
        knopf.setAttribute('aria-pressed', an ? 'true' : 'false');
        knopf.title = an ? 'Vollbild beenden (Esc)' : 'Editor im Vollbild zeigen (Esc beendet es)';
        knopf.setAttribute('aria-label', an ? 'Vollbild beenden' : 'Vollbild');
        textSpan.textContent = an ? 'Vollbild beenden' : 'Vollbild';
        symbolSpan.textContent = an ? '⤡' : '⛶';
      };
      const vollbildFehler = (fehler) => zeigeMeldung('Vollbild ist hier nicht möglich' + (fehler && fehler.message ? ': ' + fehler.message : '.'), true);
      knopf.setAttribute('aria-pressed', 'false');
      knopf.addEventListener('click', () => {
        try {
          const antwort = document.fullscreenElement === wurzel ? document.exitFullscreen() : wurzel.requestFullscreen();
          if (antwort && typeof antwort.catch === 'function') antwort.catch(vollbildFehler);
        } catch (fehler) { vollbildFehler(fehler); }
      });
      document.addEventListener('fullscreenchange', zeigeVollbildZustand);
      aufraeumer.push(() => document.removeEventListener('fullscreenchange', zeigeVollbildZustand));
    }

    // ---------------- Seiten wechseln ----------------
    function wechsleSeite(id) {
      const neu = findeSeite(id);
      if (!neu) throw new Error('Unbekannte Seite „' + id + '“ (' + seiten.map((x) => x.id).join(', ') + ').');
      if (neu === seite) return;
      // Eine laufende Simulation beginnt auf der neuen Seite von vorn.
      const warSim = sim !== null;
      if (warSim) stoppeSimulation();
      schliesseMenue();
      dialoge.schliesse();
      schliessePanel(true);
      schliesseStreifenFeld(true);
      seite.zoom = ansicht.zoom;
      seite.scroll = { x: flaeche.scrollLeft, y: flaeche.scrollTop };
      satz.wechsle(id);
      seite = satz.aktuell;
      modell = seite.modell;
      auswahl.leere();
      platzEintrag = null;
      aktion = null;
      hover = null;
      status.meldung = '';
      ansicht.zoom = seite.zoom;
      zeichne();
      flaeche.scrollLeft = seite.scroll.x;
      flaeche.scrollTop = seite.scroll.y;
      if (!seite.gezeigt) { seite.gezeigt = true; passeEin(); }
      if (warSim) starteSimulation();
    }

    /** Führt `tu` aus; gibt es Ungespeichertes, fragt vorher ein Fenster. */
    function frageWennVeraendert(tu) {
      if (!veraendert()) { tu(); return; }
      dialoge.frage('Ungespeicherte Änderungen', 'Die Änderungen seit dem letzten Speichern gehen verloren, wenn du jetzt weitermachst.', 'Verwerfen und weitermachen', tu);
    }

    /** Kopiert den Plan der Seite `von` auf die Seite `nach` und zeigt diese. Strg+Z nimmt es zurück, deshalb fragt nichts nach. */
    function uebernehmen(von, nach) {
      const tu = () => {
        if (!satz.uebernimm(von, nach)) return;
        wechsleSeite(nach);
        auswahl.leere();
        geaendert();
        passeEin();
        zeigeMeldung('Die ' + SEITENNAME[von] + ' ist jetzt auch die ' + SEITENNAME[nach] + '. Strg+Z nimmt es zurück.', false);
      };
      tu();
    }

    if (erstellen) {
      knoepfe.seiteVorgabe.addEventListener('click', () => wechsleSeite('eigen'));
      knoepfe.seiteMuster.addEventListener('click', () => wechsleSeite('muster'));
      knoepfe.seiteProbe.addEventListener('click', () => wechsleSeite('probe'));
      knoepfe.vorgabeInMuster.addEventListener('click', () => uebernehmen('eigen', 'muster'));
      knoepfe.musterAlsVorgabe.addEventListener('click', () => uebernehmen('muster', 'eigen'));
      knoepfe.probeVonVorgabe.addEventListener('click', () => { uebernehmen('eigen', 'probe'); });
      knoepfe.probeVonMuster.addEventListener('click', () => { uebernehmen('muster', 'probe'); });
    }
    if (knoepfe.muster) {
      knoepfe.muster.addEventListener('click', () => wechsleSeite(istMuster() ? 'eigen' : 'muster'));
      knoepfe.musterZurueck.addEventListener('click', () => {
        if (!istMuster()) return;
        satz.zuruecksetzen('muster');
        auswahl.leere();
        geaendert();
      });
    }

    // ---------------- Datei ----------------
    const standObjekt = () => standErzeugen(aufgabe, eigen.modell.schaltung());

    if (mitExport) {
      ablageUi.beobachteVerstoss((ereignis) => {
        zeigeMeldung('Speichern ist in diesem Browser hier nicht möglich.' + (mitZwischenablage ? ' Kopiere deinen Plan über die Zwischenablage.' : ''), true);
        if (typeof optionen.beiDownload === 'function') {
          try { optionen.beiDownload({ ok: false, fehler: 'Verstoß gegen die Inhaltsrichtlinie: ' + ereignis.blockedURI }); } catch (fehler) { console.error('PlanEditor: beiDownload', fehler); }
        }
      }, aufraeumer);
    }

    /** Speichert den Stand als Datei (optionen.dateiErzeugen oder JSON). Meldet das Ergebnis an beiDownload. */
    function ladeStandHerunter() {
      const ergebnis = { ok: false, fehler: '' };
      try {
        const stand = standObjekt();
        const d = typeof optionen.dateiErzeugen === 'function'
          ? optionen.dateiErzeugen(stand)
          : { name: dateiname(aufgabe.titel, '-loesung.json'), text: JSON.stringify(stand, null, 1) + '\n', mime: 'application/json' };
        ablageUi.merkeSpeichern();
        ablageUi.herunterladen(d.name, d.text, d.mime);
        ergebnis.ok = true;
        zeigeMeldung('„' + d.name + '“ wird heruntergeladen.', false);
      } catch (fehler) {
        ergebnis.fehler = fehler && fehler.message ? fehler.message : String(fehler);
        zeigeMeldung('Das Speichern ist nicht gelungen.', true);
      }
      if (typeof optionen.beiDownload === 'function') {
        try { optionen.beiDownload(ergebnis); } catch (fehler) { console.error('PlanEditor: beiDownload', fehler); }
      }
      return ergebnis;
    }

    /** Lädt einen gespeicherten Stand in die eigene Lösung. Gibt { ok, meldung } zurück. */
    function ladeStand(text, name, herkunft) {
      if (erstellen) return { ok: false, meldung: 'Im Erstellmodus öffnet „Datei – Öffnen“ einen Entwurf.' };
      if (lesen) return { ok: false, meldung: 'Im Lesemodus lässt sich nichts laden.' };
      if (sim) return { ok: false, meldung: 'Während der Simulation lässt sich nichts laden.' };
      const r = standLesen(text);
      if (r.fehler) { zeigeMeldung(r.fehler, true); return { ok: false, meldung: r.fehler }; }
      const wer = name ? '„' + name + '“' : 'Der Stand' + (herkunft ? ' ' + herkunft : '');
      const abgelehnt = eigen.modell.ladeFehler(r.schaltung);
      if (abgelehnt) {
        const f = wer + ' wurde nicht geladen: ' + abgelehnt;
        zeigeMeldung(f, true);
        return { ok: false, meldung: f };
      }
      editor.lade(r.schaltung);
      const m = wer + ' ist geladen. Strg+Z macht es rückgängig.';
      zeigeMeldung(m, false);
      return { ok: true, meldung: m };
    }

    function waehleDatei() {
      if (lesen || sim) return;
      ablageUi.waehleDatei(dateiWahl, () => {
        zeigeMeldung('Die Dateiauswahl lässt sich hier nicht öffnen.' + (mitZwischenablage ? ' „Aus Zwischenablage laden“ im Menü „Datei“ nimmt den gespeicherten Stand an.' : ''), true);
      });
    }

    function kopiereStand() {
      ablageUi.kopiereText(JSON.stringify(standObjekt()), 'In Zwischenablage kopieren', () => zeigeMeldung('In die Zwischenablage kopiert.', false));
    }

    function ladeAusZwischenablage() {
      if (lesen || sim) return;
      ablageUi.oeffneEinfuegeDialog((text) => ladeStand(text, null, 'aus der Zwischenablage'));
    }

    /** Erstellmodus: ersetzt Felder und Pläne durch `quelle`, als Rückgängig-Schritt je Seite; wirft bei einer ungültigen Seite. */
    function uebernimmKiEntwurf(quelle) {
      if (!erstellen) throw new Error('Nur im Erstellmodus.');
      const r = entwurf.uebernimm(quelle);
      auswahl.leere();
      geaendert();
      return r;
    }

    /** „Neu“ und „Öffnen“ im Erstellmodus: lädt `quelle` als neuen Stand, der als gespeichert gilt. */
    function neustart(quelle, meldung) {
      try {
        uebernimmKiEntwurf(quelle);
      } catch (fehler) {
        zeigeMeldung('Nicht geladen: ' + (fehler && fehler.message ? fehler.message : fehler), true);
        return;
      }
      basis = entwurf.schluessel();
      passeEin();
      zeigeMeldung(meldung, false);
    }

    function leseEntwurf(datei) {
      const leser = new global.FileReader();
      leser.onerror = () => zeigeMeldung('„' + datei.name + '“ konnte nicht gelesen werden.', true);
      leser.onload = () => {
        let quelle;
        try { quelle = JSON.parse(String(leser.result)); } catch (fehler) { zeigeMeldung('„' + datei.name + '“ ist keine gültige JSON-Datei.', true); return; }
        if (!istObjekt(quelle)) { zeigeMeldung('„' + datei.name + '“ enthält keine Aufgabe.', true); return; }
        frageWennVeraendert(() => neustart(quelle, '„' + datei.name + '“ ist geladen. Strg+Z nimmt es je Seite zurück.'));
      };
      leser.readAsText(datei, 'utf-8');
    }

    function gibAnKi() {
      if (!anKi) return;
      Promise.resolve().then(() => optionen.beiFertig(entwurf.exportiere())).then(
        () => { basis = entwurf.schluessel(); zeigeMeldung('Der Entwurf ist bei der KI. Sag ihr im Chat Bescheid.', false); aktualisiereAnzeige(); },
        (fehler) => zeigeMeldung('Der Entwurf konnte nicht übergeben werden: ' + (fehler && fehler.message ? fehler.message : fehler), true));
    }

    function schreibeEntwurf() {
      const name = dateiname(entwurf.titel);
      ablageUi.herunterladen(name, formatiereJson(entwurf.exportiere()) + '\n');
      basis = entwurf.schluessel();
      zeigeMeldung('Gespeichert als ' + name + ' im Download-Ordner.', false);
    }

    function brecheAb() {
      const tu = () => Promise.resolve().then(() => optionen.beiAbbruch()).catch((f) => zeigeMeldung('Das Abbrechen ist nicht gelungen: ' + (f && f.message ? f.message : f), true));
      if (!veraendert()) { tu(); return; }
      dialoge.frage('Abbrechen', 'Die Änderungen gehen verloren, und die KI bekommt keinen Entwurf.', 'Verwerfen und abbrechen', tu);
    }

    /** Die Einträge des Menüs „Datei“ im aktuellen Zustand; leer: es gibt kein Menü. */
    function dateiEintraege() {
      if (erstellen) {
        return [
          { text: 'Neu', titel: 'Eine leere Aufgabe beginnen', tu: () => frageWennVeraendert(() => neustart({}, 'Neue, leere Aufgabe.')) },
          { text: 'Öffnen …', kuerzel: 'Strg+O', titel: 'Einen Entwurf (*.entwurf.json) oder eine aufgabe.json öffnen', tu: () => frageWennVeraendert(() => entwurfWahl.click()) },
          { trenner: true },
          anKi
            ? { text: 'Fertig – an die KI geben', kuerzel: 'Strg+S', titel: 'Gibt den Entwurf an die KI', tu: gibAnKi }
            : { text: 'Speichern', kuerzel: 'Strg+S', titel: 'Lädt die Datei <Titel>.entwurf.json herunter', tu: schreibeEntwurf },
        ];
      }
      return ablage.dateiEintraegeLoesung({
        mitExport: mitExport, mitZwischenablage: mitZwischenablage, lesen: lesen, sim: sim !== null, speichernMoeglich: optionen.dateiErzeugen !== null,
        oeffnen: waehleDatei, speichern: ladeStandHerunter, kopieren: kopiereStand, laden: ladeAusZwischenablage,
      });
    }

    function oeffneDateiMenue() {
      const eintraege = dateiEintraege();
      if (dialoge.offen || !eintraege.length) return;
      oeffneMenue(null, eintraege, dateiKnopf);
    }
    dateiKnopf.addEventListener('click', () => { if (menues.offen && menues.offen.anker === dateiKnopf) schliesseMenue(true); else oeffneDateiMenue(); });
    dateiKnopf.addEventListener('keydown', (ev) => {
      if (ev.key === 'ArrowDown') { ev.preventDefault(); if (!(menues.offen && menues.offen.anker === dateiKnopf)) oeffneDateiMenue(); }
    });
    if (mitExport) {
      dateiWahl.addEventListener('change', () => {
        const datei = dateiWahl.files && dateiWahl.files[0];
        dateiWahl.value = '';
        if (!datei) return;
        const leser = new global.FileReader();
        leser.onerror = () => zeigeMeldung('„' + datei.name + '“ konnte nicht gelesen werden.', true);
        leser.onload = () => ladeStand(String(leser.result), datei.name);
        leser.readAsText(datei, 'utf-8');
      });
    }
    if (erstellen) {
      entwurfWahl.addEventListener('change', () => {
        const datei = entwurfWahl.files && entwurfWahl.files[0];
        entwurfWahl.value = '';
        if (datei) leseEntwurf(datei);
      });
      if (knoepfe.abbrechen) knoepfe.abbrechen.addEventListener('click', brecheAb);
      if (knoepfe.fertig) knoepfe.fertig.addEventListener('click', gibAnKi);
      if (optionen.warnungBeimVerlassen === true) {
        const vorVerlassen = (e) => {
          if (!veraendert()) return undefined;
          e.preventDefault();
          e.returnValue = '';
          return '';
        };
        global.addEventListener('beforeunload', vorVerlassen);
        aufraeumer.push(() => global.removeEventListener('beforeunload', vorVerlassen));
      }
    }

    // ---------------- Tastatur ----------------
    const PFEILE = { ArrowLeft: [-RASTER, 0], ArrowRight: [RASTER, 0], ArrowUp: [0, -RASTER], ArrowDown: [0, RASTER] };
    wurzel.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && (menues.offen || dialoge.offen)) {
        e.preventDefault();
        if (menues.offen) { const hatAnker = !!menues.offen.anker; schliesseMenue(true); if (!hatAnker) wurzel.focus({ preventScroll: true }); } else { dialoge.schliesse(); }
        return;
      }
      // Strg+O und Strg+S stehen im Menü „Datei“; sie gelten, solange der Fokus im Editor ist.
      if ((e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey && !dialoge.offen && !menues.offen && !e.defaultPrevented) {
        const kuerzel = 'Strg+' + e.key.toUpperCase();
        const eintrag = (kuerzel === 'Strg+O' || kuerzel === 'Strg+S') ? dateiEintraege().find((x) => x.kuerzel === kuerzel) : null;
        if (eintrag) {
          e.preventDefault();
          if (eintrag.aus) zeigeMeldung(eintrag.grund, false); else eintrag.tu();
          return;
        }
        if (kuerzel === 'Strg+S') { e.preventDefault(); return; }
      }
      if (sim) {
        if (!dialoge.offen && !menues.offen && !e.defaultPrevented) simTaste(e);
        return;
      }
      if (dialoge.offen || menues.offen || lesen || e.defaultPrevented) return;
      if (e.target && /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName)) return;
      // Mitten in einem Ziehen wirkt keine Bearbeitungstaste: Der nächste Zeigerschritt überschriebe sie wieder. Esc bricht das Ziehen ab.
      if (aktion) {
        if (e.key === 'Escape') { e.preventDefault(); brichAktionAb(); }
        else if (e.key.length > 1 || e.ctrlKey || e.metaKey || /^[rRyYzZaA]$/.test(e.key)) e.preventDefault();
        return;
      }
      const strg = e.ctrlKey || e.metaKey;
      const taste = e.key.toLowerCase();
      // Die Pfeiltasten verschieben nur, wenn der Fokus auf der Wurzel oder der Fläche liegt, nicht auf einem Knopf.
      const aufFlaeche = e.target === wurzel || e.target === flaeche || e.target === svg;
      if (strg && taste === 'z') { e.preventDefault(); if (e.shiftKey) wieder(); else zurueck(); }
      else if (strg && taste === 'y') { e.preventDefault(); wieder(); }
      else if (strg && taste === 'a') { e.preventDefault(); waehle(alleIds()); zeichne(); }
      else if (!strg && !e.altKey && taste === 'r') { e.preventDefault(); dreheAuswahl(); }
      else if (taste === 'delete' || taste === 'backspace') { e.preventDefault(); loescheAuswahl(); }
      else if (aufFlaeche && !strg && PFEILE[e.key]) { e.preventDefault(); schiebeAuswahl(PFEILE[e.key][0], PFEILE[e.key][1]); }
      else if (aufFlaeche && !strg && !e.altKey && taste === 'enter') {
        const id = auswahlEigenschaften();
        if (id !== null) { e.preventDefault(); oeffneEigenschaften(id); }
      }
      else if (taste === 'escape') {
        if (platzEintrag || aktion) {
          platzEintrag = null;
          if (aktion && (aktion.art === 'leitung' || aktion.art === 'rahmen')) aktion = null;
        } else {
          auswahl.leere();
        }
        status.meldung = '';
        zeichne();
      }
    });

    knoepfe.rueckgaengig.addEventListener('click', zurueck);
    knoepfe.wiederholen.addEventListener('click', wieder);
    knoepfe.drehen.addEventListener('click', dreheAuswahl);
    knoepfe.eigenschaften.addEventListener('click', () => {
      const id = auswahlEigenschaften();
      if (id !== null) oeffneEigenschaften(id);
    });
    knoepfe.loeschen.addEventListener('click', loescheAuswahl);

    // ---------------- Simulationsmodus ----------------
    /** Die Teile der Anlage, die sich bedienen lassen: Kennung eines Bauteils → Eintrag seines Betriebsmittels (alle seine Teile teilen ihn). */
    function simBedienbar(anlage, eintraege) {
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

    /** Die bedienbaren Betriebsmittel in der Reihenfolge, in der Tab und die Pfeiltasten sie durchlaufen: von links nach rechts, in einer Spalte von oben nach unten. */
    function simReihenfolge(bedienbar) {
      const lage = (id) => bauteilMitId(id) || { x: 0, y: 0 };
      const infos = Array.from(new Set(bedienbar.values()));
      infos.sort((p, q) => (lage(p.haupt).x - lage(q.haupt).x) || (lage(p.haupt).y - lage(q.haupt).y));
      return infos;
    }

    /**
     * Die Knoten, in denen ein Kurzschluss war, solange das Band ihn noch nennt: Löst ein Schutzorgan aus, ist der
     * Kurzschluss vorbei, die Anlage aber nicht ohne Folgen; die Leitungen bleiben in der Farbe des Kurzschlusses.
     */
    function simMerkeKurzschluss(a) {
      sim.kurzNetze = new Map();
      (a.kurzschlussNetze || []).forEach((potentiale, index) => { if (istKurzschlussKnoten(potentiale)) sim.kurzNetze.set(index, potentiale.slice()); });
    }

    function potentialDerLeitung(id, a) {
      const netz = sim.anlage.netze.leitung[id];
      return potentialArt(netz === undefined ? [] : a.netze[netz], netz === undefined ? null : sim.kurzNetze.get(netz) || null);
    }

    /** Der Zustand für das Symbol des Bauteils b aus der Anzeige a (siehe symbole.js). */
    function simZustand(b, a) {
      const z = {};
      const eintrag = sim.eintrag.get(b.id);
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
      const netze = Object.keys(eintrag.netze).map((k) => {
        const knoten = eintrag.netze[k];
        return a.netze[knoten] || [];
      });
      if (netze.some(istKurzschlussKnoten)) z.kurzschluss = true;
      else if (Object.keys(eintrag.netze).some((k) => sim.kurzNetze.has(eintrag.netze[k]))) z.kurzschluss = true;
      return z;
    }

    /** Rahmt das gezeichnete Bauteil für die Bedienung: Farbe der Schiene, Hinweis beim Zeigen, Platz in der Tab-Reihenfolge. */
    function simMarkiere(g, b, a) {
      if (b.typ === 'schiene' && !g.classList.contains('sp-kurzschluss')) {
        const art = potentialArt(typeof b.leiter === 'string' ? [b.leiter] : []);
        if (art.klasse) g.classList.add(art.klasse);
      }
      const info = sim.bedienbar.get(b.id);
      if (!info) return;
      g.classList.add('sp-bedienbar');
      g.appendChild(s('title', { text: bedienText(info, a) }));
      if (b.id === info.haupt) {
        const aktuell = sim.fokus !== null ? sim.fokus : sim.reihenfolge[0].haupt;
        g.setAttribute('tabindex', b.id === aktuell ? '0' : '-1');
      }
    }

    /** Die Restzeiten an den laufenden Zeitrelais als Textknoten; merkt sie für den Takt. */
    function countdownKnoten(a) {
      sim.countdown = [];
      const knoten = [];
      a.ereignisse.forEach((ev) => {
        if (typeof a.restzeiten[ev.k] !== 'number') return;
        const bmIndex = sim.anlage.an[ev.k];
        const haupt = bauteilMitId(sim.anlage.betriebsmittel[bmIndex].haupt[0]);
        if (!haupt) return;
        const k = Symbole.begrenzung(haupt);
        const n = s('text', { class: 'sp-countdown', x: (k.x1 + k.x2) / 2, y: k.y2 + 17, 'text-anchor': 'middle', text: restText(a.restzeiten[ev.k]) });
        sim.countdown.push({ k: ev.k, knoten: n });
        knoten.push(n);
      });
      return knoten;
    }

    /** Ein Takt der Uhr ohne Schritt: nur die Zahlen an den Zeitrelais ändern sich. */
    function aktualisiereCountdown() {
      const z = sim.steuerung.restzeiten();
      sim.countdown.forEach((c) => {
        if (z.rest[c.k] !== undefined) c.knoten.textContent = restText(z.rest[c.k]);
      });
    }

    /** Nach dem Zeichnen: Der Fokus gehört wieder dem Bauteil, das ihn vor dem Zeichnen hatte (die Knoten sind neu). */
    function simStelleFokusWieder() {
      if (sim.fokus === null) return;
      const n = bauteilEbene.querySelector('[data-id="' + sim.fokus + '"]');
      if (n && global.document && global.document.activeElement !== n) n.focus({ preventScroll: true });
    }

    /** Kurzschluss, Auslösungen, Diagnosen und Hinweise der Anlage im Band über der Fläche. */
    function aktualisiereSimBand() {
      const a = sim.letzte;
      if (a.ks || a.kurzschlussBleibt) sim.kurzschlussFrueher = kurzschlussKnoten(a)[0] || '';
      else if (!(a.kurzschlussAusloeser || []).length) sim.kurzschlussFrueher = null;
      let kurz = kurzschlussText(a, sim.kurzschlussFrueher);
      if (sim.steuerung.schwingt()) {
        const namen = sim.steuerung.schwingendeNamen();
        kurz = 'Die Schaltung schwingt' + (namen.length ? ': ' + namenListe(namen) + ' schalten ständig um' : '') + ' und steht still. „Zurücksetzen“ beginnt von vorn.';
      }
      simKurz.textContent = kurz;
      simKurz.classList.toggle('sp-leer', kurz === '');
      const infos = [];
      if (a.ausgeloest.length && kurz === '') infos.push('Ausgelöst: ' + namenListe(a.ausgeloest) + '. Anklicken setzt zurück.');
      a.diagnosen.forEach((d) => infos.push(d.kennzeichen + ': ' + d.text));
      a.standardZeit.forEach((k) => {
        const ev = a.ereignisse.find((e) => e.k === k);
        if (ev) infos.push(ev.kennzeichen + ': Für dieses Zeitrelais ist keine Zeit eingetragen, die Simulation rechnet mit 5 Sekunden.');
      });
      sim.anlage.hinweise.forEach((t) => infos.push(t));
      const gezeigt = infos.slice(0, MAX_HINWEISE).map((t) => h('div', { text: t }));
      if (infos.length > MAX_HINWEISE) gezeigt.push(h('div', { text: '… und ' + (infos.length - MAX_HINWEISE) + ' weitere Hinweise.' }));
      simInfo.replaceChildren(...gezeigt);

    }

    function simGeaendert(art) {
      if (!sim) return;
      if (art === 'schritt') zeichne();
      else aktualisiereCountdown();
    }

    /** Übersetzt den Plan der angezeigten Seite und beginnt die Simulation; gibt zurück, ob sie läuft (sonst steht der Grund in der Statuszeile). */
    function starteSimulation() {
      if (!mitSim) return false;
      if (sim) return true;
      const anlage = global.PlanSim.uebersetze(aufgabe, modell.schaltung());
      if (anlage.fehler.length) {
        const zeigen = anlage.fehler.slice(0, 3);
        const rest = anlage.fehler.length - zeigen.length;
        zeigeMeldung('Die Simulation startet nicht: ' + zeigen.join(' ') + (rest > 0 ? ' … und ' + rest + ' weitere Fehler.' : ''), true);
        return false;
      }
      let steuerung;
      try {
        steuerung = new global.SimSteuerung(anlage, { beiAenderung: simGeaendert });
      } catch (fehler) {
        zeigeMeldung('Die Simulation startet nicht: ' + (fehler && fehler.message ? fehler.message : fehler), true);
        return false;
      }
      aktion = null;
      platzEintrag = null;
      leistenZug = null;
      hover = null;
      schliesseMenue();
      dialoge.schliesse();
      schliessePanel(false);
      schliesseStreifenFeld(false);
      status.meldung = '';
      svg.style.cursor = '';
      pinMarke.setAttribute('display', 'none');
      const eintrag = new Map(anlage.bauteile.map((b) => [b.id, b]));
      const bedienbar = simBedienbar(anlage, eintrag);
      sim = {
        steuerung: steuerung, anlage: anlage, eintrag: eintrag, bedienbar: bedienbar, reihenfolge: simReihenfolge(bedienbar),
        halten: new Map(), zaehler: {}, fokus: null, hover: null, hinweis: '', letzte: null, countdown: [], kurzschlussFrueher: null, kurzNetze: new Map(),
      };
      if (!sim.reihenfolge.length) sim.reihenfolge.push({ haupt: '' });
      // Die gesperrte Leiste ist auch mit Tab nicht erreichbar.
      leisteRahmen.inert = true;
      zeichne();
      return true;
    }

    /** Hält die Uhr an und verwirft die Simulation, ohne neu zu zeichnen. */
    function stoppeSimulation() {
      if (!sim) return;
      const alt = sim;
      sim = null;
      alt.steuerung.stoppe();
      alt.halten.clear();
      leisteRahmen.inert = false;
      svg.style.cursor = '';
      if (global.document && wurzel.contains(global.document.activeElement) && global.document.activeElement !== wurzel) wurzel.focus({ preventScroll: true });
    }

    /** Zurück zur Bearbeitung: Plan, Auswahl, Zoom und Ausschnitt sind, wie sie waren. */
    function beendeSimulation() {
      if (!sim) return;
      stoppeSimulation();
      status.meldung = '';
      zeichne();
    }
    aufraeumer.push(stoppeSimulation);

    /** Das Betriebsmittel unter dem Zeiger, das sich bedienen lässt, sonst null. */
    function simInfoBei(e) {
      const t = trefferBei(punkt(e));
      const id = !t ? null : t.art === 'anschluss' ? t.anschluss.bauteil : (t.art === 'bauteil' || t.art === 'marke') ? t.id : null;
      return id ? sim.bedienbar.get(id) || null : null;
    }

    function simHover(e) {
      const info = e && e.pointerType !== 'touch' ? simInfoBei(e) : null;
      svg.style.cursor = info ? 'pointer' : '';
      const hinweis = info ? bedienText(info, sim.letzte) : '';
      if (hinweis === sim.hinweis && info === sim.hover) return;
      sim.hover = info;
      sim.hinweis = hinweis;
      zeichneVorschau();
      statusZeile.textContent = statusText();
    }

    function simMeldeFehler(f) {
      if (f) zeigeMeldung(f.fehler, true);
    }

    /** Ein Taster ist betätigt, solange mindestens ein Zeiger oder eine Taste ihn hält (`schluessel` nennt den Halter). */
    function simHalte(schluessel, info) {
      if (sim.halten.has(schluessel)) return;
      sim.halten.set(schluessel, info);
      sim.zaehler[info.platz] = (sim.zaehler[info.platz] || 0) + 1;
      if (sim.zaehler[info.platz] === 1) simMeldeFehler(sim.steuerung.setze('bet', info.platz, 1));
    }

    function simLasse(schluessel) {
      if (!sim || !sim.halten.has(schluessel)) return;
      const info = sim.halten.get(schluessel);
      sim.halten.delete(schluessel);
      sim.zaehler[info.platz] -= 1;
      if (sim.zaehler[info.platz] === 0) simMeldeFehler(sim.steuerung.setze('bet', info.platz, 0));
    }

    /** Ein Taster, der gehalten wird, springt zurück, sobald der Zeiger sein Betriebsmittel verlässt. */
    function simPruefeHalten(e) {
      const schluessel = 'z' + e.pointerId;
      const info = sim.halten.get(schluessel);
      const unter = simInfoBei(e);
      if (!unter || unter.bm !== info.bm) simLasse(schluessel);
    }

    function simBedienung(info) {
      sim.fokus = info.haupt;
      if (info.liste === 'bet' && info.art === 'taster') return false;
      simMeldeFehler(sim.steuerung.kippe(info.liste, info.platz));
      return true;
    }

    function simZeigerRunter(e) {
      if (status.meldung) { status.meldung = ''; aktualisiereAnzeige(); }
      const info = simInfoBei(e);
      if (!info) {
        sim.fokus = null;
        beginneSchieben(e);
        return;
      }
      if (simBedienung(info)) return;
      fange(svg, e);
      simHalte('z' + e.pointerId, info);
    }

    /** Leertaste und Enter bedienen das fokussierte Betriebsmittel, die Pfeiltasten wechseln zum nächsten oder vorigen. */
    function simTaste(e) {
      const id = e.target && e.target.getAttribute ? e.target.getAttribute('data-id') : null;
      const info = id ? sim.bedienbar.get(id) : null;
      if (!info) return;
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        if (e.repeat) return;
        if (!simBedienung(info)) simHalte('t' + info.haupt, info);
        return;
      }
      const schritte = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 };
      if (!schritte[e.key]) return;
      e.preventDefault();
      const n = sim.reihenfolge.length;
      const weiter = sim.reihenfolge[(sim.reihenfolge.indexOf(info) + schritte[e.key] + n) % n];
      sim.fokus = weiter.haupt;
      zeichne();
    }

    wurzel.addEventListener('keyup', (e) => {
      if (!sim || (e.key !== 'Enter' && e.key !== ' ')) return;
      Array.from(sim.halten.keys()).filter((k) => k.charAt(0) === 't').forEach(simLasse);
    });
    wurzel.addEventListener('focusout', (e) => {
      // Ein Zeichnen ersetzt die Knoten und nimmt dem alten den Fokus ohne Ziel; wer wirklich woanders hin wechselt, gibt die Tasten frei.
      if (!sim || !e.relatedTarget || svg.contains(e.relatedTarget)) return;
      sim.fokus = null;
      Array.from(sim.halten.keys()).filter((k) => k.charAt(0) === 't').forEach(simLasse);
    });

    if (mitSim) {
      knoepfe.simulation.addEventListener('click', () => {
        if (sim) { beendeSimulation(); return; }
        status.meldung = '';
        starteSimulation();
        aktualisiereAnzeige();
      });
      knoepfe.zuruecksetzen.addEventListener('click', () => {
        if (!sim) return;
        sim.halten.clear();
        sim.zaehler = {};
        simMeldeFehler(sim.steuerung.zuruecksetze());
      });
    }

    // ---------------- Lesemodus nachträglich einschalten ----------------
    function sperreEditor() {
      if (lesen || erstellen) return;
      lesen = true;
      satz.sperre();
      aktion = null;
      platzEintrag = null;
      leistenZug = null;
      auswahl.leere();
      status.meldung = '';
      schliesseMenue();
      dialoge.schliesse();
      schliessePanel(false);
      schliesseStreifenFeld(false);
      zeichne();
    }

    /** Baut den Editor ab: alle Hörer an Dokument und Fenster, offenes Menü und Fenster. */
    function beende() {
      abgebaut = true;
      stoppeSimulation();
      schliessePanel(false);
      schliesseStreifenFeld(false);
      aufraeumer.splice(0).forEach((aufraeumen) => aufraeumen());
      dialoge.schliesse();
    }

    // ---------------- Schnittstelle ----------------
    const seiteMitId = (id) => {
      const x = id === undefined ? eigen : findeSeite(id);
      if (!x) throw new Error('Unbekannte Seite „' + id + '“ (' + seiten.map((y) => y.id).join(', ') + ').');
      return x;
    };
    const editor = {
      aufgabe: aufgabe,
      /** Die Schaltung der eigenen Lösung (mit `id` einer anderen Seite deren Schaltung). */
      schaltung: (id) => seiteMitId(id).modell.schaltung(),
      /** Platzhalter: der Text der Schaltung der eigenen Lösung; Fingerabdruck und Auswertung kommen mit dem Prüfkern. */
      antwort: () => JSON.stringify(eigen.modell.schaltung()),
      stand: standObjekt,
      ladeStand: ladeStand,
      nurLesen: () => lesen,
      sperre: sperreEditor,
      /** Lädt eine Schaltung in die eigene Lösung (mit `id` in eine andere Seite) und zeigt sie; false mit Meldung, wenn sie abgelehnt wird. */
      lade(schaltung, id) {
        if (lesen) return false;
        const ziel = seiteMitId(id);
        const abgelehnt = ziel.modell.ladeFehler(schaltung);
        if (abgelehnt) { zeigeMeldung('Nicht geladen: ' + abgelehnt, true); return false; }
        wechsleSeite(ziel.id);
        modell.lade(schaltung);
        auswahl.leere();
        ansicht.zoom = 1;
        flaeche.scrollLeft = 0;
        flaeche.scrollTop = 0;
        geaendert();
        passeEin();
        return true;
      },
      modus(neu) {
        if (neu !== undefined) {
          if (neu !== 'bearbeiten' && neu !== 'simulation') throw new Error('Unbekannter Modus „' + neu + '“ (bearbeiten, simulation).');
          if (neu === 'simulation') {
            if (!mitSim) throw new Error('PlanEditor: Ohne kern/plan-sim.js und editor/sim-steuerung.js gibt es keine Simulation.');
            status.meldung = '';
            starteSimulation();
          } else {
            beendeSimulation();
          }
        }
        return sim ? 'simulation' : 'bearbeiten';
      },
      /** Die angezeigte Seite: 'eigen', 'muster' oder im Erstellmodus 'probe'; mit Argument umschalten. */
      seite(neu) {
        if (neu !== undefined) wechsleSeite(neu);
        return seite.id;
      },
      zoom(neu) {
        if (neu !== undefined) ansicht.setzeZoom(neu);
        return ansicht.zoom;
      },
      einpassen: () => ansicht.einpassen(false),
      /** Platzhalter: das Prüfen kommt mit dem Prüfkern; zeigt einen Hinweis und gibt null zurück. */
      pruefe() {
        zeigeMeldung('Das Prüfen gibt es noch nicht.', false);
        return null;
      },
      entwurf: () => (erstellen ? entwurf.exportiere() : null),
      veraendert: veraendert,
      zieht: () => !!aktion || !!leistenZug,
      uebernimmEntwurf: uebernimmKiEntwurf,
      meldung: (text, fehler) => zeigeMeldung(text, fehler),
      beende: beende,
    };

    zeichne();
    passeEin();
    seite.gezeigt = true;
    return editor;
  }

  global.PlanEditor = {
    starte: starte,
    standErzeugen: standErzeugen,
    standLesen: standLesen,
  };
})(typeof window !== 'undefined' ? window : globalThis);
