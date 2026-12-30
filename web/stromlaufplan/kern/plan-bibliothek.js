/*
 * Bauteilbibliothek des Stromlaufplans: die eine deklarative Tabelle, aus der Simulation, Prüfung und Editor
 * lesen, was ein Bauteil ist (Gruppe, Anschlüsse, Rolle, Antrieb, Kennbuchstaben, Regel der Anschlussbezeichnung).
 * Gezeichnet wird hier nichts: Zu jedem `symbol` gibt es im Editor genau eine Zeichenfunktion.
 *
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanBibliothek). Keine Abhängigkeiten,
 * kein DOM, rein und deterministisch.
 *
 * Fehler: Die Funktionen sind für gültige Eingaben gedacht. Eine ungültige Drehung, ein unbekannter Bauteiltyp in
 * `anschlussLagen` und eine unzulässige Aufnahme in `ergaenze` sind Programmfehler und werfen eine Ausnahme mit dem
 * Präfix `PlanBibliothek:`; Eingaben aus einem Plan prüft `PlanSim.lies`, nicht diese Datei.
 *
 * Konstanten: RASTER, POL_ABSTAND, ANSCHLUSS_HOEHE, MOTOR6_HOEHE (Maße in Pixeln), LEITER (L1, L2, L3, N, PE),
 * DREHUNGEN (0, 90, 180, 270), TEXT_ZEICHEN (so viele Zeichen darf der freie Text eines Bauteils haben), HAND_UND_SENSOR (die Arten der Hand- und Sensorbetätigung, gleiche Namen wie
 * `antrieb`) und ANSCHLUSSREGELN (die Regeln der Anschlussbezeichnung als Daten).
 *
 *   eintrag(typ)                  der Tabelleneintrag oder null
 *   typen()                       alle Einträge in der Reihenfolge der Tabelle
 *   typenDerGruppe(gruppe)        die Einträge einer Gruppe
 *   angeboteneDerGruppe(gruppe)   die Einträge einer Gruppe, die man neu setzen kann; die Leiste und der Bauteilbogen
 *                                 zeigen nur diese
 *   gruppen()                     die Gruppen in der Reihenfolge der Leiste; eine Gruppe darf leer sein (Steuergeräte, solange
 *                                 keine Datei ein solches Bauteil einträgt)
 *   anschlussLagen(bauteil)       absolute Lage [{key, x, y}] der Anschlüsse eines gesetzten Bauteils, in der Reihenfolge
 *                                 der Tabelle; wirft bei einem unbekannten Typ
 *   schienenLinie(bauteil)        die Linie {x1, y1, x2, y2} einer Schiene
 *   drehe(x, y, dreh)             {x, y}: der Punkt um den Ursprung im Uhrzeigersinn gedreht; wirft bei einer
 *                                 anderen Drehung als 0, 90, 180, 270 (undefined zählt als 0)
 *   paarRichtig(typ, paar, kontext)  ob eine Anschlussbezeichnung der Regel entspricht (Regeln in ANSCHLUSSREGELN)
 *   polPaare(typ)                 [{ pol, o, u }]: die Anschlussschlüssel je Pol, o der erste, u der zweite
 *   kennzeichenSchluessel(bmk)    das Kennzeichen, wie es verglichen wird: ohne Leerraum am Rand und ohne führendes „-“
 *                                 (docs/adr/0017-ein-kennzeichen-ein-betriebsmittel.md); '' bei allem, was kein Text ist
 *   schutzfunktionen(art)         wovor ein Betriebsmittel der Art schützt: ['kurzschluss', 'ueberlast'], eines davon oder keines
 *   entspricht(art, gefordert)    ob zwei verschiedene Arten mindestens eine Schutzfunktion gemeinsam haben; eine Art ohne
 *                                 Schutzfunktion hat keine Entsprechung
 *   zerlegeKennzeichen(bmk)       { buchstabe, nummer (Text) } für die Form Anlagenziffern, Großbuchstabe, Zahl, sonst null
 *   beschriftungsstufen(beschriftung)  { kennzeichen, anschluesse, strompfade }: die Stufen aus `aufgabe.beschriftung`;
 *                                 was fehlt oder unbekannt ist, bekommt die Vorgabe (freitext, freitext, automatisch)
 *   ergaenze(typ, eintrag)        nimmt zur Laufzeit eine weitere Zeile in die Tabelle auf (eine Datei, die ein Bauteil
 *                                 mit Innenleben mitbringt, trägt es so ein); `eintrag` trägt die übrigen Felder des
 *                                 Eintrags, `name` und `gruppe` (eine bekannte) sind Pflicht, ein Feld `typ` wird
 *                                 ignoriert. Wirft bei einem Typ, den es bereits gibt oder der kein Name ist, bei
 *                                 fehlendem `name` oder unbekannter `gruppe` und bei einer unvollständigen Erklärung
 *                                 der Anschlüsse eines Innenlebens (siehe unten); die Tabelle bleibt dann unverändert.
 *
 * Eintrag: { typ, gruppe, name, symbol, pole, anschluesse: [{key, x, y}], rolle, ruhe, verzoegerung, antrieb,
 *            buchstaben, anschlussregel, hilfskontakte, kurzschlussschutz, ueberlastschutz, inneres,
 *            versorgung, eingaenge, ausgaenge, adressen, angeboten }
 *   pole           1 oder 3 bei Schutzorganen und Kontakten, sonst null
 *   rolle          quelle, schutz, kontakt, spule, verbraucher, inneres oder text
 *   ruhe           bei Kontakten 's' (Schließer) oder 'oe' (Öffner), sonst null
 *   verzoegerung   'anzug' oder 'abfall' bei verzögerten Kontakten und Spulen, sonst null
 *   antrieb        die Art des Betriebsmittels, dessen Hauptsymbol das Bauteil ist (gleiche Namen wie `art` in der
 *                  Aufgabe); null bei Symbolen, die nur zu einem Betriebsmittel gehören (Kontakte), bei Schiene und Text
 *   buchstaben     erlaubte Kennbuchstaben; null: der Buchstabe folgt dem Hauptsymbol; leer: keiner
 *   anschlussregel haupt, hilfs, hilfs_verzoegert, spule, fest oder null (wird nicht geprüft)
 *   hilfskontakte  nur bei Schutzorganen: wem die Hilfskontakte mit demselben Kennzeichen folgen. 'hauptpole': den
 *                  Hauptpolen, „betätigt“ heißt eingeschaltet, also nicht ausgelöst (Sicherung, Leitungsschutz- und
 *                  Motorschutzschalter: ein Schließer 13-14 ist geschlossen, solange das Gerät eingeschaltet ist, und
 *                  öffnet beim Auslösen). 'ausloesung': dem Auslösen, „betätigt“ heißt ausgelöst (Motorschutzrelais:
 *                  95-96 öffnet, 97-98 schließt beim Auslösen). Sonst null.
 *   kurzschlussschutz  nur bei Schutzorganen: true, wenn das Gerät einen Kurzschluss selbst abschaltet. Dann löst es
 *                  aus, wenn ein Pol Kurzschlussstrom führt, und seine Hauptpole öffnen beim Auslösen. false: Die
 *                  Hauptpole leiten immer (Motorschutzrelais). Bei allen anderen Zeilen false.
 *   ueberlastschutz  nur bei Schutzorganen: true, wenn das Gerät einen Motor vor Überlast schützt (Motorschutzschalter und
 *                  Motorschutzrelais; der Überlastauslöser eines Leitungsschutzschalters schützt die Leitung). Sonst false.
 *   inneres        nur bei Bauteilen mit eigenem Verhalten (docs/adr/0020-editoren-sind-komponenten.md): der Name,
 *                  unter dem `PlanSim.registriereInneres` das Verhalten kennt; sonst null. Die Tabelle dieser Datei
 *                  enthält kein solches Bauteil; `ergaenze` trägt eines ein. Seine Rolle ist `inneres`. Die Klemmen
 *                  erklärt es mit den Schlüsseln seiner `anschluesse`:
 *     versorgung   { leiter, neutral }  die zwei Versorgungsklemmen; das Bauteil ist versorgt, wenn am Knoten von
 *                  `leiter` genau ein Außenleiter und am Knoten von `neutral` genau N liegt (wie bei jedem Verbraucher)
 *     eingaenge    Klemmen in der Reihenfolge der Eingänge 0, 1, …; Eingang i ist erregt, wenn das Bauteil versorgt ist
 *                  und am Knoten der Klemme genau ein Außenleiter liegt
 *     ausgaenge    Klemmenpaare [a, z] in der Reihenfolge der Ausgänge 0, 1, …; das Paar leitet, solange der
 *                  Ausgang 1 ist. Versorgungs- und Eingangsklemmen leiten nie.
 *     adressen     { eingaenge: [Name], ausgaenge: [Name] }  wie die Ein- und Ausgänge in Programm und Zuordnungsliste
 *                  heißen, in derselben Reihenfolge; jeder Name nur einmal. Darf fehlen (null): Dann hat das Bauteil keine
 *                  Zuordnungsliste.
 *                  Ohne Innenleben sind `inneres`, `versorgung`, `eingaenge`, `ausgaenge` und `adressen` null.
 *   angeboten      false bei einem Bauteil, das man nicht neu setzen soll: Pläne, die es enthalten, werden weiter
 *                  gelesen, gezeichnet, simuliert und bewertet
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik();
  else wurzel.PlanBibliothek = fabrik();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // ------------------------------------------------------------------
  // Geometrie
  // ------------------------------------------------------------------
  /** Raster in Pixel; alle Lagen von Bauteilen und Leitungspunkten liegen darauf. */
  const RASTER = 10;
  /** Abstand der Pole eines mehrpoligen Symbols, von links nach rechts. */
  const POL_ABSTAND = 20;
  /**
   * Höhe aller Symbole mit oberem und unterem Anschluss (Kontakte, Spulen, Schutzorgane, Taster, Leuchte): oben bei y = 0,
   * unten bei y = ANSCHLUSS_HOEHE. So stehen sie ohne Versatz auf einem senkrechten Zweig übereinander.
   */
  const ANSCHLUSS_HOEHE = 40;
  /** Höhe des Motors mit sechs Klemmen: obere Reihe bei y = 0, untere bei y = MOTOR6_HOEHE. */
  const MOTOR6_HOEHE = 80;
  const LEITER = ['L1', 'L2', 'L3', 'N', 'PE'];
  const DREHUNGEN = [0, 90, 180, 270];
  const TEXT_ZEICHEN = 500;
  /** Die Arten der Hand- und Sensorbetätigung; mehrere Kontakte eines Kennzeichens sind nur bei diesen erlaubt. */
  const HAND_UND_SENSOR = ['taster', 'schalter', 'not_halt', 'grenztaster', 'naeherungsschalter'];

  // ------------------------------------------------------------------
  // Anschlüsse
  // ------------------------------------------------------------------
  /** Zwei Anschlüsse `o` und `u` untereinander. */
  function zweiAnschluesse() {
    return [
      { key: 'o', x: 0, y: 0 },
      { key: 'u', x: 0, y: ANSCHLUSS_HOEHE },
    ];
  }

  /** n Pole nebeneinander: o1, u1 … on, un. */
  function polAnschluesse(n) {
    const aus = [];
    for (let i = 1; i <= n; i++) {
      const x = (i - 1) * POL_ABSTAND;
      aus.push({ key: 'o' + i, x: x, y: 0 });
      aus.push({ key: 'u' + i, x: x, y: ANSCHLUSS_HOEHE });
    }
    return aus;
  }

  /** Klemmen des Motors: oben U1 V1 W1, bei sechs Klemmen unten W2 U2 V2 (Reihenfolge am Klemmbrett). */
  function motorAnschluesse(sechs) {
    const aus = [
      { key: 'u1', x: 0, y: 0 },
      { key: 'v1', x: POL_ABSTAND, y: 0 },
      { key: 'w1', x: 2 * POL_ABSTAND, y: 0 },
    ];
    if (sechs) {
      aus.push({ key: 'w2', x: 0, y: MOTOR6_HOEHE });
      aus.push({ key: 'u2', x: POL_ABSTAND, y: MOTOR6_HOEHE });
      aus.push({ key: 'v2', x: 2 * POL_ABSTAND, y: MOTOR6_HOEHE });
    }
    return aus;
  }

  // ------------------------------------------------------------------
  // Regeln der Anschlussbezeichnung
  // ------------------------------------------------------------------
  /**
   * Die Regeln als Daten. Welcher Anschluss die kleinere Nummer trägt, wird nirgends geprüft; beide Schreibweisen
   * kommen in der Praxis vor.
   *   spule             A1 und A2
   *   haupt             Pol k trägt 2k-1 und 2k
   *   hilfs             zwei Ziffern: Ordnungsziffer (1 bis 9, an beiden Anschlüssen gleich, je Betriebsmittel
   *                     einmalig), dann Funktionsziffer; `besonders` ersetzt die ganze Bezeichnung bei einem
   *                     Betriebsmittel der angegebenen Art (Motorschutzrelais: 95-96 und 97-98);
   *                     `ohneOrdnungsziffer` listet die Arten (Hand- und Sensorbetätigung), bei denen die
   *                     Funktionsziffern allein genügen (1-2 und 3-4)
   *   hilfs_verzoegert  wie hilfs mit den Funktionsziffern der verzögerten Kontakte
   *   fest              fest am Symbol gedruckt, wird nicht beschriftet
   */
  const ANSCHLUSSREGELN = {
    spule: { paare: ['A1-A2'] },
    haupt: { paare: ['1-2', '3-4', '5-6'] },
    hilfs: {
      funktion: { oe: ['1', '2'], s: ['3', '4'] },
      besonders: { motorschutzrelais: { oe: ['95', '96'], s: ['97', '98'] } },
      ohneOrdnungsziffer: HAND_UND_SENSOR,
    },
    hilfs_verzoegert: {
      funktion: { oe: ['5', '6'], s: ['7', '8'] },
      besonders: {},
    },
    fest: {},
  };

  /** Die Stufen der Beschriftung je Gruppe: erlaubte Werte und Vorgabe (der erste Wert der Liste ist nicht die Vorgabe). */
  const BESCHRIFTUNG_STUFEN = {
    kennzeichen: { erlaubt: ['automatisch', 'auswahlliste', 'freitext'], vorgabe: 'freitext' },
    anschluesse: { erlaubt: ['automatisch', 'freitext'], vorgabe: 'freitext' },
    strompfade: { erlaubt: ['automatisch', 'von_hand'], vorgabe: 'automatisch' },
  };

  function beschriftungsstufen(beschriftung) {
    const quelle = beschriftung !== null && typeof beschriftung === 'object' ? beschriftung : {};
    const aus = {};
    Object.keys(BESCHRIFTUNG_STUFEN).forEach((name) => {
      const s = BESCHRIFTUNG_STUFEN[name];
      aus[name] = s.erlaubt.indexOf(quelle[name]) >= 0 ? quelle[name] : s.vorgabe;
    });
    return aus;
  }

  function kennzeichenSchluessel(bmk) {
    let text = typeof bmk === 'string' ? bmk.trim() : '';
    if (text.charAt(0) === '-') text = text.slice(1).trim();
    return text;
  }

  function zerlegeKennzeichen(bmk) {
    const m = /^([0-9]*)([A-Z])([0-9]+)$/.exec(kennzeichenSchluessel(bmk));
    return m ? { buchstabe: m[2], nummer: m[3] } : null;
  }

  function zerlegePaar(paar) {
    if (typeof paar !== 'string') return null;
    const teile = paar.split('-');
    if (teile.length !== 2 || !teile[0] || !teile[1]) return null;
    return teile;
  }

  function gleicheMenge(a, b) {
    return (a[0] === b[0] && a[1] === b[1]) || (a[0] === b[1] && a[1] === b[0]);
  }

  /**
   * Ob die Anschlussbezeichnungen eines Pols („13-14“, in beliebiger Reihenfolge) der Regel des Typs entsprechen.
   * kontext: { pol } (1 bis 3) bei der Regel haupt; { antrieb } die Art des Betriebsmittels bei den Hilfskontakten.
   * Die Eindeutigkeit der Ordnungsziffer je Betriebsmittel prüft diese Funktion nicht; sie sieht nur ein Symbol.
   */
  function paarRichtig(typ, paar, kontext) {
    const e = EINTRAEGE[typ];
    const p = zerlegePaar(paar);
    if (!e || !p || !e.anschlussregel) return false;
    const k = kontext || {};
    const regel = ANSCHLUSSREGELN[e.anschlussregel];
    if (e.anschlussregel === 'spule') return gleicheMenge(p, zerlegePaar(regel.paare[0]));
    if (e.anschlussregel === 'haupt') {
      const pol = k.pol === undefined ? 1 : k.pol;
      const soll = regel.paare[pol - 1];
      return soll !== undefined && gleicheMenge(p, zerlegePaar(soll));
    }
    if (e.anschlussregel === 'hilfs' || e.anschlussregel === 'hilfs_verzoegert') {
      const besonders = Object.prototype.hasOwnProperty.call(regel.besonders, k.antrieb) ? regel.besonders[k.antrieb] : null;
      if (besonders) return gleicheMenge(p, besonders[e.ruhe]);
      const funktion = regel.funktion[e.ruhe];
      const a = /^([1-9])([0-9])$/.exec(p[0]);
      const b = /^([1-9])([0-9])$/.exec(p[1]);
      const ohne = regel.ohneOrdnungsziffer;
      if (ohne && ohne.indexOf(k.antrieb) >= 0 && gleicheMenge(p, funktion)) return true;
      if (!a || !b || a[1] !== b[1]) return false;
      const ziffernA = a[2];
      const ziffernB = b[2];
      return gleicheMenge([ziffernA, ziffernB], funktion);
    }
    return false;
  }

  // ------------------------------------------------------------------
  // Die Tabelle
  // ------------------------------------------------------------------
  const EINTRAEGE = {};
  const REIHENFOLGE = [];

  function neu(typ, gruppe, name, felder) {
    const e = {
      typ: typ,
      gruppe: gruppe,
      name: name,
      symbol: typ,
      pole: null,
      anschluesse: zweiAnschluesse(),
      rolle: null,
      ruhe: null,
      verzoegerung: null,
      antrieb: null,
      buchstaben: [],
      anschlussregel: null,
      hilfskontakte: null,
      kurzschlussschutz: false,
      ueberlastschutz: false,
      inneres: null,
      versorgung: null,
      eingaenge: null,
      ausgaenge: null,
      adressen: null,
      angeboten: true,
    };
    Object.assign(e, felder);
    EINTRAEGE[typ] = Object.freeze(e);
    REIHENFOLGE.push(typ);
  }

  neu('schiene', 'Versorgung', 'Schiene', { rolle: 'quelle', anschluesse: [] });

  function schutz(typ, name, symbol, pole, antrieb, buchstaben, hilfskontakte, schuetztVor) {
    neu(typ, 'Schutz', name, {
      hilfskontakte: hilfskontakte,
      kurzschlussschutz: schuetztVor.indexOf('kurzschluss') >= 0,
      ueberlastschutz: schuetztVor.indexOf('ueberlast') >= 0,
      symbol: symbol,
      pole: pole,
      anschluesse: polAnschluesse(pole),
      rolle: 'schutz',
      antrieb: antrieb,
      buchstaben: buchstaben,
      anschlussregel: 'haupt',
    });
  }
  schutz('sicherung1', 'Schmelzsicherung, einpolig', 'sicherung', 1, 'sicherung', ['F'], 'hauptpole', ['kurzschluss']);
  schutz('sicherung3', 'Schmelzsicherung, dreipolig', 'sicherung', 3, 'sicherung', ['F'], 'hauptpole', ['kurzschluss']);
  schutz('ls1', 'Leitungsschutzschalter, einpolig', 'ls', 1, 'leitungsschutzschalter', ['F'], 'hauptpole', ['kurzschluss']);
  schutz('ls3', 'Leitungsschutzschalter, dreipolig', 'ls', 3, 'leitungsschutzschalter', ['F'], 'hauptpole', ['kurzschluss']);
  schutz('motorschutzschalter', 'Motorschutzschalter', 'motorschutzschalter', 3, 'motorschutzschalter', ['Q', 'F'], 'hauptpole', ['kurzschluss', 'ueberlast']);
  schutz('motorschutzrelais', 'Motorschutzrelais', 'motorschutzrelais', 3, 'motorschutzrelais', ['F'], 'ausloesung', ['ueberlast']);

  function kontakt(typ, name, ruhe, felder) {
    neu(typ, felder.gruppe, name, Object.assign({ pole: 1, rolle: 'kontakt', ruhe: ruhe }, felder));
  }
  kontakt('schliesser', 'Schließer', 's', { gruppe: 'Kontakte', buchstaben: null, anschlussregel: 'hilfs' });
  kontakt('oeffner', 'Öffner', 'oe', { gruppe: 'Kontakte', buchstaben: null, anschlussregel: 'hilfs' });
  kontakt('hauptkontakt3', 'Hauptkontakt, dreipolig', 's', {
    gruppe: 'Kontakte',
    pole: 3,
    anschluesse: polAnschluesse(3),
    buchstaben: null,
    anschlussregel: 'haupt',
  });
  kontakt('schliesser_anzug', 'Schließer, anzugverzögert', 's', {
    gruppe: 'Kontakte', verzoegerung: 'anzug', buchstaben: null, anschlussregel: 'hilfs_verzoegert',
  });
  kontakt('oeffner_anzug', 'Öffner, anzugverzögert', 'oe', {
    gruppe: 'Kontakte', verzoegerung: 'anzug', buchstaben: null, anschlussregel: 'hilfs_verzoegert',
  });
  kontakt('schliesser_abfall', 'Schließer, abfallverzögert', 's', {
    gruppe: 'Kontakte', verzoegerung: 'abfall', buchstaben: null, anschlussregel: 'hilfs_verzoegert',
  });
  kontakt('oeffner_abfall', 'Öffner, abfallverzögert', 'oe', {
    gruppe: 'Kontakte', verzoegerung: 'abfall', buchstaben: null, anschlussregel: 'hilfs_verzoegert',
  });

  function bedienung(stamm, gruppe, nameStamm, antrieb, buchstabe, schliesserFelder) {
    kontakt(stamm + '_s', nameStamm + ' (Schließer)', 's', Object.assign({
      gruppe: gruppe, antrieb: antrieb, buchstaben: [buchstabe], anschlussregel: 'hilfs',
    }, schliesserFelder));
    kontakt(stamm + '_oe', nameStamm + ' (Öffner)', 'oe', {
      gruppe: gruppe, antrieb: antrieb, buchstaben: [buchstabe], anschlussregel: 'hilfs',
    });
  }
  bedienung('taster', 'Betätigung', 'Taster', 'taster', 'S');
  bedienung('schalter', 'Betätigung', 'Schalter', 'schalter', 'S');
  // Ein Not-Halt muss öffnen, sonst bliebe ein Drahtbruch unbemerkt. Den Schließer gibt es nur noch für vorhandene Pläne.
  bedienung('nothalt', 'Betätigung', 'Not-Halt', 'not_halt', 'S', { angeboten: false });
  bedienung('grenztaster', 'Sensoren', 'Grenztaster', 'grenztaster', 'B');
  bedienung('naeherung', 'Sensoren', 'Näherungsschalter', 'naeherungsschalter', 'B');

  neu('spule', 'Spulen', 'Spule', {
    rolle: 'spule', antrieb: 'schuetz', buchstaben: ['Q', 'K'], anschlussregel: 'spule',
  });
  neu('spule_anzug', 'Spulen', 'Spule, anzugverzögert', {
    rolle: 'spule', verzoegerung: 'anzug', antrieb: 'zeitrelais_anzug', buchstaben: ['K'], anschlussregel: 'spule',
  });
  neu('spule_abfall', 'Spulen', 'Spule, abfallverzögert', {
    rolle: 'spule', verzoegerung: 'abfall', antrieb: 'zeitrelais_abfall', buchstaben: ['K'], anschlussregel: 'spule',
  });

  neu('leuchte', 'Verbraucher', 'Leuchte', { rolle: 'verbraucher', antrieb: 'leuchte', buchstaben: ['P', 'E'] });
  neu('motor3', 'Verbraucher', 'Drehstrommotor, drei Klemmen', {
    rolle: 'verbraucher', antrieb: 'motor3', anschluesse: motorAnschluesse(false), buchstaben: ['M'], anschlussregel: 'fest',
  });
  neu('motor6', 'Verbraucher', 'Drehstrommotor, sechs Klemmen', {
    rolle: 'verbraucher', antrieb: 'motor6', anschluesse: motorAnschluesse(true), buchstaben: ['M'], anschlussregel: 'fest',
  });

  neu('text', 'Sonstiges', 'Freier Text', { rolle: 'text', anschluesse: [] });

  const GRUPPEN = ['Versorgung', 'Schutz', 'Steuergeräte', 'Kontakte', 'Betätigung', 'Sensoren', 'Spulen', 'Verbraucher', 'Sonstiges'];

  // ------------------------------------------------------------------
  // Abfragen
  // ------------------------------------------------------------------
  function eintrag(typ) {
    return typeof typ === 'string' && Object.prototype.hasOwnProperty.call(EINTRAEGE, typ) ? EINTRAEGE[typ] : null;
  }

  function hatAnschluss(e, key) {
    return typeof key === 'string' && e.anschluesse.some((a) => a.key === key);
  }

  function pruefeAdressen(e, wo) {
    const a = e.adressen;
    const passt = (liste, klemmen) => Array.isArray(liste) && liste.length === klemmen.length;
    if (!istObjekt(a) || !passt(a.eingaenge, e.eingaenge) || !passt(a.ausgaenge, e.ausgaenge)) {
      throw new Error(wo + 'adressen muss je Eingang und je Ausgang einen Namen nennen.');
    }
    const namen = a.eingaenge.concat(a.ausgaenge);
    if (namen.some((n, i) => typeof n !== 'string' || n === '' || namen.indexOf(n) !== i)) {
      throw new Error(wo + 'Jede Adresse muss ein eigener Name sein.');
    }
  }

  /** Prüft die Erklärung der Klemmen eines Bauteils mit Innenleben gegen seine Anschlüsse; wirft bei einem Fehler. */
  function pruefeInneres(e) {
    const wo = 'PlanBibliothek: ' + e.typ + ': ';
    if (typeof e.inneres !== 'string' || e.inneres === '') throw new Error(wo + 'inneres muss der Name des Verhaltens sein.');
    const v = e.versorgung;
    if (!v || !hatAnschluss(e, v.leiter) || !hatAnschluss(e, v.neutral) || v.leiter === v.neutral) {
      throw new Error(wo + 'versorgung braucht zwei verschiedene Anschlüsse als leiter und neutral.');
    }
    if (!Array.isArray(e.eingaenge) || !e.eingaenge.every((k) => hatAnschluss(e, k))) {
      throw new Error(wo + 'eingaenge muss eine Liste vorhandener Anschlüsse sein.');
    }
    const paarFehlt = (p) => !Array.isArray(p) || p.length !== 2 || !hatAnschluss(e, p[0]) || !hatAnschluss(e, p[1]);
    if (!Array.isArray(e.ausgaenge) || e.ausgaenge.some(paarFehlt)) {
      throw new Error(wo + 'ausgaenge muss eine Liste von Paaren vorhandener Anschlüsse sein.');
    }
    if (e.adressen !== null) pruefeAdressen(e, wo);
  }

  function ergaenze(typ, eintragFelder) {
    if (typeof typ !== 'string' || typ === '' || Object.prototype.hasOwnProperty.call(EINTRAEGE, typ)) {
      throw new Error('PlanBibliothek: Den Typ „' + typ + '“ gibt es bereits oder er ist kein Name.');
    }
    const f = Object.assign({}, eintragFelder);
    if (typeof f.name !== 'string' || GRUPPEN.indexOf(f.gruppe) < 0) {
      throw new Error('PlanBibliothek: ' + typ + ': Es fehlen name und eine bekannte gruppe.');
    }
    const gruppe = f.gruppe;
    const name = f.name;
    delete f.gruppe;
    delete f.name;
    delete f.typ;
    neu(typ, gruppe, name, f);
    if (EINTRAEGE[typ].inneres !== null) {
      try {
        pruefeInneres(EINTRAEGE[typ]);
      } catch (fehler) {
        delete EINTRAEGE[typ];
        REIHENFOLGE.pop();
        throw fehler;
      }
    }
  }

  function typen() {
    return REIHENFOLGE.map((t) => EINTRAEGE[t]);
  }

  function gruppen() {
    return GRUPPEN.slice();
  }

  function typenDerGruppe(gruppe) {
    return typen().filter((e) => e.gruppe === gruppe);
  }

  function angeboteneDerGruppe(gruppe) {
    return typenDerGruppe(gruppe).filter((e) => e.angeboten);
  }

  function schutzfunktionen(art) {
    const e = typen().find((x) => x.rolle === 'schutz' && x.antrieb === art);
    if (e === undefined) return [];
    return (e.kurzschlussschutz ? ['kurzschluss'] : []).concat(e.ueberlastschutz ? ['ueberlast'] : []);
  }

  function entspricht(art, gefordert) {
    const vorhanden = schutzfunktionen(art);
    return art !== gefordert && schutzfunktionen(gefordert).some((f) => vorhanden.indexOf(f) >= 0);
  }

  /** Die Pole eines Symbols: je Anschluss `o<n>` der Partner `u<n>` (bei einem Symbol ohne Zahl `o` und `u`). */
  function polPaare(typ) {
    const e = eintrag(typ);
    const aus = [];
    if (!e) return aus;
    e.anschluesse.forEach((a) => {
      const m = /^o([0-9]*)$/.exec(a.key);
      if (!m) return;
      const partner = 'u' + m[1];
      if (e.anschluesse.some((x) => x.key === partner)) aus.push({ pol: aus.length + 1, o: a.key, u: partner });
    });
    return aus;
  }

  /** Dreht (x, y) um den Ursprung um dreh Grad im Uhrzeigersinn (y zeigt nach unten). */
  function drehe(x, y, dreh) {
    switch (dreh || 0) {
      case 0: return { x: x, y: y };
      case 90: return { x: -y, y: x };
      case 180: return { x: -x, y: -y };
      case 270: return { x: y, y: -x };
    }
    throw new Error('PlanBibliothek: Ungültige Drehung: ' + dreh);
  }

  /** Absolute Lage der Anschlüsse eines gesetzten Bauteils (Ursprung = erster Anschluss des ungedrehten Symbols). */
  function anschlussLagen(bauteil) {
    const e = eintrag(bauteil.typ);
    if (!e) throw new Error('PlanBibliothek: Unbekannter Bauteiltyp: ' + bauteil.typ);
    return e.anschluesse.map((a) => {
      const p = drehe(a.x, a.y, bauteil.dreh);
      return { key: a.key, x: bauteil.x + p.x, y: bauteil.y + p.y };
    });
  }

  /** Die Linie einer Schiene: waagerecht von (x, y) nach (x + laenge, y). */
  function schienenLinie(bauteil) {
    return { x1: bauteil.x, y1: bauteil.y, x2: bauteil.x + bauteil.laenge, y2: bauteil.y };
  }

  /** Ob `objekt` den Schlüssel selbst hat; die einzige Art, Schlüssel aus einer Datei in einem fremden Objekt zu suchen. */
  function hat(objekt, schluessel) {
    return Object.prototype.hasOwnProperty.call(objekt, schluessel);
  }

  function istObjekt(v) {
    return v !== null && typeof v === 'object' && !Array.isArray(v);
  }

  return {
    hat, istObjekt, BESCHRIFTUNG_STUFEN,
    RASTER, POL_ABSTAND, ANSCHLUSS_HOEHE, MOTOR6_HOEHE, LEITER, DREHUNGEN, TEXT_ZEICHEN, HAND_UND_SENSOR, ANSCHLUSSREGELN,
    eintrag, typen, typenDerGruppe, angeboteneDerGruppe, gruppen, anschlussLagen, schienenLinie, drehe, paarRichtig, ergaenze, polPaare,
    schutzfunktionen, entspricht,
    kennzeichenSchluessel, zerlegeKennzeichen, beschriftungsstufen,
  };
});
