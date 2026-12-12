/*
 * Probelösungen („Bewertung prüfen“): die Ränder der Bewertung sichtbar machen. Erweitert LogoPruef (kern/logo-pruef.js,
 * das vorher geladen sein muss) um
 *
 *   probeloesungen(aufgabe) → höchstens 5 Probelösungen { art, regel, beschreibung, schaltung, punkte, hoechstpunkte, angerechnet }
 *   probeSucher(aufgabe)    dasselbe in Stücken (weiter(ms), ergebnis())
 *
 * Eigene Datei, weil Lernende den Code nie brauchen: Nur der Modus „Bewertung prüfen“ des Editors und das Plugin
 * laden sie, nicht die STACK-Frage und nicht das Element.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) fabrik(require('./logo-sim.js'), require('./logo-pruef.js'));
  else fabrik(wurzel.LogoSim, wurzel.LogoPruef);
})(typeof self !== 'undefined' ? self : this, function (LogoSim, LogoPruef) {
  'use strict';

  if (!LogoSim || !LogoPruef) throw new Error('LogoPruef (kern/logo-pruef.js) muss vor logo-probe.js geladen sein.');
  const {
    aufgabeDaten, bewerteListe, sucheKorrektur, korrekturText,
    intern: { NE, hoechstpunkte, alleHinweise, anwende, fehlerort, jetzt },
  } = LogoPruef;

  const TYP_NAME = ['AND', 'NAND', 'OR', 'NOR', 'XOR', 'NOT', 'RS', 'Q'];

  /** Rückwärts erreichbare Bausteine (Planindizes) ab den Startbausteinen; `halt` wird weder gelesen noch gezählt. */
  function rueckwaerts(plan, start, halt) {
    const gesehen = new Set();
    const offen = start.filter((j) => j !== halt);
    while (offen.length) {
      const j = offen.pop();
      if (gesehen.has(j)) continue;
      gesehen.add(j);
      for (const q of plan[j].quellen) if (q !== null && q.art === 'b' && q.i !== halt) offen.push(q.i);
    }
    return gesehen;
  }

  /**
   * Die Musterlösung ohne einen Ausgang (Planindex jo) und ohne die Bausteine, die nur zu ihm führen. Pins, die auf
   * Entferntes zeigten, werden unbeschaltet; Eingangsbausteine, die nur Entferntes speisten, fallen mit weg. Ein
   * Q-Baustein darf Quelle anderer Bausteine sein (Rückführung): Was nur über ihn zu den übrigen Ausgängen führt,
   * ist ebenfalls entfernt.
   */
  function ohneAusgang(muster, netz, jo) {
    const plan = netz.plan;
    const andere = netz.ausgaenge.map((a) => a.block).filter((j) => j !== jo);
    const bleibt = rueckwaerts(plan, andere, jo);
    const entfernt = new Set([jo]);
    for (const j of rueckwaerts(plan, [jo], -1)) if (!bleibt.has(j)) entfernt.add(j);
    const weg = new Set([...entfernt].map((j) => plan[j].id));
    const bloecke = muster.bloecke.filter((b) => !weg.has(b.id)).map((b) => (
      b.typ === 'I' ? b : { ...b, ein: (b.ein || []).map((q) => (weg.has(q) ? null : q)) }));
    const genutzt = (liste) => new Set(liste.flatMap((b) => (b.typ === 'I' ? [] : b.ein || [])));
    const vorher = genutzt(muster.bloecke);
    const nachher = genutzt(bloecke);
    return { ...muster, bloecke: bloecke.filter((b) => b.typ !== 'I' || !vorher.has(b.id) || nachher.has(b.id)) };
  }

  /**
   * Bleibt der Baustein, der den Ausgang (Planindex jo) speist, stehen, weil ein anderer Ausgang ihn nutzt
   * (Rückführung über den Flipflop)? Dann fehlt nicht „der Ausgang samt seiner Schaltung“: Der Ausgang ist nur nicht
   * angeschlossen. Gemeinsame Bausteine weiter vorn im Signalweg zählen nicht, sie gehören auch dem Rest.
   */
  function bleibtAngeschlossen(netz, jo) {
    const plan = netz.plan;
    const quelle = plan[jo].quellen[0];
    if (!quelle || quelle.art !== 'b') return false;
    const andere = netz.ausgaenge.map((a) => a.block).filter((j) => j !== jo);
    return rueckwaerts(plan, andere, jo).has(quelle.i);
  }

  /** Die Musterlösung mit der Änderung k (Ergebnis von anwende) am Baustein j (ab 1); Positionen bleiben. */
  function mitAenderung(aufgabe, muster, netz, bl, k, j) {
    const id = netz.plan[j - 1].id;
    const alt = bl[j - 1];
    const zeile = k.bl[j - 1];
    const k0 = NE[zeile[0] - 1];
    const original = muster.bloecke.find((b) => b.id === id) || { id };
    const ein = [];
    for (let p = 0; p < k0; p++) {
      const q = zeile[p + 1];
      if (p < NE[alt[0] - 1] && q === alt[p + 1] && original.ein && original.ein[p] !== undefined) ein.push(original.ein[p]);
      else ein.push(q === 0 ? null : q < 0 ? aufgabe.eingaenge[-q - 1].id : netz.plan[q - 1].id);
    }
    const neg = zeile[k0 + 1];
    const block = { ...original, typ: TYP_NAME[zeile[0] - 1], ein };
    delete block.neg_ein;
    delete block.neg_aus;
    const negEin = ein.map((_, p) => p + 1).filter((p) => (neg >> (p - 1)) & 1);
    if (negEin.length) block.neg_ein = negEin;
    if ((neg >> k0) & 1) block.neg_aus = true;
    const bloecke = muster.bloecke.some((b) => b.id === id)
      ? muster.bloecke.map((b) => (b.id === id ? block : b))
      : muster.bloecke.concat([block]);
    return { ...muster, bloecke };
  }

  /** Der Hinweis, der die Änderung h an bl wieder rückgängig macht. */
  function umkehrung(bl, h) {
    const [art, j, k] = h;
    if (art === 1 || bl[j - 1][0] === 7) return h;
    return art === 2 ? [2, j, 0, bl[j - 1][0]] : [3, j, k, bl[j - 1][k]];
  }

  /**
   * Wählt aus den Kandidaten höchstens 5 nach den Regeln der Spec („Bewertung prüfen“, Abschnitt 2); die Reihenfolge der
   * Kandidaten ist die feste Reihenfolge für Gleichstände. Kandidat: { art: 'teil' | 'fehler', punkte, bild (Text),
   * verletzt (Menge der Anforderungs-Ids mit Punkten, die nicht angerechnet sind) }.
   */
  function waehleProben(kandidaten, anforderungen) {
    const gewaehlt = [];
    const bilder = new Set();
    for (const c of kandidaten) delete c.regel;
    const nimm = (c, regel) => {
      if (!c || bilder.has(c.bild)) return false;
      bilder.add(c.bild);
      c.regel = regel;
      gewaehlt.push(c);
      return true;
    };
    const nachPunkten = (liste, absteigend) => liste.slice().sort((a, b) => (absteigend ? b.punkte - a.punkte : a.punkte - b.punkte) || a.nr - b.nr);
    // Bei gleichen Punkten gilt die weitergehende Teillösung (mehr Bausteine), dann die Reihenfolge der Ausgänge.
    const teile = kandidaten.filter((c) => c.art === 'teil').sort((a, b) => b.punkte - a.punkte || b.groesse - a.groesse || a.nr - b.nr);
    const fehler = nachPunkten(kandidaten.filter((c) => c.art === 'fehler'), true);
    nimm(teile[0], 1);
    nimm(fehler[0], 2);
    nimm(fehler.slice(1).find((c) => !bilder.has(c.bild)), 3);
    nimm(nachPunkten(fehler, false)[0], 4);
    // Die Anforderung mit den meisten Punkten, die überhaupt ein Kandidat verletzt (bei Gleichstand die erste der Aufgabe).
    const reihe = anforderungen.map((a, i) => ({ id: a.id, punkte: a.punkte || 0, i })).filter((a) => a.punkte > 0)
      .sort((a, b) => b.punkte - a.punkte || a.i - b.i);
    for (const a of reihe) {
      const verletzer = nachPunkten(kandidaten.filter((c) => c.verletzt.has(a.id)), true);
      if (verletzer.length) { nimm(verletzer[0], 5); break; }
    }
    return gewaehlt;
  }

  /**
   * Probelösungen zu einer Aufgabe: höchstens 5 Schaltungen, die zeigen, wie das Bewertungsschema eine unfertige Lösung
   * bewertet (die schlimmste Überbewertung und die schlimmste Unterbewertung). Reine Funktion der Aufgabe (mit
   * Musterlösung und Anforderungen); die Auswahl ist deterministisch.
   *
   * Kandidaten: je Ausgang die Teillösung (Musterlösung ohne ihn und ohne die Bausteine, die nur zu ihm führen) und
   * jede Ein-Schritt-Änderung der Musterlösung aus dem Vorrat der Korrektursuche (alleHinweise), ohne die mit leerem
   * Fehlerort, ohne schwingende und ohne die, die die volle Punktzahl behalten. Jeder Kandidat wird bewertet wie eine
   * Abgabe, mit Korrektursuche. Das Bewertungsbild eines Kandidaten ist die Menge der angerechneten Anforderungen mit
   * Punkten; die Auswahl (waehleProben) lässt Kandidaten mit gleichem Bild zusammenfallen.
   *
   * Ergebnis: Liste von { art ('teilloesung' | 'einzelfehler'), regel (1..5, die Auswahlregel), beschreibung,
   *   schaltung (die Musterlösung geändert, mit Positionen), punkte, hoechstpunkte, angerechnet (Ids der angerechneten
   *   Anforderungen mit Punkten, in Reihenfolge der Aufgabe) }.
   */
  function* probeSchritte(aufgabe) {
    const muster = aufgabe.musterloesung;
    if (!muster || !Array.isArray(muster.bloecke)) return [];
    const netz = LogoSim.uebersetze(aufgabe, muster);
    if (netz.fehler.length) throw new Error('Musterlösung ungültig: ' + netz.fehler.join(' '));
    const daten = aufgabeDaten(aufgabe);
    const anf = aufgabe.anforderungen || [];
    const hoechst = hoechstpunkte(daten);
    const [bl, aus] = LogoSim.antwortAusNetz(netz);
    const ids = netz.plan.map((b) => b.id);
    const n = daten.art.length;

    /**
     * Bewertung einer Antwort: { punkte, bild, zaehlt, verletzt } oder null (ungültig, zu groß, schwingt). Mit `korrektur`
     * wie bei einer Abgabe samt Korrektursuche, sonst ohne (nur eine Untergrenze der Punkte, aber viel billiger).
     */
    const bewerte = (antwort, korrektur) => {
      const hinweis = korrektur ? sucheKorrektur(daten, antwort) : null;
      const r = bewerteListe(daten, hinweis ? antwort.concat([hinweis]) : antwort);
      if (r === false || r[1][0][0] === 0) return null;
      const zaehlt = anf.filter((a, k) => (a.punkte || 0) > 0 && r[1][k + 1][1] > 0).map((a) => a.id);
      const verletzt = new Set(anf.filter((a) => (a.punkte || 0) > 0 && !zaehlt.includes(a.id)).map((a) => a.id));
      return { punkte: r[0], bild: zaehlt.join('|'), zaehlt, verletzt };
    };

    // Alle Kandidaten werden zunächst ohne Korrektursuche bewertet (eine Untergrenze). Gewählt wird nach diesen
    // Werten; nur die Gewählten werden voll bewertet (mit Suche) und gehen mit dem genauen Wert zurück in die Wahl,
    // bis alle Gewählten genau bewertet sind. Die Suche kostet bei einer großen Aufgabe Sekunden je Kandidat.
    const kandidaten = [];
    const ausgang = (a) => {
      const name = a.name && a.name !== a.id ? ` (${a.name})` : '';
      return `${a.id}${name}${a.text ? ' ' + a.text : ''}`;
    };
    const nIn = muster.bloecke.filter((b) => b.typ !== 'I').length;
    for (const a of netz.ausgaenge) {
      if (a.block >= nIn) continue; // der Ausgang fehlt schon in der Musterlösung
      const schaltung = ohneAusgang(muster, netz, a.block);
      if (!schaltung.bloecke.length) continue;
      const teilNetz = LogoSim.uebersetze(aufgabe, schaltung);
      if (teilNetz.fehler.length) continue;
      const antwort = LogoSim.antwortAusNetz(teilNetz);
      const r = bewerte(antwort, false);
      yield;
      if (r === null) continue;
      kandidaten.push({
        ...r, art: 'teil', nr: kandidaten.length, antwort, schaltung, groesse: schaltung.bloecke.length,
        beschreibung: bleibtAngeschlossen(netz, a.block) ? `${ausgang(a)} ist nicht angeschlossen` : `${ausgang(a)} fehlt, nur der Rest ist gebaut`,
      });
    }
    for (const h of alleHinweise(n, bl)) {
      const k = anwende(n, bl, h);
      if (k === null || fehlerort(bl, k).length === 0) continue;
      const antwort = [k.bl, aus];
      const r = bewerte(antwort, false);
      yield;
      if (r === null || r.punkte >= hoechst) continue;
      kandidaten.push({
        ...r, art: 'fehler', nr: kandidaten.length, antwort, h, k,
        beschreibung: korrekturText(aufgabe, ids, k.bl, umkehrung(bl, h), undefined, true),
      });
    }

    let gewaehlt;
    for (;;) {
      gewaehlt = waehleProben(kandidaten.filter((c) => !c.aus), anf);
      const offen = gewaehlt.filter((c) => !c.genau);
      if (offen.length === 0) break;
      for (const c of offen) {
        c.genau = true;
        const r = bewerte(c.antwort, true);
        yield;
        if (r === null || (c.art === 'fehler' && r.punkte >= hoechst)) c.aus = true;
        else Object.assign(c, r);
      }
    }

    return gewaehlt.map((c) => ({
      art: c.art === 'teil' ? 'teilloesung' : 'einzelfehler',
      regel: c.regel,
      beschreibung: c.beschreibung,
      schaltung: { ...(c.art === 'teil' ? c.schaltung : mitAenderung(aufgabe, muster, netz, bl, c.k, c.h[1])), beschreibung: c.beschreibung },
      punkte: c.punkte,
      hoechstpunkte: hoechst,
      angerechnet: c.zaehlt,
    }));
  }

  /** Probelösungen in einem Zug (siehe probeSchritte). */
  function probeloesungen(aufgabe) {
    const schritte = probeSchritte(aufgabe);
    for (let s = schritte.next(); ; s = schritte.next()) if (s.done) return s.value;
  }

  /**
   * Dieselben Probelösungen in Stücken, damit der Editor nicht stehen bleibt: `weiter(ms)` rechnet höchstens ms
   * Millisekunden und sagt, ob alles fertig ist (nur das Zeitfenster, nie das Ergebnis hängt von der Zeit ab);
   * `ergebnis()` ist danach die Liste von probeloesungen.
   */
  function probeSucher(aufgabe) {
    const schritte = probeSchritte(aufgabe);
    let ergebnis = null;
    return {
      weiter(ms) {
        const ende = jetzt() + ms;
        while (ergebnis === null) {
          const s = schritte.next();
          if (s.done) ergebnis = s.value;
          else if (jetzt() >= ende) return false;
        }
        return true;
      },
      ergebnis: () => ergebnis,
    };
  }

  LogoPruef.probeloesungen = probeloesungen;
  LogoPruef.probeSucher = probeSucher;
});
