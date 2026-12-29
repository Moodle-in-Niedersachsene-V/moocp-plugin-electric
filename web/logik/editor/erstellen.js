/*
 * Erstellmodus des LOGO-Schaltungseditors: Lehrkräfte bauen Ausgangsstellung und Musterlösung einer Aufgabe und probieren
 * die Bewertung aus. Nur die Seite des Erstellmodus (erstellen.html) lädt diese Datei samt erstellen.css, nach editor.js;
 * STACK-Frage, Element und Papierfassung kommen ohne sie aus und sind dafür kleiner. Ohne sie bietet `LogoEditor.starte`
 * keinen Erstellmodus an.
 *
 * Sie hängt an `LogoEditor.erstellen` die Klasse Entwurf und `baue(k)`: Die Funktion bekommt den Kontext des laufenden
 * Editors (Zustand als Getter, Dienste als Funktionen) und gibt die Teile der Oberfläche und die Haken zurück, die der
 * Editor aufruft. An `LogoEditor._modell` hängt sie die Modelle für die Tests.
 */
(function (global) {
  'use strict';

  const LogoEditor = global.LogoEditor;
  const EditorTeile = global.EditorTeile;
  const LogoSim = global.LogoSim;
  if (!LogoEditor || !EditorTeile || !LogoSim) {
    throw new Error('LogoEditor (Erstellmodus): LogoSim, die gemeinsamen Editor-Dateien und editor.js müssen vorher geladen sein.');
  }
  const { klon, dateiname, formatiereJson, dom, ablage } = EditorTeile;
  const { h } = dom;
  const { seitenband } = EditorTeile.leiste;
  const { Modell, Seiten, EINGANG_NUMMERN, AUSGANG_NUMMERN, MERKER_NUMMERN, ART_VORGABE, zeitDa, istZeitTyp, ausdrueckeVon } = LogoEditor._modell;

  // ------------------------------------------------------------------
  // Erstellmodus (Modell)
  // ------------------------------------------------------------------
  // Die Lehrkraft baut Ausgangsstellung und Musterlösung selbst und legt dabei die Ein- und Ausgänge der Aufgabe
  // fest. Ein Entwurf hat zwei Seiten (Seiten: 'eigen' = Ausgangsstellung, 'muster' = Musterlösung), die sich eine
  // Tabelle der Definitionen teilen (Nummer → Name, Beschreibung, Schaltverhalten): Dieselbe Nummer auf beiden
  // Seiten hat dieselbe Definition. Die Aufgabe, mit der der Editor intern simuliert und prüft, besteht aus allen
  // Ein- und Ausgängen, die auf mindestens einer Seite liegen.


  /** Die Seiten, die zur Aufgabe gehören; die Seite „Ausprobieren“ ('probe') gehört nicht dazu. */
  const AUFGABEN_SEITEN = ['eigen', 'muster'];
  const ZEIT_ERKLAERUNG = 'Die Bausteine mit Zeit kommen in die Leiste: Verzögerungen, Schaltuhren, Impulsgeber und weitere; die Simulation bekommt eine Uhr zum Stellen. Ausschalten geht, solange keiner davon auf einer Seite liegt.';
  /** Felder, die der Erstellmodus selbst bearbeitet; alle anderen Felder einer geladenen Aufgabe gehen unverändert durch. */
  const ENTWURF_FELDER = ['titel', 'aufgabentext', 'eingaenge', 'ausgaenge', 'anzeige', 'vorgabe_gesperrt', 'zeitbausteine', 'ausgangsstellung', 'musterloesung'];
  const istArt = (art) => typeof art === 'string' && Object.prototype.hasOwnProperty.call(LogoSim.ARTEN, art);

  /**
   * Modell einer Seite im Erstellmodus. Alle Nummern I1–I8 und Q1–Q4 sind erlaubt; Name, Beschreibung und
   * Schaltverhalten stehen nicht in der Seite, sondern in der gemeinsamen Tabelle des Entwurfs. Änderungen daran
   * gehören deshalb nicht zum Rückgängig-Verlauf einer Seite (sie würden sonst die andere Seite mit zurücksetzen);
   * eine neue Nummer eines Knotens ist dagegen wie sonst ein Rückgängig-Schritt.
   */
  class ErstellModell extends Modell {
    constructor(entwurf) {
      super(entwurf.aufgabe);
      this.entwurf = entwurf;
    }
    _initNamen() { /* Namen und Schaltverhalten stehen im Entwurf: siehe `daten` unten */ }
    /** Die Lehrkraft darf alles ändern, auch bei gesetzter Sperre. */
    _vorgabe() { return new Map(); }
    get daten() {
      if (!this._nummernDaten) this._nummernDaten = new Map(EINGANG_NUMMERN.concat(AUSGANG_NUMMERN).map((n) => [n, { id: n }]));
      return this._nummernDaten;
    }
    vorgabeName() { return ''; }
    bedeutung(nummer) { return this.entwurf.definition(nummer).text; }
    /** {name, text, art} eines Eingangs bzw. {name, text} eines Ausgangs. */
    einstellung(nummer) { return this.entwurf.definition(nummer); }
    /** Die Aufgabe des Entwurfs ist schon die Aufgabe für die Simulation (jeder Eingang hat ein Schaltverhalten). */
    aufgabeFuerSimulation() { return { ...this.aufgabe }; }
    _einstellung(nummer, felder) { return this.entwurf.setzeDefinition(nummer, felder); }
    _uebertrageEinstellung() { /* die Angaben gehören zur Nummer, nicht zum Teil */ }
    _ladeEinstellungen() { return {}; }
    /** Wie beim Modell; dazu zählt das Schaltverhalten der Eingänge, denn es ändert das Ergebnis der Prüfung. */
    pruefSchluessel() {
      return super.pruefSchluessel() + '|' + this.aufgabe.eingaenge.map((e) => e.id + ':' + e.art).join(',');
    }
  }

  /**
   * Ein Entwurf der Lehrkraft (reine Logik, ohne DOM): Titel, Aufgabentext, die vier Schalter für die Schüler
   * (Feedback, Musterlösung, Export, Zwischenablage; true oder false, Vorgabe false), Definitionen der Ein- und Ausgänge und die zwei Seiten. Er entsteht aus einer
   * Entwurfsdatei, einer aufgabe.json oder aus nichts (leere Aufgabe). Alle übrigen Felder der Quelle (anforderungen,
   * bewertung …) gehen unverändert durch (`rest`). `exportiere()` liefert den Aufbau der Entwurfsdatei, siehe dort.
   */
  class Entwurf {
    constructor(quelle) {
      const { ausgang, muster } = this._liesFelder(quelle);

      // Die Aufgabe, die Simulation und Rückmeldung des Editors sehen: immer der aktuelle Stand beider Seiten
      const entwurf = this;
      const aufgabe = {};
      Object.defineProperties(aufgabe, {
        titel: { enumerable: true, get: () => entwurf.titel },
        aufgabentext: { enumerable: true, get: () => entwurf.aufgabentext },
        eingaenge: { enumerable: true, get: () => entwurf.eingaengeListe() },
        ausgaenge: { enumerable: true, get: () => entwurf.ausgaengeListe() },
        zeitbausteine: { enumerable: true, get: () => entwurf.zeitbausteine },
      });
      Object.assign(aufgabe, this.rest);
      this.aufgabe = aufgabe;
      this.seiten = new Seiten(aufgabe, true, {
        neuesModell: () => new ErstellModell(entwurf),
        titel: { eigen: 'Ausgangsstellung', muster: 'Musterlösung' },
        anfaenge: { eigen: ausgang || undefined, muster: muster || undefined },
      });
    }

    /**
     * Liest die Felder einer Quelle (Entwurfsdatei, aufgabe.json oder nichts) in den Entwurf, ohne die Seiten anzufassen;
     * gibt die Quellen der beiden Seiten zurück ({ausgang, muster}, je ein Objekt oder null).
     */
    _liesFelder(quelle) {
      const q = quelle && typeof quelle === 'object' && !Array.isArray(quelle) ? quelle : {};
      const text = (v) => (typeof v === 'string' ? v : '');
      const schalter = (v) => v === true;       // null und alles andere (auch ältere Entwürfe mit „noch offen“) heißt ausgeschaltet
      const objekt = (v) => (v && typeof v === 'object' && !Array.isArray(v) ? v : null);
      this.titel = text(q.titel);
      this.aufgabentext = text(q.aufgabentext);
      const anz = objekt(q.anzeige) || {};
      this.anzeige = { feedback: schalter(anz.feedback), musterloesung: schalter(anz.musterloesung), export: schalter(anz.export), zwischenablage: schalter(anz.zwischenablage) };
      // vollbild hat im Erstellmodus kein Häkchen (die KI schlägt es vor, die Lehrkraft entscheidet im Gespräch); es geht nur mit, wenn die Quelle es trägt.
      if (typeof anz.vollbild === 'boolean') this.anzeige.vollbild = anz.vollbild;
      this.vorgabeGesperrt = q.vorgabe_gesperrt === true;
      this.zeitbausteine = q.zeitbausteine === true;
      this.rest = {};
      for (const k of Object.keys(q)) if (k !== 'entwurf' && !ENTWURF_FELDER.includes(k)) this.rest[k] = klon(q[k]);
      this.defs = { eingaenge: {}, ausgaenge: {} };
      this.ladeHinweise = [];

      // Definitionen der Quelle; Nummern außerhalb von I1–I8 und Q1–Q4 gibt es hier nicht
      const unbekannt = new Set();
      for (const [liste, nummern] of [[q.eingaenge, EINGANG_NUMMERN], [q.ausgaenge, AUSGANG_NUMMERN]]) {
        for (const d of Array.isArray(liste) ? liste : []) {
          if (!d || typeof d.id !== 'string') continue;
          if (nummern.includes(d.id)) this.setzeDefinition(d.id, { name: d.name, text: d.text, art: d.art });
          else unbekannt.add(d.id);
        }
      }
      const ausgang = objekt(q.ausgangsstellung), muster = objekt(q.musterloesung);
      this.beschreibung = { eigen: text(ausgang && ausgang.beschreibung), muster: text(muster && muster.beschreibung) };
      const gueltig = new Set(EINGANG_NUMMERN.concat(AUSGANG_NUMMERN, MERKER_NUMMERN));
      for (const s of [ausgang, muster]) {
        for (const b of s && Array.isArray(s.bloecke) ? s.bloecke : []) {
          if (!b || typeof b !== 'object') continue;
          const nummern = [b.typ === 'I' ? b.eingang : b.typ === 'Q' || b.typ === 'M' ? b.id : null].concat(Array.isArray(b.ein) ? b.ein : []);
          for (const n of nummern) if (typeof n === 'string' && /^[IQM]\d+$/.test(n) && !gueltig.has(n)) unbekannt.add(n);
        }
      }
      // Ein liegender Zeitbaustein ohne Freigabe ginge beim Laden verloren: Dann schaltet der Entwurf sie ein.
      const mitZeitBaustein = [ausgang, muster].some((s) => s && Array.isArray(s.bloecke) && s.bloecke.some((b) => b && istZeitTyp(b.typ)));
      if (mitZeitBaustein && !this.zeitbausteine) {
        this.zeitbausteine = true;
        this.ladeHinweise.push('„Zeitfunktionen“ ist jetzt freigegeben, weil die Aufgabe Zeitbausteine enthält.');
      }
      if (unbekannt.size) this.ladeHinweise.push(`Nicht übernommen: ${[...unbekannt].join(', ')} (es gibt nur I1–I8, Q1–Q4 und M1–M7).`);
      return { ausgang, muster };
    }

    /**
     * Ersetzt den ganzen Stand durch einen vollständigen neuen Entwurf der KI (Aufbau wie die Quelle des Konstruktors),
     * im Fenster des laufenden Editors. Jede Seite bekommt ihre Schaltung als ein Rückgängig-Schritt (`Modell.lade`);
     * Bausteine, die der Entwurf ohne Position nennt, behalten die bisherige oder bekommen eine freie Stelle. Titel,
     * Texte, Schalter und Definitionen von Ein- und Ausgängen gehören wie sonst nicht zum Rückgängig-Verlauf.
     * Gibt zurück {seiten: {eigen|muster: {neu, geaendert, entfernt, ids}}, felder: [Namen], hinweise}: `ids` sind die
     * Knoten, die neu oder verändert sind (auch verschoben); `felder` nennt die geänderten Felder neben den Schaltungen
     * (titel, aufgabentext, schalter, ein- und ausgaenge, rest). Wirft, ohne etwas zu ändern, wenn eine Seite eine Schleife
     * ohne Merker oder Ausgang hätte (`Modell.ladeFehler`).
     */
    uebernimm(quelle) {
      // Erst prüfen, dann ändern: Eine abgelehnte Seite darf auch an Feldern und der anderen Seite nichts geändert haben.
      for (const [id, feld, name] of [['eigen', 'ausgangsstellung', 'Ausgangsstellung'], ['muster', 'musterloesung', 'Musterlösung']]) {
        const q = quelle && quelle[feld];
        const fehler = q && typeof q === 'object' ? this.seiten.finde(id).modell.ladeFehler(q) : null;
        if (fehler) throw new Error(`${name}: ${fehler}`);
      }
      const schalterStand = () => JSON.stringify(this.anzeige) + this.vorgabeGesperrt + this.zeitbausteine;
      const vorher = { titel: this.titel, aufgabentext: this.aufgabentext, schalter: schalterStand(),
        ea: JSON.stringify(this.defs) + JSON.stringify(this.beschreibung), rest: JSON.stringify(this.rest) };
      const alteRest = Object.keys(this.rest);
      const { ausgang, muster } = this._liesFelder(quelle);
      for (const k of alteRest) delete this.aufgabe[k];
      Object.assign(this.aufgabe, this.rest);
      const felder = [];
      if (vorher.titel !== this.titel) felder.push('titel');
      if (vorher.aufgabentext !== this.aufgabentext) felder.push('aufgabentext');
      if (vorher.schalter !== schalterStand()) felder.push('schalter');
      if (vorher.ea !== JSON.stringify(this.defs) + JSON.stringify(this.beschreibung)) felder.push('ein- und ausgaenge');
      if (vorher.rest !== JSON.stringify(this.rest)) felder.push('rest');

      const seiten = {};
      for (const s of this.aufgabenSeiten()) {
        const q = (s.id === 'eigen' ? ausgang : muster) || { bloecke: [] };
        const alt = new Map(s.modell.schaltung().bloecke.map((b) => [b.id, b]));
        const bloecke = (Array.isArray(q.bloecke) ? q.bloecke : []).map((b) => {
          const a = b && typeof b === 'object' ? alt.get(b.id) : null;
          return a && !(Number.isFinite(b.x) && Number.isFinite(b.y)) ? { ...b, x: a.x, y: a.y } : b;
        });
        s.modell.lade({ ...q, bloecke });
        const ids = [];
        let neu = 0, geaendert = 0;
        const jetzt = new Set();
        for (const b of s.modell.schaltung().bloecke) {
          jetzt.add(b.id);
          const a = alt.get(b.id);
          if (!a) { neu++; ids.push(b.id); } else if (JSON.stringify(a) !== JSON.stringify(b)) { geaendert++; ids.push(b.id); }
        }
        seiten[s.id] = { neu, geaendert, entfernt: [...alt.keys()].filter((id) => !jetzt.has(id)).length, ids };
      }
      return { seiten, felder, hinweise: this.ladeHinweise };
    }

    /** Die Zeitbausteine aller Seiten, auch der Seite „Ausprobieren“, je als „B001 auf der Musterlösung“. */
    zeitBausteine() {
      const namen = { eigen: 'der Ausgangsstellung', muster: 'der Musterlösung', probe: 'der Seite „Ausprobieren“' };
      return this.seiten.liste.flatMap((s) => s.modell.bloecke.filter((b) => istZeitTyp(b.typ)).map((b) => `${b.id} auf ${namen[s.id]}`));
    }

    /** Ausgangsstellung und Musterlösung, ohne die Seite „Ausprobieren“. */
    aufgabenSeiten() {
      return this.seiten ? this.seiten.liste.filter((s) => AUFGABEN_SEITEN.includes(s.id)) : [];
    }

    /** Nummern der Eingänge und Ausgänge, die auf Ausgangsstellung oder Musterlösung liegen, nach Nummer sortiert. */
    verwendet() {
      const e = new Set(), a = new Set();
      for (const s of this.aufgabenSeiten()) {
        for (const b of s.modell.bloecke) {
          if (b.typ === 'I') e.add(b.eingang); else if (b.typ === 'Q') a.add(b.id);
        }
      }
      return { eingaenge: EINGANG_NUMMERN.filter((n) => e.has(n)), ausgaenge: AUSGANG_NUMMERN.filter((n) => a.has(n)) };
    }

    /** Definition einer Nummer: {name, text, art} (Eingang) bzw. {name, text} (Ausgang); null bei unbekannter Nummer. */
    definition(nummer) {
      const eingang = EINGANG_NUMMERN.includes(nummer);
      if (!eingang && !AUSGANG_NUMMERN.includes(nummer)) return null;
      const d = (eingang ? this.defs.eingaenge : this.defs.ausgaenge)[nummer] || {};
      const e = { name: d.name || '', text: d.text || '' };
      if (eingang) e.art = istArt(d.art) ? d.art : ART_VORGABE;
      return e;
    }

    /**
     * Ändert Name, Beschreibung (text) und/oder Schaltverhalten (art; null oder '' = Taster Schließer) einer Nummer für beide
     * Seiten. Unbekannte Arten werden ignoriert. Gibt zurück, ob sich etwas geändert hat.
     */
    setzeDefinition(nummer, felder) {
      const eingang = EINGANG_NUMMERN.includes(nummer);
      const tabelle = eingang ? this.defs.eingaenge : AUSGANG_NUMMERN.includes(nummer) ? this.defs.ausgaenge : null;
      if (!tabelle) return false;
      const alt = this.definition(nummer);
      const neu = { ...alt };
      if (felder.name !== undefined && felder.name !== null) neu.name = String(felder.name);
      if (felder.text !== undefined && felder.text !== null) neu.text = String(felder.text);
      if (eingang && felder.art !== undefined) {
        if (felder.art === null || felder.art === '') neu.art = ART_VORGABE;
        else if (istArt(felder.art)) neu.art = felder.art;
      }
      if (JSON.stringify(neu) === JSON.stringify(alt)) return false;
      if (!neu.name && !neu.text && (!eingang || neu.art === ART_VORGABE)) delete tabelle[nummer]; else tabelle[nummer] = neu;
      return true;
    }

    /** Hat die Nummer eine Definition (mindestens ein Feld ist ausgefüllt)? */
    istDefiniert(nummer) {
      return nummer in this.defs.eingaenge || nummer in this.defs.ausgaenge;
    }

    /** Eingänge der Aufgabe: {id, name, art, text}. */
    eingaengeListe() {
      return this.verwendet().eingaenge.map((n) => {
        const d = this.definition(n);
        return { id: n, name: d.name, art: d.art, text: d.text };
      });
    }

    /** Ausgänge der Aufgabe: {id, name, text}. */
    ausgaengeListe() {
      return this.verwendet().ausgaenge.map((n) => {
        const d = this.definition(n);
        return { id: n, name: d.name, text: d.text };
      });
    }

    /**
     * Die Entwurfsdatei (`*.entwurf.json`) im Aufbau einer aufgabe.json, die KI liest sie:
     * { entwurf: true, titel, aufgabentext, eingaenge, ausgaenge, <übrige Felder der Quelle>, anzeige: {feedback, musterloesung, export, zwischenablage}
     *   (true oder false), vorgabe_gesperrt (nur wenn gesetzt), ausgangsstellung: {beschreibung?, bloecke}, musterloesung: {…} }.
     * eingaenge und ausgaenge: alle, die auf mindestens einer Seite liegen, nach Nummer sortiert; die Blöcke tragen Positionen.
     */
    exportiere() {
      const seite = (id) => {
        const o = {};
        if (this.beschreibung[id]) o.beschreibung = this.beschreibung[id];
        o.bloecke = this.seiten.finde(id).modell.schaltung().bloecke;
        return o;
      };
      const o = { entwurf: true, titel: this.titel, aufgabentext: this.aufgabentext };
      o.eingaenge = this.eingaengeListe();
      o.ausgaenge = this.ausgaengeListe();
      Object.assign(o, klon(this.rest));
      o.anzeige = { feedback: this.anzeige.feedback, musterloesung: this.anzeige.musterloesung, export: this.anzeige.export, zwischenablage: this.anzeige.zwischenablage };
      if (typeof this.anzeige.vollbild === 'boolean') o.anzeige.vollbild = this.anzeige.vollbild;
      if (this.vorgabeGesperrt) o.vorgabe_gesperrt = true;
      if (this.zeitbausteine) o.zeitbausteine = true;
      o.ausgangsstellung = seite('eigen');
      o.musterloesung = seite('muster');
      return o;
    }

    /** Text des ganzen Stands (für „seit dem Speichern geändert?“). */
    schluessel() {
      return JSON.stringify(this.exportiere());
    }

    /**
     * Auffälligkeiten vor dem Speichern (Texte für die Lehrkraft; gespeichert werden darf trotzdem):
     * leere Musterlösung, Ein- und Ausgänge ohne Name, nicht übersetzbare Seiten
     * und einiges mehr, was die KI später stören würde.
     */
    hinweise() {
      const h = [];
      if (!this.titel.trim()) h.push('Es ist noch kein Titel eingetragen.');
      if (!this.aufgabentext.trim()) h.push('Der Aufgabentext fehlt: Ohne ihn weiß die KI nicht, was die Anlage tun soll.');
      const ausgang = this.seiten.finde('eigen'), muster = this.seiten.finde('muster');
      if (!muster.modell.bloecke.length) h.push('Die Musterlösung ist leer.');
      for (const [name, s] of [['Die Ausgangsstellung', ausgang], ['Die Musterlösung', muster]]) {
        const fehler = LogoSim.uebersetze(this.aufgabe, s.modell.schaltung()).fehler;
        if (fehler.length) h.push(`${name} lässt sich nicht übersetzen: ${fehler.join(' ')}`);
      }
      if (muster.modell.bloecke.length && ausgang.modell.strukturSchluessel() === muster.modell.strukturSchluessel()) {
        h.push('Ausgangsstellung und Musterlösung sind gleich: Die Schüler bekämen die Lösung vorgegeben.');
      }
      const e = this.eingaengeListe(), a = this.ausgaengeListe();
      const ohneName = e.concat(a).filter((d) => !d.name.trim()).map((d) => d.id);
      if (ohneName.length) h.push(`Kein Name (Gerät) bei: ${ohneName.join(', ')}.`);
      const namen = new Map();
      for (const d of e.concat(a)) {
        const n = d.name.trim();
        if (n) namen.set(n, (namen.get(n) || []).concat(d.id));
      }
      const ids = new Set(e.concat(a).map((d) => d.id));
      for (const [n, von] of namen) {
        if (von.length > 1) h.push(`Der Name „${n}“ ist mehrfach vergeben (${von.join(', ')}).`);
        else if (ids.has(n) && n !== von[0]) h.push(`Der Name „${n}“ gehört zu ${von[0]}, ist aber die Nummer eines anderen Ein- oder Ausgangs.`);
      }
      if (Array.isArray(this.rest.anforderungen)) {
        const namensraum = LogoSim.namensraum(this.aufgabe);
        for (const x of this.rest.anforderungen) {
          try {
            for (const ausdruck of ausdrueckeVon(x)) LogoSim.parse(ausdruck, namensraum);
          } catch (fehler) { h.push(`Die Anforderung „${x.id}“ passt nicht zu den Ein- und Ausgängen: ${fehler.message}`); }
        }
      }
      return h;
    }
  }

  /**
   * Modell der Seite „Ausprobieren“ im Erstellmodus: eine Lösung wie bei Lernenden, gegen die Aufgabe des Entwurfs. Name,
   * Beschreibung und Schaltverhalten aus der Aufgabe gelten wie bei Lernenden als Vorgabe, eigene Einstellungen nur für
   * diese Seite; so ändert nichts hier die Aufgabe. Die Aufgabe folgt dem Entwurf: Ihre Ein- und Ausgänge stehen auf
   * Ausgangsstellung und Musterlösung.
   */
  class ProbeModell extends Modell {
    constructor(entwurf) {
      super(entwurf.aufgabe);
      this.entwurf = entwurf;
    }
    _initNamen() { /* die Angaben der Aufgabe ändern sich mit dem Entwurf: siehe `daten` unten */ }
    /** Zum Ausprobieren gilt die Sperre nie. */
    _vorgabe() { return new Map(); }
    get daten() {
      return new Map(this.entwurf.eingaengeListe().concat(this.entwurf.ausgaengeListe()).map((d) => [d.id, d]));
    }
    /**
     * Wie beim Modell; dazu alles am Entwurf, was eine gezeigte Rückmeldung veralten lässt: Ein- und Ausgänge samt
     * Schaltverhalten, Anforderungen und die Musterlösung.
     */
    pruefSchluessel() {
      const e = this.entwurf;
      return super.pruefSchluessel() + '|' + JSON.stringify([e.eingaengeListe(), e.ausgaengeListe(), e.rest.anforderungen,
        e.seiten.finde('muster').modell.strukturSchluessel()]);
    }
  }

  // ------------------------------------------------------------------
  // Erstellmodus (Oberfläche)
  // ------------------------------------------------------------------
  const OHNE_ANFORDERUNGEN = 'Prüfen möglich, sobald die KI die Anforderungen ergänzt hat';
  const KI_MARKE_MS = 6000;
  const KI_FELDER = { titel: 'Titel', aufgabentext: 'Aufgabentext', schalter: 'Schalter für Schüler', 'ein- und ausgaenge': 'Namen der Ein- und Ausgänge' };
  const UEBERNOMMEN = { 'eigen>muster': 'Die Ausgangsstellung ist jetzt auch die Musterlösung.', 'muster>eigen': 'Die Musterlösung ist jetzt auch die Ausgangsstellung.' };
  const SEITENNAME = { eigen: 'Ausgangsstellung', muster: 'Musterlösung' };

  /** Die Oberfläche des Erstellmodus zum laufenden Editor `k`; Zustand des Editors wird bei jedem Zugriff neu gelesen. */
  function baue(k) {
    const { optionen, entwurf, kennung, satz, auswahl, mitProbe, aufraeumer } = k;
    const anKi = typeof optionen.beiFertig === 'function';   // „Fertig – an die KI geben“ statt Datei im Download-Ordner
    const geaendert = () => k.geaendert();
    const zeichne = () => k.zeichne();
    const zeichneRueckmeldung = () => k.zeichneRueckmeldung();
    const aktualisiereAnzeige = () => k.aktualisiereAnzeige();
    const wechsleSeite = (id) => k.wechsleSeite(id);
    const einpassen = (nurBreite) => k.einpassen(nurBreite);
    const setzeModus = (modus) => k.setzeModus(modus);
    const zeigeMeldung = (text, fehler) => k.zeigeMeldung(text, fehler);
    const frage = (...argumente) => k.frage(...argumente);
    const oeffneDialog = (titel, inhalt, breit) => k.oeffneDialog(titel, inhalt, breit);
    const schliesseDialog = () => k.schliesseDialog();
    const eigen = satz.finde('eigen');

    // Stand beim Laden bzw. Speichern (daran erkennt `veraendert`, ob es Ungespeichertes gibt) und Meldung im Kopfbereich
    let basis = entwurf.schluessel();
    let kopfMeldung = [optionen.startMeldung || ''].concat(entwurf.ladeHinweise).filter(Boolean).join(' ');
    let kopfFehler = false;
    let anKiLaeuft = false;   // der Entwurf wird gerade an die KI gegeben
    let kiMarken = new Map(); // Seite → Ids der Knoten, die die KI zuletzt neu gelegt oder verändert hat (kurz hervorgehoben)
    let kiMarkenTimer = null;
    const veraendert = () => entwurf.schluessel() !== basis;

    const seitenKnopf = (art, titel, text, an) => h('button', { type: 'button', class: 'le-knopf le-knopf-seite le-knopf-seite-' + art, 'aria-pressed': an ? 'true' : 'false', title: titel, text });
    const knopf = (titel, text) => h('button', { type: 'button', class: 'le-knopf', title: titel, text });
    const knoepfe = {
      seiteAusgang: seitenKnopf('ausgang', 'Ausgangsstellung bearbeiten: damit beginnen die Schüler', 'Ausgangsstellung', true),
      seiteMuster: seitenKnopf('muster', 'Musterlösung bearbeiten: so soll die Schaltung am Ende aussehen', 'Musterlösung', false),
      // Ohne Anforderungen bleibt der Knopf erreichbar, damit er sagt, warum es die Seite noch nicht gibt.
      seiteProbe: h('button', {
        type: 'button', class: 'le-knopf le-knopf-seite le-knopf-seite-probe', 'aria-pressed': 'false', 'aria-disabled': mitProbe ? 'false' : 'true',
        title: mitProbe ? 'Eine beliebige Lösung bauen und mit „Lösung prüfen“ sehen, wie sie bewertet wird; gehört nicht zur Aufgabe' : OHNE_ANFORDERUNGEN,
        text: 'Ausprobieren',
      }),
      probeVonAusgang: mitProbe ? knopf('Die Seite mit einer Kopie der Ausgangsstellung neu beginnen (Strg+Z nimmt es zurück)', 'Von der Ausgangsstellung beginnen') : null,
      probeVonMuster: mitProbe ? knopf('Die Seite mit einer Kopie der Musterlösung neu beginnen (Strg+Z nimmt es zurück)', 'Von der Musterlösung beginnen') : null,
      uebernehmeAM: knopf('Die Schaltung der Ausgangsstellung als Musterlösung übernehmen (Kopie)', 'Ausgangsstellung in Musterlösung übernehmen'),
      uebernehmeMA: knopf('Die Schaltung der Musterlösung als Ausgangsstellung übernehmen (Kopie)', 'Musterlösung als Ausgangsstellung'),
    };
    const seitenwahl = h('span', { class: 'le-leistengruppe le-seitenwahl', role: 'group', 'aria-label': 'Seite' },
      h('span', { class: 'le-seitenwahl-titel', text: 'Seite:' }), knoepfe.seiteAusgang, knoepfe.seiteMuster, knoepfe.seiteProbe);
    // Ohne Anforderungen: sagen, warum es (noch) kein „Lösung prüfen“ gibt.
    const pruefHinweis = k.mitFeedback ? null : h('span', {
      class: 'le-hinweis-pruefen',
      title: 'Bewertet wird gegen Anforderungen, die die KI aus Aufgabentext und Musterlösung ableitet. Erst danach lässt sich hier prüfen.',
      text: OHNE_ANFORDERUNGEN,
    });
    // Band mit der bearbeiteten Seite (je Seite eine Farbe) und den Übernehmen-Knöpfen
    const erstellBandName = h('strong', { class: 'le-seitenband-name' });
    const erstellBandText = h('span', { class: 'le-seitenband-text' });
    const erstellBand = seitenband('le-erstellband', null, erstellBandName, erstellBandText, h('span', { class: 'le-abstand' }), knoepfe.uebernehmeAM, knoepfe.uebernehmeMA, knoepfe.probeVonAusgang, knoepfe.probeVonMuster);

    // Kopfbereich mit Titel, Aufgabentext und den Schaltern für die Schüler (Neu, Öffnen, Beispiel und Speichern stehen im Menü „Datei“)
    const ek = {};
    let erstellKopf = null;
    {
      const fid = (n) => `le-ek-${kennung}-${n}`;
      const feldMit = (beschriftung, element, name, klasse) =>
        h('div', { class: 'le-ek-feld' + (klasse ? ' ' + klasse : '') }, h('label', { for: fid(name), text: beschriftung }), element);
      ek.titel = h('input', { class: 'le-feld', id: fid('titel'), type: 'text', maxlength: '120', autocomplete: 'off', placeholder: 'z. B. Mühle mit Zuführband' });
      ek.text = h('textarea', { class: 'le-feld le-ek-text', id: fid('text'), rows: '2', placeholder: 'Was soll die Anlage tun? Bedienung, Sicherheit, Besonderheiten – so, dass die KI daraus Anforderungen ableiten kann.' });
      // Die Schalter für die Schüler (Vorgabe aus). Jede Beschriftung heißt wie der Knopf oder Menüeintrag, den der
      // Schalter den Schülern freigibt, damit die Lehrkraft beides wiedererkennt.
      const schalterFeld = (name) => h('input', { type: 'checkbox', id: fid(name) });
      ek.feedback = schalterFeld('feedback');
      ek.muster = schalterFeld('muster');
      ek.export = schalterFeld('export');
      ek.zwischenablage = schalterFeld('zwischenablage');
      ek.sperre = schalterFeld('sperre');
      // Die Freigabe der Zeitfunktionen gibt es nur, wo die Seite ihre Dateien lädt.
      ek.zeit = zeitDa() ? schalterFeld('zeit') : null;
      // Erklärung beim Zeigen auf „?“ oder mit Tab darauf; ein title-Tooltip erschiene mit der Tastatur nicht.
      const schalterMit = (feld, name, beschriftung, erklaerung) =>
        h('div', { class: 'le-ek-pruef' }, feld, h('label', { for: fid(name), text: beschriftung }),
          h('span', { class: 'le-ek-info', tabindex: '0', 'data-tipp': erklaerung, text: '?' }));
      ek.schalter = h('div', { class: 'le-ek-schalter', role: 'group', 'aria-labelledby': fid('schalter') },
        h('span', { class: 'le-ek-schalter-titel', id: fid('schalter'), text: 'Für Schüler freigeben:' }),
        schalterMit(ek.feedback, 'feedback', 'Lösung prüfen',
          'Schüler bekommen den Knopf „Lösung prüfen“. Er zeigt, welche Anforderungen ihre Schaltung erfüllt und wo der Fehler steckt, wenn es nur einer ist. Für Übungen an, für bewertete Tests meist aus.'),
        schalterMit(ek.muster, 'muster', 'Musterlösung',
          'Schüler bekommen den Knopf „Musterlösung“ und schalten damit während der Bearbeitung zwischen ihrer Lösung und der Musterlösung um. Für bewertete Tests aus.'),
        schalterMit(ek.export, 'export', 'Speichern und Öffnen',
          'Schüler bekommen im Menü „Datei“ die Einträge „Speichern“ und „Öffnen …“: Sie speichern ihre Lösung als Datei und arbeiten später daran weiter. Auf einer Moodle-Seite (Element) laden die Schüler die Datei herunter; moocp fragt Sie dafür beim Schreiben der Seite in einer roten Codewarnung. Für bewertete Tests aus.'),
        schalterMit(ek.zwischenablage, 'zwischenablage', 'Zwischenablage',
          'Schüler bekommen im Menü „Datei“ die Einträge „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“. So sichern sie ihren Stand auch dort, wo Speichern als Datei nicht geht.'),
        ek.zeit ? schalterMit(ek.zeit, 'zeit', 'Zeitfunktionen', ZEIT_ERKLAERUNG) : null);
      // Die Sperre ist kein Schalter für die Schüler, sondern eine Eigenschaft der Ausgangsstellung: eigene Gruppe.
      ek.sperrGruppe = h('div', { class: 'le-ek-schalter', role: 'group', 'aria-labelledby': fid('sperrtitel') },
        h('span', { class: 'le-ek-schalter-titel', id: fid('sperrtitel'), text: 'Sperre:' }),
        schalterMit(ek.sperre, 'sperre', 'Ausgangsstellung sperren',
          'Schüler können die Bausteine, Eingänge und Ausgänge der Ausgangsstellung nicht verschieben, löschen oder umbeschriften und ihre Leitungen und Negationen nicht ändern. Sie ergänzen eigene Bausteine und schließen freie Anschlüsse an. Hier im Editor bleibt alles änderbar. Die Punkte hängen nie von der Sperre ab.'));
      ek.textMehr = h('button', { type: 'button', class: 'le-knopf le-ek-mehr', 'aria-expanded': 'false', 'aria-controls': fid('text'), title: 'Aufgabentext groß oder klein anzeigen', text: 'Text aufklappen' });
      zeigeKopfFelder();
      ek.datei = h('input', { type: 'file', accept: '.json,application/json', hidden: true, 'aria-hidden': 'true', tabindex: '-1' });
      ek.stand = h('span', { class: 'le-ek-stand', text: 'Ungespeicherte Änderungen', hidden: true });
      ek.abbrechen = typeof optionen.beiAbbruch === 'function'
        ? h('button', { type: 'button', class: 'le-knopf', title: 'Schließt den Editor, ohne der KI einen Entwurf zu geben', text: 'Abbrechen' })
        : null;
      // Die Hauptaktion der Lehrkraft bleibt sichtbar, obwohl sie auch im Menü „Datei“ steht.
      ek.fertig = anKi
        ? h('button', { type: 'button', class: 'le-knopf le-knopf-ok', title: 'Gibt den Entwurf an die KI und beendet den Editor (Strg+S)', text: 'Fertig – an die KI geben' })
        : null;
      ek.meldung = h('div', { class: 'le-ek-meldung', role: 'status', hidden: true });
      erstellKopf = h('div', { class: 'le-erstellkopf' },
        h('div', { class: 'le-ek-zeile' },
          feldMit('Titel', ek.titel, 'titel', 'le-ek-breit'),
          ek.schalter, ek.sperrGruppe,
          ek.stand, ek.abbrechen, ek.fertig),
        h('div', { class: 'le-ek-zeile le-ek-textzeile' },
          feldMit('Aufgabentext (für die KI: Was soll die Anlage tun?)', ek.text, 'text', 'le-ek-breit'), ek.textMehr),
        ek.meldung);
    }

    /** Bearbeitete Seite, Übernehmen, Stand und Meldung im Kopfbereich (aus `aktualisiereAnzeige` des Editors). */
    function aktualisiere(laeuft) {
      const id = k.seite.id;
      const probe = id === 'probe';
      const wurzel = k.wurzel;
      wurzel.classList.toggle('le-seite-ausgang', id === 'eigen');
      wurzel.classList.toggle('le-seite-probe', probe);
      for (const [wahl, an] of [[knoepfe.seiteAusgang, id === 'eigen'], [knoepfe.seiteMuster, id === 'muster'], [knoepfe.seiteProbe, probe]]) {
        wahl.classList.toggle('le-aktiv', an);
        wahl.setAttribute('aria-pressed', an ? 'true' : 'false');
      }
      erstellBand.classList.toggle('le-erstellband-muster', id === 'muster');
      erstellBand.classList.toggle('le-erstellband-probe', probe);
      erstellBandName.textContent = { eigen: 'Du bearbeitest: Ausgangsstellung', muster: 'Du bearbeitest: Musterlösung', probe: 'Ausprobieren – gehört nicht zur Aufgabe' }[id];
      erstellBandText.textContent = {
        eigen: 'Damit beginnen die Schüler (leer oder vorbereitet).',
        muster: 'So soll die Schaltung am Ende aussehen.',
        probe: 'Baue eine Lösung wie die Schüler und sieh mit „Lösung prüfen“, wie sie bewertet wird. „Fertig“ gibt sie nicht weiter; nach dem Schließen ist sie weg.',
      }[id];
      knoepfe.uebernehmeAM.hidden = probe;
      knoepfe.uebernehmeMA.hidden = probe;
      knoepfe.uebernehmeAM.disabled = laeuft;
      knoepfe.uebernehmeMA.disabled = laeuft;
      if (mitProbe) {
        for (const wahl of [knoepfe.probeVonAusgang, knoepfe.probeVonMuster]) {
          wahl.hidden = !probe;
          wahl.disabled = laeuft;
        }
      }
      if (ek.zeit) {
        const grund = zeitGesperrtGrund();
        ek.zeit.setAttribute('aria-disabled', grund ? 'true' : 'false');
        ek.zeit.title = grund;
      }
      ek.stand.hidden = !veraendert();
      if (ek.fertig) ek.fertig.disabled = anKiLaeuft;
      ek.meldung.textContent = kopfMeldung;
      ek.meldung.hidden = !kopfMeldung;
      ek.meldung.classList.toggle('le-ek-fehler', kopfFehler);
    }

    /** Warum sich die Zeitfunktionen gerade nicht abschalten lassen; leer, wenn es geht (oder sie aus sind). */
    function zeitGesperrtGrund() {
      const liegende = entwurf.zeitbausteine ? entwurf.zeitBausteine() : [];
      return liegende.length ? `„Zeitfunktionen“ lässt sich nicht ausschalten, solange ein Zeitbaustein liegt: ${liegende.join(', ')}.` : '';
    }

    /** Die Seite „Ausprobieren“ beginnt beim ersten Mal als Kopie der Ausgangsstellung. */
    function legeProbeAn() {
      if (mitProbe && !satz.finde('probe')) {
        k.oberflaeche(satz.fuegeHinzu('probe', 'Ausprobieren', klon(eigen.modell.schaltung()), new ProbeModell(entwurf)));
      }
    }

    /** Die Statuszeile ohne Meldung, solange eine Seite der Aufgabe gezeigt wird. */
    const statusText = () => 'Bausteine, Ein- und Ausgänge aus der Leiste auf die Fläche ziehen. Ein- und Ausgänge festlegen: Doppelklick (oder Rechtsklick → Eigenschaften) für Nummer, Name, Beschreibung und Schaltverhalten. '
      + 'Verbinden: vom Ausgang (rechts) zu einem Eingang (links) ziehen oder umgekehrt. Doppelklick auf einen Pin negiert ihn. '
      + 'Rahmen aufziehen, Umschalt+Klick oder Strg+A wählt mehrere Teile, Pfeiltasten verschieben, Enter öffnet die Eigenschaften, Entf löscht die Auswahl, Strg+Z macht rückgängig.';

    /** Von der KI neu gelegt oder verändert: blauer Rahmen, ein paar Sekunden lang. `knoten` in der Reihenfolge der Bausteine. */
    function zeichneKiMarken(knoten) {
      const kiMarke = kiMarken.get(k.seite.id);
      if (!kiMarke) return;
      k.modell.bloecke.forEach((b, i) => {
        if (!kiMarke.has(b.id)) return;
        const kasten = LogoEditor._modell.kastenVon(b.typ);
        knoten[i].append(dom.s('rect', { class: 'le-ki-marke', x: -7, y: -7, width: kasten.w + 14, height: kasten.h + 14, rx: 5 }));
      });
    }

    /** Nach einer Änderung der Schaltung ist die Meldung im Kopfbereich überholt. */
    function vergissMeldung() { kopfMeldung = ''; kopfFehler = false; }

    /** Hört an den Knöpfen der Seitenwahl und zum Übernehmen. */
    function verdrahteSeiten() {
      knoepfe.seiteAusgang.addEventListener('click', () => wechsleSeite('eigen'));
      knoepfe.seiteMuster.addEventListener('click', () => wechsleSeite('muster'));
      knoepfe.seiteProbe.addEventListener('click', () => {
        if (mitProbe) wechsleSeite('probe');
        else zeigeMeldung(OHNE_ANFORDERUNGEN);
      });
      knoepfe.uebernehmeAM.addEventListener('click', () => uebernehmen('eigen', 'muster'));
      knoepfe.uebernehmeMA.addEventListener('click', () => uebernehmen('muster', 'eigen'));
      if (mitProbe) {
        knoepfe.probeVonAusgang.addEventListener('click', () => probeVon('eigen'));
        knoepfe.probeVonMuster.addEventListener('click', () => probeVon('muster'));
      }
    }

    /** Lädt die Schaltung der Seite `von` auf die Seite „Ausprobieren“: ohne Rückfrage, denn dort ist nichts, was zur Aufgabe gehört. */
    function probeVon(von) {
      if (k.sim) return;
      satz.uebernimm(von, 'probe');
      auswahl.leere();
      geaendert();
      einpassen(true);
      zeigeMeldung(`Die ${SEITENNAME[von]} ist geladen. Strg+Z nimmt es zurück.`);
    }

    // ---------------- Übernehmen, Neu, Laden, Speichern ----------------
    /** Führt `tu` aus; gibt es Ungespeichertes, fragt vorher ein Fenster. */
    function frageWennVeraendert(tu) {
      if (!veraendert()) { tu(); return; }
      frage('Ungespeicherte Änderungen', 'Die Änderungen seit dem letzten Speichern gehen verloren, wenn du jetzt weitermachst.', 'Verwerfen und weitermachen', tu);
    }

    function setzeKopfMeldung(text, fehler) {
      kopfMeldung = text;
      kopfFehler = !!fehler;
      aktualisiereAnzeige();
    }

    /** Schreibt Titel, Text und Schalter des Entwurfs in die Felder des Kopfbereichs. */
    function zeigeKopfFelder() {
      ek.titel.value = entwurf.titel;
      ek.text.value = entwurf.aufgabentext;
      ek.feedback.checked = entwurf.anzeige.feedback === true;
      ek.muster.checked = entwurf.anzeige.musterloesung === true;
      ek.export.checked = entwurf.anzeige.export === true;
      ek.zwischenablage.checked = entwurf.anzeige.zwischenablage === true;
      ek.sperre.checked = entwurf.vorgabeGesperrt === true;
      if (ek.zeit) ek.zeit.checked = entwurf.zeitbausteine;
    }

    /**
     * Übernimmt einen vollständigen Entwurf der KI in den laufenden Editor: je Seite ein Rückgängig-Schritt, neue und
     * veränderte Teile kurz hervorgehoben, eine Meldung im Kopfbereich. Auswahl und Ansicht bleiben, soweit es die Teile
     * noch gibt; eine laufende Simulation endet, weil sich die Schaltung unter ihr ändert. Wer es aufruft, wartet, bis
     * `zieht()` falsch ist. Gibt zurück, was `Entwurf.uebernimm` meldet.
     */
    function uebernimmKiEntwurf(quelle) {
      if (k.sim) setzeModus('bearbeiten');
      const r = entwurf.uebernimm(quelle);
      kiMarken = new Map();
      for (const id of Object.keys(r.seiten)) if (r.seiten[id].ids.length) kiMarken.set(id, new Set(r.seiten[id].ids));
      global.clearTimeout(kiMarkenTimer);
      if (kiMarken.size) kiMarkenTimer = global.setTimeout(() => { kiMarken = new Map(); zeichne(); }, KI_MARKE_MS);
      zeigeKopfFelder();
      geaendert();
      const teile = [];
      const schaltungen = [];
      for (const id of ['eigen', 'muster']) {
        const x = r.seiten[id];
        const z = [];
        if (x.neu) z.push(x.neu + ' neu');
        if (x.geaendert) z.push(x.geaendert + ' geändert');
        if (x.entfernt) z.push(x.entfernt + ' entfernt');
        if (z.length) { teile.push(`${SEITENNAME[id]} (${z.join(', ')})`); schaltungen.push(id); }
      }
      for (const f of r.felder) if (KI_FELDER[f]) teile.push(KI_FELDER[f]);
      let text = teile.length ? `Die KI hat geändert: ${teile.join('; ')}.` : 'Die KI hat den Entwurf neu geschickt; es gab nichts zu ändern.';
      if (schaltungen.length) text += ` Strg+Z nimmt die Änderung an der Schaltung zurück${schaltungen.length > 1 ? ' (je Seite)' : ''}.`;
      if (r.hinweise.length) text += ' ' + r.hinweise.join(' ');
      setzeKopfMeldung(text, false);
      return r;
    }

    /** Kopiert die Schaltung der einen Seite auf die andere und zeigt diese; ist sie nicht leer, fragt vorher ein Fenster. */
    function uebernehmen(von, nach) {
      if (k.sim) return;
      const tu = () => {
        if (!satz.uebernimm(von, nach)) return;
        wechsleSeite(nach);
        auswahl.leere();
        geaendert();
        einpassen(true);
        setzeKopfMeldung(UEBERNOMMEN[von + '>' + nach] + ' Strg+Z nimmt es zurück.', false);
      };
      if (!satz.finde(nach).modell.bloecke.length) { tu(); return; }
      frage(`${SEITENNAME[nach]} ersetzen`, `Die ${SEITENNAME[nach]} ist nicht leer. Sie wird durch die Schaltung der Seite „${SEITENNAME[von]}“ ersetzt. Auf der ${SEITENNAME[nach]} nimmt Strg+Z das zurück.`, 'Ersetzen', tu);
    }

    /** Startet den Editor im Erstellmodus mit einer anderen Quelle (Neu, Laden, Vorlage); der alte Editor wird abgebaut. */
    function neustart(quelle, text) {
      k.beende();
      // Die Einführung gilt dem Öffnen der Seite, nicht jedem Neu oder Öffnen.
      LogoEditor.starte(k.container, quelle, { ...optionen, startMeldung: text || '', einfuehrung: false });
    }

    /**
     * Einführung beim Öffnen des Erstellmodus (Option `einfuehrung`): die drei Dinge, die Lehrkräfte sonst übersehen.
     * Ein Fenster statt einer Meldung im Kopf, weil es vor dem ersten Klick gelesen werden soll; Neu und Öffnen zeigen es nicht.
     */
    function zeigeEinfuehrung() {
      const ok = h('button', { type: 'button', class: 'le-knopf le-knopf-ok', text: 'Verstanden' });
      ok.addEventListener('click', schliesseDialog);
      oeffneDialog('So arbeitest du mit dem Editor', h('div', { class: 'le-dialog-inhalt' },
        h('p', { class: 'le-frage-text', text: 'Mit den Knöpfen „Ausgangsstellung“ und „Musterlösung“ schaltest du hin und her zwischen der Aufgabe, mit der die Schüler beginnen, und der Musterlösung.' }),
        h('p', { class: 'le-frage-text', text: 'Baue zuerst die Musterlösung, übernimm sie dann mit „Musterlösung als Ausgangsstellung“ und lösche dort alles, was die Schüler selbst bauen sollen.' }),
        h('p', { class: 'le-frage-text', text: 'Stelle mit den Häkchen oben unter „Für Schüler freigeben“ ein, welche Knöpfe die Schüler bekommen, z. B. „Lösung prüfen“ oder „Musterlösung“; das „?“ daneben erklärt jedes Häkchen.' }),
        h('div', { class: 'le-form-knoepfe' }, ok)), true);
      ok.focus({ preventScroll: true });
    }

    function leseDatei(datei) {
      const fehler = (text) => setzeKopfMeldung(text, true);
      EditorTeile.leseDatei(datei, (text) => {
        let daten;
        try {
          daten = JSON.parse(text.replace(/^\uFEFF/, ''));
        } catch (f) {
          fehler(`„${datei.name}“ ist keine gültige JSON-Datei (${f.message}).`);
          return;
        }
        const erkannt = daten && typeof daten === 'object' && !Array.isArray(daten)
          && ['titel', 'eingaenge', 'ausgangsstellung', 'musterloesung'].some((k) => k in daten);
        if (!erkannt) { fehler(`„${datei.name}“ ist weder ein Entwurf (*.entwurf.json) noch eine aufgabe.json.`); return; }
        neustart(daten, `„${datei.name}“ geladen.`);
      }, fehler);
    }

    /** „Fertig – an die KI geben“: schickt den Entwurf an beiFertig; bei einem Fehler bleibt er stehen und nichts geht verloren. */
    function gibAnKi() {
      const stand = entwurf.exportiere();
      const schluessel = entwurf.schluessel();
      anKiLaeuft = true;
      setzeKopfMeldung('Der Entwurf wird an die KI gegeben …', false);
      Promise.resolve().then(() => optionen.beiFertig(stand)).then(
        () => { basis = schluessel; },
        (f) => setzeKopfMeldung(`Der Entwurf konnte nicht an die KI gegeben werden: ${f && f.message ? f.message : f} Er bleibt hier erhalten; versuche es noch einmal.`, true),
      ).then(() => { anKiLaeuft = false; aktualisiereAnzeige(); });
    }

    function brecheAb() {
      const tu = () => Promise.resolve().then(() => optionen.beiAbbruch()).catch((f) => setzeKopfMeldung(`Das Abbrechen ist nicht gelungen: ${f && f.message ? f.message : f}`, true));
      if (!veraendert()) { tu(); return; }
      frage('Abbrechen', 'Die Änderungen gehen verloren, und die KI bekommt keinen Entwurf.', 'Verwerfen und abbrechen', tu);
    }

    function schreibeDatei() {
      // Stand und Schlüssel gehören zusammen: Was während des Speicherdialogs geändert wird, gilt als ungespeichert.
      const schluessel = entwurf.schluessel();
      const datei = { name: dateiname(entwurf.titel), text: formatiereJson(entwurf.exportiere()) + '\n', mime: 'application/json' };
      k.ablageUi.speichereUnterNamen(datei, {
        erstellen: true,
        gespeichert: (name, heruntergeladen) => {
          basis = schluessel;
          setzeKopfMeldung(heruntergeladen
            ? 'Gespeichert als ' + name + ' im Download-Ordner. Sag der KI: Entwurf liegt im Download-Ordner.'
            : 'Gespeichert als ' + name + '. Sag der KI, in welchem Ordner der Entwurf liegt.', false);
        },
        misslungen: () => setzeKopfMeldung('Das Speichern ist nicht gelungen.', true),
      });
    }

    /** „Für die KI speichern“: Gibt es Auffälligkeiten, zeigt ein Fenster sie zuerst; gespeichert werden darf trotzdem. */
    function speichern() {
      const hinweise = entwurf.hinweise();
      const tu = anKi ? gibAnKi : schreibeDatei;
      if (!hinweise.length) { tu(); return; }
      frage(anKi ? 'Vor dem Weitergeben' : 'Vor dem Speichern', `Das fällt auf. Du kannst trotzdem ${anKi ? 'weitergeben' : 'speichern'}; die KI fragt dann nach, was fehlt.`, anKi ? 'Trotzdem an die KI geben' : 'Trotzdem speichern', tu,
        h('ul', { class: 'le-ek-hinweise' }, ...hinweise.map((t) => h('li', { text: t }))), 'Zurück zum Bearbeiten');
    }

    /** Verlässt der Benutzer die Seite mit Ungespeichertem, warnt der Browser. */
    function vorVerlassen(e) {
      if (!veraendert()) return undefined;
      e.preventDefault();
      e.returnValue = '';
      return '';
    }

    function dateiEintraege() {
      const beispiele = optionen.beispiele || global.LOGO_BEISPIELE || {};
      const eintraege = [
        { text: 'Neu', titel: 'Eine leere Aufgabe beginnen', tu: () => frageWennVeraendert(() => neustart({}, 'Neue, leere Aufgabe.')) },
        { text: 'Öffnen …', kuerzel: 'Strg+O', titel: 'Einen Entwurf (*.entwurf.json) oder eine aufgabe.json öffnen', tu: () => frageWennVeraendert(() => ek.datei.click()) },
      ];
      const namen = Object.keys(beispiele);
      if (namen.length) {
        eintraege.push({
          text: 'Beispiel öffnen', titel: 'Eine Beispielaufgabe als Vorlage öffnen (sie wird kopiert, das Beispiel bleibt unverändert)',
          unter: namen.map((n) => ({ text: beispiele[n].titel || n, tu: () => frageWennVeraendert(() => neustart(klon(beispiele[n]), `Beispiel „${beispiele[n].titel || n}“ als Vorlage geöffnet.`)) })),
        });
      }
      eintraege.push({ trenner: true }, anKi
        ? { text: 'Fertig – an die KI geben', kuerzel: 'Strg+S', titel: 'Gibt den Entwurf an die KI und beendet den Editor', aus: anKiLaeuft, grund: 'Der Entwurf wird gerade an die KI gegeben.', tu: speichern }
        : { text: 'Speichern', kuerzel: 'Strg+S', titel: 'Speichert den Entwurf als Datei *.entwurf.json, die die KI liest', tu: speichern });
      eintraege.push({ trenner: true }, ...ablage.dateiEintraegeZwischenablage({ angezeigteSeite: true, sim: k.sim, kopieren: () => k.kopiereStand(), laden: () => k.ladeAusZwischenablage() }));
      return eintraege;
    }

    function verdrahteKopf() {
      ek.titel.addEventListener('input', () => { entwurf.titel = ek.titel.value; kopfMeldung = ''; kopfFehler = false; aktualisiereAnzeige(); });
      ek.text.addEventListener('input', () => { entwurf.aufgabentext = ek.text.value; kopfMeldung = ''; kopfFehler = false; aktualisiereAnzeige(); });
      ek.textMehr.addEventListener('click', () => {
        const auf = ek.text.rows === 2;
        ek.text.rows = auf ? 8 : 2;
        ek.textMehr.textContent = auf ? 'Text zuklappen' : 'Text aufklappen';
        ek.textMehr.setAttribute('aria-expanded', auf ? 'true' : 'false');
      });
      const schalter = (feldName, element) => element.addEventListener('change', () => {
        entwurf.anzeige[feldName] = element.checked;
        kopfMeldung = ''; kopfFehler = false;
        aktualisiereAnzeige();
        zeichneRueckmeldung();   // die Zeile „Schüler sehen diese Rückmeldung nicht“ der Seite „Ausprobieren“
      });
      schalter('feedback', ek.feedback);
      schalter('musterloesung', ek.muster);
      schalter('export', ek.export);
      schalter('zwischenablage', ek.zwischenablage);
      if (ek.zeit) ek.zeit.addEventListener('change', () => {
        const grund = ek.zeit.checked ? '' : zeitGesperrtGrund();
        if (grund) {
          ek.zeit.checked = true;
          setzeKopfMeldung(grund + ' Lösche ihn zuerst.', true);
          return;
        }
        // Leiste und Uhr folgen der Freigabe; eine laufende Simulation endet, weil sie sich unter ihr ändert.
        if (k.sim) setzeModus('bearbeiten');
        entwurf.zeitbausteine = ek.zeit.checked;
        kopfMeldung = ''; kopfFehler = false;
        aktualisiereAnzeige();
      });
      ek.sperre.addEventListener('change', () => {
        entwurf.vorgabeGesperrt = ek.sperre.checked;
        kopfMeldung = ''; kopfFehler = false;
        aktualisiereAnzeige();
      });
      ek.datei.addEventListener('change', () => {
        const datei = ek.datei.files && ek.datei.files[0];
        ek.datei.value = '';                                   // dieselbe Datei darf noch einmal gewählt werden
        if (datei) leseDatei(datei);
      });
      if (ek.abbrechen) ek.abbrechen.addEventListener('click', brecheAb);
      if (ek.fertig) ek.fertig.addEventListener('click', speichern);
      // Die Hostseite entscheidet, ob der Browser beim Verlassen warnt (die Erstellseite will es, eine eingebettete Seite nicht).
      if (optionen.warnungBeimVerlassen === true) {
        global.addEventListener('beforeunload', vorVerlassen);
        aufraeumer.push(() => global.removeEventListener('beforeunload', vorVerlassen));
      }
    }

    /** Einführung beim Start (Option `einfuehrung`) und die Meldung an die Seite, dass der Editor steht. */
    function starteFertig(editor) {
      if (optionen.einfuehrung === true) zeigeEinfuehrung();
      if (typeof optionen.beiStart === 'function') {
        try { optionen.beiStart(editor); } catch (fehler) { console.error('LogoEditor: beiStart', fehler); }
      }
    }

    return {
      seitenwahl, pruefHinweis, band: erstellBand, kopf: erstellKopf, dateiwahl: ek.datei,
      aktualisiere, legeProbeAn, statusText, zeichneKiMarken, vergissMeldung, verdrahteSeiten, verdrahteKopf, dateiEintraege,
      veraendert, starteFertig,
      /** Die Entwurfsdatei für editor.entwurf(). */
      entwurfDatei: () => entwurf.exportiere(),
      uebernimmEntwurf: uebernimmKiEntwurf,
      meldung: (text, fehler) => setzeKopfMeldung(text, fehler),
      /** Was die Debug-Informationen zusätzlich nennen. */
      debugStand: () => ({ kopfmeldung: kopfMeldung || null, veraendertSeitSpeichern: veraendert(), anKiLaeuft }),
      /** Baut ab, was nicht an den Aufräumern des Editors hängt. */
      beende: () => global.clearTimeout(kiMarkenTimer),
    };
  }

  LogoEditor.erstellen = { Entwurf, baue };
  Object.assign(LogoEditor._modell, { ErstellModell, ProbeModell, Entwurf });
})(typeof window !== 'undefined' ? window : globalThis);
