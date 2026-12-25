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
 *                       angeordnet; die Ansicht passt sich an, wenn die Schaltung sonst breiter als die Fläche wäre.
 *                       Eine Schleife ohne Merker oder Ausgang lädt es nicht (Meldung, Ergebnis false)
 *   editor.seite(id)    'eigen' | 'muster' zeigen (im Erstellmodus mit Anforderungen auch 'probe', die Seite
 *                       „Ausprobieren“); ohne Argument die angezeigte Seite lesen. schaltung(id) und lade(s, id)
 *                       nehmen ebenfalls eine Seite
 *   editor.pruefe()     wie der Knopf „Lösung prüfen“ (nur mit anzeige.feedback); gibt den Bericht zurück
 *                       Im Lesemodus mit Anforderungen und LogoPruef (abgegebener Versuch) rechnet der Editor auch ohne
 *                       anzeige.feedback die Auswertung und zeigt Punkte und Rückmeldung (Nachbewerten durch die Lehrkraft)
 *   editor.modus(m)     'bearbeiten' | 'simulation' setzen; ohne Argument den Modus lesen
 *   editor.zoom(z)      Zoomstufe setzen (1 = 100 %); ohne Argument lesen
 *   editor.einpassen()  Zoom und Ausschnitt so wählen, dass die ganze Schaltung sichtbar ist
 *   beiAenderung        wird nach jeder Änderung einer Seite aufgerufen (Argument 2: ihre Id; nicht im
 *                       Simulationsmodus, nicht beim Start, beim Verschieben erst nach dem Loslassen)
 *   editor.stand()      der Stand der eigenen Lösung zum Speichern (standErzeugen); editor.ladeStand(text, name) liest
 *                       einen gespeicherten Stand (HTML-Seite oder JSON) und lädt ihn, wenn er zur Aufgabe gehört (im
 *                       Erstellmodus auf die gezeigte Seite, auch aus einer anderen Aufgabe)
 *   editor.sperre()     schaltet in den Lesemodus (siehe nurLesen); nicht umkehrbar
 *
 * Weitere Optionen von starte (alle freiwillig):
 *   nurLesen            true: Lesemodus. Keine Änderung der Schaltung (keine Bausteinleiste, kein Ziehen, Verbinden,
 *                       Löschen, Negieren, Rückgängig, keine Eigenschaften, kein Laden), kein Kontextmenü; Verschieben
 *                       der Ansicht, Zoom und Simulation bleiben. Mit anzeige.feedback öffnet sich die Rückmeldung sofort.
 *   lesenHinweis        Text des Bandes oben im Lesemodus (Vorgabe: „Abgegeben – nur Ansicht und Simulation“)
 *   stand               Schaltung, mit der die eigene Lösung beginnt (statt der Ausgangsstellung)
 *   fremdeWerte         true: reine Anzeige für eine Hostseite, die das Programm selbst rechnet. Der Editor steht im Lesemodus und
 *                       besteht nur aus der Fläche (keine Leisten, Bänder und Tasten, keine eigene Simulation); Schieben, Zoom und
 *                       einpassen() bleiben, der Zoom reicht weiter hinunter. Nur dann gibt es
 *                       editor.setzeWerte(werte): zeichnet die Signale { 'I1': 1, 'B1': 0, 'Q1': 1, … }, je Nummer eines Eingangs
 *                       und je Id eines anderen Bausteins 0 oder 1; was fehlt, bleibt ohne Signal, null zeigt gar keine
 *   fuellen             true: der Editor füllt die Höhe seines Behälters (sonst 62 % der Fensterhöhe)
 *   dateiErzeugen       Funktion (stand) → { name, text, mime } für „Speichern“ im Menü „Datei“ (nur mit anzeige.export); fehlt
 *                       sie, speichert der Editor den Stand als JSON; null: Speichern geht hier nicht, der Menüpunkt fehlt.
 *                       Den Dateinamen wählt die Person selbst, aus `name` kommt nur die Endung (ablage.js)
 *   vollbild            true: Knopf „Vollbild“ in der Gruppe „Ansicht“ (nur Lösungsmodus). Er erscheint nur, wo der Browser Vollbild
 *                       erlaubt (document.fullscreenEnabled; ein Rahmen braucht dafür allowfullscreen), sonst fehlt er ganz.
 *                       Der Editor füllt dann den Bildschirm; Esc oder derselbe Knopf („Vollbild beenden“) kehrt zurück.
 *   beiDownload         Funktion ({ ok, fehler }) nach jedem Speicherversuch, nicht nach einem Abbruch (Diagnose)
 *   beiFertig           nur Erstellmodus: Funktion (entwurf) → Promise. Mit ihr heißt der Menüpunkt „Fertig – an die KI geben“
 *                       (statt „Speichern“) und gibt den Entwurf (Aufbau: Entwurf.exportiere) an die Funktion statt in den Download-Ordner;
 *                       lehnt das Promise ab, bleibt der Entwurf stehen und der Fehler erscheint in der Meldung
 *   beiAbbruch          nur Erstellmodus: Funktion () → Promise. Mit ihr gibt es einen Knopf „Abbrechen“ (fragt bei
 *                       Änderungen vorher nach)
 *   warnungBeimVerlassen nur Erstellmodus: true lässt den Browser warnen, wenn die Seite mit ungespeicherten Änderungen
 *                       verlassen wird. Die Hostseite setzt es; `editor.beende()` nimmt den Hörer wieder ab.
 *
 * Knopf „Debug-Informationen kopieren“ (rechts in der Statuszeile): im Erstellmodus sichtbar, auf Seiten
 *                       für Lernende erst nach fünfmaligem Betätigen der Statuszeile (debugKnopfSichtbar). Option
 *                       `version` (Text) steht darin.
 *
 * Werkzeugleiste: links das Menü „Datei“, dann feste Gruppen (Bearbeiten, Ansicht, im Erstellmodus Seitenwahl,
 * Prüfen), rechts die Simulation. Das Menü hat im Lösungsmodus „Öffnen …“ und „Speichern“ (anzeige.export), „In
 * Zwischenablage kopieren“ und „Aus Zwischenablage laden“ (anzeige.zwischenablage); im Erstellmodus Neu, Öffnen …,
 * Beispiel öffnen, Speichern und immer die beiden Einträge der Zwischenablage, dort für die gezeigte Seite. Ohne Einträge
 * gibt es kein Menü.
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

  const EditorTeile = global.EditorTeile;
  if (!EditorTeile) throw new Error('LogoEditor: EditorTeile (gemeinsam/editor/grund.js) muss vorher geladen sein.');
  const { klemme, textBreite, klon, dateiname, einzeilig, formatiereJson, dom, Verlauf, ablage, debug, Menue, Dialog, Ansicht, Auswahl, AblageOberflaeche } = EditorTeile;
  const EditorSeiten = EditorTeile.Seiten;
  // Die Reihenfolge der gemeinsamen Dateien steht in lib/core/web/gemeinsame_quellen.dart.
  if (!dom || !Verlauf || !EditorSeiten || !ablage || !debug || !Menue || !Dialog || !Ansicht || !Auswahl || !AblageOberflaeche || !EditorTeile.leiste) {
    throw new Error('LogoEditor: Die gemeinsamen Editor-Dateien (gemeinsam/editor/) müssen vorher geladen sein.');
  }
  const { h, s, fange, pfad, ohneBrowser } = dom;
  const { symbolKnopf, bearbeitenKnoepfe, ansichtKnoepfe, gruppe, werkzeugleiste: baueWerkzeugleiste, seitenband, statusleiste, Statuszeile } = EditorTeile.leiste;
  const { letzteFehler, versuche, debugKnopfSichtbar, DEBUG_KLICKS, DEBUG_FENSTER_MS } = debug;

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
  const PIN_TREFFER = 12;   // Trefferradius um einen Pin in Bildschirmpixeln (in jeder Zoomstufe)
  const { ZOOM_MIN, ZOOM_MAX } = Ansicht;     // die Grenzen des Zooms stehen in gemeinsam/editor/ansicht.js
  const DOPPELKLICK_MS = 500;       // Zeit für den zweiten Klick der Pin-Negation
  const FREMD_ZOOM_MIN = 0.1;       // so klein wird die reine Anzeige (Option fremdeWerte), damit auch ein großes Programm hineinpasst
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
    { name: 'Ein- und Ausgänge, Merker', typen: ['I', 'Q', 'M'] },
    { name: 'Grundfunktionen', typen: ['AND', 'OR', 'NOT', 'NAND', 'NOR', 'XOR'] },
    { name: 'Sonderfunktionen', typen: ['RS'] },
  ];
  const TYPNAMEN = { I: 'Eingang (I)', Q: 'Ausgang (Q)', M: 'Merker (M)', AND: 'AND', OR: 'OR', NOT: 'NOT', NAND: 'NAND', NOR: 'NOR', XOR: 'XOR', RS: 'RS-Flipflop' };
  const TYPINFO = {
    I: 'Eingang: Taster oder Schalter der Anlage',
    Q: 'Ausgang: Gerät der Anlage, zum Beispiel ein Motorschütz',
    M: 'Merker: gibt sein Signal weiter; eine Rückführung braucht einen Merker oder Ausgang dazwischen',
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
   *   Merker    {id: 'M1', typ: 'M', ein: [quelle|null], x, y}       (id = Nummer M1–M7, ohne Name und Negation)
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
      this.verlauf = new Verlauf(() => this.momentaufnahme(), (text) => this.stelleWieder(text));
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

    // ---------------- Gesperrte Vorgabe ----------------
    // Mit aufgabe.vorgabe_gesperrt können Lernende die Ausgangsstellung nicht ändern. In der Schaltung steht davon
    // nichts: Ein Knoten ist gesperrt, wenn seine Id zur Ausgangsstellung gehört (so, wie `lade` sie aufbaut, auch die
    // Eingänge und Ausgänge, die sie nur nennt), ein Eingangspin, wenn die Ausgangsstellung dort eine Quelle hat, und
    // die Negationen eines gesperrten Bausteins sind es auch. Freie Pins, auch an gesperrten Bausteinen, dürfen
    // verdrahtet werden. Gesperrt wird nur, was die Ausgangsstellung hergibt; die Bewertung kennt die Sperre nicht.

    /** Die Knoten der Ausgangsstellung nach Id, wenn die Aufgabe die Sperre hat, sonst eine leere Tabelle. */
    _vorgabe() {
      if (!this._vorgabeKnoten) {
        const a = this.aufgabe || {};
        const stand = a.vorgabe_gesperrt === true && a.ausgangsstellung && typeof a.ausgangsstellung === 'object' ? a.ausgangsstellung : null;
        this._vorgabeKnoten = new Map(stand ? this._aufbau(stand).bloecke.map((b) => [b.id, b]) : []);
      }
      return this._vorgabeKnoten;
    }

    /** Hebt die Sperre dieses Modells auf (Seiten, die nicht die eigene Lösung sind). */
    entsperre() { this._vorgabeKnoten = new Map(); }

    /** Gehört der Knoten zur gesperrten Vorgabe? */
    istFest(id) { return this._vorgabe().has(id); }

    /** Hat die gesperrte Vorgabe am Eingangspin `pin` des Knotens eine Quelle? Dann ist der Pin gesperrt. */
    istFestPin(id, pin) {
      const v = this._vorgabe().get(id);
      return !!v && v.ein[pin] !== undefined && v.ein[pin] !== null;
    }

    /** Wie die Meldungen einen Knoten nennen: „Eingang I1“, „Ausgang Q1“, „Merker M1“, „Baustein B001 (AND)“. */
    knotenName(b) {
      if (b.typ === 'I') return 'Eingang ' + b.eingang;
      if (b.typ === 'Q') return 'Ausgang ' + b.id;
      if (b.typ === 'M') return 'Merker ' + b.id;
      return `Baustein ${b.id} (${TYPNAMEN[b.typ] || b.typ})`;
    }

    /**
     * Der Satz, der sagt, dass die Handlung `tat` ('verschieben', 'löschen', 'umbeschriften', 'ändern') an den gesperrten
     * Knoten unter `ids` nicht geht; leer, wenn keiner davon gesperrt ist.
     */
    festSatz(ids, tat) {
      const fest = ids.filter((id) => this.istFest(id));
      if (!fest.length) return '';
      const erster = this.knoten(fest[0]);
      const wer = erster ? this.knotenName(erster) : fest[0];
      return fest.length === 1
        ? `„${wer}“ gehört zur gesperrten Ausgangsstellung und lässt sich nicht ${tat}.`
        : `„${wer}“ und ${fest.length - 1} weitere Teile gehören zur gesperrten Ausgangsstellung und lassen sich nicht ${tat}.`;
    }

    /** Satz für einen gesperrten Pin: Leitung oder Negation an einem Baustein der Vorgabe. */
    festPinSatz(id, tat) {
      const b = this.knoten(id);
      return `Die Leitung an „${b ? this.knotenName(b) : id}“ gehört zur gesperrten Ausgangsstellung und lässt sich nicht ${tat}.`;
    }

    /**
     * Was an der Schaltung `s` von der gesperrten Vorgabe abweicht, als Satz; null, wenn nichts abweicht oder die Aufgabe
     * die Sperre nicht hat. Verglichen werden Art, Nummer, Negationen und die Quellen an den gesperrten Pins, nicht die
     * Lage und nicht, was an freien Pins hängt.
     */
    vorgabeAbweichung(s) {
      const vorgabe = this._vorgabe();
      if (!vorgabe.size) return null;
      const da = new Map(this._aufbau(s).bloecke.map((b) => [b.id, b]));
      const fehlt = [], anders = [];
      for (const [id, v] of vorgabe) {
        const g = da.get(id);
        if (!g) { fehlt.push(this.knotenName(v)); continue; }
        const gleich = g.typ === v.typ && g.eingang === v.eingang
          && JSON.stringify(g.negEin || null) === JSON.stringify(v.negEin || null) && !!g.negAus === !!v.negAus
          && v.ein.every((q, i) => q === null || g.ein[i] === q);
        if (!gleich) anders.push(this.knotenName(v));
      }
      if (!fehlt.length && !anders.length) return null;
      const teile = [];
      if (fehlt.length) teile.push(fehlt.slice(0, 3).join(', ') + (fehlt.length > 3 ? ` und ${fehlt.length - 3} weitere` : '') + (fehlt.length === 1 ? ' fehlt' : ' fehlen'));
      if (anders.length) teile.push(anders.slice(0, 3).join(', ') + (anders.length > 3 ? ` und ${anders.length - 3} weitere` : '') + (anders.length === 1 ? ' ist anders' : ' sind anders'));
      return 'Die gesperrte Ausgangsstellung der Aufgabe ist darin verändert: ' + teile.join('; ') + '.';
    }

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
    // Die Klasse Verlauf (gemeinsam/editor/verlauf.js) führt die Schritte; das Modell liefert und setzt die Momentaufnahme.
    momentaufnahme() {
      return JSON.stringify({ b: this.bloecke, s: this.einstellungen, z: this.zaehler, e: this.zaehlerE });
    }
    stelleWieder(text) {
      const d = JSON.parse(text);
      this.bloecke = d.b; this.einstellungen = d.s; this.zaehler = d.z; this.zaehlerE = d.e;
    }
    merke() { return this.verlauf.merke(); }
    verbuche(vorher) { return this.verlauf.verbuche(vorher); }
    buche(aenderung) { return this.verlauf.buche(aenderung); }
    vergissVerlauf() { this.verlauf.vergiss(); }
    kannRueckgaengig() { return this.verlauf.kannRueckgaengig(); }
    kannWiederholen() { return this.verlauf.kannWiederholen(); }
    rueckgaengig() { return !this.nurLesen && this.verlauf.rueckgaengig(); }
    wiederholen() { return !this.nurLesen && this.verlauf.wiederholen(); }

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

    /** Die kleinste Merkernummer (M1–M7), die noch nicht auf der Fläche liegt; null, wenn alle liegen. */
    freierMerker() {
      return MERKER_NUMMERN.find((id) => !this.knoten(id)) || null;
    }

    /**
     * Die Nummern, die ein Ein- oder Ausgang oder ein Merker `id` annehmen kann: seine eigene und die, die noch nicht auf der Fläche
     * liegen, in der Reihenfolge der Nummern.
     */
    freieNummern(id) {
      const b = this.knoten(id);
      if (!b || (b.typ !== 'I' && b.typ !== 'Q' && b.typ !== 'M')) return [];
      if (b.typ === 'Q') return this.ausgangIds.filter((n) => n === id || !this.knoten(n));
      if (b.typ === 'M') return MERKER_NUMMERN.filter((n) => n === id || !this.knoten(n));
      const belegt = this._belegteEingaenge();
      return this.eingangIds.filter((n) => n === b.eingang || !belegt.has(n));
    }

    /**
     * Legt einen Baustein, einen Eingang ('I'), einen Ausgang ('Q') oder einen Merker ('M') an. Ein Eingang, Ausgang oder Merker bekommt die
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
      if (typ === 'M') {
        const nr = this.freierMerker();
        if (!nr) return null;
        return this.buche(() => { this.bloecke.push({ id: nr, typ: 'M', ein: [null], ...pos }); return nr; });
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
      if (this.nurLesen || this.istFest(id)) return false;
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
      const ids = Object.keys(ursprung).filter((id) => !this.istFest(id));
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
      if (z.ein[pin] === quelle || this.istFestPin(ziel, pin)) return false;
      if (this.schleifeOhneMerker(quelle, { ziel, pin })) return false;
      return this.buche(() => { z.ein[pin] = quelle; return true; });
    }

    /**
     * Schlösse die Leitung von `quelle` an den Pin `nach` ({ziel, pin}) eine Schleife, die über keinen Merker und keinen
     * Ausgang führt? Dann die Bausteine dieser Schleife (Ids), sonst null. `von` ({ziel, pin}, freiwillig) wird dabei
     * frei (Umhängen). Weil `lade` keine solche Schaltung annimmt, kann nur die neue Leitung eine schließen. Geprüft wird
     * mit derselben Regel wie in der Bewertung (LogoSim).
     */
    schleifeOhneMerker(quelle, nach, von) {
      const bloecke = this.schaltung().bloecke.map((b) => ({ ...b, ein: (b.ein || []).slice() }));
      const finde = (id) => bloecke.find((b) => b.id === id);
      if (von && finde(von.ziel)) finde(von.ziel).ein[von.pin] = null;
      if (!finde(nach.ziel)) return null;
      finde(nach.ziel).ein[nach.pin] = quelle;
      return LogoSim.rueckfuehrungenOhneMerker(bloecke).find((k) => k.includes(nach.ziel) && k.includes(quelle)) || null;
    }

    trenne(ziel, pin) {
      if (this.nurLesen) return false;
      const z = this.zielObjekt(ziel);
      if (!z || z.ein[pin] === undefined || z.ein[pin] === null || this.istFestPin(ziel, pin)) return false;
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
      if (this.istFestPin(von.ziel, von.pin) || this.istFestPin(nach.ziel, nach.pin)) return false;
      if (this.schleifeOhneMerker(quelle, nach, von)) return false;
      return this.buche(() => { zv.ein[von.pin] = null; zn.ein[nach.pin] = quelle; return true; });
    }

    /**
     * Schaltet die Negation eines Pins eines Bausteins um: art 'ein' (pin = Nummer ab 0) oder 'aus'.
     * An Eingängen und Ausgängen der Aufgabe (I, Q) gibt es keine Negation. Rückgängig-fähig.
     */
    negiere(id, art, pin) {
      if (this.nurLesen) return false;
      const b = this.bloecke.find((o) => o.id === id);
      if (!b || !FORMEN[b.typ] || this.istFest(id)) return false;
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
      const weg = new Set(ids.filter((id) => !this.istFest(id) && this.bloecke.some((b) => b.id === id)));
      if (!weg.size) return 0;
      this.buche(() => {
        this.bloecke = this.bloecke.filter((b) => !weg.has(b.id));
        for (const o of this.bloecke) o.ein = o.ein.map((q) => (weg.has(q) ? null : q));
      });
      return weg.size;
    }

    // ---------------- Nummer, Name, Schaltverhalten ----------------
    /** Nummer eines Eingangs-, Ausgangs- oder Merkerknotens (I3, Q1, M2). */
    nummerVon(id) {
      const b = this.knoten(id);
      return !b ? null : b.typ === 'I' ? b.eingang : b.typ === 'Q' || b.typ === 'M' ? b.id : null;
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
      if (this.nurLesen || this.bloecke.some((b) => this.istFest(b.id) && this.nummerVon(b.id) === nummer)) return false;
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
     * Gibt einem Eingangs-, Ausgangs- oder Merkerknoten eine andere Nummer (ohne Verlaufseintrag), und zwar nur eine, die
     * noch nicht auf der Fläche liegt. Beim Ausgang und beim Merker ändert sich die Id; Leitungen, die vom Ausgang ausgehen, folgen. Gibt die
     * (neue) Id zurück, sonst null.
     */
    _nummer(id, nummer) {
      const b = this.knoten(id);
      if (!b || !this.freieNummern(id).includes(nummer)) return null;
      if (nummer === this.nummerVon(id)) return id;
      // Ein Merker hat keine Einstellungen (Name, Beschreibung), die mitwandern könnten.
      if (b.typ !== 'M') this._uebertrageEinstellung(this.nummerVon(id), nummer);
      if (b.typ === 'I') {
        b.eingang = nummer;
        return id;
      }
      for (const o of this.bloecke) o.ein = o.ein.map((q) => (q === id ? nummer : q));
      b.id = nummer;
      return nummer;
    }

    /**
     * Ändert die Eigenschaften eines Eingangs, Ausgangs oder Merkers in einem Rückgängig-Schritt:
     * felder = {nummer?, name?, text?, art?} (beim Merker nur nummer); Name, Beschreibung und Schaltverhalten gelten dann für die (neue) Nummer.
     * Gibt die (neue) Id des Knotens zurück, bei ungültigen Angaben null (nichts geändert).
     */
    aendereEigenschaften(id, felder) {
      if (this.nurLesen) return null;
      const b = this.knoten(id);
      if (!b || (b.typ !== 'I' && b.typ !== 'Q' && b.typ !== 'M') || this.istFest(id)) return null;
      const vorher = this.merke();
      let neu = id;
      if (felder.nummer !== undefined) {
        neu = this._nummer(id, felder.nummer);
        if (neu === null) return null;
      }
      if (b.typ !== 'M' && (felder.name !== undefined || felder.art !== undefined || felder.text !== undefined)) this._einstellung(this.nummerVon(neu), felder);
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
     * Geometrie eines Knotens: {art: 'I'|'B'|'Q'|'M', id, typ, x, y, w, h, ein: [{x, y}], aus: {x, y}|null, unten, sperr}.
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
      if (b.typ === 'Q' || b.typ === 'M') {
        return {
          art: b.typ, id, typ: b.typ, x: b.x, y: b.y, w: AUSGANG.w, h: AUSGANG.h,
          ein: [{ x: b.x - PIN, y: b.y + AUSGANG.ein }],
          aus: { x: b.x + AUSGANG.w + PIN, y: b.y + AUSGANG.aus },   // Q und M dürfen Quelle sein (Rückführung)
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
        if (b.typ === 'Q' || b.typ === 'M') return { id: b.id, typ: b.typ, ein: b.ein.slice(), x: b.x, y: b.y };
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
     * und Quellen werden ausgelassen, die Reihenfolge bleibt; bekannt sind die Nummern I1–I8, Q1–Q4 und M1–M7, auch wenn
     * die Aufgabe sie nicht hat. Nennt eine Quelle direkt einen Eingang (ohne Eingangsbaustein), entsteht ein
     * Eingangsbaustein; nennt sie einen nicht gelegten Ausgang, entsteht ein unbeschalteter Ausgang. Fehlende Positionen werden automatisch
     * angeordnet. Rückgängig-fähig. Eine Schaltung mit einer Schleife ohne Merker oder Ausgang (`ladeFehler`) lädt sie
     * nicht: Dann bleibt alles, wie es war, und das Ergebnis ist false.
     */
    lade(s) {
      if (this.nurLesen) return false;
      const a = this._aufbau(s);
      if (LogoSim.rueckfuehrungenOhneMerker(a.bloecke).length) return false;
      const vorher = this.merke();
      const pos = a.pos;
      this.zaehler = a.zaehler;
      this.zaehlerE = a.zaehlerE;
      this.bloecke = a.bloecke;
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

    /**
     * Warum `lade` die Schaltung `s` ablehnen würde (Text für Lehrkraft und Lernende), sonst null. Abgelehnt wird eine
     * Schleife, die über keinen Merker und keinen Ausgang führt (ADR 0010), geprüft an dem, was `lade` daraus machte.
     */
    ladeFehler(s) {
      const kreise = LogoSim.rueckfuehrungenOhneMerker(this._aufbau(s).bloecke);
      return kreise.length ? kreise.map((k) => LogoSim.rueckfuehrungText(k)).join(' ') : null;
    }

    /** Was `lade` aus der Schaltung `s` macht, ohne etwas zu ändern: { bloecke, pos, zaehler, zaehlerE }; Positionen fehlen noch. */
    _aufbau(s) {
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
        } else if (b.typ === 'M') {
          if (!MERKER_NUMMERN.includes(b.id)) continue;
          k = { id: b.id, typ: 'M', ein: [null], x: 0, y: 0 };
        } else if (FORMEN[b.typ] && !ausg.has(b.id) && !MERKER_NUMMERN.includes(b.id)) {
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
      const zaehler = zahl(/^B(\d+)$/);
      let zaehlerE = zahl(/^E(\d+)$/);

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
          do { id = 'E' + (++zaehlerE); } while (ids.has(id) || eing.has(id) || ausg.has(id));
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
      const bloecke = vorn.concat(geladen, neuQ.sort((a, c) => this.ausgangIds.indexOf(a.id) - this.ausgangIds.indexOf(c.id)));
      return { bloecke, pos, zaehler, zaehlerE };
    }

    /** Fläche eines Knotens an Position `p` samt Rand für Pins, Beschriftung und eine Handbreit Luft (für freie Plätze). */
    _kasten(o, p) {
      const f = kastenVon(o.typ);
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

      // Merker stehen wie Bausteine in den Spalten: Sie sitzen meist mitten in einer Rückführung.
      const gatter = new Map(this.bloecke.filter((b) => FORMEN[b.typ] || b.typ === 'M').map((b) => [b.id, b]));
      // Höhe des Ausgangspins; bei Bausteinen die Mitte, deshalb laufen Leitungen zwischen einzeln stehenden Bausteinen gerade
      const ausHoeheVon = (id) => {
        const b = this.knoten(id);
        return !b ? 0 : kastenVon(b.typ).aus;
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
          const h = kastenVon(b.typ).h;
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
   * Die Seiten des Logikeditors: die gemeinsame Klasse (gemeinsam/editor/seiten.js) mit Logikmodellen als
   * Vorgabe und dem Schaltergedächtnis je Seite.
   */
  class Seiten extends EditorSeiten {
    constructor(aufgabe, mitMuster, optionen) {
      const o = optionen || {};
      super(aufgabe, mitMuster, { leererAnfang: () => ({ bloecke: [] }), ...o, name: 'LogoEditor', neuesModell: o.neuesModell || ((a) => new Modell(a)) });
    }
    _neu(id, titel, anfang, eigenesModell) {
      const seite = { ...super._neu(id, titel, anfang, eigenesModell), schalter: [] };
      // Nur die eigene Lösung beginnt mit der gesperrten Vorgabe; die Musterlösung ist eine freie Kopie.
      if (id !== 'eigen') seite.modell.entsperre();
      return seite;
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
  const MERKER_NUMMERN = LogoSim.MERKER_NUMMERN;
  /** Schaltverhalten eines neuen Eingangs und eines geladenen Eingangs ohne Angabe: Taster Schließer. */
  const ART_VORGABE = 'taster_schliesser';
  /** Die Seiten, die zur Aufgabe gehören; die Seite „Ausprobieren“ ('probe') gehört nicht dazu. */
  const AUFGABEN_SEITEN = ['eigen', 'muster'];
  /** Felder, die der Erstellmodus selbst bearbeitet; alle anderen Felder einer geladenen Aufgabe gehen unverändert durch. */
  const ENTWURF_FELDER = ['titel', 'aufgabentext', 'eingaenge', 'ausgaenge', 'anzeige', 'vorgabe_gesperrt', 'ausgangsstellung', 'musterloesung'];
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
      const vorher = { titel: this.titel, aufgabentext: this.aufgabentext, schalter: JSON.stringify(this.anzeige) + this.vorgabeGesperrt,
        ea: JSON.stringify(this.defs) + JSON.stringify(this.beschreibung), rest: JSON.stringify(this.rest) };
      const alteRest = Object.keys(this.rest);
      const { ausgang, muster } = this._liesFelder(quelle);
      for (const k of alteRest) delete this.aufgabe[k];
      Object.assign(this.aufgabe, this.rest);
      const felder = [];
      if (vorher.titel !== this.titel) felder.push('titel');
      if (vorher.aufgabentext !== this.aufgabentext) felder.push('aufgabentext');
      if (vorher.schalter !== JSON.stringify(this.anzeige) + this.vorgabeGesperrt) felder.push('schalter');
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

  // Die reinen Umwandlungen (Text, Skriptzeile, HTML-Seite) liegen in gemeinsam/editor/ablage.js; `standLesen` liest den Text wieder.
  const STAND_FORM = { variable: 'LOGO_STAND', anfang: STAND_ANFANG, ende: STAND_ENDE, behaelterId: 'logo-editor' };
  const standAlsText = ablage.standAlsText;
  const standAlsSkript = (stand) => ablage.standAlsSkript(stand, STAND_FORM);
  const seiteAlsHtml = (titel, quelle, stand) => ablage.seiteAlsHtml(titel, quelle, stand, STAND_FORM);

  /**
   * Liest einen Stand aus Text: eine heruntergeladene HTML-Seite (Stand zwischen den Markierungen), den Stand als
   * JSON oder eine bloße Schaltungs-JSON. Prüft, dass er zur Aufgabe gehört: gleicher Titel und gleiche Ein- und Ausgänge
   * (beim Stand), bzw. nur Nummern, die der Editor kennt (bei der bloßen Schaltung). Mit `optionen.andereAufgabe`
   * (Erstellmodus) gilt auch bei einem Stand nur die zweite Regel: Titel und Ein- und Ausgänge eines Entwurfs ändern sich
   * beim Bauen. Ergebnis { schaltung } oder { fehler }; bei abweichendem Titel dazu `fremderTitel`.
   */
  function standLesen(text, aufgabe, optionen) {
    const andereAufgabe = !!(optionen && optionen.andereAufgabe);
    let fremderTitel = '';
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
        if (andereAufgabe) fremderTitel = String(daten.titel || '');
        else return { fehler: 'Dieser Stand gehört zur Aufgabe „' + daten.titel + '“, nicht zu „' + (aufgabe.titel || '') + '“. Er wurde nicht geladen.' };
      }
      if (!andereAufgabe && (!gleich(daten.eingaenge, eIds) || !gleich(daten.ausgaenge, aIds))) {
        return { fehler: 'Die Ein- und Ausgänge dieses Stands passen nicht zu dieser Aufgabe (anderer Titel gleicher Aufgabe geändert?). Er wurde nicht geladen.' };
      }
    } else if (Array.isArray(daten.bloecke)) {
      schaltung = daten;
    } else {
      return { fehler: 'Der gespeicherte Stand hat ein unbekanntes Format (weder Stand noch Schaltung).' };
    }
    if (!schaltung || typeof schaltung !== 'object' || !Array.isArray(schaltung.bloecke)) return { fehler: 'Im gespeicherten Stand fehlt die Schaltung.' };
    // Nummern außerhalb von I1–I8, Q1–Q4 und M1–M7 kennt der Editor nicht (auch nicht als fremde Ein- und Ausgänge, die die Aufgabe
    // nicht hat): Eine solche Schaltung stammt von woanders und würde beim Laden still Teile verlieren.
    const bekannt = new Set(EINGANG_NUMMERN.concat(AUSGANG_NUMMERN, MERKER_NUMMERN));
    const fremd = new Set();
    for (const b of schaltung.bloecke) {
      if (!b || typeof b !== 'object') continue;
      const namen = [b.typ === 'I' ? b.eingang : b.typ === 'Q' || b.typ === 'M' ? b.id : null].concat(Array.isArray(b.ein) ? b.ein : []);
      for (const n of namen) if (typeof n === 'string' && /^[IQM]\d+$/.test(n) && !bekannt.has(n)) fremd.add(n);
    }
    if (fremd.size) return { fehler: 'Die Schaltung nennt ' + [...fremd].join(', ') + ', das der Editor nicht kennt (Eingänge I1–I8, Ausgänge Q1–Q4, Merker M1–M7). Sie gehört zu einer anderen Aufgabe und wurde nicht geladen.' };
    return fremderTitel ? { schaltung, fremderTitel } : { schaltung };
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
  /** CSS-Klasse für ein Signal: 1 rot, 0 dunkelblau, unbekannt (Bearbeitungsmodus) schwarz. */
  const sigKlasse = (w) => (w === 1 ? 'le-sig1' : w === 0 ? 'le-sig0' : '');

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

  /**
   * Ausgangsknoten ohne Kopfzeile: Kästchen mit Nummer („Q1“; ohne Nummer „Q“) und die Pins. Auch Vorlage in der Leiste.
   * Der Merker hat dasselbe Kästchen (`merker`: Klasse le-merker, ohne Nummer „M“).
   */
  function ausgangKoerper(einKlasse, ausKlasse, nummer, merker) {
    const g = s('g', { class: 'le-figur' + (merker ? ' le-merker' : '') });
    g.append(s('rect', { class: 'le-koerper', x: 0, y: 0, width: AUSGANG.w, height: AUSGANG.h, rx: 2 }));
    g.append(s('text', { class: 'le-buchstabe', x: AUSGANG.w / 2, y: AUSGANG.h / 2, dy: '0.35em', text: nummer || (merker ? 'M' : 'Q') }));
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
   * Merker M auf der Fläche: Kästchen mit Nummer wie ein Ausgang, ohne Kopfzeile (ein Merker hat keinen Namen).
   * o: {nummer, ein, aus, rot, gewaehlt, markiert ('' | 'normal' | 'stark')}.
   */
  function merkerFigur(b, o) {
    const g = s('g', {
      class: 'le-knoten le-merker-knoten' + (o.rot ? ' le-rot' : '') + (o.gewaehlt ? ' le-gewaehlt' : '') + (o.markiert ? ' le-markiert' : ''),
      'data-art': 'knoten', 'data-id': b.id, transform: `translate(${b.x} ${b.y})`,
    });
    if (o.markiert) g.append(markierung(AUSGANG.w, AUSGANG.h, o.markiert === 'stark'));
    if (o.gewaehlt) g.append(s('rect', { class: 'le-halo', x: -4, y: -4, width: AUSGANG.w + 8, height: AUSGANG.h + 8 }));
    g.append(ausgangKoerper(o.ein, o.aus, o.nummer, true));
    return g;
  }

  /**
   * Vorlage eines Typs für die Leiste und die Ziehfigur: {figur, box: [x, y, breite, höhe]} (viewBox).
   * Bausteine, Eingang I und Ausgang Q.
   */
  function vorlage(typ) {
    if (typ === 'I') return { figur: eingangKoerper('taster_schliesser', false), box: [-4, -4, EINGANG.w + PIN + 8, EINGANG.h + 8] };
    if (typ === 'Q') return { figur: ausgangKoerper(), box: [-PIN - 4, -4, AUSGANG.w + 2 * PIN + 8, AUSGANG.h + 8] };
    if (typ === 'M') return { figur: ausgangKoerper(null, null, null, true), box: [-PIN - 4, -4, AUSGANG.w + 2 * PIN + 8, AUSGANG.h + 8] };
    return { figur: bausteinFigur(typ, {}), box: [-12, -4, 84, FORMEN[typ].h + 8] };
  }

  // ------------------------------------------------------------------
  // Papierfassung: SVG zum Ausdrucken (Schwarz auf Weiß, ohne Browser)
  // ------------------------------------------------------------------
  // Der Rahmen steht auf einer Seite ohne editor.css und wird als Bild eingebunden: Die Datei bringt ihre
  // Stile mit. Den SVG-Namensraum setzt der Aufrufer (siehe SVG_NS in gemeinsam/editor/dom.js: keine Adresse im Code des Editors).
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

  /** Eigenständiges SVG (ohne Namensraum) auf weißer Fläche: Titel, Stil, Grundfläche, Inhalt. */
  const druckSvg = (titel, breite, hoehe, inhalt) => dom.druckSvg(DRUCK_STIL, titel, breite, hoehe, inhalt);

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
        } else if (b.typ === 'M') {
          inhalt.push(merkerFigur(b, { nummer: b.id }));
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
  // Der Text soll für sich allein reichen, damit ein Gespräch mit einer KI das Verhalten nachrechnen kann. Kopfzeile und
  // Felder stehen hier, das Zusammensetzen in gemeinsam/editor/debug.js; die Oberfläche (starte) liefert die Abschnitte.

  const DEBUG_KOPF = ['# Debug-Informationen LOGO-Editor', 'Jeder Abschnitt ist JSON. Schaltungen stehen im Dateiformat des Editors (neg_ein, neg_aus, Lage x/y); „antwort“ ist die Zahlenliste [bl, aus], die an den Prüfkern geht.'];
  const debugText = (abschnitte) => debug.debugText(DEBUG_KOPF, abschnitte);

  /** Felder der Aufgabe, die eine Seite für Lernende ohnehin zeigt (Anforderungen: ADR 0008). */
  const DEBUG_FELDER = ['titel', 'aufgabentext', 'eingaenge', 'ausgaenge', 'anforderungen', 'anzeige', 'ausgangsstellung'];
  const debugAufgabe = (aufgabe) => debug.nurErlaubte(aufgabe, DEBUG_FELDER);

  // ==================================================================
  // 4. Editor
  // ==================================================================
  function starte(container, aufgabe, optionen) {
    optionen = optionen || {};
    const kennung = EditorTeile.naechsteKennung();
    // Jeder Hörer an `document` oder `window` läuft über diese Liste; `beende` führt sie aus (mehrere Editoren auf einer Seite).
    const aufraeumer = [];
    // Erstellmodus: `aufgabe` ist dann eine Entwurfsdatei, eine aufgabe.json oder leer; der Editor arbeitet mit dem
    // Entwurf (zwei Seiten, Ein- und Ausgänge von der Lehrkraft) und sieht als Aufgabe immer dessen aktuellen Stand.
    const erstellen = optionen.modus === 'erstellen';
    const anKi = erstellen && typeof optionen.beiFertig === 'function';   // „Fertig – an die KI geben“ statt Datei im Download-Ordner
    const entwurf = erstellen ? new Entwurf(aufgabe) : null;
    if (erstellen) aufgabe = entwurf.aufgabe;
    const anzeige = aufgabe.anzeige || {};
    // Im Erstellmodus gibt es „Lösung prüfen“ und die Seite „Ausprobieren“ nur, wenn die Aufgabe schon Anforderungen hat.
    const mitFeedback = erstellen
      ? (aufgabe.anforderungen || []).length > 0 && !!(global.LogoPruef && global.LogoPruef.bericht)
      : anzeige.feedback === true;
    // Nachbewerten: Ohne den Schalter feedback gibt es kein „Lösung prüfen“. Ist die Lösung aber abgegeben (Lesemodus,
    // etwa der Versuch einer Lernenden, den die Lehrkraft öffnet), rechnet der Editor die vollständige Auswertung im
    // Browser aus und zeigt Punkte und Rückmeldung; die Lehrkraft trägt sie mit „Bewertung überschreiben“ ein.
    const nachbewertung = !erstellen && !mitFeedback && !!(global.LogoPruef && global.LogoPruef.bericht) && (aufgabe.anforderungen || []).length > 0;
    const kannPruefen = () => mitFeedback || (nachbewertung && lesen);
    const mitMuster = !erstellen && anzeige.musterloesung === true;
    const mitExport = !erstellen && anzeige.export === true;
    const mitZwischenablage = !erstellen && anzeige.zwischenablage === true;
    // Ohne allowfullscreen am Rahmen (etwa in der STACK-Frage) ist fullscreenEnabled falsch: Dann fehlt der Knopf, statt
    // eine Anfrage zu stellen, die der Browser ablehnt.
    const mitVollbild = !erstellen && optionen.vollbild === true && typeof document !== 'undefined' && document.fullscreenEnabled === true;
    const fremd = !erstellen && optionen.fremdeWerte === true;
    let fremdeWerte = null;      // was setzeWerte zuletzt bekam: Map(Eingangsnummer oder Baustein-Id → 0 | 1) oder null
    let lesen = !erstellen && (fremd || optionen.nurLesen === true);   // Lesemodus; editor.sperre() schaltet später dorthin um
    if (!erstellen && mitFeedback && !(global.LogoPruef && global.LogoPruef.bericht)) {
      throw new Error('LogoEditor: Für anzeige.feedback muss LogoPruef (kern/logo-pruef.js) vorher geladen sein.');
    }
    if (mitMuster && !aufgabe.musterloesung) throw new Error('LogoEditor: anzeige.musterloesung ist true, aber die Aufgabe hat keine musterloesung.');
    // Index der Eingänge in netz.eingaenge (= Bit in der Maske der Simulation), gesetzt beim Start einer Simulation. Fremde
    // Eingänge (die die Aufgabe nicht hat) stehen darin, wenn die Simulation sie mitrechnet, in der Ablaufwiedergabe nicht.
    let eIndex = new Map();

    // ---------------- Seiten ----------------
    // Die Seiten (eigene Lösung, Musterlösung) verwaltet `Seiten` im Modell. Der Editor hängt jeder Seite
    // seinen Zustand der Oberfläche an: Zoom, Ausschnitt, ob sie schon gezeigt wurde, ihre Rückmeldung. Die Seite
    // „Ausprobieren“ des Erstellmodus entsteht erst, wenn die Lehrkraft sie zum ersten Mal wählt (findeSeite).
    const satzOptionen = { nurLesen: lesen };
    if (optionen.stand) satzOptionen.anfaenge = { eigen: optionen.stand, muster: aufgabe.musterloesung };
    const satz = erstellen ? entwurf.seiten : new Seiten(aufgabe, mitMuster, satzOptionen);
    const seiten = satz.liste;
    const eigen = satz.finde('eigen');
    const oberflaeche = (x) => Object.assign(x, { zoom: 1, scroll: { x: 0, y: 0 }, gezeigt: false, rueckmeldung: null });
    seiten.forEach(oberflaeche);
    const mitProbe = erstellen && mitFeedback;
    const OHNE_ANFORDERUNGEN = 'Prüfen möglich, sobald die KI die Anforderungen ergänzt hat';
    /** Die Seite mit `id`; die Seite „Ausprobieren“ beginnt beim ersten Mal als Kopie der Ausgangsstellung. */
    function findeSeite(id) {
      if (id === 'probe' && mitProbe && !satz.finde('probe')) {
        oberflaeche(satz.fuegeHinzu('probe', 'Ausprobieren', klon(eigen.modell.schaltung()), new ProbeModell(entwurf)));
      }
      return satz.finde(id);
    }
    /** Gehört die angezeigte Seite zur Aufgabe (Ausgangsstellung, Musterlösung im Erstellmodus)? */
    const aufgabenSeite = () => erstellen && seite.id !== 'probe';
    // Seiten für Lernende: Der Debug-Knopf erscheint erst nach fünfmaligem Betätigen der Statuszeile (debugKnopfSichtbar).
    let debugFrei = false;
    let seite = satz.aktuell;
    let modell = seite.modell;

    // Zustand der Oberfläche
    let modusName = 'bearbeiten';
    const auswahl = new Auswahl();      // wert: {art:'knoten', ids:[…]} | {art:'leitung', ziel, pin} | null
    let platzTyp = null;     // in der Leiste angeklickter Typ, wartet auf Klick in die Fläche
    let aktion = null;       // laufende Mausaktion: {art:'ziehen'|'verbinden'|'rahmen', zeiger, …}
    let sim = null;          // Simulation: {netz, planIndex, zustand, gehalten: Map(Zeiger → Eingang), halteZahl[], replay}
    let letzterPinKlick = null;   // für den Doppelklick auf einen Pin: {art, id, pin, zeit, cx, cy}
    let letzterKnotenKlick = null;   // Erstellmodus, Doppelklick auf einen Ein- oder Ausgang: {id, zeit, cx, cy}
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
    const knoepfe = {
      ...bearbeitenKnoepfe(),
      ...ansichtKnoepfe(mitVollbild),
      pruefen: mitFeedback ? h('button', { type: 'button', class: 'le-knopf le-knopf-pruefen', title: 'Prüft die angezeigte Lösung und zeigt rechts, was stimmt und was nicht', text: 'Lösung prüfen' }) : null,
      muster: mitMuster ? h('button', { type: 'button', class: 'le-knopf le-knopf-muster', 'aria-pressed': 'false', title: 'Zwischen deiner Lösung und der Musterlösung umschalten', text: 'Musterlösung' }) : null,
      simulation: h('button', { type: 'button', class: 'le-knopf le-knopf-sim', text: 'Simulation starten' }),
      zuruecksetzen: h('button', { type: 'button', class: 'le-knopf', title: 'Wie Neueinschalten: Taster los, alle Schalter aus (auch die gemerkten), Bausteine 0', text: 'Zurücksetzen', hidden: true }),
      musterZurueck: mitMuster ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Musterlösung wieder so herstellen, wie sie war (Strg+Z macht das rückgängig)', text: 'Musterlösung zurücksetzen', hidden: true }) : null,
      // Erstellmodus: Seitenwahl und Übernehmen
      seiteAusgang: erstellen ? h('button', { type: 'button', class: 'le-knopf le-knopf-seite le-knopf-seite-ausgang', 'aria-pressed': 'true', title: 'Ausgangsstellung bearbeiten: damit beginnen die Schüler', text: 'Ausgangsstellung' }) : null,
      seiteMuster: erstellen ? h('button', { type: 'button', class: 'le-knopf le-knopf-seite le-knopf-seite-muster', 'aria-pressed': 'false', title: 'Musterlösung bearbeiten: so soll die Schaltung am Ende aussehen', text: 'Musterlösung' }) : null,
      // Ohne Anforderungen bleibt der Knopf erreichbar, damit er sagt, warum es die Seite noch nicht gibt.
      seiteProbe: erstellen ? h('button', {
        type: 'button', class: 'le-knopf le-knopf-seite le-knopf-seite-probe', 'aria-pressed': 'false', 'aria-disabled': mitProbe ? 'false' : 'true',
        title: mitProbe ? 'Eine beliebige Lösung bauen und mit „Lösung prüfen“ sehen, wie sie bewertet wird; gehört nicht zur Aufgabe' : OHNE_ANFORDERUNGEN,
        text: 'Ausprobieren',
      }) : null,
      probeVonAusgang: mitProbe ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Seite mit einer Kopie der Ausgangsstellung neu beginnen (Strg+Z nimmt es zurück)', text: 'Von der Ausgangsstellung beginnen' }) : null,
      probeVonMuster: mitProbe ? h('button', { type: 'button', class: 'le-knopf', title: 'Die Seite mit einer Kopie der Musterlösung neu beginnen (Strg+Z nimmt es zurück)', text: 'Von der Musterlösung beginnen' }) : null,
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
    // Sichtbar nach debugKnopfSichtbar (gesetzt in aktualisiereAnzeige). Er steht rechts in der Statuszeile: In der
    // Werkzeugleiste des Erstellmodus ist neben der Seitenwahl kein Platz, und dort unten fällt er nicht auf.
    const debugKnopf = debug.baueKnopf();
    const werkzeugleiste = baueWerkzeugleiste(
      dateiKnopf,
      gruppe('Bearbeiten', knoepfe.rueckgaengig, knoepfe.wiederholen, knoepfe.loeschen),
      gruppe('Ansicht', knoepfe.kleiner, knoepfe.stufe, knoepfe.groesser, knoepfe.einpassen, knoepfe.vollbild),
      erstellen ? h('span', { class: 'le-leistengruppe le-seitenwahl', role: 'group', 'aria-label': 'Seite' }, h('span', { class: 'le-seitenwahl-titel', text: 'Seite:' }), knoepfe.seiteAusgang, knoepfe.seiteMuster, knoepfe.seiteProbe) : null,
      (knoepfe.pruefen || knoepfe.muster) ? gruppe('Prüfen', knoepfe.pruefen, knoepfe.muster) : null,
      // Erstellmodus ohne Anforderungen: sagen, warum es (noch) kein „Lösung prüfen“ gibt.
      erstellen && !mitFeedback ? h('span', {
        class: 'le-hinweis-pruefen',
        title: 'Bewertet wird gegen Anforderungen, die die KI aus Aufgabentext und Musterlösung ableitet. Erst danach lässt sich hier prüfen.',
        text: OHNE_ANFORDERUNGEN,
      }) : null,
      h('span', { class: 'le-abstand' }),
      schwingtHinweis, knoepfe.zuruecksetzen, knoepfe.simulation);

    // Band unter der Werkzeugleiste: auf der Musterlösung die deutliche Kennzeichnung samt Zurücksetzen
    const musterText = h('span', { class: 'le-seitenband-text' });
    const musterBand = mitMuster ? seitenband('', { hidden: true }, musterText, knoepfe.musterZurueck) : null;
    // Erstellmodus: Band mit der bearbeiteten Seite (je Seite eine Farbe) und den Übernehmen-Knöpfen
    const erstellBandName = erstellen ? h('strong', { class: 'le-seitenband-name' }) : null;
    const erstellBandText = erstellen ? h('span', { class: 'le-seitenband-text' }) : null;
    const erstellBand = erstellen
      ? seitenband('le-erstellband', null, erstellBandName, erstellBandText, h('span', { class: 'le-abstand' }), knoepfe.uebernehmeAM, knoepfe.uebernehmeMA, knoepfe.probeVonAusgang, knoepfe.probeVonMuster)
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
      ek.sperre = schalterFeld('sperre');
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
          'Schüler bekommen im Menü „Datei“ die Einträge „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“. So sichern sie ihren Stand auch dort, wo Speichern als Datei nicht geht.'));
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
    // Band ganz oben im Lesemodus (nach der Abgabe, Musterlösung im Feedback)
    const lesenBand = seitenband('le-lesenband', { role: 'status', hidden: !lesen },
      h('strong', { text: optionen.lesenHinweis || 'Abgegeben – nur Ansicht und Simulation' }));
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
    const ansicht = new Ansicht(flaeche, svg, { zeichne: () => zeichne(), inhalt: () => modell.inhalt(), rand: RAND, zoomMin: fremd ? FREMD_ZOOM_MIN : undefined });
    const punkt = (e) => ansicht.punkt(e);
    const setzeZoom = (neu, ankerX, ankerY) => ansicht.setzeZoom(neu, ankerX, ankerY);
    const einpassen = (nurBreite) => ansicht.einpassen(nurBreite);

    // Rückmeldung rechts: die Fläche wird schmaler, nichts wird überdeckt
    const fbZu = h('button', { type: 'button', class: 'le-fb-zu', title: 'Rückmeldung einklappen', 'aria-label': 'Rückmeldung einklappen', text: '▸' });
    const fbInhalt = h('div', { class: 'le-fb-inhalt' });
    const feedbackSpalte = (mitFeedback || nachbewertung) ? h('div', { class: 'le-feedback', hidden: true },
      h('div', { class: 'le-fb-innen' },
        h('div', { class: 'le-fb-kopf' }, h('span', { class: 'le-fb-titel', text: 'Rückmeldung' }), fbZu), fbInhalt)) : null;

    const dateiWahl = mitExport ? h('input', { type: 'file', accept: '.html,.htm,.json,text/html,application/json', hidden: true, 'aria-hidden': 'true', tabindex: '-1' }) : null;
    const haupt = h('div', { class: 'le-haupt' }, leisteRahmen, flaeche, feedbackSpalte);
    // Auf Seiten für Lernende fokussierbar, damit der versteckte Debug-Knopf auch mit der Tastatur erscheint; ohne Hinweis.
    const statusZeile = h('div', { class: 'le-status', tabindex: erstellen ? null : '0' });
    const status = new Statuszeile(statusZeile, () => aktualisiereAnzeige());
    const zeigeMeldung = (text, fehler) => status.zeige(text, fehler);
    const wurzel = h('div', { class: 'le-wurzel' + (erstellen ? ' le-erstellen' : '') + (optionen.fuellen ? ' le-fuellen' : '') + (lesen ? ' le-lesen' : '') + (fremd ? ' le-fremd' : ''), tabindex: '0' },
      ...(fremd ? [haupt] : [lesenBand, erstellKopf, werkzeugleiste, erstellBand, musterBand, wiedergabeBand, haupt, statusleiste(statusZeile, debugKnopf), erstellen ? ek.datei : null, dateiWahl]));
    container.textContent = '';
    container.appendChild(wurzel);

    // Menü und Fenster sind gemeinsame Bausteine (gemeinsam/editor/menue.js, dialog.js); die Namen unten bleiben die der Aufrufer.
    const menues = new Menue(wurzel, kennung, aufraeumer);
    const dialoge = new Dialog(wurzel, () => menues.schliesse());
    const ablageUi = new AblageOberflaeche(wurzel, dialoge, aufraeumer);
    const schliesseMenue = (fokus) => menues.schliesse(fokus);
    const oeffneMenue = (e, eintraege, anker) => menues.oeffne(e, eintraege, anker);
    const schliesseDialog = () => dialoge.schliesse();
    const oeffneDialog = (titel, inhalt, breit) => dialoge.oeffne(titel, inhalt, breit);
    const frage = (titel, absatz, jaText, tu, extra, neinText) => dialoge.frage(titel, absatz, jaText, tu, extra, neinText);

    // ---------------- Zeichnen ----------------
    const signaleDerEingaenge = () => LogoSim.signale(sim.netz.eingaenge, sim.zustand.maske);

    const auswahlIds = () => auswahl.ids();
    const auswahlIstKnoten = (id) => auswahl.enthaelt(id);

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
      svg.setAttribute('width', Math.ceil(groesse.x * ansicht.zoom));
      svg.setAttribute('height', Math.ceil(groesse.y * ansicht.zoom));
      welt.setAttribute('transform', `scale(${ansicht.zoom})`);
      const rasterSchritt = (ansicht.zoom >= 0.6 ? RASTER : 2 * RASTER) * ansicht.zoom;
      rasterMuster.setAttribute('width', rasterSchritt);
      rasterMuster.setAttribute('height', rasterSchritt);

      // Signale für die Simulation einmal je Zeichnen
      const nachId = new Map(modell.bloecke.map((b) => [b.id, b]));
      let sigI = null;
      if (sim) sigI = signaleDerEingaenge();
      const signal = (id) => {
        const b = nachId.get(id);
        if (fremdeWerte) {
          const wert = fremdeWerte.get(b && b.typ === 'I' ? b.eingang : id);
          return wert === undefined ? null : wert;
        }
        if (!sim) return null;
        if (b && b.typ === 'I') return eIndex.has(b.eingang) ? sigI[eIndex.get(b.eingang)] : 0;
        const j = sim.planIndex.get(id);
        return j === undefined ? null : sim.zustand.werte[j];
      };

      // Leitungen (unter den Bausteinen). Ein aufgenommenes Leitungsende wird nicht gezeichnet.
      const teile = [];
      const aufgenommen = aktion && aktion.art === 'verbinden' && aktion.quelle && aktion.bewegt ? aktion.ursprung : null;
      const nachQuelle = new Map();
      const trefferBreite = Math.max(10, 12 / ansicht.zoom);
      for (const l of leitungen) {
        if (aufgenommen && aufgenommen.ziel === l.ziel && aufgenommen.pin === l.pin) continue;
        if (!nachQuelle.has(l.quelle)) nachQuelle.set(l.quelle, []);
        nachQuelle.get(l.quelle).push(l.weg);
        const gewaehlt = auswahl.wert && auswahl.wert.art === 'leitung' && auswahl.wert.ziel === l.ziel && auswahl.wert.pin === l.pin;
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
          const art = i !== null ? sim.netz.eingaenge[i].art : modell.einstellung(b.eingang).art;
          knoten.push(eingangFigur(b, {
            nummer: b.eingang, kopf: modell.beschriftung(b.id), titel: modell.beschriftungVoll(b.id),
            // Fremde Werte nennen das Signal, nicht die Betätigung: Ein Öffner ist betätigt, wenn es 0 ist.
            art, index: i, an: i !== null ? ((sim.zustand.maske >> i) & 1) === 1 : sig !== null && sig === (art === 'taster_oeffner' ? 0 : 1),
            aus: sigKlasse(sig), rot: sig === 1, gewaehlt, markiert: markierte.has(b.id),
          }));
        } else if (b.typ === 'Q') {
          knoten.push(ausgangFigur(b, {
            nummer: b.id, kopf: modell.beschriftung(b.id), titel: modell.beschriftungVoll(b.id),
            rot: sig === 1, ein: sigKlasse(b.ein[0] ? signal(b.ein[0]) : null), aus: sigKlasse(sig), gewaehlt,
            markiert: markierte.has(b.id) ? (letzterSchritt ? 'stark' : 'normal') : '',
          }));
        } else if (b.typ === 'M') {
          knoten.push(merkerFigur(b, {
            nummer: b.id, rot: sig === 1, ein: sigKlasse(b.ein[0] ? signal(b.ein[0]) : null), aus: sigKlasse(sig), gewaehlt,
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
          const k = kastenVon(b.typ);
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
          const verboten = !!(aktion.ziel && aktion.verboten);
          teile.push(s('path', { class: 'le-vorschau' + (loescht || verboten ? ' le-vorschau-loeschen' : ''), d: pfad(einfacherWeg(start, ende)) }));
          if (aktion.ziel) teile.push(s('circle', { class: 'le-ziel' + (verboten ? ' le-ziel-verboten' : ''), cx: ende.x, cy: ende.y, r: 8 }));
          // Am Zielpin, wo die Ursache liegt: was hilft (die beteiligten Bausteine nennt die Statuszeile nach dem Loslassen).
          if (verboten) teile.push(s('text', { class: 'le-verboten-text', x: ende.x, y: ende.y - 14, 'text-anchor': 'middle', text: 'Rückführung braucht einen Merker oder Ausgang dazwischen' }));
        }
      } else if (aktion && aktion.art === 'rahmen' && aktion.bewegt) {
        teile.push(s('rect', {
          class: 'le-rahmen', x: Math.min(aktion.x0, aktion.x1), y: Math.min(aktion.y0, aktion.y1),
          width: Math.abs(aktion.x1 - aktion.x0), height: Math.abs(aktion.y1 - aktion.y0),
        }));
      }
      const setzen = sim ? null : leistenZug.vorschau();
      if (setzen) teile.push(setzen.knoten);
      vorschauEbene.replaceChildren(...teile);
    }

    function auswahlLoeschbar() {
      if (!auswahl.wert) return false;
      if (auswahl.wert.art === 'leitung') return true;
      return auswahl.wert.ids.some((id) => modell.knoten(id));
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
      knoepfe.kleiner.disabled = ansicht.zoom <= ZOOM_MIN + 1e-6;
      knoepfe.groesser.disabled = ansicht.zoom >= ZOOM_MAX - 1e-6;
      knoepfe.stufe.textContent = Math.round(ansicht.zoom * 100) + ' %';
      knoepfe.simulation.textContent = laeuft ? 'Simulation beenden' : 'Simulation starten';
      knoepfe.simulation.classList.toggle('le-laeuft', laeuft);
      knoepfe.zuruecksetzen.hidden = !laeuft || !!wd;
      if (knoepfe.pruefen) knoepfe.pruefen.disabled = laeuft;
      wurzel.classList.toggle('le-lesen', lesen);
      lesenBand.hidden = !lesen;
      dateiKnopf.hidden = !dateiEintraege().length;
      debugKnopf.hidden = !debugKnopfSichtbar({ erstellen, freigeschaltet: debugFrei });
      wurzel.classList.toggle('le-simulation', laeuft);
      wurzel.classList.toggle('le-platzieren', !!platzTyp);
      wurzel.classList.toggle('le-seite-muster', istMuster());
      const schwingt = laeuft && !sim.zustand.stabil;
      schwingtHinweis.hidden = !schwingt;
      wurzel.classList.toggle('le-schwingt', schwingt);
      status.klassen(schwingt);
      for (const [typ, eintrag] of leistenEintraege) eintrag.classList.toggle('le-aktiv', typ === platzTyp);
      leistenEintraege.get('I').classList.toggle('le-erschoepft', !modell.freierEingang());
      leistenEintraege.get('Q').classList.toggle('le-erschoepft', !modell.freierAusgang());
      leistenEintraege.get('M').classList.toggle('le-erschoepft', !modell.freierMerker());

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
        const id = seite.id;
        const probe = id === 'probe';
        wurzel.classList.toggle('le-seite-ausgang', id === 'eigen');
        wurzel.classList.toggle('le-seite-probe', probe);
        for (const [knopf, an] of [[knoepfe.seiteAusgang, id === 'eigen'], [knoepfe.seiteMuster, id === 'muster'], [knoepfe.seiteProbe, probe]]) {
          knopf.classList.toggle('le-aktiv', an);
          knopf.setAttribute('aria-pressed', an ? 'true' : 'false');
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
          for (const knopf of [knoepfe.probeVonAusgang, knoepfe.probeVonMuster]) {
            knopf.hidden = !probe;
            knopf.disabled = laeuft;
          }
        }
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
      const setzen = laeuft ? null : leistenZug.vorschau();
      if (status.meldung) {
        text = status.meldung;
      } else if (setzen && setzen.grund) {
        text = setzen.grund;
      } else if (schwingt) {
        text = wd
          ? 'Die Schaltung schwingt: Hier endet der Ablauf.'
          : 'Die Schaltung schwingt: Die Simulation ist angehalten, bis ein Eingang wieder wechselt.';
      } else if (wd) {
        text = 'Mit „Zurück“ und „Weiter“ durch den Ablauf gehen. Rote Rahmen und Leitungen haben Signal 1; die gelb-orange markierten Ein- und Ausgänge kommen in der Anforderung vor.';
      } else if (laeuft) {
        text = 'Taster mit gedrückter Maustaste betätigen (beim Loslassen springen sie zurück), Schalter anklicken. Rote Rahmen und Leitungen haben Signal 1.';
      } else if (lesen) {
        text = 'Nur Ansicht: Die Schaltung lässt sich nicht mehr ändern. Ziehen mit der Maus verschiebt die Ansicht, Strg+Mausrad zoomt, „Simulation starten“ probiert die Schaltung aus.';
      } else if (platzTyp) {
        text = `${TYPNAMEN[platzTyp]} platzieren: auf die Arbeitsfläche klicken (Esc bricht ab).`;
      } else if (aufgabenSeite()) {
        text = 'Bausteine, Ein- und Ausgänge aus der Leiste auf die Fläche ziehen. Ein- und Ausgänge festlegen: Doppelklick (oder Rechtsklick → Eigenschaften) für Nummer, Name, Beschreibung und Schaltverhalten. '
          + 'Verbinden: vom Ausgang (rechts) zu einem Eingang (links) ziehen oder umgekehrt. Doppelklick auf einen Pin negiert ihn. Entf löscht die Auswahl, Strg+Z macht rückgängig.';
      } else {
        text = 'Bausteine, Ein- und Ausgänge aus der Leiste auf die Fläche ziehen. Verbinden: vom Ausgang (rechts) zu einem Eingang (links) ziehen oder umgekehrt. '
          + 'Ein Leitungsende am Eingang lässt sich umhängen oder ins Leere ziehen (löscht). Doppelklick auf einen Pin negiert ihn. '
          + 'Doppelklick auf einen Ein- oder Ausgang öffnet Nummer, Name, Beschreibung und Schaltverhalten. '
          + 'Rechtsklick öffnet ein Menü (Eigenschaften, Hilfe, Löschen). Rahmen aufziehen oder Umschalt+Klick wählt mehrere Teile, Entf löscht, Strg+Mausrad zoomt.';
      }
      statusZeile.textContent = text;
    }

    // ---------------- Änderungen melden ----------------
    function pruefeAuswahl() {
      if (!auswahl.wert) return;
      if (auswahl.wert.art === 'knoten') {
        auswahl.behalteKnoten((id) => modell.geometrie(id));
      } else if (auswahl.wert.art === 'leitung' && !modell.quelleVon(auswahl.wert.ziel, auswahl.wert.pin)) auswahl.leere();
    }

    /** Nach jeder Änderung der Schaltung: neu zeichnen, Rückmeldung als veraltet kennzeichnen, beiAenderung aufrufen. */
    function geaendert() {
      status.meldung = '';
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
      zeichneRueckmeldung();
      if (typeof optionen.beiAenderung === 'function') {
        try { optionen.beiAenderung(editor, seite.id); } catch (fehler) { console.error('LogoEditor: beiAenderung', fehler); }
      }
    }

    // ---------------- Kontextmenü ----------------
    /** Rechtsklick auf der Fläche (nur im Bearbeitungsmodus): Menü je nach Ziel. */
    function kontextmenue(e) {
      e.preventDefault();                      // auf der Fläche nie das Menü des Browsers
      schliesseMenue();
      if (lesen || sim || aktion || dialoge.offen) return;
      status.meldung = '';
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
          if (typ === 'I' || typ === 'Q' || typ === 'M') eintraege.unshift(['Eigenschaften', () => oeffneEigenschaften(knotenId)]);
        }
      } else {
        const ziel = e.target.closest ? e.target.closest('[data-art="leitung"]') : null;
        if (ziel) {
          auswahl.setze({ art: 'leitung', ziel: ziel.getAttribute('data-ziel'), pin: Number(ziel.getAttribute('data-pin')) });
          eintraege = [['Löschen', loescheAuswahl]];
        }
      }
      zeichne();
      if (eintraege) oeffneMenue(e, eintraege);
    }

    // ---------------- Fenster (Hilfe, Eigenschaften) ----------------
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
     * Beschreibung und (Eingang) Schaltverhalten. Ein Merker hat nur die Nummer. Im Erstellmodus gehören sie zur Nummer und sind für die Aufgabe
     * verbindlich (beide Seiten teilen sie). Bei Lernenden gehören sie zum Teil: Es behält sie bei einer neuen Nummer,
     * und sie wirken nur in der eigenen Ansicht und Simulation, nicht in der Bewertung.
     */
    function oeffneEigenschaften(id) {
      const b = modell.knoten(id);
      if (!b || (b.typ !== 'I' && b.typ !== 'Q' && b.typ !== 'M')) return;
      if (modell.istFest(id)) { meldeFest(modell.festSatz([id], 'umbeschriften')); return; }
      const istEingang = b.typ === 'I';
      // Ein Merker hat nur die Nummer: dieselbe Auswahl wie bei Ein- und Ausgängen, ohne Name und Beschreibung.
      const istMerker = b.typ === 'M';
      const feld = (name) => `le-f-${kennung}-${name}`;
      // Im Erstellmodus zeigt die Auswahl zur Nummer auch den Namen („I1 · S1“).
      const nummerText = (n) => { const e = aufgabenSeite() && !istMerker && modell.einstellung(n); return e && e.name ? `${n} · ${e.name}` : n; };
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
        if (istMerker) return;
        const nr = wahlNummer.value;
        if (!zwingend && (!aufgabenSeite() || !entwurf.istDefiniert(nr))) return;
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
        if (aufgabenSeite() || istMerker) return;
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
      const hinweis = istMerker
        ? 'Jede Merkernummer liegt nur einmal auf der Fläche. Ein Merker gibt sein Signal weiter; eine Rückführung braucht einen Merker oder Ausgang dazwischen.'
        : aufgabenSeite()
        ? 'Diese Angaben sind für die Aufgabe verbindlich und gelten für alle Teile mit dieser Nummer, auf beiden Seiten. Strg+Z nimmt sie nicht zurück; eine geänderte Nummer schon.'
        : 'Jede Nummer liegt nur einmal auf der Fläche. Wählst du eine andere Nummer, behält das Teil seine Einstellungen.';
      const form = h('form', { class: 'le-form' },
        zeile(istEingang ? 'Eingangsnummer' : istMerker ? 'Merkernummer' : 'Ausgangsnummer', wahlNummer, 'nummer'),
        istMerker ? null : zeile(aufgabenSeite() ? 'Name / Gerät' : 'Name', feldName, 'name'),
        istMerker ? null : zeile('Beschreibung', feldText, 'text'),
        wahlArt,
        aufgabenSeite() || istMerker ? null : angabe,
        h('p', { class: 'le-form-hinweis', text: hinweis }),
        h('div', { class: 'le-form-knoepfe' }, h('button', { type: 'submit', class: 'le-knopf le-knopf-ok', text: 'OK' }), abbrechen));
      form.addEventListener('submit', (ev) => {
        ev.preventDefault();
        const vorher = modell.merke();
        const neu = modell.aendereEigenschaften(id, istMerker ? { nummer: wahlNummer.value } : {
          nummer: wahlNummer.value, name: feldName.value.trim(), text: feldText.value.trim(), art: wahlArt ? artWert() : undefined,
        });
        schliesseDialog();
        if (neu === null) return;
        waehleKnoten([neu]);
        // Im Erstellmodus stehen Name und Schaltverhalten nicht in der Seite: Auch ohne neue Momentaufnahme hat sich etwas geändert.
        if (aufgabenSeite() || vorher !== modell.merke()) geaendert(); else zeichne();
      });
      oeffneDialog(istEingang ? 'Eigenschaften – Eingang' : istMerker ? 'Eigenschaften – Merker' : 'Eigenschaften – Ausgang', form, false);
      if (istMerker) { wahlNummer.focus({ preventScroll: true }); return; }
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
      status.meldung = '';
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
      const probe = seite.id === 'probe';
      const teile = [];
      if (probe && entwurf.anzeige.feedback !== true) {
        teile.push(h('div', { class: 'le-fb-probe-hinweis', text: 'Schüler sehen diese Rückmeldung nicht: „Lösung prüfen“ ist für sie nicht freigegeben.' }));
      }
      if (!b) { fbInhalt.replaceChildren(...teile, h('div', { class: 'le-fb-veraltet', role: 'status', text: 'Wird bewertet …' })); return; }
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
        // Nur für die Lehrkraft: warum eine Lösung mit einem einzigen Fehler so wenige Punkte haben kann (ADR 0009).
        if (probe && an.korrektur) teile.push(h('p', { class: 'le-fb-probe-erklaerung', text: 'Diese Lösung hat genau einen Fehler. Die Punkte zeigen, was die Schaltung damit noch leistet, nicht wie nah sie an der Musterlösung ist. Mehr Punkte kann die Bewertung dafür nicht geben. In einer Prüfung siehst du den Fehler beim Nachbewerten und kannst Teilpunkte selbst eintragen.' }));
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
      const neu = findeSeite(id);
      if (!neu) throw new Error(`Unbekannte Seite „${id}“ (${seiten.map((x) => x.id).join(', ')}).`);
      if (neu === seite) return;
      schliesseMenue();
      schliesseDialog();
      setzeModus('bearbeiten');
      seite.zoom = ansicht.zoom;
      seite.scroll = { x: flaeche.scrollLeft, y: flaeche.scrollTop };
      satz.wechsle(id);
      seite = satz.aktuell;
      modell = seite.modell;
      auswahl.leere(); platzTyp = null; aktion = null; status.meldung = '';
      ansicht.zoom = seite.zoom;
      zeichne();
      flaeche.scrollLeft = seite.scroll.x; flaeche.scrollTop = seite.scroll.y;
      if (!seite.gezeigt) { seite.gezeigt = true; einpassen(true); }
      zeichneRueckmeldung();
    }

    /** Lädt die Schaltung der Seite `von` auf die Seite „Ausprobieren“: ohne Rückfrage, denn dort ist nichts, was zur Aufgabe gehört. */
    function probeVon(von) {
      if (sim) return;
      satz.uebernimm(von, 'probe');
      auswahl.leere();
      geaendert();
      einpassen(true);
      zeigeMeldung(`Die ${SEITENNAME[von]} ist geladen. Strg+Z nimmt es zurück.`);
    }

    if (erstellen) {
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
    if (knoepfe.muster) {
      knoepfe.muster.addEventListener('click', () => wechsleSeite(istMuster() ? 'eigen' : 'muster'));
      knoepfe.musterZurueck.addEventListener('click', () => {
        if (sim || !istMuster()) return;
        satz.zuruecksetzen('muster');
        auswahl.leere();
        geaendert();
      });
    }

    // ---------------- Erstellmodus: Übernehmen, Neu, Laden, Speichern ----------------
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
      ablageUi.speichereUnterNamen(datei, {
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

    // Eine Prüfung, die erst nach dem Abbau fertig wird, zeichnet nichts mehr.
    let abgebaut = false;
    /** Baut den Editor ab (alle Hörer an Dokument und Fenster, offenes Menü und Fenster); nötig, bevor ein neuer startet. */
    function beende() {
      global.clearTimeout(kiMarkenTimer);
      abgebaut = true;
      aufraeumer.splice(0).forEach((aufraeumen) => aufraeumen());
      schliesseDialog();
    }

    // ---------------- Datei: Speichern, Öffnen, Zwischenablage ----------------
    const standObjekt = () => standErzeugen(aufgabe, eigen.modell.schaltung());


    if (mitExport) {
      ablageUi.beobachteVerstoss((ereignis) => {
        zeigeMeldung('Speichern ist in diesem Browser hier nicht möglich.' + (mitZwischenablage ? ' Kopiere deine Lösung über die Zwischenablage.' : ''), true);
        if (typeof optionen.beiDownload === 'function') {
          try { optionen.beiDownload({ ok: false, fehler: 'Verstoß gegen die Inhaltsrichtlinie: ' + ereignis.blockedURI }); } catch (fehler) { console.error('LogoEditor: beiDownload', fehler); }
        }
      });
    }

    /**
     * Speichert den Stand als Datei (HTML-Seite mit dem Editor aus optionen.dateiErzeugen, sonst JSON) unter dem Namen,
     * den die Person wählt. Meldet das Ergebnis an beiDownload; ein Abbruch ist keines.
     */
    function speichereStand() {
      const melde = (ergebnis) => {
        if (typeof optionen.beiDownload !== 'function') return;
        try { optionen.beiDownload(ergebnis); } catch (fehler) { console.error('LogoEditor: beiDownload', fehler); }
      };
      const misslungen = (fehler) => {
        zeigeMeldung('Das Speichern ist nicht gelungen.', true);
        melde({ ok: false, fehler: fehler && fehler.message ? fehler.message : String(fehler) });
      };
      let d;
      try {
        const stand = standObjekt();
        d = typeof optionen.dateiErzeugen === 'function'
          ? optionen.dateiErzeugen(stand)
          : { name: dateiname(aufgabe.titel, '-loesung.json'), text: JSON.stringify(stand, null, 1) + '\n', mime: 'application/json' };
      } catch (fehler) { misslungen(fehler); return; }
      ablageUi.speichereUnterNamen(d, {
        erstellen: false,
        gespeichert: (name, heruntergeladen) => {
          zeigeMeldung('„' + name + (heruntergeladen ? '“ wird heruntergeladen.' : '“ ist gespeichert.'), false);
          melde({ ok: true, fehler: '' });
        },
        misslungen,
      });
    }

    /** Die Nummern der Ein- und Ausgänge der Aufgabe (im Erstellmodus folgen sie dem, was auf den Seiten liegt). */
    const aufgabenNummern = () => (aufgabe.eingaenge || []).concat(aufgabe.ausgaenge || []).map((d) => d.id);

    /**
     * Lädt einen gespeicherten Stand (Text einer HTML-Seite oder JSON) in die eigene Lösung, im Erstellmodus auf die
     * gezeigte Seite. Gibt { ok, meldung } zurück.
     * `name` ist der Dateiname, `herkunft` sonst ein Satzteil wie „aus der Zwischenablage“.
     */
    function ladeStand(text, name, herkunft) {
      if (lesen) return { ok: false, meldung: 'Im Lesemodus lässt sich nichts laden.' };
      if (sim) return { ok: false, meldung: 'Während der Simulation lässt sich nichts laden.' };
      const r = standLesen(text, aufgabe, { andereAufgabe: erstellen });
      if (r.fehler) { zeigeMeldung(r.fehler, true); return { ok: false, meldung: r.fehler }; }
      const wer = name ? '„' + name + '“' : 'Der Stand' + (herkunft ? ' ' + herkunft : '');
      const ziel = erstellen ? seite : eigen;
      const abgelehnt = ziel.modell.vorgabeAbweichung(r.schaltung) || ziel.modell.ladeFehler(r.schaltung);
      if (abgelehnt) {
        const f = wer + ' wurde nicht geladen: ' + abgelehnt;
        zeigeMeldung(f, true);
        return { ok: false, meldung: f };
      }
      const vorher = aufgabenNummern();
      editor.lade(r.schaltung, ziel.id);
      // Die Ein- und Ausgänge eines Entwurfs sind die auf seinen Seiten: Ändert das Laden sie, soll es niemand übersehen.
      const jetzt = aufgabenNummern();
      const dazu = jetzt.filter((n) => !vorher.includes(n)), weg = vorher.filter((n) => !jetzt.includes(n));
      const m = wer + ' ist geladen.'
        + (r.fremderTitel ? ' Er stammt aus der Aufgabe „' + r.fremderTitel + '“.' : '')
        + (erstellen && dazu.length ? ' Die Aufgabe hat jetzt auch ' + dazu.join(', ') + '.' : '')
        + (erstellen && weg.length ? ' Die Aufgabe hat ' + weg.join(', ') + ' nicht mehr.' : '')
        + ' Strg+Z macht es rückgängig.';
      zeigeMeldung(m, false);
      return { ok: true, meldung: m };
    }

    /** Öffnet die Dateiauswahl für „Öffnen …“ (Lösungsmodus). */
    function waehleDatei() {
      if (lesen || sim) return;
      ablageUi.waehleDatei(dateiWahl, () => {
        zeigeMeldung('Die Dateiauswahl lässt sich hier nicht öffnen.' + (mitZwischenablage ? ' „Aus Zwischenablage laden“ im Menü „Datei“ nimmt den gespeicherten Stand an.' : ''), true);
      });
    }

    /** „In Zwischenablage kopieren“ im Menü „Datei“. */
    function kopiereStand() {
      const kopie = erstellen ? standErzeugen(aufgabe, seite.modell.schaltung()) : standObjekt();
      ablageUi.kopiereText(standAlsText(kopie), 'In Zwischenablage kopieren', () => zeigeMeldung('In die Zwischenablage kopiert.', false));
    }

    /**
     * „Aus Zwischenablage laden“: immer das Fenster mit dem Feld für Strg+V. clipboard.readText ist im Moodle-Rahmen
     * in Chrome und Edge gesperrt und öffnet in Firefox ein zusätzliches Menü „Einfügen“; ein Weg für alle ist einfacher.
     */
    function ladeAusZwischenablage() {
      if (lesen || sim) return;
      ablageUi.oeffneEinfuegeDialog((text) => ladeStand(text, null, 'aus der Zwischenablage'), erstellen);
    }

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
          : { text: 'Speichern', kuerzel: 'Strg+S', titel: 'Speichert den Entwurf als Datei *.entwurf.json, die die KI liest', tu: speichern });
        eintraege.push({ trenner: true }, ...ablage.dateiEintraegeZwischenablage({ angezeigteSeite: true, sim, kopieren: kopiereStand, laden: ladeAusZwischenablage }));
        return eintraege;
      }
      return ablage.dateiEintraegeLoesung({
        mitExport, mitZwischenablage, lesen, sim, speichernMoeglich: optionen.dateiErzeugen !== null,
        titel: {
          oeffnen: 'Lädt eine gespeicherte Lösung (HTML) oder eine Schaltungsdatei (JSON) in deine Lösung',
          speichern: 'Speichert deine Lösung als Datei, die du später wieder öffnen kannst',
        },
        oeffnen: waehleDatei, speichern: speichereStand, kopieren: kopiereStand, laden: ladeAusZwischenablage,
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
        zeichneRueckmeldung();   // die Zeile „Schüler sehen diese Rückmeldung nicht“ der Seite „Ausprobieren“
      });
      schalter('feedback', ek.feedback);
      schalter('musterloesung', ek.muster);
      schalter('export', ek.export);
      schalter('zwischenablage', ek.zwischenablage);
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

    // ---------------- Zoom ----------------
    flaeche.addEventListener('wheel', (e) => ansicht.rad(e), { passive: false });
    knoepfe.groesser.addEventListener('click', () => setzeZoom(ansicht.zoom * 1.25));
    knoepfe.kleiner.addEventListener('click', () => setzeZoom(ansicht.zoom / 1.25));
    knoepfe.stufe.addEventListener('click', () => setzeZoom(1));
    knoepfe.einpassen.addEventListener('click', () => einpassen(false));

    // Vollbild: der ganze Editor, nicht nur die Fläche. Esc beendet es im Browser selbst; fullscreenchange hält die Beschriftung richtig.
    if (knoepfe.vollbild) {
      const knopf = knoepfe.vollbild;
      const textSpan = knopf.querySelector('.le-knopf-text');
      const symbolSpan = knopf.querySelector('.le-knopf-symbol');
      const zeigeVollbildZustand = () => {
        if (!wurzel.isConnected) { document.removeEventListener('fullscreenchange', zeigeVollbildZustand); return; }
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

    // ---------------- Bearbeiten ----------------
    const waehleKnoten = (ids) => auswahl.waehleKnoten(ids);

    /** Warum es vom Typ nichts mehr zu legen gibt, sonst ''. */
    function platzGrund(typ) {
      if (typ === 'I' && !modell.freierEingang()) return 'Alle Eingänge I1–I8 liegen schon auf der Fläche.';
      if (typ === 'Q' && !modell.freierAusgang()) return 'Alle Ausgänge Q1–Q4 liegen schon auf der Fläche.';
      if (typ === 'M' && !modell.freierMerker()) return 'Alle Merker M1–M7 liegen schon auf der Fläche.';
      return '';
    }

    /** Die Ecke, an der ein bei `p` abgelegter Baustein sitzt: mittig unter dem Zeiger, auf dem Raster. */
    function platzLage(typ, p) {
      const f = kastenVon(typ);
      return { x: begrenze(p.x - f.w / 2), y: begrenze(p.y - f.h / 2) };
    }

    /** Gibt es zum Typ noch etwas zu legen? Sonst erscheint eine Meldung in der Statuszeile. */
    function platzierbar(typ) {
      const grund = platzGrund(typ);
      if (grund) { status.meldung = grund; status.fehler = false; platzTyp = null; aktualisiereAnzeige(); }
      return !grund;
    }

    function platziere(typ, p) {
      platzTyp = null;
      leistenZug.vergiss();
      if (!platzierbar(typ)) { zeichneVorschau(); return; }
      const lage = platzLage(typ, p);
      const id = modell.legeAn(typ, lage.x, lage.y);
      waehleKnoten(id ? [id] : []);
      geaendert();
    }

    /** Sagt in der Statuszeile, warum eine Handlung an der gesperrten Vorgabe nicht ging. */
    function meldeFest(satz) {
      status.meldung = satz;
      status.fehler = true;
      aktualisiereAnzeige();
    }

    function loescheAuswahl() {
      if (sim || !auswahl.wert) return;
      const w = auswahl.wert;
      if (w.art === 'leitung' && modell.istFestPin(w.ziel, w.pin)) { meldeFest(modell.festPinSatz(w.ziel, 'löschen')); return; }
      const satz = w.art === 'leitung' ? '' : modell.festSatz(w.ids, 'löschen');
      const ok = w.art === 'leitung' ? modell.trenne(w.ziel, w.pin) : modell.loescheMehrere(w.ids) > 0;
      if (!ok) { if (satz) meldeFest(satz); return; }
      auswahl.leere();
      geaendert();
      if (satz) meldeFest(satz + ' Der gesperrte Teil bleibt stehen.');
    }

    function zurueck() { if (!sim && modell.rueckgaengig()) { aktion = null; geaendert(); } }
    function wieder() { if (!sim && modell.wiederholen()) { aktion = null; geaendert(); } }

    /** Doppelklick auf einen Pin: Negation umschalten (nur an Bausteinen, nicht an I und Q). */
    function negiereDoppelklick(pin) {
      if (modell.negiere(pin.id, pin.art, pin.pin)) geaendert();
      else if (modell.istFest(pin.id)) meldeFest(modell.festSatz([pin.id], 'ändern'));
    }

    /** Hebt den Pin unter der Maus hervor und passt den Mauszeiger an; ohne Ereignis wird beides zurückgesetzt. */
    function zeigeHover(e) {
      let pin = null, art = '';
      if (e && !sim && !platzTyp && !lesen && e.pointerType !== 'touch') {
        const p = punkt(e);
        const unter = modell.knotenBei(p.x, p.y);
        if (unter) art = modell.istFest(unter) ? 'not-allowed' : 'move';
        else if ((pin = modell.pinBei(p.x, p.y, PIN_TREFFER / ansicht.zoom))) art = 'crosshair';
      }
      svg.style.cursor = art;
      if (pin) {
        pinMarke.setAttribute('cx', pin.punkt.x); pinMarke.setAttribute('cy', pin.punkt.y);
        pinMarke.setAttribute('r', 7 / ansicht.zoom + 1);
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
      if (status.meldung) { status.meldung = ''; aktualisiereAnzeige(); }
      const p = punkt(e);
      if (platzTyp) { platziere(platzTyp, p); return; }

      // Vorrang: Kasten eines Knotens, dann Pin (in der Nähe der Pin-Linie), dann Leitung, sonst leere Fläche.
      const knotenId = modell.knotenBei(p.x, p.y);
      const pin = knotenId ? null : modell.pinBei(p.x, p.y, PIN_TREFFER / ansicht.zoom);
      if (pin) {
        pinGedrueckt(e, p, pin);
      } else if (knotenId) {
        knotenGedrueckt(e, p, knotenId);
      } else {
        const ziel = e.target.closest ? e.target.closest('[data-art="leitung"]') : null;
        if (ziel) {
          auswahl.setze({ art: 'leitung', ziel: ziel.getAttribute('data-ziel'), pin: Number(ziel.getAttribute('data-pin')) });
          zeichne();
        } else {
          fange(svg, e);
          aktion = {
            art: 'rahmen', zeiger: e.pointerId, x0: p.x, y0: p.y, x1: p.x, y1: p.y, cx: e.clientX, cy: e.clientY,
            bewegt: false, additiv: e.shiftKey, basis: auswahl.rahmenBasis(e.shiftKey),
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
      // Ein belegter Eingang nimmt sein Leitungsende auf; sonst beginnt eine neue Leitung.
      const quelle = pin.art === 'ein' ? modell.quelleVon(pin.id, pin.pin) : null;
      // Eine Leitung der gesperrten Vorgabe lässt sich nicht aufnehmen, umhängen oder ersetzen.
      if (pin.art === 'ein' && modell.istFestPin(pin.id, pin.pin)) { meldeFest(modell.festPinSatz(pin.id, 'ändern')); return; }
      fange(svg, e);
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
          && k && (k.typ === 'I' || k.typ === 'Q' || k.typ === 'M')) {
          letzterKnotenKlick = null;
          waehleKnoten([id]);
          zeichne();
          // Erst nach dem Druck öffnen: Der Browser setzt den Fokus sonst nach dem Öffnen wieder zurück.
          global.setTimeout(() => { if (!sim && !dialoge.offen && modell.knoten(id)) oeffneEigenschaften(id); }, 0);
          return;
        }
      }
      const neu = auswahl.klick(id, e.shiftKey);
      if (neu.includes(id)) {
        fange(svg, e);
        const ursprung = {};
        for (const k of neu) { const o = modell.positionsObjekt(k); ursprung[k] = { x: o.x, y: o.y }; }
        aktion = {
          art: 'ziehen', zeiger: e.pointerId, ursprung, px: p.x, py: p.y, vorher: modell.merke(), bewegt: false,
          klickAuf: e.shiftKey ? null : id, cx: e.clientX, cy: e.clientY,
          festSatz: modell.festSatz(neu, 'verschieben'), festGemeldet: false,
        };
      }
      zeichne();
    }

    function beiZeigerBewegt(e) {
      if (!aktion) {
        zeigeHover(e);
        if (platzTyp && !sim && e.pointerType !== 'touch') leistenZug.zeigeVorschau(platzTyp, punkt(e));
        return;
      }
      if (aktion.zeiger !== e.pointerId) return;
      if (aktion.art === 'schieben') {
        flaeche.scrollLeft = aktion.sl - (e.clientX - aktion.cx);
        flaeche.scrollTop = aktion.st - (e.clientY - aktion.cy);
        return;
      }
      const p = punkt(e);
      if (aktion.art === 'ziehen') {
        if (modell.verschiebeGruppe(aktion.ursprung, p.x - aktion.px, p.y - aktion.py)) { aktion.bewegt = true; zeichne(); }
        if (aktion.festSatz && !aktion.festGemeldet && Math.hypot(e.clientX - aktion.cx, e.clientY - aktion.cy) > 4) {
          aktion.festGemeldet = true;
          meldeFest(aktion.festSatz);
        }
      } else if (aktion.art === 'rahmen') {
        aktion.x1 = p.x; aktion.y1 = p.y;
        if (!aktion.bewegt && Math.hypot(e.clientX - aktion.cx, e.clientY - aktion.cy) > 3) aktion.bewegt = true;
        if (aktion.bewegt) {
          const treffer = modell.knotenImRahmen(aktion.x0, aktion.y0, aktion.x1, aktion.y1);
          auswahl.rahmenAuswahl(aktion.basis, treffer);
          zeichne();
        }
      } else {
        aktion.x = p.x; aktion.y = p.y;
        const neuBewegt = aktion.bewegt || Math.hypot(e.clientX - aktion.cx, e.clientY - aktion.cy) > 4;
        // Ein aufgenommenes Leitungsende kann nur an einem Eingang abgelegt werden; sonst verbinden Ausgang und Eingang.
        const zielArt = aktion.quelle ? 'ein' : aktion.von.art === 'aus' ? 'ein' : 'aus';
        aktion.ziel = modell.pinBei(p.x, p.y, PIN_TREFFER / ansicht.zoom, zielArt);
        aktion.verboten = verbotenFuer(aktion);
        aktion.leer = !modell.pinBei(p.x, p.y, PIN_TREFFER / ansicht.zoom) && !modell.knotenBei(p.x, p.y);
        // Wer vom Pin weggezogen hat, hat nicht geklickt: Dieser Druck darf nicht
        // der erste Klick eines Doppelklicks sein, sonst negieren zwei schnelle
        // Ziehvorgänge am selben Pin ihn ungewollt.
        if (neuBewegt) letzterPinKlick = null;
        if (neuBewegt && !aktion.bewegt) { aktion.bewegt = true; zeichne(); } else zeichneVorschau();
      }
    }

    /**
     * Würde das Loslassen über dem Zielpin eine Schleife ohne Merker oder Ausgang schließen? Dann die Bausteine der
     * Schleife (die Vorschau zeigt es schon während des Ziehens, das Loslassen verbindet nicht), sonst null. Gerechnet
     * wird nur, wenn sich der Zielpin ändert.
     */
    function verbotenFuer(a) {
      if (!a.ziel) return null;
      const schluessel = `${a.ziel.id}.${a.ziel.pin}`;
      if (a.verbotenSchluessel === schluessel) return a.verboten;
      a.verbotenSchluessel = schluessel;
      if (a.quelle) return modell.schleifeOhneMerker(a.quelle, { ziel: a.ziel.id, pin: a.ziel.pin }, a.ursprung);
      const quelle = a.von.art === 'aus' ? a.von.id : a.ziel.id;
      const ziel = a.von.art === 'aus' ? a.ziel : a.von;
      return modell.schleifeOhneMerker(quelle, { ziel: ziel.id, pin: ziel.pin });
    }

    /** Meldung in der Statuszeile, wenn eine Leitung abgelehnt wurde, weil sie eine Schleife ohne Merker schlösse. */
    function meldeVerboteneSchleife(ids) {
      status.meldung = 'Nicht verbunden: ' + LogoSim.rueckfuehrungText(ids);
      status.fehler = true;
      aktualisiereAnzeige();
    }

    /** Ende einer Mausaktion; bei `abbruch` wird nichts Neues angelegt. */
    function beendeAktion(e, abbruch) {
      if (!aktion || aktion.zeiger !== e.pointerId) return;
      const a = aktion;
      aktion = null;
      if (a.art === 'schieben') { svg.style.cursor = ''; return; }
      if (a.art === 'ziehen') {
        if (modell.verbuche(a.vorher)) {
          geaendert();
          if (a.festGemeldet) meldeFest(a.festSatz + ' Der gesperrte Teil bleibt stehen.');
        } else {
          // Klick ohne Bewegung auf einen Teil einer Mehrfachauswahl wählt nur diesen.
          if (a.klickAuf && !abbruch && auswahlIds().length > 1) waehleKnoten([a.klickAuf]);
          zeichne();
        }
      } else if (a.art === 'rahmen') {
        if (!a.bewegt && !abbruch && !a.additiv) auswahl.leere();       // Klick auf leere Fläche hebt die Auswahl auf
        zeichne();
      } else if (a.quelle) {
        // Aufgenommenes Leitungsende: auf anderem Eingang umhängen, auf leerer Fläche löschen, sonst nichts.
        let neu = false;
        if (!abbruch && a.bewegt) {
          if (a.ziel) neu = modell.haengeUm(a.ursprung, { ziel: a.ziel.id, pin: a.ziel.pin });
          else if (a.leer) neu = modell.trenne(a.ursprung.ziel, a.ursprung.pin);
        }
        if (neu) geaendert(); else zeichne();
        const fest = !neu && !abbruch && a.bewegt ? [a.ursprung, a.ziel && { ziel: a.ziel.id, pin: a.ziel.pin }].find((x) => x && modell.istFestPin(x.ziel, x.pin)) : null;
        if (fest) meldeFest(modell.festPinSatz(fest.ziel, 'ändern'));
        else if (!neu && !abbruch && a.bewegt && a.ziel && a.verboten) meldeVerboteneSchleife(a.verboten);
      } else {
        let neu = false;
        if (!abbruch && a.ziel) {
          const quelle = a.von.art === 'aus' ? a.von.id : a.ziel.id;
          const ziel = a.von.art === 'aus' ? a.ziel : a.von;
          neu = modell.verbinde(quelle, ziel.id, ziel.pin);
        }
        if (neu) geaendert(); else zeichneVorschau();
        const ziel = a.von.art === 'aus' ? a.ziel : a.von;
        if (!neu && !abbruch && ziel && modell.istFestPin(ziel.id, ziel.pin)) meldeFest(modell.festPinSatz(ziel.id, 'ändern'));
        else if (!neu && !abbruch && a.ziel && a.verboten) meldeVerboteneSchleife(a.verboten);
      }
    }

    // ---------------- Bausteinleiste (Ziehen oder Klick) ----------------
    function geistFuer(typ) {
      const v = vorlage(typ);
      const element = h('div', { class: 'le-geist' },
        s('svg', { viewBox: v.box.join(' '), width: v.box[2], height: v.box[3] }, v.figur));
      return { element, breite: v.box[2], hoehe: v.box[3] };
    }

    /** Klick oder Enter auf einen Leisteneintrag: Typ „in die Hand nehmen“ (oder wieder weglegen). */
    function waehlePlatzTyp(typ) {
      if (platzTyp === typ) platzTyp = null;
      else if (platzierbar(typ)) platzTyp = typ;
      zeichneVorschau();
      aktualisiereAnzeige();
    }

    /** Die blasse Figur dort, wo `platziere` sie auf dem Raster ablegt; rot, wenn es von der Art keinen mehr gibt. */
    function vorschauBei(typ, p) {
      const lage = platzLage(typ, p);
      const grund = platzGrund(typ);
      const g = s('g', { class: 'le-setzvorschau', transform: `translate(${lage.x} ${lage.y})` }, vorlage(typ).figur);
      if (grund) {
        const f = kastenVon(typ);
        g.classList.add('le-ungueltig');
        g.prepend(s('rect', { class: 'le-setzhalo', x: -7, y: -7, width: f.w + 14, height: f.h + 14, rx: 5 }));
      }
      return { knoten: g, grund };
    }

    const leistenZug = EditorTeile.leistenzug.baue({
      leiste, flaeche, wurzel,
      eintragVon: (ziel) => {
        const knopf = ziel.closest('.le-eintrag');
        return knopf ? { eintrag: knopf.getAttribute('data-typ'), knopf } : null;
      },
      gewaehlt: () => platzTyp,
      klick: waehlePlatzTyp,
      setze: platziere,
      gesperrt: () => !!sim,
      menueZu: () => schliesseMenue(),
      meldungWeg: () => { status.meldung = ''; },
      punkt,
      geist: geistFuer,
      vorschau: vorschauBei,
      zeichneVorschau,
      status: aktualisiereAnzeige,
      aktualisiere: aktualisiereAnzeige,
    });

    // ---------------- Tastatur ----------------
    wurzel.addEventListener('keydown', (e) => {
      if (fremd) return;
      if (e.key === 'Escape' && (menues.offen || dialoge.offen)) {          // Menü und Fenster schließen zuerst, auch im Simulationsmodus
        e.preventDefault();
        if (menues.offen) { const hatAnker = !!menues.offen.anker; schliesseMenue(true); if (!hatAnker) wurzel.focus({ preventScroll: true }); } else { schliesseDialog(); }
        return;
      }
      // Strg+O und Strg+S stehen im Menü „Datei“; sie gelten nur, solange der Fokus im Editor ist (auch in dessen Eingabefeldern).
      if ((e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey && !dialoge.offen && !menues.offen && !e.defaultPrevented) {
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
      if (dialoge.offen || menues.offen || sim || lesen || e.defaultPrevented) return;
      if (e.target && /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName)) return;     // Eingabefelder des Kopfbereichs (Erstellmodus)
      const strg = e.ctrlKey || e.metaKey;
      const taste = e.key.toLowerCase();
      if (strg && taste === 'z') { e.preventDefault(); if (e.shiftKey) wieder(); else zurueck(); }
      else if (strg && taste === 'y') { e.preventDefault(); wieder(); }
      else if (taste === 'delete' || taste === 'backspace') { e.preventDefault(); loescheAuswahl(); }
      else if (taste === 'escape') {
        if (leistenZug.zieht()) { leistenZug.brichAb(); return; }
        if (platzTyp || aktion) {
          platzTyp = null;
          if (aktion && (aktion.art === 'verbinden' || aktion.art === 'rahmen')) aktion = null;
        } else {
          auswahl.leere();
        }
        status.meldung = '';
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
      if (fremd && neu === 'simulation') throw new Error('LogoEditor: Mit fremdeWerte rechnet die Hostseite, der Editor simuliert nicht.');
      if (neu === modusName && !replay) return;
      schliesseMenue();
      if (neu === 'simulation') {
        aktion = null; platzTyp = null; auswahl.leere(); status.meldung = '';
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
    svg.addEventListener('pointerleave', () => { if (!aktion) { zeigeHover(null); if (!leistenZug.zieht()) leistenZug.entferneVorschau(); } });
    svg.addEventListener('pointerup', (e) => { simZeigerLos(e); beendeAktion(e, false); });
    svg.addEventListener('pointercancel', (e) => { simZeigerLos(e); beendeAktion(e, true); });
    svg.addEventListener('lostpointercapture', (e) => { simZeigerLos(e); beendeAktion(e, true); });

    // ---------------- Lesemodus nachträglich einschalten ----------------
    /** Schaltet in den Lesemodus: Änderungen sind gesperrt, Menüs und Fenster schließen, die Rückmeldung öffnet sich. */
    function sperreEditor() {
      if (lesen || erstellen) return;
      lesen = true;
      satz.sperre();
      aktion = null; platzTyp = null; auswahl.leere(); leistenZug.verwirf(); status.meldung = '';
      schliesseMenue();
      schliesseDialog();
      if (sim) setzeModus('bearbeiten');
      zeichne();
      if (kannPruefen()) pruefeLoesung();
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
      const ansicht = erstellen ? 'Erstellmodus (Aufgabe erstellen oder ändern)' : lesen ? 'Abgegebene Lösung (nur lesen)' : 'Schülermodus';
      const abschnitte = [
        ['Allgemein', () => ({
          ansicht,
          ...debug.umgebung(optionen.version),
          editorModus: modusName,
          angezeigteSeite: seite.id,
          nurLesen: lesen,
          zoom: ansicht.zoom,
          statusmeldung: status.meldung || null,
          ...(erstellen ? { kopfmeldung: kopfMeldung || null, veraendertSeitSpeichern: veraendert(), anKiLaeuft } : {}),
        })],
        ['Aufgabe', () => (erstellen ? entwurf.exportiere() : debugAufgabe(aufgabe))],
        ['Angezeigte Seite: Schaltung', () => seitenInfo(seite)],
        ['Weitere Seiten', () => satz.liste.filter((s) => s !== seite).map((s) => ({ ...seitenInfo(s), bewertung: berichtVon(s.rueckmeldung) }))],
        ['Simulation', debugSimulation],
        ['Bewertung der angezeigten Seite', () => berichtVon(seite.rueckmeldung)],
        ['Letzte Fehler der Seite', () => letzteFehler.slice()],
      ];
      return abschnitte;
    }

    debug.verdrahteKnopf({
      knopf: debugKnopf, statusZeile, erstellen, ablageUi,
      text: () => debugText(debugAbschnitte()),
      melde: (satz) => zeigeMeldung(satz, false),
      freischalten: () => { debugFrei = true; aktualisiereAnzeige(); },
    });

    // ---------------- Schnittstelle ----------------
    const seiteMitId = (id) => {
      const x = id === undefined ? eigen : findeSeite(id);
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
      /**
       * Lädt eine Schaltung in die eigene Lösung (mit `id` in eine andere Seite) und zeigt sie. Eine Schleife ohne Merker
       * oder Ausgang lädt sie nicht (Meldung in der Statuszeile, false).
       */
      lade(schaltung, id) {
        if (lesen) return false;
        const abgelehnt = seiteMitId(id).modell.vorgabeAbweichung(schaltung) || seiteMitId(id).modell.ladeFehler(schaltung);
        if (abgelehnt) { zeigeMeldung('Nicht geladen: ' + abgelehnt, true); return false; }
        wechsleSeite(seiteMitId(id).id);
        setzeModus('bearbeiten');
        modell.lade(schaltung);
        auswahl.leere();
        ansicht.zoom = 1;
        flaeche.scrollLeft = 0; flaeche.scrollTop = 0;
        geaendert();
        einpassen(true);          // sonst müsste man waagerecht scrollen
        return true;
      },
      modus(neu) {
        if (neu !== undefined) setzeModus(neu);
        return modusName;
      },
      /** Angezeigte Seite: 'eigen', 'muster' oder im Erstellmodus 'probe' (Ausprobieren); mit Argument umschalten. */
      seite(neu) {
        if (neu !== undefined) wechsleSeite(neu);
        return seite.id;
      },
      zoom(neu) {
        if (neu !== undefined) setzeZoom(neu);
        return ansicht.zoom;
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
      zieht: () => !!aktion || leistenZug.zieht(),
      /** Übernimmt einen vollständigen Entwurf der KI (siehe uebernimmKiEntwurf). */
      uebernimmEntwurf: uebernimmKiEntwurf,
      /** Zeigt eine Meldung im Kopfbereich (Erstellmodus). */
      meldung: (text, fehler) => setzeKopfMeldung(text, fehler),
      /** Baut den Editor ab (entfernt die Warnung beim Verlassen der Seite). */
      beende,
    };
    if (fremd) {
      editor.setzeWerte = (werte) => {
        fremdeWerte = werte ? new Map(Object.entries(werte)) : null;
        zeichne();
      };
    }

    zeichne();
    einpassen(true);              // eine breite Ausgangsstellung soll nicht waagerecht scrollen lassen
    seite.gezeigt = true;
    // Ein gespeicherter Stand wird immer gezeigt, auch wenn die Lehrkraft die gesperrte Vorgabe seither geändert hat;
    // die Statuszeile nennt dann, was anders ist.
    const standAbweichung = !erstellen && optionen.stand ? eigen.modell.vorgabeAbweichung(optionen.stand) : null;
    if (standAbweichung) zeigeMeldung(standAbweichung + ' Dein Stand wird so gezeigt, wie du ihn gespeichert hast.', true);
    if (lesen && kannPruefen()) pruefeLoesung();     // nach der Abgabe steht die Rückmeldung sofort da
    if (erstellen && optionen.einfuehrung === true) zeigeEinfuehrung();
    if (erstellen && typeof optionen.beiStart === 'function') {
      try { optionen.beiStart(editor); } catch (fehler) { console.error('LogoEditor: beiStart', fehler); }
    }
    return editor;
  }

  const LogoEditor = {
    starte,
    // Debug-Informationen und die Frage, wer den Knopf sieht (Test ohne Browser: test/logik/editor_debug_test.dart)
    debugText, debugKnopfSichtbar, debugAufgabe, DEBUG_KLICKS, DEBUG_FENSTER_MS,
    // Für die STACK-Frage und die heruntergeladene Seite (stack_frage.dart, stack_quellen.dart)
    standErzeugen, standLesen, standAlsText, standAlsSkript, seiteAlsHtml, dateiname,
    // Für die Papierfassung (druck_fassung.dart)
    druckBausteine, druckVorlage,
    // Nur für Tests ohne Browser
    _modell: {
      Modell, neu: (aufgabe) => new Modell(aufgabe), FORMEN, wegBerechnen, routeLeitungen, verzweigungen, raster, LAYOUT,
      Seiten, ausdruckGroessen, spieleAblauf, zeitdiagramm, kastenVon, rueckmeldungAnzeige, standErzeugen, standLesen, standAlsText, standAlsSkript, seiteAlsHtml, STAND_ANFANG, STAND_ENDE,
      // Erstellmodus
      ErstellModell, ProbeModell, Entwurf, dateiname, formatiereJson, EINGANG_NUMMERN, AUSGANG_NUMMERN,
    },
  };
  global.LogoEditor = LogoEditor;
  if (typeof module === 'object' && module.exports) module.exports = LogoEditor;
})(typeof window !== 'undefined' ? window : globalThis);
