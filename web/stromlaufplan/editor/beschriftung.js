/*
 * Die Regeln der Beschriftung im Stromlaufplan-Editor (global PlanBeschriftung), rein und ohne Oberfläche: die Stufen
 * der Aufgabe, die Vorschläge für Kennzeichen und Anschlussbezeichnungen und die Plätze der Beschriftungen am Bauteil.
 * Läuft im Browser und in QuickJS. Wird nach kern/plan-bibliothek.js und vor editor/modell.js geladen.
 *
 * Alle Funktionen nehmen die Bauteile eines Modells (PlanModell.bauteile: Einträge mit bmk, anschluesse und lage) und
 * ändern nichts. Eingaben prüft der Editor an seiner Grenze; hier gilt, was PlanSim.lies schon für gültig hält.
 *
 *   KENNZEICHEN_BUCHSTABEN              die Buchstaben der Auswahlliste für Kennzeichen (richtige und falsche gemischt)
 *   stufen(beschriftung, erstellen)     { kennzeichen, anschluesse, strompfade }: die Stufen aus `aufgabe.beschriftung`;
 *                                       was fehlt oder unbekannt ist, bekommt die Vorgabe (freitext, freitext,
 *                                       automatisch). Im Erstellmodus („Auswahlliste, vorbelegt“) gilt für Kennzeichen
 *                                       und Anschlüsse immer auswahlliste; die Strompfade folgen der Aufgabe, damit die
 *                                       Lehrkraft die Nummern für die Musterlösung eintragen kann.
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
 *   paarText(bezeichnungen, pol)        „a-b“ des Pols, wenn beide Anschlüsse eine Bezeichnung tragen, sonst ''
 *   paarAuswahl(typ, bezeichnungen, pol)  die Auswahlliste des Typs für diesen Pol; ein eingetragenes Paar, das nicht in
 *                                       der Liste steht, kommt vorn dazu. null ohne Liste (Regel `fest` und keine Regel)
 *   kennzeichenFormFehler(buchstabe, nummer)  der Satz, wenn die zwei Felder der Auswahlliste kein Kennzeichen ergeben
 *                                       (Buchstabe ohne Zahl, Zahl ohne Buchstabe, keine Ziffern), sonst ''; beide leer ist kein Fehler
 *   zeitLesen(text)                     { wert, fehler } für das Feld „Zeit in Sekunden“ (Komma oder Punkt): leer ist
 *                                       wert null (Zeit entfernen), eine Zahl über 0 ihr Wert, sonst `fehler` (ein Satz)
 *   marken(b, k, breite)                die Beschriftungen des Bauteils `b` mit ihrem Platz und Rechteck, siehe unten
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

  function stufen(beschriftung, erstellen) {
    const aus = Bib.beschriftungsstufen(beschriftung);
    if (erstellen) {
      aus.kennzeichen = 'auswahlliste';
      aus.anschluesse = 'auswahlliste';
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

  function paarText(bezeichnungen, pol) {
    const o = bezeichnungen && typeof bezeichnungen[pol.o] === 'string' ? bezeichnungen[pol.o] : '';
    const u = bezeichnungen && typeof bezeichnungen[pol.u] === 'string' ? bezeichnungen[pol.u] : '';
    return o !== '' && u !== '' ? o + '-' + u : '';
  }

  function paarAuswahl(typ, bezeichnungen, pol) {
    const e = Bib.eintrag(typ);
    if (!e || !Array.isArray(e.auswahl)) return null;
    const liste = e.auswahl.slice();
    const eingetragen = paarText(bezeichnungen, pol);
    if (eingetragen !== '' && liste.indexOf(eingetragen) < 0) liste.unshift(eingetragen);
    return liste;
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

  function marken(b, k, breite) {
    const e = Bib.eintrag(b.typ);
    const aus = [];
    if (!e || e.rolle === 'quelle' || e.rolle === 'text') return aus;
    const mitte = (k.y1 + k.y2) / 2;
    const mitteX = (k.x1 + k.x2) / 2;
    const links = k.x1 - RAND_LINKS;
    if (typeof b.bmk === 'string' && b.bmk !== '') {
      aus.push(marke(b, 'bmk', [b.bmk], 'sp-bmk', SCHRIFT_BMK, links, mitte + 4, 'end', 0, breite, true));
    }
    if (typeof b.text === 'string' && b.text !== '') {
      const zeilen = b.text.split('\n');
      aus.push(marke(b, 'text', zeilen, 'sp-freitext', SCHRIFT_TEXT, k.x1 - 4, k.y1 - 5 - ZEILE_TEXT * (zeilen.length - 1), 'end', ZEILE_TEXT, breite, false));
    }
    if (e.anschlussregel !== 'fest') {
      const waagerecht = b.dreh === 90 || b.dreh === 270;
      Bib.anschlussLagen(b).forEach((a) => {
        const text = b.anschluesse ? b.anschluesse[a.key] : '';
        if (typeof text !== 'string' || text === '') return;
        let x = a.x + 4;
        let y = a.y < mitte ? a.y + 11 : a.y - 4;
        let anker = 'start';
        if (waagerecht) {
          y = a.y - 4;
          if (a.x > mitteX) {
            x = a.x - 4;
            anker = 'end';
          }
        }
        aus.push(marke(b, a.key, [text], 'sp-anschlusstext', SCHRIFT_ANSCHLUSS, x, y, anker, 0, breite, false));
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
    KENNZEICHEN_BUCHSTABEN, stufen, kennzeichenSchluessel, zerlegeKennzeichen, hauptsymbolVon, vorschlagKennzeichen,
    nummerFrei, gehoertZuKandidaten, vorschlagGehoertZu, artGleich, polPaare, anschlussVorschlag, startwerte, paarText,
    paarAuswahl, kennzeichenFormFehler, zeitLesen, marken,
  };
})(typeof window !== 'undefined' ? window : globalThis);
