/*
 * Die Schaltzeichen des Stromlaufplans (global PlanSymbole): eine Zeichenfunktion je `symbol` der Bauteilbibliothek,
 * gebaut nur mit den Bausteinen von EditorTeile.dom. Derselbe Code zeichnet im Browser echte SVG-Knoten und ohne
 * Browser (Papierfassung, Tests) DruckKnoten. Wird nach gemeinsam/editor/dom.js und kern/plan-bibliothek.js geladen.
 *
 * Maße: Alles liegt auf dem Raster der Bibliothek. Das ungedrehte Symbol steht senkrecht, sein erster Anschluss liegt
 * im Ursprung (0, 0); jede Linie zu einem Anschluss endet genau auf dessen Lage in `PlanBibliothek.anschlussLagen`.
 * Gedreht wird mit einer Transformation der Gruppe (`zeichne`), nie in den Zeichenfunktionen. Schrift im Symbol
 * (Motor, Schiene) wird gegen die Drehung aufgerichtet. Kennzeichen, Anschlussbezeichnungen und freie Texte der Bauteile
 * zeichnet der Editor selbst; links vom Symbol bleibt Platz für das Kennzeichen, rechts von den Anschlüssen für ihre
 * Bezeichnungen.
 *
 * Der Zustand (`zustand`, alles darin ist freiwillig) trägt, was die Simulation zeigt, aus PlanSim.anzeige:
 *   geschlossen  true, wenn der Kontakt oder das Schutzorgan leitet (anzeige.kontakte[id][0]); fehlt es, gilt die
 *                Ruhelage: Schließer offen, Öffner geschlossen, Schmelzsicherung geschlossen (nicht ausgelöst),
 *                Leitungsschutz- und Motorschutzschalter offen
 *   betaetigt    die Hand- oder Sensorbetätigung ist betätigt
 *   erregt       die Spule ist erregt
 *   leuchtet     die Leuchte leuchtet
 *   ausgeloest   das Schutzorgan ist ausgelöst; die Schmelzsicherung zeigt eine Lücke, die Marke „✕ ausgelöst“ daneben
 *                zeichnet die Simulation (sim-modus.js)
 *   motor        { laeuft, richtung ('rechts' | 'links' | null), schaltung ('stern' | 'dreieck' | null) }; ein laufender
 *                Motor bekommt einen Ring (sp-laeufer), den plan.css in der Richtung dreht, und einen Richtungspfeil
 *   stoerung     'gefahr' | 'steht': Ein Motor hat Spannung und läuft nicht; er bekommt einen Warnrahmen (sp-stoerung),
 *                bei 'gefahr' pulsierend
 *   kurzschluss  das Bauteil liegt im Kurzschluss
 *   innenleben   nur bei Bauteilen mit Innenleben: { versorgt, ein: [0/1 je Eingang], aus: [0/1 je Ausgang] } aus
 *                anzeige.innenleben. Die LOGO! zeigt damit ihre Anzeige beleuchtet oder dunkel und je Ein- und Ausgang
 *                eine Marke (leer 0, gefüllt 1); ohne Versorgung ist die Anzeige dunkel und es gibt keine Marken
 *   palette      Symbol für die Leiste: nie mit Schrift (Schrift wird zu Strichen), nie mit Zustand
 * Die Klassen (sp-erregt, sp-leuchtet, sp-ausgeloest, sp-laeuft, sp-kurzschluss, sp-betaetigt, sp-geschlossen) setzt
 * `zeichne` auf die Gruppe; plan.css färbt danach.
 *
 *   SYMBOLE[symbol](bauteil, zustand)   Gruppe mit dem ungedrehten Symbol im Ursprung (ohne Transformation)
 *   zeichne(bauteil, zustand)           Gruppe des gesetzten Bauteils: Lage und Drehung als Transformation, Klassen des
 *                                       Zustands, Kennung in data-id; wirft bei einem unbekannten Typ
 *   palette(typ)                        Gruppe für ein Symbol der Leiste, links oben bei (0, 0) mit zwei Pixeln Rand
 *   paletteMass(typ)                    { breite, hoehe } der Palettengruppe
 *   begrenzung(bauteil)                 { x1, y1, x2, y2 }: Rechteck um das gezeichnete Symbol in Planlagen, mit
 *                                       Drehung, über alle Stellungen des Symbols (zum Treffen und für die Plätze der
 *                                       Beschriftung)
 *   DRUCK_STIL                          die Stile für `druckSvg` (Schwarz auf Weiß, ohne Zustandsfarben): Symbole, Leitungen,
 *                                       Beschriftung und Strompfadnummern
 */
(function (global) {
  'use strict';

  const dom = global.EditorTeile && global.EditorTeile.dom;
  const Bib = global.PlanBibliothek;
  if (!dom) throw new Error('PlanSymbole: EditorTeile.dom (gemeinsam/editor/dom.js) muss vorher geladen sein.');
  if (!Bib) throw new Error('PlanSymbole: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');
  const s = dom.s;

  // ------------------------------------------------------------------
  // Maße
  // ------------------------------------------------------------------
  /**
   * Die Konvention der deutschen Stromlaufpläne (DIN EN 60617, senkrechter Strompfad): Das bewegte Kontaktstück sitzt am
   * unteren Anschluss (Scharnier, Ende der unteren Anschlussleitung), das feste Kontaktende ist das Ende der oberen. Jede
   * Betätigung bewegt die Klinge von links nach rechts. Der Schließer zeigt die Klinge links neben dem festen Kontakt
   * (offen) und senkrecht an ihm (geschlossen); beim Öffner trägt die obere Leitung einen kurzen Anschlag nach rechts,
   * die Klinge liegt rechts schräg daran an und schwenkt betätigt weiter nach rechts weg. Y-Maße von oben gemessen.
   */
  const SCHARNIER_Y = 29;
  const FEST_Y = 11;
  /** Höhe, auf der Wirklinien und Betätigungen an der Klinge ansetzen: Mitte des Symbols. */
  const MITTE_Y = 20;
  /** Länge des Anschlags am Öffner, nach rechts. */
  const ANSCHLAG = 8;
  const HALBKREIS = 3.5;

  const r2 = (n) => Math.round(n * 100) / 100;

  // ------------------------------------------------------------------
  // Bausteine
  // ------------------------------------------------------------------
  function linie(x1, y1, x2, y2, klasse) {
    return s('line', { x1: r2(x1), y1: r2(y1), x2: r2(x2), y2: r2(y2), class: klasse || 'sp-l' });
  }
  function wirklinie(x1, y1, x2, y2) {
    return linie(x1, y1, x2, y2, 'sp-wirk');
  }
  function rechteck(x, y, breite, hoehe, klasse) {
    return s('rect', { x: r2(x), y: r2(y), width: r2(breite), height: r2(hoehe), class: klasse || 'sp-k' });
  }
  function kreis(cx, cy, radius, klasse) {
    return s('circle', { cx: r2(cx), cy: r2(cy), r: r2(radius), class: klasse || 'sp-k' });
  }
  function pfad(d, klasse) {
    return s('path', { d: d, class: klasse || 'sp-l' });
  }
  /** Ein Linienzug durch die Punkte, als flache Liste x1, y1, x2, y2, ... (als Pfad). */
  function linienzug(koordinaten, klasse) {
    let d = '';
    for (let i = 0; i < koordinaten.length; i += 2) {
      d += (i ? ' L' : 'M') + r2(koordinaten[i]) + ' ' + r2(koordinaten[i + 1]);
    }
    return pfad(d, klasse);
  }
  /** Halbkreis mit senkrechter Sehne bei x, Mitte auf Höhe y; `nach` 'rechts' oder 'links': wohin er sich wölbt. */
  function halbkreis(x, y, radius, nach, klasse) {
    const d = 'M' + r2(x) + ' ' + r2(y - radius) + ' A' + radius + ' ' + radius + ' 0 0 ' + (nach === 'rechts' ? 1 : 0) + ' ' + r2(x) + ' ' + r2(y + radius);
    return pfad(d, klasse);
  }
  /** Schrift im Symbol; sie bleibt aufrecht, auch wenn das Bauteil gedreht ist. */
  function schrift(bauteil, x, y, inhalt, groesse, anker, klasse) {
    const dreh = bauteil.dreh || 0;
    return s('text', {
      x: r2(x),
      y: r2(y),
      'font-size': groesse,
      'text-anchor': anker || 'middle',
      class: klasse || 'sp-text',
      transform: dreh ? 'rotate(' + -dreh + ' ' + r2(x) + ' ' + r2(y) + ')' : null,
      text: inhalt,
    });
  }
  const gruppe = (klasse, ...kinder) => s('g', { class: klasse }, ...kinder.filter((k) => k));

  // ------------------------------------------------------------------
  // Kontakt: Klinge, fester Kontakt, Anschläge
  // ------------------------------------------------------------------
  /**
   * Lage der Klingenspitze relativ zur Achse des Pols. Schließer: offen links neben dem festen Ende (Lücke), geschlossen
   * senkrecht daran. Öffner: in Ruhe schräg nach rechts oben, über das rechte Ende des Anschlags hinaus; betätigt weiter
   * nach rechts geschwenkt, frei vom Anschlag.
   */
  function spitze(ruhe, geschlossen, festY) {
    if (ruhe === 'oe') return geschlossen ? { x: 9, y: 9 } : { x: 17, y: 14 };
    return { x: geschlossen ? 0 : -9, y: festY };
  }

  /** Wo die Klinge mit Spitze sp (Scharnier bei scharnierY) die Höhe y kreuzt, als Abstand zur Achse. */
  function klingeBei(sp, y, scharnierY) {
    return (sp.x * (scharnierY - y)) / (scharnierY - sp.y);
  }

  /** Höhen eines Pols: festes Kontaktende, Scharnier und Ende der unteren Anschlussleitung. */
  const POL_LAGE = { fest: FEST_Y, scharnier: SCHARNIER_Y, ende: 40 };

  /** Ob ein Kontakt in diesem Zustand leitet. */
  function leitet(ruhe, zustand) {
    return zustand.geschlossen === undefined ? ruhe === 'oe' : !!zustand.geschlossen;
  }

  /**
   * Ein Pol eines Kontakts bei der Achse x0: Anschlussleitungen, Klinge und beim Öffner der Anschlag. `leistung`:
   * kleines Kreuz am festen Kontaktende (Leistungsschalter). `klingeX(y)` gibt an, wo die Klinge die Höhe y kreuzt.
   * `lage` nur, wo der Pol von den üblichen Höhen abweicht (wie POL_LAGE).
   */
  function kontaktPol(x0, ruhe, geschlossen, leistung, lage) {
    const l = lage || POL_LAGE;
    const sp = spitze(ruhe, geschlossen, l.fest);
    const kinder = [
      linie(x0, 0, x0, l.fest),
      linie(x0, l.ende, x0, l.scharnier),
      linie(x0, l.scharnier, x0 + sp.x, sp.y, 'sp-l sp-klinge'),
    ];
    if (ruhe === 'oe') kinder.push(linie(x0, l.fest, x0 + ANSCHLAG, l.fest));
    if (leistung) {
      kinder.push(linie(x0 - 3, l.fest - 3, x0 + 3, l.fest + 3));
      kinder.push(linie(x0 - 3, l.fest + 3, x0 + 3, l.fest - 3));
    }
    const klingeX = (y) => x0 + klingeBei(sp, y, l.scharnier);
    return { kinder: kinder, anker: klingeX(MITTE_Y), klingeX: klingeX };
  }

  /**
   * Das Verzögerungszeichen (Fallschirm) an der Klinge: ein Halbkreis, mit der Klinge durch eine kurze Doppellinie
   * verbunden (sie beginnt auf dem Bogen und endet auf der Klinge). Weil jede Betätigung von links nach rechts geht,
   * hängt die Richtung nur von der Art der Verzögerung ab, nicht vom Kontakt: Die Bewegung wird vom Bogen in Richtung
   * seiner Mitte gebremst. Anzugverzögert: Bogen wie "(", Öffnung nach rechts zur Klinge. Abfallverzögert: Bogen wie
   * ")", Öffnung nach links von der Klinge weg.
   */
  function verzoegerung(klingeX, verz) {
    const a = klingeX(MITTE_Y);
    const spitzeX = verz === 'anzug' ? a - 8 : a - 4;
    const hoch = MITTE_Y - 1.5;
    const tief = MITTE_Y + 1.5;
    const bogen = verz === 'anzug'
      ? halbkreis(spitzeX + HALBKREIS, MITTE_Y, HALBKREIS, 'links')
      : halbkreis(spitzeX - HALBKREIS, MITTE_Y, HALBKREIS, 'rechts');
    return [linie(spitzeX, hoch, klingeX(hoch), hoch), linie(spitzeX, tief, klingeX(tief), tief), bogen];
  }

  // ------------------------------------------------------------------
  // Betätigungen an der Klinge (Wirklinie nach links, endet auf der Klinge)
  // ------------------------------------------------------------------
  /** Raste: ein kleines offenes V aus zwei kurzen Strichen, das an der Wirklinie hängt. */
  function raste(x, hoehe) {
    const y = hoehe === undefined ? MITTE_Y : hoehe;
    return linienzug([x - 2.5, y, x, y + 4, x + 2.5, y]);
  }

  /** Betätigung des Kontakts `art`; `anker` ist der Punkt, an dem die Klinge die Höhe der Wirklinie kreuzt. */
  function betaetigung(art, anker) {
    switch (art) {
      case 'taster':
        // Drücken: ein E, dessen mittlerer Strich die Wirklinie ist
        return [
          wirklinie(anker, MITTE_Y, -20, MITTE_Y),
          linie(-20, MITTE_Y - 5, -20, MITTE_Y + 5),
          linie(-20, MITTE_Y - 5, -16, MITTE_Y - 5),
          linie(-20, MITTE_Y + 5, -16, MITTE_Y + 5),
        ];
      case 'schalter':
        return [wirklinie(anker, MITTE_Y, -22, MITTE_Y), linie(-22, MITTE_Y - 5, -22, MITTE_Y + 5), raste(-15)];
      case 'not_halt':
        return [
          wirklinie(anker, MITTE_Y, -22, MITTE_Y),
          raste(-15),
          pfad('M-22 ' + (MITTE_Y - 6) + ' A6 6 0 0 0 -22 ' + (MITTE_Y + 6) + ' Z', 'sp-l sp-pilz'),
        ];
      case 'grenztaster':
        return [wirklinie(anker, MITTE_Y, -20, MITTE_Y), kreis(-23.5, MITTE_Y, 3.5)];
      case 'naeherungsschalter':
        return [
          wirklinie(anker, MITTE_Y, -16, MITTE_Y),
          linienzug([-16, MITTE_Y, -22, MITTE_Y - 6, -28, MITTE_Y, -22, MITTE_Y + 6, -16, MITTE_Y], 'sp-l sp-naeherung'),
        ];
    }
    return [];
  }

  // ------------------------------------------------------------------
  // Auslöser (Schutzorgane)
  // ------------------------------------------------------------------
  /** Thermischer Auslöser: Kasten mit dem Bimetallzeichen. */
  function thermisch(x, y, breite, hoehe) {
    const m = y + hoehe / 2;
    return [
      rechteck(x, y, breite, hoehe, 'sp-k sp-ausloeser'),
      linienzug([x + 2.5, y + hoehe - 2.5, x + 2.5, m, x + breite - 2.5, m, x + breite - 2.5, y + 2.5], 'sp-l sp-bimetall'),
    ];
  }

  /** Elektromagnetischer Auslöser: Kasten mit dem Zeichen I>, aus Strichen (auch in der Leiste lesbar). */
  function magnetisch(x, y, breite, hoehe) {
    const oben = y + 2.5;
    const unten = y + hoehe - 2.5;
    const i = x + 2.5;
    return [
      rechteck(x, y, breite, hoehe, 'sp-k sp-ausloeser'),
      linie(i, oben, i, unten, 'sp-l sp-ausloeser'),
      linienzug([i + 2, oben, i + 5, (oben + unten) / 2, i + 2, unten], 'sp-l sp-ausloeser'),
    ];
  }

  // ------------------------------------------------------------------
  // Die Symbole
  // ------------------------------------------------------------------
  const SYMBOLE = {};

  /** Ein Kontakt mit n Polen, Wirklinie zwischen den Klingen und optionalem Zubehör links. */
  function kontaktSymbol(bauteil, zustand, ruhe, pole, ergaenzung, leistung) {
    const geschlossen = leitet(ruhe, zustand);
    const kinder = [];
    const anker = [];
    const klingen = [];
    for (let i = 0; i < pole; i++) {
      const pol = kontaktPol(i * Bib.POL_ABSTAND, ruhe, geschlossen, leistung);
      pol.kinder.forEach((k) => kinder.push(k));
      anker.push(pol.anker);
      klingen.push(pol.klingeX);
    }
    if (pole > 1) kinder.push(wirklinie(anker[0], MITTE_Y, anker[pole - 1], MITTE_Y));
    ergaenzung(kinder, anker, klingen);
    return gruppe('sp-symbol', ...kinder);
  }

  const keineErgaenzung = () => {};

  function einfach(ruhe) {
    return (bauteil, zustand) => kontaktSymbol(bauteil, zustand, ruhe, 1, keineErgaenzung, false);
  }
  function verzoegert(ruhe, verz) {
    return (bauteil, zustand) => kontaktSymbol(bauteil, zustand, ruhe, 1, (kinder, anker, klingen) => {
      verzoegerung(klingen[0], verz).forEach((k) => kinder.push(k));
    }, false);
  }
  function bedient(ruhe, art) {
    return (bauteil, zustand) => kontaktSymbol(bauteil, zustand, ruhe, 1, (kinder, anker) => {
      betaetigung(art, anker[0]).forEach((k) => kinder.push(k));
    }, false);
  }

  SYMBOLE.schliesser = einfach('s');
  SYMBOLE.oeffner = einfach('oe');
  SYMBOLE.hauptkontakt3 = (bauteil, zustand) => kontaktSymbol(bauteil, zustand, 's', 3, keineErgaenzung, false);
  SYMBOLE.schliesser_anzug = verzoegert('s', 'anzug');
  SYMBOLE.oeffner_anzug = verzoegert('oe', 'anzug');
  SYMBOLE.schliesser_abfall = verzoegert('s', 'abfall');
  SYMBOLE.oeffner_abfall = verzoegert('oe', 'abfall');

  const BEDIENUNGEN = {
    taster: 'taster',
    schalter: 'schalter',
    nothalt: 'not_halt',
    grenztaster: 'grenztaster',
    naeherung: 'naeherungsschalter',
  };
  Object.keys(BEDIENUNGEN).forEach((stamm) => {
    SYMBOLE[stamm + '_s'] = bedient('s', BEDIENUNGEN[stamm]);
    SYMBOLE[stamm + '_oe'] = bedient('oe', BEDIENUNGEN[stamm]);
  });

  // Schutzschalter sind Schalter: Der Plan zeigt sie wie jeden Schalter ausgeschaltet. Geschlossen zeichnet sie erst
  // die Simulation, die jedem Schutzorgan seine Stellung mitgibt.
  function schalterGeschlossen(zustand) {
    return !!zustand.geschlossen;
  }

  SYMBOLE.sicherung = (bauteil, zustand) => {
    const pole = Bib.eintrag(bauteil.typ).pole;
    const kinder = [];
    for (let i = 0; i < pole; i++) {
      const x = i * Bib.POL_ABSTAND;
      kinder.push(rechteck(x - 4, 10, 8, 20, 'sp-k sp-sicherung'));
      if (zustand.ausgeloest) {
        kinder.push(linie(x, 0, x, 16));
        kinder.push(linie(x, 24, x, 40));
      } else {
        kinder.push(linie(x, 0, x, 40));
      }
    }
    return gruppe('sp-symbol', ...kinder);
  };

  /** Höhen am Leitungsschutzschalter, beide um die Mitte der Klinge: Kopplung der Pole oben, Auslösemarke darunter. */
  const KOPPEL_Y = 17;
  const MARKE_Y = 23;

  /** Zeichen der selbsttätigen Auslösung: kurzer Strich von links mit gefüllter Pfeilspitze auf der Klinge. */
  function ausloesemarke(klingeX) {
    const x = klingeX(MARKE_Y);
    const spitzeD = 'M' + r2(x - 4) + ' ' + (MARKE_Y - 2) + ' L' + r2(x) + ' ' + MARKE_Y + ' L' + r2(x - 4) + ' ' + (MARKE_Y + 2) + ' Z';
    return [linie(x - 9, MARKE_Y, x - 4, MARKE_Y, 'sp-l sp-ausloeser'), pfad(spitzeD, 'sp-voll sp-ausloeser sp-spitze')];
  }

  // Leitungsschutzschalter: je Pol Kreuz und Auslösemarke, die Pole durch eine dünne durchgezogene Linie gekoppelt.
  SYMBOLE.ls = (bauteil, zustand) => {
    const pole = Bib.eintrag(bauteil.typ).pole;
    const geschlossen = schalterGeschlossen(zustand);
    const kinder = [];
    const klingen = [];
    for (let i = 0; i < pole; i++) {
      const pol = kontaktPol(i * Bib.POL_ABSTAND, 's', geschlossen, true);
      pol.kinder.concat(ausloesemarke(pol.klingeX)).forEach((k) => kinder.push(k));
      klingen.push(pol.klingeX);
    }
    if (pole > 1) kinder.push(linie(klingen[0](KOPPEL_Y), KOPPEL_Y, klingen[pole - 1](KOPPEL_Y), KOPPEL_Y, 'sp-l sp-koppel'));
    return gruppe('sp-symbol', ...kinder);
  };

  /**
   * Motorschutzschalter: Der Kontakt sitzt höher und kürzer als sonst, damit darunter je Pol der Auslöserkasten
   * (oben thermisch, unten magnetisch) zwischen die Anschlüsse passt.
   */
  const MOTORSCHUTZ_LAGE = { fest: 6, scharnier: 17, ende: 19 };
  /** Höhe der Wirklinie, unter dem Kreuz. */
  const MOTORSCHUTZ_KOPPEL_Y = 11.5;

  SYMBOLE.motorschutzschalter = (bauteil, zustand) => {
    const pole = Bib.eintrag(bauteil.typ).pole;
    const geschlossen = schalterGeschlossen(zustand);
    const y = MOTORSCHUTZ_KOPPEL_Y;
    const kinder = [];
    let letzteKlinge = 0;
    for (let i = 0; i < pole; i++) {
      const x = i * Bib.POL_ABSTAND;
      const pol = kontaktPol(x, 's', geschlossen, true, MOTORSCHUTZ_LAGE);
      pol.kinder.concat(thermisch(x - 5, 19, 10, 10), magnetisch(x - 5, 29, 10, 10)).forEach((k) => kinder.push(k));
      kinder.push(linie(x, 39, x, 40));
      letzteKlinge = pol.klingeX(y);
    }
    // Handbetätigung mit Raste links, an allen Klingen
    kinder.push(wirklinie(-22, y, letzteKlinge, y));
    kinder.push(linie(-22, y - 5, -22, y + 5));
    kinder.push(raste(-15, y));
    return gruppe('sp-symbol', ...kinder);
  };

  /** Motorschutzrelais: je Pol ein thermischer Auslöser in der Hauptstrombahn, dazwischen die Wirklinie. */
  SYMBOLE.motorschutzrelais = () => {
    const kinder = [];
    for (let i = 0; i < 3; i++) {
      const x = i * Bib.POL_ABSTAND;
      kinder.push(linie(x, 0, x, 10));
      kinder.push(linie(x, 30, x, 40));
      if (i < 2) kinder.push(wirklinie(x + 5, MITTE_Y, x + Bib.POL_ABSTAND - 5, MITTE_Y));
    }
    kinder.push(wirklinie(-5, MITTE_Y, -14, MITTE_Y));
    for (let i = 0; i < 3; i++) thermisch(i * Bib.POL_ABSTAND - 5, 10, 10, 20).forEach((k) => kinder.push(k));
    return gruppe('sp-symbol', ...kinder);
  };

  // Spulen: liegender Kasten 24 x 14, Anschlüsse in der Mitte der langen Seiten; das Verzögerungsfeld (8 breit,
  // gleich hoch) sitzt am linken Ende.
  function spuleSymbol(art) {
    return (bauteil, zustand) => {
      const kinder = [linie(0, 0, 0, 13), linie(0, 27, 0, 40), rechteck(-12, 13, 24, 14, 'sp-k sp-spule')];
      if (art === 'anzug') {
        kinder.push(rechteck(-20, 13, 8, 14, 'sp-k sp-zusatz'));
        kinder.push(linie(-20, 13, -12, 27));
        kinder.push(linie(-20, 27, -12, 13));
      } else if (art === 'abfall') {
        kinder.push(rechteck(-20, 13, 8, 14, 'sp-voll'));
      }
      return gruppe('sp-symbol', ...kinder);
    };
  }
  SYMBOLE.spule = spuleSymbol(null);
  SYMBOLE.spule_anzug = spuleSymbol('anzug');
  SYMBOLE.spule_abfall = spuleSymbol('abfall');

  SYMBOLE.leuchte = () => {
    const d = 10 * Math.SQRT1_2;
    return gruppe(
      'sp-symbol',
      linie(0, 0, 0, 10),
      linie(0, 30, 0, 40),
      kreis(0, 20, 10, 'sp-k sp-lampe'),
      linie(-d, 20 - d, d, 20 + d),
      linie(-d, 20 + d, d, 20 - d),
    );
  };

  // Motoren: Kreis um die Mitte der Klemmen; die Anschlussleitungen enden auf dem Kreis.
  function auf(kreisMitteY, radius, x, oben) {
    const dx = x - Bib.POL_ABSTAND;
    const dy = Math.sqrt(radius * radius - dx * dx);
    return oben ? kreisMitteY - dy : kreisMitteY + dy;
  }

  /** Drehrichtungspfeil: ein Bogen mit Pfeilspitze, rechts herum im Uhrzeigersinn. */
  function drehpfeil(richtung, cx, cy) {
    const rad = 5;
    if (richtung === 'links') {
      return pfad('M' + (cx + rad) + ' ' + cy + ' A' + rad + ' ' + rad + ' 0 0 0 ' + (cx - rad) + ' ' + cy
        + ' M' + (cx - rad - 2.5) + ' ' + (cy - 3) + ' L' + (cx - rad) + ' ' + cy + ' L' + (cx - rad + 2.5) + ' ' + (cy - 3), 'sp-l sp-pfeil');
    }
    return pfad('M' + (cx - rad) + ' ' + cy + ' A' + rad + ' ' + rad + ' 0 0 1 ' + (cx + rad) + ' ' + cy
      + ' M' + (cx + rad - 2.5) + ' ' + (cy - 3) + ' L' + (cx + rad) + ' ' + cy + ' L' + (cx + rad + 2.5) + ' ' + (cy - 3), 'sp-l sp-pfeil');
  }

  /** M und ~ aus Strichen, für das Symbol der Leiste. */
  function emGlyph(cx, cy) {
    return [
      linienzug([cx - 6, cy + 5, cx - 6, cy - 5, cx, cy + 1, cx + 6, cy - 5, cx + 6, cy + 5]),
      pfad('M' + (cx - 5) + ' ' + (cy + 12) + ' A2.5 2.5 0 0 1 ' + cx + ' ' + (cy + 12) + ' A2.5 2.5 0 0 0 ' + (cx + 5) + ' ' + (cy + 12)),
    ];
  }

  function motorSymbol(sechs) {
    return (bauteil, zustand) => {
      const cy = sechs ? 40 : 38;
      const radius = sechs ? 30 : 28;
      const unten = Bib.MOTOR6_HOEHE;
      const kinder = [];
      for (let i = 0; i < 3; i++) {
        const x = i * Bib.POL_ABSTAND;
        kinder.push(linie(x, 0, x, auf(cy, radius, x, true)));
        if (sechs) kinder.push(linie(x, unten, x, auf(cy, radius, x, false)));
      }
      kinder.push(kreis(Bib.POL_ABSTAND, cy, radius, 'sp-k sp-motor'));
      const mx = Bib.POL_ABSTAND;
      if (zustand.palette) {
        emGlyph(mx, cy - 2).forEach((k) => kinder.push(k));
      } else {
        kinder.push(schrift(bauteil, mx, cy - 2, 'M', 15, 'middle', 'sp-text sp-fett'));
        kinder.push(schrift(bauteil, mx, cy + 11, '3~', 10, 'middle', 'sp-text'));
        const klemmen = sechs ? ['U1', 'V1', 'W1', 'W2', 'U2', 'V2'] : ['U1', 'V1', 'W1'];
        klemmen.forEach((name, i) => {
          const x = (i % 3) * Bib.POL_ABSTAND + 2;
          kinder.push(schrift(bauteil, x, i < 3 ? 8 : unten - 2, name, 8, 'start', 'sp-text sp-klein'));
        });
        if (zustand.stoerung) {
          kinder.push(kreis(mx, cy, radius + 1, 'sp-stoerung' + (zustand.stoerung === 'gefahr' ? ' sp-stoerung-gefahr' : '')));
        }
        const m = zustand.motor;
        if (m && m.laeuft && m.richtung) {
          kinder.push(kreis(mx, cy, radius - 3, 'sp-laeufer sp-laeufer-' + m.richtung));
          kinder.push(drehpfeil(m.richtung, mx, cy + (sechs ? 22 : 20)));
        }
        if (m && m.laeuft && m.schaltung) {
          kinder.push(schrift(bauteil, mx + 17, cy + 11, m.schaltung === 'stern' ? 'Y' : 'Δ', 10, 'middle', 'sp-text sp-fett'));
        }
      }
      return gruppe('sp-symbol', ...kinder);
    };
  }
  SYMBOLE.motor3 = motorSymbol(false);
  SYMBOLE.motor6 = motorSymbol(true);

  // Die Kleinsteuerung: ein Kasten mit den aufgedruckten Klemmenbezeichnungen, dem Namen und einer Anzeige als festem
  // Bild. Die Klemmen stehen in der Zeile der Bibliothek; der Kasten ragt seitlich 10 über die äußersten hinaus und
  // lässt oben und unten 10 für die Anschlussleitungen.
  const LOGO_RAND = 10;
  const LOGO_SCHRIFT = 10;
  /** Höhen von oben: Bezeichnungen oben, Marken der Eingänge, Anzeige, Name, Marken der Ausgänge, „Q1“, „1“ und „2“. */
  const LOGO_Y = { oben: 22, markeEin: 25, anzeige: 38, anzeigeHoehe: 34, name: 87, markeAus: 94, ausgang: 114, klemme: 126 };

  /** Die Marke eines Ein- oder Ausgangs: leer bei 0, gefüllt bei 1. */
  function logoMarke(x, y, wert) {
    return rechteck(x - 4, y, 8, 6, 'sp-k sp-logo-marke' + (wert ? ' sp-logo-ein' : ''));
  }

  /** Das feste Bild auf der Anzeige: drei Zeilen; `stand` ist '' (Plan), 'an' (versorgt) oder 'dunkel'. */
  function logoAnzeige(stand) {
    const y = LOGO_Y.anzeige;
    const zusatz = stand === '' ? '' : ' sp-logo-' + stand;
    const zeile = (dy, breite) => linie(60, y + dy, 60 + breite, y + dy, 'sp-l sp-logo-bild' + zusatz);
    return [rechteck(40, y, 120, LOGO_Y.anzeigeHoehe, 'sp-k sp-logo-anzeige' + zusatz), zeile(9, 80), zeile(17, 52), zeile(25, 66)];
  }

  /** Der Platz im Symbol der LOGO! zwischen den Marken der Eingänge und der Ausgänge, vom Ursprung des Bauteils aus. */
  function anzeigeFlaeche(bauteil) {
    const xWerte = Bib.eintrag(bauteil.typ).anschluesse.map((a) => a.x);
    const links = Math.min(...xWerte) - LOGO_RAND + 3;
    const oben = LOGO_Y.markeEin + 8;
    return { x: links, y: oben, breite: Math.max(...xWerte) + LOGO_RAND - 3 - links, hoehe: LOGO_Y.markeAus - 2 - oben };
  }

  /** Das Zeichen der Leiste: klein gezeichnet, weil das große dort auf Haarlinien schrumpfte. */
  function logoPalette() {
    const kinder = [rechteck(0, 6, 44, 28, 'sp-k sp-logo')];
    for (let x = 6; x <= 38; x += 8) kinder.push(linie(x, 0, x, 6), linie(x, 34, x, 40));
    kinder.push(rechteck(9, 13, 26, 14, 'sp-k sp-logo-anzeige'), linie(13, 18, 31, 18), linie(13, 22, 25, 22));
    return gruppe('sp-symbol', ...kinder);
  }

  SYMBOLE.logo = (bauteil, zustand) => {
    if (zustand.palette) return logoPalette();
    const e = Bib.eintrag(bauteil.typ);
    const lage = new Map(e.anschluesse.map((a) => [a.key, a]));
    const xWerte = e.anschluesse.map((a) => a.x);
    const unten = Math.max(...e.anschluesse.map((a) => a.y));
    const links = Math.min(...xWerte) - LOGO_RAND;
    const rechts = Math.max(...xWerte) + LOGO_RAND;
    const innen = zustand.innenleben;
    const versorgt = !!innen && innen.versorgt;
    const kinder = [rechteck(links, LOGO_RAND, rechts - links, unten - 2 * LOGO_RAND, 'sp-k sp-logo')];
    const text = (x, y, inhalt, klasse) => kinder.push(schrift(bauteil, x, y, inhalt, LOGO_SCHRIFT, 'middle', klasse));
    e.anschluesse.forEach((a) => kinder.push(linie(a.x, a.y, a.x, a.y === 0 ? LOGO_RAND : unten - LOGO_RAND)));
    [e.versorgung.leiter, e.versorgung.neutral].concat(e.eingaenge).forEach((key) => text(lage.get(key).x, LOGO_Y.oben, key.toUpperCase()));
    e.ausgaenge.forEach((paar, i) => {
      const x1 = lage.get(paar[0]).x;
      const x2 = lage.get(paar[1]).x;
      text((x1 + x2) / 2, LOGO_Y.ausgang, 'Q' + (i + 1), 'sp-text sp-fett');
      text(x1, LOGO_Y.klemme, '1');
      text(x2, LOGO_Y.klemme, '2');
      if (versorgt) kinder.push(logoMarke((x1 + x2) / 2, LOGO_Y.markeAus, innen.aus[i]));
    });
    if (versorgt) e.eingaenge.forEach((key, i) => kinder.push(logoMarke(lage.get(key).x, LOGO_Y.markeEin, innen.ein[i])));
    logoAnzeige(!innen ? '' : versorgt ? 'an' : 'dunkel').forEach((k) => kinder.push(k));
    text((links + rechts) / 2, LOGO_Y.name, e.name, 'sp-text sp-fett');
    return gruppe('sp-symbol', ...kinder);
  };

  /** Schiene: Linie über ihre Länge, links davon der Name des Leiters. */
  SYMBOLE.schiene = (bauteil, zustand) => {
    const laenge = zustand.palette ? 40 : bauteil.laenge > 0 ? bauteil.laenge : 0;
    const kinder = [linie(0, 0, laenge, 0, 'sp-l sp-schiene')];
    if (!zustand.palette && bauteil.leiter) kinder.push(schrift(bauteil, -6, 5, String(bauteil.leiter), 14, 'end', 'sp-text sp-fett'));
    return gruppe('sp-symbol', ...kinder);
  };

  /** Freier Text: die erste Grundlinie liegt 11 Pixel unter dem Ursprung, jede Zeile 17 Pixel tiefer. */
  SYMBOLE.text = (bauteil, zustand) => {
    if (zustand.palette) return gruppe('sp-symbol', linie(0, 0, 14, 0), linie(7, 0, 7, 16));
    const inhalt = typeof bauteil.text === 'string' ? bauteil.text : '';
    const zeilen = inhalt === '' ? [] : inhalt.split('\n');
    const kinder = zeilen.map((zeile, i) => schrift(bauteil, 0, 11 + 17 * i, zeile, 14, 'start', 'sp-text'));
    if (!kinder.length) kinder.push(schrift(bauteil, 0, 11, 'Text', 14, 'start', 'sp-text sp-platzhalter'));
    return gruppe('sp-symbol', ...kinder);
  };

  // ------------------------------------------------------------------
  // Öffentliche Funktionen
  // ------------------------------------------------------------------
  function zeichner(typ) {
    const e = Bib.eintrag(typ);
    if (!e) throw new Error('PlanSymbole: Unbekannter Bauteiltyp: ' + typ);
    const f = SYMBOLE[e.symbol];
    if (!f) throw new Error('PlanSymbole: Es gibt kein Symbol „' + e.symbol + '“ (Typ ' + typ + ').');
    return f;
  }

  function zustandsKlassen(zustand) {
    const k = [];
    if (zustand.erregt) k.push('sp-erregt');
    if (zustand.leuchtet) k.push('sp-leuchtet');
    if (zustand.ausgeloest) k.push('sp-ausgeloest');
    if (zustand.motor && zustand.motor.laeuft) k.push('sp-laeuft');
    if (zustand.kurzschluss) k.push('sp-kurzschluss');
    if (zustand.betaetigt) k.push('sp-betaetigt');
    if (zustand.geschlossen) k.push('sp-geschlossen');
    return k;
  }

  /** Das gesetzte Bauteil: Gruppe mit Lage und Drehung. Schiene und Text drehen nicht (die Bibliothek dreht sie nicht). */
  function zeichne(bauteil, zustand) {
    const z = zustand || {};
    const f = zeichner(bauteil.typ);
    const e = Bib.eintrag(bauteil.typ);
    const dreht = e.rolle !== 'quelle' && e.rolle !== 'text';
    const dreh = dreht ? bauteil.dreh || 0 : 0;
    const klassen = ['sp-bauteil', 'sp-typ-' + bauteil.typ].concat(zustandsKlassen(z));
    return s('g', {
      class: klassen.join(' '),
      'data-id': bauteil.id === undefined ? null : bauteil.id,
      transform: 'translate(' + r2(bauteil.x || 0) + ' ' + r2(bauteil.y || 0) + ')' + (dreh ? ' rotate(' + dreh + ')' : ''),
    }, f(Object.assign({}, bauteil, { dreh: dreh }), z));
  }

  // ------------------------------------------------------------------
  // Rechteck um das Gezeichnete
  // ------------------------------------------------------------------
  function zahlen(text) {
    return (String(text).match(/-?\d+(?:\.\d+)?/g) || []).map(Number);
  }

  function erweitere(box, x, y) {
    if (x < box.x1) box.x1 = x;
    if (x > box.x2) box.x2 = x;
    if (y < box.y1) box.y1 = y;
    if (y > box.y2) box.y2 = y;
  }

  /** Nimmt einen Halbkreis von (x1, y1) nach (x2, y2) samt seiner Wölbung auf. */
  function halbkreisIn(box, x1, y1, x2, y2, uhrzeiger) {
    const mx = (x1 + x2) / 2;
    const my = (y1 + y2) / 2;
    const dx = x2 - x1;
    const dy = y2 - y1;
    const vorzeichen = uhrzeiger ? 1 : -1;
    erweitere(box, mx + (vorzeichen * dy) / 2, my - (vorzeichen * dx) / 2);
  }

  function pfadIn(box, d) {
    const teile = String(d).match(/[MLAZ]|-?\d+(?:\.\d+)?/g) || [];
    let i = 0;
    let x = 0;
    let y = 0;
    while (i < teile.length) {
      const befehl = teile[i++];
      if (befehl === 'M' || befehl === 'L') {
        x = Number(teile[i++]);
        y = Number(teile[i++]);
        erweitere(box, x, y);
      } else if (befehl === 'A') {
        const sweep = Number(teile[i + 4]);
        const ex = Number(teile[i + 5]);
        const ey = Number(teile[i + 6]);
        i += 7;
        halbkreisIn(box, x, y, ex, ey, sweep === 1);
        x = ex;
        y = ey;
        erweitere(box, x, y);
      }
    }
  }

  function textIn(box, k) {
    const x = Number(k.getAttribute('x'));
    const y = Number(k.getAttribute('y'));
    const groesse = Number(k.getAttribute('font-size')) || 14;
    const inhalt = k.kinder.length ? String(k.kinder[0]) : '';
    const breite = inhalt.length * groesse * 0.6;
    const anker = k.getAttribute('text-anchor');
    const links = anker === 'end' ? x - breite : anker === 'start' ? x : x - breite / 2;
    erweitere(box, links, y - groesse * 0.8);
    erweitere(box, links + breite, y + groesse * 0.2);
  }

  function sammle(box, k) {
    if (typeof k === 'string') return;
    const a = (name) => Number(k.getAttribute(name));
    if (k.name === 'line') {
      erweitere(box, a('x1'), a('y1'));
      erweitere(box, a('x2'), a('y2'));
    } else if (k.name === 'rect') {
      erweitere(box, a('x'), a('y'));
      erweitere(box, a('x') + a('width'), a('y') + a('height'));
    } else if (k.name === 'circle') {
      erweitere(box, a('cx') - a('r'), a('cy') - a('r'));
      erweitere(box, a('cx') + a('r'), a('cy') + a('r'));
    } else if (k.name === 'path') {
      pfadIn(box, k.getAttribute('d'));
    } else if (k.name === 'text') {
      textIn(box, k);
    }
    k.kinder.forEach((kind) => sammle(box, kind));
  }

  /** Stellungen, über die das Rechteck gebildet wird: Das Symbol soll in keiner Stellung herausragen. */
  const STELLUNGEN = [{}, { geschlossen: true }, { geschlossen: false }, { ausgeloest: true }];

  /**
   * Freiraum, den das Rechteck um ein Symbol mindestens umfasst, auch wo nichts gezeichnet ist. Nach ihm richten sich
   * die Plätze der Beschriftung: Leitungs- und Motorschutzschalter halten so das Kennzeichen im gleichen Abstand, und
   * rechts am Motorschutzschalter bleibt Luft zu Nachbarn.
   */
  const MINDESTRAND = { ls: { x1: -22 }, motorschutzschalter: { x2: 54 } };

  function lokalesRechteck(bauteil) {
    const lokal = Object.assign({}, bauteil, { dreh: 0 });
    const f = zeichner(bauteil.typ);
    const box = { x1: Infinity, y1: Infinity, x2: -Infinity, y2: -Infinity };
    dom.ohneBrowser(() => {
      STELLUNGEN.forEach((z) => sammle(box, f(lokal, z)));
    });
    const rand = MINDESTRAND[Bib.eintrag(bauteil.typ).symbol] || {};
    if (rand.x1 !== undefined) box.x1 = Math.min(box.x1, rand.x1);
    if (rand.x2 !== undefined) box.x2 = Math.max(box.x2, rand.x2);
    return box;
  }

  const rechteckVonTyp = {};

  function begrenzung(bauteil) {
    const e = Bib.eintrag(bauteil.typ);
    if (!e) throw new Error('PlanSymbole: Unbekannter Bauteiltyp: ' + bauteil.typ);
    const veraenderlich = e.rolle === 'quelle' || e.rolle === 'text';
    let box = veraenderlich ? null : rechteckVonTyp[bauteil.typ];
    if (!box) {
      box = lokalesRechteck(bauteil);
      if (!veraenderlich) rechteckVonTyp[bauteil.typ] = box;
    }
    const dreh = veraenderlich ? 0 : bauteil.dreh || 0;
    const aus = { x1: Infinity, y1: Infinity, x2: -Infinity, y2: -Infinity };
    [box.x1, box.x2].forEach((x) => {
      [box.y1, box.y2].forEach((y) => {
        const p = Bib.drehe(x, y, dreh);
        erweitere(aus, (bauteil.x || 0) + p.x, (bauteil.y || 0) + p.y);
      });
    });
    return aus;
  }

  // ------------------------------------------------------------------
  // Leiste
  // ------------------------------------------------------------------
  function paletteBauteil(typ) {
    return { typ: typ, x: 0, y: 0, dreh: 0, laenge: 40, leiter: '', text: '', bmk: '' };
  }

  function paletteRechteck(typ) {
    const f = zeichner(typ);
    const box = { x1: Infinity, y1: Infinity, x2: -Infinity, y2: -Infinity };
    dom.ohneBrowser(() => {
      sammle(box, f(paletteBauteil(typ), { palette: true }));
    });
    return box;
  }

  function palette(typ) {
    const f = zeichner(typ);
    const box = paletteRechteck(typ);
    return s('g', {
      class: 'sp-palette sp-typ-' + typ,
      transform: 'translate(' + r2(2 - box.x1) + ' ' + r2(2 - box.y1) + ')',
    }, f(paletteBauteil(typ), { palette: true }));
  }

  function paletteMass(typ) {
    const box = paletteRechteck(typ);
    return { breite: Math.ceil(box.x2 - box.x1 + 4), hoehe: Math.ceil(box.y2 - box.y1 + 4) };
  }

  // ------------------------------------------------------------------
  // Stil für die Papierfassung
  // ------------------------------------------------------------------
  const DRUCK_STIL = [
    '.sp-l, .sp-wirk { fill: none; stroke: #000; stroke-width: 1.5; stroke-linecap: round; stroke-linejoin: round; }',
    '.sp-wirk { stroke-dasharray: 4 2.5; stroke-linecap: butt; }',
    '.sp-l.sp-schiene { stroke-linecap: butt; }',
    '.sp-l.sp-koppel { stroke-width: 1; }',
    '.sp-k { fill: #fff; stroke: #000; stroke-width: 1.5; stroke-linejoin: round; }',
    '.sp-k.sp-ohnefuell { fill: none; }',
    '.sp-voll { fill: #000; stroke: #000; stroke-width: 1.5; stroke-linejoin: round; }',
    '.sp-text { font-family: Arial, Helvetica, sans-serif; fill: #000; stroke: none; }',
    '.sp-fett { font-weight: 700; }',
    '.sp-platzhalter { fill: #999; }',
    '.sp-leitung { fill: none; stroke: #000; stroke-width: 1.5; stroke-linecap: round; stroke-linejoin: round; }',
    '.sp-punkt { fill: #000; }',
    '.sp-bmk, .sp-anschlusstext, .sp-freitext, .sp-strompfad { font-family: Arial, Helvetica, sans-serif; fill: #000; }',
    '.sp-bmk, .sp-strompfad { font-weight: 700; }',
    '.sp-bmk { font-size: 12px; }',
    '.sp-anschlusstext, .sp-freitext { font-size: 10px; }',
    '.sp-strompfad { font-size: 14px; }',
  ].join('\n');

  global.PlanSymbole = { SYMBOLE, zeichne, palette, paletteMass, begrenzung, anzeigeFlaeche, DRUCK_STIL };
})(typeof window !== 'undefined' ? window : globalThis);
