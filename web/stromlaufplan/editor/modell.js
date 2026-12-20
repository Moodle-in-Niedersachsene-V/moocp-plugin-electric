/*
 * Das Modell eines Stromlaufplans im Editor (global PlanModell, ohne Oberfläche): Bauteile, Leitungen und Strompfad-
 * nummern, Bearbeiten mit Rückgängig, Abfragen für Zeiger und Auswahl und das Schaltungsformat. Eine Seite des Editors
 * (EditorTeile.Seiten) hält ein PlanModell wie die Logik ein Modell: Das Modell hat `ladeFehler`, `lade`, `vergissVerlauf`,
 * `strukturSchluessel`, `schaltung` und `sperre`, dazu die Verlaufsmethoden von EditorTeile.Verlauf.
 *
 * Wird nach kern/plan-bibliothek.js, gemeinsam/editor/grund.js, verlauf.js, editor/leitungen.js und
 * editor/beschriftung.js geladen. Kern/plan-sim.js
 * ist freiwillig, soll aber im Editor geladen sein: Mit ihm gibt es genau eine Definition einer gültigen Schaltung
 * (`PlanSim.lies`) und die Netze für den Strukturschlüssel. Ohne ihn prüft `ladeFehler` nur die Listen, und der
 * Schlüssel nimmt die Geometrie statt der Netze.
 *
 * Aufbau des Modells (nicht von außen ändern; Änderungen nur über die Methoden)
 *   bauteile    [{ id, typ, x, y, dreh, bmk, anschluesse, lage, … }] in Anlegereihenfolge. Anders als in der Datei stehen
 *               dreh (0), bmk (''), anschluesse ({}) und lage ({}) immer da; weitere Felder je Typ (text, zeit, leiter,
 *               laenge) nur, wenn sie gesetzt sind. Unbekannte Felder bleiben, wie sie geladen wurden.
 *   leitungen   [{ id, punkte, … }]; eine geladene Leitung mit `von` und `nach` statt `punkte` bleibt unverändert und
 *               wird von keiner Bearbeitung angefasst (das Verlegen solcher Leitungen ist Sache des Editors beim Laden)
 *   strompfade  [{ x, nr }] wie in der Datei
 *   verlauf     EditorTeile.Verlauf; nurLesen siehe `sperre`
 *
 * Ergebnisse der Bearbeitungen: { ok, … }. `ok` ist true, wenn etwas geändert wurde. `fehler` (ein deutscher Satz für die
 * Stelle neben dem Feld) steht nur, wenn das Modell etwas ablehnt, was die Lehrkraft oder die Lernenden erfahren sollen;
 * ein stilles Nichts (nichts bewegt, Lesemodus, unbekannte Kennung) hat `ok: false` ohne `fehler`. Keine Bearbeitung wirft.
 * Jede Bearbeitung ist ein Rückgängig-Schritt. Wer eine Ziehbewegung mit vielen Zwischenschritten führt, ruft am Anfang
 * `merke()`, übergibt den Text als `von` (dann rechnet die Bearbeitung vom Anfangszustand aus und trägt nichts ein) und
 * beendet mit `verbuche(vorher)`; ist am Ende nichts anders, entsteht kein Schritt.
 *
 * Bearbeiten
 *   legeAn(typ, x, y, felder)          neues Bauteil am Rasterpunkt; { ok, id }. `felder` (freiwillig) sind Anfangswerte:
 *                                      bmk, text, zeit, anschluesse, dreh, leiter, laenge. Fällt es mit zwei Anschlüssen
 *                                      auf eine Leitung, wird diese aufgeschnitten (siehe legeAb). Das Kennzeichen vergibt
 *                                      der Editor je nach Stufe der Beschriftung (automatisch, Auswahlliste, Freitext);
 *                                      das Modell setzt von sich aus keines.
 *   verschiebe(ids, dx, dy, von)       Bauteile und Schienen um (dx, dy) Pixel (auf das Raster gerundet, innerhalb der
 *                                      Zeichenfläche gehalten). Leitungen, deren beide Enden mit den bewegten Teilen
 *                                      gehen, wandern unverändert mit; alle anderen werden mit PlanLeitungen.legeNeu neu
 *                                      verlegt. Ohne `von` wird danach auch aufgeschnitten und alles ist ein Schritt; mit
 *                                      `von` ruft der Editor beim Loslassen legeAb.
 *   legeAb(ids)                        schneidet Leitungen auf, auf denen zwei Anschlüsse der Bauteile `ids` liegen. Ohne
 *                                      eigenen Verlaufseintrag (gehört in den offenen Schritt einer Ziehbewegung, sonst
 *                                      `buche(() => modell.legeAb(ids))`). Das vordere Stück behält die Kennung, das
 *                                      hintere bekommt eine neue; fällt eines weg, behält das andere die Kennung.
 *   drehe(ids, grad)                   dreht jedes Bauteil um 90 (Vorgabe), 180 oder 270 Grad im Uhrzeigersinn um seinen
 *                                      Ursprung; Leitungen an seinen Anschlüssen werden neu verlegt. Schienen und freie
 *                                      Texte drehen sich nicht.
 *   loesche(ids)                       Bauteile und Leitungen. Mit einem Bauteil gehen die Leitungen, die an einem seiner
 *                                      Anschlüsse enden. Eine Leitung, deren Ende auf einer gelöschten Leitung oder
 *                                      Schiene lag, bleibt mit freiem Ende (docs/adr/0014-leitungen-sind-geometrie.md).
 *   beschrifte(id, felder)             ändert Felder eines Bauteils in einem Schritt: bmk, text, zeit (Zahl > 0 oder null
 *                                      zum Entfernen; nur verzögerte Spulen), anschluesse ({ schlüssel: Text }, '' entfernt),
 *                                      bei Schienen auch leiter und laenge. '' bei text entfernt den Text. Lehnt ein
 *                                      zweites Hauptsymbol unter einem Kennzeichen ab (kennzeichenFehler).
 *   verschiebeMarke(id, name, versatz, von)  setzt den Versatz [dx, dy] der Beschriftung `name` ('bmk', 'text' oder ein
 *                                      Anschlussschlüssel), absolut gegenüber dem Platz, den die Zeichnung vorsieht;
 *                                      [0, 0] oder null stellt diesen Platz wieder her.
 *   legeStrompfadAn(x, nr)             neue Strompfadnummer an der Stelle x (auf das Raster gerundet); { ok, index }.
 *                                      `nr` ist ein Text von höchstens 10 Zeichen ohne Leerraum am Rand, nicht leer.
 *   beschrifteStrompfad(index, nr)     ändert die Nummer Nr. `index` (Stelle in `strompfade`); '' entfernt sie.
 *   verschiebeStrompfad(index, x, von) setzt die Stelle x der Nummer (auf das Raster gerundet). Bei einer Nummer, die
 *                                      zu keinem Zweig mehr gehört, meldet die Formregel für Strompfade den Fehler.
 *   zieheLeitung(von, nach)            neue Leitung zwischen zwei Enden, verlegt mit PlanLeitungen.verlege; { ok, id }.
 *                                      Ein Ende ist { bauteil, key } (Anschluss), { schiene, punkt } (auf der Schiene,
 *                                      `punkt` wird auf sie projiziert), { leitung, punkt } (auf einer Leitung) oder
 *                                      { punkt } (freies Ende auf dem Raster). Die Ergebnisse von anschlussBei und
 *                                      leitungBei sind ohne Umbau solche Enden.
 *   vorschauLeitung(von, nach)         der Linienzug, den zieheLeitung mit denselben Enden legen würde, oder null; ändert
 *                                      nichts (auch im Lesemodus; für die Vorschau beim Ziehen einer Leitung)
 *   verschiebeAbschnitt(id, index, ziel, von)  verschiebt den inneren Abschnitt `index` einer Leitung quer auf die
 *                                      Koordinate von `ziel` ([x, y]); Enden anderer Leitungen auf ihm folgen (legeNeu).
 *   kennzeichenFehler(bmk, typ, ausser)  Satz, warum das Kennzeichen unter dem Typ nicht geht (schon ein anderes
 *                                      Hauptsymbol), sonst null; `ausser` ist die Kennung des Bauteils, das es bekommen
 *                                      soll. Ändert nichts, auch im Lesemodus; der Editor prüft damit schon beim Tippen.
 *   Hauptsymbole, die sich ein Kennzeichen teilen dürfen: mehrere Hand- oder Sensorbetätigungen derselben Art
 *   (PlanBibliothek.HAND_UND_SENSOR; docs/adr/0017-ein-kennzeichen-ein-betriebsmittel.md). Eine geladene Schaltung mit
 *   einem Konflikt wird nicht abgelehnt; ihn meldet PlanSim.uebersetze.
 *
 * Abfragen (x, y und `toleranz` in Pixeln der Zeichenfläche, kein Raster nötig)
 *   anschlussBei(x, y, toleranz)       { bauteil, key, punkt } des nächsten Anschlusses oder null
 *   leitungBei(x, y, toleranz)         { leitung, punkt, abschnitt } der nächsten Leitung oder null; `punkt` ist der
 *                                      Rasterpunkt der Leitung beim Zeiger, `abschnitt` die Nummer des Abschnitts (für
 *                                      verschiebeAbschnitt, soweit er innen liegt)
 *   bauteilBei(x, y, toleranz)         Kennung des Bauteils (Körper oder Schiene) oder null; bei Gleichstand das später
 *                                      angelegte, Bauteile vor Schienen
 *   imRahmen(x1, y1, x2, y2)           { bauteile, leitungen }: Bauteile, deren Körper den Rahmen berührt (eine Schiene,
 *                                      wenn ihre Linie hindurchgeht), und Leitungen, die ganz darin liegen
 *   ausdehnung()                       { x1, y1, x2, y2 } um alles, oder null bei leerem Plan
 *
 * Körper der Bauteile: Für das Treffen mit dem Zeiger und für PlanLeitungen (Leitungen laufen nicht durch das Innere
 * eines Körpers) liefert eine einzige austauschbare Funktion `koerper(bauteil) -> { x1, y1, x2, y2 } | null`. Voreinstellung
 * ist PlanModell.standardKoerper: das Rechteck um die Anschlüsse, bei Symbolen mit einer Anschlussreihe um 10 Pixel
 * (quer) beziehungsweise bis zur Symbolhöhe (Motor) verbreitert. Die Zeichnung der Symbole kann den echten Umriss
 * liefern: `new PlanModell(aufgabe, { koerper: fn })`. Liefert `fn` null, gilt der Standard. Schienen und freie Texte
 * sind für Leitungen keine Hindernisse.
 *
 * Format
 *   schaltung()          die Schaltung (docs: Architektur 1.1) als frische Kopie: Felder mit Vorgabewert (dreh 0, bmk '',
 *                        text '', leere anschluesse und lage, Versatz [0, 0]) fehlen; feste Reihenfolge der Felder (id,
 *                        typ, x, y, dreh, leiter, laenge, bmk, text, zeit, anschluesse in Reihenfolge der Bibliothek,
 *                        lage, dann unbekannte Felder in ihrer Reihenfolge) und Listen in Anlegereihenfolge
 *   lade(schaltung)      ersetzt den Inhalt, ein Rückgängig-Schritt; false im Lesemodus oder bei `ladeFehler`
 *   ladeFehler(schaltung)  die Sätze von PlanSim.lies als ein Text, null wenn die Schaltung gültig ist
 *   strukturSchluessel() Text, der sich genau ändert, wenn sich der Aufbau ändert, der Bewertung oder Anzeige betrifft:
 *                        die Netzliste (welche Anschlüsse und Schienen verbunden sind), je Bauteil Kennung, Typ,
 *                        Kennzeichen (ohne Leerraum und führendes „-“), Anschlussbezeichnungen, Zeit, Leiter einer
 *                        Schiene und das Innenleben, und die Reihenfolge der Strompfadnummern von links nach rechts.
 *                        Nicht darin: Lage, Drehung, Verlauf und Länge von Leitungen und Schienen (soweit die Netze
 *                        gleich bleiben), freie Texte und Textbauteile, Versatz der Beschriftungen.
 *
 * Kennungen: Bauteile B1, B2 …, Leitungen V1, V2 …; ein Zähler je Art über den vorhandenen Kennungen, der im Rückgängig-
 * Verlauf mitläuft. Keine Uhr, kein Zufall, kein DOM.
 */
(function (global) {
  'use strict';

  const PlanBibliothek = global.PlanBibliothek;
  const PlanLeitungen = global.PlanLeitungen;
  const PlanBeschriftung = global.PlanBeschriftung;
  const EditorTeile = global.EditorTeile;
  if (!PlanBibliothek || !PlanLeitungen || !PlanBeschriftung || !EditorTeile || !EditorTeile.Verlauf) {
    throw new Error('PlanModell: PlanBibliothek, PlanLeitungen, PlanBeschriftung und EditorTeile.Verlauf müssen vorher geladen sein.');
  }
  const kennzeichenSchluessel = PlanBeschriftung.kennzeichenSchluessel;

  const RASTER = PlanBibliothek.RASTER;
  const GRENZE = 100000;
  const STANDARD_LAENGE = 200;
  const HALBE_BREITE = 10;
  const STROMPFAD_ZEICHEN = 10;
  const BEKANNT_BAUTEIL = ['id', 'typ', 'x', 'y', 'dreh', 'leiter', 'laenge', 'bmk', 'text', 'zeit', 'anschluesse', 'lage'];
  const BEKANNT_LEITUNG = ['id', 'punkte', 'von', 'nach'];
  const BEKANNT_STROMPFAD = ['x', 'nr'];

  // ------------------------------------------------------------------
  // Hilfen
  // ------------------------------------------------------------------
  function rund(wert) {
    return Math.floor(wert / RASTER + 0.5) * RASTER;
  }

  function begrenze(wert) {
    return Math.max(-GRENZE, Math.min(GRENZE, wert));
  }

  function aufRaster(wert) {
    return begrenze(rund(wert));
  }

  function klon(wert) {
    return wert === undefined ? undefined : JSON.parse(JSON.stringify(wert));
  }

  function kopie(p) {
    return [p[0], p[1] ];
  }

  function istObjekt(v) {
    return v !== null && typeof v === 'object' && !Array.isArray(v);
  }

  function hat(objekt, schluessel) {
    return Object.prototype.hasOwnProperty.call(objekt, schluessel);
  }

  function vergleicheText(a, b) {
    return a < b ? -1 : a > b ? 1 : 0;
  }

  function gleichePunkte(a, b) {
    return a[0] === b[0] && a[1] === b[1];
  }

  function hatLinienzug(leitung) {
    return Array.isArray(leitung.punkte) && leitung.punkte.length >= 2;
  }

  function punktSchluessel(p) {
    return p[0] + ',' + p[1];
  }

  function normalisiereBauteil(b) {
    const n = klon(b);
    if (n.dreh === undefined) n.dreh = 0;
    if (n.bmk === undefined) n.bmk = '';
    if (n.anschluesse === undefined) n.anschluesse = {};
    if (n.lage === undefined) n.lage = {};
    return n;
  }

  function istSchiene(b) {
    return b.typ === 'schiene';
  }

  function istText(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    return !!e && e.rolle === 'text';
  }

  // ------------------------------------------------------------------
  // Körper
  // ------------------------------------------------------------------
  /**
   * Das Rechteck, das ein Bauteil belegt, aus seinen Anschlüssen: Hat das ungedrehte Symbol alle Anschlüsse auf einer
   * senkrechten Linie, wird es um 10 Pixel nach beiden Seiten breit; liegen sie alle auf einer waagerechten (Motor),
   * reicht der Körper eine Symbolhöhe nach unten. Dann wird mit dem Bauteil gedreht. Freie Texte bekommen ein Rechteck
   * nach ihrer Länge; Schienen haben keinen Körper (null).
   */
  function standardKoerper(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    if (!e || e.rolle === 'quelle') return null;
    if (e.rolle === 'text') {
      const laenge = typeof b.text === 'string' ? b.text.length : 0;
      return { x1: b.x, y1: b.y - 10, x2: b.x + Math.max(20, laenge * 7), y2: b.y + 4 };
    }
    if (e.anschluesse.length === 0) return null;
    let x1 = Infinity;
    let y1 = Infinity;
    let x2 = -Infinity;
    let y2 = -Infinity;
    e.anschluesse.forEach((a) => {
      x1 = Math.min(x1, a.x);
      y1 = Math.min(y1, a.y);
      x2 = Math.max(x2, a.x);
      y2 = Math.max(y2, a.y);
    });
    if (x1 === x2) {
      x1 -= HALBE_BREITE;
      x2 += HALBE_BREITE;
    }
    if (y1 === y2) y2 += PlanBibliothek.ANSCHLUSS_HOEHE;
    const ecken = [
      PlanBibliothek.drehe(x1, y1, b.dreh),
      PlanBibliothek.drehe(x2, y2, b.dreh),
    ];
    return {
      x1: b.x + Math.min(ecken[0].x, ecken[1].x),
      y1: b.y + Math.min(ecken[0].y, ecken[1].y),
      x2: b.x + Math.max(ecken[0].x, ecken[1].x),
      y2: b.y + Math.max(ecken[0].y, ecken[1].y),
    };
  }

  function abstandZumRechteck(x, y, k) {
    const dx = Math.max(k.x1 - x, 0, x - k.x2);
    const dy = Math.max(k.y1 - y, 0, y - k.y2);
    return Math.sqrt(dx * dx + dy * dy);
  }

  function abstandZurStrecke(x, y, a, b) {
    const qx = Math.max(Math.min(a[0], b[0]), Math.min(Math.max(a[0], b[0]), x));
    const qy = Math.max(Math.min(a[1], b[1]), Math.min(Math.max(a[1], b[1]), y));
    return Math.sqrt((qx - x) * (qx - x) + (qy - y) * (qy - y));
  }

  function abstandZumLinienzug(x, y, punkte) {
    let bester = Infinity;
    let abschnitt = -1;
    for (let i = 1; i < punkte.length; i++) {
      const d = abstandZurStrecke(x, y, punkte[i - 1], punkte[i]);
      if (d < bester) {
        bester = d;
        abschnitt = i - 1;
      }
    }
    return { abstand: bester, abschnitt: abschnitt };
  }

  function ueberlappenRechtecke(a, b) {
    return a.x1 <= b.x2 && b.x1 <= a.x2 && a.y1 <= b.y2 && b.y1 <= a.y2;
  }

  // ------------------------------------------------------------------
  // Ausgabe der Schaltung
  // ------------------------------------------------------------------
  function geordneteSchluessel(objekt, zuerst) {
    const aus = zuerst.filter((k) => hat(objekt, k));
    Object.keys(objekt).forEach((k) => {
      if (aus.indexOf(k) < 0) aus.push(k);
    });
    return aus;
  }

  function ausgabeBauteil(b) {
    const e = PlanBibliothek.eintrag(b.typ);
    const schluessel = e ? e.anschluesse.map((a) => a.key) : [];
    const o = { id: b.id, typ: b.typ, x: b.x, y: b.y };
    if (b.dreh) o.dreh = b.dreh;
    if (b.leiter !== undefined) o.leiter = b.leiter;
    if (b.laenge !== undefined) o.laenge = b.laenge;
    if (typeof b.bmk === 'string' && b.bmk !== '') o.bmk = b.bmk;
    if (b.text !== undefined && b.text !== '') o.text = b.text;
    if (b.zeit !== undefined) o.zeit = b.zeit;
    const anschluesse = {};
    let anzahl = 0;
    geordneteSchluessel(b.anschluesse || {}, schluessel).forEach((k) => {
      if (b.anschluesse[k] !== '') {
        anschluesse[k] = b.anschluesse[k];
        anzahl++;
      }
    });
    if (anzahl > 0) o.anschluesse = anschluesse;
    const lage = {};
    let versetzt = 0;
    geordneteSchluessel(b.lage || {}, ['bmk', 'text'].concat(schluessel)).forEach((k) => {
      const v = b.lage[k];
      if (Array.isArray(v) && v.length === 2 && v[0] === 0 && v[1] === 0) return;
      lage[k] = klon(v);
      versetzt++;
    });
    if (versetzt > 0) o.lage = lage;
    Object.keys(b).forEach((k) => {
      if (BEKANNT_BAUTEIL.indexOf(k) < 0) o[k] = klon(b[k]);
    });
    return o;
  }

  function ausgabeMit(roh, bekannt) {
    const o = {};
    bekannt.forEach((k) => {
      if (hat(roh, k)) o[k] = klon(roh[k]);
    });
    Object.keys(roh).forEach((k) => {
      if (bekannt.indexOf(k) < 0) o[k] = klon(roh[k]);
    });
    return o;
  }

  // ------------------------------------------------------------------
  // Das Modell
  // ------------------------------------------------------------------
  class PlanModell {
    constructor(aufgabe, optionen) {
      const o = optionen || {};
      this.aufgabe = aufgabe;
      this._koerperFunktion = typeof o.koerper === 'function' ? o.koerper : null;
      this.bauteile = [];
      this.leitungen = [];
      this.strompfade = [];
      this.zaehlerB = 0;
      this.zaehlerV = 0;
      this.verlauf = new EditorTeile.Verlauf(
        () => this.momentaufnahme(),
        (text) => this.stelleWieder(text),
      );
      this.nurLesen = false;
    }

    /** Sperrt das Modell für immer gegen Änderungen; Abfragen und Simulation gehen weiter. */
    sperre() {
      this.nurLesen = true;
    }

    // ---------------- Verlauf ----------------
    momentaufnahme() {
      return JSON.stringify({ b: this.bauteile, l: this.leitungen, s: this.strompfade, z: [this.zaehlerB, this.zaehlerV] });
    }

    stelleWieder(text) {
      const d = JSON.parse(text);
      this.bauteile = d.b;
      this.leitungen = d.l;
      this.strompfade = d.s;
      this.zaehlerB = d.z[0];
      this.zaehlerV = d.z[1];
    }

    merke() {
      return this.verlauf.merke();
    }

    verbuche(vorher) {
      return this.verlauf.verbuche(vorher);
    }

    buche(aenderung) {
      return this.verlauf.buche(aenderung);
    }

    vergissVerlauf() {
      this.verlauf.vergiss();
    }

    kannRueckgaengig() {
      return this.verlauf.kannRueckgaengig();
    }

    kannWiederholen() {
      return this.verlauf.kannWiederholen();
    }

    rueckgaengig() {
      return !this.nurLesen && this.verlauf.rueckgaengig();
    }

    wiederholen() {
      return !this.nurLesen && this.verlauf.wiederholen();
    }

    /** Führt eine Bearbeitung aus: mit `von` (Text von merke) vom Anfangszustand aus ohne Eintrag, sonst als ein Schritt. */
    _bearbeite(von, aenderung) {
      if (typeof von === 'string') {
        this.stelleWieder(von);
        return aenderung();
      }
      return this.verlauf.buche(aenderung);
    }

    // ---------------- Kennungen und Suche ----------------
    _bauteil(id) {
      return this.bauteile.find((b) => b.id === id) || null;
    }

    _leitung(id) {
      return this.leitungen.find((l) => l.id === id) || null;
    }

    _kennungVergeben(id) {
      return this._bauteil(id) !== null || this._leitung(id) !== null;
    }

    _neueId(art) {
      for (;;) {
        const id = art === 'B' ? 'B' + ++this.zaehlerB : 'V' + ++this.zaehlerV;
        if (!this._kennungVergeben(id)) return id;
      }
    }

    /** Die Kennungen aus `ids`, die ein Bauteil bezeichnen, in der Reihenfolge der Bauteile. */
    _bauteilKennungen(ids) {
      const liste = typeof ids === 'string' ? [ids] : Array.isArray(ids) ? ids : [];
      return this.bauteile.filter((b) => liste.indexOf(b.id) >= 0).map((b) => b.id);
    }

    // ---------------- Körper ----------------
    _koerper(b) {
      const eigener = this._koerperFunktion ? this._koerperFunktion(b) : null;
      return eigener || standardKoerper(b);
    }

    /** Die Körper, die Leitungen nicht durchqueren dürfen. */
    _hindernisse() {
      const aus = [];
      this.bauteile.forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        if (!e || e.rolle === 'text' || e.rolle === 'quelle') return;
        const k = this._koerper(b);
        if (k) aus.push(k);
      });
      return aus;
    }

    // ---------------- Kennzeichen ----------------
    kennzeichenFehler(bmk, typ, ausser) {
      const schluessel = kennzeichenSchluessel(bmk);
      const e = PlanBibliothek.eintrag(typ);
      if (schluessel === '' || !e || !e.antrieb) return null;
      for (let i = 0; i < this.bauteile.length; i++) {
        const o = this.bauteile[i];
        if (o.id === ausser || kennzeichenSchluessel(o.bmk) !== schluessel) continue;
        const f = PlanBibliothek.eintrag(o.typ);
        if (!f || !f.antrieb) continue;
        if (f.antrieb === e.antrieb && PlanBibliothek.HAND_UND_SENSOR.indexOf(e.antrieb) >= 0) continue;
        return (
          'Das Kennzeichen „' + schluessel + '“ gehört schon zu „' + f.name + '“ (' + o.id + '); unter einem Kennzeichen ' +
          'kann es nur ein Bauteil mit eigenem Antrieb geben, nur mehrere Kontakte desselben Tasters, Schalters oder ' +
          'Sensors sind erlaubt.'
        );
      }
      return null;
    }

    // ---------------- Felder ----------------
    /** Setzt `felder` auf das Bauteil `b` (eine Kopie); gibt den Satz zurück, warum es nicht geht, sonst null. */
    _wendeFelderAn(b, felder) {
      const e = PlanBibliothek.eintrag(b.typ);
      const f = felder || {};
      if (f.bmk !== undefined) {
        if (typeof f.bmk !== 'string') return 'Das Kennzeichen muss ein Text sein.';
        b.bmk = f.bmk;
      }
      if (f.text !== undefined) {
        if (typeof f.text !== 'string') return 'Der Text muss ein Text sein.';
        if (f.text === '') delete b.text;
        else b.text = f.text;
      }
      if (f.zeit !== undefined) {
        if (f.zeit === null) delete b.zeit;
        else {
          if (!e || e.rolle !== 'spule' || e.verzoegerung === null) return 'Eine Zeit gibt es nur bei einer verzögerten Spule.';
          if (typeof f.zeit !== 'number' || !isFinite(f.zeit) || f.zeit <= 0) return 'Die Zeit muss eine Zahl größer als 0 sein.';
          b.zeit = f.zeit;
        }
      }
      if (f.anschluesse !== undefined) {
        if (!istObjekt(f.anschluesse)) return 'Die Anschlussbezeichnungen müssen als Anschluss und Bezeichnung angegeben werden.';
        const schluessel = Object.keys(f.anschluesse);
        for (let i = 0; i < schluessel.length; i++) {
          const k = schluessel[i];
          const wert = f.anschluesse[k];
          if (!e || !e.anschluesse.some((a) => a.key === k)) return 'Dieses Bauteil hat keinen Anschluss „' + k + '“.';
          if (typeof wert !== 'string') return 'Jede Anschlussbezeichnung muss ein Text sein.';
          if (wert === '') delete b.anschluesse[k];
          else b.anschluesse[k] = wert;
        }
      }
      if (f.leiter !== undefined || f.laenge !== undefined) {
        if (!e || e.typ !== 'schiene') return 'Leiter und Länge gibt es nur bei einer Schiene.';
        if (f.leiter !== undefined) {
          if (PlanBibliothek.LEITER.indexOf(f.leiter) < 0) return 'Der Leiter muss L1, L2, L3, N oder PE sein.';
          b.leiter = f.leiter;
        }
        if (f.laenge !== undefined) {
          if (typeof f.laenge !== 'number' || !isFinite(f.laenge) || f.laenge <= 0) return 'Die Länge muss eine Zahl größer als 0 sein.';
          b.laenge = Math.max(RASTER, Math.min(GRENZE - Math.max(b.x, 0), rund(f.laenge)));
        }
      }
      return null;
    }

    // ---------------- Bearbeiten ----------------
    legeAn(typ, x, y, felder) {
      if (this.nurLesen) return { ok: false };
      const e = PlanBibliothek.eintrag(typ);
      if (!e) return { ok: false, fehler: 'Den Bauteiltyp „' + typ + '“ gibt es nicht.' };
      if (typeof x !== 'number' || typeof y !== 'number' || !isFinite(x) || !isFinite(y)) return { ok: false };
      const f = felder || {};
      const b = { id: '', typ: typ, x: aufRaster(x), y: aufRaster(y), dreh: 0, bmk: '', anschluesse: {}, lage: {} };
      if (e.typ === 'schiene') {
        b.leiter = 'L1';
        b.laenge = STANDARD_LAENGE;
      }
      if (f.dreh !== undefined) {
        if (PlanBibliothek.DREHUNGEN.indexOf(f.dreh) < 0) return { ok: false, fehler: 'Die Drehung muss 0, 90, 180 oder 270 Grad betragen.' };
        if (f.dreh !== 0 && (e.typ === 'schiene' || e.rolle === 'text')) {
          return { ok: false, fehler: 'Dieses Bauteil lässt sich nicht drehen.' };
        }
        b.dreh = f.dreh;
      }
      const fehler = this._wendeFelderAn(b, f);
      if (fehler) return { ok: false, fehler: fehler };
      if (e.typ === 'schiene') b.x = Math.min(b.x, GRENZE - b.laenge);
      const konflikt = this.kennzeichenFehler(b.bmk, typ, null);
      if (konflikt) return { ok: false, fehler: konflikt };
      return this.verlauf.buche(() => {
        b.id = this._neueId('B');
        this.bauteile.push(b);
        this._schneide([b.id]);
        return { ok: true, id: b.id };
      });
    }

    verschiebe(ids, dx, dy, von) {
      if (this.nurLesen) return { ok: false };
      if (typeof dx !== 'number' || typeof dy !== 'number' || !isFinite(dx) || !isFinite(dy)) return { ok: false };
      return this._bearbeite(von, () => {
        const kennungen = this._bauteilKennungen(ids);
        if (kennungen.length === 0) return { ok: false };
        const geaendert = this._verschiebeUm(kennungen, rund(dx), rund(dy));
        if (geaendert && typeof von !== 'string') this._schneide(kennungen);
        return { ok: geaendert };
      });
    }

    legeAb(ids) {
      if (this.nurLesen) return { ok: false };
      return { ok: this._schneide(this._bauteilKennungen(ids)) };
    }

    drehe(ids, grad) {
      if (this.nurLesen) return { ok: false };
      const winkel = grad === undefined ? 90 : grad;
      if (winkel !== 90 && winkel !== 180 && winkel !== 270) return { ok: false };
      return this._bearbeite(null, () => {
        const kennungen = this._bauteilKennungen(ids).filter((id) => {
          const b = this._bauteil(id);
          const e = PlanBibliothek.eintrag(b.typ);
          return e && e.rolle !== 'quelle' && e.anschluesse.length > 0;
        });
        if (kennungen.length === 0) return { ok: false };
        const anschluesse = [];
        const neueDrehung = {};
        let ausserhalb = false;
        kennungen.forEach((id) => {
          const b = this._bauteil(id);
          const alt = PlanBibliothek.anschlussLagen(b);
          const dreh = (b.dreh + winkel) % 360;
          const neu = PlanBibliothek.anschlussLagen(Object.assign({}, b, { dreh: dreh }));
          neueDrehung[id] = dreh;
          alt.forEach((a, i) => {
            if (Math.abs(neu[i].x) > GRENZE || Math.abs(neu[i].y) > GRENZE) ausserhalb = true;
            anschluesse.push({ alt: [a.x, a.y], neu: [neu[i].x, neu[i].y] });
          });
        });
        if (ausserhalb) return { ok: false, fehler: 'Das Bauteil läge nach dem Drehen außerhalb der Zeichenfläche.' };
        kennungen.forEach((id) => {
          this._bauteil(id).dreh = neueDrehung[id];
        });
        this._legeNeu({ anschluesse: anschluesse, schienen: [] }, new Map());
        return { ok: true };
      });
    }

    loesche(ids) {
      if (this.nurLesen) return { ok: false };
      const liste = typeof ids === 'string' ? [ids] : Array.isArray(ids) ? ids : [];
      return this._bearbeite(null, () => {
        const bauteilWeg = this.bauteile.filter((b) => liste.indexOf(b.id) >= 0);
        const leitungWeg = this.leitungen.filter((l) => liste.indexOf(l.id) >= 0);
        if (bauteilWeg.length === 0 && leitungWeg.length === 0) return { ok: false };
        const anschlussPunkte = {};
        bauteilWeg.forEach((b) => {
          const e = PlanBibliothek.eintrag(b.typ);
          if (!e || e.anschluesse.length === 0) return;
          PlanBibliothek.anschlussLagen(b).forEach((a) => {
            anschlussPunkte[punktSchluessel([a.x, a.y])] = true;
          });
        });
        const amBauteil = (l) =>
          hatLinienzug(l) &&
          (anschlussPunkte[punktSchluessel(l.punkte[0])] === true ||
            anschlussPunkte[punktSchluessel(l.punkte[l.punkte.length - 1])] === true);
        this.leitungen = this.leitungen.filter((l) => liste.indexOf(l.id) < 0 && !amBauteil(l));
        this.bauteile = this.bauteile.filter((b) => liste.indexOf(b.id) < 0);
        return { ok: true };
      });
    }

    beschrifte(id, felder) {
      if (this.nurLesen) return { ok: false };
      if (!istObjekt(felder)) return { ok: false };
      const vorhanden = this._bauteil(id);
      if (!vorhanden) return { ok: false };
      const b = klon(vorhanden);
      const fehler = this._wendeFelderAn(b, felder);
      if (fehler) return { ok: false, fehler: fehler };
      if (b.bmk !== vorhanden.bmk) {
        const konflikt = this.kennzeichenFehler(b.bmk, b.typ, id);
        if (konflikt) return { ok: false, fehler: konflikt };
      }
      if (JSON.stringify(b) === JSON.stringify(vorhanden)) return { ok: false };
      return this._bearbeite(null, () => {
        this.bauteile[this.bauteile.indexOf(this._bauteil(id))] = b;
        return { ok: true };
      });
    }

    verschiebeMarke(id, name, versatz, von) {
      if (this.nurLesen) return { ok: false };
      return this._bearbeite(von, () => {
        const b = this._bauteil(id);
        if (!b || typeof name !== 'string') return { ok: false };
        const e = PlanBibliothek.eintrag(b.typ);
        const bekannt = name === 'bmk' || name === 'text' || e.anschluesse.some((a) => a.key === name);
        if (!bekannt) return { ok: false };
        const lage = b.lage || {};
        let neu = null;
        if (Array.isArray(versatz) && versatz.length === 2 && isFinite(versatz[0]) && isFinite(versatz[1])) {
          neu = [Math.round(versatz[0]), Math.round(versatz[1])];
          if (neu[0] === 0 && neu[1] === 0) neu = null;
        }
        const alt = hat(lage, name) ? lage[name] : null;
        if (neu === null && alt === null) return { ok: false };
        if (neu !== null && alt !== null && alt[0] === neu[0] && alt[1] === neu[1]) return { ok: false };
        if (neu === null) delete lage[name];
        else lage[name] = neu;
        b.lage = lage;
        return { ok: true };
      });
    }

    zieheLeitung(von, nach) {
      if (this.nurLesen) return { ok: false };
      const a = this._ende(von);
      if (a.fehler) return { ok: false, fehler: a.fehler };
      const z = this._ende(nach);
      if (z.fehler) return { ok: false, fehler: z.fehler };
      if (gleichePunkte(a.punkt, z.punkt)) return { ok: false };
      return this._bearbeite(null, () => {
        const weg = this._weg(a.punkt, z.punkt);
        if (weg === null) return { ok: false };
        const id = this._neueId('V');
        this.leitungen.push({ id: id, punkte: weg });
        return { ok: true, id: id };
      });
    }

    /** Der Linienzug, den zieheLeitung(von, nach) legen würde, ohne etwas zu ändern; null, wenn es keinen gäbe. */
    vorschauLeitung(von, nach) {
      const a = this._ende(von);
      const z = this._ende(nach);
      if (a.fehler || z.fehler || gleichePunkte(a.punkt, z.punkt)) return null;
      return this._weg(a.punkt, z.punkt);
    }

    _weg(von, nach) {
      const fremde = this.leitungen.filter(hatLinienzug).map((l) => l.punkte);
      return PlanLeitungen.verlege(von, nach, { koerper: this._hindernisse(), leitungen: fremde });
    }

    verschiebeAbschnitt(id, index, ziel, von) {
      if (this.nurLesen) return { ok: false };
      if (!Array.isArray(ziel) || ziel.length !== 2 || !isFinite(ziel[0]) || !isFinite(ziel[1])) return { ok: false };
      return this._bearbeite(von, () => {
        const l = this._leitung(id);
        if (!l || !hatLinienzug(l)) return { ok: false };
        const neu = PlanLeitungen.verschiebeAbschnitt(l.punkte, index, [begrenze(ziel[0]), begrenze(ziel[1])]);
        if (neu === null || JSON.stringify(neu) === JSON.stringify(l.punkte)) return { ok: false };
        const fest = new Map();
        fest.set(this.leitungen.indexOf(l), Object.assign({}, l, { punkte: neu }));
        this._legeNeu({ anschluesse: [], schienen: [{ alt: l.punkte, neu: neu }] }, fest);
        return { ok: true };
      });
    }

    // ---------------- Strompfadnummern ----------------
    /** Der Text der Nummer, wie er gespeichert wird; { fehler }, wenn sie so nicht geht. */
    _strompfadText(nr) {
      const text = typeof nr === 'string' ? nr.trim() : '';
      if (text.length > STROMPFAD_ZEICHEN) return { fehler: 'Die Strompfadnummer darf höchstens ' + STROMPFAD_ZEICHEN + ' Zeichen lang sein.' };
      return { text: text };
    }

    legeStrompfadAn(x, nr) {
      if (this.nurLesen) return { ok: false };
      if (typeof x !== 'number' || !isFinite(x)) return { ok: false };
      const n = this._strompfadText(nr);
      if (n.fehler) return { ok: false, fehler: n.fehler };
      if (n.text === '') return { ok: false, fehler: 'Die Strompfadnummer darf nicht leer sein.' };
      return this.verlauf.buche(() => {
        this.strompfade.push({ x: aufRaster(x), nr: n.text });
        return { ok: true, index: this.strompfade.length - 1 };
      });
    }

    beschrifteStrompfad(index, nr) {
      if (this.nurLesen) return { ok: false };
      if (!Number.isInteger(index) || index < 0 || index >= this.strompfade.length) return { ok: false };
      const n = this._strompfadText(nr);
      if (n.fehler) return { ok: false, fehler: n.fehler };
      if (n.text === String(this.strompfade[index].nr)) return { ok: false };
      return this._bearbeite(null, () => {
        if (n.text === '') this.strompfade.splice(index, 1);
        else this.strompfade[index].nr = n.text;
        return { ok: true };
      });
    }

    verschiebeStrompfad(index, x, von) {
      if (this.nurLesen) return { ok: false };
      if (typeof x !== 'number' || !isFinite(x)) return { ok: false };
      return this._bearbeite(von, () => {
        if (!Number.isInteger(index) || index < 0 || index >= this.strompfade.length) return { ok: false };
        const neu = aufRaster(x);
        if (this.strompfade[index].x === neu) return { ok: false };
        this.strompfade[index].x = neu;
        return { ok: true };
      });
    }

    // ---------------- Bearbeiten: Bausteine ----------------
    /** Löst ein Ende von zieheLeitung auf: { punkt } oder { fehler }. */
    _ende(ende) {
      if (!istObjekt(ende)) return { fehler: 'Das Ende der Leitung ist nicht lesbar.' };
      const frei = Array.isArray(ende.punkt) && ende.punkt.length === 2 && isFinite(ende.punkt[0]) && isFinite(ende.punkt[1]);
      if (ende.bauteil !== undefined) {
        const b = this._bauteil(ende.bauteil);
        const lage = b && PlanBibliothek.eintrag(b.typ) ? PlanBibliothek.anschlussLagen(b).find((a) => a.key === ende.key) : null;
        if (!lage) return { fehler: 'Den Anschluss „' + ende.bauteil + '.' + ende.key + '“ gibt es nicht.' };
        return { punkt: [lage.x, lage.y] };
      }
      if (ende.schiene !== undefined) {
        const b = this._bauteil(ende.schiene);
        if (!b || !istSchiene(b)) return { fehler: 'Die Schiene „' + ende.schiene + '“ gibt es nicht.' };
        if (!frei) return { fehler: 'Das Ende auf der Schiene braucht einen Punkt.' };
        return { punkt: PlanLeitungen.projiziere(ende.punkt, PlanBibliothek.schienenLinie(b)) };
      }
      if (ende.leitung !== undefined) {
        const l = this._leitung(ende.leitung);
        if (!l || !hatLinienzug(l)) return { fehler: 'Die Leitung „' + ende.leitung + '“ gibt es nicht.' };
        if (!frei) return { fehler: 'Das Ende auf der Leitung braucht einen Punkt.' };
        return { punkt: PlanLeitungen.projiziere(ende.punkt, l.punkte) };
      }
      if (!frei) return { fehler: 'Das Ende der Leitung ist nicht lesbar.' };
      return { punkt: [aufRaster(ende.punkt[0]), aufRaster(ende.punkt[1])] };
    }

    /**
     * Verlegt die Leitungen nach `bewegung` (PlanLeitungen.legeNeu) neu und entfernt, die dabei zu einem Punkt werden.
     * `fest` (Map: Platz → fertige Leitung) sind Leitungen, die schon ihre neue Gestalt haben und nicht neu verlegt werden.
     */
    _legeNeu(bewegung, fest) {
      const rest = [];
      const plaetze = [];
      this.leitungen.forEach((l, i) => {
        if (fest.has(i)) return;
        rest.push(l);
        plaetze.push(i);
      });
      const neu = PlanLeitungen.legeNeu(rest, bewegung, this._hindernisse());
      const aus = this.leitungen.map((l, i) => (fest.has(i) ? fest.get(i) : null));
      plaetze.forEach((platz, k) => {
        aus[platz] = neu[k];
      });
      this.leitungen = aus.filter((l) => !Array.isArray(l.punkte) || l.punkte.length >= 2);
    }

    /** Verschiebt die Bauteile `kennungen` um (dx, dy); gibt zurück, ob sich etwas bewegt hat. */
    _verschiebeUm(kennungen, dx0, dy0) {
      const bewegt = kennungen.map((id) => this._bauteil(id));
      const anschluesse = [];
      const alteAnschluesse = {};
      const schienen = [];
      let minX = Infinity;
      let minY = Infinity;
      let maxX = -Infinity;
      let maxY = -Infinity;
      const merkeGrenze = (x, y) => {
        minX = Math.min(minX, x);
        maxX = Math.max(maxX, x);
        minY = Math.min(minY, y);
        maxY = Math.max(maxY, y);
      };
      bewegt.forEach((b) => {
        merkeGrenze(b.x, b.y);
        const e = PlanBibliothek.eintrag(b.typ);
        if (istSchiene(b)) {
          const linie = PlanBibliothek.schienenLinie(b);
          merkeGrenze(linie.x2, linie.y2);
          schienen.push({ alt: linie, neu: null });
        } else if (e && e.anschluesse.length > 0) {
          PlanBibliothek.anschlussLagen(b).forEach((a) => {
            merkeGrenze(a.x, a.y);
            alteAnschluesse[punktSchluessel([a.x, a.y])] = true;
            anschluesse.push({ alt: [a.x, a.y], neu: null });
          });
        }
      });

      // Leitungen, deren beide Enden mit den bewegten Teilen gehen, wandern unverändert mit (auch eine Kette davon).
      const mitgefuehrt = [];
      const geht = (p) =>
        alteAnschluesse[punktSchluessel(p)] === true ||
        schienen.some((s) => PlanLeitungen.liegtAuf(p, s.alt)) ||
        mitgefuehrt.some((m) => PlanLeitungen.liegtAuf(p, m.alt));
      let gewachsen = true;
      while (gewachsen) {
        gewachsen = false;
        this.leitungen.forEach((l, i) => {
          if (!hatLinienzug(l) || mitgefuehrt.some((m) => m.platz === i)) return;
          if (geht(l.punkte[0]) && geht(l.punkte[l.punkte.length - 1])) {
            mitgefuehrt.push({ platz: i, alt: l.punkte.map(kopie), neu: null });
            gewachsen = true;
          }
        });
      }
      mitgefuehrt.forEach((m) => m.alt.forEach((p) => merkeGrenze(p[0], p[1])));

      const dx = Math.max(-GRENZE - minX, Math.min(GRENZE - maxX, dx0));
      const dy = Math.max(-GRENZE - minY, Math.min(GRENZE - maxY, dy0));
      if (dx === 0 && dy === 0) return false;

      bewegt.forEach((b) => {
        b.x += dx;
        b.y += dy;
      });
      anschluesse.forEach((a) => {
        a.neu = [a.alt[0] + dx, a.alt[1] + dy];
      });
      schienen.forEach((s) => {
        s.neu = { x1: s.alt.x1 + dx, y1: s.alt.y1 + dy, x2: s.alt.x2 + dx, y2: s.alt.y2 + dy };
      });
      const fest = new Map();
      mitgefuehrt.forEach((m) => {
        m.neu = m.alt.map((p) => [p[0] + dx, p[1] + dy]);
        fest.set(m.platz, Object.assign({}, this.leitungen[m.platz], { punkte: m.neu }));
      });
      this._legeNeu({ anschluesse: anschluesse, schienen: schienen.concat(mitgefuehrt) }, fest);
      return true;
    }

    /** Schneidet Leitungen auf, auf denen zwei Anschlüsse eines der Bauteile liegen; gibt zurück, ob etwas geschnitten wurde. */
    _schneide(kennungen) {
      let geschnitten = false;
      kennungen.forEach((id) => {
        const b = this._bauteil(id);
        const e = b ? PlanBibliothek.eintrag(b.typ) : null;
        if (!e || e.rolle === 'quelle' || e.anschluesse.length === 0) return;
        const lagen = PlanBibliothek.anschlussLagen(b).map((a) => [a.x, a.y]);
        this.leitungen.slice().forEach((l) => {
          if (!hatLinienzug(l)) return;
          const r = PlanLeitungen.schneideLeitung(l.punkte, lagen);
          if (r === null) return;
          geschnitten = true;
          const stuecke = [r.vorn, r.hinten].filter((z) => z !== null);
          const ersatz = stuecke.map((zug, i) => {
            const rest = Object.assign({}, l, { punkte: zug });
            if (i > 0) rest.id = this._neueId('V');
            return rest;
          });
          this.leitungen.splice.apply(this.leitungen, [this.leitungen.indexOf(l), 1].concat(ersatz));
        });
      });
      return geschnitten;
    }

    // ---------------- Abfragen ----------------
    anschlussBei(x, y, toleranz) {
      const grenze = toleranz || 0;
      let beste = null;
      let abstand = Infinity;
      this.bauteile.forEach((b) => {
        const e = PlanBibliothek.eintrag(b.typ);
        if (!e || e.anschluesse.length === 0) return;
        PlanBibliothek.anschlussLagen(b).forEach((a) => {
          const d = Math.sqrt((a.x - x) * (a.x - x) + (a.y - y) * (a.y - y));
          if (d <= grenze && d < abstand) {
            abstand = d;
            beste = { bauteil: b.id, key: a.key, punkt: [a.x, a.y] };
          }
        });
      });
      return beste;
    }

    leitungBei(x, y, toleranz) {
      const grenze = toleranz || 0;
      let beste = null;
      let abstand = Infinity;
      this.leitungen.forEach((l) => {
        if (!hatLinienzug(l)) return;
        const r = abstandZumLinienzug(x, y, l.punkte);
        if (r.abstand <= grenze && r.abstand < abstand) {
          abstand = r.abstand;
          beste = { leitung: l.id, punkt: PlanLeitungen.projiziere([x, y], l.punkte), abschnitt: r.abschnitt };
        }
      });
      return beste;
    }

    bauteilBei(x, y, toleranz) {
      const grenze = toleranz || 0;
      let beste = null;
      let abstand = Infinity;
      this.bauteile.forEach((b) => {
        let d;
        if (istSchiene(b)) {
          const linie = PlanBibliothek.schienenLinie(b);
          d = abstandZurStrecke(x, y, [linie.x1, linie.y1], [linie.x2, linie.y2]) + 0.5;
        } else {
          const k = this._koerper(b);
          if (!k) return;
          d = abstandZumRechteck(x, y, k);
        }
        if (d <= grenze + 0.5 && d <= abstand) {
          abstand = d;
          beste = b.id;
        }
      });
      return beste;
    }

    imRahmen(x1, y1, x2, y2) {
      const r = { x1: Math.min(x1, x2), y1: Math.min(y1, y2), x2: Math.max(x1, x2), y2: Math.max(y1, y2) };
      const bauteile = [];
      this.bauteile.forEach((b) => {
        if (istSchiene(b)) {
          const l = PlanBibliothek.schienenLinie(b);
          if (ueberlappenRechtecke(r, { x1: l.x1, y1: l.y1, x2: l.x2, y2: l.y2 })) bauteile.push(b.id);
          return;
        }
        const k = this._koerper(b);
        if (k && ueberlappenRechtecke(r, k)) bauteile.push(b.id);
      });
      const leitungen = [];
      this.leitungen.forEach((l) => {
        if (!hatLinienzug(l)) return;
        if (l.punkte.every((p) => p[0] >= r.x1 && p[0] <= r.x2 && p[1] >= r.y1 && p[1] <= r.y2)) leitungen.push(l.id);
      });
      return { bauteile: bauteile, leitungen: leitungen };
    }

    ausdehnung() {
      let a = null;
      const nimm = (x1, y1, x2, y2) => {
        if (a === null) a = { x1: x1, y1: y1, x2: x2, y2: y2 };
        else a = { x1: Math.min(a.x1, x1), y1: Math.min(a.y1, y1), x2: Math.max(a.x2, x2), y2: Math.max(a.y2, y2) };
      };
      this.bauteile.forEach((b) => {
        if (istSchiene(b)) {
          const l = PlanBibliothek.schienenLinie(b);
          nimm(l.x1, l.y1, l.x2, l.y2);
          return;
        }
        const k = this._koerper(b);
        if (k) nimm(k.x1, k.y1, k.x2, k.y2);
        else nimm(b.x, b.y, b.x, b.y);
      });
      this.leitungen.forEach((l) => {
        if (!hatLinienzug(l)) return;
        l.punkte.forEach((p) => nimm(p[0], p[1], p[0], p[1]));
      });
      return a;
    }

    // ---------------- Format ----------------
    schaltung() {
      const s = {
        bauteile: this.bauteile.map(ausgabeBauteil),
        leitungen: this.leitungen.map((l) => ausgabeMit(l, BEKANNT_LEITUNG)),
      };
      if (this.strompfade.length > 0) s.strompfade = this.strompfade.map((p) => ausgabeMit(p, BEKANNT_STROMPFAD));
      return s;
    }

    ladeFehler(schaltung) {
      const sim = global.PlanSim;
      if (sim) {
        const fehler = sim.lies(schaltung).fehler;
        return fehler.length > 0 ? fehler.join(' ') : null;
      }
      const liste = (x) => Array.isArray(x) && x.every((e) => istObjekt(e) && typeof e.id === 'string');
      if (!istObjekt(schaltung) || !liste(schaltung.bauteile) || !liste(schaltung.leitungen)) {
        return 'Die Schaltung muss ein Objekt mit den Listen „bauteile“ und „leitungen“ sein.';
      }
      return null;
    }

    lade(schaltung) {
      if (this.nurLesen) return false;
      if (this.ladeFehler(schaltung) !== null) return false;
      const vorher = this.merke();
      this.bauteile = schaltung.bauteile.map(normalisiereBauteil);
      this.leitungen = schaltung.leitungen.map(klon);
      this.strompfade = Array.isArray(schaltung.strompfade) ? schaltung.strompfade.map(klon) : [];
      this.zaehlerB = 0;
      this.zaehlerV = 0;
      this.bauteile.concat(this.leitungen).forEach((x) => {
        const m = /^([BV])([0-9]+)$/.exec(x.id);
        if (!m) return;
        const n = parseInt(m[2], 10);
        if (m[1] === 'B') this.zaehlerB = Math.max(this.zaehlerB, n);
        else this.zaehlerV = Math.max(this.zaehlerV, n);
      });
      this.verbuche(vorher);
      return true;
    }

    strukturSchluessel() {
      const bauteile = this.bauteile
        .filter((b) => !istText(b))
        .slice()
        .sort((a, b) => vergleicheText(a.id, b.id))
        .map((b) => {
          const e = PlanBibliothek.eintrag(b.typ);
          const schluessel = e ? e.anschluesse.map((a) => a.key) : [];
          const bezeichnungen = [];
          geordneteSchluessel(b.anschluesse || {}, schluessel).forEach((k) => {
            if (b.anschluesse[k] !== '') bezeichnungen.push([k, b.anschluesse[k] ]);
          });
          return [
            b.id,
            b.typ,
            kennzeichenSchluessel(b.bmk),
            bezeichnungen,
            b.zeit === undefined ? null : b.zeit,
            b.leiter === undefined ? null : b.leiter,
            b.inneres === undefined ? null : b.inneres,
          ];
        });
      const strompfade = this.strompfade
        .slice()
        .sort((a, b) => a.x - b.x || vergleicheText(String(a.nr), String(b.nr)))
        .map((p) => p.nr);
      return JSON.stringify({ b: bauteile, n: this._verbindungen(), s: strompfade });
    }

    /** Die Gruppen verbundener Anschlüsse und Schienen, sortiert; ohne PlanSim die Geometrie. */
    _verbindungen() {
      const sim = global.PlanSim;
      if (!sim) {
        return {
          b: this.bauteile.filter((b) => !istText(b)).map((b) => [b.id, b.x, b.y, b.dreh, b.laenge === undefined ? null : b.laenge]),
          l: this.leitungen.map((l) => [l.id, l.punkte === undefined ? null : l.punkte, l.von === undefined ? null : l.von, l.nach === undefined ? null : l.nach]),
        };
      }
      const netze = sim.netze(this.schaltung());
      const gruppen = {};
      const nimm = (schluessel, netz) => {
        if (!gruppen[netz]) gruppen[netz] = [];
        gruppen[netz].push(schluessel);
      };
      Object.keys(netze.anschluss).forEach((k) => nimm(k, netze.anschluss[k]));
      Object.keys(netze.schiene).forEach((k) => nimm(k, netze.schiene[k]));
      return Object.keys(gruppen)
        .map((n) => gruppen[n].sort(vergleicheText))
        .filter((g) => g.length > 1)
        .sort((a, b) => vergleicheText(a.join(' '), b.join(' ')));
    }
  }

  PlanModell.standardKoerper = standardKoerper;
  global.PlanModell = PlanModell;
})(typeof window !== 'undefined' ? window : globalThis);
