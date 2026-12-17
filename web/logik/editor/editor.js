/*
 * LOGO-Schaltungseditor (abgespeckt, im Stil von LOGO!Soft Comfort).
 *
 * Wozu: Schüler bauen in der Klausur ein LOGO!-Programm (Funktionsplan) und
 * testen es im Simulationsmodus. Später steckt der Editor in einer STACK-Frage
 * (abgeschotteter iframe, kein Netz). Deshalb gehört dazu nur editor.css; die
 * einzige Abhängigkeit ist window.LogoSim (kern/logo-sim.js).
 *
 * Ein- und Ausgänge sind normale Teile der Schaltung (Eingangsbausteine, Ausgänge), die man aus der
 * Leiste auf die Fläche legt; der Editor beginnt mit aufgabe.ausgangsstellung. Optionale Teile je nach
 * aufgabe.anzeige: Rückmeldung („Lösung prüfen“, braucht window.LogoPruef = kern/logo-pruef.js) und
 * Musterlösung als zweite Seite. Die Hilfetexte kommen aus window.LOGO_HILFE (editor/hilfe.js, optional).
 *
 * Schnittstelle:
 *   const editor = LogoEditor.starte(container, aufgabe, { beiAenderung(editor, seite) { … } });
 *   editor.schaltung()  Schaltungsformat (skills/logikaufgabe/references/format.md) der eigenen Lösung mit Positionen: bloecke[{id, typ, …, x, y}]
 *                       in Anlegereihenfolge, Bausteine mit ein, neg_ein?, neg_aus?, Eingangsbausteine {id:'E1', typ:'I',
 *                       eingang:'I1'}, Ausgänge {id:'Q1', typ:'Q', ein:[quelle]}; dazu einstellungen {I3: {name, art},
 *                       Q1: {name}} (nur Abweichungen von der Aufgabe, nur wenn es welche gibt)
 *   editor.antwort()    Zahlenliste für den Maxima-Prüfkern als Text, z. B. "[[[6,-3,0],[8,1,0]],[2]]", die eigene
 *                       Lösung (nie die Musterlösung), mit der unveränderten Aufgabe: LogoSim.antwortListe
 *   editor.lade(s)      Schaltung in die eigene Lösung laden (und diese Seite zeigen); ohne Positionen wird automatisch
 *                       angeordnet; die Ansicht passt sich an, wenn die Schaltung sonst breiter als die Fläche wäre
 *   editor.seite(id)    'eigen' | 'muster' zeigen; ohne Argument die angezeigte Seite lesen. schaltung(id) und lade(s, id)
 *                       nehmen ebenfalls eine Seite (Vorbereitung für einen Erstellmodus)
 *   editor.pruefe()     wie der Knopf „Lösung prüfen“ (nur mit anzeige.feedback); gibt den Bericht zurück
 *                       Im Lesemodus mit Anforderungen und LogoPruef (abgegebener Versuch) rechnet der Editor auch ohne
 *                       anzeige.feedback die Auswertung und zeigt Punkte und Rückmeldung (Nachbewerten durch die Lehrkraft)
 *   editor.modus(m)     'bearbeiten' | 'simulation' setzen; ohne Argument den Modus lesen
 *   editor.zoom(z)      Zoomstufe setzen (1 = 100 %); ohne Argument lesen
 *   editor.einpassen()  Zoom und Ausschnitt so wählen, dass die ganze Schaltung sichtbar ist
 *   beiAenderung        wird nach jeder Änderung einer Seite aufgerufen (Argument 2: ihre Id; nicht im
 *                       Simulationsmodus, nicht beim Start, beim Verschieben erst nach dem Loslassen)
 *   editor.stand()      der Stand der eigenen Lösung zum Speichern (standErzeugen); editor.ladeStand(text, name) liest
 *                       einen gespeicherten Stand (HTML-Seite oder JSON) und lädt ihn, wenn er zur Aufgabe gehört
 *   editor.sperre()     schaltet in den Lesemodus (siehe nurLesen); nicht umkehrbar
 *
 * Weitere Optionen von starte (alle freiwillig):
 *   nurLesen            true: Lesemodus. Keine Änderung der Schaltung (keine Bausteinleiste, kein Ziehen, Verbinden,
 *                       Löschen, Negieren, Rückgängig, keine Eigenschaften, kein Laden), kein Kontextmenü; Verschieben
 *                       der Ansicht, Zoom und Simulation bleiben. Mit anzeige.feedback öffnet sich die Rückmeldung sofort.
 *   lesenHinweis        Text des Bandes oben im Lesemodus (Vorgabe: „Abgegeben – nur Ansicht und Simulation“)
 *   stand               Schaltung, mit der die eigene Lösung beginnt (statt der Ausgangsstellung)
 *   fuellen             true: der Editor füllt die Höhe seines Behälters (sonst 62 % der Fensterhöhe)
 *   dateiErzeugen       Funktion (stand) → { name, text, mime } für „Speichern“ im Menü „Datei“ (nur mit anzeige.export); fehlt
 *                       sie, lädt der Editor den Stand als JSON herunter; null: Speichern geht hier nicht, der Menüpunkt fehlt
 *   beiDownload         Funktion ({ ok, fehler }) nach jedem Download-Versuch (Diagnose)
 *   beiFertig           nur Erstellmodus: Funktion (entwurf) → Promise. Mit ihr heißt der Menüpunkt „Fertig – an die KI geben“
 *                       (statt „Speichern“) und gibt den Entwurf (Aufbau: Entwurf.exportiere) an die Funktion statt in den Download-Ordner;
 *                       lehnt das Promise ab, bleibt der Entwurf stehen und der Fehler erscheint in der Meldung
 *   beiAbbruch          nur Erstellmodus: Funktion () → Promise. Mit ihr gibt es einen Knopf „Abbrechen“ (fragt bei
 *                       Änderungen vorher nach)
 *
 * Knopf „Debug-Informationen kopieren“ (ganz rechts in der Werkzeugleiste): nur im Modus „Bewertung prüfen“
 *                       (debugKnopfSichtbar). Option `version` (Text) steht darin.
 *
 * Werkzeugleiste: links das Menü „Datei“, dann feste Gruppen (Bearbeiten, Ansicht, im Erstellmodus Seitenwahl,
 * Prüfen), rechts die Simulation. Das Menü hat im Lösungsmodus „Öffnen …“ und „Speichern“ (anzeige.export), „In
 * Zwischenablage kopieren“ und „Aus Zwischenablage laden“ (anzeige.zwischenablage); im Erstellmodus Neu, Öffnen …,
 * Beispiel öffnen und Speichern. Ohne Einträge gibt es kein Menü.
 *
 * Bedienung (Bearbeitungsmodus): Bausteine, Eingänge und Ausgänge aus der Leiste ziehen; Leitung vom Ausgang
 * zum Eingang ziehen (oder umgekehrt); ein Leitungsende an einem belegten Eingang aufnehmen und umhängen oder
 * ins Leere ziehen (löscht); Doppelklick auf einen Pin eines Bausteins negiert ihn; Rahmen aufziehen oder
 * Umschalt+Klick wählt mehrere Teile; Rechtsklick öffnet das Menü (Eigenschaften, Hilfe, Löschen); Strg+Mausrad zoomt.
 *
 * Aufbau der Datei:
 *   1. Maße und Formen der Bausteine
 *   2. Modell: reine Logik ohne DOM (Knoten, Leitungen samt Wegfindung, Rückgängig, Einstellungen,
 *      Schaltungsformat, Antwort). Steht für Tests in Node als LogoEditor._modell bereit.
 *   3. Figuren: SVG-Zeichnung von Bausteinen, Ein- und Ausgängen, Zeitdiagramm der Hilfe
 *   4. Editor: Oberfläche, Seiten, Kontextmenü, Fenster, Rückmeldung, Bearbeiten, Zoom, Simulationsmodus
 */
(function (global) {
  'use strict';

  const LogoSim = global.LogoSim;
  if (!LogoSim) throw new Error('LogoEditor: LogoSim (kern/logo-sim.js) muss vorher geladen sein.');

  // ==================================================================
  // 1. Maße und Formen
  // ==================================================================
  // Alle Maße in „Modellpixeln“ der Arbeitsfläche; der Zoom skaliert nur die Darstellung.
  // Positionen der Bausteine und alle Pin-Punkte liegen auf dem Raster, damit
  // Leitungen sauber auf Rasterlinien laufen.
  const RASTER = 10;
  const RAND = 20;          // kleinster Abstand eines Bausteins zum Rand der Fläche
  const PIN = 10;           // Länge der Pin-Linien links und rechts am Baustein
  const NEG_R = 4;          // Radius des Negationskreises
  const MAX_VERLAUF = 200;  // so viele Schritte merkt sich „Rückgängig“
  const PIN_TREFFER = 12;   // Trefferradius um einen Pin in Bildschirmpixeln (in jeder Zoomstufe)
  const ZOOM_MIN = 0.4;
  const ZOOM_MAX = 3;
  const ZOOM_EINPASSEN_MAX = 1.5;   // „Einpassen“ vergrößert höchstens so weit
  const DOPPELKLICK_MS = 500;       // Zeit für den zweiten Klick der Pin-Negation
  const SCHNELL_AB_MS = 40;         // dauert die Wegfindung länger, wird sie beim Verschieben vereinfacht

  // x, y = linke obere Ecke des Kastens. `ein` und `aus` sind die Höhen der Pins
  // im Kasten. Die Anschlusspunkte der Leitungen liegen am Ende der Pin-Linien.
  // `negiert`: der Ausgang hat schon eingebaut einen Negationskreis.
  const FORMEN = {
    AND:  { symbol: '&',  w: 60, h: 80, ein: [10, 30, 50, 70], aus: 40, negiert: false },
    OR:   { symbol: '≥1', w: 60, h: 80, ein: [10, 30, 50, 70], aus: 40, negiert: false },
    NOT:  { symbol: '1',  w: 60, h: 40, ein: [20], aus: 20, negiert: true },
    NAND: { symbol: '&',  w: 60, h: 80, ein: [10, 30, 50, 70], aus: 40, negiert: true },
    NOR:  { symbol: '≥1', w: 60, h: 80, ein: [10, 30, 50, 70], aus: 40, negiert: true },
    XOR:  { symbol: '=1', w: 60, h: 40, ein: [10, 30], aus: 20, negiert: false },
    RS:   { symbol: 'RS', w: 60, h: 60, ein: [10, 50], aus: 30, negiert: false, pinNamen: ['S', 'R'] },
  };
  const EINGANG = { w: 70, h: 60, aus: 40 };            // Eingang I (Kästchen mit Kontaktsymbol, Ausgang auf Höhe des Kontakts)
  const AUSGANG = { w: 50, h: 40, ein: 20, aus: 20 };   // Ausgang Q (Kästchen)
  // Längste Kopfzeile über I/Q (Name und Bedeutung) in Zeichen: bleibt im üblichen Raster (Spaltenabstand 110 px)
  // neben den Nachbarn; Längeres wird mit „…“ gekürzt und steht vollständig im Tooltip.
  const KOPF_MAX = 16;

  /** Kasten eines Knotens: Baustein, Eingang I oder Ausgang Q. */
  const kastenVon = (typ) => FORMEN[typ] || (typ === 'I' ? EINGANG : AUSGANG);

  // Pinzahl der Formen muss zur Simulation passen.
  Object.keys(FORMEN).forEach((typ) => {
    if (!LogoSim.TYPEN[typ] || LogoSim.TYPEN[typ].eingaenge !== FORMEN[typ].ein.length) {
      throw new Error(`LogoEditor: Form von ${typ} passt nicht zu LogoSim.TYPEN.`);
    }
  });

  // Bausteinleiste links (wie in LOGO!Soft: Gruppen mit Symbol und Namen).
  const GRUPPEN = [
    { name: 'Ein- und Ausgänge', typen: ['I', 'Q'] },
    { name: 'Grundfunktionen', typen: ['AND', 'OR', 'NOT', 'NAND', 'NOR', 'XOR'] },
    { name: 'Sonderfunktionen', typen: ['RS'] },
  ];
  const TYPNAMEN = { I: 'Eingang (I)', Q: 'Ausgang (Q)', AND: 'AND', OR: 'OR', NOT: 'NOT', NAND: 'NAND', NOR: 'NOR', XOR: 'XOR', RS: 'RS-Flipflop' };
  const TYPINFO = {
    I: 'Eingang: Taster oder Schalter der Anlage',
    Q: 'Ausgang: Gerät der Anlage, zum Beispiel ein Motorschütz',
    AND: 'UND', OR: 'ODER', NOT: 'Negation (NICHT)', NAND: 'NICHT-UND', NOR: 'NICHT-ODER',
    XOR: 'Exklusiv-ODER', RS: 'RS-Flipflop: S setzt, R setzt zurück (Rücksetzen hat Vorrang)',
  };
  const ARTTEXT = { taster_schliesser: 'Taster Schließer', taster_oeffner: 'Taster Öffner', schalter: 'Schalter' };

  // Standardplätze und automatische Anordnung. Die Spalten liegen eng beieinander, damit auch
  // Schaltungen mit sieben Spalten (Musterlösung muehle-band) in eine Fläche von rund 1000 px passen.
  const LAYOUT = {
    eingangX: 30, ausgangX: 560, startY: 40, eingangAbstand: 110,
    spalteX: 150, spaltenAbstand: 110, zeilenLuecke: 40, ausgangAbstand: 90,
  };

  const raster = (v) => Math.round(v / RASTER) * RASTER;
  const begrenze = (v) => Math.max(RAND, raster(v));
  const klemme = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

  /** Grobe Textbreite (Pixel) für die Sperrflächen der Beschriftung; lieber zu groß als zu klein. */
  const textBreite = (text, pixel, fett) => Math.ceil(String(text).length * pixel * (fett ? 0.58 : 0.52)) + 2;

  // ==================================================================
  // 2. Modell (reine Logik, kein DOM)
  // ==================================================================

  /** Einfacher orthogonaler Leitungsweg von Pin-Punkt a (Ausgang) nach b (Eingang). Rückfall und Ziehvorschau. */
  function wegBerechnen(a, b, untenA, untenB) {
    let punkte;
    if (b.x - a.x >= 2 * PIN) {
      // Vorwärts: waagerecht, Knick auf halber Strecke, waagerecht.
      const mx = raster((a.x + b.x) / 2);
      punkte = [a, { x: mx, y: a.y }, { x: mx, y: b.y }, b];
    } else {
      // Rückwärts (Rückführung, Eigenrückkopplung): unterhalb beider Bausteine herum.
      const bahn = raster(Math.max(untenA, untenB) + 20);
      punkte = [
        a, { x: a.x + PIN, y: a.y }, { x: a.x + PIN, y: bahn },
        { x: b.x - PIN, y: bahn }, { x: b.x - PIN, y: b.y }, b,
      ];
    }
    return vereinfache(punkte);
  }

  /** Einfacher Weg (Knick in der Mitte) für die Vorschaulinie beim Ziehen. */
  function einfacherWeg(a, b) {
    const mx = raster((a.x + b.x) / 2);
    return vereinfache([a, { x: mx, y: a.y }, { x: mx, y: b.y }, b]);
  }

  /** Entfernt doppelte und auf einer Geraden liegende Zwischenpunkte. */
  function vereinfache(punkte) {
    const aus = [];
    for (const p of punkte) {
      const n = aus.length;
      if (n && aus[n - 1].x === p.x && aus[n - 1].y === p.y) continue;
      if (n >= 2) {
        const a = aus[n - 2], b = aus[n - 1];
        if ((a.x === b.x && b.x === p.x) || (a.y === b.y && b.y === p.y)) aus.pop();
      }
      aus.push(p);
    }
    return aus;
  }

  // ------------------------------------------------------------------
  // Leitungsführung: A*-Suche auf dem 10-px-Raster
  // ------------------------------------------------------------------
  // Ziel: Leitungen laufen orthogonal und nie durch Bausteine oder deren Beschriftung.
  // Hindernisse sind die Sperrflächen (`sperr`) aller Knoten samt Rand; alle Pin-Punkte
  // außer Start und Ziel sind ebenfalls gesperrt, damit keine Leitung über einen fremden
  // Pin läuft und dort wie angeschlossen aussieht. Eine Leitung verlässt den Ausgang immer
  // nach rechts und erreicht den Eingang immer von links. Ein Schritt kostet 1, ein Knick
  // KNICK. Läuft eine Leitung auf einem Stück, das schon eine Leitung einer anderen Quelle
  // belegt, kostet jeder Schritt UEBERLAPP mehr: Überlappen ist erlaubt (Kreuzen sowieso),
  // wird aber vermieden, wo es einen Umweg gibt. Gleiche Quelle darf ein Stück teilen.
  // Findet die Suche nichts, bleibt der einfache Weg (wegBerechnen).
  const KNICK = 5;
  const UEBERLAPP = 5;
  const ROUTER_LUFT = 60;        // so viel Platz über den Rand der Knoten hinaus darf eine Leitung nutzen
  const ROUTER_MAX = 60000;      // so viele Gitterzustände untersucht eine Suche höchstens
  const DX = [1, 0, -1, 0], DY = [0, 1, 0, -1];   // Richtungen 0 Ost, 1 Süd, 2 West, 3 Nord

  /** Binärer Haufen (kleinster Schlüssel zuerst). */
  class Haufen {
    constructor() { this.k = []; this.w = []; }
    get laenge() { return this.k.length; }
    push(schluessel, wert) {
      const k = this.k, w = this.w;
      let i = k.length;
      k.push(schluessel); w.push(wert);
      while (i > 0) {
        const p = (i - 1) >> 1;
        if (k[p] <= schluessel) break;
        k[i] = k[p]; w[i] = w[p]; i = p;
      }
      k[i] = schluessel; w[i] = wert;
    }
    pop() {
      const k = this.k, w = this.w;
      const oben = w[0];
      const lk = k.pop(), lw = w.pop();
      const n = k.length;
      if (n > 0) {
        let i = 0;
        for (;;) {
          let c = 2 * i + 1;
          if (c >= n) break;
          if (c + 1 < n && k[c + 1] < k[c]) c++;
          if (k[c] >= lk) break;
          k[i] = k[c]; w[i] = w[c]; i = c;
        }
        k[i] = lk; w[i] = lw;
      }
      return oben;
    }
  }

  /**
   * Wege für mehrere Leitungen. `knoten` sind Geometrien (mit `sperr`, `ein`, `aus`),
   * `auftraege` = [{quelle, von, nach}] mit Pin-Punkten auf dem Raster.
   * Ergebnis je Auftrag: Punktliste (nur Eckpunkte) oder null, wenn kein Weg gefunden wurde.
   */
  function routeLeitungen(knoten, auftraege) {
    let maxX = 0, maxY = 0;
    for (const g of knoten) {
      for (const r of g.sperr) { maxX = Math.max(maxX, r.x1); maxY = Math.max(maxY, r.y1); }
      if (g.aus) { maxX = Math.max(maxX, g.aus.x); maxY = Math.max(maxY, g.aus.y); }
    }
    const gw = Math.ceil(maxX / RASTER) + ROUTER_LUFT / RASTER + 1;
    const gh = Math.ceil(maxY / RASTER) + ROUTER_LUFT / RASTER + 1;
    const blk = new Uint8Array(gw * gh);          // 0 frei, 1 Fläche eines Knotens, 2 Pin-Punkt
    for (const g of knoten) {
      for (const r of g.sperr) {
        const x0 = Math.max(0, Math.ceil(r.x0 / RASTER)), x1 = Math.min(gw - 1, Math.floor(r.x1 / RASTER));
        const y0 = Math.max(0, Math.ceil(r.y0 / RASTER)), y1 = Math.min(gh - 1, Math.floor(r.y1 / RASTER));
        for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) blk[y * gw + x] = 1;
      }
    }
    const knotenNr = (p) => {
      const x = Math.round(p.x / RASTER), y = Math.round(p.y / RASTER);
      return x >= 0 && y >= 0 && x < gw && y < gh ? y * gw + x : -1;
    };
    for (const g of knoten) {
      for (const p of g.ein.concat(g.aus ? [g.aus] : [])) { const n = knotenNr(p); if (n >= 0) blk[n] = 2; }
    }

    const belegt = new Int16Array(gw * gh * 2);   // je Kante (waagerecht/senkrecht ab Knoten): 0 frei, Quelle+1, -1 mehrere
    const gk = new Float32Array(gw * gh * 4);     // beste Kosten je Zustand (Knoten, Richtung)
    const vor = new Int32Array(gw * gh * 4);      // Vorgängerzustand
    const zu = new Uint8Array(gw * gh * 4);       // Zustand erledigt

    function suche(sn, zn, eigner) {
      gk.fill(Infinity);
      zu.fill(0);
      const zx = zn % gw, zy = (zn / gw) | 0;
      const rest = (n) => Math.abs((n % gw) - zx) + Math.abs(((n / gw) | 0) - zy);
      const haufen = new Haufen();
      gk[sn * 4] = 0;
      haufen.push(rest(sn), sn * 4);
      let geprueft = 0;
      while (haufen.laenge) {
        const z = haufen.pop();
        if (zu[z]) continue;
        zu[z] = 1;
        const n = z >> 2, d = z & 3;
        if (n === zn) {
          const knotenListe = [];
          for (let t = z; ; t = vor[t]) { knotenListe.push(t >> 2); if ((t >> 2) === sn) break; }
          return knotenListe.reverse();
        }
        if (++geprueft > ROUTER_MAX) return null;
        const nx0 = n % gw, ny0 = (n / gw) | 0;
        for (let k = 0; k < 3; k++) {
          let nd;
          if (n === sn) { if (k > 0) break; nd = 0; }     // vom Ausgang immer nach rechts
          else nd = k === 0 ? d : k === 1 ? (d + 1) & 3 : (d + 3) & 3;
          const nx = nx0 + DX[nd], ny = ny0 + DY[nd];
          if (nx < 0 || ny < 0 || nx >= gw || ny >= gh) continue;
          const m = ny * gw + nx;
          if (m === zn) { if (nd !== 0) continue; }        // den Eingang nur von links betreten
          else if (blk[m]) continue;
          const b = belegt[(n < m ? n : m) * 2 + (nd & 1)];
          const t = gk[z] + 1 + (nd !== d ? KNICK : 0) + (b !== 0 && b !== eigner ? UEBERLAPP : 0);
          const mz = m * 4 + nd;
          if (t < gk[mz]) { gk[mz] = t; vor[mz] = z; haufen.push(t + rest(m) * 1.001, mz); }
        }
      }
      return null;
    }

    const eigner = new Map();
    const laenge = auftraege.map((a) => Math.abs(a.nach.x - a.von.x) + Math.abs(a.nach.y - a.von.y));
    const reihenfolge = auftraege.map((_, i) => i).sort((i, j) => laenge[i] - laenge[j] || i - j);
    const wege = new Array(auftraege.length).fill(null);
    for (const i of reihenfolge) {
      const a = auftraege[i];
      const sn = knotenNr(a.von), zn = knotenNr(a.nach);
      if (sn < 0 || zn < 0) continue;
      if (!eigner.has(a.quelle)) eigner.set(a.quelle, eigner.size + 1);
      const nr = eigner.get(a.quelle);
      const liste = suche(sn, zn, nr);
      if (!liste) continue;
      for (let j = 0; j + 1 < liste.length; j++) {
        const p = liste[j], q = liste[j + 1];
        const kante = (p < q ? p : q) * 2 + (Math.abs(p - q) === 1 ? 0 : 1);
        belegt[kante] = belegt[kante] === 0 || belegt[kante] === nr ? nr : -1;
      }
      wege[i] = vereinfache(liste.map((n) => ({ x: (n % gw) * RASTER, y: ((n / gw) | 0) * RASTER })));
    }
    return wege;
  }

  /**
   * Verzweigungen für Leitungspunkte: alle Punkte, an denen sich Leitungen derselben Quelle
   * trennen (mindestens drei Richtungen laufen zusammen). `wege` sind Punktlisten.
   */
  function verzweigungen(wege) {
    const richtungen = new Map();     // "x,y" → Bits Ost 1, Süd 2, West 4, Nord 8
    const merke = (x, y, bit) => { const k = x + ',' + y; richtungen.set(k, (richtungen.get(k) || 0) | bit); };
    for (const w of wege) {
      for (let i = 0; i + 1 < w.length; i++) {
        const a = w[i], b = w[i + 1];
        const dx = Math.sign(b.x - a.x), dy = Math.sign(b.y - a.y);
        const hin = dx > 0 ? 1 : dy > 0 ? 2 : dx < 0 ? 4 : 8;
        const her = dx > 0 ? 4 : dy > 0 ? 8 : dx < 0 ? 1 : 2;
        let x = a.x, y = a.y;
        merke(x, y, hin);
        while (x !== b.x || y !== b.y) {
          x += dx * RASTER; y += dy * RASTER;
          merke(x, y, her);
          if (x !== b.x || y !== b.y) merke(x, y, hin);
        }
      }
    }
    const punkte = [];
    for (const [k, bits] of richtungen) {
      if (((bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1) + ((bits >> 3) & 1)) >= 3) {
        const [x, y] = k.split(',').map(Number);
        punkte.push({ x, y });
      }
    }
    return punkte;
  }

  /**
   * Die Größen eines Ausdrucks (Anforderung): Ids der Eingänge und Ausgänge der Aufgabe, die darin
   * vorkommen, in Reihenfolge der Aufgabe. Wirft wie LogoSim.parse bei einem fehlerhaften Ausdruck.
   */
  function ausdruckGroessen(aufgabe, ausdruck) {
    const baum = LogoSim.parse(ausdruck, LogoSim.namensraum(aufgabe));
    const e = new Set(), a = new Set();
    (function gehe(n) {
      if (n.v) { if (n.v.art === 'e') e.add(n.v.i); else a.add(n.v.k); }
      for (const k of ['l', 'r', 'x']) if (n[k]) gehe(n[k]);
    })(baum);
    const ids = (liste, menge) => liste.map((x) => x.id).filter((_, i) => menge.has(i));
    return { eingaenge: ids(aufgabe.eingaenge || [], e), ausgaenge: ids(aufgabe.ausgaenge || [], a) };
  }

  /**
   * Eine Seite des Editors: eine Schaltung mit eigenem Rückgängig-Verlauf. Alle Knoten stehen in
   * einer Liste `bloecke` in Anlegereihenfolge:
   *   Baustein  {id: 'B001', typ: 'AND'…, ein: [quelle|null, …], negEin: [0|1, …], negAus, x, y}
   *   Eingang   {id: 'E1', typ: 'I', eingang: 'I1', ein: [], x, y}
   *   Ausgang   {id: 'Q1', typ: 'Q', ein: [quelle|null], x, y}       (id = Nummer)
   * Wie in LOGO!Soft Comfort liegt jede Nummer I1–I8 und Q1–Q4 höchstens einmal auf der Fläche (nur eine geladene
   * Datei kann einen Eingang mehrfach enthalten; sie bleibt dann unverändert).
   * Name, Beschreibung und Schaltverhalten gelten je Nummer (Eingang I3, Ausgang Q1), nicht je Knoten, und stehen in
   * `einstellungen` {I3: {name, text, art}, Q1: {name, text}} (nur Abweichungen von der Aufgabe, die für die Nummern
   * der Aufgabe Name, Beschreibung und Schaltverhalten nennt). Ein Eingang, den die Aufgabe nicht hat (fremd), ist
   * zunächst ein Taster (Schließer) ohne Namen. Die Einstellungen der Lernenden gelten nur für ihre Ansicht und die
   * Simulation im Editor: Bewertet wird mit den Eingängen der Aufgabe, ein fremder Eingang wird nie betätigt
   * (LogoSim.uebersetze), denn sonst ließe sich die Bewertung durch ein anderes Schaltverhalten verändern.
   */
  class Modell {
    constructor(aufgabe) {
      this.aufgabe = aufgabe;
      this._initNamen();
      this.bloecke = [];
      this.einstellungen = {};
      this.zaehler = 0;      // zuletzt vergebene Bausteinnummer B### (wird nie neu vergeben)
      this.zaehlerE = 0;     // zuletzt vergebene Nummer eines Eingangsbausteins E#
      this.vergangenheit = [];
      this.zukunft = [];
      this._wege = null;     // letzte vollständige Wegfindung (Schlüssel, Wege je Leitung)
      this.routenMs = 0;     // Dauer der letzten vollständigen Wegfindung
      this._merker = new Map();
      this.nurLesen = false; // gesperrt: keine Änderung mehr möglich (Lesemodus), siehe sperre()
    }

    /**
     * Sperrt das Modell für immer gegen Änderungen (Lesemodus nach der Abgabe, Musterlösung im Feedback): Anlegen,
     * Verschieben, Verbinden, Trennen, Umhängen, Negieren, Löschen, Eigenschaften, Laden, Rückgängig und Wiederholen
     * tun dann nichts und melden „keine Änderung“. Lesen, Zeichnen und Simulieren gehen weiter.
     */
    sperre() { this.nurLesen = true; }

    /**
     * Die Angaben der Aufgabe je Nummer (Name, Beschreibung, Schaltverhalten). Der Erstellmodus (ErstellModell)
     * überschreibt das: Dort legt die Lehrkraft sie fest.
     */
    _initNamen() {
      const aufgabe = this.aufgabe;
      this.daten = new Map((aufgabe.eingaenge || []).concat(aufgabe.ausgaenge || []).map((d) => [d.id, d]));
    }

    /** Alle Nummern, die der Editor anbietet (auch die, die die Aufgabe nicht kennt). */
    get eingangIds() { return EINGANG_NUMMERN; }
    get ausgangIds() { return AUSGANG_NUMMERN; }

    // ---------------- Verlauf (Rückgängig / Wiederholen) ----------------
    // Eine Momentaufnahme ist der JSON-Text des ganzen Zustands. Für Aktionen mit
    // vielen Zwischenschritten (Verschieben) merkt sich die Oberfläche am Anfang
    // `merke()` und ruft am Ende `verbuche(vorher)`.
    momentaufnahme() {
      return JSON.stringify({ b: this.bloecke, s: this.einstellungen, z: this.zaehler, e: this.zaehlerE });
    }
    stelleWieder(text) {
      const d = JSON.parse(text);
      this.bloecke = d.b; this.einstellungen = d.s; this.zaehler = d.z; this.zaehlerE = d.e;
    }
    merke() { return this.momentaufnahme(); }
    /** Trägt `vorher` als Rückgängig-Schritt ein, falls sich etwas geändert hat. */
    verbuche(vorher) {
      if (vorher === this.momentaufnahme()) return false;
      this.vergangenheit.push(vorher);
      if (this.vergangenheit.length > MAX_VERLAUF) this.vergangenheit.shift();
      this.zukunft = [];
      return true;
    }
    buche(aenderung) {
      const vorher = this.merke();
      const ergebnis = aenderung();
      this.verbuche(vorher);
      return ergebnis;
    }
    /** Vergisst den Verlauf (nach dem Start mit der Ausgangsstellung). */
    vergissVerlauf() { this.vergangenheit = []; this.zukunft = []; }
    kannRueckgaengig() { return this.vergangenheit.length > 0; }
    kannWiederholen() { return this.zukunft.length > 0; }
    rueckgaengig() {
      if (this.nurLesen || !this.vergangenheit.length) return false;
      this.zukunft.push(this.momentaufnahme());
      this.stelleWieder(this.vergangenheit.pop());
      return true;
    }
    wiederholen() {
      if (this.nurLesen || !this.zukunft.length) return false;
      this.vergangenheit.push(this.momentaufnahme());
      this.stelleWieder(this.zukunft.pop());
      return true;
    }

    // ---------------- Bearbeiten ----------------
    /** Nächste freie Id: B001, B002 … für Bausteine, E1, E2 … für Eingangsbausteine. */
    neueId(praefix) {
      for (;;) {
        const id = praefix === 'E' ? 'E' + (++this.zaehlerE) : 'B' + String(++this.zaehler).padStart(3, '0');
        if (!this.knoten(id) && !this.daten.has(id)) return id;
      }
    }

    /** Nummern der Eingänge, die auf der Fläche liegen. */
    _belegteEingaenge() {
      return new Set(this.bloecke.filter((b) => b.typ === 'I').map((b) => b.eingang));
    }

    /** Die kleinste Eingangsnummer (I1–I8), die noch nicht auf der Fläche liegt; null, wenn alle liegen. */
    freierEingang() {
      const belegt = this._belegteEingaenge();
      return this.eingangIds.find((id) => !belegt.has(id)) || null;
    }

    /** Die kleinste Ausgangsnummer (Q1–Q4), die noch nicht auf der Fläche liegt; null, wenn alle liegen. */
    freierAusgang() {
      return this.ausgangIds.find((id) => !this.knoten(id)) || null;
    }

    /**
     * Die Nummern, die ein Ein- oder Ausgang `id` annehmen kann: seine eigene und die, die noch nicht auf der Fläche
     * liegen, in der Reihenfolge der Nummern.
     */
    freieNummern(id) {
      const b = this.knoten(id);
      if (!b || (b.typ !== 'I' && b.typ !== 'Q')) return [];
      if (b.typ === 'Q') return this.ausgangIds.filter((n) => n === id || !this.knoten(n));
      const belegt = this._belegteEingaenge();
      return this.eingangIds.filter((n) => n === b.eingang || !belegt.has(n));
    }

    /**
     * Legt einen Baustein, einen Eingang ('I') oder einen Ausgang ('Q') an. Ein Eingang oder Ausgang bekommt die
     * kleinste Nummer, die noch nicht auf der Fläche liegt (wie in LOGO!Soft Comfort), auch eine, die die Aufgabe nicht
     * kennt. Gibt die Id zurück, oder null (unbekannter Typ, alle Nummern dieser Art liegen schon).
     */
    legeAn(typ, x, y) {
      if (this.nurLesen) return null;
      const pos = { x: begrenze(x), y: begrenze(y) };
      if (typ === 'I') {
        const nr = this.freierEingang();
        if (!nr) return null;
        return this.buche(() => {
          const id = this.neueId('E');
          this.bloecke.push({ id, typ: 'I', eingang: nr, ein: [], ...pos });
          return id;
        });
      }
      if (typ === 'Q') {
        const nr = this.freierAusgang();
        if (!nr) return null;
        return this.buche(() => { this.bloecke.push({ id: nr, typ: 'Q', ein: [null], ...pos }); return nr; });
      }
      const form = FORMEN[typ];
      if (!form) return null;
      return this.buche(() => {
        const id = this.neueId('B');
        this.bloecke.push({ id, typ, ein: form.ein.map(() => null), negEin: form.ein.map(() => 0), negAus: false, ...pos });
        return id;
      });
    }

    /** Setzt die Position (Raster, ohne Verlaufseintrag). Gibt zurück, ob sie sich geändert hat. */
    verschiebe(id, x, y) {
      if (this.nurLesen) return false;
      const o = this.positionsObjekt(id);
      if (!o) return false;
      const nx = begrenze(x), ny = begrenze(y);
      if (o.x === nx && o.y === ny) return false;
      o.x = nx; o.y = ny;
      return true;
    }

    /**
     * Verschiebt mehrere Knoten gemeinsam um (dx, dy) gegenüber ihrer Ausgangslage
     * `ursprung` ({id: {x, y}}), im Raster und ohne dass einer über den Rand rutscht
     * (ohne Verlaufseintrag). Gibt zurück, ob sich etwas geändert hat.
     */
    verschiebeGruppe(ursprung, dx, dy) {
      if (this.nurLesen) return false;
      const ids = Object.keys(ursprung);
      if (!ids.length) return false;
      const minX = Math.min(...ids.map((id) => ursprung[id].x));
      const minY = Math.min(...ids.map((id) => ursprung[id].y));
      const sx = Math.max(raster(dx), RAND - minX), sy = Math.max(raster(dy), RAND - minY);
      let geaendert = false;
      for (const id of ids) {
        const o = this.positionsObjekt(id);
        if (!o) continue;
        const nx = ursprung[id].x + sx, ny = ursprung[id].y + sy;
        if (o.x !== nx || o.y !== ny) { o.x = nx; o.y = ny; geaendert = true; }
      }
      return geaendert;
    }

    /** Verbindet Ausgang `quelle` mit Eingangspin `pin` von `ziel`; ersetzt eine vorhandene Quelle. */
    verbinde(quelle, ziel, pin) {
      if (this.nurLesen) return false;
      const g = this.geometrie(quelle);
      const z = this.zielObjekt(ziel);
      if (!g || !g.aus || !z || !Number.isInteger(pin) || pin < 0 || pin >= z.ein.length) return false;
      if (z.ein[pin] === quelle) return false;
      return this.buche(() => { z.ein[pin] = quelle; return true; });
    }

    trenne(ziel, pin) {
      if (this.nurLesen) return false;
      const z = this.zielObjekt(ziel);
      if (!z || z.ein[pin] === undefined || z.ein[pin] === null) return false;
      return this.buche(() => { z.ein[pin] = null; return true; });
    }

    /**
     * Hängt das Leitungsende am Eingangspin `von` ({ziel, pin}) an den Eingangspin `nach` um:
     * Die Quelle wandert, `von` wird frei, eine vorhandene Quelle an `nach` wird ersetzt.
     * Ein Rückgängig-Schritt.
     */
    haengeUm(von, nach) {
      if (this.nurLesen) return false;
      const zv = this.zielObjekt(von.ziel), zn = this.zielObjekt(nach.ziel);
      if (!zv || !zn || !Number.isInteger(nach.pin) || nach.pin < 0 || nach.pin >= zn.ein.length) return false;
      const quelle = zv.ein[von.pin];
      if (!quelle || (von.ziel === nach.ziel && von.pin === nach.pin)) return false;
      return this.buche(() => { zv.ein[von.pin] = null; zn.ein[nach.pin] = quelle; return true; });
    }

    /**
     * Schaltet die Negation eines Pins eines Bausteins um: art 'ein' (pin = Nummer ab 0) oder 'aus'.
     * An Eingängen und Ausgängen der Aufgabe (I, Q) gibt es keine Negation. Rückgängig-fähig.
     */
    negiere(id, art, pin) {
      if (this.nurLesen) return false;
      const b = this.bloecke.find((o) => o.id === id);
      if (!b || !FORMEN[b.typ]) return false;
      if (art === 'aus') return this.buche(() => { b.negAus = !b.negAus; return true; });
      if (art !== 'ein' || !Number.isInteger(pin) || pin < 0 || pin >= b.ein.length) return false;
      return this.buche(() => { b.negEin[pin] = b.negEin[pin] ? 0 : 1; return true; });
    }

    /** Löscht einen Knoten samt seiner Leitungen. */
    loesche(id) {
      return this.loescheMehrere([id]) > 0;
    }

    /** Löscht mehrere Knoten in einem Rückgängig-Schritt. Gibt die Anzahl zurück. */
    loescheMehrere(ids) {
      if (this.nurLesen) return 0;
      const weg = new Set(ids.filter((id) => this.bloecke.some((b) => b.id === id)));
      if (!weg.size) return 0;
      this.buche(() => {
        this.bloecke = this.bloecke.filter((b) => !weg.has(b.id));
        for (const o of this.bloecke) o.ein = o.ein.map((q) => (weg.has(q) ? null : q));
      });
      return weg.size;
    }

    // ---------------- Nummer, Name, Schaltverhalten ----------------
    /** Nummer eines Eingangs- oder Ausgangsknotens (I3, Q1). */
    nummerVon(id) {
      const b = this.knoten(id);
      return !b ? null : b.typ === 'I' ? b.eingang : b.typ === 'Q' ? b.id : null;
    }

    /** Vorgabe der Aufgabe für den Namen: `name`, sonst `text`. */
    vorgabeName(nummer) {
      const d = this.daten.get(nummer);
      return d ? d.name || d.text || '' : '';
    }

    /** Beschreibung (`text`) einer Nummer laut Aufgabe; leer bei einer Nummer, die die Aufgabe nicht hat. */
    vorgabeText(nummer) {
      const d = this.daten.get(nummer);
      return (d && d.text) || '';
    }

    /**
     * Wirksame Einstellungen einer Nummer: {name, text, art} (art nur bei Eingängen): was die Lernenden eingestellt
     * haben, sonst die Angaben der Aufgabe, bei einer Nummer ohne Angaben leer und Taster (Schließer). null, wenn
     * es die Nummer im Editor nicht gibt.
     */
    einstellung(nummer) {
      const eingang = this.eingangIds.includes(nummer);
      if (!eingang && !this.ausgangIds.includes(nummer)) return null;
      const o = this.einstellungen[nummer] || {};
      const d = this.daten.get(nummer);
      const e = { name: 'name' in o ? o.name : this.vorgabeName(nummer), text: 'text' in o ? o.text : this.vorgabeText(nummer) };
      if (eingang) e.art = o.art || (d ? d.art : ART_VORGABE);
      return e;
    }

    /** Bedeutung (`text`) einer Nummer aus der Aufgabe, z. B. „Mühle Ein“; leer, wenn es keine gibt. */
    bedeutung(nummer) {
      const e = this.einstellung(nummer);
      return (e && e.text) || '';
    }

    /**
     * Voller Text der Kopfzeile eines Ein- oder Ausgangs: Name und Bedeutung („S1 Mühle Ein“). Die Nummer steht im
     * Kästchen und kommt hier nicht noch einmal vor; ohne beides bleibt die Kopfzeile leer.
     */
    beschriftungVoll(id) {
      const nr = this.nummerVon(id);
      const e = nr && this.einstellung(nr);
      if (!e) return '';
      const name = (e.name || '').trim(), text = this.bedeutung(nr).trim();
      return (text === name ? name : [name, text].filter(Boolean).join(' '));
    }

    /** Kopfzeile über dem Knoten: `beschriftungVoll`, bei mehr als KOPF_MAX Zeichen mit „…“ gekürzt. */
    beschriftung(id) {
      const voll = this.beschriftungVoll(id);
      return voll.length > KOPF_MAX ? voll.slice(0, KOPF_MAX - 1).trimEnd() + '…' : voll;
    }

    /**
     * Die Aufgabe für die Simulation im Editor, mit dem eingestellten Schaltverhalten der Eingänge (so wie LOGO!Soft
     * simuliert, was man einstellt). Zu den Eingängen der Aufgabe kommen die fremden Eingänge auf der Fläche, in der
     * Reihenfolge der Nummern. Bewertet wird immer mit der Aufgabe selbst, in der die fremden Eingänge nie betätigt
     * werden.
     */
    aufgabeFuerSimulation() {
      const eingaenge = (this.aufgabe.eingaenge || []).map((e) => ({ ...e, art: this.einstellung(e.id).art }));
      const belegt = this._belegteEingaenge();
      for (const nr of this.eingangIds) if (belegt.has(nr) && !this.daten.has(nr)) eingaenge.push({ id: nr, art: this.einstellung(nr).art });
      return { ...this.aufgabe, eingaenge };
    }

    /** Ändert Name, Beschreibung und/oder Schaltverhalten einer Nummer (ohne Verlaufseintrag); speichert nur Abweichungen. */
    _einstellung(nummer, felder) {
      const eingang = this.eingangIds.includes(nummer);
      if (!eingang && !this.ausgangIds.includes(nummer)) return false;
      const d = this.daten.get(nummer);
      const vorher = JSON.stringify(this.einstellungen);
      const o = { ...(this.einstellungen[nummer] || {}) };
      if (felder.name !== undefined) {
        const name = String(felder.name);
        if (name === this.vorgabeName(nummer)) delete o.name; else o.name = name;
      }
      if (felder.text !== undefined) {
        const text = String(felder.text);
        if (text === this.vorgabeText(nummer)) delete o.text; else o.text = text;
      }
      if (felder.art !== undefined && eingang && felder.art in LogoSim.ARTEN) {
        if (felder.art === (d ? d.art : ART_VORGABE)) delete o.art; else o.art = felder.art;
      }
      if (Object.keys(o).length) this.einstellungen[nummer] = o; else delete this.einstellungen[nummer];
      return vorher !== JSON.stringify(this.einstellungen);
    }

    /** Ändert Name, Beschreibung und/oder Schaltverhalten einer Nummer; gilt für alle Knoten dieser Nummer. Rückgängig-fähig. */
    setzeEinstellung(nummer, felder) {
      if (this.nurLesen) return false;
      return this.buche(() => this._einstellung(nummer, felder));
    }

    /**
     * Wie in LOGO!Soft Comfort behält ein Teil bei einer neuen Nummer seine Einstellungen: Sie wandern von der alten
     * Nummer zur neuen, und die alte fällt auf die Angaben der Aufgabe zurück (ein neues Teil mit dieser Nummer zeigt
     * sie wieder). Der Erstellmodus überschreibt das: Dort gehören die Angaben zur Nummer.
     */
    _uebertrageEinstellung(von, nach) {
      const e = this.einstellung(von);
      this._einstellung(von, { name: this.vorgabeName(von), text: this.vorgabeText(von), art: (this.daten.get(von) || {}).art || ART_VORGABE });
      this._einstellung(nach, e);
    }

    /**
     * Gibt einem Eingangs- oder Ausgangsknoten eine andere Nummer (ohne Verlaufseintrag), und zwar nur eine, die noch
     * nicht auf der Fläche liegt. Beim Ausgang ändert sich die Id; Leitungen, die vom Ausgang ausgehen, folgen. Gibt die
     * (neue) Id zurück, sonst null.
     */
    _nummer(id, nummer) {
      const b = this.knoten(id);
      if (!b || !this.freieNummern(id).includes(nummer)) return null;
      if (nummer === this.nummerVon(id)) return id;
      this._uebertrageEinstellung(this.nummerVon(id), nummer);
      if (b.typ === 'I') {
        b.eingang = nummer;
        return id;
      }
      for (const o of this.bloecke) o.ein = o.ein.map((q) => (q === id ? nummer : q));
      b.id = nummer;
      return nummer;
    }

    /**
     * Ändert die Eigenschaften eines Eingangs oder Ausgangs in einem Rückgängig-Schritt:
     * felder = {nummer?, name?, text?, art?}; Name, Beschreibung und Schaltverhalten gelten dann für die (neue) Nummer.
     * Gibt die (neue) Id des Knotens zurück, bei ungültigen Angaben null (nichts geändert).
     */
    aendereEigenschaften(id, felder) {
      if (this.nurLesen) return null;
      const b = this.knoten(id);
      if (!b || (b.typ !== 'I' && b.typ !== 'Q')) return null;
      const vorher = this.merke();
      let neu = id;
      if (felder.nummer !== undefined) {
        neu = this._nummer(id, felder.nummer);
        if (neu === null) return null;
      }
      if (felder.name !== undefined || felder.art !== undefined || felder.text !== undefined) this._einstellung(this.nummerVon(neu), felder);
      this.verbuche(vorher);
      return neu;
    }

    // ---------------- Abfragen ----------------
    /** Knoten (Baustein, Eingang, Ausgang) zu einer Id, sonst null. */
    knoten(id) {
      return this.bloecke.find((b) => b.id === id) || null;
    }
    positionsObjekt(id) {
      return this.knoten(id);
    }
    /** Objekte mit Eingangspins (Bausteine und Ausgänge). */
    zielObjekt(id) {
      const b = this.knoten(id);
      return b && b.ein.length ? b : null;
    }
    quelleVon(ziel, pin) {
      const z = this.zielObjekt(ziel);
      return z && z.ein[pin] !== undefined ? z.ein[pin] : null;
    }

    /**
     * Ids der Eingänge und Ausgänge auf der Fläche, die in einem Ausdruck vorkommen: alle Eingangsbausteine
     * der genannten Eingänge (auch Kopien) und die genannten Ausgänge, soweit sie liegen.
     */
    beteiligte(ausdruck) {
      const g = ausdruckGroessen(this.aufgabe, ausdruck);
      return this.bloecke
        .filter((b) => (b.typ === 'I' && g.eingaenge.includes(b.eingang)) || (b.typ === 'Q' && g.ausgaenge.includes(b.id)))
        .map((b) => b.id);
    }

    /**
     * Geometrie eines Knotens: {art: 'I'|'B'|'Q', id, typ, x, y, w, h, ein: [{x, y}], aus: {x, y}|null, unten, sperr}.
     * `unten` ist der tiefste Punkt samt Beschriftung (für den einfachen Weg unterhalb). `sperr` sind die
     * Rechtecke {x0, y0, x1, y1} (Rand eingeschlossen), durch die keine Leitung laufen soll: Kasten und Beschriftung.
     * Hat ein Baustein mit eingebautem Ausgangskreis zusätzlich einen negierten Ausgang, ist seine
     * Ausgangslinie um einen Rasterschritt länger (zweiter Kreis weiter außen).
     */
    geometrie(id) {
      const b = this.knoten(id);
      if (!b) return null;
      if (b.typ === 'I') {
        return {
          art: 'I', id, typ: 'I', x: b.x, y: b.y, w: EINGANG.w, h: EINGANG.h, ein: [],
          aus: { x: b.x + EINGANG.w + PIN, y: b.y + EINGANG.aus },
          unten: b.y + EINGANG.h,
          sperr: [
            { x0: b.x, y0: b.y, x1: b.x + EINGANG.w, y1: b.y + EINGANG.h },
            { x0: b.x, y0: b.y - 18, x1: b.x + textBreite(this.beschriftung(id), 11, true), y1: b.y - 3 },
          ],
        };
      }
      if (b.typ === 'Q') {
        return {
          art: 'Q', id, typ: 'Q', x: b.x, y: b.y, w: AUSGANG.w, h: AUSGANG.h,
          ein: [{ x: b.x - PIN, y: b.y + AUSGANG.ein }],
          aus: { x: b.x + AUSGANG.w + PIN, y: b.y + AUSGANG.aus },   // Q darf als Quelle dienen (Rückführung)
          unten: b.y + AUSGANG.h,
          sperr: [
            { x0: b.x, y0: b.y, x1: b.x + AUSGANG.w, y1: b.y + AUSGANG.h },
            { x0: b.x, y0: b.y - 18, x1: b.x + textBreite(this.beschriftung(id), 11, true), y1: b.y - 3 },
          ],
        };
      }
      const f = FORMEN[b.typ];
      const doppelt = f.negiert && b.negAus;
      const mitte = b.x + f.w / 2;
      const sperr = [
        { x0: b.x, y0: b.y, x1: b.x + f.w, y1: b.y + f.h },
        { x0: mitte - 14, y0: b.y - 16, x1: mitte + 14, y1: b.y - 3 },           // Nummer über dem Baustein
      ];
      if (doppelt) sperr.push({ x0: b.x + f.w, y0: b.y + f.aus, x1: b.x + f.w + PIN, y1: b.y + f.aus });
      return {
        art: 'B', id, typ: b.typ, x: b.x, y: b.y, w: f.w, h: f.h,
        ein: f.ein.map((dy) => ({ x: b.x - PIN, y: b.y + dy })),
        aus: { x: b.x + f.w + PIN + (doppelt ? PIN : 0), y: b.y + f.aus },
        unten: b.y + f.h, sperr,
      };
    }

    geometrien() {
      return this.bloecke.map((o) => this.geometrie(o.id));
    }

    /**
     * Alle Leitungen: [{quelle, ziel, pin, von, nach, weg}] (je Eingangspin höchstens eine).
     * `weg` ist die Punktliste der Eckpunkte. Die vollständige Wegfindung wird gemerkt, solange
     * sich weder Lage noch Verbindungen ändern (die Simulation zeichnet oft, ohne dass sich etwas
     * ändert). Mit `schnell` (beim Verschieben) werden nur Leitungen neu geführt, deren Endpunkte
     * sich bewegt haben, und zwar einfach; alle anderen behalten ihren letzten Weg.
     */
    leitungen(schnell) {
      const geoms = this.geometrien();
      const nachId = new Map(geoms.map((g) => [g.id, g]));
      const liste = [];
      for (const z of this.bloecke) {
        z.ein.forEach((quelle, pin) => {
          if (!quelle) return;
          const gq = nachId.get(quelle), gz = nachId.get(z.id);
          if (!gq || !gq.aus) return;
          liste.push({ quelle, ziel: z.id, pin, von: gq.aus, nach: gz.ein[pin], gq, gz });
        });
      }
      const name = (l) => `${l.quelle}>${l.ziel}.${l.pin}`;
      const lage = (l) => `${l.von.x},${l.von.y}>${l.nach.x},${l.nach.y}`;
      // Die Sperrflächen gehören dazu: Eine längere Beschriftung (Name) ändert den Weg.
      const schluessel = geoms.map((g) => `${g.id}:${g.x},${g.y},${g.aus ? g.aus.x : 0},${g.sperr.map((r) => r.x1).join('/')}`).join(';') + '|' + liste.map(name).join(',');
      let wege;
      if (this._wege && this._wege.schluessel === schluessel) {
        wege = this._wege.wege;
      } else if (schnell) {
        wege = liste.map((l) => {
          const m = this._merker.get(name(l));
          return m && m.lage === lage(l) ? m.weg : wegBerechnen(l.von, l.nach, l.gq.unten, l.gz.unten);
        });
      } else {
        const t0 = Date.now();
        wege = routeLeitungen(geoms, liste);
        liste.forEach((l, i) => { if (!wege[i]) wege[i] = wegBerechnen(l.von, l.nach, l.gq.unten, l.gz.unten); });
        this.routenMs = Date.now() - t0;
        this._wege = { schluessel, wege };
        this._merker = new Map(liste.map((l, i) => [name(l), { lage: lage(l), weg: wege[i] }]));
      }
      return liste.map((l, i) => ({ quelle: l.quelle, ziel: l.ziel, pin: l.pin, von: l.von, nach: l.nach, weg: wege[i] }));
    }

    /**
     * Nächster Pin im Umkreis `radius` um (x, y); `art` 'aus' oder 'ein' beschränkt die Suche.
     * Gemessen wird der Abstand zur Pin-Linie (vom Rand des Kastens bis zum Pin-Punkt). Bei
     * Überlappung mehrerer Pins gewinnt der nächstgelegene. Ergebnis: {art, id, pin, punkt}.
     */
    pinBei(x, y, radius, art) {
      let beste = null, bestD = Infinity, bestP = Infinity;
      for (const g of this.geometrien()) {
        const kandidaten = [];
        if (art !== 'ein' && g.aus) kandidaten.push({ art: 'aus', id: g.id, punkt: g.aus, innen: g.x + g.w });
        if (art !== 'aus') g.ein.forEach((p, k) => kandidaten.push({ art: 'ein', id: g.id, pin: k, punkt: p, innen: g.x }));
        for (const k of kandidaten) {
          const lo = Math.min(k.punkt.x, k.innen), hi = Math.max(k.punkt.x, k.innen);
          const dx = x < lo ? lo - x : x > hi ? x - hi : 0;
          const d = Math.hypot(dx, y - k.punkt.y);
          if (d > radius) continue;
          const dp = Math.hypot(x - k.punkt.x, y - k.punkt.y);
          if (d < bestD || (d === bestD && dp < bestP)) { bestD = d; bestP = dp; beste = k; }
        }
      }
      return beste && { art: beste.art, id: beste.id, pin: beste.pin, punkt: beste.punkt };
    }

    /** Id des obersten Knotens, dessen Kasten (x, y) enthält, sonst null. */
    knotenBei(x, y) {
      const gs = this.geometrien();
      for (let i = gs.length - 1; i >= 0; i--) {
        const g = gs[i];
        if (x >= g.x && x <= g.x + g.w && y >= g.y && y <= g.y + g.h) return g.id;
      }
      return null;
    }

    /** Ids aller Knoten, deren Kasten das Rechteck berührt (Ecken beliebig). */
    knotenImRahmen(xa, ya, xb, yb) {
      const x0 = Math.min(xa, xb), x1 = Math.max(xa, xb), y0 = Math.min(ya, yb), y1 = Math.max(ya, yb);
      return this.geometrien()
        .filter((g) => g.x <= x1 && g.x + g.w >= x0 && g.y <= y1 && g.y + g.h >= y0)
        .map((g) => g.id);
    }

    /** Kleinste Fläche (ohne Rand), die alle Knoten samt Beschriftung und alle Leitungen enthält. */
    inhalt(leitungen) {
      let x = 0, y = 0;
      for (const g of this.geometrien()) {
        for (const r of g.sperr) { x = Math.max(x, r.x1); y = Math.max(y, r.y1); }
        if (g.aus) { x = Math.max(x, g.aus.x); y = Math.max(y, g.unten); }
      }
      for (const l of leitungen || this.leitungen()) for (const p of l.weg) { x = Math.max(x, p.x); y = Math.max(y, p.y); }
      return { x, y };
    }

    /** Größe, die die Fläche mindestens braucht (Inhalt plus Rand). */
    ausdehnung(leitungen) {
      const i = this.inhalt(leitungen);
      return { x: i.x + RAND, y: i.y + RAND };
    }

    // ---------------- Schaltungsformat und Antwort ----------------
    /**
     * Schaltungsformat (skills/logikaufgabe/references/format.md) mit Positionen. Alle Knoten stehen in Anlegereihenfolge in
     * `bloecke`; `einstellungen` {I3: {name, text, art}, Q1: {name, text}} nur, wenn es Abweichungen gibt.
     */
    schaltung() {
      const bloecke = this.bloecke.map((b) => {
        if (b.typ === 'I') return { id: b.id, typ: 'I', eingang: b.eingang, x: b.x, y: b.y };
        if (b.typ === 'Q') return { id: b.id, typ: 'Q', ein: b.ein.slice(), x: b.x, y: b.y };
        const o = { id: b.id, typ: b.typ, ein: b.ein.slice() };
        const neg = [];
        b.negEin.forEach((n, k) => { if (n) neg.push(k + 1); });
        if (neg.length) o.neg_ein = neg;
        if (b.negAus) o.neg_aus = true;
        o.x = b.x; o.y = b.y;
        return o;
      });
      const s = { bloecke };
      const einst = {};
      for (const nr of this.eingangIds.concat(this.ausgangIds)) {
        const e = this.einstellungen[nr];
        if (!e) continue;
        einst[nr] = {};
        for (const feld of ['name', 'text', 'art']) if (feld in e) einst[nr][feld] = e[feld];
      }
      if (Object.keys(einst).length) s.einstellungen = einst;
      return s;
    }

    /**
     * Zahlenliste für den Maxima-Prüfkern als Text, z. B. "[[[6,-3,0],[8,1,0]],[2]]": LogoSim.antwortListe
     * der Aufgabe (unverändert, nicht mit den fremden Eingängen der Simulation) und der Schaltung, in der fremde Ein-
     * und Ausgänge erlaubt sind. Wirft bei ungültiger Schaltung.
     */
    antwort() {
      return JSON.stringify(LogoSim.antwortListe(this.aufgabe, this.schaltung(), true));
    }

    /** Schlüssel für „hat sich die Schaltung für die Prüfung geändert?“: die Antwort, sonst die Fehlermeldung. Positionen zählen nicht. */
    pruefSchluessel() {
      try { return this.antwort(); } catch (fehler) { return 'ungültig: ' + fehler.message; }
    }

    /** Aufbau ohne Positionen und Zähler (für „Musterlösung verändert?“): Knoten, Verbindungen, Negationen, Einstellungen. */
    strukturSchluessel() {
      return JSON.stringify({ b: this.bloecke.map(({ x, y, ...rest }) => rest), s: this.einstellungen });
    }

    /**
     * Stellt eine Schaltung wieder her (Schaltungsformat samt `einstellungen`; Dateien ohne `text` darin sind gültig). Unbekannte Bausteine
     * und Quellen werden ausgelassen, die Reihenfolge bleibt; bekannt sind die Nummern I1–I8 und Q1–Q4, auch wenn
     * die Aufgabe sie nicht hat. Nennt eine Quelle direkt einen Eingang (ohne Eingangsbaustein), entsteht ein
     * Eingangsbaustein; nennt sie einen nicht gelegten Ausgang, entsteht ein unbeschalteter Ausgang. Fehlende Positionen werden automatisch
     * angeordnet. Rückgängig-fähig.
     */
    lade(s) {
      if (this.nurLesen) return false;
      const vorher = this.merke();
      const eing = new Set(this.eingangIds);
      const ausg = new Set(this.ausgangIds);
      const pos = {};
      const merkePos = (id, o) => {
        if (o && Number.isFinite(o.x) && Number.isFinite(o.y)) pos[id] = { x: begrenze(o.x), y: begrenze(o.y) };
      };
      const geladen = [];
      const roh = new Map();
      const ids = new Set();
      for (const b of (s && s.bloecke) || []) {
        if (!b || typeof b.id !== 'string' || ids.has(b.id) || eing.has(b.id)) continue;
        let k;
        if (b.typ === 'I') {
          if (!eing.has(b.eingang)) continue;
          k = { id: b.id, typ: 'I', eingang: b.eingang, ein: [], x: 0, y: 0 };
        } else if (b.typ === 'Q') {
          if (!ausg.has(b.id)) continue;
          k = { id: b.id, typ: 'Q', ein: [null], x: 0, y: 0 };
        } else if (FORMEN[b.typ] && !ausg.has(b.id)) {
          const negIn = Array.isArray(b.neg_ein) ? b.neg_ein : [];
          k = {
            id: b.id, typ: b.typ, ein: FORMEN[b.typ].ein.map(() => null),
            negEin: FORMEN[b.typ].ein.map((_, i) => (negIn.includes(i + 1) ? 1 : 0)), negAus: !!b.neg_aus, x: 0, y: 0,
          };
        } else continue;
        ids.add(b.id);
        geladen.push(k);
        roh.set(k, Array.isArray(b.ein) ? b.ein : []);
        merkePos(b.id, b);
      }
      const zahl = (re) => [...ids].reduce((m, id) => { const r = re.exec(id); return r ? Math.max(m, Number(r[1])) : m; }, 0);
      this.zaehler = zahl(/^B(\d+)$/);
      this.zaehlerE = zahl(/^E(\d+)$/);

      // Quellen auflösen; fehlende Eingangs- und Ausgangsknoten ergänzen
      const neuI = new Map();     // Eingang → ergänzter Eingangsbaustein
      const neuQ = [];            // ergänzte, unbeschaltete Ausgänge
      const loese = (q) => {
        if (typeof q !== 'string') return null;
        if (ids.has(q)) return q;
        if (eing.has(q)) {
          const da = geladen.find((k) => k.typ === 'I' && k.eingang === q) || neuI.get(q);
          if (da) return da.id;
          let id;
          do { id = 'E' + (++this.zaehlerE); } while (ids.has(id) || eing.has(id) || ausg.has(id));
          ids.add(id);
          neuI.set(q, { id, typ: 'I', eingang: q, ein: [], x: 0, y: 0 });
          return id;
        }
        if (ausg.has(q)) {
          ids.add(q);
          neuQ.push({ id: q, typ: 'Q', ein: [null], x: 0, y: 0 });
          return q;
        }
        return null;
      };
      for (const k of geladen) {
        const r = roh.get(k);
        k.ein = k.ein.map((_, i) => loese(r[i]));
      }
      const vorn = [...neuI.values()].sort((a, c) => this.eingangIds.indexOf(a.eingang) - this.eingangIds.indexOf(c.eingang));
      this.bloecke = vorn.concat(geladen, neuQ.sort((a, c) => this.ausgangIds.indexOf(a.id) - this.ausgangIds.indexOf(c.id)));

      this.einstellungen = this._ladeEinstellungen(s);

      const auto = this.berechneAnordnung();
      // Nennt die Schaltung nur für einen Teil der Knoten eine Position (Änderung der KI am offenen Editor), dürfen die
      // übrigen nicht auf Bestehendem landen: Sie rücken von ihrem Platz der Anordnung nach unten, bis er frei ist.
      const besetzt = this.bloecke.some((o) => pos[o.id]) ? this.bloecke.filter((o) => pos[o.id]).map((o) => this._kasten(o, pos[o.id])) : null;
      for (const o of this.bloecke) {
        let p = pos[o.id];
        if (!p) {
          p = auto[o.id];
          if (besetzt) {
            for (let n = 0; n < 500 && besetzt.some((k) => this._kasten(o, p).ueberlappt(k)); n++) p = { x: p.x, y: p.y + 2 * RASTER };
            besetzt.push(this._kasten(o, p));
          }
        }
        o.x = p.x; o.y = p.y;
      }
      this.verbuche(vorher);
      return true;
    }

    /** Fläche eines Knotens an Position `p` samt Rand für Pins, Beschriftung und eine Handbreit Luft (für freie Plätze). */
    _kasten(o, p) {
      const f = o.typ === 'I' ? EINGANG : o.typ === 'Q' ? AUSGANG : FORMEN[o.typ];
      return {
        x0: p.x - PIN - RASTER, y0: p.y - 2 * RASTER - 4, x1: p.x + f.w + PIN + RASTER, y1: p.y + f.h + RASTER,
        ueberlappt(k) { return this.x0 < k.x1 && k.x0 < this.x1 && this.y0 < k.y1 && k.y0 < this.y1; },
      };
    }

    /** Einstellungen einer geladenen Schaltung: nur bekannte Nummern, nur Abweichungen von der Aufgabe. */
    _ladeEinstellungen(s) {
      const rohE = s && s.einstellungen && typeof s.einstellungen === 'object' ? s.einstellungen : {};
      const einst = {};
      const alt = this.einstellungen;
      this.einstellungen = {};
      for (const nr of this.eingangIds.concat(this.ausgangIds)) {
        const e = rohE[nr];
        if (!e || typeof e !== 'object') continue;
        this._einstellung(nr, {
          name: typeof e.name === 'string' ? e.name : undefined,
          text: typeof e.text === 'string' ? e.text : undefined,
          art: typeof e.art === 'string' ? e.art : undefined,
        });
      }
      Object.assign(einst, this.einstellungen);
      this.einstellungen = alt;
      return einst;
    }

    /**
     * Automatische Anordnung: Eingänge links untereinander (nach Nummer), Bausteine in Spalten nach
     * Abhängigkeitstiefe (Rückkopplungen zählen nicht), in jeder Spalte nach dem
     * Mittelwert der Quellhöhen sortiert, Ausgänge in einer Spalte rechts daneben.
     */
    berechneAnordnung() {
      const L = LAYOUT, pos = {};
      const nachNummer = (nummern, nummerVon) => (a, c) => nummern.indexOf(nummerVon(a.b)) - nummern.indexOf(nummerVon(c.b)) || a.k - c.k;
      const eingaenge = this.bloecke.filter((b) => b.typ === 'I').map((b, k) => ({ b, k }))
        .sort(nachNummer(this.eingangIds, (b) => b.eingang)).map((o) => o.b);
      eingaenge.forEach((b, i) => { pos[b.id] = { x: L.eingangX, y: L.startY + i * L.eingangAbstand }; });

      const gatter = new Map(this.bloecke.filter((b) => FORMEN[b.typ]).map((b) => [b.id, b]));
      // Höhe des Ausgangspins; bei Bausteinen die Mitte, deshalb laufen Leitungen zwischen einzeln stehenden Bausteinen gerade
      const ausHoeheVon = (id) => {
        const b = this.knoten(id);
        return !b ? 0 : b.typ === 'I' ? EINGANG.aus : b.typ === 'Q' ? AUSGANG.aus : FORMEN[b.typ].aus;
      };

      const tiefe = new Map(), imGang = new Set();
      const tiefeVon = (id) => {
        if (tiefe.has(id)) return tiefe.get(id);
        if (imGang.has(id)) return 0;
        imGang.add(id);
        let t = 1;
        for (const q of gatter.get(id).ein) if (q && gatter.has(q)) t = Math.max(t, 1 + tiefeVon(q));
        imGang.delete(id);
        tiefe.set(id, t);
        return t;
      };
      const spalten = [];
      for (const b of gatter.values()) {
        const t = tiefeVon(b.id);
        (spalten[t] = spalten[t] || []).push(b);
      }

      let letzte = 0;
      spalten.forEach((spalte, t) => {
        if (!spalte) return;
        letzte = t;
        const x = L.spalteX + (t - 1) * L.spaltenAbstand;
        const eintraege = spalte.map((b, k) => {
          const ys = b.ein.filter((q) => q && pos[q]).map((q) => pos[q].y + ausHoeheVon(q));
          return { b, k, wunsch: ys.length ? ys.reduce((a, c) => a + c, 0) / ys.length : null };
        });
        eintraege.sort((a, c) => (a.wunsch === null ? Infinity : a.wunsch) - (c.wunsch === null ? Infinity : c.wunsch) || a.k - c.k);
        let cursor = L.startY;
        for (const { b, wunsch } of eintraege) {
          const h = FORMEN[b.typ].h;
          const y = wunsch === null ? cursor : Math.max(cursor, raster(wunsch - h / 2));
          pos[b.id] = { x, y };
          cursor = y + h + L.zeilenLuecke;
        }
      });

      // Mindestens bei ausgangX, damit in einer Ausgangsstellung ohne Bausteine Platz für die Lösung bleibt.
      const qx = Math.max(L.ausgangX, L.spalteX + letzte * L.spaltenAbstand);
      let cursor = L.startY;
      const ausgaenge = this.bloecke.filter((b) => b.typ === 'Q').map((b, k) => ({ b, k }))
        .sort(nachNummer(this.ausgangIds, (b) => b.id)).map((o) => o.b);
      for (const q of ausgaenge) {
        const quelle = q.ein[0];
        const wunsch = quelle && pos[quelle] ? pos[quelle].y + ausHoeheVon(quelle) - AUSGANG.ein : null;
        const y = wunsch === null ? cursor : Math.max(cursor, raster(wunsch));
        pos[q.id] = { x: qx, y };
        cursor = y + L.ausgangAbstand;
      }
      return pos;
    }
  }

  /**
   * Die Seiten des Editors (reine Logik, ohne DOM): die eigene Lösung und, wenn die Aufgabe es erlaubt,
   * die Musterlösung. Jede Seite hat ein eigenes Modell mit eigenem Rückgängig-Verlauf; die eigene
   * Lösung beginnt mit aufgabe.ausgangsstellung. `original` ist der Aufbau, mit dem die Seite begann
   * (ohne Positionen): Daran erkennt `veraendert`, ob jemand die Seite angefasst hat. `zuruecksetzen`
   * stellt diesen Anfang wieder her (rückgängig-fähig). Der Editor hängt jeder Seite weitere Felder an
   * (Zoom, Ausschnitt, Rückmeldung). Der Erstellmodus (Entwurf) benutzt dieselbe Klasse: 'eigen' ist dort
   * die Ausgangsstellung, 'muster' die Musterlösung; über `optionen` gibt er eigene Modelle (neuesModell),
   * Titel und Anfänge (anfaenge: {eigen, muster}) mit.
   */
  class Seiten {
    constructor(aufgabe, mitMuster, optionen) {
      const o = optionen || {};
      const titel = o.titel || {};
      const anfang = o.anfaenge || { eigen: aufgabe.ausgangsstellung, muster: aufgabe.musterloesung };
      this.aufgabe = aufgabe;
      this._neuesModell = o.neuesModell || ((a) => new Modell(a));
      // Der Modus „Bewertung prüfen“ (leer) legt seine Seiten selbst an: die Musterlösung und je eine je Lösung.
      this.liste = o.leer ? [] : [this._neu('eigen', titel.eigen || 'Eigene Lösung', anfang.eigen)];
      if (mitMuster && !o.leer) this.liste.push(this._neu('muster', titel.muster || 'Musterlösung', anfang.muster));
      this.aktuell = this.liste[0] || null;
      if (o.nurLesen) this.sperre();
    }
    /** Sperrt alle Seiten gegen Änderungen (Lesemodus); Simulation und Ansicht bleiben möglich. */
    sperre() { for (const s of this.liste) s.modell.sperre(); }
    _neu(id, titel, anfang) {
      const modell = this._neuesModell(this.aufgabe);
      modell.lade(anfang || { bloecke: [] });
      modell.vergissVerlauf();
      return { id, titel, modell, anfang: anfang || { bloecke: [] }, original: modell.strukturSchluessel(), schalter: [] };
    }
    finde(id) { return this.liste.find((s) => s.id === id) || null; }
    /** Legt eine Seite mit der Schaltung `anfang` an (hinten); `gesperrt` macht sie zur Seite zum Ansehen. */
    fuegeHinzu(id, titel, anfang, gesperrt) {
      const s = this._neu(id, titel, anfang);
      if (gesperrt) s.modell.sperre();
      this.liste.push(s);
      if (!this.aktuell) this.aktuell = s;
      return s;
    }
    /** Entfernt die Seite; war es die aktuelle, gibt es keine mehr (der Aufrufer wechselt vorher). */
    entferne(id) {
      const i = this.liste.findIndex((s) => s.id === id);
      if (i < 0) return false;
      this.liste.splice(i, 1);
      return true;
    }
    wechsle(id) {
      const s = this.finde(id);
      if (!s) return false;
      this.aktuell = s;
      return true;
    }
    veraendert(seite) {
      const s = seite || this.aktuell;
      return s.modell.strukturSchluessel() !== s.original;
    }
    zuruecksetzen(id) {
      const s = this.finde(id);
      if (!s) return false;
      return s.modell.lade(s.anfang);
    }
    /**
     * Schaltergedächtnis je Seite: die Nummern (I1 …) der Schalter, die beim Beenden der Simulation auf Ein standen.
     * Es gilt je Nummer, also für alle Eingangsbausteine mit dieser Nummer. Taster werden nicht gemerkt (sie springen zurück).
     * `netz` = LogoSim.uebersetze, `maske` = Maske der Simulation (Bit i = Eingang i der Aufgabe).
     */
    merkeSchalter(id, netz, maske) {
      const s = this.finde(id);
      if (!s) return false;
      s.schalter = netz.eingaenge.filter((e, i) => e.art === 'schalter' && ((maske >> i) & 1) === 1).map((e) => e.id);
      return true;
    }
    /**
     * Die Eingänge (Nummern ab 1 in netz.eingaenge) für `LogoSim.einschalten(netz, start)`: die gemerkten Schalter, die es
     * noch gibt und die noch Schalter sind. Alles andere fällt aus dem Gedächtnis.
     */
    schalterStart(id, netz) {
      const s = this.finde(id);
      if (!s) return [];
      const start = [];
      netz.eingaenge.forEach((e, i) => { if (e.art === 'schalter' && s.schalter.includes(e.id)) start.push(i + 1); });
      s.schalter = start.map((i) => netz.eingaenge[i - 1].id);
      return start;
    }
    /** Vergisst die gemerkten Schalterstellungen der Seite (alle Schalter aus). */
    vergissSchalter(id) {
      const s = this.finde(id);
      if (!s) return false;
      s.schalter = [];
      return true;
    }
    /** Kopiert die Schaltung der Seite `von` samt Positionen in die Seite `nach` (ein Rückgängig-Schritt auf `nach`). */
    uebernimm(von, nach) {
      const a = this.finde(von), b = this.finde(nach);
      if (!a || !b || a === b) return false;
      b.modell.lade(JSON.parse(JSON.stringify(a.modell.schaltung())));
      return true;
    }
  }

  // ------------------------------------------------------------------
  // Erstellmodus (Modell)
  // ------------------------------------------------------------------
  // Die Lehrkraft baut Ausgangsstellung und Musterlösung selbst und legt dabei die Ein- und Ausgänge der Aufgabe
  // fest. Ein Entwurf hat zwei Seiten (Seiten: 'eigen' = Ausgangsstellung, 'muster' = Musterlösung), die sich eine
  // Tabelle der Definitionen teilen (Nummer → Name, Beschreibung, Schaltverhalten): Dieselbe Nummer auf beiden
  // Seiten hat dieselbe Definition. Die Aufgabe, mit der der Editor intern simuliert und prüft, besteht aus allen
  // Ein- und Ausgängen, die auf mindestens einer Seite liegen.

  /** Angebotene Nummern: höchstens 8 Eingänge (Laufzeit der Prüfung, siehe CLAUDE.md) und 4 Ausgänge. */
  const EINGANG_NUMMERN = Array.from({ length: 8 }, (_, i) => 'I' + (i + 1));
  const AUSGANG_NUMMERN = Array.from({ length: 4 }, (_, i) => 'Q' + (i + 1));
  /** Schaltverhalten eines neuen Eingangs und eines geladenen Eingangs ohne Angabe: Taster Schließer. */
  const ART_VORGABE = 'taster_schliesser';
  /** Felder, die der Erstellmodus selbst bearbeitet; alle anderen Felder einer geladenen Aufgabe gehen unverändert durch. */
  const ENTWURF_FELDER = ['titel', 'aufgabentext', 'eingaenge', 'ausgaenge', 'anzeige', 'ausgangsstellung', 'musterloesung'];
  const klon = (wert) => (wert === undefined ? undefined : JSON.parse(JSON.stringify(wert)));
  const istArt = (art) => typeof art === 'string' && Object.prototype.hasOwnProperty.call(LogoSim.ARTEN, art);
  let nummernDaten = null;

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
    get daten() {
      if (!nummernDaten) nummernDaten = new Map(EINGANG_NUMMERN.concat(AUSGANG_NUMMERN).map((n) => [n, { id: n }]));
      return nummernDaten;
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
      const gueltig = new Set(EINGANG_NUMMERN.concat(AUSGANG_NUMMERN));
      for (const s of [ausgang, muster]) {
        for (const b of s && Array.isArray(s.bloecke) ? s.bloecke : []) {
          if (!b || typeof b !== 'object') continue;
          const nummern = [b.typ === 'I' ? b.eingang : b.typ === 'Q' ? b.id : null].concat(Array.isArray(b.ein) ? b.ein : []);
          for (const n of nummern) if (typeof n === 'string' && /^[IQ]\d+$/.test(n) && !gueltig.has(n)) unbekannt.add(n);
        }
      }
      if (unbekannt.size) this.ladeHinweise.push(`Nicht übernommen: ${[...unbekannt].join(', ')} (es gibt nur I1–I8 und Q1–Q4).`);
      return { ausgang, muster };
    }

    /**
     * Ersetzt den ganzen Stand durch einen vollständigen neuen Entwurf der KI (Aufbau wie die Quelle des Konstruktors),
     * im Fenster des laufenden Editors. Jede Seite bekommt ihre Schaltung als ein Rückgängig-Schritt (`Modell.lade`);
     * Bausteine, die der Entwurf ohne Position nennt, behalten die bisherige oder bekommen eine freie Stelle. Titel,
     * Texte, Schalter und Definitionen von Ein- und Ausgängen gehören wie sonst nicht zum Rückgängig-Verlauf.
     * Gibt zurück {seiten: {eigen|muster: {neu, geaendert, entfernt, ids}}, felder: [Namen], hinweise}: `ids` sind die
     * Knoten, die neu oder verändert sind (auch verschoben); `felder` nennt die geänderten Felder neben den Schaltungen
     * (titel, aufgabentext, schalter, ein- und ausgaenge, rest).
     */
    uebernimm(quelle) {
      const vorher = { titel: this.titel, aufgabentext: this.aufgabentext, schalter: JSON.stringify(this.anzeige),
        ea: JSON.stringify(this.defs) + JSON.stringify(this.beschreibung), rest: JSON.stringify(this.rest) };
      const alteRest = Object.keys(this.rest);
      const { ausgang, muster } = this._liesFelder(quelle);
      for (const k of alteRest) delete this.aufgabe[k];
      Object.assign(this.aufgabe, this.rest);
      const felder = [];
      if (vorher.titel !== this.titel) felder.push('titel');
      if (vorher.aufgabentext !== this.aufgabentext) felder.push('aufgabentext');
      if (vorher.schalter !== JSON.stringify(this.anzeige)) felder.push('schalter');
      if (vorher.ea !== JSON.stringify(this.defs) + JSON.stringify(this.beschreibung)) felder.push('ein- und ausgaenge');
      if (vorher.rest !== JSON.stringify(this.rest)) felder.push('rest');

      const seiten = {};
      for (const s of this.seiten.liste) {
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

    /** Nummern der Eingänge und Ausgänge, die auf mindestens einer Seite liegen, nach Nummer sortiert. */
    verwendet() {
      const e = new Set(), a = new Set();
      for (const s of this.seiten ? this.seiten.liste : []) {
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
     *   (true oder false), ausgangsstellung: {beschreibung?, bloecke}, musterloesung: {…} }.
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
          try { LogoSim.parse(x.ausdruck, namensraum); } catch (fehler) { h.push(`Die Anforderung „${x.id}“ passt nicht zu den Ein- und Ausgängen: ${fehler.message}`); }
        }
      }
      return h;
    }
  }

  /**
   * Dateiname zum Titel: Kleinbuchstaben, Umlaute aufgelöst, sonst Bindestriche („Mühle mit Band“ → muehle-mit-band.entwurf.json).
   * `endung` ersetzt „.entwurf.json“ (z. B. „-loesung.html“).
   */
  function dateiname(titel, endung) {
    const ersatz = { ä: 'ae', ö: 'oe', ü: 'ue', ß: 'ss' };
    const name = String(titel || '').trim().toLowerCase()
      .replace(/[äöüß]/g, (c) => ersatz[c])
      .normalize('NFD').replace(/[̀-ͯ]/g, '')
      .replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '')
      .slice(0, 60).replace(/-+$/, '');
    return (name || 'aufgabe') + (endung || '.entwurf.json');
  }

  /**
   * JSON-Text im Stil der Dateien unter test/logik/beispiele/: Schlüssel je Zeile, aber Bausteine, Eingänge, Anforderungen
   * je Element eine Zeile und kleine Objekte in einer Zeile.
   */
  function einzeilig(v) {
    if (Array.isArray(v)) return v.length ? '[' + v.map(einzeilig).join(', ') + ']' : '[]';
    if (v && typeof v === 'object') {
      const k = Object.keys(v).filter((n) => v[n] !== undefined);
      return k.length ? '{ ' + k.map((n) => JSON.stringify(n) + ': ' + einzeilig(v[n])).join(', ') + ' }' : '{}';
    }
    return JSON.stringify(v);
  }
  const ohneUnterstruktur = (v) => v === null || typeof v !== 'object' || !Object.keys(v).length;
  function formatiereJson(wert, einzug) {
    einzug = einzug || '';
    const innen = einzug + '  ';
    if (Array.isArray(wert)) {
      if (wert.every(ohneUnterstruktur)) return einzeilig(wert);
      return '[\n' + wert.map((x) => innen + einzeilig(x)).join(',\n') + '\n' + einzug + ']';
    }
    if (wert && typeof wert === 'object') {
      const keys = Object.keys(wert).filter((k) => wert[k] !== undefined);
      if (keys.every((k) => ohneUnterstruktur(wert[k]))) return einzeilig(wert);
      return '{\n' + keys.map((k) => innen + JSON.stringify(k) + ': ' + formatiereJson(wert[k], innen)).join(',\n') + '\n' + einzug + '}';
    }
    return JSON.stringify(wert);
  }

  /**
   * Die Zustände eines Gegenbeispiels aus der Bewertung: [Einschalten mit `start` (Eingänge ab 1, Schalter
   * auf Ein), danach je Eintrag von `ablauf` ([Eingang ab 1, neuer Wert]) ein Schritt]. netz = LogoSim.uebersetze.
   */
  function spieleAblauf(netz, start, ablauf) {
    let z = LogoSim.einschalten(netz, start || []);
    const zustaende = [z];
    for (const [i] of ablauf || []) { z = LogoSim.schritt(netz, z, i); zustaende.push(z); }
    return zustaende;
  }

  // ------------------------------------------------------------------
  // Stand einer Lösung zum Speichern und Wiederladen (Datei, Zwischenablage)
  // ------------------------------------------------------------------
  // Der Stand ist ein JSON-Objekt { logo_stand: 1, titel, eingaenge: [Nummern], ausgaenge: [Nummern], schaltung }.
  // In einer heruntergeladenen HTML-Seite steht er zwischen zwei Markierungen, damit „Öffnen“ ihn wiederfindet.
  // Die Markierungen werden zusammengesetzt, damit sie im Quelltext des Editors selbst nie als Ganzes vorkommen
  // (sonst fände „Öffnen“ beim Lesen einer Seite zuerst diese Stelle statt des Stands).
  const STAND_ANFANG = '/*LOGO-' + 'STAND-ANFANG*/';
  const STAND_ENDE = '/*LOGO-' + 'STAND-ENDE*/';

  /** Der Stand einer Lösung (Schaltung samt Positionen) zu einer Aufgabe. */
  function standErzeugen(aufgabe, schaltung) {
    return {
      logo_stand: 1, titel: String(aufgabe.titel || ''),
      eingaenge: (aufgabe.eingaenge || []).map((e) => e.id), ausgaenge: (aufgabe.ausgaenge || []).map((a) => a.id),
      schaltung: klon(schaltung),
    };
  }

  /** Der Stand als Text für die Zwischenablage; `standLesen` liest ihn wieder. */
  function standAlsText(stand) {
    return JSON.stringify(stand);
  }

  /**
   * Der Stand als Skriptzeile für eine HTML-Seite: window.LOGO_STAND = Anfangsmarke JSON Endemarke;
   * Im JSON steht „<“ als Unicode-Escape und das Kommentarende als Sternchen, Backslash, Schrägstrich (beides gültiges
   * JSON), damit weder ein Skriptende noch ein Kommentarende im Stand die Markierungen oder die Seite stört.
   */
  function standAlsSkript(stand) {
    const json = JSON.stringify(stand).replace(/</g, '\\u003c').replace(/\*\//g, '*\\/');
    return 'window.LOGO_STAND=' + STAND_ANFANG + json + STAND_ENDE + ';';
  }

  /**
   * Eine eigenständige HTML-Seite zum Herunterladen: der Stand (zwischen den Markierungen) und das Skript `quelle`,
   * das den Editor startet. Sie enthält keine Web-Adresse (außer was in Titel und Stand steht) und lädt nichts nach.
   */
  function seiteAlsHtml(titel, quelle, stand) {
    const text = String(titel || 'Aufgabe').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
    // „<script“ wird zusammengesetzt: Der Quelltext des Editors selbst darf diese Zeichenfolge nicht enthalten (siehe stack-frage.js).
    const skriptAuf = '<' + 'script>', skriptZu = '</' + 'script>';
    const skript = String(quelle).split(/<\/script/i).join('<\\/script');
    return '<!DOCTYPE html>\n<html lang="de">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1">\n'
      + '<title>' + text + ' – Lösung</title>\n'
      + '<style>html,body{margin:0;height:100%;background:#E9EBEE}body{padding:6px;box-sizing:border-box}#logo-editor{height:calc(100vh - 12px)}</style>\n'
      + '</head>\n<body>\n<div id="logo-editor"></div>\n'
      + skriptAuf + standAlsSkript(stand) + skriptZu + '\n'
      + skriptAuf + '\n' + skript + '\n' + skriptZu + '\n</body>\n</html>\n';
  }

  /**
   * Liest einen Stand aus Text: eine heruntergeladene HTML-Seite (Stand zwischen den Markierungen), den Stand als
   * JSON oder eine bloße Schaltungs-JSON. Prüft, dass er zur Aufgabe gehört: gleicher Titel und gleiche Ein- und Ausgänge
   * (beim Stand), bzw. nur Nummern, die der Editor kennt (bei der bloßen Schaltung). Ergebnis { schaltung } oder { fehler }.
   */
  function standLesen(text, aufgabe) {
    text = String(text === undefined || text === null ? '' : text).replace(/^\uFEFF/, '');
    const von = text.indexOf(STAND_ANFANG);
    let json = text;
    if (von >= 0) {
      const bis = text.indexOf(STAND_ENDE, von + STAND_ANFANG.length);
      if (bis < 0) return { fehler: 'Die Datei ist beschädigt: Das Ende des gespeicherten Stands fehlt.' };
      json = text.slice(von + STAND_ANFANG.length, bis);
    } else if (!/^\s*[{[]/.test(text)) {
      return { fehler: 'Das ist keine gespeicherte Lösung: Es fehlt der gespeicherte Stand. Gewählt werden muss eine heruntergeladene Lösung (.html) oder eine Schaltungsdatei (.json).' };
    }
    let daten;
    try { daten = JSON.parse(json); } catch (f) { return { fehler: 'Der gespeicherte Stand ist nicht lesbar (' + f.message + ').' }; }
    if (!daten || typeof daten !== 'object' || Array.isArray(daten)) return { fehler: 'Der gespeicherte Stand hat ein unbekanntes Format.' };
    const eIds = (aufgabe.eingaenge || []).map((e) => e.id), aIds = (aufgabe.ausgaenge || []).map((a) => a.id);
    const gleich = (a, b) => Array.isArray(a) && a.length === b.length && b.every((x) => a.includes(x));
    let schaltung;
    if (daten.logo_stand !== undefined) {
      if (daten.logo_stand !== 1) return { fehler: 'Der gespeicherte Stand hat eine unbekannte Version.' };
      schaltung = daten.schaltung;
      if (String(daten.titel || '') !== String(aufgabe.titel || '')) {
        return { fehler: 'Dieser Stand gehört zur Aufgabe „' + daten.titel + '“, nicht zu „' + (aufgabe.titel || '') + '“. Er wurde nicht geladen.' };
      }
      if (!gleich(daten.eingaenge, eIds) || !gleich(daten.ausgaenge, aIds)) {
        return { fehler: 'Die Ein- und Ausgänge dieses Stands passen nicht zu dieser Aufgabe (anderer Titel gleicher Aufgabe geändert?). Er wurde nicht geladen.' };
      }
    } else if (Array.isArray(daten.bloecke)) {
      schaltung = daten;
    } else {
      return { fehler: 'Der gespeicherte Stand hat ein unbekanntes Format (weder Stand noch Schaltung).' };
    }
    if (!schaltung || typeof schaltung !== 'object' || !Array.isArray(schaltung.bloecke)) return { fehler: 'Im gespeicherten Stand fehlt die Schaltung.' };
    // Nummern außerhalb von I1–I8 und Q1–Q4 kennt der Editor nicht (auch nicht als fremde Ein- und Ausgänge, die die Aufgabe
    // nicht hat): Eine solche Schaltung stammt von woanders und würde beim Laden still Teile verlieren.
    const bekannt = new Set(EINGANG_NUMMERN.concat(AUSGANG_NUMMERN));
    const fremd = new Set();
    for (const b of schaltung.bloecke) {
      if (!b || typeof b !== 'object') continue;
      const namen = [b.typ === 'I' ? b.eingang : b.typ === 'Q' ? b.id : null].concat(Array.isArray(b.ein) ? b.ein : []);
      for (const n of namen) if (typeof n === 'string' && /^[IQ]\d+$/.test(n) && !bekannt.has(n)) fremd.add(n);
    }
    if (fremd.size) return { fehler: 'Die Schaltung nennt ' + [...fremd].join(', ') + ', das der Editor nicht kennt (Eingänge I1–I8, Ausgänge Q1–Q4). Sie gehört zu einer anderen Aufgabe und wurde nicht geladen.' };
    return { schaltung };
  }

  function kastenEinzelfehler(korrektur) {
    if (!korrektur) return null;
    return {
      titel: 'Nur ein Fehler',
      text: korrektur.text,
      erklaerung: 'Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl. Die Punkte zeigen, was sie ohne die Änderung leistet.',
    };
  }

  /**
   * Was die Rückmeldungsleiste zu einem Bericht (LogoPruef.bericht) zeigt, ohne DOM:
   *   { summe, schwingt, korrektur, zeilen: [{ k, r, art, text, grund, grundK }] }
   * korrektur ist null oder der Kasten „Nur ein Fehler“: { titel, text, erklaerung } (die Punkte bleiben die der Schaltung).
   * Schwingt die Schaltung (bericht.schwingt), ist schwingt = { text, schwingend } (Text und Bausteine aus
   * ergebnisse[0]), summe = null und zeilen leer: Es gibt keine Bewertung, also auch keine Punkte. Sonst ist schwingt null.
   * zeilen enthält nur sichtbare Zeilen. k ist der Index in bericht.ergebnisse. art: 'ok' | 'falsch' | 'offen'
   * (erfüllt, aber nicht angerechnet). Nicht sichtbar sind die eingebaute Zeile „stabil“ (k = 0) und erfüllte
   * Hilfsanforderungen mit 0 Punkten; verletzte Hilfsanforderungen erscheinen als normale Zeile (ohne Punkteanzeige).
   * grund = „nicht angerechnet: …“ (art 'offen'), grundK = Index der genannten Anforderung (aus r.grund_id) oder null,
   * wenn es sie nicht gibt oder ihre Zeile ausgeblendet ist (der Grund bleibt dann als Text lesbar).
   */
  function rueckmeldungAnzeige(bericht) {
    const o = { summe: `Punkte: ${bericht.punkte} von ${bericht.hoechstpunkte}`, schwingt: null, korrektur: kastenEinzelfehler(bericht.korrektur), zeilen: [] };
    if (!bericht.gueltig) return o;
    const erste = bericht.ergebnisse[0];
    if (bericht.schwingt && erste) {
      o.summe = null;
      o.schwingt = { text: erste.text, schwingend: Array.isArray(erste.schwingend) ? erste.schwingend.slice() : [] };
      return o;
    }
    const sichtbar = (r, k) => !(k === 0 && r.erfuellt) && !(k > 0 && r.erfuellt && r.punkte === 0);
    const nachId = new Map(bericht.ergebnisse.map((r, k) => [r.id, k]));
    bericht.ergebnisse.forEach((r, k) => {
      if (!sichtbar(r, k)) return;
      const art = !r.erfuellt ? 'falsch' : r.nicht_angerechnet ? 'offen' : 'ok';
      const z = { k, r, art, text: r.text || r.id, grund: null, grundK: null };
      if (art === 'offen') {
        z.grund = 'nicht angerechnet: ' + r.grund;
        if (r.grund_id && nachId.has(r.grund_id) && sichtbar(bericht.ergebnisse[nachId.get(r.grund_id)], nachId.get(r.grund_id))) z.grundK = nachId.get(r.grund_id);
      }
      o.zeilen.push(z);
    });
    return o;
  }

  // ==================================================================
  // 3. Figuren (SVG)
  // ==================================================================
  // SVG-Namensraum vom Browser holen statt als Adresse hinzuschreiben: In
  // STACK-Fragen weist moocp jede Zeichenkette mit einer Web-Adresse ab (sie könnte
  // etwas nachladen); geladen wird hier nichts. Erst beim ersten Zeichnen
  // bestimmt, damit das Modell ohne DOM (Tests in Node) ladbar bleibt.
  let svgNs = null;
  function SVG_NS() {
    if (ohneDom) return 'svg';
    if (!svgNs) {
      const d = document.createElement('div');
      d.innerHTML = '<svg></svg>';
      svgNs = d.firstChild.namespaceURI;
    }
    return svgNs;
  }

  // Papierfassung (Abschnitt „Papierfassung“ unten): Die Figurfunktionen laufen auch ohne Browser (in QuickJS
  // im Plugin). Dann bauen sie statt DOM-Elementen einen kleinen Knotenbaum, der sich als Text ausgibt.
  let ohneDom = false;
  const xmlText = (t) => String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  class DruckKnoten {
    constructor(name) { this.name = name; this.attribute = []; this.kinder = []; }
    setAttribute(name, wert) {
      const a = this.attribute.find((x) => x[0] === name);
      if (a) a[1] = String(wert); else this.attribute.push([name, String(wert)]);
    }
    getAttribute(name) { const a = this.attribute.find((x) => x[0] === name); return a ? a[1] : null; }
    append(...kinder) { for (const k of kinder) this.kinder.push(k); }
    set textContent(text) { this.kinder = [String(text)]; }
    alsText() {
      const attr = this.attribute.map(([k, v]) => ` ${k}="${xmlText(v)}"`).join('');
      if (!this.kinder.length) return `<${this.name}${attr}/>`;
      return `<${this.name}${attr}>${this.kinder.map((k) => (typeof k === 'string' ? xmlText(k) : k.alsText())).join('')}</${this.name}>`;
    }
  }

  function bauen(ns, name, attribute, kinder) {
    const e = ohneDom ? new DruckKnoten(name) : ns ? document.createElementNS(ns, name) : document.createElement(name);
    for (const k in attribute || {}) {
      const v = attribute[k];
      if (v === null || v === undefined || v === false) continue;
      if (k === 'text') e.textContent = v;
      else e.setAttribute(k, v === true ? '' : v);
    }
    for (const kind of kinder || []) if (kind) e.append(kind);
    return e;
  }
  const h = (name, attribute, ...kinder) => bauen(null, name, attribute, kinder);
  const s = (name, attribute, ...kinder) => bauen(SVG_NS(), name, attribute, kinder);

  /** Zeiger an ein Element binden, damit Bewegung und Loslassen auch außerhalb ankommen. */
  function fange(element, e) {
    try { element.setPointerCapture(e.pointerId); } catch (_) { /* Zeiger nicht mehr aktiv: dann gibt es nichts zu fangen */ }
  }

  /** CSS-Klasse für ein Signal: 1 rot, 0 dunkelblau, unbekannt (Bearbeitungsmodus) schwarz. */
  const sigKlasse = (w) => (w === 1 ? 'le-sig1' : w === 0 ? 'le-sig0' : '');
  const pfad = (punkte) => punkte.map((p, i) => (i ? 'L' : 'M') + p.x + ' ' + p.y).join(' ');

  /**
   * Baustein ohne Position (Ursprung = linke obere Ecke). o.ein = Signalklassen je Eingangspin,
   * o.aus = Signalklasse des Ausgangs, o.nummer = Beschriftung über dem Baustein,
   * o.negEin = [0|1 je Eingangspin], o.negAus = Ausgang negiert, o.ausInnen = Signalklasse der
   * Strecke zwischen eingebautem und zusätzlichem Ausgangskreis.
   * Ein negierter Pin trägt einen ausgefüllten Kreis direkt am Kastenrand. Der Kreis, den NOT, NAND
   * und NOR eingebaut haben, bleibt wie bei LOGO hohl; so sind selbst gesetzte Negationen zu erkennen.
   * Ist ein solcher Ausgang zusätzlich negiert, folgt ein zweiter, ausgefüllter Kreis weiter außen.
   */
  function bausteinFigur(typ, o) {
    const f = FORMEN[typ];
    const negEin = o.negEin || [];
    const g = s('g', { class: 'le-figur' });
    g.append(s('rect', { class: 'le-koerper', x: 0, y: 0, width: f.w, height: f.h, rx: 2 }));
    g.append(s('text', { class: 'le-symbol le-symbol-' + typ.toLowerCase(), x: f.w / 2, y: f.h / 2, dy: '0.35em', text: f.symbol }));
    if (o.nummer) g.append(s('text', { class: 'le-nummer', x: f.w / 2, y: -6, text: o.nummer }));
    f.ein.forEach((y, k) => {
      const klasse = 'le-stub ' + ((o.ein && o.ein[k]) || '');
      if (negEin[k]) {
        g.append(s('line', { class: klasse, x1: -PIN, y1: y, x2: -2 * NEG_R, y2: y }));
        g.append(s('circle', { class: 'le-negation le-negation-voll', cx: -NEG_R, cy: y, r: NEG_R }));
      } else {
        g.append(s('line', { class: klasse, x1: -PIN, y1: y, x2: 0, y2: y }));
      }
      if (f.pinNamen) g.append(s('text', { class: 'le-pinname', x: 5, y, dy: '0.35em', text: f.pinNamen[k] }));
    });
    const y = f.aus, aussen = 'le-stub ' + (o.aus || '');
    if (f.negiert && o.negAus) {
      g.append(s('circle', { class: 'le-negation', cx: f.w + NEG_R, cy: y, r: NEG_R }));
      g.append(s('line', { class: 'le-stub ' + (o.ausInnen || ''), x1: f.w + 2 * NEG_R, y1: y, x2: f.w + PIN, y2: y }));
      g.append(s('circle', { class: 'le-negation le-negation-voll', cx: f.w + PIN + NEG_R, cy: y, r: NEG_R }));
      g.append(s('line', { class: aussen, x1: f.w + PIN + 2 * NEG_R, y1: y, x2: f.w + 2 * PIN, y2: y }));
    } else if (f.negiert || o.negAus) {
      g.append(s('circle', { class: 'le-negation' + (f.negiert ? '' : ' le-negation-voll'), cx: f.w + NEG_R, cy: y, r: NEG_R }));
      g.append(s('line', { class: aussen, x1: f.w + 2 * NEG_R, y1: y, x2: f.w + PIN, y2: y }));
    } else {
      g.append(s('line', { class: aussen, x1: f.w, y1: y, x2: f.w + PIN, y2: y }));
    }
    return g;
  }

  /**
   * Kontaktsymbol im Eingangskästchen (46 × 30 px, Grundlinie bei y = 40 = Höhe des Ausgangs): Ruhestellung oder betätigt.
   * Schließer und Schalter: offen in Ruhe, geschlossen betätigt. Öffner: in Ruhe liegt der Hebel am Haken.
   */
  function kontaktSymbol(art, an) {
    const g = s('g', { class: 'le-kontakt', transform: 'translate(24 0)' });
    const B = 40, P1 = 10, P2 = 34;                                    // Grundlinie, linker und rechter Pol
    let spitze;
    if (art === 'taster_oeffner') spitze = an ? { x: 26, y: 10 } : { x: P2, y: 22 };
    else spitze = an ? { x: P2, y: B } : { x: 30, y: 14 };
    g.append(s('line', { x1: 0, y1: B, x2: P1, y2: B }), s('line', { x1: P2, y1: B, x2: EINGANG.w - 24, y2: B }));   // reicht bis zum Kastenrand und geht in die Pin-Linie über
    if (art === 'taster_oeffner') g.append(s('line', { x1: P2, y1: B, x2: P2, y2: 22 }));   // Haken, an dem der Hebel anliegt
    g.append(s('line', { class: 'le-hebel', x1: P1, y1: B, x2: spitze.x, y2: spitze.y }));
    g.append(s('circle', { class: 'le-pol', cx: P1, cy: B, r: 3 }), s('circle', { class: 'le-pol', cx: P2, cy: B, r: 3 }));
    if (art === 'schalter') {
      g.append(s('circle', { class: 'le-knauf', cx: spitze.x, cy: spitze.y, r: 4 }));
    } else {
      // Taster: Stößel über der Hebelmitte, betätigt ist er eingedrückt.
      const mx = (P1 + spitze.x) / 2, my = (B + spitze.y) / 2, oben = an ? my - 5 : my - 12;
      g.append(s('line', { x1: mx, y1: my, x2: mx, y2: oben }), s('line', { x1: mx - 6, y1: oben, x2: mx + 6, y2: oben }));
    }
    return g;
  }

  /** Rahmen um einen hervorgehobenen Knoten (Rückmeldung); `stark` im letzten Schritt der Wiedergabe. */
  function markierung(w, hoehe, stark) {
    return s('rect', { class: 'le-markierung' + (stark ? ' le-markierung-stark' : ''), x: -7, y: -7, width: w + 14, height: hoehe + 14, rx: 5 });
  }

  /** Eingangsknoten ohne Kopfzeile: Kästchen mit Nummer („I1“; ohne Nummer „I“), Kontaktsymbol und Pin. Auch Vorlage in der Leiste. */
  function eingangKoerper(art, an, signalKlasse, nummer) {
    const g = s('g', { class: 'le-figur' });
    g.append(s('rect', { class: 'le-koerper', x: 0, y: 0, width: EINGANG.w, height: EINGANG.h, rx: 2 }));
    g.append(s('text', { class: 'le-buchstabe', x: 12, y: EINGANG.h / 2, dy: '0.35em', text: nummer || 'I' }));
    g.append(kontaktSymbol(art, an));
    g.append(s('line', { class: 'le-stub ' + (signalKlasse || ''), x1: EINGANG.w, y1: EINGANG.aus, x2: EINGANG.w + PIN, y2: EINGANG.aus }));
    return g;
  }

  /** Ausgangsknoten ohne Kopfzeile: Kästchen mit Nummer („Q1“; ohne Nummer „Q“) und die Pins. Auch Vorlage in der Leiste. */
  function ausgangKoerper(einKlasse, ausKlasse, nummer) {
    const g = s('g', { class: 'le-figur' });
    g.append(s('rect', { class: 'le-koerper', x: 0, y: 0, width: AUSGANG.w, height: AUSGANG.h, rx: 2 }));
    g.append(s('text', { class: 'le-buchstabe', x: AUSGANG.w / 2, y: AUSGANG.h / 2, dy: '0.35em', text: nummer || 'Q' }));
    g.append(s('line', { class: 'le-stub ' + (einKlasse || ''), x1: -PIN, y1: AUSGANG.ein, x2: 0, y2: AUSGANG.ein }));
    g.append(s('line', { class: 'le-stub ' + (ausKlasse || ''), x1: AUSGANG.w, y1: AUSGANG.aus, x2: AUSGANG.w + PIN, y2: AUSGANG.aus }));
    return g;
  }

  /**
   * Eingang I auf der Fläche: Kopfzeile aus Name und Bedeutung, Kästchen mit Nummer und Kontaktsymbol (das
   * Symbol zeigt das Schaltverhalten). Signal 1 = roter Rahmen. o: {nummer, kopf, art, titel, index, an, aus, rot, gewaehlt, markiert}.
   */
  function eingangFigur(b, o) {
    const g = s('g', {
      class: 'le-knoten le-eingang' + (o.an ? ' le-an' : '') + (o.rot ? ' le-rot' : '') + (o.gewaehlt ? ' le-gewaehlt' : '') + (o.markiert ? ' le-markiert' : ''),
      'data-art': 'knoten', 'data-id': b.id, 'data-eingang': o.index, transform: `translate(${b.x} ${b.y})`,
    });
    if (o.titel) g.append(s('title', { text: o.titel }));
    if (o.markiert) g.append(markierung(EINGANG.w, EINGANG.h, false));
    if (o.gewaehlt) g.append(s('rect', { class: 'le-halo', x: -4, y: -4, width: EINGANG.w + 8, height: EINGANG.h + 8 }));
    g.append(eingangKoerper(o.art, o.an, o.aus, o.nummer));
    g.append(s('text', { class: 'le-kopf', x: 0, y: -7, text: o.kopf }));
    return g;
  }

  /**
   * Ausgang Q auf der Fläche: Kopfzeile aus Name und Bedeutung, Kästchen mit Nummer. Signal 1 = roter Rahmen.
   * o: {nummer, kopf, titel, ein, aus, rot, gewaehlt, markiert ('' | 'normal' | 'stark')}.
   */
  function ausgangFigur(b, o) {
    const g = s('g', {
      class: 'le-knoten le-ausgang' + (o.rot ? ' le-rot' : '') + (o.gewaehlt ? ' le-gewaehlt' : '') + (o.markiert ? ' le-markiert' : ''),
      'data-art': 'knoten', 'data-id': b.id, transform: `translate(${b.x} ${b.y})`,
    });
    if (o.titel) g.append(s('title', { text: o.titel }));
    if (o.markiert) g.append(markierung(AUSGANG.w, AUSGANG.h, o.markiert === 'stark'));
    if (o.gewaehlt) g.append(s('rect', { class: 'le-halo', x: -4, y: -4, width: AUSGANG.w + 8, height: AUSGANG.h + 8 }));
    g.append(ausgangKoerper(o.ein, o.aus, o.nummer));
    g.append(s('text', { class: 'le-kopf', x: 0, y: -7, text: o.kopf }));
    return g;
  }

  /**
   * Vorlage eines Typs für die Leiste und die Ziehfigur: {figur, box: [x, y, breite, höhe]} (viewBox).
   * Bausteine, Eingang I und Ausgang Q.
   */
  function vorlage(typ) {
    if (typ === 'I') return { figur: eingangKoerper('taster_schliesser', false), box: [-4, -4, EINGANG.w + PIN + 8, EINGANG.h + 8] };
    if (typ === 'Q') return { figur: ausgangKoerper(), box: [-PIN - 4, -4, AUSGANG.w + 2 * PIN + 8, AUSGANG.h + 8] };
    return { figur: bausteinFigur(typ, {}), box: [-12, -4, 84, FORMEN[typ].h + 8] };
  }

  // ------------------------------------------------------------------
  // Papierfassung: SVG zum Ausdrucken (Schwarz auf Weiß, ohne Browser)
  // ------------------------------------------------------------------
  // Der Rahmen steht auf einer Seite ohne editor.css und wird als Bild eingebunden: Die Datei bringt ihre
  // Stile mit. Den SVG-Namensraum setzt der Aufrufer (siehe SVG_NS: keine Adresse im Code des Editors).
  const DRUCK_STIL = [
    'text { font-family: Arial, Helvetica, sans-serif; fill: #000; }',
    '.le-koerper { fill: #fff; stroke: #000; stroke-width: 1.5; }',
    '.le-symbol { font-size: 18px; font-weight: 700; text-anchor: middle; }',
    '.le-symbol-or, .le-symbol-nor, .le-symbol-xor, .le-symbol-rs { font-size: 15px; }',
    '.le-pinname { font-size: 10px; font-weight: 700; }',
    '.le-nummer { font-size: 10px; text-anchor: middle; }',
    '.le-buchstabe { font-size: 18px; font-weight: 700; text-anchor: middle; }',
    '.le-kopf { font-size: 11px; font-weight: 700; }',
    '.le-etikett { font-size: 13px; font-weight: 700; text-anchor: middle; }',
    '.le-negation { fill: #fff; stroke: #000; stroke-width: 1.5; }',
    '.le-negation-voll { fill: #000; }',
    '.le-stub, .le-leitung { fill: none; stroke: #000; stroke-width: 1.4; stroke-linejoin: miter; }',
    '.le-punkt { fill: #000; stroke: none; }',
    '.le-kontakt line { stroke: #000; stroke-width: 2; fill: none; stroke-linecap: round; }',
    '.le-kontakt .le-hebel { stroke-width: 2.6; }',
    '.le-pol, .le-knauf { fill: #000; }',
  ].join('\n');

  /** Führt `f` mit dem Knotenbaum statt des DOM aus (die Figurfunktionen bauen dann Text). */
  function ohneBrowser(f) {
    ohneDom = true;
    try { return f(); } finally { ohneDom = false; }
  }

  /** Eigenständiges SVG (ohne Namensraum) auf weißer Fläche: Titel, Stil, Grundfläche, Inhalt. */
  function druckSvg(titel, breite, hoehe, inhalt) {
    return s('svg', { viewBox: `0 0 ${breite} ${hoehe}`, width: breite, height: hoehe, role: 'img' },
      s('title', { text: titel }), s('style', { text: DRUCK_STIL }),
      s('rect', { x: 0, y: 0, width: breite, height: hoehe, fill: '#fff' }), ...inhalt).alsText();
  }

  /** Die Bausteine der Leiste des Schülermodus in einer Zeile, darunter ihre Namen (SVG als Text, ohne Namensraum). */
  function druckBausteine() {
    return ohneBrowser(() => {
      const typen = [].concat(...GRUPPEN.map((g) => g.typen));
      const zelle = 96, figurHoehe = 88;
      const inhalt = [];
      typen.forEach((typ, i) => {
        const v = vorlage(typ), [bx, by, bw, bh] = v.box;
        inhalt.push(s('g', { transform: `translate(${i * zelle + (zelle - bw) / 2 - bx} ${(figurHoehe - bh) / 2 - by})` }, v.figur));
        inhalt.push(s('text', { class: 'le-etikett', x: i * zelle + zelle / 2, y: figurHoehe + 18, text: TYPNAMEN[typ] }));
      });
      return druckSvg('Bausteine zum Zeichnen von Hand', typen.length * zelle, figurHoehe + 28, inhalt);
    });
  }

  /**
   * Die Ausgangsstellung der Aufgabe, wie der Editor sie beim Start zeigt, ohne Signale und Bedienelemente
   * (SVG als Text, ohne Namensraum); null, wenn sie keine Bausteine hat.
   */
  function druckVorlage(aufgabe) {
    const stand = aufgabe && aufgabe.ausgangsstellung;
    if (!stand || !(stand.bloecke || []).length) return null;
    return ohneBrowser(() => {
      const modell = new Modell(aufgabe);
      modell.lade(stand);
      if (!modell.bloecke.length) return null;
      const leitungen = modell.leitungen();
      const groesse = modell.ausdehnung(leitungen);
      const inhalt = [];
      const nachQuelle = new Map();
      for (const l of leitungen) {
        if (!nachQuelle.has(l.quelle)) nachQuelle.set(l.quelle, []);
        nachQuelle.get(l.quelle).push(l.weg);
        inhalt.push(s('path', { class: 'le-leitung', d: pfad(l.weg) }));
      }
      for (const wege of nachQuelle.values()) {
        if (wege.length < 2) continue;
        for (const p of verzweigungen(wege)) inhalt.push(s('circle', { class: 'le-punkt', cx: p.x, cy: p.y, r: 3 }));
      }
      for (const b of modell.bloecke) {
        if (b.typ === 'I') {
          inhalt.push(eingangFigur(b, { nummer: b.eingang, kopf: modell.beschriftung(b.id), art: modell.einstellung(b.eingang).art, index: null, an: false }));
        } else if (b.typ === 'Q') {
          inhalt.push(ausgangFigur(b, { nummer: b.id, kopf: modell.beschriftung(b.id) }));
        } else {
          inhalt.push(s('g', { class: 'le-knoten le-baustein', transform: `translate(${b.x} ${b.y})` },
            bausteinFigur(b.typ, { nummer: b.id, negEin: b.negEin, negAus: b.negAus })));
        }
      }
      return druckSvg('Vorgegebene Schaltung', Math.ceil(groesse.x), Math.ceil(groesse.y), inhalt);
    });
  }

  // ------------------------------------------------------------------
  // Zeitdiagramm für die Hilfe
  // ------------------------------------------------------------------
  const ZD = { beschriftung: 74, schritt: 34, zeile: 44, hoch: 12, tief: 32, rand: 8 };

  /**
   * Geometrie eines Zeitdiagramms: je Signal eine Zeile mit Rechteckverlauf über gleich breite
   * Zeitschritte, 1 = hoch. zeilen = [[Name, [0|1, …]], …]. Ergebnis {breite, hoehe, schritte,
   * zeilen: [{name, y, hochY, tiefY, werte, punkte: [{x, y}], d}]}; `punkte` ist der Linienzug (Eckpunkte).
   */
  function zeitdiagramm(zeilen) {
    const n = Math.max(0, ...zeilen.map((z) => z[1].length));
    const aus = zeilen.map(([name, werte], r) => {
      const y0 = ZD.rand + r * ZD.zeile;
      const yv = (w) => y0 + (w ? ZD.hoch : ZD.tief);
      const punkte = [];
      werte.forEach((w, k) => {
        const x0 = ZD.beschriftung + k * ZD.schritt, x1 = x0 + ZD.schritt;
        if (k === 0 || werte[k - 1] !== w) punkte.push({ x: x0, y: yv(w) });
        punkte.push({ x: x1, y: yv(w) });
      });
      // aufeinanderfolgende gleiche Pegel zu einer Strecke verbinden
      const eck = punkte.filter((p, i) => !(i > 0 && i < punkte.length - 1 && punkte[i - 1].y === p.y && punkte[i + 1].y === p.y));
      return { name, y: y0, hochY: yv(1), tiefY: yv(0), werte: werte.slice(), punkte: eck, d: pfad(eck) };
    });
    return { breite: ZD.beschriftung + n * ZD.schritt + ZD.rand, hoehe: 2 * ZD.rand + zeilen.length * ZD.zeile, schritte: n, zeilen: aus };
  }

  /** SVG zu zeitdiagramm(): Beschriftung links, 1 und 0 als Marken, feine Linien an den Schritten, Verlauf als Linienzug. */
  function zeitdiagrammSvg(zeilen) {
    const z = zeitdiagramm(zeilen);
    const svg = s('svg', { class: 'le-zeitdiagramm', viewBox: `0 0 ${z.breite} ${z.hoehe}`, width: z.breite, height: z.hoehe, role: 'img' });
    for (let k = 0; k <= z.schritte; k++) {
      const x = ZD.beschriftung + k * ZD.schritt;
      svg.append(s('line', { class: 'le-zd-raster', x1: x, y1: ZD.rand, x2: x, y2: z.hoehe - ZD.rand }));
    }
    for (const r of z.zeilen) {
      svg.append(s('line', { class: 'le-zd-grund', x1: ZD.beschriftung, y1: r.y + ZD.tief, x2: z.breite - ZD.rand, y2: r.y + ZD.tief }));
      svg.append(s('text', { class: 'le-zd-name', x: ZD.beschriftung - 22, y: r.y + (ZD.hoch + ZD.tief) / 2, dy: '0.35em', 'text-anchor': 'end', text: r.name }));
      svg.append(s('text', { class: 'le-zd-marke', x: ZD.beschriftung - 8, y: r.y + ZD.hoch, dy: '0.35em', 'text-anchor': 'end', text: '1' }));
      svg.append(s('text', { class: 'le-zd-marke', x: ZD.beschriftung - 8, y: r.y + ZD.tief, dy: '0.35em', 'text-anchor': 'end', text: '0' }));
      svg.append(s('path', { class: 'le-zd-linie', d: r.d }));
    }
    return svg;
  }

  // ==================================================================
  // 3b. Debug-Informationen (Knopf „Debug-Informationen kopieren“ in den Ansichten der Lehrkraft)
  // ==================================================================
  // Der Text soll für sich allein reichen, damit ein Gespräch mit einer KI das Verhalten nachrechnen kann. Er wird hier
  // aus Abschnitten zusammengesetzt; die Oberfläche (starte) liefert nur die Abschnitte. Jeder Abschnitt wird einzeln
  // gesammelt, damit der Knopf gerade dann funktioniert, wenn etwas kaputt ist.

  /** Zuletzt aufgetretene Fehler der Seite (window.onerror, unhandledrejection), die ältesten fallen heraus. */
  const FEHLER_MAX = 20;
  const letzteFehler = [];
  function merkeFehler(art, text) {
    letzteFehler.push({ art, text: String(text) });
    if (letzteFehler.length > FEHLER_MAX) letzteFehler.shift();
  }
  if (typeof global.addEventListener === 'function') {
    global.addEventListener('error', (ev) => {
      merkeFehler('Fehler', `${ev.message || ev.error || 'unbekannt'}${ev.filename ? ` (${ev.filename}:${ev.lineno || '?'})` : ''}`);
    });
    global.addEventListener('unhandledrejection', (ev) => {
      const grund = ev.reason;
      merkeFehler('Abgelehntes Versprechen', grund && grund.message ? grund.message : grund);
    });
  }

  /**
   * Nimmt Schlüssel aus dem Text: Das Plugin trägt seinen Schlüssel im Pfad (/<Schlüssel>/logik/… und /<Schlüssel>/api/…),
   * und Adressen können Schlüssel als Parameter tragen.
   */
  function schwaerzeSchluessel(text) {
    return text
      .replace(/\/[^\/\s"'<>?#\\]+(\/(?:logik|api)\/)/g, '/<Schlüssel>$1')
      .replace(/([?&;](?:token|key|sesskey|schluessel|sitzung|session)=)[^&\s"'<>]+/gi, '$1<ausgelassen>');
  }

  /** JSON mit Einzug; Mengen und Tabellen werden Listen und Objekte, ein Fehler beim Umwandeln steht als Text da. */
  function debugJson(wert) {
    if (wert === undefined) return '(nicht vorhanden)';
    try {
      return JSON.stringify(wert, (k, v) => (v instanceof Set ? [...v] : v instanceof Map ? Object.fromEntries(v) : v), 2);
    } catch (fehler) {
      return JSON.stringify({ fehler: `Der Abschnitt ließ sich nicht in Text umwandeln: ${fehler && fehler.message ? fehler.message : fehler}` });
    }
  }

  /** Führt `holen` aus; scheitert es, steht die Fehlermeldung an der Stelle des Werts. */
  function versuche(holen) {
    try { return holen(); } catch (fehler) { return { fehler: fehler && fehler.message ? fehler.message : String(fehler) }; }
  }

  /**
   * Der Text der Debug-Informationen: eine Kopfzeile, dann je Abschnitt eine Überschrift und JSON. `abschnitte` ist eine
   * Liste [Name, Funktion]; scheitert eine Funktion, steht ihre Fehlermeldung im Abschnitt, und die übrigen bleiben.
   */
  function debugText(abschnitte) {
    const teile = ['# Debug-Informationen LOGO-Editor', 'Jeder Abschnitt ist JSON. Schaltungen stehen im Dateiformat des Editors (neg_ein, neg_aus, Lage x/y); „antwort“ ist die Zahlenliste [bl, aus], die an den Prüfkern geht.'];
    for (const [name, holen] of abschnitte) {
      teile.push('', `## ${name}`, debugJson(versuche(holen)));
    }
    return schwaerzeSchluessel(teile.join('\n')) + '\n';
  }

  /**
   * Gehört der Knopf in diese Ansicht? Nur in „Bewertung prüfen“. Beim Nachbewerten eines Versuchs in Moodle fehlt er,
   * weil der Editor dort Lehrkraft und Lernende nicht unterscheiden kann und der Text die Musterlösung enthält.
   */
  function debugKnopfSichtbar({ pruefen }) {
    return !!pruefen;
  }

  // ==================================================================
  // 4. Editor
  // ==================================================================
  let instanzZaehler = 0;

  function starte(container, aufgabe, optionen) {
    optionen = optionen || {};
    const kennung = ++instanzZaehler;
    // Erstellmodus: `aufgabe` ist dann eine Entwurfsdatei, eine aufgabe.json oder leer; der Editor arbeitet mit dem
    // Entwurf (zwei Seiten, Ein- und Ausgänge von der Lehrkraft) und sieht als Aufgabe immer dessen aktuellen Stand.
    const erstellen = optionen.modus === 'erstellen';
    // Modus „Bewertung prüfen“ (nur auf der Seite der Lehrkraft, bewertung.html): `aufgabe` ist die fertige Logikaufgabe mit
    // Anforderungen. Der Editor zeigt Probelösungen des Plugins (gesperrt) und eigene Lösungen der Lehrkraft mit der
    // Bewertung rechts; jede bekommt ein Urteil. Lernende sehen den Modus nie: Er hat keinen Eingang in STACK-Frage
    // und Element, und sein Code (kern/logo-probe.js, editor/bewertung-pruefen.js) steht nicht darin.
    const pruefen = optionen.modus === 'bewertung';
    const anKi = erstellen && typeof optionen.beiFertig === 'function';   // „Fertig – an die KI geben“ statt Datei im Download-Ordner
    const entwurf = erstellen ? new Entwurf(aufgabe) : null;
    if (erstellen) aufgabe = entwurf.aufgabe;
    const anzeige = aufgabe.anzeige || {};
    // Im Erstellmodus gibt es „Lösung prüfen“ nur, wenn die Aufgabe schon Anforderungen hat.
    const mitFeedback = !pruefen && (erstellen
      ? (aufgabe.anforderungen || []).length > 0 && !!(global.LogoPruef && global.LogoPruef.bericht)
      : anzeige.feedback === true);
    // Nachbewerten: Ohne den Schalter feedback gibt es kein „Lösung prüfen“. Ist die Lösung aber abgegeben (Lesemodus,
    // etwa der Versuch einer Lernenden, den die Lehrkraft öffnet), rechnet der Editor die vollständige Auswertung im
    // Browser aus und zeigt Punkte und Rückmeldung; die Lehrkraft trägt sie mit „Bewertung überschreiben“ ein.
    const nachbewertung = !erstellen && !pruefen && !mitFeedback && !!(global.LogoPruef && global.LogoPruef.bericht) && (aufgabe.anforderungen || []).length > 0;
    const kannPruefen = () => mitFeedback || (nachbewertung && lesen);
    const mitMuster = !erstellen && !pruefen && anzeige.musterloesung === true;
    const mitExport = !erstellen && !pruefen && anzeige.export === true;
    const mitZwischenablage = !erstellen && !pruefen && anzeige.zwischenablage === true;
    // Lesemodus; editor.sperre() schaltet später dorthin um. Im Modus „Bewertung prüfen“ gilt er je Seite (Probelösungen
    // und Musterlösung sind gesperrt, eigene Lösungen nicht).
    let lesen = pruefen || (!erstellen && optionen.nurLesen === true);
    if (pruefen) {
      const fehlt = ['LogoPruef', 'LogoBewertungPruefen'].filter((n) => !global[n]).concat(global.LogoPruef && !global.LogoPruef.probeSucher ? ['LogoPruef.probeSucher (kern/logo-probe.js)'] : []);
      if (fehlt.length) throw new Error(`LogoEditor: Für den Modus „Bewertung prüfen“ fehlt ${fehlt.join(', ')}.`);
      if (!aufgabe.musterloesung || !(aufgabe.anforderungen || []).length) throw new Error('LogoEditor: Der Modus „Bewertung prüfen“ braucht eine Aufgabe mit Musterlösung und Anforderungen.');
    }
    if (!erstellen && mitFeedback && !(global.LogoPruef && global.LogoPruef.bericht)) {
      throw new Error('LogoEditor: Für anzeige.feedback muss LogoPruef (kern/logo-pruef.js) vorher geladen sein.');
    }
    if (mitMuster && !aufgabe.musterloesung) throw new Error('LogoEditor: anzeige.musterloesung ist true, aber die Aufgabe hat keine musterloesung.');
    // Index der Eingänge in netz.eingaenge (= Bit in der Maske der Simulation), gesetzt beim Start einer Simulation. Fremde
    // Eingänge (die die Aufgabe nicht hat) stehen darin, wenn die Simulation sie mitrechnet, in der Ablaufwiedergabe nicht.
    let eIndex = new Map();

    // ---------------- Seiten ----------------
    // Die Seiten (eigene Lösung, Musterlösung) verwaltet `Seiten` im Modell. Der Editor hängt jeder Seite
    // seinen Zustand der Oberfläche an: Zoom, Ausschnitt, ob sie schon gezeigt wurde, ihre Rückmeldung.
    const satzOptionen = { nurLesen: lesen && !pruefen, leer: pruefen };
    if (optionen.stand) satzOptionen.anfaenge = { eigen: optionen.stand, muster: aufgabe.musterloesung };
    const satz = erstellen ? entwurf.seiten : new Seiten(aufgabe, mitMuster, satzOptionen);
    const seiten = satz.liste;
    if (pruefen) satz.fuegeHinzu('muster', 'Musterlösung', aufgabe.musterloesung, true);
    const eigen = satz.finde('eigen');
    for (const x of seiten) Object.assign(x, { zoom: 1, scroll: { x: 0, y: 0 }, gezeigt: false, rueckmeldung: null });
    let seite = satz.aktuell;
    let modell = seite.modell;

    // Zustand der Oberfläche
    let modusName = 'bearbeiten';
    let zoom = 1;
    let auswahl = null;      // {art:'knoten', ids:[…]} | {art:'leitung', ziel, pin} | null
    let platzTyp = null;     // in der Leiste angeklickter Typ, wartet auf Klick in die Fläche
    let aktion = null;       // laufende Mausaktion: {art:'ziehen'|'verbinden'|'rahmen', zeiger, …}
    let leistenZug = null;   // laufendes Ziehen aus der Bausteinleiste
    let sim = null;          // Simulation: {netz, planIndex, zustand, gehalten: Map(Zeiger → Eingang), halteZahl[], replay}
    let letzterPinKlick = null;   // für den Doppelklick auf einen Pin: {art, id, pin, zeit, cx, cy}
    let letzterKnotenKlick = null;   // Erstellmodus, Doppelklick auf einen Ein- oder Ausgang: {id, zeit, cx, cy}
    let menue = null;        // offenes Kontextmenü {element, ausserhalb}
    let dialog = null;       // offenes Fenster {huelle}
    let meldung = '';        // kurze Meldung in der Statuszeile, bis zur nächsten Eingabe
    let meldungFehler = false;   // die Meldung ist eine Fehlermeldung (rot)
    let rueckmeldungZu = false;   // Rückmeldungsleiste eingeklappt
    // Erstellmodus: Stand beim Laden bzw. Speichern (daran erkennt `veraendert`, ob es Ungespeichertes gibt) und Meldung im Kopfbereich
    let basis = erstellen ? entwurf.schluessel() : '';
    let kopfMeldung = erstellen ? [optionen.startMeldung || ''].concat(entwurf.ladeHinweise).filter(Boolean).join(' ') : '';
    let kopfFehler = false;
    let anKiLaeuft = false;   // Erstellmodus: der Entwurf wird gerade an die KI gegeben
    let kiMarken = new Map(); // Erstellmodus: Seite → Ids der Knoten, die die KI zuletzt neu gelegt oder verändert hat (kurz hervorgehoben)
    let kiMarkenTimer = null;
    const veraendert = () => erstellen && entwurf.schluessel() !== basis;

    // ---------------- Oberfläche aufbauen ----------------
    // Bearbeiten und Ansicht: Beschriftung und Symbol; in einem schmalen Rahmen zeigt das CSS nur das Symbol (der Tooltip bleibt).
    const symbolKnopf = (klasse, titel, text, symbol) => h('button', { type: 'button', class: 'le-knopf le-symbolknopf ' + klasse, title: titel, 'aria-label': text },
      h('span', { class: 'le-knopf-text', text }), h('span', { class: 'le-knopf-symbol', 'aria-hidden': 'true', text: symbol }));
    const knoepfe = {
      rueckgaengig: symbolKnopf('le-nur-bearbeiten', 'Rückgängig (Strg+Z)', 'Rückgängig', '↶'),
      wiederholen: symbolKnopf('le-nur-bearbeiten', 'Wiederholen (Strg+Y)', 'Wiederholen', '↷'),
      loeschen: symbolKnopf('le-nur-bearbeiten', 'Auswahl löschen (Entf)', 'Löschen', '✕'),
      kleiner: h('button', { type: 'button', class: 'le-knopf le-knopf-zoom', title: 'Verkleinern (Strg+Mausrad)', 'aria-label': 'Verkleinern', text: '−' }),
      stufe: h('button', { type: 'button', class: 'le-knopf le-knopf-stufe', title: 'Auf 100 % zurücksetzen', text: '100 %' }),
      groesser: h('button', { type: 'button', class: 'le-knopf le-knopf-zoom', title: 'Vergrößern (Strg+Mausrad)', 'aria-label': 'Vergrößern', text: '+' }),
      einpassen: symbolKnopf('', 'Alles sichtbar machen', 'Einpassen', '⤢'),
      pruefen: mitFeedback ? h('button', { type: 'button', class: 'le-knopf le-knopf-pruefen', title: 'Prüft die angezeigte Lösung und zeigt rechts, was stimmt und was nicht', text: 'Lösung prüfen' }) : null,
      muster: mitMuster ? h('button', { type: 'button', class: 'le-knopf le-knopf-muster', 'aria-pressed': 'false', title: 'Zwischen deiner Lösung und der Musterlösung umschalten', text: 'Musterlösung' }) : null,
      simulation: h('button', { type: 'button', class: 'le-knopf le-knopf-sim', text: 'Simulation starten' }),
      zuruecksetzen: h('button', { type: 'button', class: 'le-knopf', title: 'Wie Neueinschalten: Taster los, alle Schalter aus (auch die gemerkten), Bausteine 0', text: 'Zurücksetzen', hidden: true }),
      musterZurueck: mitMuster ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Musterlösung wieder so herstellen, wie sie war (Strg+Z macht das rückgängig)', text: 'Musterlösung zurücksetzen', hidden: true }) : null,
      // Erstellmodus: Seitenwahl und Übernehmen
      seiteAusgang: erstellen ? h('button', { type: 'button', class: 'le-knopf le-knopf-seite le-knopf-seite-ausgang', 'aria-pressed': 'true', title: 'Ausgangsstellung bearbeiten: damit beginnen die Schüler', text: 'Ausgangsstellung' }) : null,
      seiteMuster: erstellen ? h('button', { type: 'button', class: 'le-knopf le-knopf-seite le-knopf-seite-muster', 'aria-pressed': 'false', title: 'Musterlösung bearbeiten: so soll die Schaltung am Ende aussehen', text: 'Musterlösung' }) : null,
      uebernehmeAM: erstellen ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Schaltung der Ausgangsstellung als Musterlösung übernehmen (Kopie)', text: 'Ausgangsstellung in Musterlösung übernehmen' }) : null,
      uebernehmeMA: erstellen ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Schaltung der Musterlösung als Ausgangsstellung übernehmen (Kopie)', text: 'Musterlösung als Ausgangsstellung' }) : null,
      zurueck: h('button', { type: 'button', class: 'le-knopf', text: 'Zurück' }),
      weiter: h('button', { type: 'button', class: 'le-knopf', text: 'Weiter' }),
      beenden: h('button', { type: 'button', class: 'le-knopf', title: 'Zurück in den Bearbeitungsmodus', text: 'Beenden' }),
    };
    const schwingtHinweis = h('span', {
      class: 'le-schwingt-hinweis', role: 'alert', hidden: true,
      title: 'Die Simulation ist angehalten, bis ein Eingang wieder wechselt.', text: 'Die Schaltung schwingt',
    });
    // Menü „Datei“: der Inhalt steht in dateiEintraege(); ohne Einträge ist der Knopf verborgen.
    const dateiKnopf = h('button', { type: 'button', class: 'le-knopf le-datei-knopf', 'aria-haspopup': 'menu', 'aria-expanded': 'false', 'aria-label': 'Datei', title: 'Datei: Öffnen und Speichern', text: 'Datei ▾' });
    // Nur in „Bewertung prüfen“ (debugKnopfSichtbar, gesetzt in aktualisiereAnzeige); ganz rechts, kleiner als die Hauptaktionen.
    const debugKnopf = h('button', {
      type: 'button', class: 'le-knopf le-debugknopf', hidden: true, text: 'Debug-Informationen kopieren',
      title: 'Kopiert den ganzen Stand des Werkzeugs (Aufgabe, Schaltung, Bewertung, Simulation) als Text, zum Einfügen in ein Gespräch mit der KI, wenn etwas seltsam läuft',
    });
    const gruppe = (name, ...kinder) => h('span', { class: 'le-leistengruppe', role: 'group', 'aria-label': name }, ...kinder);
    const werkzeugleiste = h('div', { class: 'le-werkzeugleiste', role: 'toolbar', 'aria-label': 'Werkzeuge' },
      dateiKnopf,
      gruppe('Bearbeiten', knoepfe.rueckgaengig, knoepfe.wiederholen, knoepfe.loeschen),
      gruppe('Ansicht', knoepfe.kleiner, knoepfe.stufe, knoepfe.groesser, knoepfe.einpassen),
      erstellen ? h('span', { class: 'le-leistengruppe le-seitenwahl', role: 'group', 'aria-label': 'Seite' }, h('span', { class: 'le-seitenwahl-titel', text: 'Seite:' }), knoepfe.seiteAusgang, knoepfe.seiteMuster) : null,
      (knoepfe.pruefen || knoepfe.muster) ? gruppe('Prüfen', knoepfe.pruefen, knoepfe.muster) : null,
      // Erstellmodus ohne Anforderungen: sagen, warum es (noch) kein „Lösung prüfen“ gibt.
      erstellen && !mitFeedback ? h('span', {
        class: 'le-hinweis-pruefen',
        title: 'Bewertet wird gegen Anforderungen, die die KI aus Aufgabentext und Musterlösung ableitet. Erst danach lässt sich hier prüfen.',
        text: 'Prüfen möglich, sobald die KI die Anforderungen ergänzt hat',
      }) : null,
      h('span', { class: 'le-abstand' }),
      schwingtHinweis, knoepfe.zuruecksetzen, knoepfe.simulation, debugKnopf);

    // Band unter der Werkzeugleiste: auf der Musterlösung die deutliche Kennzeichnung samt Zurücksetzen
    const musterText = h('span', { class: 'le-seitenband-text' });
    const musterBand = mitMuster ? h('div', { class: 'le-seitenband', hidden: true }, musterText, knoepfe.musterZurueck) : null;
    // Erstellmodus: Band mit der bearbeiteten Seite (je Seite eine Farbe) und den Übernehmen-Knöpfen
    const erstellBandName = erstellen ? h('strong', { class: 'le-seitenband-name' }) : null;
    const erstellBandText = erstellen ? h('span', { class: 'le-seitenband-text' }) : null;
    const erstellBand = erstellen
      ? h('div', { class: 'le-seitenband le-erstellband' }, erstellBandName, erstellBandText, h('span', { class: 'le-abstand' }), knoepfe.uebernehmeAM, knoepfe.uebernehmeMA)
      : null;
    // Erstellmodus: Kopfbereich mit Titel, Aufgabentext und den Schaltern für die Schüler (Neu, Öffnen, Beispiel und Speichern stehen im Menü „Datei“)
    const ek = {};
    let erstellKopf = null;
    if (erstellen) {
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
          'Schüler bekommen im Menü „Datei“ die Einträge „Speichern“ und „Öffnen …“: Sie speichern ihre Lösung als Datei und arbeiten später daran weiter. Steht der Editor direkt auf einer Moodle-Seite, fehlt „Speichern“. Für bewertete Tests aus.'),
        schalterMit(ek.zwischenablage, 'zwischenablage', 'Zwischenablage',
          'Schüler bekommen im Menü „Datei“ die Einträge „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“. So sichern sie ihren Stand auch dort, wo Speichern als Datei nicht geht.'));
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
          ek.schalter,
          ek.stand, ek.abbrechen, ek.fertig),
        h('div', { class: 'le-ek-zeile le-ek-textzeile' },
          feldMit('Aufgabentext (für die KI: Was soll die Anlage tun?)', ek.text, 'text', 'le-ek-breit'), ek.textMehr),
        ek.meldung);
    }
    // Band ganz oben im Lesemodus (nach der Abgabe, Musterlösung im Feedback)
    const lesenBand = h('div', { class: 'le-seitenband le-lesenband', role: 'status', hidden: !lesen },
      h('strong', { text: optionen.lesenHinweis || 'Abgegeben – nur Ansicht und Simulation' }));
    // Modus „Bewertung prüfen“: Kopf (Durchblättern, Übersicht, eigene Lösung, Fertig) und Urteil unter der Bewertung.
    // Das Verhalten steht im Abschnitt „Modus Bewertung prüfen“ weiter unten.
    const pk = {};
    if (pruefen) {
      const fid = (n) => `le-pk-${kennung}-${n}`;
      const knopf = (klasse, titel, text, ...kinder) => h('button', { type: 'button', class: 'le-knopf ' + klasse, title: titel, text }, ...kinder);
      pk.zurueck = h('button', { type: 'button', class: 'le-knopf le-pk-pfeil', title: 'Vorherige Lösung (Bild auf oder Alt+←)', 'aria-label': 'Vorherige Lösung', text: '◀' });
      pk.weiter = h('button', { type: 'button', class: 'le-knopf le-pk-pfeil', title: 'Nächste Lösung (Bild ab oder Alt+→)', 'aria-label': 'Nächste Lösung', text: '▶' });
      pk.nummer = h('strong', { class: 'le-pk-nummer', role: 'status' });
      pk.uebersicht = knopf('', 'Alle Lösungen mit ihrem Urteil', 'Übersicht');
      pk.neu = knopf('', 'Eine eigene Lösung ausprobieren: leer, von der Musterlösung oder von der gezeigten Lösung', 'Eigene Lösung hinzufügen');
      pk.rest = h('span', { class: 'le-pk-rest', role: 'status' });
      pk.abbrechen = knopf('', 'Schließt den Editor, ohne der KI Urteile zu geben', 'Abbrechen');
      pk.fertig = knopf('le-knopf-ok', '', 'Fertig – an die KI geben');
      pk.titel = h('h2', { class: 'le-pk-titel' });
      pk.beschreibung = h('input', { class: 'le-feld le-pk-beschreibung', type: 'text', maxlength: '120', autocomplete: 'off', 'aria-label': 'Beschreibung der eigenen Lösung', placeholder: 'Beschreibung der eigenen Lösung' });
      pk.entfernen = knopf('', 'Entfernt diese eigene Lösung samt Urteil', 'Entfernen');
      pk.rechnenText = h('span');
      pk.rechnen = h('div', { class: 'le-pk-rechnen', role: 'status' }, h('progress', { class: 'le-pk-balken', 'aria-hidden': 'true' }), pk.rechnenText);
      pk.kopf = h('div', { class: 'le-pk-kopf' },
        h('div', { class: 'le-pk-zeile' }, pk.zurueck, pk.nummer, pk.weiter, pk.uebersicht, pk.neu, h('span', { class: 'le-abstand' }), pk.rest, pk.abbrechen, pk.fertig),
        h('div', { class: 'le-pk-zeile' }, pk.titel, pk.beschreibung, pk.entfernen),
        pk.rechnen);
      pk.passt = h('input', { type: 'radio', name: fid('urteil'), id: fid('passt'), value: 'passt' });
      pk.abweichung = h('input', { type: 'radio', name: fid('urteil'), id: fid('abweichung'), value: 'abweichung' });
      pk.soll = h('input', { class: 'le-feld le-urteil-zahl', type: 'number', min: '0', step: '1', id: fid('soll'), 'aria-label': 'Soll-Punkte' });
      pk.grund = h('input', { class: 'le-feld', type: 'text', maxlength: '200', autocomplete: 'off', id: fid('grund'), placeholder: 'z. B. Das Band darf ohne Mühle nicht zählen' });
      pk.grundZeile = h('div', { class: 'le-formzeile' }, h('label', { for: fid('grund'), text: 'Warum? (optional)' }), pk.grund);
      pk.frueher = h('p', { class: 'le-urteil-hinweis' });
      pk.hinweis = h('p', { class: 'le-urteil-hinweis', role: 'status' });
      pk.erklaerung = h('p', { class: 'le-urteil-erklaerung' });
      pk.urteil = h('fieldset', { class: 'le-urteil' },
        h('legend', { class: 'le-urteil-titel', text: 'Urteil' }),
        h('label', { class: 'le-radio', for: fid('passt') }, pk.passt, h('span', { text: 'Punkte passen' })),
        h('div', { class: 'le-urteil-zeile' }, pk.abweichung, h('label', { for: fid('abweichung'), text: 'Sollte' }), pk.soll, h('label', { for: fid('soll'), text: 'Punkte bekommen' })),
        pk.grundZeile, pk.frueher, pk.hinweis, pk.erklaerung);
    } else {
      pk.kopf = null;
      pk.urteil = null;
    }
    // Band der Ablaufwiedergabe
    const wdTitel = h('strong', { class: 'le-wd-titel' });
    const wdSchritt = h('span', { class: 'le-wd-schritt' });
    const wdText = h('div', { class: 'le-wd-text' });
    const wiedergabeBand = h('div', { class: 'le-wiedergabe', hidden: true },
      h('div', { class: 'le-wd-zeile' }, wdTitel, h('span', { class: 'le-abstand' }), knoepfe.zurueck, wdSchritt, knoepfe.weiter, knoepfe.beenden),
      wdText);

    const leiste = h('div', { class: 'le-bausteine-innen' });
    const leisteRahmen = h('div', { class: 'le-bausteine' }, leiste);
    const leistenEintraege = new Map();
    for (const gruppe of GRUPPEN) {
      leiste.append(h('div', { class: 'le-gruppe', text: gruppe.name }));
      for (const typ of gruppe.typen) {
        const v = vorlage(typ);
        const mini = s('svg', { class: 'le-mini', viewBox: v.box.join(' '), width: 42, height: Math.round(42 * v.box[3] / v.box[2]) }, v.figur);
        const eintrag = h('button', { type: 'button', class: 'le-eintrag', 'data-typ': typ, title: TYPINFO[typ] },
          mini, h('span', { class: 'le-eintragtext', text: TYPNAMEN[typ] }));
        leistenEintraege.set(typ, eintrag);
        leiste.append(eintrag);
      }
    }

    const rasterId = `le-raster-${kennung}`;
    const rasterMuster = s('pattern', { id: rasterId, width: RASTER, height: RASTER, patternUnits: 'userSpaceOnUse' },
      s('circle', { class: 'le-rasterpunkt', cx: 0.5, cy: 0.5, r: 0.7 }));
    const vorschauEbene = s('g', { class: 'le-ebene-vorschau' });
    const leitungsEbene = s('g', { class: 'le-ebene-leitungen' });
    const knotenEbene = s('g', { class: 'le-ebene-knoten' });
    const pinMarke = s('circle', { class: 'le-pinmarke', r: 7, display: 'none' });
    const welt = s('g', { class: 'le-welt' }, leitungsEbene, knotenEbene, vorschauEbene, pinMarke);
    const svg = s('svg', { class: 'le-svg', width: 800, height: 500 },
      s('defs', null, rasterMuster),
      s('rect', { class: 'le-hintergrund', width: '100%', height: '100%', fill: `url(#${rasterId})` }),
      welt);
    const flaeche = h('div', { class: 'le-flaeche' }, svg);

    // Rückmeldung rechts: die Fläche wird schmaler, nichts wird überdeckt
    const fbZu = h('button', { type: 'button', class: 'le-fb-zu', title: 'Rückmeldung einklappen', 'aria-label': 'Rückmeldung einklappen', text: '▸' });
    const fbInhalt = h('div', { class: 'le-fb-inhalt' });
    const feedbackSpalte = (mitFeedback || nachbewertung || pruefen) ? h('div', { class: 'le-feedback', hidden: true },
      h('div', { class: 'le-fb-innen' },
        h('div', { class: 'le-fb-kopf' }, h('span', { class: 'le-fb-titel', text: pruefen ? 'Bewertung' : 'Rückmeldung' }), fbZu), fbInhalt, pk.urteil)) : null;

    const dateiWahl = mitExport ? h('input', { type: 'file', accept: '.html,.htm,.json,text/html,application/json', hidden: true, 'aria-hidden': 'true', tabindex: '-1' }) : null;
    const haupt = h('div', { class: 'le-haupt' }, leisteRahmen, flaeche, feedbackSpalte);
    const statusZeile = h('div', { class: 'le-status' });
    const wurzel = h('div', { class: 'le-wurzel' + (erstellen ? ' le-erstellen' : '') + (pruefen ? ' le-pruefen' : '') + (optionen.fuellen ? ' le-fuellen' : '') + (lesen ? ' le-lesen' : ''), tabindex: '0' },
      pk.kopf, lesenBand, erstellKopf, werkzeugleiste, erstellBand, musterBand, wiedergabeBand, haupt, statusZeile, erstellen ? ek.datei : null, dateiWahl);
    container.textContent = '';
    container.appendChild(wurzel);

    // ---------------- Zeichnen ----------------
    const signaleDerEingaenge = () => LogoSim.signale(sim.netz.eingaenge, sim.zustand.maske);

    const auswahlIds = () => (auswahl && auswahl.art === 'knoten' ? auswahl.ids : []);
    function auswahlIstKnoten(id) { return auswahlIds().includes(id); }

    /** Ids der Knoten, die die gewählte Zeile der Rückmeldung hervorhebt (leer, wenn die Lösung inzwischen geändert wurde). */
    function markierteIds() {
      const rm = seite.rueckmeldung;
      return new Set(rm && !rm.veraltet && rm.aktiv !== null ? rm.markiert : []);
    }

    /** Ids der Bausteine und Ausgänge, die laut aktuellem Bericht ständig hin- und herschalten (leer bei veraltetem Bericht). */
    function schwingendeIds() {
      const rm = seite.rueckmeldung;
      if (!rm || rm.veraltet || !rm.bericht.gueltig || !rm.bericht.schwingt) return new Set();
      const erste = rm.bericht.ergebnisse[0];
      return new Set(erste && Array.isArray(erste.schwingend) ? erste.schwingend : []);
    }

    function zeichne() {
      // Die Wegfindung läuft auch beim Verschieben jedes Mal. Nur auf einem langsamen Rechner (mehr als
      // SCHNELL_AB_MS) werden beim Verschieben bloß die betroffenen Leitungen einfach neu geführt.
      const schnell = !!(aktion && aktion.art === 'ziehen' && aktion.bewegt) && modell.routenMs > SCHNELL_AB_MS;
      const leitungen = modell.leitungen(schnell);

      const groesse = modell.ausdehnung(leitungen);
      svg.setAttribute('width', Math.ceil(groesse.x * zoom));
      svg.setAttribute('height', Math.ceil(groesse.y * zoom));
      welt.setAttribute('transform', `scale(${zoom})`);
      const rasterSchritt = (zoom >= 0.6 ? RASTER : 2 * RASTER) * zoom;
      rasterMuster.setAttribute('width', rasterSchritt);
      rasterMuster.setAttribute('height', rasterSchritt);

      // Signale für die Simulation einmal je Zeichnen
      const nachId = new Map(modell.bloecke.map((b) => [b.id, b]));
      let sigI = null;
      if (sim) sigI = signaleDerEingaenge();
      const signal = (id) => {
        if (!sim) return null;
        const b = nachId.get(id);
        if (b && b.typ === 'I') return eIndex.has(b.eingang) ? sigI[eIndex.get(b.eingang)] : 0;
        const j = sim.planIndex.get(id);
        return j === undefined ? null : sim.zustand.werte[j];
      };

      // Leitungen (unter den Bausteinen). Ein aufgenommenes Leitungsende wird nicht gezeichnet.
      const teile = [];
      const aufgenommen = aktion && aktion.art === 'verbinden' && aktion.quelle && aktion.bewegt ? aktion.ursprung : null;
      const nachQuelle = new Map();
      const trefferBreite = Math.max(10, 12 / zoom);
      for (const l of leitungen) {
        if (aufgenommen && aufgenommen.ziel === l.ziel && aufgenommen.pin === l.pin) continue;
        if (!nachQuelle.has(l.quelle)) nachQuelle.set(l.quelle, []);
        nachQuelle.get(l.quelle).push(l.weg);
        const gewaehlt = auswahl && auswahl.art === 'leitung' && auswahl.ziel === l.ziel && auswahl.pin === l.pin;
        const d = pfad(l.weg);
        teile.push(s('path', { class: 'le-leitung ' + sigKlasse(signal(l.quelle)) + (gewaehlt ? ' le-gewaehlt' : ''), d }));
        if (!sim && !lesen) {
          teile.push(s('path', {
            class: 'le-treffer', d, 'stroke-width': trefferBreite,
            'data-art': 'leitung', 'data-ziel': l.ziel, 'data-pin': l.pin,
          }));
        }
      }
      // Verbindungspunkte dort, wo sich Leitungen derselben Quelle trennen
      for (const [quelle, wege] of nachQuelle) {
        if (wege.length < 2) continue;
        for (const p of verzweigungen(wege)) {
          teile.push(s('circle', { class: 'le-punkt ' + sigKlasse(signal(quelle)), cx: p.x, cy: p.y, r: 3 }));
        }
      }
      leitungsEbene.replaceChildren(...teile);

      // Bausteine, Eingänge, Ausgänge. Signal 1 am Ausgang eines Teils = roter Rahmen (nur das).
      const markierte = markierteIds();
      const schwinger = schwingendeIds();
      const wd = sim && sim.replay;
      const letzterSchritt = !!wd && wd.schritt === wd.zustaende.length - 1;
      const knoten = [];
      for (const b of modell.bloecke) {
        const sig = signal(b.id);
        const gewaehlt = auswahlIstKnoten(b.id);
        if (b.typ === 'I') {
          const i = sim && eIndex.has(b.eingang) ? eIndex.get(b.eingang) : null;
          knoten.push(eingangFigur(b, {
            nummer: b.eingang, kopf: modell.beschriftung(b.id), titel: modell.beschriftungVoll(b.id),
            art: i !== null ? sim.netz.eingaenge[i].art : modell.einstellung(b.eingang).art,
            index: i, an: i !== null ? ((sim.zustand.maske >> i) & 1) === 1 : false,
            aus: sigKlasse(sig), rot: sig === 1, gewaehlt, markiert: markierte.has(b.id),
          }));
        } else if (b.typ === 'Q') {
          knoten.push(ausgangFigur(b, {
            nummer: b.id, kopf: modell.beschriftung(b.id), titel: modell.beschriftungVoll(b.id),
            rot: sig === 1, ein: sigKlasse(b.ein[0] ? signal(b.ein[0]) : null), aus: sigKlasse(sig), gewaehlt,
            markiert: markierte.has(b.id) ? (letzterSchritt ? 'stark' : 'normal') : '',
          }));
        } else {
          const fig = bausteinFigur(b.typ, {
            nummer: b.id, ein: b.ein.map((q) => sigKlasse(q ? signal(q) : null)), aus: sigKlasse(sig),
            negEin: b.negEin, negAus: b.negAus, ausInnen: sigKlasse(sig === null ? null : 1 - sig),
          });
          const g = s('g', {
            class: 'le-knoten le-baustein' + (sig === 1 ? ' le-rot' : '') + (gewaehlt ? ' le-gewaehlt' : ''),
            'data-art': 'knoten', 'data-id': b.id, transform: `translate(${b.x} ${b.y})`,
          });
          if (gewaehlt) {
            const f = FORMEN[b.typ];
            g.append(s('rect', { class: 'le-halo', x: -4, y: -4, width: f.w + 8, height: f.h + 8 }));
          }
          g.append(fig);
          knoten.push(g);
        }
      }
      // Von der KI neu gelegt oder verändert: blauer Rahmen, ein paar Sekunden lang
      const kiMarke = kiMarken.get(seite.id);
      if (kiMarke) {
        modell.bloecke.forEach((b, i) => {
          if (!kiMarke.has(b.id)) return;
          const k = b.typ === 'I' ? EINGANG : b.typ === 'Q' ? AUSGANG : FORMEN[b.typ];
          knoten[i].append(s('rect', { class: 'le-ki-marke', x: -7, y: -7, width: k.w + 14, height: k.h + 14, rx: 5 }));
        });
      }
      // Schwingende Teile: gestrichelter oranger Rahmen mit Hinweis, vor die Figur gesetzt
      if (schwinger.size) {
        for (const g of knoten) {
          const id = g.getAttribute('data-id');
          if (!schwinger.has(id)) continue;
          const kasten = kastenVon(modell.knoten(id).typ);
          g.classList.add('le-schwingend');
          g.prepend(s('rect', { class: 'le-schwingmarke', x: -7, y: -7, width: kasten.w + 14, height: kasten.h + 14, rx: 5 }));
          g.append(s('text', { class: 'le-schwingtext', x: kasten.w / 2, y: kasten.h + 22, 'text-anchor': 'middle', text: 'schwingt' }));
        }
      }
      knotenEbene.replaceChildren(...knoten);

      zeichneVorschau();
      aktualisiereAnzeige();
    }

    /** Vorschaulinie beim Verbinden, Auswahlrahmen und hervorgehobener Zielpin (billig, ohne alles neu zu zeichnen). */
    function zeichneVorschau() {
      const teile = [];
      if (aktion && aktion.art === 'verbinden') {
        // Von einem aufgenommenen Leitungsende aus läuft die Vorschau vom Ausgang der Quelle.
        const start = aktion.quelle ? modell.geometrie(aktion.quelle).aus : aktion.von.punkt;
        if (!aktion.quelle || aktion.bewegt) {
          const ende = aktion.ziel ? aktion.ziel.punkt : { x: aktion.x, y: aktion.y };
          const loescht = aktion.quelle && !aktion.ziel && aktion.leer;
          teile.push(s('path', { class: 'le-vorschau' + (loescht ? ' le-vorschau-loeschen' : ''), d: pfad(einfacherWeg(start, ende)) }));
          if (aktion.ziel) teile.push(s('circle', { class: 'le-ziel', cx: ende.x, cy: ende.y, r: 8 }));
        }
      } else if (aktion && aktion.art === 'rahmen' && aktion.bewegt) {
        teile.push(s('rect', {
          class: 'le-rahmen', x: Math.min(aktion.x0, aktion.x1), y: Math.min(aktion.y0, aktion.y1),
          width: Math.abs(aktion.x1 - aktion.x0), height: Math.abs(aktion.y1 - aktion.y0),
        }));
      }
      vorschauEbene.replaceChildren(...teile);
    }

    function auswahlLoeschbar() {
      if (!auswahl) return false;
      if (auswahl.art === 'leitung') return true;
      return auswahl.ids.some((id) => modell.knoten(id));
    }

    const istMuster = () => seite.id === 'muster';
    const musterVeraendert = () => istMuster() && satz.veraendert(seite);

    /** Knöpfe, Hinweiszeile und Schwingen-Anzeige dem Zustand anpassen. */
    function aktualisiereAnzeige() {
      const laeuft = !!sim;
      const wd = sim && sim.replay;
      knoepfe.rueckgaengig.disabled = laeuft || !modell.kannRueckgaengig();
      knoepfe.wiederholen.disabled = laeuft || !modell.kannWiederholen();
      knoepfe.loeschen.disabled = laeuft || !auswahlLoeschbar();
      knoepfe.kleiner.disabled = zoom <= ZOOM_MIN + 1e-6;
      knoepfe.groesser.disabled = zoom >= ZOOM_MAX - 1e-6;
      knoepfe.stufe.textContent = Math.round(zoom * 100) + ' %';
      knoepfe.simulation.textContent = laeuft ? 'Simulation beenden' : 'Simulation starten';
      knoepfe.simulation.classList.toggle('le-laeuft', laeuft);
      knoepfe.zuruecksetzen.hidden = !laeuft || !!wd;
      if (knoepfe.pruefen) knoepfe.pruefen.disabled = laeuft;
      wurzel.classList.toggle('le-lesen', lesen);
      lesenBand.hidden = !lesen;
      dateiKnopf.hidden = !dateiEintraege().length;
      debugKnopf.hidden = !debugKnopfSichtbar({ erstellen, pruefen, nachbewertung, lesen });
      wurzel.classList.toggle('le-simulation', laeuft);
      wurzel.classList.toggle('le-platzieren', !!platzTyp);
      wurzel.classList.toggle('le-seite-muster', istMuster());
      const schwingt = laeuft && !sim.zustand.stabil;
      schwingtHinweis.hidden = !schwingt;
      wurzel.classList.toggle('le-schwingt', schwingt);
      statusZeile.classList.toggle('le-status-fehler', schwingt || (!!meldung && meldungFehler));
      statusZeile.classList.toggle('le-status-hinweis', !!meldung && !schwingt && !meldungFehler);
      for (const [typ, eintrag] of leistenEintraege) eintrag.classList.toggle('le-aktiv', typ === platzTyp);
      leistenEintraege.get('I').classList.toggle('le-erschoepft', !modell.freierEingang());
      leistenEintraege.get('Q').classList.toggle('le-erschoepft', !modell.freierAusgang());

      // Seitenumschalter und Band der Musterlösung
      if (knoepfe.muster) {
        knoepfe.muster.classList.toggle('le-aktiv', istMuster());
        knoepfe.muster.setAttribute('aria-pressed', istMuster() ? 'true' : 'false');
        const veraendert = musterVeraendert();
        musterBand.hidden = !istMuster();
        musterText.textContent = veraendert ? 'Musterlösung – verändert' : 'Musterlösung – Original';
        musterBand.classList.toggle('le-veraendert', veraendert);
        knoepfe.musterZurueck.hidden = !veraendert || lesen;
        knoepfe.musterZurueck.disabled = laeuft;
      }

      // Erstellmodus: bearbeitete Seite, Übernehmen, Stand und Meldung im Kopfbereich
      if (erstellen) {
        const muster = istMuster();
        wurzel.classList.toggle('le-seite-ausgang', !muster);
        for (const [knopf, an] of [[knoepfe.seiteAusgang, !muster], [knoepfe.seiteMuster, muster]]) {
          knopf.classList.toggle('le-aktiv', an);
          knopf.setAttribute('aria-pressed', an ? 'true' : 'false');
        }
        erstellBand.classList.toggle('le-erstellband-muster', muster);
        erstellBandName.textContent = muster ? 'Du bearbeitest: Musterlösung' : 'Du bearbeitest: Ausgangsstellung';
        erstellBandText.textContent = muster ? 'So soll die Schaltung am Ende aussehen.' : 'Damit beginnen die Schüler (leer oder vorbereitet).';
        knoepfe.uebernehmeAM.disabled = laeuft;
        knoepfe.uebernehmeMA.disabled = laeuft;
        ek.stand.hidden = !veraendert();
        if (ek.fertig) ek.fertig.disabled = anKiLaeuft;
        ek.meldung.textContent = kopfMeldung;
        ek.meldung.hidden = !kopfMeldung;
        ek.meldung.classList.toggle('le-ek-fehler', kopfFehler);
      }

      // Ablaufwiedergabe
      wiedergabeBand.hidden = !wd;
      if (wd) {
        const letzter = wd.zustaende.length - 1;
        wdTitel.textContent = 'Ablauf zur verletzten Anforderung: ' + wd.text;
        wdSchritt.textContent = `Schritt ${wd.schritt} von ${letzter}`;
        wdText.textContent = wd.gegenbeispiel[wd.schritt] || '';
        knoepfe.zurueck.disabled = wd.schritt <= 0;
        knoepfe.weiter.disabled = wd.schritt >= letzter;
      }

      let text;
      if (meldung) {
        text = meldung;
      } else if (schwingt) {
        text = wd
          ? 'Die Schaltung schwingt: Hier endet der Ablauf.'
          : 'Die Schaltung schwingt: Die Simulation ist angehalten, bis ein Eingang wieder wechselt.';
      } else if (wd) {
        text = 'Mit „Zurück“ und „Weiter“ durch den Ablauf gehen. Rote Rahmen und Leitungen haben Signal 1; die gelb-orange markierten Ein- und Ausgänge kommen in der Anforderung vor.';
      } else if (laeuft) {
        text = 'Taster mit gedrückter Maustaste betätigen (beim Loslassen springen sie zurück), Schalter anklicken. Rote Rahmen und Leitungen haben Signal 1.';
      } else if (pruefen && lesen) {
        text = seite.id === 'muster'
          ? 'Die Musterlösung zum Vergleich: nur Ansicht und Simulation. Mit ▶ (oder Bild ab) geht es zur ersten Lösung.'
          : 'Probelösung: nur Ansicht und Simulation. Rechts steht, wie sie bewertet wird; darunter das Urteil. Ein Klick auf eine verletzte Anforderung zeigt den Ablauf.';
      } else if (pruefen && !platzTyp) {
        text = 'Eigene Lösung: Bausteine aus der Leiste auf die Fläche ziehen und verbinden. Die Bewertung rechts folgt jeder Änderung; Strg+Z macht rückgängig.';
      } else if (lesen) {
        text = 'Nur Ansicht: Die Schaltung lässt sich nicht mehr ändern. Ziehen mit der Maus verschiebt die Ansicht, Strg+Mausrad zoomt, „Simulation starten“ probiert die Schaltung aus.';
      } else if (platzTyp) {
        text = `${TYPNAMEN[platzTyp]} platzieren: auf die Arbeitsfläche klicken (Esc bricht ab).`;
      } else if (erstellen) {
        text = 'Bausteine, Ein- und Ausgänge aus der Leiste auf die Fläche ziehen. Ein- und Ausgänge festlegen: Doppelklick (oder Rechtsklick → Eigenschaften) für Nummer, Name, Beschreibung und Schaltverhalten. '
          + 'Verbinden: vom Ausgang (rechts) zu einem Eingang (links) ziehen oder umgekehrt. Doppelklick auf einen Pin negiert ihn. Entf löscht die Auswahl, Strg+Z macht rückgängig.';
      } else {
        text = 'Bausteine, Ein- und Ausgänge aus der Leiste auf die Fläche ziehen. Verbinden: vom Ausgang (rechts) zu einem Eingang (links) ziehen oder umgekehrt. '
          + 'Ein Leitungsende am Eingang lässt sich umhängen oder ins Leere ziehen (löscht). Doppelklick auf einen Pin negiert ihn. '
          + 'Doppelklick auf einen Ein- oder Ausgang öffnet Nummer, Name, Beschreibung und Schaltverhalten. '
          + 'Rechtsklick öffnet ein Menü (Eigenschaften, Hilfe, Löschen). Rahmen aufziehen oder Umschalt+Klick wählt mehrere Teile, Entf löscht, Strg+Mausrad zoomt.';
      }
      statusZeile.textContent = text;
      if (pruefen) aktualisiereKopf();
    }

    // ---------------- Änderungen melden ----------------
    function pruefeAuswahl() {
      if (!auswahl) return;
      if (auswahl.art === 'knoten') {
        const ids = auswahl.ids.filter((id) => modell.geometrie(id));
        auswahl = ids.length ? { art: 'knoten', ids } : null;
      } else if (auswahl.art === 'leitung' && !modell.quelleVon(auswahl.ziel, auswahl.pin)) auswahl = null;
    }

    /** Nach jeder Änderung der Schaltung: neu zeichnen, Rückmeldung als veraltet kennzeichnen, beiAenderung aufrufen. */
    function geaendert() {
      meldung = '';
      pruefeAuswahl();
      // Im Erstellmodus gelten Ein- und Ausgänge für beide Seiten: Die Rückmeldung der anderen Seite kann auch veralten.
      for (const x of erstellen ? seiten : [seite]) {
        const rm = x.rueckmeldung;
        if (rm) {
          rm.veraltet = !!rm.rechnet || rm.schluessel !== x.modell.pruefSchluessel();
          if (rm.veraltet) { rm.aktiv = null; rm.markiert = []; }
        }
      }
      if (erstellen) { kopfMeldung = ''; kopfFehler = false; }
      zeichne();
      if (pruefen) nachAenderung();
      zeichneRueckmeldung();
      if (typeof optionen.beiAenderung === 'function') {
        try { optionen.beiAenderung(editor, seite.id); } catch (fehler) { console.error('LogoEditor: beiAenderung', fehler); }
      }
    }

    // ---------------- Kontextmenü ----------------
    /** Schließt das Menü; mit `fokus` geht der Fokus zurück auf den Knopf, der es geöffnet hat. */
    function schliesseMenue(fokus) {
      if (!menue) return;
      const { anker } = menue;
      document.removeEventListener('pointerdown', menue.ausserhalb, true);
      menue.element.remove();
      menue = null;
      if (anker) {
        anker.setAttribute('aria-expanded', 'false');
        anker.removeAttribute('aria-controls');
        if (fokus) anker.focus({ preventScroll: true });
      }
    }

    /**
     * Ein Menü mit seinen Einträgen. Eintrag: { text, tu, kuerzel?, titel?, aus?, grund?, unter? } oder { trenner: true }.
     * `aus` macht den Eintrag ausgegraut (er bleibt mit der Tastatur erreichbar, damit der `grund` vorgelesen wird);
     * `unter` ist eine Liste von Einträgen für ein Untermenü.
     */
    function baueMenue(eintraege, uebermenue) {
      const element = h('div', { class: 'le-menue' + (uebermenue ? ' le-untermenue' : ''), role: 'menu', tabindex: '-1' });
      let unter = null;       // das offene Untermenü { knopf, element }
      const schliesseUnter = () => {
        if (!unter) return;
        unter.knopf.setAttribute('aria-expanded', 'false');
        unter.element.remove();
        unter = null;
      };
      const oeffneUnter = (knopf, liste, mitFokus) => {
        schliesseUnter();
        const u = baueMenue(liste, { element, knopf });
        element.append(u);
        u.style.top = knopf.offsetTop + 'px';
        // Passt das Untermenü rechts nicht mehr in den Editor, steht es links vom Menü.
        if (u.getBoundingClientRect().right > wurzel.getBoundingClientRect().right) u.classList.add('le-links');
        knopf.setAttribute('aria-expanded', 'true');
        unter = { knopf, element: u };
        if (mitFokus) u.querySelector('.le-menue-eintrag').focus({ preventScroll: true });
      };
      for (const e of eintraege) {
        if (e.trenner) { element.append(h('div', { class: 'le-menue-trenner', role: 'separator' })); continue; }
        const attribute = { type: 'button', class: 'le-menue-eintrag' + (e.aus ? ' le-aus' : ''), role: 'menuitem' };
        if (e.aus) attribute['aria-disabled'] = 'true';
        if (e.grund || e.titel) attribute.title = e.aus && e.grund ? e.grund : (e.titel || '');
        if (e.unter) { attribute['aria-haspopup'] = 'menu'; attribute['aria-expanded'] = 'false'; }
        const zeile = h('span', { class: 'le-menue-zeile' }, h('span', { class: 'le-menue-text', text: e.text }),
          e.kuerzel ? h('span', { class: 'le-menue-kuerzel', text: e.kuerzel }) : null,
          e.unter ? h('span', { class: 'le-menue-pfeil', 'aria-hidden': 'true', text: '▸' }) : null);
        const knopf = h('button', attribute, zeile, e.aus && e.grund ? h('span', { class: 'le-menue-grund', text: e.grund }) : null);
        knopf.addEventListener('click', () => {
          if (e.aus) return;
          if (e.unter) { if (unter && unter.knopf === knopf) schliesseUnter(); else oeffneUnter(knopf, e.unter, true); return; }
          schliesseMenue(true);
          e.tu();
        });
        element.append(knopf);
      }
      element.addEventListener('keydown', (ev) => {
        const liste = [...element.children].filter((k) => k.classList.contains('le-menue-eintrag'));
        const i = liste.indexOf(document.activeElement);
        const geh = (j) => { ev.preventDefault(); ev.stopPropagation(); liste[(j + liste.length) % liste.length].focus({ preventScroll: true }); };
        if (ev.key === 'ArrowDown') geh(i + 1);
        else if (ev.key === 'ArrowUp') geh(i < 0 ? -1 : i - 1);
        else if (ev.key === 'Home') geh(0);
        else if (ev.key === 'End') geh(-1);
        else if (ev.key === 'ArrowRight' && i >= 0 && eintraege.filter((e) => !e.trenner)[i].unter) {
          ev.preventDefault(); ev.stopPropagation();
          oeffneUnter(liste[i], eintraege.filter((e) => !e.trenner)[i].unter, true);
        } else if ((ev.key === 'ArrowLeft' || ev.key === 'Escape') && uebermenue) {
          ev.preventDefault(); ev.stopPropagation();
          uebermenue.knopf.focus({ preventScroll: true });
          uebermenue.element.dispatchEvent(new global.CustomEvent('le-unter-zu'));
        } else if (ev.key === 'Tab') {
          schliesseMenue(true);
        }
      });
      element.addEventListener('le-unter-zu', (ev) => { ev.stopPropagation(); schliesseUnter(); });
      return element;
    }

    /**
     * Öffnet ein Menü: an der Mausposition von `e` (Kontextmenü) oder, mit `anker`, unter dem Knopf.
     * Eintraege: siehe baueMenue; ein Eintrag der Form [Text, Funktion] genügt für einfache Menüs.
     */
    function oeffneMenue(e, eintraege, anker) {
      schliesseMenue();
      const element = baueMenue(eintraege.map((x) => (Array.isArray(x) ? { text: x[0], tu: x[1] } : x)), null);
      element.id = `le-menue-${kennung}`;
      wurzel.append(element);
      const r = wurzel.getBoundingClientRect();
      const von = anker ? anker.getBoundingClientRect() : null;
      const x = von ? von.left - r.left : e.clientX - r.left;
      const y = von ? von.bottom - r.top : e.clientY - r.top;
      element.style.left = Math.max(0, Math.min(x, wurzel.clientWidth - element.offsetWidth - 4)) + 'px';
      element.style.top = Math.max(0, Math.min(y, wurzel.clientHeight - element.offsetHeight - 4)) + 'px';
      const ausserhalb = (ev) => { if (!element.contains(ev.target) && !(anker && anker.contains(ev.target))) schliesseMenue(); };
      document.addEventListener('pointerdown', ausserhalb, true);
      menue = { element, ausserhalb, anker: anker || null };
      if (anker) { anker.setAttribute('aria-expanded', 'true'); anker.setAttribute('aria-controls', element.id); }
      element.querySelector('.le-menue-eintrag').focus({ preventScroll: true });
    }

    /** Rechtsklick auf der Fläche (nur im Bearbeitungsmodus): Menü je nach Ziel. */
    function kontextmenue(e) {
      e.preventDefault();                      // auf der Fläche nie das Menü des Browsers
      schliesseMenue();
      if (lesen || sim || aktion || dialog) return;
      meldung = '';
      const p = punkt(e);
      const knotenId = modell.knotenBei(p.x, p.y);
      let eintraege = null;
      if (knotenId) {
        const ids = auswahlIds();
        if (ids.length > 1 && ids.includes(knotenId)) {
          eintraege = [['Löschen', loescheAuswahl]];
        } else {
          waehleKnoten([knotenId]);
          const typ = modell.knoten(knotenId).typ;
          eintraege = [['Hilfe', () => zeigeHilfe(typ)], ['Löschen', loescheAuswahl]];
          if (typ === 'I' || typ === 'Q') eintraege.unshift(['Eigenschaften', () => oeffneEigenschaften(knotenId)]);
        }
      } else {
        const ziel = e.target.closest ? e.target.closest('[data-art="leitung"]') : null;
        if (ziel) {
          auswahl = { art: 'leitung', ziel: ziel.getAttribute('data-ziel'), pin: Number(ziel.getAttribute('data-pin')) };
          eintraege = [['Löschen', loescheAuswahl]];
        }
      }
      zeichne();
      if (eintraege) oeffneMenue(e, eintraege);
    }

    // ---------------- Fenster (Hilfe, Eigenschaften) ----------------
    function schliesseDialog() {
      if (!dialog) return;
      dialog.huelle.remove();
      dialog = null;
      wurzel.focus({ preventScroll: true });
    }

    /** Öffnet ein Fenster über dem Editor. Schließen: Knopf, Esc oder Klick neben das Fenster. Gibt das Element zurück, das den Fokus bekommen soll. */
    function oeffneDialog(titel, inhalt, breit) {
      schliesseDialog();
      schliesseMenue();
      const zu = h('button', { type: 'button', class: 'le-dialog-zu', 'aria-label': 'Schließen', title: 'Schließen (Esc)', text: '×' });
      zu.addEventListener('click', schliesseDialog);
      const kasten = h('div', { class: 'le-dialog' + (breit ? ' le-dialog-breit' : ''), role: 'dialog', 'aria-modal': 'true', 'aria-label': titel, tabindex: '-1' },
        h('div', { class: 'le-dialog-kopf' }, h('h2', { class: 'le-dialog-titel', text: titel }), zu), inhalt);
      const huelle = h('div', { class: 'le-dialog-huelle' }, kasten);
      huelle.addEventListener('pointerdown', (ev) => { if (ev.target === huelle) schliesseDialog(); });
      wurzel.append(huelle);
      dialog = { huelle };
      return zu;
    }

    /** Hilfe zu einem Baustein, Eingang oder Ausgang aus window.LOGO_HILFE (editor/hilfe.js). */
    function zeigeHilfe(typ) {
      const hilfe = (global.LOGO_HILFE || {})[typ];
      const inhalt = h('div', { class: 'le-dialog-inhalt' });
      if (!hilfe) {
        inhalt.append(h('p', { text: 'Für diesen Baustein gibt es keinen Hilfetext.' }));
      } else {
        inhalt.append(h('p', { class: 'le-hilfe-kurz', text: hilfe.kurz }));
        if (hilfe.anschluesse && hilfe.anschluesse.length) {
          inhalt.append(h('table', { class: 'le-hilfe-tabelle' },
            h('thead', null, h('tr', null, h('th', { text: 'Anschluss' }), h('th', { text: 'Bedeutung' }))),
            h('tbody', null, ...hilfe.anschluesse.map(([a, b]) => h('tr', null, h('td', { text: a }), h('td', { text: b }))))));
        }
        if (hilfe.zeitdiagramm) {
          inhalt.append(h('h3', { class: 'le-hilfe-unter', text: 'Zeitdiagramm' }), h('div', { class: 'le-zd-rahmen' }, zeitdiagrammSvg(hilfe.zeitdiagramm)));
          if (hilfe.zeitdiagramm_text) inhalt.append(h('p', { class: 'le-hilfe-zd-text', text: hilfe.zeitdiagramm_text }));
        }
      }
      oeffneDialog(hilfe ? hilfe.titel : 'Hilfe', inhalt, true).focus({ preventScroll: true });
    }

    /**
     * Eigenschaften eines Eingangs oder Ausgangs: Nummer (zur Wahl stehen die eigene und die freien), Name,
     * Beschreibung und (Eingang) Schaltverhalten. Im Erstellmodus gehören sie zur Nummer und sind für die Aufgabe
     * verbindlich (beide Seiten teilen sie). Bei Lernenden gehören sie zum Teil: Es behält sie bei einer neuen Nummer,
     * und sie wirken nur in der eigenen Ansicht und Simulation, nicht in der Bewertung.
     */
    function oeffneEigenschaften(id) {
      const b = modell.knoten(id);
      if (!b || (b.typ !== 'I' && b.typ !== 'Q')) return;
      const istEingang = b.typ === 'I';
      const feld = (name) => `le-f-${kennung}-${name}`;
      // Im Erstellmodus zeigt die Auswahl zur Nummer auch den Namen („I1 · S1“).
      const nummerText = (n) => { const e = erstellen && modell.einstellung(n); return e && e.name ? `${n} · ${e.name}` : n; };
      const wahlNummer = h('select', { class: 'le-feld', id: feld('nummer') }, ...modell.freieNummern(id).map((n) => h('option', { value: n, text: nummerText(n) })));
      wahlNummer.value = modell.nummerVon(id);
      const feldName = h('input', {
        class: 'le-feld', id: feld('name'), type: 'text', maxlength: 40, autocomplete: 'off', spellcheck: 'false',
        placeholder: istEingang ? 'z. B. S1' : 'z. B. M1',
      });
      const feldText = h('input', { class: 'le-feld', id: feld('text'), type: 'text', maxlength: 80, autocomplete: 'off', spellcheck: 'false', placeholder: istEingang ? 'z. B. Mühle Ein' : 'z. B. Mühle' });
      // Schaltverhalten als Optionsfelder (eine Gruppe, Pfeiltasten wechseln, Klick auf die Beschriftung wählt)
      const artRadios = istEingang
        ? Object.keys(ARTTEXT).map((a) => h('input', { type: 'radio', name: feld('art'), id: feld('art-' + a), value: a }))
        : [];
      const wahlArt = istEingang
        ? h('fieldset', { class: 'le-radiogruppe' }, h('legend', { class: 'le-radio-titel', text: 'Schaltverhalten' }),
          ...artRadios.map((r) => h('label', { class: 'le-radio', for: r.id }, r, h('span', { text: ARTTEXT[r.value] }))))
        : null;
      const artWert = () => { const r = artRadios.find((x) => x.checked); return r ? r.value : ART_VORGABE; };
      const setzeArt = (a) => { for (const r of artRadios) r.checked = r.value === (a || ART_VORGABE); };
      // Die Felder zeigen zuerst das, was zum Teil gilt. Im Erstellmodus gehören sie zur Nummer: Beim Wechsel der Nummer
      // zeigt das Fenster deren Werte, doch eine Nummer ohne Definition behält die eingetragenen (Umnummerieren).
      // Bei Lernenden behält das Teil seine Einstellungen, auch wenn die Nummer wechselt.
      const fuelle = (zwingend) => {
        const nr = wahlNummer.value;
        if (!zwingend && (!erstellen || !entwurf.istDefiniert(nr))) return;
        const e = modell.einstellung(nr);
        feldName.value = e.name;
        feldText.value = e.text;
        if (wahlArt) setzeArt(e.art);
      };
      fuelle(true);
      wahlNummer.addEventListener('change', () => { fuelle(false); zeigeAngabe(); });
      const angabe = h('p', { class: 'le-form-hinweis' });
      // Bei Lernenden: ob und was die Aufgabe zu der gewählten Nummer sagt (die Bewertung richtet sich danach).
      function zeigeAngabe() {
        if (erstellen) return;
        const nr = wahlNummer.value;
        if (!modell.daten.has(nr)) {
          angabe.textContent = istEingang
            ? `In der Aufgabe gibt es keinen Eingang ${nr}. In der Simulation lässt er sich betätigen, die Bewertung betätigt ihn nie.`
            : `In der Aufgabe gibt es keinen Ausgang ${nr}. Die Bewertung beachtet ihn nicht.`;
        } else {
          angabe.textContent = istEingang
            ? 'Die Bewertung benutzt das Schaltverhalten der Aufgabe, nicht das hier eingestellte; Namen und Beschreibung sind nur für dich.'
            : 'Name und Beschreibung sind nur für dich; die Bewertung richtet sich nach der Nummer.';
        }
      }
      zeigeAngabe();
      const zeile = (beschriftung, element, name) => h('div', { class: 'le-formzeile' }, h('label', { for: feld(name), text: beschriftung }), element);
      const abbrechen = h('button', { type: 'button', class: 'le-knopf', text: 'Abbrechen' });
      abbrechen.addEventListener('click', schliesseDialog);
      const hinweis = erstellen
        ? 'Diese Angaben sind für die Aufgabe verbindlich und gelten für alle Teile mit dieser Nummer, auf beiden Seiten. Strg+Z nimmt sie nicht zurück; eine geänderte Nummer schon.'
        : 'Jede Nummer liegt nur einmal auf der Fläche. Wählst du eine andere Nummer, behält das Teil seine Einstellungen.';
      const form = h('form', { class: 'le-form' },
        zeile(istEingang ? 'Eingangsnummer' : 'Ausgangsnummer', wahlNummer, 'nummer'),
        zeile(erstellen ? 'Name / Gerät' : 'Name', feldName, 'name'),
        zeile('Beschreibung', feldText, 'text'),
        wahlArt,
        erstellen ? null : angabe,
        h('p', { class: 'le-form-hinweis', text: hinweis }),
        h('div', { class: 'le-form-knoepfe' }, h('button', { type: 'submit', class: 'le-knopf le-knopf-ok', text: 'OK' }), abbrechen));
      form.addEventListener('submit', (ev) => {
        ev.preventDefault();
        const vorher = modell.merke();
        const neu = modell.aendereEigenschaften(id, {
          nummer: wahlNummer.value, name: feldName.value.trim(), text: feldText.value.trim(), art: wahlArt ? artWert() : undefined,
        });
        schliesseDialog();
        if (neu === null) return;
        waehleKnoten([neu]);
        // Im Erstellmodus stehen Name und Schaltverhalten nicht in der Seite: Auch ohne neue Momentaufnahme hat sich etwas geändert.
        if (erstellen || vorher !== modell.merke()) geaendert(); else zeichne();
      });
      oeffneDialog(istEingang ? 'Eigenschaften – Eingang' : 'Eigenschaften – Ausgang', form, false);
      feldName.focus({ preventScroll: true });
      feldName.select();
    }

    // ---------------- Rückmeldung (Lösung prüfen) ----------------
    /**
     * Prüft die angezeigte Seite mit dem JS-Prüfkern (immer mit dem Schaltverhalten der Aufgabe) und öffnet die Rückmeldung.
     * Die Punkte stehen sofort da. Die Suche nach dem Einzelfehler dauert bei einer großen Aufgabe Sekunden: Ist sie nach
     * 100 ms nicht fertig, läuft sie in Stücken weiter, damit der Editor bedienbar bleibt, und der Kasten „Nur ein Fehler“
     * kommt nach, wenn sie eine Korrektur findet. Eine Änderung der Schaltung oder eine neue Prüfung beendet sie.
     */
    function pruefeLoesung() {
      if (!kannPruefen() || sim) return null;
      const s = seite;
      const schaltung = modell.schaltung();
      const schluessel = modell.pruefSchluessel();
      const meins = (s.pruefLauf = (s.pruefLauf || 0) + 1);
      const berichtMit = (hinweis) => {
        try {
          return global.LogoPruef.bericht(aufgabe, schaltung, daten, hinweis, true);
        } catch (fehler) {
          return { gueltig: false, fehler: [fehler.message], ergebnisse: [], punkte: 0, hoechstpunkte: 0 };
        }
      };
      let daten;
      let such = null;
      let fertig = true;
      try {
        daten = global.LogoPruef.aufgabeDaten(aufgabe);
        const netz = LogoSim.uebersetze(aufgabe, schaltung, true);
        if (!netz.fehler.length) {
          such = global.LogoPruef.sucher(daten, LogoSim.antwortAusNetz(netz));
          fertig = such.weiter(100);
        }
      } catch (fehler) {
        // Was hier scheitert, meldet berichtMit gleich als ungültige Schaltung; gesucht wird dann nicht.
        such = null;
        fertig = true;
      }
      const rm = { bericht: berichtMit(fertig && such ? such.hinweis() : null), schluessel, veraltet: false, aktiv: null, markiert: [] };
      s.rueckmeldung = rm;
      rueckmeldungZu = false;
      meldung = '';
      zeichne();
      zeichneRueckmeldung();
      // Die Leiste hat die Fläche schmaler gemacht: Passt die Schaltung nicht mehr in die Breite, wird verkleinert.
      if (flaeche.scrollWidth > flaeche.clientWidth + 1) einpassen(true);
      const gilt = () => !abgebaut && s.pruefLauf === meins && s.rueckmeldung === rm && !rm.veraltet;
      const takt = () => {
        if (!gilt()) return;
        if (!such.weiter(25)) { global.setTimeout(takt, 0); return; }
        if (such.hinweis() === null) return;
        rm.bericht = berichtMit(such.hinweis());
        if (seite === s) zeichneRueckmeldung();
      };
      if (!fertig) global.setTimeout(takt, 0);
      return rm.bericht;
    }

    const ZEICHEN = { ok: '✓', falsch: '✗', offen: '○' };

    function zeichneRueckmeldung() {
      if (!feedbackSpalte) return;
      const rm = seite.rueckmeldung;
      feedbackSpalte.hidden = !rm;
      if (!rm) return;
      feedbackSpalte.classList.toggle('le-zu', rueckmeldungZu);
      fbZu.textContent = rueckmeldungZu ? '◂' : '▸';
      fbZu.title = rueckmeldungZu ? 'Rückmeldung ausklappen' : 'Rückmeldung einklappen';
      fbZu.setAttribute('aria-label', fbZu.title);
      const b = rm.bericht;
      const teile = [];
      if (!b) { fbInhalt.replaceChildren(h('div', { class: 'le-fb-veraltet', role: 'status', text: 'Wird bewertet …' })); return; }
      if (rm.veraltet) teile.push(h('div', { class: 'le-fb-veraltet', role: 'status', text: rm.rechnet ? 'Wird bewertet …' : 'Lösung geändert – neu prüfen' }));
      if (!b.gueltig) {
        teile.push(h('div', { class: 'le-fb-fehler', text: 'Die Lösung kann nicht geprüft werden: ' + b.fehler.join(' ') }));
      } else {
        const an = rueckmeldungAnzeige(b);
        if (an.schwingt) {
          // Keine Punkte, keine Zeilen: nur die Meldung und der Weg zum Ablauf
          teile.push(h('div', { class: 'le-fb-schwingt', role: 'alert' },
            h('strong', { class: 'le-fb-schwingt-kopf', text: 'Die Schaltung schwingt' }),
            h('span', { class: 'le-fb-schwingt-text', text: an.schwingt.text }),
            h('button', { type: 'button', class: 'le-fb-ablauf', 'data-ablauf': '0', disabled: rm.veraltet, title: 'Zeigt Schritt für Schritt, wie die Schaltung zu schwingen beginnt', text: 'Ablauf zeigen' })));
          fbInhalt.replaceChildren(...teile);
          return;
        }
        teile.push(h('div', { class: 'le-fb-summe' }, h('span', { class: 'le-fb-punkte', text: an.summe })));
        if (an.korrektur) {
          // Einzelfehler: die Stelle, die Punkte bleiben die der abgegebenen Schaltung
          teile.push(h('div', { class: 'le-fb-korrektur' },
            h('strong', { text: an.korrektur.titel }),
            h('p', { text: an.korrektur.text }),
            h('p', { text: an.korrektur.erklaerung })));
        }
        const liste = h('ul', { class: 'le-fb-liste' });
        an.zeilen.forEach(({ k, r, art, text, grund, grundK }) => {
          const klickbar = art === 'falsch' && !rm.veraltet;
          const inhalt = [
            h('span', { class: 'le-fb-zeichen', 'aria-hidden': 'true', text: ZEICHEN[art] }),
            h('span', { class: 'le-fb-zeilentext' },
              h('span', { class: 'le-fb-text', text }),
              art === 'offen' && grundK === null ? h('span', { class: 'le-fb-grund', text: grund }) : null,
              art === 'offen' && grundK !== null ? h('button', { type: 'button', class: 'le-fb-grund le-fb-grundlink', 'data-grund': grundK, title: 'Zur genannten Anforderung springen', text: grund }) : null,
              art === 'falsch' && klickbar ? h('span', { class: 'le-fb-grund', text: r.ablauf ? 'Klicken zeigt Fehler und Ablauf' : 'Klicken zeigt die beteiligten Teile' }) : null),
            r.punkte > 0 ? h('span', { class: 'le-fb-pkt', text: `${r.erreicht}/${r.punkte}` }) : null,
          ];
          const klasse = `le-fb-zeile le-fb-${art}` + (rm.aktiv === k && !rm.veraltet ? ' le-fb-aktiv' : '') + (rm.veraltet ? ' le-fb-alt' : '');
          const status = { ok: 'erfüllt', falsch: 'verletzt', offen: 'erfüllt, aber nicht angerechnet' }[art];
          const zeile = klickbar
            ? h('button', { type: 'button', class: klasse, 'data-zeile': k, 'aria-label': `${status}: ${text}` }, ...inhalt)
            : h('div', { class: klasse, role: 'group', 'aria-label': `${status}: ${text}` }, ...inhalt);
          liste.append(h('li', { 'data-k': k }, zeile));
        });
        teile.push(liste);
      }
      fbInhalt.replaceChildren(...teile);
    }

    /** Klick auf eine verletzte Anforderung: Ein- und Ausgänge der Anforderung hervorheben, Ablauf zeigen. */
    function waehleRueckmeldungszeile(k) {
      const rm = seite.rueckmeldung;
      if (!rm || rm.veraltet || !rm.bericht.gueltig) return;
      const r = rm.bericht.ergebnisse[k];
      if (!r || r.erfuellt) return;
      const anf = k === 0 ? null : aufgabe.anforderungen[k - 1];
      let beteiligte = [];
      try { beteiligte = anf ? modell.beteiligte(anf.ausdruck) : []; } catch (_) { /* fehlerhafter Ausdruck: dann nichts hervorheben */ }
      rm.aktiv = k;
      rm.markiert = beteiligte;
      if (r.ablauf) {
        starteWiedergabe({
          zeile: k, text: r.text, start: r.start, ablauf: r.ablauf, gegenbeispiel: r.gegenbeispiel || [],
        });
      } else {
        zeichne();
        zeichneRueckmeldung();
      }
    }

    /** Klick auf den Grund einer nicht angerechneten Zeile: zur genannten Anforderung scrollen und sie kurz hervorheben. */
    function zeigeZeile(k) {
      const li = fbInhalt.querySelector(`li[data-k="${k}"]`);
      if (!li) return;
      li.scrollIntoView({ block: 'nearest' });
      li.classList.add('le-fb-blitz');
      global.setTimeout(() => li.classList.remove('le-fb-blitz'), 1600);
    }

    fbInhalt.addEventListener('click', (e) => {
      const ablauf = e.target.closest ? e.target.closest('[data-ablauf]') : null;
      if (ablauf) { waehleRueckmeldungszeile(Number(ablauf.getAttribute('data-ablauf'))); return; }
      const grund = e.target.closest ? e.target.closest('[data-grund]') : null;
      if (grund) { zeigeZeile(Number(grund.getAttribute('data-grund'))); return; }
      const zeile = e.target.closest ? e.target.closest('[data-zeile]') : null;
      if (zeile) waehleRueckmeldungszeile(Number(zeile.getAttribute('data-zeile')));
    });
    fbZu.addEventListener('click', () => { rueckmeldungZu = !rueckmeldungZu; zeichneRueckmeldung(); });
    if (knoepfe.pruefen) knoepfe.pruefen.addEventListener('click', pruefeLoesung);

    // ---------------- Seiten wechseln ----------------
    function wechsleSeite(id) {
      const neu = satz.finde(id);
      if (!neu) throw new Error(`Unbekannte Seite „${id}“ (${seiten.map((x) => x.id).join(', ')}).`);
      if (neu === seite) return;
      schliesseMenue();
      schliesseDialog();
      setzeModus('bearbeiten');
      seite.zoom = zoom;
      seite.scroll = { x: flaeche.scrollLeft, y: flaeche.scrollTop };
      satz.wechsle(id);
      seite = satz.aktuell;
      modell = seite.modell;
      if (pruefen) lesen = modell.nurLesen;
      auswahl = null; platzTyp = null; aktion = null; meldung = '';
      zoom = seite.zoom;
      zeichne();
      flaeche.scrollLeft = seite.scroll.x; flaeche.scrollTop = seite.scroll.y;
      if (!seite.gezeigt) { seite.gezeigt = true; einpassen(true); }
      zeichneRueckmeldung();
      if (pruefen) nachSeitenwechsel();
    }

    if (erstellen) {
      knoepfe.seiteAusgang.addEventListener('click', () => wechsleSeite('eigen'));
      knoepfe.seiteMuster.addEventListener('click', () => wechsleSeite('muster'));
      knoepfe.uebernehmeAM.addEventListener('click', () => uebernehmen('eigen', 'muster'));
      knoepfe.uebernehmeMA.addEventListener('click', () => uebernehmen('muster', 'eigen'));
    }
    if (knoepfe.muster) {
      knoepfe.muster.addEventListener('click', () => wechsleSeite(istMuster() ? 'eigen' : 'muster'));
      knoepfe.musterZurueck.addEventListener('click', () => {
        if (sim || !istMuster()) return;
        satz.zuruecksetzen('muster');
        auswahl = null;
        geaendert();
      });
    }

    // ---------------- Erstellmodus: Übernehmen, Neu, Laden, Speichern ----------------
    /** Fenster mit Frage: `tu` läuft nur nach „ja“. `extra` ist ein Element zwischen Text und Knöpfen. Der Fokus liegt auf dem Abbrechen-Knopf. */
    function frage(titel, absatz, jaText, tu, extra, neinText) {
      const ja = h('button', { type: 'button', class: 'le-knopf le-knopf-ok', text: jaText });
      const nein = h('button', { type: 'button', class: 'le-knopf', text: neinText || 'Abbrechen' });
      nein.addEventListener('click', schliesseDialog);
      ja.addEventListener('click', () => { schliesseDialog(); tu(); });
      oeffneDialog(titel, h('div', { class: 'le-dialog-inhalt' },
        h('p', { class: 'le-frage-text', text: absatz }), extra, h('div', { class: 'le-form-knoepfe' }, ja, nein)), false);
      nein.focus({ preventScroll: true });
    }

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
    }

    const KI_MARKE_MS = 6000;
    const KI_FELDER = { titel: 'Titel', aufgabentext: 'Aufgabentext', schalter: 'Schalter für Schüler', 'ein- und ausgaenge': 'Namen der Ein- und Ausgänge' };

    /**
     * Übernimmt einen vollständigen Entwurf der KI in den laufenden Editor: je Seite ein Rückgängig-Schritt, neue und
     * veränderte Teile kurz hervorgehoben, eine Meldung im Kopfbereich. Auswahl und Ansicht bleiben, soweit es die Teile
     * noch gibt; eine laufende Simulation endet, weil sich die Schaltung unter ihr ändert. Wer es aufruft, wartet, bis
     * `zieht()` falsch ist. Gibt zurück, was `Entwurf.uebernimm` meldet.
     */
    function uebernimmKiEntwurf(quelle) {
      if (!erstellen) throw new Error('Nur im Erstellmodus.');
      if (sim) setzeModus('bearbeiten');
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

    const UEBERNOMMEN = { 'eigen>muster': 'Die Ausgangsstellung ist jetzt auch die Musterlösung.', 'muster>eigen': 'Die Musterlösung ist jetzt auch die Ausgangsstellung.' };
    const SEITENNAME = { eigen: 'Ausgangsstellung', muster: 'Musterlösung' };

    /** Kopiert die Schaltung der einen Seite auf die andere und zeigt diese; ist sie nicht leer, fragt vorher ein Fenster. */
    function uebernehmen(von, nach) {
      if (sim) return;
      const tu = () => {
        if (!satz.uebernimm(von, nach)) return;
        wechsleSeite(nach);
        auswahl = null;
        geaendert();
        einpassen(true);
        setzeKopfMeldung(UEBERNOMMEN[von + '>' + nach] + ' Strg+Z nimmt es zurück.', false);
      };
      if (!satz.finde(nach).modell.bloecke.length) { tu(); return; }
      frage(`${SEITENNAME[nach]} ersetzen`, `Die ${SEITENNAME[nach]} ist nicht leer. Sie wird durch die Schaltung der Seite „${SEITENNAME[von]}“ ersetzt. Auf der ${SEITENNAME[nach]} nimmt Strg+Z das zurück.`, 'Ersetzen', tu);
    }

    /** Startet den Editor im Erstellmodus mit einer anderen Quelle (Neu, Laden, Vorlage); der alte Editor wird abgebaut. */
    function neustart(quelle, text) {
      beende();
      // Die Einführung gilt dem Öffnen der Seite, nicht jedem Neu oder Öffnen.
      starte(container, quelle, { ...optionen, startMeldung: text || '', einfuehrung: false });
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
      const leser = new global.FileReader();
      leser.onerror = () => fehler(`„${datei.name}“ konnte nicht gelesen werden.`);
      leser.onload = () => {
        let daten;
        try {
          daten = JSON.parse(String(leser.result).replace(/^\uFEFF/, ''));
        } catch (f) {
          fehler(`„${datei.name}“ ist keine gültige JSON-Datei (${f.message}).`);
          return;
        }
        const erkannt = daten && typeof daten === 'object' && !Array.isArray(daten)
          && ['titel', 'eingaenge', 'ausgangsstellung', 'musterloesung'].some((k) => k in daten);
        if (!erkannt) { fehler(`„${datei.name}“ ist weder ein Entwurf (*.entwurf.json) noch eine aufgabe.json.`); return; }
        neustart(daten, `„${datei.name}“ geladen.`);
      };
      leser.readAsText(datei, 'utf-8');
    }

    /** Lädt `text` als Datei `name` herunter (Blob und Verweis mit download; geht auch bei file://). */
    function herunterladen(name, text, mime) {
      const blob = new global.Blob([text], { type: mime || 'application/json' });
      const adresse = global.URL.createObjectURL(blob);
      const verweis = h('a', { href: adresse, download: name, hidden: true });
      document.body.append(verweis);
      verweis.click();
      verweis.remove();
      global.setTimeout(() => global.URL.revokeObjectURL(adresse), 4000);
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
      const name = dateiname(entwurf.titel);
      herunterladen(name, formatiereJson(entwurf.exportiere()) + '\n');
      basis = entwurf.schluessel();
      setzeKopfMeldung(`Gespeichert als ${name} im Download-Ordner. Sag der KI: Entwurf liegt im Download-Ordner.`, false);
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
      if (!(erstellen ? veraendert() : ungesichertePruefung())) return undefined;
      e.preventDefault();
      e.returnValue = '';
      return '';
    }

    /** Baut den Editor ab (Warnung beim Verlassen, offene Fenster); nötig, bevor ein neuer startet. */
    function beende() {
      global.clearTimeout(kiMarkenTimer);
      if (erstellen || pruefen) global.removeEventListener('beforeunload', vorVerlassen);
      abgebaut = true;
      schliesseMenue();
      schliesseDialog();
    }

    // ---------------- Datei: Speichern, Öffnen, Zwischenablage ----------------
    const standObjekt = () => standErzeugen(aufgabe, eigen.modell.schaltung());

    /** Zeigt eine Meldung in der Statuszeile (bis zur nächsten Eingabe). */
    function zeigeMeldung(text, fehler) {
      meldung = text;
      meldungFehler = !!fehler;
      aktualisiereAnzeige();
    }

    /** Speichert den Stand als Datei: HTML-Seite mit dem Editor (optionen.dateiErzeugen) oder JSON. Meldet das Ergebnis an beiDownload. */
    function ladeStandHerunter() {
      const ergebnis = { ok: false, fehler: '' };
      try {
        const stand = standObjekt();
        const d = typeof optionen.dateiErzeugen === 'function'
          ? optionen.dateiErzeugen(stand)
          : { name: dateiname(aufgabe.titel, '-loesung.json'), text: JSON.stringify(stand, null, 1) + '\n', mime: 'application/json' };
        herunterladen(d.name, d.text, d.mime);
        ergebnis.ok = true;
        zeigeMeldung('„' + d.name + '“ wird heruntergeladen.', false);
      } catch (fehler) {
        ergebnis.fehler = fehler && fehler.message ? fehler.message : String(fehler);
        zeigeMeldung('Das Speichern ist nicht gelungen.', true);
      }
      if (typeof optionen.beiDownload === 'function') {
        try { optionen.beiDownload(ergebnis); } catch (fehler) { console.error('LogoEditor: beiDownload', fehler); }
      }
      return ergebnis;
    }

    /**
     * Lädt einen gespeicherten Stand (Text einer HTML-Seite oder JSON) in die eigene Lösung. Gibt { ok, meldung } zurück.
     * `name` ist der Dateiname, `herkunft` sonst ein Satzteil wie „aus der Zwischenablage“.
     */
    function ladeStand(text, name, herkunft) {
      if (lesen) return { ok: false, meldung: 'Im Lesemodus lässt sich nichts laden.' };
      if (sim) return { ok: false, meldung: 'Während der Simulation lässt sich nichts laden.' };
      const r = standLesen(text, aufgabe);
      if (r.fehler) { zeigeMeldung(r.fehler, true); return { ok: false, meldung: r.fehler }; }
      editor.lade(r.schaltung);
      const m = (name ? '„' + name + '“' : 'Der Stand' + (herkunft ? ' ' + herkunft : '')) + ' ist geladen. Strg+Z macht es rückgängig.';
      zeigeMeldung(m, false);
      return { ok: true, meldung: m };
    }

    /** Öffnet die Dateiauswahl für „Öffnen …“ (Lösungsmodus). */
    function waehleDatei() {
      if (lesen || sim) return;
      try { dateiWahl.click(); } catch (fehler) {
        zeigeMeldung('Die Dateiauswahl lässt sich hier nicht öffnen.' + (mitZwischenablage ? ' „Aus Zwischenablage laden“ im Menü „Datei“ nimmt den gespeicherten Stand an.' : ''), true);
      }
    }

    // Zwischenablage. In einem abgeschotteten Rahmen (Moodle) sperrt Chrome navigator.clipboard; dort ist der Rückweg der
    // Normalfall und darf deshalb keine Fehlermeldung zeigen.

    /** Kopiert `text` über ein verstecktes, markiertes Textfeld (execCommand); gibt zurück, ob der Browser es erlaubt hat. */
    function kopiereMitMarkierung(text) {
      const feld = h('textarea', { class: 'le-zwischenfeld', readonly: true, 'aria-hidden': 'true', tabindex: '-1' });
      feld.value = text;
      wurzel.append(feld);
      let ok = false;
      try {
        feld.focus({ preventScroll: true });
        feld.select();
        feld.setSelectionRange(0, text.length);
        ok = document.execCommand('copy') === true;
      } catch (fehler) { ok = false; }
      feld.remove();
      wurzel.focus({ preventScroll: true });
      return ok;
    }

    /** Letzter Rückweg beim Kopieren: ein Fenster mit dem markierten Stand für Strg+C. */
    function oeffneKopierDialog(text, titel, beiKopiert) {
      const feld = h('textarea', { class: 'le-feld le-stand-text', rows: '5', readonly: true, spellcheck: 'false', 'aria-label': 'Text zum Kopieren' });
      feld.value = text;
      feld.addEventListener('focus', () => feld.select());
      // Erst nach dem Kopieren schließen: sonst verschwindet die Markierung, bevor der Browser sie liest.
      feld.addEventListener('copy', () => global.setTimeout(() => { schliesseDialog(); beiKopiert(); }, 0));
      const zu = h('button', { type: 'button', class: 'le-knopf', text: 'Schließen' });
      zu.addEventListener('click', schliesseDialog);
      oeffneDialog(titel, h('div', { class: 'le-dialog-inhalt' },
        h('p', { class: 'le-frage-text', text: 'Der Browser erlaubt das Kopieren hier nicht von selbst. Der Text ist markiert: mit Strg+C kopieren.' }),
        feld, h('div', { class: 'le-form-knoepfe' }, zu)), true);
      feld.focus({ preventScroll: true });
      feld.select();
    }

    /** Kopiert `text`: clipboard.writeText, sonst execCommand über ein verstecktes Feld, zuletzt das Fenster `titel`. */
    function kopiereText(text, titel, fertig) {
      const ohneSchnittstelle = () => { if (kopiereMitMarkierung(text)) fertig(); else oeffneKopierDialog(text, titel, fertig); };
      const ablage = global.navigator && global.navigator.clipboard;
      if (!ablage || typeof ablage.writeText !== 'function') { ohneSchnittstelle(); return; }
      let versprechen;
      try { versprechen = ablage.writeText(text); } catch (fehler) { ohneSchnittstelle(); return; }
      Promise.resolve(versprechen).then(fertig, ohneSchnittstelle);
    }

    /** „In Zwischenablage kopieren“ im Menü „Datei“. */
    function kopiereStand() {
      kopiereText(standAlsText(standObjekt()), 'In Zwischenablage kopieren', () => zeigeMeldung('In die Zwischenablage kopiert.', false));
    }

    /** Rückweg beim Laden: ein Fenster mit einem Feld, in das Strg+V den Stand einfügt. */
    function oeffneEinfuegeDialog() {
      if (lesen || sim) return;
      const feld = h('textarea', { class: 'le-feld le-stand-text', rows: '5', spellcheck: 'false', 'aria-label': 'Stand zum Einfügen', placeholder: 'Hier mit Strg+V einfügen' });
      const meldungZeile = h('p', { class: 'le-form-hinweis', role: 'status' });
      const laden = () => {
        const r = ladeStand(feld.value, null, 'aus der Zwischenablage');
        if (r.ok) schliesseDialog(); else meldungZeile.textContent = r.meldung;
      };
      // Eingefügt wird gleich geladen: Es ist der einzige Schritt, den die Person hier noch tun muss.
      feld.addEventListener('paste', () => global.setTimeout(laden, 0));
      const ok = h('button', { type: 'button', class: 'le-knopf le-knopf-ok', text: 'Laden' });
      ok.addEventListener('click', laden);
      const zu = h('button', { type: 'button', class: 'le-knopf', text: 'Abbrechen' });
      zu.addEventListener('click', schliesseDialog);
      oeffneDialog('Aus Zwischenablage laden', h('div', { class: 'le-dialog-inhalt' },
        h('p', { class: 'le-frage-text', text: 'Drücke Strg+V. Deine kopierte Lösung wird dann geladen.' }),
        feld, meldungZeile, h('div', { class: 'le-form-knoepfe' }, ok, zu)), true);
      feld.focus({ preventScroll: true });
    }

    /**
     * „Aus Zwischenablage laden“: immer das Fenster mit dem Feld für Strg+V. clipboard.readText ist im Moodle-Rahmen
     * in Chrome und Edge gesperrt und öffnet in Firefox ein zusätzliches Menü „Einfügen“; ein Weg für alle ist einfacher.
     */
    const ladeAusZwischenablage = oeffneEinfuegeDialog;

    /** Die Einträge des Menüs „Datei“ im aktuellen Zustand (siehe baueMenue); leer: es gibt kein Menü. */
    function dateiEintraege() {
      if (erstellen) {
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
          : { text: 'Speichern', kuerzel: 'Strg+S', titel: 'Lädt die Datei <Titel>.entwurf.json herunter, die die KI liest', tu: speichern });
        return eintraege;
      }
      const eintraege = [];
      if (mitExport) {
        if (!lesen) {
          eintraege.push({
            text: 'Öffnen …', kuerzel: 'Strg+O', titel: 'Lädt eine gespeicherte Lösung (HTML) oder eine Schaltungsdatei (JSON) in deine Lösung',
            aus: !!sim, grund: 'Während der Simulation lässt sich nichts öffnen.', tu: waehleDatei,
          });
        }
        // Wo Speichern nie gehen kann (Moodle-Rahmen, STACK ohne Quelle), fehlt der Eintrag: Ein ausgegrauter Punkt mit
        // Begründung verwirrt Schüler mehr, als er hilft.
        if (optionen.dateiErzeugen !== null) {
          eintraege.push({
            text: 'Speichern', kuerzel: 'Strg+S', titel: 'Speichert deine Lösung als Datei, die du später wieder öffnen kannst',
            tu: ladeStandHerunter,
          });
        }
      }
      if (mitZwischenablage) {
        if (eintraege.length) eintraege.push({ trenner: true });
        eintraege.push({ text: 'In Zwischenablage kopieren', titel: 'Kopiert deine Lösung als Text in die Zwischenablage', tu: kopiereStand });
        if (!lesen) {
          eintraege.push({
            text: 'Aus Zwischenablage laden', titel: 'Lädt eine kopierte Lösung aus der Zwischenablage in deine Lösung',
            aus: !!sim, grund: 'Während der Simulation lässt sich nichts laden.', tu: ladeAusZwischenablage,
          });
        }
      }
      return eintraege;
    }

    function oeffneDateiMenue() {
      const eintraege = dateiEintraege();
      if (dialog || !eintraege.length) return;
      oeffneMenue(null, eintraege, dateiKnopf);
    }
    dateiKnopf.addEventListener('click', () => { if (menue && menue.anker === dateiKnopf) schliesseMenue(true); else oeffneDateiMenue(); });
    dateiKnopf.addEventListener('keydown', (ev) => {
      if (ev.key === 'ArrowDown') { ev.preventDefault(); if (!(menue && menue.anker === dateiKnopf)) oeffneDateiMenue(); }
    });

    if (mitExport) {
      dateiWahl.addEventListener('change', () => {
        const datei = dateiWahl.files && dateiWahl.files[0];
        dateiWahl.value = '';                                  // dieselbe Datei darf noch einmal gewählt werden
        if (!datei) return;
        const leser = new global.FileReader();
        leser.onerror = () => zeigeMeldung('„' + datei.name + '“ konnte nicht gelesen werden.', true);
        leser.onload = () => ladeStand(String(leser.result), datei.name);
        leser.readAsText(datei, 'utf-8');
      });
    }

    if (erstellen) {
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
      });
      schalter('feedback', ek.feedback);
      schalter('musterloesung', ek.muster);
      schalter('export', ek.export);
      schalter('zwischenablage', ek.zwischenablage);
      ek.datei.addEventListener('change', () => {
        const datei = ek.datei.files && ek.datei.files[0];
        ek.datei.value = '';                                   // dieselbe Datei darf noch einmal gewählt werden
        if (datei) leseDatei(datei);
      });
      if (ek.abbrechen) ek.abbrechen.addEventListener('click', brecheAb);
      if (ek.fertig) ek.fertig.addEventListener('click', speichern);
      global.addEventListener('beforeunload', vorVerlassen);
    }

    // ---------------- Zoom ----------------
    /** Bildschirmposition → Modellkoordinaten (berücksichtigt Scrollen und Zoom). */
    function punkt(e) {
      const r = svg.getBoundingClientRect();
      return { x: (e.clientX - r.left) / zoom, y: (e.clientY - r.top) / zoom };
    }

    /** Setzt den Zoom so, dass der Modellpunkt unter dem Anker (Bildschirmposition) stehen bleibt. */
    function setzeZoom(neu, ankerX, ankerY) {
      neu = klemme(neu, ZOOM_MIN, ZOOM_MAX);
      if (Math.abs(neu - zoom) < 1e-6) return;
      const r = flaeche.getBoundingClientRect();
      const ox = ankerX === undefined ? flaeche.clientWidth / 2 : ankerX - r.left;
      const oy = ankerY === undefined ? flaeche.clientHeight / 2 : ankerY - r.top;
      const mx = (flaeche.scrollLeft + ox) / zoom, my = (flaeche.scrollTop + oy) / zoom;
      zoom = neu;
      zeichne();
      flaeche.scrollLeft = mx * zoom - ox;
      flaeche.scrollTop = my * zoom - oy;
    }

    /**
     * Wählt Zoom und Ausschnitt so, dass die ganze Schaltung sichtbar ist. Mit `nurBreite` zählt nur
     * die Breite und es wird höchstens verkleinert (beim Laden: kein waagerechtes Scrollen).
     */
    function einpassen(nurBreite) {
      if (!flaeche.clientWidth || !flaeche.clientHeight) return;     // Editor ist nicht sichtbar
      const inhalt = modell.inhalt();
      const breite = inhalt.x + RAND, hoehe = inhalt.y + RAND;
      const rechne = () => {
        let z = flaeche.clientWidth / breite;
        if (!nurBreite) z = Math.min(z, flaeche.clientHeight / hoehe);
        return klemme(Math.min(z, nurBreite ? 1 : ZOOM_EINPASSEN_MAX), ZOOM_MIN, ZOOM_MAX);
      };
      zoom = rechne();
      zeichne();
      // Erscheint durch das Verkleinern eine senkrechte Bildlaufleiste, ist die Fläche schmaler geworden.
      for (let i = 0; i < 2 && flaeche.scrollWidth > flaeche.clientWidth + 1 && zoom > ZOOM_MIN; i++) {
        zoom = klemme(Math.min(zoom, rechne()) * 0.97, ZOOM_MIN, ZOOM_MAX);
        zeichne();
      }
      flaeche.scrollLeft = 0; flaeche.scrollTop = 0;
    }

    flaeche.addEventListener('wheel', (e) => {
      if (!e.ctrlKey) return;                      // ohne Strg scrollt die Fläche wie gewohnt
      e.preventDefault();
      const delta = e.deltaMode === 1 ? e.deltaY * 33 : e.deltaY;
      setzeZoom(zoom * Math.exp(-delta * 0.0015), e.clientX, e.clientY);
    }, { passive: false });
    knoepfe.groesser.addEventListener('click', () => setzeZoom(zoom * 1.25));
    knoepfe.kleiner.addEventListener('click', () => setzeZoom(zoom / 1.25));
    knoepfe.stufe.addEventListener('click', () => setzeZoom(1));
    knoepfe.einpassen.addEventListener('click', () => einpassen(false));

    // ---------------- Bearbeiten ----------------
    function waehleKnoten(ids) {
      auswahl = ids.length ? { art: 'knoten', ids } : null;
    }

    /** Gibt es zum Typ noch etwas zu legen? Sonst erscheint eine Meldung in der Statuszeile. */
    function platzierbar(typ) {
      let grund = '';
      if (typ === 'I' && !modell.freierEingang()) grund = 'Alle Eingänge I1–I8 liegen schon auf der Fläche.';
      if (typ === 'Q' && !modell.freierAusgang()) grund = 'Alle Ausgänge Q1–Q4 liegen schon auf der Fläche.';
      if (grund) { meldung = grund; meldungFehler = false; platzTyp = null; aktualisiereAnzeige(); }
      return !grund;
    }

    function platziere(typ, p) {
      platzTyp = null;
      if (!platzierbar(typ)) return;
      const f = kastenVon(typ);
      const id = modell.legeAn(typ, p.x - f.w / 2, p.y - f.h / 2);
      waehleKnoten(id ? [id] : []);
      geaendert();
    }

    function loescheAuswahl() {
      if (sim || !auswahl) return;
      const ok = auswahl.art === 'leitung' ? modell.trenne(auswahl.ziel, auswahl.pin) : modell.loescheMehrere(auswahl.ids) > 0;
      if (!ok) return;
      auswahl = null;
      geaendert();
    }

    function zurueck() { if (!sim && modell.rueckgaengig()) { aktion = null; geaendert(); } }
    function wieder() { if (!sim && modell.wiederholen()) { aktion = null; geaendert(); } }

    /** Doppelklick auf einen Pin: Negation umschalten (nur an Bausteinen, nicht an I und Q). */
    function negiereDoppelklick(pin) {
      if (modell.negiere(pin.id, pin.art, pin.pin)) geaendert();
    }

    /** Hebt den Pin unter der Maus hervor und passt den Mauszeiger an; ohne Ereignis wird beides zurückgesetzt. */
    function zeigeHover(e) {
      let pin = null, art = '';
      if (e && !sim && !platzTyp && !lesen && e.pointerType !== 'touch') {
        const p = punkt(e);
        if (modell.knotenBei(p.x, p.y)) art = 'move';
        else if ((pin = modell.pinBei(p.x, p.y, PIN_TREFFER / zoom))) art = 'crosshair';
      }
      svg.style.cursor = art;
      if (pin) {
        pinMarke.setAttribute('cx', pin.punkt.x); pinMarke.setAttribute('cy', pin.punkt.y);
        pinMarke.setAttribute('r', 7 / zoom + 1);
        pinMarke.removeAttribute('display');
      } else {
        pinMarke.setAttribute('display', 'none');
      }
    }

    /** Lesemodus: Ziehen auf der Fläche verschiebt die Ansicht (Bildlauf), ändert aber nichts. */
    function beginneSchieben(e) {
      if (aktion) return;
      fange(svg, e);
      aktion = { art: 'schieben', zeiger: e.pointerId, cx: e.clientX, cy: e.clientY, sl: flaeche.scrollLeft, st: flaeche.scrollTop };
      svg.style.cursor = 'grabbing';
    }

    function beiZeigerRunter(e) {
      if (e.pointerType === 'mouse' && e.button !== 0) return;
      wurzel.focus({ preventScroll: true });
      if (sim) { if (!simZeigerRunter(e) && lesen) beginneSchieben(e); return; }
      if (aktion) return;                       // ein Zeiger zur Zeit
      if (lesen) { beginneSchieben(e); return; }
      if (meldung) { meldung = ''; aktualisiereAnzeige(); }
      const p = punkt(e);
      if (platzTyp) { platziere(platzTyp, p); return; }

      // Vorrang: Kasten eines Knotens, dann Pin (in der Nähe der Pin-Linie), dann Leitung, sonst leere Fläche.
      const knotenId = modell.knotenBei(p.x, p.y);
      const pin = knotenId ? null : modell.pinBei(p.x, p.y, PIN_TREFFER / zoom);
      if (pin) {
        pinGedrueckt(e, p, pin);
      } else if (knotenId) {
        knotenGedrueckt(e, p, knotenId);
      } else {
        const ziel = e.target.closest ? e.target.closest('[data-art="leitung"]') : null;
        if (ziel) {
          auswahl = { art: 'leitung', ziel: ziel.getAttribute('data-ziel'), pin: Number(ziel.getAttribute('data-pin')) };
          zeichne();
        } else {
          fange(svg, e);
          aktion = {
            art: 'rahmen', zeiger: e.pointerId, x0: p.x, y0: p.y, x1: p.x, y1: p.y, cx: e.clientX, cy: e.clientY,
            bewegt: false, additiv: e.shiftKey, basis: e.shiftKey ? auswahlIds().slice() : [],
          };
        }
      }
    }

    function pinGedrueckt(e, p, pin) {
      // Zweiter Klick auf denselben Pin kurz nach dem ersten: Doppelklick, nichts anderes tun.
      const l = letzterPinKlick;
      if (l && l.art === pin.art && l.id === pin.id && l.pin === pin.pin
        && e.timeStamp - l.zeit <= DOPPELKLICK_MS && Math.hypot(e.clientX - l.cx, e.clientY - l.cy) <= 8) {
        letzterPinKlick = null;
        negiereDoppelklick(pin);
        return;
      }
      letzterPinKlick = { art: pin.art, id: pin.id, pin: pin.pin, zeit: e.timeStamp, cx: e.clientX, cy: e.clientY };
      fange(svg, e);
      // Ein belegter Eingang nimmt sein Leitungsende auf; sonst beginnt eine neue Leitung.
      const quelle = pin.art === 'ein' ? modell.quelleVon(pin.id, pin.pin) : null;
      aktion = {
        art: 'verbinden', zeiger: e.pointerId, x: p.x, y: p.y, ziel: null, leer: false,
        von: { art: pin.art, id: pin.id, pin: pin.pin, punkt: pin.punkt },
        quelle, ursprung: quelle ? { ziel: pin.id, pin: pin.pin } : null,
        cx: e.clientX, cy: e.clientY, bewegt: false,
      };
      zeichneVorschau();
    }

    function knotenGedrueckt(e, p, id) {
      // Erstellmodus: Zweiter Druck auf denselben Ein- oder Ausgang kurz nach dem ersten (Doppelklick) öffnet seine
      // Eigenschaften, wie in LOGO!Soft. Das Ereignis „dblclick“ fehlt hier, weil das Zeichnen den gedrückten Knoten ersetzt.
      if (erstellen && !e.shiftKey) {
        const l = letzterKnotenKlick;
        const k = modell.knoten(id);
        letzterKnotenKlick = { id, zeit: e.timeStamp, cx: e.clientX, cy: e.clientY };
        if (l && l.id === id && e.timeStamp - l.zeit <= DOPPELKLICK_MS && Math.hypot(e.clientX - l.cx, e.clientY - l.cy) <= 8
          && k && (k.typ === 'I' || k.typ === 'Q')) {
          letzterKnotenKlick = null;
          waehleKnoten([id]);
          zeichne();
          // Erst nach dem Druck öffnen: Der Browser setzt den Fokus sonst nach dem Öffnen wieder zurück.
          global.setTimeout(() => { if (!sim && !dialog && modell.knoten(id)) oeffneEigenschaften(id); }, 0);
          return;
        }
      }
      const ids = auswahlIds();
      let neu;
      if (e.shiftKey) neu = ids.includes(id) ? ids.filter((x) => x !== id) : ids.concat(id);
      else neu = ids.includes(id) ? ids : [id];
      waehleKnoten(neu);
      if (neu.includes(id)) {
        fange(svg, e);
        const ursprung = {};
        for (const k of neu) { const o = modell.positionsObjekt(k); ursprung[k] = { x: o.x, y: o.y }; }
        aktion = {
          art: 'ziehen', zeiger: e.pointerId, ursprung, px: p.x, py: p.y, vorher: modell.merke(), bewegt: false,
          klickAuf: e.shiftKey ? null : id,
        };
      }
      zeichne();
    }

    function beiZeigerBewegt(e) {
      if (!aktion) { zeigeHover(e); return; }
      if (aktion.zeiger !== e.pointerId) return;
      if (aktion.art === 'schieben') {
        flaeche.scrollLeft = aktion.sl - (e.clientX - aktion.cx);
        flaeche.scrollTop = aktion.st - (e.clientY - aktion.cy);
        return;
      }
      const p = punkt(e);
      if (aktion.art === 'ziehen') {
        if (modell.verschiebeGruppe(aktion.ursprung, p.x - aktion.px, p.y - aktion.py)) { aktion.bewegt = true; zeichne(); }
      } else if (aktion.art === 'rahmen') {
        aktion.x1 = p.x; aktion.y1 = p.y;
        if (!aktion.bewegt && Math.hypot(e.clientX - aktion.cx, e.clientY - aktion.cy) > 3) aktion.bewegt = true;
        if (aktion.bewegt) {
          const treffer = modell.knotenImRahmen(aktion.x0, aktion.y0, aktion.x1, aktion.y1);
          waehleKnoten(aktion.basis.concat(treffer.filter((id) => !aktion.basis.includes(id))));
          zeichne();
        }
      } else {
        aktion.x = p.x; aktion.y = p.y;
        const neuBewegt = aktion.bewegt || Math.hypot(e.clientX - aktion.cx, e.clientY - aktion.cy) > 4;
        // Ein aufgenommenes Leitungsende kann nur an einem Eingang abgelegt werden; sonst verbinden Ausgang und Eingang.
        const zielArt = aktion.quelle ? 'ein' : aktion.von.art === 'aus' ? 'ein' : 'aus';
        aktion.ziel = modell.pinBei(p.x, p.y, PIN_TREFFER / zoom, zielArt);
        aktion.leer = !modell.pinBei(p.x, p.y, PIN_TREFFER / zoom) && !modell.knotenBei(p.x, p.y);
        // Wer vom Pin weggezogen hat, hat nicht geklickt: Dieser Druck darf nicht
        // der erste Klick eines Doppelklicks sein, sonst negieren zwei schnelle
        // Ziehvorgänge am selben Pin ihn ungewollt.
        if (neuBewegt) letzterPinKlick = null;
        if (neuBewegt && !aktion.bewegt) { aktion.bewegt = true; zeichne(); } else zeichneVorschau();
      }
    }

    /** Ende einer Mausaktion; bei `abbruch` wird nichts Neues angelegt. */
    function beendeAktion(e, abbruch) {
      if (!aktion || aktion.zeiger !== e.pointerId) return;
      const a = aktion;
      aktion = null;
      if (a.art === 'schieben') { svg.style.cursor = ''; return; }
      if (a.art === 'ziehen') {
        if (modell.verbuche(a.vorher)) geaendert();
        else {
          // Klick ohne Bewegung auf einen Teil einer Mehrfachauswahl wählt nur diesen.
          if (a.klickAuf && !abbruch && auswahlIds().length > 1) waehleKnoten([a.klickAuf]);
          zeichne();
        }
      } else if (a.art === 'rahmen') {
        if (!a.bewegt && !abbruch && !a.additiv) auswahl = null;       // Klick auf leere Fläche hebt die Auswahl auf
        zeichne();
      } else if (a.quelle) {
        // Aufgenommenes Leitungsende: auf anderem Eingang umhängen, auf leerer Fläche löschen, sonst nichts.
        let neu = false;
        if (!abbruch && a.bewegt) {
          if (a.ziel) neu = modell.haengeUm(a.ursprung, { ziel: a.ziel.id, pin: a.ziel.pin });
          else if (a.leer) neu = modell.trenne(a.ursprung.ziel, a.ursprung.pin);
        }
        if (neu) geaendert(); else zeichne();
      } else {
        let neu = false;
        if (!abbruch && a.ziel) {
          const quelle = a.von.art === 'aus' ? a.von.id : a.ziel.id;
          const ziel = a.von.art === 'aus' ? a.ziel : a.von;
          neu = modell.verbinde(quelle, ziel.id, ziel.pin);
        }
        if (neu) geaendert(); else zeichneVorschau();
      }
    }

    // ---------------- Bausteinleiste (Ziehen oder Klick) ----------------
    function geistFuer(typ) {
      const v = vorlage(typ);
      const geist = h('div', { class: 'le-geist' },
        s('svg', { viewBox: v.box.join(' '), width: v.box[2], height: v.box[3] }, v.figur));
      wurzel.appendChild(geist);
      return geist;
    }

    function imFlaechenbereich(e) {
      const r = flaeche.getBoundingClientRect();
      return e.clientX >= r.left && e.clientX < r.left + flaeche.clientWidth
        && e.clientY >= r.top && e.clientY < r.top + flaeche.clientHeight;
    }

    /** Klick oder Enter auf einen Leisteneintrag: Typ „in die Hand nehmen“ (oder wieder weglegen). */
    function waehlePlatzTyp(typ) {
      if (platzTyp === typ) platzTyp = null;
      else if (platzierbar(typ)) platzTyp = typ;
      aktualisiereAnzeige();
    }

    leiste.addEventListener('pointerdown', (e) => {
      const eintrag = e.target.closest('.le-eintrag');
      if (!eintrag || sim || (e.pointerType === 'mouse' && e.button !== 0)) return;
      e.preventDefault();                       // kein Textmarkieren, kein Bildziehen
      wurzel.focus({ preventScroll: true });
      schliesseMenue();
      meldung = '';
      fange(eintrag, e);
      leistenZug = { typ: eintrag.getAttribute('data-typ'), zeiger: e.pointerId, x0: e.clientX, y0: e.clientY, geist: null };
    });
    leiste.addEventListener('pointermove', (e) => {
      if (!leistenZug || leistenZug.zeiger !== e.pointerId) return;
      const z = leistenZug;
      if (!z.geist && Math.hypot(e.clientX - z.x0, e.clientY - z.y0) > 5) z.geist = geistFuer(z.typ);
      if (z.geist) {
        const v = vorlage(z.typ);
        z.geist.style.left = (e.clientX - v.box[2] / 2) + 'px';
        z.geist.style.top = (e.clientY - v.box[3] / 2) + 'px';
      }
    });
    const leistenEnde = (e, abbruch) => {
      if (!leistenZug || leistenZug.zeiger !== e.pointerId) return;
      const z = leistenZug;
      leistenZug = null;
      if (z.geist) {
        z.geist.remove();
        if (!abbruch && imFlaechenbereich(e)) { platziere(z.typ, punkt(e)); return; }
        aktualisiereAnzeige();
      } else if (!abbruch) {
        waehlePlatzTyp(z.typ);
      }
    };
    leiste.addEventListener('pointerup', (e) => leistenEnde(e, false));
    leiste.addEventListener('pointercancel', (e) => leistenEnde(e, true));
    leiste.addEventListener('keydown', (e) => {
      const eintrag = e.target.closest('.le-eintrag');
      if (eintrag && !sim && (e.key === 'Enter' || e.key === ' ')) {
        e.preventDefault();
        meldung = '';
        waehlePlatzTyp(eintrag.getAttribute('data-typ'));
      }
    });

    // ---------------- Tastatur ----------------
    wurzel.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && (menue || dialog)) {          // Menü und Fenster schließen zuerst, auch im Simulationsmodus
        e.preventDefault();
        if (menue) { const hatAnker = !!menue.anker; schliesseMenue(true); if (!hatAnker) wurzel.focus({ preventScroll: true }); } else { schliesseDialog(); }
        return;
      }
      // Strg+O und Strg+S stehen im Menü „Datei“; sie gelten nur, solange der Fokus im Editor ist (auch in dessen Eingabefeldern).
      if ((e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey && !dialog && !menue && !e.defaultPrevented) {
        const kuerzel = 'Strg+' + e.key.toUpperCase();
        const eintrag = (kuerzel === 'Strg+O' || kuerzel === 'Strg+S') ? dateiEintraege().find((x) => x.kuerzel === kuerzel) : null;
        if (eintrag) {
          e.preventDefault();
          if (eintrag.aus) zeigeMeldung(eintrag.grund, false); else eintrag.tu();
          return;
        }
        // Ohne eigenes Speichern hielte sonst der Browser „Seite speichern“ bereit: eine Moodle-Seite statt der Lösung.
        if (kuerzel === 'Strg+S') { e.preventDefault(); return; }
      }
      // Modus „Bewertung prüfen“: Bild auf/ab und Alt+←/→ blättern durch die Lösungen, auch aus den Feldern des Urteils heraus.
      if (pruefen && !dialog && !menue && !e.defaultPrevented && !e.ctrlKey && !e.metaKey) {
        const rueck = e.key === 'PageUp' || (e.altKey && e.key === 'ArrowLeft');
        const vor = e.key === 'PageDown' || (e.altKey && e.key === 'ArrowRight');
        if (rueck || vor) { e.preventDefault(); blaettere(vor ? 1 : -1); return; }
      }
      if (dialog || menue || sim || lesen || e.defaultPrevented) return;
      if (e.target && /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName)) return;     // Eingabefelder des Kopfbereichs (Erstellmodus)
      const strg = e.ctrlKey || e.metaKey;
      const taste = e.key.toLowerCase();
      if (strg && taste === 'z') { e.preventDefault(); if (e.shiftKey) wieder(); else zurueck(); }
      else if (strg && taste === 'y') { e.preventDefault(); wieder(); }
      else if (taste === 'delete' || taste === 'backspace') { e.preventDefault(); loescheAuswahl(); }
      else if (taste === 'escape') {
        if (platzTyp || aktion) {
          platzTyp = null;
          if (aktion && (aktion.art === 'verbinden' || aktion.art === 'rahmen')) aktion = null;
        } else {
          auswahl = null;
        }
        meldung = '';
        zeichne();
      }
    });

    knoepfe.rueckgaengig.addEventListener('click', zurueck);
    knoepfe.wiederholen.addEventListener('click', wieder);
    knoepfe.loeschen.addEventListener('click', loescheAuswahl);
    svg.addEventListener('contextmenu', kontextmenue);
    // Im Lesemodus ist das Kontextmenü im ganzen Editor gesperrt, auch das des Browsers (Leiste, Band, Rückmeldung).
    wurzel.addEventListener('contextmenu', (e) => { if (lesen) e.preventDefault(); });

    // ---------------- Simulationsmodus ----------------
    /**
     * Startet die Simulation der angezeigten Seite. Im Editor rechnen die fremden Eingänge (die die Aufgabe nicht hat)
     * als Taster mit; in der Ablaufwiedergabe (`replay`) bleiben sie unbetätigt wie in der Bewertung, aus der der Ablauf stammt.
     */
    function simStarten(replay) {
      const netz = LogoSim.uebersetze(replay ? aufgabe : modell.aufgabeFuerSimulation(), modell.schaltung(), true);
      if (netz.fehler.length) {
        statusZeile.textContent = 'Simulation nicht möglich: ' + netz.fehler.join(' ');
        return false;
      }
      eIndex = new Map(netz.eingaenge.map((e, i) => [e.id, i]));
      // Taster in Ruhe; Schalter so, wie sie beim Beenden der letzten Simulation auf dieser Seite standen (anfangs alle aus).
      // Die Wiedergabe nutzt den Start aus dem Gegenbeispiel und berührt das Gedächtnis nicht.
      let zustand = LogoSim.einschalten(netz, replay ? [] : satz.schalterStart(seite.id, netz));
      if (replay) {
        replay.zustaende = spieleAblauf(netz, replay.start, replay.ablauf);
        replay.schritt = 0;
        zustand = replay.zustaende[0];
      }
      sim = {
        netz,
        planIndex: new Map(netz.plan.map((b, j) => [b.id, j])),
        zustand,
        gehalten: new Map(),
        halteZahl: netz.eingaenge.map(() => 0),
        replay: replay || null,
      };
      return true;
    }

    function wechsle(i) {
      sim.zustand = LogoSim.schritt(sim.netz, sim.zustand, i + 1);
      zeichne();
    }

    /** Ein Druck in der Simulation; gibt zurück, ob er einen Eingang bedient hat (sonst darf im Lesemodus die Ansicht geschoben werden). */
    function simZeigerRunter(e) {
      if (sim.replay) return false;               // die Wiedergabe läuft über „Zurück“ und „Weiter“
      const ziel = e.target.closest ? e.target.closest('[data-eingang]') : null;
      if (!ziel) return false;
      const i = Number(ziel.getAttribute('data-eingang'));
      if (sim.netz.eingaenge[i].art === 'schalter') { wechsle(i); return true; }
      if (sim.gehalten.has(e.pointerId)) return true;
      sim.gehalten.set(e.pointerId, i);
      fange(svg, e);         // Loslassen auch außerhalb des Kästchens bemerken
      if (++sim.halteZahl[i] === 1) wechsle(i);
      return true;
    }

    function simZeigerLos(e) {
      if (!sim) return;
      const i = sim.gehalten.get(e.pointerId);
      if (i === undefined) return;
      sim.gehalten.delete(e.pointerId);
      if (--sim.halteZahl[i] === 0) wechsle(i);
    }

    function setzeModus(neu, replay) {
      if (neu !== 'bearbeiten' && neu !== 'simulation') throw new Error(`Unbekannter Modus „${neu}“ (bearbeiten, simulation).`);
      if (neu === modusName && !replay) return;
      schliesseMenue();
      if (neu === 'simulation') {
        aktion = null; platzTyp = null; auswahl = null; meldung = '';
        svg.style.cursor = ''; pinMarke.setAttribute('display', 'none');
        if (replay && sim && !sim.replay) satz.merkeSchalter(seite.id, sim.netz, sim.zustand.maske);   // läuft schon eine Simulation, wird sie ersetzt
        if (!simStarten(replay)) return;
      } else {
        // Beim Beenden merkt sich die Seite die Schalterstellungen (nicht nach einer Wiedergabe: dort stammt der Zustand aus dem Gegenbeispiel).
        if (sim && !sim.replay) satz.merkeSchalter(seite.id, sim.netz, sim.zustand.maske);
        sim = null;
      }
      modusName = neu;
      zeichne();
      zeichneRueckmeldung();
    }

    function starteWiedergabe(replay) {
      setzeModus('simulation', replay);
      if (!sim || !sim.replay) { zeichne(); zeichneRueckmeldung(); }
    }

    function geheZuSchritt(k) {
      const wd = sim && sim.replay;
      if (!wd) return;
      wd.schritt = klemme(k, 0, wd.zustaende.length - 1);
      sim.zustand = wd.zustaende[wd.schritt];
      zeichne();
    }

    knoepfe.simulation.addEventListener('click', () => setzeModus(sim ? 'bearbeiten' : 'simulation'));
    knoepfe.beenden.addEventListener('click', () => setzeModus('bearbeiten'));
    knoepfe.zurueck.addEventListener('click', () => geheZuSchritt(sim.replay.schritt - 1));
    knoepfe.weiter.addEventListener('click', () => geheZuSchritt(sim.replay.schritt + 1));
    knoepfe.zuruecksetzen.addEventListener('click', () => {
      if (!sim || sim.replay) return;
      sim.zustand = LogoSim.einschalten(sim.netz, []);
      satz.vergissSchalter(seite.id);
      sim.gehalten.clear();                         // später losgelassene Taster dürfen nichts mehr bewirken
      sim.halteZahl.fill(0);
      zeichne();
    });

    // ---------------- Zeigerereignisse der Fläche ----------------
    svg.addEventListener('pointerdown', beiZeigerRunter);
    svg.addEventListener('pointermove', beiZeigerBewegt);
    svg.addEventListener('pointerleave', () => { if (!aktion) zeigeHover(null); });
    svg.addEventListener('pointerup', (e) => { simZeigerLos(e); beendeAktion(e, false); });
    svg.addEventListener('pointercancel', (e) => { simZeigerLos(e); beendeAktion(e, true); });
    svg.addEventListener('lostpointercapture', (e) => { simZeigerLos(e); beendeAktion(e, true); });

    // ---------------- Lesemodus nachträglich einschalten ----------------
    /** Schaltet in den Lesemodus: Änderungen sind gesperrt, Menüs und Fenster schließen, die Rückmeldung öffnet sich. */
    function sperreEditor() {
      if (lesen || erstellen) return;
      lesen = true;
      satz.sperre();
      aktion = null; platzTyp = null; auswahl = null; leistenZug = null; meldung = '';
      schliesseMenue();
      schliesseDialog();
      if (sim) setzeModus('bearbeiten');
      zeichne();
      if (kannPruefen()) pruefeLoesung();
    }

    // ---------------- Modus Bewertung prüfen ----------------
    // Die Lösungen (Aufbau und Regeln: editor/bewertung-pruefen.js) sind die gespeicherten Gegenproben mit Soll-Punkten,
    // die Probelösungen des Plugins (kern/logo-probe.js, in Stücken berechnet, damit der Editor bedienbar bleibt) und die
    // eigenen der Lehrkraft. Jede hat eine Seite (`satz`) mit eigenem Modell: Probelösungen sind gesperrt, eigene frei.
    // Bis die Probelösungen da sind, zeigt der Editor die Musterlösung zum Vergleich.
    const BP = global.LogoBewertungPruefen;
    let loesungen = [];          // in Anzeigereihenfolge: Probelösungen, dann eigene
    let probenFertig = !pruefen;
    let probeFehler = '';
    let abgebaut = false;
    let fertigGemeldet = false;
    let eigeneZaehler = 0;
    let rechenStart = 0;
    const datenKern = pruefen ? global.LogoPruef.aufgabeDaten(aufgabe) : null;
    const musterSeite = pruefen ? satz.finde('muster') : null;

    const loesungVon = (s) => loesungen.find((l) => l.id === s.id) || null;
    const aktuelleLoesung = () => (pruefen ? loesungVon(seite) : null);
    const loesungsName = (l) => {
      const art = loesungen.filter((x) => x.art === l.art);
      return `${l.art === 'probe' ? 'Probelösung' : 'Eigene Lösung'} ${art.indexOf(l) + 1} von ${art.length}`;
    };
    const hatArbeit = () => loesungen.some((l) => l.urteil || (l.art === 'eigen' && l.bearbeitet));
    function ungesichertePruefung() { return pruefen && !fertigGemeldet && hatArbeit(); }

    /** Legt die Seite zur Lösung an und merkt sie sich. */
    function neueSeiteFuer(l) {
      const s = satz.fuegeHinzu(l.id, l.beschreibung, l.schaltung, l.art === 'probe');
      Object.assign(s, { zoom: 1, scroll: { x: 0, y: 0 }, gezeigt: false, rueckmeldung: null });
      l.seite = s;
    }

    /**
     * Bewertet die Seite wie eine Abgabe (nach Verhalten, mit Suche nach dem Einzelfehler), in Stücken: Bei einer großen Aufgabe dauert die Suche
     * Sekunden, und der Editor soll bedienbar bleiben. Die Rückmeldung rechts zeigt bis dahin die alte Bewertung als
     * veraltet oder „Wird bewertet …“.
     */
    function bewerteSeite(s) {
      const schluessel = s.modell.pruefSchluessel();
      const alt = s.rueckmeldung;
      if (alt && alt.schluessel === schluessel) return;
      const meins = (s.lauf = (s.lauf || 0) + 1);
      s.rueckmeldung = { bericht: alt ? alt.bericht : null, schluessel, veraltet: !!alt, rechnet: true, aktiv: null, markiert: [] };
      const fertig = (hinweis) => {
        if (s.lauf !== meins || abgebaut) return;
        let bericht;
        try {
          bericht = global.LogoPruef.bericht(aufgabe, s.modell.schaltung(), datenKern, hinweis, true);
        } catch (fehler) {
          bericht = { gueltig: false, fehler: [fehler.message], ergebnisse: [], punkte: 0, hoechstpunkte: 0 };
        }
        s.rueckmeldung = { bericht, schluessel, veraltet: false, rechnet: false, aktiv: null, markiert: [] };
        bewertungFertig(s);
      };
      const netz = LogoSim.uebersetze(aufgabe, s.modell.schaltung(), true);
      if (netz.fehler.length) { fertig(undefined); return; }
      const such = global.LogoPruef.sucher(datenKern, LogoSim.antwortAusNetz(netz));
      const takt = (ms) => {
        if (s.lauf !== meins || abgebaut) return;
        let ok;
        try { ok = such.weiter(ms); } catch (fehler) { fertig(undefined); return; }
        if (ok) fertig(such.hinweis());
        else global.setTimeout(() => takt(25), 0);
      };
      takt(100);
    }

    /** Die Bewertung der Seite ist da: Punkte der Lösung nachtragen, gespeichertes Urteil prüfen, anzeigen. */
    function bewertungFertig(s) {
      const b = s.rueckmeldung.bericht;
      const l = loesungVon(s);
      if (l) {
        l.punkte = b.gueltig ? b.punkte : null;
        l.hoechst = b.hoechstpunkte;
        l.angerechnet = BP.angerechnetAus(b);
        l.korrektur = BP.korrekturAus(b);
        l.bewertetSchluessel = s.rueckmeldung.schluessel;
        BP.urteilNachBewertung(l);
      }
      if (s === seite) { zeichne(); zeichneRueckmeldung(); zeichneUrteil(); }
      aktualisiereAnzeige();
      meldeFortschritt();
      bewerteWartende();
    }

    /** Im Hintergrund die Seiten bewerten, die noch keine aktuelle Bewertung haben, eine nach der anderen. */
    function bewerteWartende() {
      if (abgebaut || [musterSeite].concat(loesungen.map((l) => l.seite)).some((s) => s.rueckmeldung && s.rueckmeldung.rechnet)) return;
      const wartet = loesungen.find((l) => !l.seite.rueckmeldung || l.seite.rueckmeldung.schluessel !== l.seite.modell.pruefSchluessel());
      if (wartet) bewerteSeite(wartet.seite);
    }

    /** Nach jeder Änderung an einer eigenen Lösung: Das Urteil galt für die frühere Bewertung, jetzt wird neu bewertet. */
    function nachAenderung() {
      const l = aktuelleLoesung();
      if (!l || l.art !== 'eigen') return;
      l.bearbeitet = true;
      const schluessel = seite.modell.pruefSchluessel();
      if (l.bewertetSchluessel !== schluessel) {
        const hatteUrteil = !!l.urteil;
        Object.assign(l, { urteil: null, punkte: null, angerechnet: null, korrektur: null, gespeichert: null, frueher: null, bewertetSchluessel: null });
        if (hatteUrteil) zeigeMeldung('Die Lösung wurde geändert: Das Urteil gilt nicht mehr, die Bewertung läuft neu.', false);
        bewerteSeite(seite);
        meldeFortschritt();
      }
      zeichneUrteil();
    }

    function nachSeitenwechsel() {
      bewerteSeite(seite);
      zeichneUrteil();
      aktualisiereAnzeige();
      zeichneRueckmeldung();
    }

    // ---- Kopf, Fortschritt, Fertig ----
    /** Warum „Fertig“ noch nicht geht, und wohin der Knopf dann führt (die erste Lösung ohne Urteil). */
    function fertigHindernis() {
      if (probeFehler) return { grund: `Die Probelösungen ließen sich nicht berechnen: ${probeFehler}`, ziel: null };
      if (!probenFertig) return { grund: 'Die Probelösungen werden noch berechnet.', ziel: null };
      const ohne = BP.offene(loesungen);
      if (!ohne.length) return null;
      return { grund: `Noch ${ohne.length} ${ohne.length === 1 ? 'Lösung' : 'Lösungen'} ohne Urteil`, ziel: ohne[0] };
    }

    function aktualisiereKopf() {
      const l = aktuelleLoesung();
      const i = loesungen.indexOf(l);
      pk.nummer.textContent = l ? `${loesungsName(l)}` : 'Musterlösung zum Vergleich';
      pk.zurueck.disabled = !l || i === 0;
      pk.weiter.disabled = l ? i === loesungen.length - 1 : !loesungen.length;
      const eigene = !!l && l.art === 'eigen';
      pk.titel.hidden = eigene;
      pk.titel.textContent = l ? l.beschreibung : 'Die Musterlösung: so soll die Schaltung am Ende aussehen';
      pk.beschreibung.hidden = !eigene;
      if (eigene && global.document.activeElement !== pk.beschreibung) pk.beschreibung.value = l.beschreibung;
      pk.entfernen.hidden = !eigene;
      pk.rechnen.hidden = probenFertig || !!probeFehler;
      pk.rechnenText.textContent = `Die Probelösungen werden berechnet … (${Math.round((Date.now() - rechenStart) / 1000)} s). Du kannst schon eine eigene Lösung hinzufügen.`;
      const hindernis = fertigHindernis();
      pk.rest.textContent = hindernis ? hindernis.grund : (loesungen.length ? 'Alle Lösungen haben ein Urteil' : 'Es gibt keine Probelösungen');
      pk.rest.classList.toggle('le-pk-rest-offen', !!hindernis);
      pk.fertig.setAttribute('aria-disabled', hindernis ? 'true' : 'false');
      pk.fertig.classList.toggle('le-pk-gesperrt', !!hindernis);
      pk.fertig.disabled = anKiLaeuft;
      pk.fertig.title = hindernis
        ? `${hindernis.grund}${hindernis.ziel ? ': Ein Klick führt zur ersten' : ''}`
        : 'Gibt alle Urteile an die KI und beendet den Editor';
      lesenBand.firstChild.textContent = seite.id === 'muster' ? 'Musterlösung – nur Ansicht und Simulation' : 'Probelösung – nur Ansicht und Simulation; ändern lässt sich nur eine eigene Lösung';
      wurzel.classList.toggle('le-pk-eigen', eigene);
    }

    /** Meldet dem Plugin, wie weit die Lehrkraft ist (Standnummer zählt jede Änderung); die Seite fragt es selbst ab. */
    function meldeFortschritt() {
      if (typeof optionen.beiFortschritt !== 'function') return;
      const offen = BP.offene(loesungen).length;
      try { optionen.beiFortschritt({ gesamt: loesungen.length, offen, berechnet: probenFertig }); } catch (fehler) { console.error('LogoEditor: beiFortschritt', fehler); }
    }

    // ---- Urteil ----
    function zeichneUrteil(ausEingabe) {
      const l = aktuelleLoesung();
      pk.urteil.hidden = !l;
      if (!l) return;
      const rm = seite.rueckmeldung;
      const rechnet = !rm || rm.rechnet;
      const bereit = l.punkte !== null && !rechnet;
      const u = l.urteil;
      for (const feld of [pk.passt, pk.abweichung, pk.soll, pk.grund]) feld.disabled = !bereit;
      pk.passt.checked = !!u && u.art === 'passt';
      pk.abweichung.checked = !!u && u.art === 'abweichung';
      pk.soll.max = String(l.hoechst === null ? '' : l.hoechst);
      if (!ausEingabe) {
        pk.soll.value = u && u.art === 'abweichung' && u.soll !== null ? String(u.soll) : '';
        pk.grund.value = u && u.art === 'abweichung' ? u.grund || '' : '';
      }
      pk.grundZeile.hidden = !(u && u.art === 'abweichung');
      pk.frueher.textContent = l.frueher || '';
      pk.frueher.hidden = !l.frueher;
      let hinweis = '';
      if (rechnet) hinweis = 'Die Bewertung läuft noch; dann lässt sich ein Urteil geben.';
      else if (l.punkte === null) hinweis = 'Diese Lösung lässt sich nicht bewerten (siehe oben). Ändere sie oder entferne sie; ohne Bewertung gibt es kein Urteil.';
      else if (!u) hinweis = `Die Lösung bekommt ${BP.punkteWort(l.punkte)} von ${l.hoechst}. Passt das?`;
      else if (u.art === 'abweichung' && !Number.isInteger(u.soll)) hinweis = 'Wie viele Punkte sollte die Lösung bekommen?';
      else if (u.art === 'abweichung' && u.soll === l.punkte) hinweis = 'So viele Punkte bekommt die Lösung schon: Dann passen sie.';
      else if (u.art === 'abweichung' && (u.soll < 0 || u.soll > l.hoechst)) hinweis = `Zwischen 0 und ${l.hoechst} Punkten.`;
      pk.hinweis.textContent = hinweis;
      // Unter den Feldern, damit nichts verspringt, wenn der Text nach der Bewertung erscheint.
      pk.erklaerung.textContent = rechnet ? '' : BP.erklaerung(l);
    }

    function setzeUrteil(u, ausEingabe) {
      const l = aktuelleLoesung();
      if (!l || l.punkte === null) return;
      l.urteil = u;
      l.frueher = null;
      zeichneUrteil(ausEingabe);
      aktualisiereAnzeige();
      meldeFortschritt();
    }

    const leseSoll = () => (pk.soll.value.trim() === '' ? null : Number(pk.soll.value));
    const abweichung = () => ({ art: 'abweichung', soll: leseSoll(), grund: pk.grund.value });
    if (pruefen) {
      pk.passt.addEventListener('change', () => setzeUrteil({ art: 'passt' }));
      pk.abweichung.addEventListener('change', () => { setzeUrteil(abweichung()); pk.soll.focus({ preventScroll: true }); });
      pk.soll.addEventListener('input', () => setzeUrteil(abweichung(), true));
      pk.grund.addEventListener('input', () => {
        const l = aktuelleLoesung();
        if (l && l.urteil && l.urteil.art === 'abweichung') l.urteil.grund = pk.grund.value;
      });
      pk.beschreibung.addEventListener('input', () => {
        const l = aktuelleLoesung();
        if (!l || l.art !== 'eigen') return;
        l.beschreibung = pk.beschreibung.value.trim() || 'Eigene Lösung';
        l.bearbeitet = true;
        l.seite.titel = l.beschreibung;
      });
    }

    // ---- Durchblättern, Übersicht ----
    function blaettere(richtung) {
      const l = aktuelleLoesung();
      const i = l ? loesungen.indexOf(l) + richtung : (richtung > 0 ? 0 : -1);
      if (i >= 0 && i < loesungen.length) wechsleSeite(loesungen[i].id);
    }

    function zustandsText(l) {
      if (l.punkte === null) return l.seite.rueckmeldung && l.seite.rueckmeldung.rechnet ? 'wird bewertet' : 'nicht bewertbar';
      return `${l.punkte} von ${l.hoechst} Punkten · ${BP.urteilText(l)}`;
    }

    function oeffneUebersicht() {
      const liste = h('ul', { class: 'le-pk-liste' });
      const eintrag = (name, text, zustand, id, klasse) => {
        const knopf = h('button', { type: 'button', class: `le-pk-eintrag ${klasse}`, 'data-id': id },
          h('span', { class: 'le-pk-eintrag-name', text: name }),
          h('span', { class: 'le-pk-eintrag-text', text }),
          h('span', { class: 'le-pk-eintrag-zustand', text: zustand }));
        knopf.addEventListener('click', () => { schliesseDialog(); wechsleSeite(id); });
        return h('li', null, knopf);
      };
      liste.append(eintrag('Muster', 'Musterlösung zum Vergleich', 'volle Punktzahl', 'muster', 'le-pk-e-muster'));
      for (const l of loesungen) {
        liste.append(eintrag(l.art === 'probe' ? 'Probe' : 'Eigene', l.beschreibung, zustandsText(l),
          l.id, BP.urteilGilt(l) ? (l.urteil.art === 'passt' ? 'le-pk-e-passt' : 'le-pk-e-soll') : 'le-pk-e-offen'));
      }
      const zu = h('button', { type: 'button', class: 'le-knopf', text: 'Schließen' });
      zu.addEventListener('click', schliesseDialog);
      oeffneDialog('Übersicht der Lösungen', h('div', { class: 'le-dialog-inhalt' },
        probenFertig ? null : h('p', { class: 'le-frage-text', text: 'Die Probelösungen werden noch berechnet.' }),
        liste, h('div', { class: 'le-form-knoepfe' }, zu)), true);
      const aktuell = liste.querySelector(`[data-id="${seite.id}"]`);
      (aktuell || liste.querySelector('button')).focus({ preventScroll: true });
    }

    // ---- Eigene Lösungen ----
    function legeEigeneAn(name, schaltung) {
      const l = BP.eigene(`Eigene Lösung ${++eigeneZaehler}${name ? ` (${name})` : ''}`, schaltung);
      l.bearbeitet = true;
      loesungen.push(l);
      neueSeiteFuer(l);
      wechsleSeite(l.id);
      zeigeMeldung('Eigene Lösung angelegt. Sie lässt sich ändern; die Bewertung rechts folgt jeder Änderung.', false);
      pk.beschreibung.focus({ preventScroll: true });
      pk.beschreibung.select();
      meldeFortschritt();
    }

    function oeffneNeueLoesung() {
      const aktuell = aktuelleLoesung();
      const wahl = (titel, hilfe, schaltung, name) => {
        const knopf = h('button', { type: 'button', class: 'le-knopf le-pk-wahl' }, h('strong', { text: titel }), h('span', { text: hilfe }));
        knopf.addEventListener('click', () => { schliesseDialog(); legeEigeneAn(name, schaltung); });
        return knopf;
      };
      const zu = h('button', { type: 'button', class: 'le-knopf', text: 'Abbrechen' });
      zu.addEventListener('click', schliesseDialog);
      const knoepfe = [
        wahl('Leer', 'Ohne Bausteine beginnen', { bloecke: [] }, ''),
        wahl('Von der Musterlösung', 'Die Musterlösung kopieren und verändern', klon(aufgabe.musterloesung), 'aus der Musterlösung'),
      ];
      if (aktuell) {
        knoepfe.push(wahl(aktuell.art === 'probe' ? 'Von der gezeigten Probelösung' : 'Von der gezeigten Lösung', aktuell.beschreibung,
          klon(seite.modell.schaltung()), `aus „${aktuell.beschreibung}“`));
      }
      oeffneDialog('Eigene Lösung hinzufügen', h('div', { class: 'le-dialog-inhalt le-pk-wahlen' },
        h('p', { class: 'le-frage-text', text: 'Womit soll die Lösung beginnen?' }), ...knoepfe, h('div', { class: 'le-form-knoepfe' }, zu)), false);
      knoepfe[0].focus({ preventScroll: true });
    }

    function entferneEigene() {
      const l = aktuelleLoesung();
      if (!l || l.art !== 'eigen') return;
      frage('Eigene Lösung entfernen', `„${l.beschreibung}“ wird mit ihrem Urteil entfernt. Das lässt sich nicht zurücknehmen.`, 'Entfernen', () => {
        const i = loesungen.indexOf(l);
        const nachbar = loesungen[i + 1] || loesungen[i - 1] || null;
        wechsleSeite(nachbar ? nachbar.id : 'muster');
        loesungen.splice(i, 1);
        satz.entferne(l.id);
        aktualisiereAnzeige();
        meldeFortschritt();
      });
    }

    // ---- Fertig und Abbrechen ----
    function fertigPruefen() {
      const hindernis = fertigHindernis();
      if (hindernis) {
        if (hindernis.ziel) wechsleSeite(hindernis.ziel.id);
        zeigeMeldung(`${hindernis.grund}${hindernis.ziel ? ': Hier fehlt das Urteil.' : '.'}`, true);
        return;
      }
      let ergebnis;
      try { ergebnis = BP.ergebnis(aufgabe, loesungen); } catch (fehler) { zeigeMeldung(fehler.message, true); return; }
      anKiLaeuft = true;
      zeigeMeldung('Die Urteile werden an die KI gegeben …', false);
      Promise.resolve().then(() => optionen.beiFertig(ergebnis)).then(
        () => { fertigGemeldet = true; },
        (f) => zeigeMeldung(`Die Urteile konnten nicht an die KI gegeben werden: ${f && f.message ? f.message : f} Sie bleiben hier erhalten; versuche es noch einmal.`, true),
      ).then(() => { anKiLaeuft = false; aktualisiereAnzeige(); });
    }

    function abbrechenPruefen() {
      const tu = () => Promise.resolve().then(() => optionen.beiAbbruch()).catch((f) => zeigeMeldung(`Das Abbrechen ist nicht gelungen: ${f && f.message ? f.message : f}`, true));
      if (!hatArbeit()) { tu(); return; }
      frage('Abbrechen', 'Die Urteile und eigenen Lösungen gehen verloren, und die KI bekommt nichts.', 'Verwerfen und abbrechen', tu);
    }

    if (pruefen) {
      pk.zurueck.addEventListener('click', () => blaettere(-1));
      pk.weiter.addEventListener('click', () => blaettere(1));
      pk.uebersicht.addEventListener('click', oeffneUebersicht);
      pk.neu.addEventListener('click', oeffneNeueLoesung);
      pk.entfernen.addEventListener('click', entferneEigene);
      pk.fertig.addEventListener('click', fertigPruefen);
      pk.abbrechen.addEventListener('click', abbrechenPruefen);
    }

    // ---- Start: gespeicherte Lösungen sofort, die Probelösungen in Stücken ----
    function starteProben() {
      let sucher;
      try { sucher = global.LogoPruef.probeSucher(aufgabe); } catch (fehler) { probeFehler = fehler.message; aktualisiereAnzeige(); return; }
      rechenStart = Date.now();
      const takt = () => {
        if (abgebaut) return;
        let ok;
        try { ok = sucher.weiter(30); } catch (fehler) { probeFehler = fehler.message; aktualisiereAnzeige(); return; }
        if (!ok) { aktualisiereKopf(); global.setTimeout(takt, 0); return; }
        probenKommen(sucher.ergebnis());
      };
      takt();
    }

    /** Die Probelösungen sind berechnet: Sie stehen vorn; gespeicherte Lösungen, die gleich aussehen, sind diese. */
    function probenKommen(proben) {
      const bisher = loesungen;
      const { loesungen: neu } = BP.fuehreZusammen(proben, bisher);
      for (const l of neu) {
        if (!l.seite) neueSeiteFuer(l);
        else if (l.art === 'probe') {
          // gespeicherte Lösung, die jetzt eine Probelösung ist: gesperrt, mit der Beschreibung des Plugins
          l.seite.modell.sperre();
          l.seite.titel = l.beschreibung;
        }
      }
      loesungen = neu;
      probenFertig = true;
      // Lag die Lehrkraft nur beim Vergleich (Musterlösung), geht es jetzt zur ersten Lösung.
      if (seite.id === 'muster' && loesungen.length) wechsleSeite(loesungen[0].id);
      else { lesen = seite.modell.nurLesen; zeichne(); zeichneUrteil(); }
      aktualisiereAnzeige();
      meldeFortschritt();
      bewerteWartende();
    }

    function startePruefen() {
      loesungen = BP.ausGegenproben(aufgabe).map(BP.ausGespeicherter);
      for (const l of loesungen) neueSeiteFuer(l);
      global.addEventListener('beforeunload', vorVerlassen);
      bewerteSeite(musterSeite);
      if (loesungen.length) wechsleSeite(loesungen[0].id);
      else { aktualisiereAnzeige(); zeichneUrteil(); }
      starteProben();
      wurzel.focus({ preventScroll: true });
    }

    // ---------------- Debug-Informationen kopieren ----------------
    const berichtVon = (rm) => (rm ? { schluessel: rm.schluessel, veraltet: !!rm.veraltet, rechnet: !!rm.rechnet, gewaehlteZeile: rm.aktiv, bericht: rm.bericht } : null);
    const seitenInfo = (s) => ({
      id: s.id, titel: s.titel || null, nurLesen: s.modell.nurLesen,
      schaltung: versuche(() => s.modell.schaltung()), antwort: versuche(() => s.modell.antwort()),
    });

    function debugSimulation() {
      if (!sim) return { laeuft: false };
      const z = sim.zustand;
      const signale = LogoSim.signale(sim.netz.eingaenge, z.maske);
      // Quellen der Pins als Text: null = unbeschaltet, sonst Eingang, Baustein oder fremder Eingang.
      const quelleText = (q) => (q === null ? null : q.art === 'e' ? `Eingang ${sim.netz.eingaenge[q.i].id}` : q.art === 'b' ? sim.netz.plan[q.i].id : 'fremder Eingang');
      return {
        laeuft: true,
        seite: seite.id,
        maske: z.maske,
        eingaenge: sim.netz.eingaenge.map((e, i) => ({ id: e.id, art: e.art, betaetigt: (z.maske >> i) & 1, signal: signale[i] })),
        bausteine: sim.netz.plan.map((b, j) => ({ id: b.id, typ: b.typ, quellen: b.quellen.map(quelleText), negEin: b.negEin, negAus: b.negAus, wert: z.werte[j] })),
        ausgaenge: sim.netz.ausgaenge.map((a) => ({ id: a.id, wert: z.werte[a.block] })),
        schwingt: !z.stabil,
        schwinger: z.schwinger,
        ablaufwiedergabe: sim.replay ? {
          zeile: sim.replay.zeile, text: sim.replay.text, schritt: sim.replay.schritt, start: sim.replay.start,
          ablauf: sim.replay.ablauf, gegenbeispiel: sim.replay.gegenbeispiel,
        } : null,
      };
    }

    function debugAbschnitte() {
      const ansicht = erstellen ? 'Erstellmodus (Aufgabe erstellen oder ändern)' : pruefen ? 'Bewertung prüfen' : 'Nachbewerten (Versuch, nur lesen)';
      const ort = global.location;
      const abschnitte = [
        ['Allgemein', () => ({
          ansicht,
          zeitpunkt: new Date().toISOString(),
          browser: global.navigator ? global.navigator.userAgent : null,
          adresse: ort ? `${ort.pathname}${ort.search}` : null,
          version: optionen.version || null,
          editorModus: modusName,
          angezeigteSeite: seite.id,
          nurLesen: lesen,
          zoom,
          statusmeldung: meldung || null,
          ...(erstellen ? { kopfmeldung: kopfMeldung || null, veraendertSeitSpeichern: veraendert(), anKiLaeuft } : {}),
        })],
        ['Aufgabe', () => (erstellen ? entwurf.exportiere() : aufgabe)],
        ['Angezeigte Seite: Schaltung', () => seitenInfo(seite)],
        ['Weitere Seiten', () => satz.liste.filter((s) => s !== seite && !loesungVon(s)).map(seitenInfo)],
        ['Simulation', debugSimulation],
        ['Bewertung der angezeigten Seite', () => berichtVon(seite.rueckmeldung)],
      ];
      if (pruefen) {
        abschnitte.push(['Bewertung prüfen: Lösungen', () => ({
          fortschritt: { gesamt: loesungen.length, offen: BP.offene(loesungen).length, berechnet: probenFertig },
          probeFehler: probeFehler || null,
          rechenSekunden: probenFertig ? null : Math.round((Date.now() - rechenStart) / 1000),
          fertigGemeldet,
          gezeigteLoesung: (aktuelleLoesung() || {}).id || null,
          loesungen: loesungen.map((l) => ({
            id: l.id, art: l.art, beschreibung: l.beschreibung,
            urteil: l.urteil, urteilText: BP.urteilText(l), urteilGilt: BP.urteilGilt(l),
            punkte: l.punkte, hoechstpunkte: l.hoechst, angerechnet: l.angerechnet, korrektur: l.korrektur || null,
            frueher: l.frueher, gespeichert: l.gespeichert, bearbeitet: !!l.bearbeitet,
            schaltung: versuche(() => l.seite.modell.schaltung()), antwort: versuche(() => l.seite.modell.antwort()),
            bewertung: berichtVon(l.seite.rueckmeldung),
          })),
        })]);
      }
      abschnitte.push(['Letzte Fehler der Seite', () => letzteFehler.slice()]);
      return abschnitte;
    }

    const debugKnopfText = debugKnopf.textContent;
    let debugTimer = null;
    function debugKopiert() {
      debugKnopf.textContent = 'Kopiert ✓';
      zeigeMeldung('Debug-Informationen in die Zwischenablage kopiert: In das Gespräch mit der KI einfügen.', false);
      global.clearTimeout(debugTimer);
      debugTimer = global.setTimeout(() => { debugKnopf.textContent = debugKnopfText; }, 2500);
    }
    debugKnopf.addEventListener('click', () => {
      kopiereText(debugText(debugAbschnitte()), 'Debug-Informationen kopieren', debugKopiert);
    });

    // ---------------- Schnittstelle ----------------
    const seiteMitId = (id) => {
      const x = id === undefined ? eigen : satz.finde(id);
      if (!x) throw new Error(`Unbekannte Seite „${id}“ (${seiten.map((y) => y.id).join(', ')}).`);
      return x;
    };
    const editor = {
      aufgabe,
      /** Schaltung der eigenen Lösung (mit `id` einer anderen Seite deren Schaltung). */
      schaltung: (id) => seiteMitId(id).modell.schaltung(),
      /** Antwort für den Prüfkern: immer die eigene Lösung, nie die Musterlösung. */
      antwort: () => eigen.modell.antwort(),
      /** Stand der eigenen Lösung zum Speichern: { logo_stand, titel, eingaenge, ausgaenge, schaltung }. */
      stand: standObjekt,
      /** Lädt einen gespeicherten Stand (Text einer HTML-Seite oder JSON); gibt { ok, meldung } zurück. */
      ladeStand,
      /** Lesemodus aktiv? */
      nurLesen: () => lesen,
      /** Schaltet in den Lesemodus (nicht umkehrbar); mit anzeige.feedback öffnet sich die Rückmeldung. */
      sperre: sperreEditor,
      /** Lädt eine Schaltung in die eigene Lösung (mit `id` in eine andere Seite) und zeigt sie. */
      lade(schaltung, id) {
        if (lesen) return false;
        wechsleSeite(seiteMitId(id).id);
        setzeModus('bearbeiten');
        modell.lade(schaltung);
        auswahl = null;
        zoom = 1;
        flaeche.scrollLeft = 0; flaeche.scrollTop = 0;
        geaendert();
        einpassen(true);          // sonst müsste man waagerecht scrollen
      },
      modus(neu) {
        if (neu !== undefined) setzeModus(neu);
        return modusName;
      },
      /** Angezeigte Seite: 'eigen' oder 'muster'; mit Argument umschalten. */
      seite(neu) {
        if (neu !== undefined) wechsleSeite(neu);
        return seite.id;
      },
      zoom(neu) {
        if (neu !== undefined) setzeZoom(neu);
        return zoom;
      },
      einpassen: () => einpassen(false),
      /** Wie der Knopf „Lösung prüfen“ (nur mit anzeige.feedback); gibt den Bericht zurück. */
      pruefe: pruefeLoesung,
      // Nur im Erstellmodus
      /** Die Entwurfsdatei (Aufbau: siehe Entwurf.exportiere) als Objekt, ohne zu speichern. */
      entwurf: () => (erstellen ? entwurf.exportiere() : null),
      /** Gibt es Änderungen, die noch nicht für die KI gespeichert sind? */
      veraendert,
      /** Läuft gerade ein Ziehen (Baustein, Leitung, Rahmen, aus der Leiste)? Dann wartet eine Änderung der KI. */
      zieht: () => !!aktion || !!leistenZug,
      /** Übernimmt einen vollständigen Entwurf der KI (siehe uebernimmKiEntwurf). */
      uebernimmEntwurf: uebernimmKiEntwurf,
      /** Zeigt eine Meldung im Kopfbereich (Erstellmodus). */
      meldung: (text, fehler) => setzeKopfMeldung(text, fehler),
      /** Baut den Editor ab (entfernt die Warnung beim Verlassen der Seite). */
      beende,
      // Nur im Modus „Bewertung prüfen“ (für Tests und Bildschirmfotos)
      pruefen: pruefen ? {
        loesungen: () => loesungen.map(({ seite: _s, ...rest }) => rest),
        bereit: () => probenFertig && !probeFehler,
        zeige: (id) => wechsleSeite(id),
        urteil: (id, u) => { wechsleSeite(id); setzeUrteil(u); },
        /** Lädt eine Schaltung in die gezeigte eigene Lösung, wie eine Änderung der Lehrkraft. */
        lade: (schaltung) => { if (lesen) return false; modell.lade(schaltung); geaendert(); return true; },
      } : null,
    };

    zeichne();
    einpassen(true);              // eine breite Ausgangsstellung soll nicht waagerecht scrollen lassen
    seite.gezeigt = true;
    if (lesen && kannPruefen()) pruefeLoesung();     // nach der Abgabe steht die Rückmeldung sofort da
    if (erstellen && optionen.einfuehrung === true) zeigeEinfuehrung();
    if (pruefen) startePruefen();
    if ((erstellen || pruefen) && typeof optionen.beiStart === 'function') {
      try { optionen.beiStart(editor); } catch (fehler) { console.error('LogoEditor: beiStart', fehler); }
    }
    return editor;
  }

  const LogoEditor = {
    starte,
    // Debug-Informationen und die Frage, wer den Knopf sieht (Test ohne Browser: test/logik/editor_debug_test.dart)
    debugText, debugKnopfSichtbar,
    // Für die STACK-Frage und die heruntergeladene Seite (stack_frage.dart, stack_quellen.dart)
    standErzeugen, standLesen, standAlsText, standAlsSkript, seiteAlsHtml, dateiname,
    // Für die Papierfassung (druck_fassung.dart)
    druckBausteine, druckVorlage,
    // Nur für Tests ohne Browser
    _modell: {
      Modell, neu: (aufgabe) => new Modell(aufgabe), FORMEN, wegBerechnen, routeLeitungen, verzweigungen, raster, LAYOUT,
      Seiten, ausdruckGroessen, spieleAblauf, zeitdiagramm, kastenVon, rueckmeldungAnzeige, standErzeugen, standLesen, standAlsText, standAlsSkript, seiteAlsHtml, STAND_ANFANG, STAND_ENDE,
      // Erstellmodus
      ErstellModell, Entwurf, dateiname, formatiereJson, EINGANG_NUMMERN, AUSGANG_NUMMERN,
    },
  };
  global.LogoEditor = LogoEditor;
  if (typeof module === 'object' && module.exports) module.exports = LogoEditor;
})(typeof window !== 'undefined' ? window : globalThis);
