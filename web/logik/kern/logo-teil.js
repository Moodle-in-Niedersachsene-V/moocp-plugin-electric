/*
 * Teillösungen für die Schema-Prüfung (`elektro_logik_pruefen`): je Ausgang die Musterlösung ohne diesen Ausgang. An
 * ihren Punkten sieht die KI, ob eine unfertige Lösung Punkte für etwas bekommt, das sie gar nicht baut. Erweitert
 * LogoPruef (kern/logo-pruef.js, das vorher geladen sein muss) um
 *
 *   teilloesungen(aufgabe) → je Ausgang der Musterlösung { ausgang, beschreibung, schaltung, punkte, hoechstpunkte, angerechnet }
 *
 * Eigene Datei, weil Lernende den Code nie brauchen: Nur das Plugin lädt sie, nicht die STACK-Frage, nicht das Element
 * und nicht der Editor. Die Prüfung liegt außerhalb der Punkteberechnung: Jede Teillösung wird bewertet wie eine Abgabe
 * (bewerteListe), ohne Suche nach dem Einzelfehler.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) fabrik(require('./logo-sim.js'), require('./logo-pruef.js'));
  else fabrik(wurzel.LogoSim, wurzel.LogoPruef);
})(typeof self !== 'undefined' ? self : this, function (LogoSim, LogoPruef) {
  'use strict';

  if (!LogoSim || !LogoPruef) throw new Error('LogoPruef (kern/logo-pruef.js) muss vor logo-teil.js geladen sein.');
  const { aufgabeDaten, bewerteListe, intern: { hoechstpunkte } } = LogoPruef;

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

  /**
   * Je Ausgang, den die Musterlösung baut, die Teillösung (ohneAusgang), bewertet nach Verhalten wie eine Abgabe. Reine
   * Funktion der Aufgabe (mit Musterlösung); ohne Musterlösung keine. Fällt eine Teillösung leer aus (nur ein Ausgang),
   * ist sie die leere Schaltung, die die Prüfung schon bewertet; sie fehlt hier, ebenso eine, die sich nicht bewerten
   * lässt (schwingt, zu groß).
   *
   * Ergebnis: Liste von { ausgang (Id), beschreibung, schaltung (mit den Positionen der Musterlösung), punkte,
   *   hoechstpunkte, angerechnet (Ids der angerechneten Anforderungen mit Punkten, in Reihenfolge der Aufgabe) }.
   */
  function teilloesungen(aufgabe) {
    const muster = aufgabe.musterloesung;
    if (!muster || !Array.isArray(muster.bloecke)) return [];
    const netz = LogoSim.uebersetze(aufgabe, muster);
    if (netz.fehler.length) throw new Error('Musterlösung ungültig: ' + netz.fehler.join(' '));
    const daten = aufgabeDaten(aufgabe);
    const anf = aufgabe.anforderungen || [];
    const hoechst = hoechstpunkte(daten);
    const ausgang = (a) => {
      const name = a.name && a.name !== a.id ? ` (${a.name})` : '';
      return `${a.id}${name}${a.text ? ' ' + a.text : ''}`;
    };
    const nIn = muster.bloecke.filter((b) => b.typ !== 'I').length;
    const ergebnis = [];
    for (const a of netz.ausgaenge) {
      if (a.block >= nIn) continue; // der Ausgang fehlt schon in der Musterlösung
      const schaltung = ohneAusgang(muster, netz, a.block);
      if (!schaltung.bloecke.length) continue;
      const teilNetz = LogoSim.uebersetze(aufgabe, schaltung);
      if (teilNetz.fehler.length) continue;
      const r = bewerteListe(daten, LogoSim.antwortAusNetz(teilNetz));
      if (r === false || r[1][0][0] === 0) continue;
      const beschreibung = bleibtAngeschlossen(netz, a.block) ? `${ausgang(a)} ist nicht angeschlossen` : `${ausgang(a)} fehlt, nur der Rest ist gebaut`;
      ergebnis.push({
        ausgang: a.id,
        beschreibung,
        schaltung: { ...schaltung, beschreibung },
        punkte: r[0],
        hoechstpunkte: hoechst,
        angerechnet: anf.filter((x, k) => (x.punkte || 0) > 0 && r[1][k + 1][1] > 0).map((x) => x.id),
      });
    }
    return ergebnis;
  }

  LogoPruef.teilloesungen = teilloesungen;
});
