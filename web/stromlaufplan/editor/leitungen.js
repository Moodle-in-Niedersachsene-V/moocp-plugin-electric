/*
 * Leitungslogik des Stromlaufplan-Editors: Verlegen, Enden auf Leitungen und Schienen, Aufschneiden beim Fallenlassen
 * eines Bauteils, Neu-Verlegen beim Verschieben und die Punkte, an denen ein Verbindungspunkt gezeichnet wird. Nur
 * Rechnen mit einfachen Daten: kein DOM, kein Zustand, kein Zufall; das Ergebnis hängt nicht von der Reihenfolge der
 * Eingabelisten ab. Die Verbindungsregel (docs/adr/0014-leitungen-sind-geometrie.md) gilt hier wie im Kern: Ein Punkt
 * ist mit einer Linie verbunden, auf der er liegt; Punkte sind die Anschlüsse und die zwei Enden jeder Leitung.
 *
 * Läuft unverändert in Node (require), in QuickJS und im Browser (window.PlanLeitungen). Braucht PlanBibliothek
 * (kern/plan-bibliothek.js) für das Raster; jede Lage eines Bauteils kommt von dort, nicht aus dieser Datei.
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
 *   Hindernisse    { koerper: [Körper], leitungen: [Linienzug] } (beide Felder dürfen fehlen). `leitungen` sind die
 *                  fremden Leitungen: alle außer der, die gelegt wird.
 *
 * Funktionen
 *   verlege(von, nach, hindernisse)   Linienzug von `von` nach `nach`. Kandidaten in fester Reihenfolge: gerade; L
 *                  senkrecht zuerst; L waagerecht zuerst; Z mit dem Knick auf halber Höhe (senkrecht, waagerecht,
 *                  senkrecht); Z mit dem Knick auf halber Breite (waagerecht, senkrecht, waagerecht). Der erste, der
 *                  kein Körperinneres durchquert und mit keinem Abschnitt einer fremden Leitung ein Stück gemeinsam
 *                  hat (Kreuzen ist erlaubt), gewinnt; gibt es keinen, der L senkrecht zuerst. Bei gleichen Enden
 *                  null (es gibt nichts zu verlegen).
 *   verschiebeAbschnitt(linienzug, index, ziel)   Der innere Abschnitt `index` (zwischen Punkt index und index + 1,
 *                  1 <= index <= Punktzahl - 3) rückt quer zu sich auf die Koordinate von `ziel`; nur die zwei
 *                  Nachbarabschnitte werden länger oder kürzer, die Enden bleiben. Bei einem Endabschnitt null.
 *                  `index` zählt im übergebenen Linienzug, der nicht vorher bereinigt wird.
 *   projiziere(punkt, linie)   der Punkt der Linie, der dem Rasterpunkt unter dem Zeiger am nächsten liegt (bei
 *                  Gleichstand der erste Abschnitt); damit endet eine Leitung auf einer Leitung oder Schiene.
 *   schneideLeitung(linienzug, anschluesse)   Ein Bauteil fällt auf eine Leitung. `anschluesse` sind die Lagen aller
 *                  Anschlüsse des Bauteils ([Punkt], PlanBibliothek.anschlussLagen). Liegen genau zwei davon auf der
 *                  Leitung, ist das Ergebnis { vorn, hinten }: das Stück vor dem ersten und das hinter dem zweiten
 *                  Anschluss (in Richtung der Leitung), je ein Linienzug oder null, wenn das Stück keine Länge hat.
 *                  Sonst (kein, ein oder mehr als zwei Anschlüsse darauf) null: dann wird nichts geschnitten.
 *                  Ein dreipoliges Bauteil über drei Leitungen ruft das je Leitung auf. Die Kennungen der Stücke
 *                  vergibt das Modell.
 *   legeNeu(leitungen, bewegung, koerper)   Eine Bewegung der Anlage, Ergebnis: alle Leitungen in der Reihenfolge der
 *                  Eingabe (flache Kopien mit neuem `punkte`). `bewegung`: { anschluesse: [{ alt, neu }],
 *                  schienen: [{ alt, neu }] } mit den Punkten der Anschlüsse eines bewegten Bauteils und den Linien
 *                  einer bewegten Schiene, jeweils vorher und nachher. Eine Leitung, die an einem bewegten Anschluss
 *                  endet, wird vom neuen Anschluss zu ihrem anderen Ende neu verlegt (mit `koerper` nach der
 *                  Bewegung und den nicht angeschlossenen Leitungen als fremden). Ein Ende, das auf einer bewegten
 *                  Schiene oder auf einer so neu gelegten Leitung lag und nun nicht mehr darauf liegt, wird auf die
 *                  neue Linie projiziert; dabei bleibt die Leitung bis auf ihren letzten Abschnitt, der sich streckt
 *                  und bei Bedarf einen Knick bekommt, wie sie ist. Fällt ein neu gelegtes Ende mit dem anderen
 *                  zusammen, hat der Linienzug nur noch einen Punkt; das Modell löscht eine solche Leitung. Leitungen
 *                  ohne Punkte (nur von und nach) bleiben unverändert. Ketten (Ende auf Leitung auf Leitung) werden
 *                  Runde für Runde nachgezogen; ein Ende am anderen Ende einer neu gelegten Leitung wird nicht
 *                  nachgeführt.
 *   verzweigungspunkte(leitungen, anschluesse, schienen)   die Punkte, an denen ein Verbindungspunkt gezeichnet wird,
 *                  sortiert nach x, dann y. `anschluesse` ([Punkt]) und `schienen` ([Linie einer Schiene]) sind
 *                  optional. Ein Punkt kommt in Frage, wenn dort ein Anschluss oder ein Leitungsende liegt (nur dann
 *                  ist etwas verbunden; zwei Knicke, die sich Ecke an Ecke berühren, verbinden nichts). Gezählt
 *                  werden die verschiedenen Richtungen von Leitungen und Schienen, die dort zusammenkommen, plus je
 *                  ein Anschluss; ab drei ist es ein Punkt. Ein bloßes Kreuzen hat kein Ende dort, ein Anschluss mit
 *                  zwei Leitungen hat drei.
 *   normalisiere(punkte)   rundet auf das Raster, entfernt doppelte Punkte und Punkte mitten auf einer Geraden
 *                  (auch eine Spitze, die zurückläuft)
 *   liegtAuf(punkt, linie)   ob der Punkt auf der Linie liegt
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik(require('../kern/plan-bibliothek.js'));
  else wurzel.PlanLeitungen = fabrik(wurzel.PlanBibliothek);
})(typeof self !== 'undefined' ? self : this, function (PlanBibliothek) {
  'use strict';

  if (!PlanBibliothek) throw new Error('PlanLeitungen: PlanBibliothek (kern/plan-bibliothek.js) muss vorher geladen sein.');

  const RASTER = PlanBibliothek.RASTER;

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

  function liegtAufStrecke(p, s) {
    return (
      p[0] >= Math.min(s.a[0], s.b[0]) &&
      p[0] <= Math.max(s.a[0], s.b[0]) &&
      p[1] >= Math.min(s.a[1], s.b[1]) &&
      p[1] <= Math.max(s.a[1], s.b[1])
    );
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
    if (s.a[1] === s.b[1] && t.a[1] === t.b[1] && s.a[1] === t.a[1]) {
      return (
        Math.max(Math.min(s.a[0], s.b[0]), Math.min(t.a[0], t.b[0])) <
        Math.min(Math.max(s.a[0], s.b[0]), Math.max(t.a[0], t.b[0]))
      );
    }
    if (s.a[0] === s.b[0] && t.a[0] === t.b[0] && s.a[0] === t.a[0]) {
      return (
        Math.max(Math.min(s.a[1], s.b[1]), Math.min(t.a[1], t.b[1])) <
        Math.min(Math.max(s.a[1], s.b[1]), Math.max(t.a[1], t.b[1]))
      );
    }
    return false;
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
    // Ohne gemeinsame Gerade ist der erste Kandidat keiner; er wird dann übersprungen.
    const ersterGerade = a[0] === b[0] || a[1] === b[1];
    for (let i = ersterGerade ? 0 : 1; i < kandidaten.length; i++) {
      const weg = normalisiere(kandidaten[i]);
      if (!blockiert(weg, h)) return weg;
    }
    return normalisiere(lSenkrecht);
  }

  function verschiebeAbschnitt(linienzug, index, ziel) {
    const p = punkteVon(linienzug);
    if (!(index >= 1 && index <= p.length - 3)) return null;
    const z = rasterPunkt(ziel);
    const neu = p.map(kopie);
    const achse = p[index][0] === p[index + 1][0] ? 0 : 1;
    neu[index][achse] = z[achse];
    neu[index + 1][achse] = z[achse];
    return normalisiere(neu);
  }

  // ------------------------------------------------------------------
  // Enden auf Linien
  // ------------------------------------------------------------------
  function begrenze(wert, klein, gross) {
    return Math.max(klein, Math.min(gross, wert));
  }

  function projiziere(punkt, linie) {
    const p = rasterPunkt(punkt);
    let beste = null;
    let abstand = Infinity;
    strecken(punkteOderLinie(linie)).forEach((s) => {
      const q = [
        begrenze(p[0], Math.min(s.a[0], s.b[0]), Math.max(s.a[0], s.b[0])),
        begrenze(p[1], Math.min(s.a[1], s.b[1]), Math.max(s.a[1], s.b[1])),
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

  function legeNeu(leitungen, bewegung, koerper) {
    const b = bewegung || {};
    const anschluesse = b.anschluesse || [];
    const schienen = b.schienen || [];
    const eintraege = leitungen.map((l, i) => ({
      index: i,
      id: l.id,
      leitung: l,
      alt: Array.isArray(l.punkte) && l.punkte.length >= 2 ? l.punkte.map(kopie) : null,
      neu: null,
    }));
    const geordnet = eintraege.filter((e) => e.alt !== null).sort(vergleicheKennung);

    const anschlussAm = (ende) => {
      for (let i = 0; i < anschluesse.length; i++) {
        if (gleich(anschluesse[i].alt, ende) && !gleich(anschluesse[i].alt, anschluesse[i].neu)) return anschluesse[i];
      }
      return null;
    };
    const erste = geordnet.filter((e) => anschlussAm(e.alt[0]) || anschlussAm(e.alt[e.alt.length - 1]));
    const fremde = geordnet.filter((e) => erste.indexOf(e) < 0).map((e) => e.alt);
    erste.forEach((e) => {
      const vorn = anschlussAm(e.alt[0]);
      const hinten = anschlussAm(e.alt[e.alt.length - 1]);
      const von = vorn ? vorn.neu : e.alt[0];
      const nach = hinten ? hinten.neu : e.alt[e.alt.length - 1];
      const weg = verlege(von, nach, { koerper: koerper || [], leitungen: fremde });
      e.neu = weg === null ? [rasterPunkt(von)] : weg;
    });

    let bewegt = schienen.map((s) => ({ alt: s.alt, neu: s.neu }));
    erste.forEach((e) => bewegt.push({ alt: e.alt, neu: e.neu }));
    // Jede Runde zieht die Leitungen nach, deren Ende auf etwas lag, das in der vorigen Runde bewegt wurde.
    while (bewegt.length > 0) {
      const naechste = [];
      geordnet.forEach((e) => {
        if (e.neu !== null) return;
        let zug = e.alt;
        let geaendert = false;
        [true, false].forEach((amAnfang) => {
          const ende = amAnfang ? zug[0] : zug[zug.length - 1];
          const ziel = bewegt.find((o) => liegtAuf(ende, o.alt) && !liegtAuf(ende, o.neu));
          if (!ziel) return;
          const q = projiziere(ende, ziel.neu);
          if (q === null) return;
          zug = ersetzeEnde(zug, amAnfang, q);
          geaendert = true;
        });
        if (geaendert) {
          e.neu = zug;
          naechste.push({ alt: e.alt, neu: zug });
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

  function verzweigungspunkte(leitungen, anschluesse, schienen) {
    const alle = [];
    const kandidaten = {};
    const merke = (p, istAnschluss) => {
      const schluessel = p[0] + ',' + p[1];
      if (!kandidaten[schluessel]) kandidaten[schluessel] = { punkt: kopie(p), anschluesse: 0 };
      if (istAnschluss) kandidaten[schluessel].anschluesse++;
    };
    (leitungen || []).forEach((l) => {
      const zug = punkteVon(l);
      if (!Array.isArray(zug) || zug.length < 2) return;
      strecken(zug).forEach((s) => alle.push(s));
      merke(zug[0], false);
      merke(zug[zug.length - 1], false);
    });
    (schienen || []).forEach((linie) => strecken(linie).forEach((s) => alle.push(s)));
    (anschluesse || []).forEach((p) => merke(p, true));

    const treffer = [];
    Object.keys(kandidaten).forEach((schluessel) => {
      const k = kandidaten[schluessel];
      const richtungen = {};
      alle.forEach((s) => {
        if (liegtAufStrecke(k.punkt, s)) richtungenAn(k.punkt, s, richtungen);
      });
      if (Object.keys(richtungen).length + k.anschluesse >= 3) treffer.push(k.punkt);
    });
    return treffer.sort((x, y) => x[0] - y[0] || x[1] - y[1]);
  }

  return { verlege, verschiebeAbschnitt, projiziere, schneideLeitung, legeNeu, verzweigungspunkte, normalisiere, liegtAuf };
});
