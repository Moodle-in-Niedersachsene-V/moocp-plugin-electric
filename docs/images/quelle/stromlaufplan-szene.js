// Entwicklerseite des Stromlaufplan-Editors. Lädt ein Beispiel aus test/stromlaufplan/beispiele/ und, wenn gewählt, eine
// Lösung daraus. Aufruf: stromlaufplan-szene.html?aufgabe=selbsthaltung&loesung=muster&modus=loesen|erstellen (im Lösungsmodus mit &lesen=1 im Lesemodus)
// Die Seite muss von einem Server am Wurzelordner des Projekts kommen (etwa python -m http.server 8123).
(function () {
  'use strict';
  const BASIS = '../../../test/stromlaufplan/beispiele/';
  const BEISPIELE = {
    selbsthaltung: ['aus-als-schliesser', 'beschriftung-falsch', 'flattert', 'leer', 'muster', 'ohne-selbsthaltung', 'ohne-sicherung'],
    wendeschuetz: ['beschriftung-falsch', 'flattert', 'leer', 'muster', 'ohne-selbsthaltung', 'ohne-sicherung', 'ohne-verriegelung'],
    'stern-dreieck': ['beschriftung-falsch', 'flattert', 'leer', 'muster', 'ohne-selbsthaltung', 'ohne-sicherung', 'ohne-verriegelung'],
  };
  const q = new URLSearchParams(location.search);
  const aufgabeName = q.get('aufgabe') || 'selbsthaltung';
  const loesungName = q.get('loesung') || '';
  const modus = q.get('modus') === 'erstellen' ? 'erstellen' : 'loesen';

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
    a.href = '?aufgabe=' + aufgabe + (loesung ? '&loesung=' + loesung : '') + '&modus=' + modus;
    if (aktiv) a.className = 'aktiv';
    return a;
  }

  function leiste() {
    const l = document.getElementById('leiste');
    const z1 = document.createElement('div');
    z1.append('Aufgabe: ');
    Object.keys(BEISPIELE).forEach((n) => z1.append(link(n, n, '', n === aufgabeName)));
    const m = document.createElement('a');
    m.textContent = modus === 'erstellen' ? 'zum Lösungsmodus' : 'zum Erstellmodus';
    m.href = '?aufgabe=' + aufgabeName + (loesungName ? '&loesung=' + loesungName : '') + '&modus=' + (modus === 'erstellen' ? 'loesen' : 'erstellen');
    z1.append(' | ', m);
    const z2 = document.createElement('div');
    z2.append('Lösung: ');
    z2.append(link('(keine)', aufgabeName, '', !loesungName));
    (BEISPIELE[aufgabeName] || []).forEach((n) => z2.append(link(n, aufgabeName, n, n === loesungName)));
    l.append(z1, z2);
  }

  leiste();
  const behaelter = document.getElementById('editor');
  Promise.all([
    laden(BASIS + aufgabeName + '/aufgabe.json'),
    loesungName ? laden(BASIS + aufgabeName + '/loesungen/' + loesungName + '.json') : Promise.resolve(null),
  ]).then((teile) => {
    const aufgabe = teile[0];
    const optionen = { fuellen: true, vollbild: true, modus: modus };
    if (modus === 'loesen') {
      if (!aufgabe.anzeige) aufgabe.anzeige = {};
      aufgabe.anzeige.export = true;
      aufgabe.anzeige.zwischenablage = true;
      if (aufgabe.musterloesung) aufgabe.anzeige.musterloesung = true;
      if (q.get('lesen') === '1') optionen.nurLesen = true;
      if (teile[1]) optionen.stand = teile[1];
    }
    if (modus === 'erstellen') {
      optionen.beiFertig = (e) => { console.log('Fertig', e); };
      if (teile[1]) aufgabe.ausgangsstellung = teile[1];
    }
    window.editor = window.PlanEditor.starte(behaelter, aufgabe, optionen);
  }).catch((f) => { behaelter.textContent = 'Fehler: ' + f.message; console.error(f); });
}());
