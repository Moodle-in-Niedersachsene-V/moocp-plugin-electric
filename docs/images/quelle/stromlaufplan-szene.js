// Entwicklerseite des Stromlaufplan-Editors. Lädt ein Beispiel aus web/beispiele/stromlaufplan/ und, wenn gewählt, eine
// Lösung dazu aus test/stromlaufplan/beispiele/. Aufruf: stromlaufplan-szene.html?aufgabe=selbsthaltung&loesung=muster&modus=loesen|erstellen (im Lösungsmodus mit &lesen=1 im Lesemodus)
// Rückmeldung und Zustand (Lösungsmodus): &feedback=an|aus ersetzt anzeige.feedback der Aufgabe, &lesen=1 startet im Lesemodus,
// &gesperrt=1 ruft nach dem Start editor.sperre() auf (Abgabe: Nachbewerten).
// Vorgabe sperren (Lösungsmodus): &sperren=1 setzt vorgabe_gesperrt; &vorgabe=muster nimmt die genannte Lösung als Vorgabe der
// Aufgabe (die Beispiele haben eine Vorgabe ohne Leitungen), &loesung=… bleibt der gespeicherte Stand, mit dem der Editor beginnt.
// Die Stufen der Beschriftung (die Beispielaufgaben tragen teils eigene): &kennzeichen=automatisch|auswahlliste|freitext,
// &anschluesse=automatisch|freitext, &strompfade=automatisch|von_hand; sie ersetzen aufgabe.beschriftung.
// LOGO!: &logo=1 nimmt statt einer Lösung eine verdrahtete Steuerung mit LOGO! (test/support/logo_plan_editor.json: S1 an I1,
// S0 an I2, Q1 am Ausgang Q1) und nennt K1 unter den Betriebsmitteln; im Lösungsmodus ist es
// die Lösung oder mit &vorgabe=muster&sperren=1 die gesperrte Vorgabe, deren Zeilen der Zuordnungsliste dann fest sind
// (&liste=1 gibt ihr drei Zeilen, die für I2 ohne Schaltverhalten und Kommentar), im Erstellmodus die Vorgabe.
// &programm=klein|gross gibt der LOGO! ein Programm (sonst ist sie leer), &live=feld|symbol wählt, wo die Simulation es zeigt
// (Option programmAnzeige; ohne Angabe wie bei Lernenden im Feld unter der Fläche).
// Die Seite muss von einem Server am Wurzelordner des Projekts kommen (etwa python -m http.server 8123).
(function () {
  'use strict';
  const BASIS = '../../../test/stromlaufplan/beispiele/';
  const BEISPIELE = {
    selbsthaltung: ['aus-als-schliesser', 'beschriftung-falsch', 'flattert', 'leer', 'muster', 'ohne-selbsthaltung', 'ohne-sicherung'],
    wendeschuetz: ['beschriftung-falsch', 'flattert', 'leer', 'muster', 'ohne-selbsthaltung', 'ohne-sicherung', 'ohne-verriegelung'],
    'stern-dreieck': ['beschriftung-falsch', 'flattert', 'leer', 'muster', 'ohne-selbsthaltung', 'ohne-sicherung', 'ohne-verriegelung'],
    'wendeschuetz-logo': ['anders-richtig', 'aus-in-der-liste-als-schliesser', 'beschriftung-falsch', 'eingang-nicht-verdrahtet', 'flattert', 'leer', 'motorschutz-nur-im-spulenkreis', 'muster', 'ohne-selbsthaltung', 'ohne-sicherung', 'verriegelung-nur-im-programm'],
  };
  const q = new URLSearchParams(location.search);
  const aufgabeName = q.get('aufgabe') || 'selbsthaltung';
  const loesungName = q.get('loesung') || '';
  const modus = q.get('modus') === 'erstellen' ? 'erstellen' : 'loesen';
  const GRUPPEN = Object.keys(window.PlanBibliothek.BESCHRIFTUNG_STUFEN);
  const erlaubt = window.PlanBeschriftung.erlaubteStufen;
  const stufeWahl = {};
  GRUPPEN.forEach((name) => {
    if (erlaubt(name).indexOf(q.get(name)) >= 0) stufeWahl[name] = q.get(name);
  });

  /** Die Adresse mit den heutigen Angaben; `aenderung` ersetzt einzelne (Wert null entfernt sie). */
  function adresse(aenderung) {
    const neu = new URLSearchParams(location.search);
    Object.keys(aenderung).forEach((k) => {
      if (aenderung[k] === null) neu.delete(k);
      else neu.set(k, aenderung[k]);
    });
    return '?' + neu.toString();
  }

  function laden(url) {
    return new Promise((ok, fehler) => {
      const r = new XMLHttpRequest();
      r.open('GET', url);
      r.onload = () => (r.status === 200 ? ok(JSON.parse(r.responseText)) : fehler(new Error(url + ': ' + r.status)));
      r.onerror = () => fehler(new Error(url + ': nicht erreichbar'));
      r.send();
    });
  }

  function link(text, aufgabe, loesung, aktiv) {
    const a = document.createElement('a');
    a.textContent = text;
    a.href = adresse({ aufgabe: aufgabe, loesung: loesung || null });
    if (aktiv) a.className = 'aktiv';
    return a;
  }

  /** Die Leiste oben; `stufen` sind die Stufen, die für die geladene Aufgabe gelten (Aufgabe und Angabe in der Adresse). */
  function leiste(stufen) {
    const l = document.getElementById('leiste');
    const z1 = document.createElement('div');
    z1.append('Aufgabe: ');
    Object.keys(BEISPIELE).forEach((n) => z1.append(link(n, n, '', n === aufgabeName)));
    const m = document.createElement('a');
    m.textContent = modus === 'erstellen' ? 'zum Lösungsmodus' : 'zum Erstellmodus';
    m.href = adresse({ modus: modus === 'erstellen' ? 'loesen' : 'erstellen' });
    z1.append(' | ', m);
    const z2 = document.createElement('div');
    z2.append('Lösung: ');
    z2.append(link('(keine)', aufgabeName, '', !loesungName));
    (BEISPIELE[aufgabeName] || []).forEach((n) => z2.append(link(n, aufgabeName, n, n === loesungName)));
    const z3 = document.createElement('div');
    z3.append('Beschriftung (im Erstellmodus gilt für Kennzeichen immer die Auswahlliste, für Anschlüsse Freitext): ');
    const NAMEN = { kennzeichen: 'Kennzeichen', anschluesse: 'Anschlüsse', strompfade: 'Strompfade' };
    GRUPPEN.forEach((name) => {
      z3.append(NAMEN[name] + ': ');
      erlaubt(name).forEach((wert) => {
        const a = document.createElement('a');
        a.textContent = wert;
        const aktiv = stufen[name] === wert;
        a.href = adresse(Object.fromEntries([[name, wert]]));
        if (aktiv) a.className = 'aktiv';
        z3.append(a);
      });
      z3.append(' | ');
    });
    const z4 = document.createElement('div');
    z4.append('Lösungsmodus: Rückmeldung (feedback): ');
    [['an', 'an'], ['aus', 'aus'], [null, 'wie die Aufgabe']].forEach((w) => {
      const a = document.createElement('a');
      a.textContent = w[1];
      a.href = adresse({ feedback: w[0] });
      if ((q.get('feedback') || null) === w[0]) a.className = 'aktiv';
      z4.append(a);
    });
    z4.append(' | nurLesen: ');
    [['1', 'an'], [null, 'aus']].forEach((w) => {
      const a = document.createElement('a');
      a.textContent = w[1];
      a.href = adresse({ lesen: w[0] });
      if ((q.get('lesen') || null) === w[0]) a.className = 'aktiv';
      z4.append(a);
    });
    z4.append(' | gesperrt (sperre()): ');
    [['1', 'an'], [null, 'aus']].forEach((w) => {
      const a = document.createElement('a');
      a.textContent = w[1];
      a.href = adresse({ gesperrt: w[0] });
      if ((q.get('gesperrt') || null) === w[0]) a.className = 'aktiv';
      z4.append(a);
    });
    l.append(z1, z2, z3, z4);
  }

  /** Die Selbsthaltung S1/S0 für die LOGO!; `gross` hängt dahinter 18 weitere Bausteine, damit das Programm nicht lesbar in die Anzeige passt. */
  function programm(gross) {
    const bloecke = [{ id: 'B1', typ: 'OR', ein: ['I1', 'Q1'] }, { id: 'B2', typ: 'AND', ein: ['B1', 'I2'] }, { id: 'Q1', typ: 'Q', ein: ['B2'] }];
    for (let n = 2; gross && n <= 4; n++) {
      for (let i = 0; i < 5; i++) {
        const vorher = i === 0 ? 'B1' : 'B' + (10 * n + i - 1);
        bloecke.push({ id: 'B' + (10 * n + i), typ: i % 2 ? 'AND' : 'OR', ein: [vorher, 'I' + (i % 2 ? 2 : n + i)] });
      }
      bloecke.push({ id: 'Q' + n, typ: 'Q', ein: ['B' + (10 * n + 4)] });
    }
    return { bloecke: bloecke };
  }

  /**
   * Der Aufgabentext über dem Editor, wie ihn Lernende in Moodle lesen. Die Absatzregel entspricht aufgabentextAlsHtml
   * (lib/core/moodle/aufgabentext.dart), die es nur in Dart gibt: Eine Leerzeile beginnt einen Absatz, ein einzelner Umbruch
   * eine Zeile (hier über white-space: pre-line); textContent maskiert den Text.
   */
  function zeigeAufgabentext(text) {
    const rein = String(text || '').replace(/\r\n?/g, '\n').replace(/^(?:[ \t]*\n)+|(?:\n[ \t]*)+$/g, '');
    if (!rein) return;
    const kasten = document.getElementById('aufgabentext');
    rein.split(/\n(?:[ \t]*\n)+/).forEach((absatz) => {
      const p = document.createElement('p');
      p.textContent = absatz;
      kasten.append(p);
    });
    kasten.hidden = false;
  }

  const behaelter = document.getElementById('editor');
  Promise.all([
    laden('../../../web/beispiele/stromlaufplan/' + aufgabeName + '.json'),
    loesungName ? laden(BASIS + aufgabeName + '/loesungen/' + loesungName + '.json') : Promise.resolve(null),
    q.get('vorgabe') ? laden(BASIS + aufgabeName + '/loesungen/' + q.get('vorgabe') + '.json') : Promise.resolve(null),
    q.get('logo') === '1' ? laden('../../../test/support/logo_plan_editor.json') : Promise.resolve(null),
  ]).then((teile) => {
    const aufgabe = teile[0];
    const logo = teile[3];
    if (logo) {
      if (q.get('programm')) logo.bauteile.find((b) => b.typ === 'logo').inneres = programm(q.get('programm') === 'gross');
      if (q.get('liste') === '1') {
        logo.bauteile.find((b) => b.typ === 'logo').zuordnung = [
          { adresse: 'I1', bmk: 'S1', verhalten: 'schliesser', kommentar: 'Ein' },
          { adresse: 'I2', bmk: 'S0' },
          { adresse: 'Q1', bmk: 'Q1', kommentar: 'Motorschütz' },
        ];
      }
      aufgabe.betriebsmittel = aufgabe.betriebsmittel.concat({ kennzeichen: 'K1', art: 'logo', text: 'Kleinsteuerung' });
      // Die Liste bewertet nur eine Aufgabe, die es verlangt.
      aufgabe.anforderungen = aufgabe.anforderungen.concat({ id: 'form_zuordnung', art: 'form', regel: 'zuordnung', punkte: 2, text: 'Die Zuordnungsliste ist vollständig und passt zur Verdrahtung.' });
      if (modus === 'loesen' && q.get('vorgabe')) teile[2] = logo;
      else teile[1] = logo;
    }
    // Die Entwicklerseite setzt die Stufen, die in der Adresse gewählt sind, und nur diese; die übrigen bleiben, wie die Aufgabe sie hat.
    if (Object.keys(stufeWahl).length) aufgabe.beschriftung = Object.assign({}, aufgabe.beschriftung, stufeWahl);
    leiste(window.PlanBeschriftung.stufen(aufgabe.beschriftung, false));
    const optionen = { fuellen: true, vollbild: true, modus: modus };
    if (q.get('live')) optionen.programmAnzeige = q.get('live');
    if (modus === 'loesen') {
      zeigeAufgabentext(aufgabe.aufgabentext);
      if (!aufgabe.anzeige) aufgabe.anzeige = {};
      aufgabe.anzeige.export = true;
      aufgabe.anzeige.zwischenablage = true;
      if (aufgabe.musterloesung) aufgabe.anzeige.musterloesung = true;
      if (q.get('feedback') === 'an') aufgabe.anzeige.feedback = true;
      if (q.get('feedback') === 'aus') aufgabe.anzeige.feedback = false;
      if (q.get('lesen') === '1') optionen.nurLesen = true;
      if (teile[1]) optionen.stand = teile[1];
      if (q.get('sperren') === '1') aufgabe.vorgabe_gesperrt = true;
      if (teile[2]) aufgabe.ausgangsstellung = teile[2];
    }
    if (modus === 'erstellen') {
      optionen.beiFertig = (e) => { console.log('Fertig', e); };
      optionen.hilfe = window.PLAN_HILFE;
      if (teile[1]) aufgabe.ausgangsstellung = teile[1];
    }
    window.editor = window.PlanEditor.starte(behaelter, aufgabe, optionen);
    if (modus === 'loesen' && q.get('gesperrt') === '1') window.editor.sperre();
  }).catch((f) => { leiste(window.PlanBeschriftung.stufen(null, false)); behaelter.textContent = 'Fehler: ' + f.message; console.error(f); });
}());
