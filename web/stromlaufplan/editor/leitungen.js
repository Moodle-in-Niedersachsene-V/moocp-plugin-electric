/*
 * Leitungslogik des Stromlaufplan-Editors: Verlegen, Enden auf Leitungen und Schienen, Aufschneiden beim Fallenlassen
 * eines Bauteils, Neu-Verlegen beim Verschieben und die Punkte, an denen ein Verbindungspunkt gezeichnet wird. Nur
 * Rechnen mit einfachen Daten: kein DOM, kein Zustand, kein Zufall; das Ergebnis hängt nicht von der Reihenfolge der
 * Eingabelisten ab. Die Verbindungsregel (docs/adr/0014-leitungen-sind-geometrie.md) gilt hier wie im Kern: Ein Punkt
 * ist mit einer Linie verbunden, auf der er liegt; Punkte sind die Anschlüsse und die zwei Enden jeder Leitung.
 *
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanLeitungen). Braucht PlanBibliothek
 * (kern/plan-bibliothek.js) für das Raster; jede Lage eines Bauteils kommt von dort, nicht aus dieser Datei. Die
 * Geometrie der Strecken (Punkt auf Strecke, Überlappung) kommt aus PlanSim, die Verbindungsregel also aus einer Quelle,
 * `klemme` aus EditorTeile (gemeinsam/editor/grund.js).
 *
 * Datenformen
 *   Punkt          [x, y] in Pixeln. Eingaben werden auf das Raster gerundet, alle Ergebnisse liegen auf dem Raster.
 *   Linienzug      Liste von Punkten, waagerechte und senkrechte Abschnitte, ohne Abschnitt der Länge 0 und ohne
 *                  Punkt, der mitten auf einer Geraden liegt (siehe normalisiere). Überall, wo ein Linienzug erwartet
 *                  wird, darf auch eine Leitung { id, punkte } stehen.
 *   Linie          ein Linienzug oder die Linie einer Schiene { x1, y1, x2, y2 } (PlanBibliothek.schienenLinie)
 *   Körper         { x1, y1, x2, y2 }: das Rechteck, das ein Bauteil belegt. Wo es liegt, weiß die Zeichnung des
 *                  Symbols; diese Datei bekommt es gesagt. Sein Rand ist frei, gesperrt ist nur das Innere, damit eine
 *                  Leitung vom Anschluss am Rand wegführen kann.
 *   Hindernisse    { koerper: [Körper], leitungen: [Linienzug], anschluesse: [Punkt] } (alle Felder dürfen fehlen).
 *                  `leitungen` sind die fremden Leitungen (und Schienen als Linienzug): alle außer der, die gelegt wird.
 *                  `anschluesse` sind die Lagen aller Anschlüsse; eine gelegte Leitung berührt keinen davon außer an
 *                  ihren zwei Enden, denn was einen Anschluss berührt, ist mit ihm verbunden.
 *
 * Funktionen
 *   verlege(von, nach, hindernisse)   Linienzug von `von` nach `nach`. Kandidaten in fester Reihenfolge: gerade; L
 *                  senkrecht zuerst; L waagerecht zuerst; Z mit dem Knick auf halber Höhe (senkrecht, waagerecht,
 *                  senkrecht); Z mit dem Knick auf halber Breite (waagerecht, senkrecht, waagerecht). Der erste, der
 *                  keinen Anschluss berührt, kein Körperinneres durchquert und mit keinem Abschnitt einer fremden
 *                  Leitung ein Stück gemeinsam hat (Kreuzen ist erlaubt), gewinnt. Gibt es keinen, gilt der erste, der
 *                  keinen Anschluss berührt (der L senkrecht zuerst, wenn er das tut). Null bei gleichen Enden (es gibt
 *                  nichts zu verlegen) und wenn jeder Kandidat einen Anschluss berührt (es gibt keinen Weg).
 *   verlegeMitUmweg(von, nach, hindernisse, messung)   wie verlege; findet es keinen Weg, sucht es einen auf dem Raster mit mehr
 *                  Knicken: möglichst nicht auf dem Umriss eines Körpers (dort sähe man die Leitung nicht), dann mit den
 *                  wenigsten Knicken, dann der kürzeste; er berührt keine Anschlüsse und Leitungsenden, läuft nicht längs
 *                  einer fremden Linie und nicht über den linken oder oberen Rand des Plans. Null, wenn es auch so keinen
 *                  Weg gibt. Wo verlege einen Weg findet, ist es genau dieser. Die Suche auf dem Raster untersucht
 *                  höchstens eine feste Zahl von Zuständen (Rasterpunkt und Richtung), damit die Vorschau beim Ziehen
 *                  flüssig bleibt; reicht das nicht, gilt ebenfalls: kein Weg. `messung.besucht` (freiwillig) nennt danach
 *                  die Zahl der untersuchten Zustände, wenn gesucht wurde.
 *   suche(von, ziel, hindernisse)   Linienzug von `von` zu `ziel` ({ punkt } oder { linie }), gesucht auf dem Raster als
 *                  kürzester Weg mit wenigen Knicken. Hindernisse wie bei verlege; zusätzlich berührt der Weg keine Enden
 *                  fremder Leitungen und läuft nicht längs einer fremden Linie. Ist das Ziel eine Linie (Leitung oder
 *                  Schiene, nicht unter `leitungen`), endet der Weg an dem Punkt darauf, den er zuerst erreicht und der
 *                  nichts anderes berührt. Nur zum Verlegen beim Laden, wo die festen Kandidaten von `verlege` in dichten
 *                  Plänen keinen Weg finden; null, wenn es keinen gibt. Ist `von` von Leitungen umstellt, die dort enden,
 *                  beginnt der Weg auf einer von ihnen (nahe am Ziel): Ein Ende auf ihrer Linie ist mit ihr verbunden.
 *   verschiebeAbschnitt(linienzug, index, ziel, enden)   Der Abschnitt `index` (zwischen Punkt index und index + 1) rückt
 *                  quer zu sich auf die Koordinate von `ziel`; die Nachbarabschnitte werden länger oder kürzer. Ein
 *                  Endabschnitt nur mit `enden` ({ anschluesse: [Punkt], traeger: [Linie] }, `traeger` die übrigen
 *                  Leitungen und die Schienen), sonst null. Ein Ende an einem Anschluss bleibt dort: Die Leitung verlässt ihn ein
 *                  Raster weit in der alten Richtung und knickt dann ab (ist der Abschnitt dafür zu kurz, sofort). Ebenso
 *                  ein Ende auf einem Träger, der nicht bis zur neuen Lage reicht. Reicht er bis dorthin, gleitet das
 *                  Ende auf ihm mit; ein freies Ende wandert mit, ebenso eines, an dem nur eine Leitung endet, die quer zum
 *                  Abschnitt wegführt (die beiden sind eine Ecke). `index` zählt im übergebenen Linienzug, der nicht
 *                  vorher bereinigt wird.
 *   ueberlappung(a, b)   die Länge in Pixeln, auf der die zwei Linien übereinanderliegen (0 beim Kreuzen oder Berühren)
 *   durchquertKoerper(linienzug, koerper)   ob ein Abschnitt das Innere des Körpers durchquert
 *   projiziere(punkt, linie)   der Punkt der Linie, der dem Rasterpunkt unter dem Zeiger am nächsten liegt (bei
 *                  Gleichstand der erste Abschnitt); damit endet eine Leitung auf einer Leitung oder Schiene.
 *   schneideLeitung(linienzug, anschluesse)   Ein Bauteil fällt auf eine Leitung. `anschluesse` sind die Lagen aller
 *                  Anschlüsse des Bauteils ([Punkt], PlanBibliothek.anschlussLagen). Liegen genau zwei davon auf der
 *                  Leitung, ist das Ergebnis { vorn, hinten }: das Stück vor dem ersten und das hinter dem zweiten
 *                  Anschluss (in Richtung der Leitung), je ein Linienzug oder null, wenn das Stück keine Länge hat.
 *                  Sonst (kein, ein oder mehr als zwei Anschlüsse darauf) null: dann wird nichts geschnitten.
 *                  Ein dreipoliges Bauteil über drei Leitungen ruft das je Leitung auf. Die Kennungen der Stücke
 *                  vergibt das Modell.
 *   legeNeu(leitungen, bewegung, koerper, anschluesse)   Eine Bewegung der Anlage, Ergebnis: alle Leitungen in der Reihenfolge der
 *                  Eingabe (flache Kopien mit neuem `punkte`). `bewegung`: { anschluesse: [{ alt, neu }],
 *                  schienen: [{ alt, neu, halt }] } mit den Punkten der Anschlüsse eines bewegten Bauteils und den Linien
 *                  einer bewegten Schiene, jeweils vorher und nachher (`halt`, freiwillig: Punkte, an denen ein Ende nicht mitgeht). Eine Leitung, die an einem bewegten Anschluss
 *                  endet, wird vom neuen Anschluss zu ihrem anderen Ende neu verlegt (mit `koerper` und `anschluesse`
 *                  nach der Bewegung; fremd sind die nicht angeschlossenen Leitungen und die in diesem Zug schon neu
 *                  gelegten, damit sie nicht übereinander zu liegen kommen). Findet verlege keinen Weg, der keinen
 *                  Anschluss berührt, gilt der von `suche`, und gibt es auch den nicht, der Weg ohne die Regel für
 *                  Anschlüsse; das Modell meldet das. Ein Ende, das auf einer
 *                  bewegten Schiene oder auf einer Leitung lag, die in diesem Zug neu gelegt wurde, und nun nicht
 *                  mehr darauf liegt, folgt: Bei einer neu verlegten Leitung wird sie mit dem neuen Ende neu
 *                  verlegt, bei den übrigen auf die neue Linie projiziert; dabei bleibt die Leitung bis auf ihren
 *                  letzten Abschnitt, der sich streckt und bei Bedarf einen Knick bekommt, wie sie ist. Fällt ein neu
 *                  gelegtes Ende mit dem anderen zusammen, hat der Linienzug nur noch einen Punkt; das Modell löscht
 *                  eine solche Leitung. Leitungen ohne Punkte bleiben unverändert. Ketten (Ende auf Leitung auf
 *                  Leitung) werden Runde für Runde nachgezogen.
 *   verzweigungspunkte(leitungen, anschluesse, schienen)   die Punkte, an denen ein Verbindungspunkt gezeichnet wird,
 *                  sortiert nach x, dann y. `anschluesse` ([Punkt]) und `schienen` ([Linie einer Schiene]) sind
 *                  optional. In Frage kommen die Anschlüsse, die Leitungsenden und die Knicke. Gezählt werden die
 *                  verschiedenen Richtungen von Leitungen und Schienen, die dort zusammenkommen, plus je ein Anschluss;
 *                  ab drei ist es ein Punkt. An einem Anschluss oder Leitungsende zählt alles, was dort liegt. An einem
 *                  bloßen Knick zählt nur, was verbunden ist: Linien, die dort eine Richtung gemeinsam haben, liegen ein
 *                  Stück übereinander (etwa eine Leitung, die von ihrem Knick an längs einer Schiene ausläuft); zwei
 *                  Knicke, die sich nur Ecke an Ecke berühren, verbinden nichts. Ein bloßes Kreuzen hat weder Ende noch
 *                  Knick dort, ein Anschluss mit zwei Leitungen hat drei.
 *   beruehrteAnschluesse(linienzug, anschluesse)   die Anschlüsse ([Punkt]), die der Linienzug berührt, ohne dass sie
 *                  an einem seiner zwei Enden liegen
 *   normalisiere(punkte)   rundet auf das Raster, entfernt doppelte Punkte und Punkte mitten auf einer Geraden
 *                  (auch eine Spitze, die zurückläuft)
 *   liegtAuf(punkt, linie)   ob der Punkt auf der Linie liegt
 *   aufRaster(wert)   rundet auf das Raster; `kopie(punkt)` kopiert einen Punkt, `gleich(a, b)` vergleicht zwei Punkte
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) {
    require('../../gemeinsam/editor/grund.js');
    module.exports = fabrik(require('../kern/plan-bibliothek.js'), require('../kern/plan-sim.js'), globalThis.EditorTeile);
  } else {
    wurzel.PlanLeitungen = fabrik(wurzel.PlanBibliothek, wurzel.PlanSim, wurzel.EditorTeile);
  }
})(typeof self !== 'undefined' ? self : this, function (PlanBibliothek, PlanSim, EditorTeile) {
  'use strict';

  if (!PlanBibliothek || !PlanSim || !EditorTeile || !EditorTeile.klemme) {
    throw new Error('PlanLeitungen: PlanBibliothek, PlanSim (kern/) und EditorTeile (gemeinsam/editor/grund.js) müssen vorher geladen sein.');
  }

  const RASTER = PlanBibliothek.RASTER;
  const { klemme } = EditorTeile;

  // ------------------------------------------------------------------
  // Punkte und Linienzüge
  // ------------------------------------------------------------------
  function aufRaster(wert) {
    return Math.floor(wert / RASTER + 0.5) * RASTER;
  }

  function rasterPunkt(p) {
    return [aufRaster(p[0]), aufRaster(p[1])];
  }

  function kopie(p) {
    return p.slice(0, 2);
  }

  function gleich(a, b) {
    return a[0] === b[0] && a[1] === b[1];
  }

  function punkteVon(leitung) {
    return Array.isArray(leitung) ? leitung : leitung.punkte;
  }

  function kollinear(a, b, c) {
    return (a[0] === b[0] && b[0] === c[0]) || (a[1] === b[1] && b[1] === c[1]);
  }

  function normalisiere(punkte) {
    const aus = [];
    punkte.forEach((roh) => {
      const p = rasterPunkt(roh);
      if (aus.length > 0 && gleich(aus[aus.length - 1], p)) return;
      aus.push(p);
      while (aus.length >= 3 && kollinear(aus[aus.length - 3], aus[aus.length - 2], aus[aus.length - 1])) {
        aus.splice(aus.length - 2, 1);
        if (aus.length >= 2 && gleich(aus[aus.length - 1], aus[aus.length - 2])) aus.pop();
      }
    });
    return aus;
  }

  // ------------------------------------------------------------------
  // Strecken und Linien
  // ------------------------------------------------------------------
  /** Die Abschnitte einer Linie als { a, b }; eine Schienenlinie ist ein einziger. */
  function strecken(linie) {
    const aus = [];
    if (Array.isArray(linie)) {
      for (let i = 1; i < linie.length; i++) aus.push({ a: linie[i - 1], b: linie[i] });
    } else {
      aus.push({ a: [linie.x1, linie.y1], b: [linie.x2, linie.y2] });
    }
    return aus;
  }

  // Die Geometrie der Strecken steht im Kern (PlanSim): Er bildet daraus die Netze, der Editor muss dieselbe Verbindungsregel
  // anwenden. Hier nur die Umrechnung der Strecke { a, b } in die Form des Kerns.
  const imKern = (s) => PlanSim.streckeVon(s.a, s.b);

  function liegtAufStrecke(p, s) {
    return PlanSim.punktAufStrecke({ x: p[0], y: p[1] }, imKern(s));
  }

  function liegtAuf(punkt, linie) {
    return strecken(punkteOderLinie(linie)).some((s) => liegtAufStrecke(punkt, s));
  }

  /** Eine Leitung { punkte } wird zu ihrem Linienzug, eine Schienenlinie bleibt, was sie ist. */
  function punkteOderLinie(linie) {
    return !Array.isArray(linie) && Array.isArray(linie.punkte) ? linie.punkte : linie;
  }

  function laenge(s) {
    return Math.abs(s.b[0] - s.a[0]) + Math.abs(s.b[1] - s.a[1]);
  }

  /** Zwei Strecken auf derselben Geraden mit einem gemeinsamen Stück (Berühren in einem Punkt zählt nicht). */
  function ueberlappen(s, t) {
    return PlanSim.ueberlappen(imKern(s), imKern(t));
  }

  /** Ob die Strecke das Innere des Körpers durchquert; sein Rand ist frei. */
  function durchquert(s, koerper) {
    const x1 = Math.min(koerper.x1, koerper.x2);
    const x2 = Math.max(koerper.x1, koerper.x2);
    const y1 = Math.min(koerper.y1, koerper.y2);
    const y2 = Math.max(koerper.y1, koerper.y2);
    if (s.a[1] === s.b[1]) {
      return (
        s.a[1] > y1 && s.a[1] < y2 && Math.max(Math.min(s.a[0], s.b[0]), x1) < Math.min(Math.max(s.a[0], s.b[0]), x2)
      );
    }
    if (s.a[0] === s.b[0]) {
      return (
        s.a[0] > x1 && s.a[0] < x2 && Math.max(Math.min(s.a[1], s.b[1]), y1) < Math.min(Math.max(s.a[1], s.b[1]), y2)
      );
    }
    return false;
  }

  // ------------------------------------------------------------------
  // Verlegen
  // ------------------------------------------------------------------
  function blockiert(linienzug, hindernisse) {
    const koerper = hindernisse.koerper || [];
    const fremde = (hindernisse.leitungen || []).map((l) => strecken(punkteVon(l)));
    return strecken(linienzug).some(
      (s) => koerper.some((k) => durchquert(s, k)) || fremde.some((liste) => liste.some((f) => ueberlappen(s, f))),
    );
  }

  function beruehrteAnschluesse(linienzug, anschluesse) {
    const zug = punkteVon(linienzug);
    if (!Array.isArray(zug) || zug.length < 2) return [];
    const liste = strecken(zug);
    const erster = zug[0];
    const letzter = zug[zug.length - 1];
    const aus = [];
    (anschluesse || []).forEach((roh) => {
      const p = rasterPunkt(roh);
      if (gleich(p, erster) || gleich(p, letzter)) return;
      if (liste.some((s) => liegtAufStrecke(p, s))) aus.push(p);
    });
    return aus;
  }

  function verlege(von, nach, hindernisse) {
    const a = rasterPunkt(von);
    const b = rasterPunkt(nach);
    if (gleich(a, b)) return null;
    const ax = a[0];
    const ay = a[1];
    const bx = b[0];
    const by = b[1];
    const mitteY = aufRaster((ay + by) / 2);
    const mitteX = aufRaster((ax + bx) / 2);
    const lSenkrecht = [a, [ax, by], b];
    const kandidaten = [
      [a, b],
      lSenkrecht,
      [a, [bx, ay], b],
      [a, [ax, mitteY], [bx, mitteY], b],
      [a, [mitteX, ay], [mitteX, by], b],
    ];
    const h = hindernisse || {};
    const sauber = (weg) => beruehrteAnschluesse(weg, h.anschluesse).length === 0;
    // Ohne gemeinsame Gerade ist der erste Kandidat keiner; er wird dann übersprungen.
    const ersterGerade = a[0] === b[0] || a[1] === b[1];
    const wege = kandidaten.slice(ersterGerade ? 0 : 1).map(normalisiere).filter(sauber);
    const frei = wege.find((weg) => !blockiert(weg, h));
    if (frei) return frei;
    const rueckfall = normalisiere(lSenkrecht);
    if (sauber(rueckfall)) return rueckfall;
    return wege.length > 0 ? wege[0] : null;
  }

  // ------------------------------------------------------------------
  // Suche
  // ------------------------------------------------------------------
  const SUCHE_RAND = 5;
  const KNICK_KOSTEN = 3;
  const SUCHE_MAX_KNOTEN = 250000;
  // Reicht für das ganze Feld eines Plans von 2000 mal 1200 (rund 110000 Zustände).
  const UMWEG_BUDGET = 110000;
  // Beim Laden zählen Länge und Knicke zusammen: ein Knick so viel wie drei Stufen.
  const GEMISCHT = { knick: KNICK_KOSTEN * RASTER, umriss: 0, abNull: false };
  // Beim Umweg zählt ein Knick mehr als jede Länge, die im Suchfeld möglich ist, und eine Stufe auf dem Umriss eines
  // Körpers mehr als jede Zahl von Knicken: So gilt die Rangfolge Umriss, Knicke, Länge mit einer einzigen Zahl.
  // Der Umweg wird beim Ziehen einer Leitung bei jedem Rasterschritt gesucht und am schwersten ist, keinen zu finden:
  // Dann wäre das ganze Feld zu untersuchen. Das Budget begrenzt das; ist es erschöpft, gibt es keinen Weg.
  const UMWEG = { knick: 1e7, umriss: 1e12, abNull: true, budget: UMWEG_BUDGET };

  function schluesselVon(x, y) {
    return x + ',' + y;
  }

  /** Die Rasterpunkte längs der Strecke s (beide Enden eingeschlossen). */
  function rasterpunkteAn(s, tu) {
    const dx = Math.sign(s.b[0] - s.a[0]);
    const dy = Math.sign(s.b[1] - s.a[1]);
    let x = s.a[0];
    let y = s.a[1];
    for (;;) {
      tu(x, y);
      if (x === s.b[0] && y === s.b[1]) return;
      x += dx * RASTER;
      y += dy * RASTER;
    }
  }

  // Bits einer Stufe im Suchfeld.
  const STUFE_GESPERRT = 1;
  const STUFE_UMRISS = 2;

  /**
   * Das Suchfeld von (x1, y1) mit `spalten` mal `zeilen` Rasterpunkten, in das alle Hindernisse einmal eingetragen
   * werden, damit ein Schritt der Suche nur nachsieht und nicht jedes Mal jeden Körper prüft. `punkte` und
   * `koerperInneres` zählen je Rasterpunkt, `rechts` und `runter` je Stufe von dem Punkt aus nach rechts oder unten.
   */
  function suchfeld(x1, y1, spalten, zeilen) {
    const anzahl = spalten * zeilen;
    const punkte = new Uint8Array(anzahl);
    const koerperInneres = new Uint8Array(anzahl);
    const rechts = new Uint8Array(anzahl);
    const runter = new Uint8Array(anzahl);

    /** Die Nummer des Rasterpunkts (x, y); -1, wenn er nicht im Feld liegt. */
    function nummer(x, y) {
      const s = (x - x1) / RASTER;
      const z = (y - y1) / RASTER;
      return Number.isInteger(s) && Number.isInteger(z) && s >= 0 && s < spalten && z >= 0 && z < zeilen ? z * spalten + s : -1;
    }

    function sperreStufe(ax, ay, bx, by) {
      const i = nummer(Math.min(ax, bx), Math.min(ay, by));
      if (i >= 0) (ay === by ? rechts : runter)[i] |= STUFE_GESPERRT;
    }

    /** Setzt `bit` in `ziel` an allen Stellen der Spalten s1 bis s2 und der Zeilen z1 bis z2, soweit sie im Feld liegen. */
    function fuelle(ziel, s1, s2, z1, z2, bit) {
      for (let z = Math.max(z1, 0); z <= Math.min(z2, zeilen - 1); z++) {
        for (let s = Math.max(s1, 0); s <= Math.min(s2, spalten - 1); s++) ziel[z * spalten + s] |= bit;
      }
    }

    /** Ein Körper: Inneres (Punkte und Stufen, die es durchqueren) und Umriss. */
    function trageKoerper(k) {
      const kx1 = Math.min(k.x1, k.x2);
      const kx2 = Math.max(k.x1, k.x2);
      const ky1 = Math.min(k.y1, k.y2);
      const ky2 = Math.max(k.y1, k.y2);
      const sp = (x) => (x - x1) / RASTER;
      const ze = (y) => (y - y1) / RASTER;
      // Die Rasterpunkte echt zwischen den Rändern und die Stufen, die ein Stück dazwischen haben.
      const innenS = [Math.floor(sp(kx1)) + 1, Math.ceil(sp(kx2)) - 1];
      const innenZ = [Math.floor(ze(ky1)) + 1, Math.ceil(ze(ky2)) - 1];
      fuelle(koerperInneres, innenS[0], innenS[1], innenZ[0], innenZ[1], 1);
      if (kx1 < kx2) fuelle(rechts, Math.floor(sp(kx1)), innenS[1], innenZ[0], innenZ[1], STUFE_GESPERRT);
      if (ky1 < ky2) fuelle(runter, innenS[0], innenS[1], Math.floor(ze(ky1)), innenZ[1], STUFE_GESPERRT);
      [ky1, ky2].forEach((y) => {
        if (Number.isInteger(ze(y))) fuelle(rechts, Math.ceil(sp(kx1)), Math.floor(sp(kx2)) - 1, ze(y), ze(y), STUFE_UMRISS);
      });
      [kx1, kx2].forEach((x) => {
        if (Number.isInteger(sp(x))) fuelle(runter, sp(x), sp(x), Math.ceil(ze(ky1)), Math.floor(ze(ky2)) - 1, STUFE_UMRISS);
      });
    }

    return { nummer, punkte, koerperInneres, rechts, runter, sperreStufe, trageKoerper };
  }

  /**
   * Die Suche auf dem Raster; null ohne Weg. Mit `wertung.budget` auch dann null, wenn sie so viele Zustände untersucht
   * hat; `messung.besucht` zählt die untersuchten (freiwillig).
   */
  function sucheDirekt(von, ziel, hindernisse, wertung, messung) {
    const h = hindernisse || {};
    const start = rasterPunkt(von);
    const zielPunkt = ziel.punkt ? rasterPunkt(ziel.punkt) : null;
    const zielStrecken = zielPunkt ? [] : strecken(punkteOderLinie(ziel.linie));
    const koerper = h.koerper || [];
    const anschluesse = (h.anschluesse || []).map(rasterPunkt);

    // Suchfeld: alles, was zählt, mit Rand.
    let x1 = start[0];
    let y1 = start[1];
    let x2 = start[0];
    let y2 = start[1];
    const nimm = (x, y) => {
      x1 = Math.min(x1, x);
      y1 = Math.min(y1, y);
      x2 = Math.max(x2, x);
      y2 = Math.max(y2, y);
    };
    if (zielPunkt) nimm(zielPunkt[0], zielPunkt[1]);
    zielStrecken.forEach((st) => {
      nimm(st.a[0], st.a[1]);
      nimm(st.b[0], st.b[1]);
    });
    koerper.forEach((k) => {
      nimm(k.x1, k.y1);
      nimm(k.x2, k.y2);
    });
    anschluesse.forEach((p) => nimm(p[0], p[1]));
    x1 = aufRaster(x1) - SUCHE_RAND * RASTER;
    y1 = aufRaster(y1) - SUCHE_RAND * RASTER;
    x2 = aufRaster(x2) + SUCHE_RAND * RASTER;
    y2 = aufRaster(y2) + SUCHE_RAND * RASTER;
    const spalten = (x2 - x1) / RASTER + 1;
    const zeilen = (y2 - y1) / RASTER + 1;
    if (spalten * zeilen > SUCHE_MAX_KNOTEN) return null;
    // Der Plan beginnt links oben bei 0; dorthinaus darf nur, wer schon draußen beginnt oder endet.
    const links = wertung.abNull ? Math.min(Math.max(x1, 0), start[0], zielPunkt ? zielPunkt[0] : 0) : x1;
    const oben = wertung.abNull ? Math.min(Math.max(y1, 0), start[1], zielPunkt ? zielPunkt[1] : 0) : y1;

    // Was ein Weg nicht berühren darf: Anschlüsse und Enden fremder Leitungen (ausgenommen Start und Ziel), das Innere von Körpern.
    const feld = suchfeld(x1, y1, spalten, zeilen);
    const sperre = (p) => {
      const i = feld.nummer(p[0], p[1]);
      if (i >= 0) feld.punkte[i] = 1;
    };
    const aufFremdem = new Uint8Array(spalten * zeilen);
    anschluesse.forEach(sperre);
    (h.leitungen || []).forEach((l) => {
      const zug = punkteVon(l);
      if (Array.isArray(zug) && zug.length >= 2) {
        sperre(zug[0]);
        sperre(zug[zug.length - 1]);
      }
      strecken(zug).forEach((st) => {
        rasterpunkteAn(st, (x, y) => {
          const i = feld.nummer(x, y);
          if (i >= 0) aufFremdem[i] = 1;
        });
        // Längs einer fremden Leitung zu laufen verbindet; die Stufen darauf sind gesperrt.
        const mal = laenge(st) / RASTER;
        const dx = Math.sign(st.b[0] - st.a[0]) * RASTER;
        const dy = Math.sign(st.b[1] - st.a[1]) * RASTER;
        for (let i = 0; i < mal; i++) {
          const x = st.a[0] + dx * i;
          const y = st.a[1] + dy * i;
          feld.sperreStufe(x, y, x + dx, y + dy);
        }
      });
    });
    koerper.forEach(feld.trageKoerper);
    feld.punkte[feld.nummer(start[0], start[1])] = 0;
    if (zielPunkt) feld.punkte[feld.nummer(zielPunkt[0], zielPunkt[1])] = 0;

    // Die Ziele: der Punkt oder alle Rasterpunkte der Linie, die nichts anderes berühren.
    const ziele = new Uint8Array(spalten * zeilen);
    if (zielPunkt) ziele[feld.nummer(zielPunkt[0], zielPunkt[1])] = 1;
    else {
      zielStrecken.forEach((st) => {
        rasterpunkteAn(st, (x, y) => {
          const i = feld.nummer(x, y);
          if (i >= 0 && !feld.punkte[i] && !aufFremdem[i]) ziele[i] = 1;
        });
      });
    }

    // Dijkstra mit Knickstrafe; Zustand: Rasterpunkt und Richtung der letzten Stufe (4: Start).
    const RICHTUNGEN = [
      { x: 0, y: -1 },
      { x: 0, y: 1 },
      { x: -1, y: 0 },
      { x: 1, y: 0 },
    ];
    const kosten = new Float64Array(spalten * zeilen * 5).fill(Infinity);
    const davor = new Int32Array(spalten * zeilen * 5).fill(-1);
    const halde = [];
    let zaehler = 0;
    const lege = (eintrag) => {
      halde.push(eintrag);
      let i = halde.length - 1;
      while (i > 0) {
        const eltern = (i - 1) >> 1;
        if (vergleicheEintrag(halde[eltern], halde[i]) <= 0) break;
        const t = halde[eltern];
        halde[eltern] = halde[i];
        halde[i] = t;
        i = eltern;
      }
    };
    const nimmKleinsten = () => {
      const oben = halde[0];
      const letzter = halde.pop();
      if (halde.length > 0) {
        halde[0] = letzter;
        let i = 0;
        for (;;) {
          const l = 2 * i + 1;
          const r = l + 1;
          let m = i;
          if (l < halde.length && vergleicheEintrag(halde[l], halde[m]) < 0) m = l;
          if (r < halde.length && vergleicheEintrag(halde[r], halde[m]) < 0) m = r;
          if (m === i) break;
          const t = halde[m];
          halde[m] = halde[i];
          halde[i] = t;
          i = m;
        }
      }
      return oben;
    };
    const anfang = feld.nummer(start[0], start[1]) * 5 + 4;
    kosten[anfang] = 0;
    lege({ k: 0, n: zaehler++, z: anfang });
    let besucht = 0;
    let fertig = -1;
    while (halde.length > 0) {
      const e = nimmKleinsten();
      if (e.k > kosten[e.z]) continue;
      if (besucht === wertung.budget) break;
      besucht++;
      const d = e.z % 5;
      const hier = (e.z - d) / 5;
      if (ziele[hier]) {
        fertig = e.z;
        break;
      }
      const spalte = hier % spalten;
      const x = x1 + spalte * RASTER;
      const y = y1 + ((hier - spalte) / spalten) * RASTER;
      for (let r = 0; r < 4; r++) {
        const nx = x + RICHTUNGEN[r].x * RASTER;
        const ny = y + RICHTUNGEN[r].y * RASTER;
        if (nx < links || nx > x2 || ny < oben || ny > y2) continue;
        const dort = hier + RICHTUNGEN[r].y * spalten + RICHTUNGEN[r].x;
        const stufe = r < 2 ? feld.runter[r === 0 ? dort : hier] : feld.rechts[r === 2 ? dort : hier];
        if ((feld.punkte[dort] && !ziele[dort]) || feld.koerperInneres[dort] || stufe & STUFE_GESPERRT) continue;
        const neu = e.k + RASTER + (d !== 4 && d !== r ? wertung.knick : 0) + (stufe & STUFE_UMRISS ? wertung.umriss : 0);
        const nz = dort * 5 + r;
        if (kosten[nz] <= neu) continue;
        kosten[nz] = neu;
        davor[nz] = e.z;
        lege({ k: neu, n: zaehler++, z: nz });
      }
    }
    if (messung) messung.besucht = besucht;
    if (fertig < 0) return null;
    const rueckwaerts = [];
    for (let z = fertig; z >= 0; z = davor[z]) {
      const i = Math.floor(z / 5);
      rueckwaerts.push([x1 + (i % spalten) * RASTER, y1 + Math.floor(i / spalten) * RASTER]);
    }
    return normalisiere(rueckwaerts.reverse());
  }

  function vergleicheEintrag(a, b) {
    return a.k - b.k || a.n - b.n;
  }

  // Mehr Anfänge als diese probiert die Suche nicht: Gibt es von den nächsten keinen Weg, gibt es meist keinen.
  const SUCHE_ANFAENGE = 12;

  function verlegeMitUmweg(von, nach, hindernisse, messung) {
    const einfach = verlege(von, nach, hindernisse);
    if (einfach !== null || gleich(rasterPunkt(von), rasterPunkt(nach))) return einfach;
    return sucheDirekt(von, { punkt: nach }, hindernisse, UMWEG, messung);
  }

  function suche(von, ziel, hindernisse) {
    const direkt = sucheDirekt(von, ziel, hindernisse, GEMISCHT);
    if (direkt !== null) return direkt;
    // Ein Anschluss hat nur so viele freie Richtungen, wie Körper und Leitungen ihm lassen. Sind alle von Leitungen belegt,
    // die dort enden, zweigt der Weg von einer von ihnen ab: Ein Ende auf ihrer Linie ist mit ihr und damit mit dem Anschluss verbunden.
    const h = hindernisse || {};
    const start = rasterPunkt(von);
    const sperren = (h.anschluesse || []).map(rasterPunkt);
    const enden = [];
    const anfaenge = {};
    (h.leitungen || []).forEach((l) => {
      const zug = punkteVon(l);
      if (!Array.isArray(zug) || zug.length < 2) return;
      enden.push(rasterPunkt(zug[0]), rasterPunkt(zug[zug.length - 1]));
    });
    (h.leitungen || []).forEach((l) => {
      const zug = punkteVon(l);
      if (!Array.isArray(zug) || zug.length < 2) return;
      if (!gleich(rasterPunkt(zug[0]), start) && !gleich(rasterPunkt(zug[zug.length - 1]), start)) return;
      strecken(zug).forEach((st) => {
        rasterpunkteAn(st, (x, y) => {
          const p = [x, y];
          if (!sperren.some((q) => gleich(q, p)) && !enden.some((q) => gleich(q, p))) anfaenge[schluesselVon(x, y)] = p;
        });
      });
    });
    const richtung = ziel.punkt ? rasterPunkt(ziel.punkt) : projiziere(start, ziel.linie);
    const abstand = (p) => Math.abs(p[0] - richtung[0]) + Math.abs(p[1] - richtung[1]);
    const liste = Object.keys(anfaenge)
      .map((k) => anfaenge[k])
      .sort((a, b) => abstand(a) - abstand(b) || a[0] - b[0] || a[1] - b[1])
      .slice(0, SUCHE_ANFAENGE);
    for (let i = 0; i < liste.length; i++) {
      const weg = sucheDirekt(liste[i], ziel, hindernisse, GEMISCHT);
      if (weg !== null) return weg;
    }
    return null;
  }

  function verschiebeAbschnitt(linienzug, index, ziel, enden) {
    const p = punkteVon(linienzug);
    const letzter = p.length - 2;
    if (!(index >= 0 && index <= letzter)) return null;
    if (!enden && (index === 0 || index === letzter)) return null;
    const z = rasterPunkt(ziel);
    const a = p[index];
    const b = p[index + 1];
    const achse = a[0] === b[0] ? 0 : 1;
    const ruecke = (q) => {
      const r = kopie(q);
      r[achse] = z[achse];
      return r;
    };
    // Ein Ende, das nicht mitkann, weil es an etwas hängt, das stehen bleibt.
    const haengt = (e) => {
      if ((enden.anschluesse || []).some((q) => gleich(rasterPunkt(q), e))) return true;
      // Eine Leitung, die hier endet und quer zum Stück wegführt, ist mit ihm eine Ecke: Ihr Ende geht mit.
      const fuehrtQuerWeg = (t) => {
        if (!Array.isArray(t) || t.length < 2) return false;
        const nachbar = gleich(t[0], e) ? t[1] : gleich(t[t.length - 1], e) ? t[t.length - 2] : null;
        return nachbar !== null && nachbar[1 - achse] === e[1 - achse];
      };
      const unter = (enden.traeger || []).filter((t) => liegtAuf(e, t) && !fuehrtQuerWeg(t));
      return unter.length > 0 && !unter.some((t) => liegtAuf(ruecke(e), t));
    };
    const stubA = index === 0 && haengt(a);
    const stubB = index === letzter && haengt(b);
    // Passen die Stummel nicht mehr neben ein Stück von mindestens einem Raster, knickt die Leitung gleich am Ende ab.
    const stummel = laenge({ a: a, b: b }) >= (1 + stubA + stubB) * RASTER ? RASTER : 0;
    const richtung = [Math.sign(b[0] - a[0]) * stummel, Math.sign(b[1] - a[1]) * stummel];
    const sA = [a[0] + richtung[0], a[1] + richtung[1] ];
    const sB = [b[0] - richtung[0], b[1] - richtung[1] ];
    const kopf = index > 0 ? p.slice(0, index).concat([ruecke(a)]) : stubA ? [a, sA, ruecke(sA)] : [ruecke(a)];
    const fuss = index < letzter ? [ruecke(b)].concat(p.slice(index + 2)) : stubB ? [ruecke(sB), sB, b] : [ruecke(b)];
    return normalisiere(kopf.concat(fuss));
  }

  function ueberlappung(a, b) {
    let summe = 0;
    strecken(punkteOderLinie(a)).forEach((s) => {
      strecken(punkteOderLinie(b)).forEach((t) => {
        if (!ueberlappen(s, t)) return;
        const achse = s.a[0] === s.b[0] ? 1 : 0;
        const von = Math.max(Math.min(s.a[achse], s.b[achse]), Math.min(t.a[achse], t.b[achse]));
        const bis = Math.min(Math.max(s.a[achse], s.b[achse]), Math.max(t.a[achse], t.b[achse]));
        summe += bis - von;
      });
    });
    return summe;
  }

  function durchquertKoerper(linienzug, koerper) {
    return strecken(punkteVon(linienzug)).some((s) => durchquert(s, koerper));
  }

  // ------------------------------------------------------------------
  // Enden auf Linien
  // ------------------------------------------------------------------
  function projiziere(punkt, linie) {
    const p = rasterPunkt(punkt);
    let beste = null;
    let abstand = Infinity;
    strecken(punkteOderLinie(linie)).forEach((s) => {
      const q = [
        klemme(p[0], Math.min(s.a[0], s.b[0]), Math.max(s.a[0], s.b[0])),
        klemme(p[1], Math.min(s.a[1], s.b[1]), Math.max(s.a[1], s.b[1])),
      ];
      const d = (q[0] - p[0]) * (q[0] - p[0]) + (q[1] - p[1]) * (q[1] - p[1]);
      if (d < abstand) {
        abstand = d;
        beste = q;
      }
    });
    return beste;
  }

  /** Die Strecke längs des Linienzugs, bei der der Punkt liegt, gemessen vom Anfang; null, wenn er nicht darauf liegt. */
  function stelleAmZug(p, zug) {
    let gelaufen = 0;
    const liste = strecken(zug);
    for (let i = 0; i < liste.length; i++) {
      if (liegtAufStrecke(p, liste[i])) {
        return gelaufen + Math.abs(p[0] - liste[i].a[0]) + Math.abs(p[1] - liste[i].a[1]);
      }
      gelaufen += laenge(liste[i]);
    }
    return null;
  }

  function punktBei(zug, stelle) {
    let gelaufen = 0;
    const liste = strecken(zug);
    for (let i = 0; i < liste.length; i++) {
      const l = laenge(liste[i]);
      if (l > 0 && stelle <= gelaufen + l) {
        const t = (stelle - gelaufen) / l;
        return [
          liste[i].a[0] + (liste[i].b[0] - liste[i].a[0]) * t,
          liste[i].a[1] + (liste[i].b[1] - liste[i].a[1]) * t,
        ];
      }
      gelaufen += l;
    }
    return kopie(zug[zug.length - 1]);
  }

  /** Das Stück des Zugs zwischen zwei Stellen; null, wenn es keine Länge hat. */
  function stueck(zug, von, bis) {
    if (bis <= von) return null;
    const aus = [punktBei(zug, von)];
    let gelaufen = 0;
    strecken(zug).forEach((s) => {
      gelaufen += laenge(s);
      if (gelaufen > von && gelaufen < bis) aus.push(kopie(s.b));
    });
    aus.push(punktBei(zug, bis));
    const zugNeu = normalisiere(aus);
    return zugNeu.length >= 2 ? zugNeu : null;
  }

  function schneideLeitung(linienzug, anschluesse) {
    const zug = punkteVon(linienzug);
    const stellen = [];
    const gesehen = {};
    anschluesse.forEach((roh) => {
      const p = rasterPunkt(roh);
      const schluessel = p[0] + ',' + p[1];
      if (gesehen[schluessel]) return;
      gesehen[schluessel] = true;
      const stelle = stelleAmZug(p, zug);
      if (stelle !== null) stellen.push(stelle);
    });
    if (stellen.length !== 2) return null;
    stellen.sort((x, y) => x - y);
    let gesamt = 0;
    strecken(zug).forEach((s) => {
      gesamt += laenge(s);
    });
    return { vorn: stueck(zug, 0, stellen[0]), hinten: stueck(zug, stellen[1], gesamt) };
  }

  // ------------------------------------------------------------------
  // Neu-Verlegen beim Verschieben
  // ------------------------------------------------------------------
  /** Ersetzt ein Ende durch q; der Abschnitt am Ende streckt sich, ein neuer Knick sorgt für die Rechtwinkligkeit. */
  function ersetzeEnde(zug, amAnfang, q) {
    if (zug.length < 2) return zug;
    const p = amAnfang ? zug.slice().reverse() : zug.slice();
    const n = p.length;
    const davor = p[n - 2];
    const senkrecht = davor[0] === p[n - 1][0];
    const ecke = senkrecht ? [davor[0], q[1] ] : [q[0], davor[1] ];
    const neu = p.slice(0, n - 1);
    neu.push(ecke, kopie(q));
    const fertig = normalisiere(neu);
    return amAnfang ? fertig.reverse() : fertig;
  }

  function vergleicheKennung(x, y) {
    return x.id < y.id ? -1 : x.id > y.id ? 1 : x.index - y.index;
  }

  function legeNeu(leitungen, bewegung, koerper, anschluesse) {
    const b = bewegung || {};
    const bewegteAnschluesse = b.anschluesse || [];
    const schienen = b.schienen || [];
    const lagen = anschluesse || [];
    const eintraege = leitungen.map((l, i) => ({
      index: i,
      id: l.id,
      leitung: l,
      alt: Array.isArray(l.punkte) && l.punkte.length >= 2 ? l.punkte.map(kopie) : null,
      neu: null,
    }));
    const geordnet = eintraege.filter((e) => e.alt !== null).sort(vergleicheKennung);

    const anschlussAm = (ende) => {
      for (let i = 0; i < bewegteAnschluesse.length; i++) {
        if (gleich(bewegteAnschluesse[i].alt, ende) && !gleich(bewegteAnschluesse[i].alt, bewegteAnschluesse[i].neu)) {
          return bewegteAnschluesse[i];
        }
      }
      return null;
    };
    const erste = geordnet.filter((e) => anschlussAm(e.alt[0]) || anschlussAm(e.alt[e.alt.length - 1]));
    const fremde = geordnet.filter((e) => erste.indexOf(e) < 0).map((e) => e.alt);

    // Das Ende einer ersten Leitung nach der Bewegung: am bewegten Anschluss dessen neue Lage, auf einer bewegten Schiene
    // oder einer anderen ersten Leitung, die nun woanders liegt, der nächste Punkt der neuen Linie, sonst unverändert.
    const endeNeu = (e, alt) => {
      const a = anschlussAm(alt);
      if (a) return a.neu;
      const trager = schienen.concat(erste.filter((o) => o !== e && o.neu !== null));
      const ziel = trager.find((o) => liegtAuf(alt, o.alt) && !liegtAuf(alt, o.neu));
      const q = ziel ? projiziere(alt, ziel.neu) : null;
      return q === null ? alt : q;
    };
    const legeErste = (e, schon) => {
      const von = rasterPunkt(endeNeu(e, e.alt[0]));
      const nach = rasterPunkt(endeNeu(e, e.alt[e.alt.length - 1]));
      if (gleich(von, nach)) return [von];
      const h = { koerper: koerper || [], leitungen: fremde.concat(schon), anschluesse: lagen };
      return (
        verlege(von, nach, h) ||
        suche(von, { punkt: nach }, h) ||
        verlege(von, nach, { koerper: h.koerper, leitungen: h.leitungen })
      );
    };
    // Eine Leitung, deren Ende auf einer anderen neu gelegten Leitung lag, hängt von deren neuem Verlauf ab; die Runden
    // wiederholen sich, bis sich nichts mehr ändert (höchstens einmal je Leitung, sonst wäre es eine Schleife).
    for (let runde = 0; runde <= erste.length; runde++) {
      let geaendert = false;
      const gelegt = [];
      erste.forEach((e) => {
        const weg = legeErste(e, gelegt);
        if (JSON.stringify(weg) !== JSON.stringify(e.neu)) geaendert = true;
        e.neu = weg;
        gelegt.push(weg);
      });
      if (!geaendert) break;
    }

    let bewegt = schienen.map((s) => ({ alt: s.alt, neu: s.neu, halt: s.halt || [] }));
    erste.forEach((e) => bewegt.push({ alt: e.alt, neu: e.neu, halt: [] }));
    // Jede Runde zieht die Leitungen nach, deren Ende auf etwas lag, das in der vorigen Runde bewegt wurde.
    while (bewegt.length > 0) {
      const naechste = [];
      geordnet.forEach((e) => {
        if (e.neu !== null) return;
        let zug = e.alt;
        let geaendert = false;
        [true, false].forEach((amAnfang) => {
          const ende = amAnfang ? zug[0] : zug[zug.length - 1];
          const ziel = bewegt.find((o) => !o.halt.some((q) => gleich(q, ende)) && liegtAuf(ende, o.alt) && !liegtAuf(ende, o.neu));
          if (!ziel) return;
          const q = projiziere(ende, ziel.neu);
          if (q === null) return;
          zug = ersetzeEnde(zug, amAnfang, q);
          geaendert = true;
        });
        if (geaendert) {
          e.neu = zug;
          naechste.push({ alt: e.alt, neu: zug, halt: [] });
        }
      });
      bewegt = naechste;
    }

    return eintraege.map((e) => {
      const punkte = e.neu !== null ? e.neu : e.alt !== null ? e.alt : e.leitung.punkte;
      return Object.assign({}, e.leitung, { punkte: punkte });
    });
  }

  // ------------------------------------------------------------------
  // Verbindungspunkte
  // ------------------------------------------------------------------
  /** Fügt die Richtungen hinzu, in die die Strecke vom Punkt p aus weiterläuft (p muss auf ihr liegen). */
  function richtungenAn(p, s, richtungen) {
    if (s.a[1] === s.b[1]) {
      if (p[0] > Math.min(s.a[0], s.b[0])) richtungen['links'] = true;
      if (p[0] < Math.max(s.a[0], s.b[0])) richtungen['rechts'] = true;
    } else if (s.a[0] === s.b[0]) {
      if (p[1] > Math.min(s.a[1], s.b[1])) richtungen['oben'] = true;
      if (p[1] < Math.max(s.a[1], s.b[1])) richtungen['unten'] = true;
    }
  }

  /**
   * Fasst die Richtungsmengen zusammen, die eine Richtung gemeinsam haben. Jede Menge gehört zu einer Linie; gemeinsame
   * Richtung heißt ein gemeinsames Stück, also verbunden.
   */
  function verbundeneRichtungen(mengen) {
    let gruppen = [];
    mengen.forEach((menge) => {
      const neu = Object.assign({}, menge);
      gruppen = gruppen.filter((g) => {
        if (!Object.keys(g).some((r) => neu[r])) return true;
        Object.assign(neu, g);
        return false;
      });
      gruppen.push(neu);
    });
    return gruppen;
  }

  function verzweigungspunkte(leitungen, anschluesse, schienen) {
    const linien = [];
    const kandidaten = {};
    const merke = (p) => {
      const schluessel = p[0] + ',' + p[1];
      if (!kandidaten[schluessel]) kandidaten[schluessel] = { punkt: kopie(p), anschluesse: 0, endet: false };
      return kandidaten[schluessel];
    };
    (leitungen || []).forEach((l) => {
      const zug = punkteVon(l);
      if (!Array.isArray(zug) || zug.length < 2) return;
      linien.push(strecken(zug));
      zug.forEach(merke);
      merke(zug[0]).endet = true;
      merke(zug[zug.length - 1]).endet = true;
    });
    (schienen || []).forEach((linie) => linien.push(strecken(linie)));
    (anschluesse || []).forEach((p) => {
      const k = merke(p);
      k.anschluesse++;
      k.endet = true;
    });

    const treffer = [];
    Object.keys(kandidaten).forEach((schluessel) => {
      const k = kandidaten[schluessel];
      const mengen = linien.map((linie) => {
        const richtungen = {};
        linie.forEach((s) => {
          if (liegtAufStrecke(k.punkt, s)) richtungenAn(k.punkt, s, richtungen);
        });
        return richtungen;
      });
      // Ein Ende oder Anschluss ist mit jeder Linie verbunden, auf der er liegt.
      const gruppen = k.endet ? [Object.assign({}, ...mengen)] : verbundeneRichtungen(mengen);
      if (gruppen.some((g) => Object.keys(g).length + k.anschluesse >= 3)) treffer.push(k.punkt);
    });
    return treffer.sort((x, y) => x[0] - y[0] || x[1] - y[1]);
  }

  return {
    verlege, verlegeMitUmweg, suche, verschiebeAbschnitt, projiziere, schneideLeitung, legeNeu, verzweigungspunkte, beruehrteAnschluesse, normalisiere,
    liegtAuf, aufRaster, kopie, gleich, ueberlappung, durchquertKoerper,
  };
});
