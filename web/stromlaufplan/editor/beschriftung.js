/*
 * Die Regeln der Beschriftung im Stromlaufplan-Editor (global PlanBeschriftung), rein und ohne Oberfläche: die Stufen
 * der Aufgabe, die Vorschläge für Kennzeichen und Anschlussbezeichnungen und die Plätze der Beschriftungen am Bauteil und
 * der Strompfadnummern.
 * Läuft im Browser und in QuickJS. Wird nach kern/plan-bibliothek.js und vor editor/modell.js geladen.
 *
 * Alle Funktionen nehmen die Bauteile eines Modells (PlanModell.bauteile: Einträge mit bmk, anschluesse und lage) und
 * ändern nichts. Eingaben prüft der Editor an seiner Grenze; hier gilt, was PlanSim.lies schon für gültig hält.
 *
 *   KENNZEICHEN_BUCHSTABEN              die Buchstaben der Auswahlliste für Kennzeichen (richtige und falsche gemischt)
 *   erlaubteStufen(gruppe)              die Stufen, die der Editor für die Gruppe anbietet (für Anschlüsse keine Auswahlliste)
 *   stufen(beschriftung, erstellen)     { kennzeichen, anschluesse, strompfade }: die Stufen aus `aufgabe.beschriftung`;
 *                                       was fehlt, unbekannt oder nicht angeboten ist, bekommt die Vorgabe (freitext,
 *                                       freitext, automatisch). Im Erstellmodus gilt für Kennzeichen immer auswahlliste
 *                                       und für Anschlüsse freitext, beide vorbelegt; die Strompfade folgen der Aufgabe,
 *                                       damit die Lehrkraft die Nummern für die Musterlösung eintragen kann.
 *   kennzeichenSchluessel(bmk)          das Kennzeichen, wie es verglichen wird: ohne Leerraum am Rand und ohne
 *                                       führendes „-“ (docs/adr/0017-ein-kennzeichen-ein-betriebsmittel.md)
 *   zerlegeKennzeichen(bmk)             { buchstabe, nummer (Text) } für die Form Buchstabe und Zahl, sonst null
 *   hauptsymbolVon(bauteile, bmk)       das Hauptsymbol (Bauteil mit Antrieb) mit diesem Kennzeichen oder null
 *   vorschlagKennzeichen(bauteile, typ) bei einem Hauptsymbol der erste erlaubte Buchstabe mit der nächsten freien Zahl
 *                                       („Q1“); bei einem Kontakt und bei allem ohne Kennbuchstaben ''
 *   nummerFrei(bauteile, buchstabe)     die kleinste Zahl ab 1, die kein Kennzeichen mit diesem Buchstaben trägt (eine
 *                                       Anlagenziffer davor, „1Q1“, zählt nicht)
 *   gehoertZuKandidaten(bauteile)       [{ bmk, id, name }]: die Betriebsmittel, zu denen ein Kontakt gehören kann (je
 *                                       Kennzeichen das erste Hauptsymbol; Verbraucher haben keine Kontakte), in der
 *                                       Reihenfolge der Bauteile
 *   vorschlagGehoertZu(bauteile)        der letzte Kandidat oder null: Kontakte hängen meist an dem, was zuletzt gesetzt wurde
 *   kennzeichenImPlan(bauteile, ausser) die verschiedenen Kennzeichen des Plans ohne das Bauteil `ausser` (Kennung), in der
 *                                       Reihenfolge der Bauteile: die Vorschläge beim Eintippen
 *   artGleich(bauteile, typ)            [{ bmk, id, name }]: die Kennzeichen vorhandener Hauptsymbole derselben Art
 *                                       (derselbe Antrieb) wie `typ`, für Hand- und Sensorbetätigung, die sich ein
 *                                       Kennzeichen teilen dürfen
 *   polPaare(typ)                       [{ pol, o, u }]: die Anschlussschlüssel je Pol, o der erste, u der zweite
 *   anschlussVorschlag(bauteile, b)     { schlüssel: Bezeichnung }: die Bezeichnungen nach Regel (spule A1/A2, haupt je
 *                                       Pol 2k-1/2k, Hilfskontakte mit der nächsten freien Ordnungsziffer des
 *                                       Betriebsmittels, Motorschutzrelais 95-96 und 97-98); leer bei Symbolen ohne Regel
 *                                       oder wenn alle Ordnungsziffern vergeben sind
 *   startwerte(bauteile, typ, stufen, erstellen)  { bmk, anschluesse }: was ein neues Bauteil des Typs an Beschriftung
 *                                       mitbekommt (Felder, die es nicht gibt, fehlen). Bei der Stufe „automatisch“ die
 *                                       Vorschläge für Kennzeichen und Bezeichnungen; im Erstellmodus immer, damit die
 *                                       Auswahllisten (stufen) schon den Vorschlag zeigen und die Lehrkraft ihn nur
 *                                       korrigiert. Ein Kontakt bekommt das Kennzeichen des zuletzt gesetzten
 *                                       Betriebsmittels (vorschlagGehoertZu); `stufen` ist das Ergebnis von `stufen`
 *   kennzeichenFormFehler(buchstabe, nummer)  der Satz, wenn die zwei Felder der Auswahlliste kein Kennzeichen ergeben
 *                                       (Buchstabe ohne Zahl, Zahl ohne Buchstabe, keine Ziffern), sonst ''; beide leer ist kein Fehler
 *   zeitLesen(text)                     { wert, fehler } für das Feld „Zeit in Sekunden“ (Komma oder Punkt): leer ist
 *                                       wert null (Zeit entfernen), eine Zahl über 0 ihr Wert, sonst `fehler` (ein Satz)
 *   marken(b, k, breite)                die Beschriftungen des Bauteils `b` mit ihrem Platz und Rechteck, siehe unten
 *   anschlussPlaetze(b, k)              [{ key, x, y, anker }]: wo die Bezeichnung jedes Anschlusses ohne Versatz steht
 *                                       (Grundlinie), in der Reihenfolge der Anschlüsse des Typs
 *   anschlussBild(b, k)                 die Zeichnung des Symbols mit einem Eingabefeld je Anschluss für „Eigenschaften“:
 *                                       { zoom, breite, hoehe, versatz: [x, y], felder: [{ key, x, y, breite, hoehe }] } in
 *                                       Bildschirmpixeln; `versatz` ist die Lage des Ursprungs des Bauteils, die Felder
 *                                       stehen dort, wo die Bezeichnung im Plan steht
 *   strompfadPlatz(bauteile, leitungen, zweig)  { x, y }: rechtes Ende und Grundlinie der Nummer des Zweigs (aus
 *                                       PlanSim.zweige), links neben der Leitung dort, wo der Zweig oben beginnt
 *   strompfadNummern(plan, stufe, spielraum)  [{ x, y, text, index, zweig, neuX }] von links nach rechts: welche Nummer wo
 *                                       steht. `plan` ist { bauteile, leitungen, strompfade, zweige }. Stufe „automatisch“: je
 *                                       Zweig die berechnete. „von_hand“: je Zweig die gespeicherte oder eine leere (`index` −1,
 *                                       neue Nummern bekommen die Stelle `neuX`); gespeicherte, die zu keinem Zweig oder zu
 *                                       einem schon nummerierten gehören, stehen über dem Plan (`zweig` null)
 *
 * Marken: Jede Beschriftung ist ein eigener verschiebbarer Text. `marken` liefert sie in der Reihenfolge Kennzeichen,
 * freier Text, Anschlussbezeichnungen als [{ name, zeilen, klasse, schrift, x, y, anker, abstand, x1, y1, x2, y2 }]:
 * `name` ist 'bmk', 'text' oder der Anschlussschlüssel (der Schlüssel in `b.lage`), `x`, `y` die erste Grundlinie nach
 * Versatz, `x1`…`y2` das Rechteck, das der Text deckt. `k` ist das Rechteck um das Symbol (PlanSymbole.begrenzung),
 * `breite(text, schrift, fett)` die Textbreite. Der Platz ohne Versatz hängt nur vom Bauteil ab, nie von seinen
 * Nachbarn, damit ein gespeicherter Versatz beim Verschieben anderer Bauteile gültig bleibt. Die Texte stehen in
 * jeder Drehung aufrecht; ihr Platz folgt dem gedrehten Rechteck des Symbols.
 *   Kennzeichen   links vom Symbol auf halber Höhe, fett, rechtsbündig am Rand des Symbols
 *   freier Text   über dem Symbol links neben dem oberen Anschluss, kleiner und grau, rechtsbündig. Dort stehen weder die
 *                 Bezeichnungen noch die Kennzeichen der Nachbarspalten (sie liegen auf halber Höhe und unter dem oberen
 *                 Anschluss), und die senkrechten Leitungen laufen mit Abstand daneben.
 *   Anschlüsse    am Anschluss innen auf der Seite des Symbols neben der Leitung (bei gedrehtem Symbol über der Leitung)
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  if (!Bib) throw new Error('PlanBeschriftung: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');

  const KENNZEICHEN_BUCHSTABEN = ['B', 'E', 'F', 'K', 'M', 'P', 'Q', 'S'];
  const SCHRIFT_BMK = 12;
  const SCHRIFT_TEXT = 10;
  const SCHRIFT_ANSCHLUSS = 10;
  const ZEILE_TEXT = 11;
  const RAND_LINKS = 6;

  const hat = Bib.hat;

  // Die Stufentabelle des Kerns führt für Anschlüsse auch die Auswahlliste; der Editor bietet sie nicht an.
  const erlaubteStufen = (gruppe) => Bib.BESCHRIFTUNG_STUFEN[gruppe].erlaubt;

  function stufen(beschriftung, erstellen) {
    const aus = Bib.beschriftungsstufen(beschriftung);
    Object.keys(aus).forEach((gruppe) => {
      if (erlaubteStufen(gruppe).indexOf(aus[gruppe]) < 0) aus[gruppe] = Bib.BESCHRIFTUNG_STUFEN[gruppe].vorgabe;
    });
    if (erstellen) {
      aus.kennzeichen = 'auswahlliste';
      aus.anschluesse = 'freitext';
    }
    return aus;
  }

  // ------------------------------------------------------------------
  // Kennzeichen
  // ------------------------------------------------------------------
  const kennzeichenSchluessel = Bib.kennzeichenSchluessel;
  const zerlegeKennzeichen = Bib.zerlegeKennzeichen;

  function hauptsymbolVon(bauteile, bmk) {
    const schluessel = kennzeichenSchluessel(bmk);
    if (schluessel === '') return null;
    const treffer = bauteile.find((b) => {
      const e = Bib.eintrag(b.typ);
      return !!e && e.antrieb !== null && kennzeichenSchluessel(b.bmk) === schluessel;
    });
    return treffer || null;
  }

  function nummerFrei(bauteile, buchstabe) {
    const belegt = {};
    bauteile.forEach((b) => {
      const z = zerlegeKennzeichen(b.bmk);
      if (z && z.buchstabe === buchstabe) belegt[parseInt(z.nummer, 10)] = true;
    });
    let n = 1;
    while (belegt[n]) n++;
    return n;
  }

  function vorschlagKennzeichen(bauteile, typ) {
    const e = Bib.eintrag(typ);
    if (!e || e.antrieb === null || !Array.isArray(e.buchstaben) || e.buchstaben.length === 0) return '';
    return e.buchstaben[0] + nummerFrei(bauteile, e.buchstaben[0]);
  }

  /** Je Kennzeichen das erste Hauptsymbol, das ein Kandidat für `passt` ist. */
  function hauptsymbolKandidaten(bauteile, passt) {
    const gesehen = {};
    const aus = [];
    bauteile.forEach((b) => {
      const e = Bib.eintrag(b.typ);
      const schluessel = kennzeichenSchluessel(b.bmk);
      if (!e || e.antrieb === null || schluessel === '' || hat(gesehen, schluessel) || !passt(e)) return;
      gesehen[schluessel] = true;
      aus.push({ bmk: schluessel, id: b.id, name: e.name });
    });
    return aus;
  }

  function gehoertZuKandidaten(bauteile) {
    return hauptsymbolKandidaten(bauteile, (e) => e.rolle !== 'verbraucher');
  }

  function vorschlagGehoertZu(bauteile) {
    const liste = gehoertZuKandidaten(bauteile);
    return liste.length > 0 ? liste[liste.length - 1] : null;
  }

  function kennzeichenImPlan(bauteile, ausser) {
    const aus = [];
    bauteile.forEach((b) => {
      const schluessel = kennzeichenSchluessel(b.bmk);
      if (b.id !== ausser && schluessel !== '' && aus.indexOf(schluessel) < 0) aus.push(schluessel);
    });
    return aus;
  }

  function artGleich(bauteile, typ) {
    const art = Bib.eintrag(typ);
    if (!art || art.antrieb === null) return [];
    return hauptsymbolKandidaten(bauteile, (e) => e.antrieb === art.antrieb);
  }

  // ------------------------------------------------------------------
  // Anschlussbezeichnungen
  // ------------------------------------------------------------------
  const polPaare = Bib.polPaare;

  /** Die Art des Betriebsmittels, zu dem das Bauteil gehört: sein eigener Antrieb, sonst der des Hauptsymbols mit seinem Kennzeichen. */
  function antriebVon(bauteile, b) {
    const e = Bib.eintrag(b.typ);
    if (e && e.antrieb !== null) return e.antrieb;
    const haupt = hauptsymbolVon(bauteile, b.bmk);
    const h = haupt ? Bib.eintrag(haupt.typ) : null;
    return h ? h.antrieb : null;
  }

  /** Die Ordnungsziffern (1 bis 9), die andere Hilfskontakte desselben Betriebsmittels schon tragen. */
  function belegteOrdnungsziffern(bauteile, b) {
    const schluessel = kennzeichenSchluessel(b.bmk);
    const belegt = {};
    if (schluessel === '') return belegt;
    bauteile.forEach((o) => {
      const e = Bib.eintrag(o.typ);
      if (o.id === b.id || !e || (e.anschlussregel !== 'hilfs' && e.anschlussregel !== 'hilfs_verzoegert')) return;
      if (kennzeichenSchluessel(o.bmk) !== schluessel) return;
      ['o', 'u'].forEach((k) => {
        const m = /^([1-9])[0-9]$/.exec(o.anschluesse && typeof o.anschluesse[k] === 'string' ? o.anschluesse[k] : '');
        if (m) belegt[Number(m[1])] = true;
      });
    });
    return belegt;
  }

  function anschlussVorschlag(bauteile, b) {
    const e = Bib.eintrag(b.typ);
    const aus = {};
    if (!e || !e.anschlussregel || e.anschlussregel === 'fest') return aus;
    const regel = Bib.ANSCHLUSSREGELN[e.anschlussregel];
    if (e.anschlussregel === 'spule') {
      const paar = regel.paare[0].split('-');
      aus.o = paar[0];
      aus.u = paar[1];
      return aus;
    }
    if (e.anschlussregel === 'haupt') {
      polPaare(b.typ).forEach((p) => {
        const paar = regel.paare[p.pol - 1].split('-');
        aus[p.o] = paar[0];
        aus[p.u] = paar[1];
      });
      return aus;
    }
    const antrieb = antriebVon(bauteile, b);
    const besonders = antrieb !== null && hat(regel.besonders, antrieb) ? regel.besonders[antrieb] : null;
    if (besonders) {
      aus.o = besonders[e.ruhe][0];
      aus.u = besonders[e.ruhe][1];
      return aus;
    }
    const belegt = belegteOrdnungsziffern(bauteile, b);
    let ziffer = 1;
    while (ziffer <= 9 && belegt[ziffer]) ziffer++;
    if (ziffer > 9) return aus;
    const funktion = regel.funktion[e.ruhe];
    aus.o = String(ziffer) + funktion[0];
    aus.u = String(ziffer) + funktion[1];
    return aus;
  }

  function startwerte(bauteile, typ, stufenDerAufgabe, erstellen) {
    const e = Bib.eintrag(typ);
    const felder = {};
    if (!e || e.rolle === 'text' || e.rolle === 'quelle') return felder;
    let bmk = '';
    if (erstellen || stufenDerAufgabe.kennzeichen === 'automatisch') {
      if (e.antrieb !== null) bmk = vorschlagKennzeichen(bauteile, typ);
      else {
        const g = vorschlagGehoertZu(bauteile);
        bmk = g ? g.bmk : '';
      }
      if (bmk !== '') felder.bmk = bmk;
    }
    if (erstellen || stufenDerAufgabe.anschluesse === 'automatisch') {
      const vorlaeufig = { id: '', typ: typ, x: 0, y: 0, dreh: 0, bmk: bmk, anschluesse: {}, lage: {} };
      const an = anschlussVorschlag(bauteile, vorlaeufig);
      if (Object.keys(an).length > 0) felder.anschluesse = an;
    }
    return felder;
  }

  // ------------------------------------------------------------------
  // Plätze der Beschriftungen
  // ------------------------------------------------------------------
  function versatzVon(b, name) {
    const lage = b.lage || {};
    return hat(lage, name) && Array.isArray(lage[name]) && lage[name].length === 2 ? lage[name] : [0, 0];
  }

  function marke(b, name, zeilen, klasse, schrift, x, y, anker, abstand, breite, fett) {
    const v = versatzVon(b, name);
    const px = x + v[0];
    const py = y + v[1];
    let weit = 0;
    zeilen.forEach((z) => {
      weit = Math.max(weit, breite(z, schrift, fett));
    });
    const x1 = anker === 'end' ? px - weit : px;
    return {
      name: name, zeilen: zeilen, klasse: klasse, schrift: schrift, x: px, y: py, anker: anker, abstand: abstand,
      x1: x1, y1: py - 0.8 * schrift, x2: x1 + weit, y2: py + 0.25 * schrift + abstand * (zeilen.length - 1),
    };
  }

  function anschlussPlaetze(b, k) {
    const mitte = (k.y1 + k.y2) / 2;
    const mitteX = (k.x1 + k.x2) / 2;
    const waagerecht = b.dreh === 90 || b.dreh === 270;
    return Bib.anschlussLagen(b).map((a) => {
      if (!waagerecht) return { key: a.key, x: a.x + 4, y: a.y < mitte ? a.y + 11 : a.y - 4, anker: 'start' };
      const rechts = a.x > mitteX;
      return { key: a.key, x: rechts ? a.x - 4 : a.x + 4, y: a.y - 4, anker: rechts ? 'end' : 'start' };
    });
  }

  // Vergrößert, damit die Felder zweier Pole (20 Pixel im Plan) nebeneinander passen.
  const BILD_ZOOM = 2.8;
  const BILD_FELD = { breite: 44, hoehe: 24 };
  const BILD_RAND = 4;

  function anschlussBild(b, k) {
    const felder = anschlussPlaetze(b, k).map((p) => {
      const x = (p.x - b.x) * BILD_ZOOM;
      const mitte = (p.y - b.y - 0.35 * SCHRIFT_ANSCHLUSS) * BILD_ZOOM;
      return { key: p.key, x: p.anker === 'end' ? x - BILD_FELD.breite : x, y: mitte - BILD_FELD.hoehe / 2, breite: BILD_FELD.breite, hoehe: BILD_FELD.hoehe };
    });
    const x1 = Math.min((k.x1 - b.x) * BILD_ZOOM, ...felder.map((f) => f.x)) - BILD_RAND;
    const y1 = Math.min((k.y1 - b.y) * BILD_ZOOM, ...felder.map((f) => f.y)) - BILD_RAND;
    const x2 = Math.max((k.x2 - b.x) * BILD_ZOOM, ...felder.map((f) => f.x + f.breite)) + BILD_RAND;
    const y2 = Math.max((k.y2 - b.y) * BILD_ZOOM, ...felder.map((f) => f.y + f.hoehe)) + BILD_RAND;
    felder.forEach((f) => {
      f.x -= x1;
      f.y -= y1;
    });
    return { zoom: BILD_ZOOM, breite: x2 - x1, hoehe: y2 - y1, versatz: [-x1, -y1], felder: felder };
  }

  // ------------------------------------------------------------------
  // Plätze der Strompfadnummern
  // ------------------------------------------------------------------
  /** So viel senkrechtes Stück braucht die Nummer unter dem Abknicken, ohne in das Symbol zu ragen. */
  const NUMMER_PLATZ = 20;

  function strompfadPlatz(bauteile, leitungen, zweig) {
    // Der oberste Anschluss des Zweigs, bei mehreren Polen der linke.
    let start = null;
    bauteile.forEach((b) => {
      if (zweig.bauteile.indexOf(b.id) < 0) return;
      Bib.anschlussLagen(b).forEach((a) => {
        if (!start || a.y < start.y || (a.y === start.y && a.x < start.x)) start = a;
      });
    });
    const senkrecht = [];
    leitungen.forEach((l) => {
      const z = Array.isArray(l.punkte) ? l.punkte : [];
      for (let i = 1; i < z.length; i++) {
        if (z[i - 1][0] === start.x && z[i][0] === start.x) senkrecht.push([Math.min(z[i - 1][1], z[i][1]), Math.max(z[i - 1][1], z[i][1])]);
      }
    });
    // Senkrecht nach oben, so weit die Leitung reicht: bis zum Abknicken oder zur Schiene.
    let oben = start.y;
    let weiter = true;
    while (weiter) {
      weiter = false;
      senkrecht.forEach((st) => {
        if (st[0] < oben && st[1] >= oben) {
          oben = st[0];
          weiter = true;
        }
      });
    }
    return { x: start.x - 5, y: start.y - oben >= NUMMER_PLATZ ? oben + 15 : oben - 4 };
  }

  /** Grundlinie einer gespeicherten Nummer, die keinen Platz an einem Strompfad hat: über dem Plan. */
  const OHNE_ZWEIG_Y = -4;

  /** Der Index des nächsten Zweigs, in dessen Ausdehnung (plus Spielraum) die Stelle x liegt, sonst −1; wie bei der Formregel. */
  function zweigBei(zweige, x, spielraum) {
    let beste = -1;
    let abstand = spielraum + 1;
    zweige.forEach((z, i) => {
      const d = Math.max(z.x1 - x, x - z.x2, 0);
      if (d < abstand) {
        beste = i;
        abstand = d;
      }
    });
    return beste;
  }

  function strompfadNummern(plan, stufe, spielraum) {
    const orte = plan.zweige.map((z) => strompfadPlatz(plan.bauteile, plan.leitungen, z));
    if (stufe !== 'von_hand') {
      return plan.zweige.map((z, i) => ({ x: orte[i].x, y: orte[i].y, text: z.nr, index: -1, zweig: z.nr, neuX: null }));
    }
    const eigene = plan.zweige.map(() => -1);
    const uebrige = [];
    plan.strompfade.forEach((n, index) => {
      const i = zweigBei(plan.zweige, n.x, spielraum);
      if (i >= 0 && eigene[i] < 0) eigene[i] = index;
      else uebrige.push({ x: n.x + 14, y: OHNE_ZWEIG_Y, text: String(n.nr), index: index, zweig: null, neuX: null });
    });
    const nummerVon = (index) => (index < 0 ? '' : String(plan.strompfade[index].nr));
    const aus = plan.zweige.map((z, i) => ({
      x: orte[i].x, y: orte[i].y, text: nummerVon(eigene[i]), index: eigene[i], zweig: z.nr,
      neuX: Math.round((z.x1 + z.x2) / 2 / Bib.RASTER) * Bib.RASTER,
    }));
    return aus.concat(uebrige).sort((a, b) => a.x - b.x);
  }

  function marken(b, k, breite) {
    const e = Bib.eintrag(b.typ);
    const aus = [];
    if (!e || e.rolle === 'quelle' || e.rolle === 'text') return aus;
    const mitte = (k.y1 + k.y2) / 2;
    const links = k.x1 - RAND_LINKS;
    if (typeof b.bmk === 'string' && b.bmk !== '') {
      aus.push(marke(b, 'bmk', [b.bmk], 'sp-bmk', SCHRIFT_BMK, links, mitte + 4, 'end', 0, breite, true));
    }
    if (typeof b.text === 'string' && b.text !== '') {
      const zeilen = b.text.split('\n');
      aus.push(marke(b, 'text', zeilen, 'sp-freitext', SCHRIFT_TEXT, k.x1 - 4, k.y1 - 5 - ZEILE_TEXT * (zeilen.length - 1), 'end', ZEILE_TEXT, breite, false));
    }
    if (e.anschlussregel !== 'fest') {
      anschlussPlaetze(b, k).forEach((p) => {
        const text = b.anschluesse ? b.anschluesse[p.key] : '';
        if (typeof text !== 'string' || text === '') return;
        aus.push(marke(b, p.key, [text], 'sp-anschlusstext', SCHRIFT_ANSCHLUSS, p.x, p.y, p.anker, 0, breite, false));
      });
    }
    return aus;
  }

  function kennzeichenFormFehler(buchstabe, nummer) {
    if (buchstabe === '' && nummer === '') return '';
    if (buchstabe === '') return 'Es fehlt der Kennbuchstabe.';
    if (nummer === '') return 'Es fehlt die Zählnummer.';
    return /^[0-9]+$/.test(nummer) ? '' : 'Die Zählnummer besteht nur aus Ziffern.';
  }

  function zeitLesen(text) {
    const t = String(text).trim().replace(',', '.');
    if (t === '') return { wert: null, fehler: '' };
    const z = Number(t);
    if (!isFinite(z) || z <= 0) return { wert: undefined, fehler: 'Die Zeit ist eine Zahl größer als 0 (Sekunden).' };
    return { wert: z, fehler: '' };
  }

  global.PlanBeschriftung = {
    KENNZEICHEN_BUCHSTABEN, erlaubteStufen, stufen, kennzeichenSchluessel, zerlegeKennzeichen, hauptsymbolVon, vorschlagKennzeichen,
    nummerFrei, gehoertZuKandidaten, vorschlagGehoertZu, kennzeichenImPlan, artGleich, polPaare, anschlussVorschlag, startwerte,
    kennzeichenFormFehler, zeitLesen, marken, anschlussPlaetze, anschlussBild, strompfadPlatz, strompfadNummern,
  };
})(typeof window !== 'undefined' ? window : globalThis);
