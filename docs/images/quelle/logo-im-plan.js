// Entwicklerseite: Wie viel Platz hat der Logik-Editor, wenn er als Programmansicht im Stromlaufplan-Editor steckt?
// Ein Kasten von 760 px Höhe mit unveränderten Editoren; darunter die gemessenen Maße.
// Aufruf: logo-im-plan.html?breite=800|1000|1200&ansicht=programm|neben|ueber&leisten=0|1
//   programm  nur der Logik-Editor unter dem Band, das dem Plan-Editor gehören würde (die Knöpfe tun nichts)
//   neben     Plan-Editor links, Logik-Editor rechts
//   ueber     Plan-Editor oben, Logik-Editor unten
//   leisten=0 blendet Bausteinleisten und Rückmeldung beider Editoren aus
// Die Seite muss von einem Server am Wurzelordner des Projekts kommen.
(function () {
  'use strict';
  const BASIS = '../../../test/stromlaufplan/beispiele/selbsthaltung/';
  const q = new URLSearchParams(location.search);
  const wahl = (name, werte, vorgabe) => (werte.indexOf(q.get(name)) >= 0 ? q.get(name) : vorgabe);
  const breite = Number(wahl('breite', ['800', '1000', '1200'], '800'));
  const ansicht = wahl('ansicht', ['programm', 'neben', 'ueber'], 'programm');
  const leisten = wahl('leisten', ['0', '1'], '1') === '1';

  const kasten = document.getElementById('kasten');
  kasten.style.width = breite + 'px';
  kasten.className = ansicht + (leisten ? '' : ' ohne-leisten');

  function element(tag, attribute, kinder) {
    const e = Object.assign(document.createElement(tag), attribute);
    e.append(...(kinder || []));
    return e;
  }

  function starteLogik(behaelter) {
    const nummern = (anzahl) => Array.from({ length: anzahl }, (_, i) => i + 1);
    const aufgabe = {
      eingaenge: nummern(8).map((n) => ({ id: 'I' + n, art: 'taster_schliesser' })),
      ausgaenge: nummern(4).map((n) => ({ id: 'Q' + n })),
      titel: 'Programm von K1',
      anzeige: {},
    };
    const stand = { bloecke: [
      { id: 'E1', typ: 'I', eingang: 'I1' },
      { id: 'E2', typ: 'I', eingang: 'I2' },
      { id: 'B001', typ: 'RS', ein: ['E1', 'E2'] },
      { id: 'Q1', typ: 'Q', ein: ['B001'] },
    ] };
    return window.LogoEditor.starte(behaelter, aufgabe, { fuellen: true, stand: stand });
  }

  function starte(behaelter, aufgabe, loesung) {
    aufgabe.anzeige = Object.assign({}, aufgabe.anzeige, { export: true, zwischenablage: true, musterloesung: true });
    return window.PlanEditor.starte(behaelter, aufgabe, { fuellen: true, vollbild: true, modus: 'loesen', stand: loesung });
  }

  function laden(name) {
    return fetch(BASIS + name).then((r) => {
      if (!r.ok) throw new Error(name + ': ' + r.status);
      return r.json();
    });
  }

  const flaeche = (selektor) => {
    const e = kasten.querySelector(selektor);
    return e ? e.clientWidth + ' x ' + e.clientHeight + ' px (Kasten ' + e.offsetWidth + ' x ' + e.offsetHeight + ')' : 'nicht gezeigt';
  };

  // Der Plan-Editor trägt dieselben le-Klassen; .sp-wurzel unterscheidet die beiden Werkzeugleisten.
  const LOGIK_LEISTE = '.le-wurzel:not(.sp-wurzel) > .le-werkzeugleiste';

  function leistenzustand() {
    const l = kasten.querySelector(LOGIK_LEISTE);
    if (!l) return 'nicht gezeigt';
    const rand = l.getBoundingClientRect().right;
    const sichtbar = Array.from(l.children).filter((c) => c.offsetWidth > 0);
    const abgeschnitten = l.scrollWidth > l.clientWidth || sichtbar.some((c) => c.getBoundingClientRect().right > rand + 0.5);
    // Zeilen: Ein Teil, das unter dem unteren Rand aller bisherigen beginnt, eröffnet eine neue.
    let zeilen = 0;
    let unten = -Infinity;
    sichtbar.map((c) => c.getBoundingClientRect()).sort((a, b) => a.top - b.top).forEach((r) => {
      if (r.top >= unten - 1) zeilen += 1;
      unten = Math.max(unten, r.bottom);
    });
    return (abgeschnitten ? 'abgeschnitten' : 'nicht abgeschnitten') + ', ' + zeilen + ' Zeile(n), ' + l.offsetHeight + ' px hoch';
  }

  function messen() {
    document.getElementById('masse').textContent = [
      'breite=' + breite + ' ansicht=' + ansicht + ' leisten=' + (leisten ? 1 : 0),
      'Logik-Flaeche (.le-flaeche): ' + flaeche('.le-flaeche'),
      'Plan-Flaeche (.sp-flaeche):  ' + flaeche('.sp-flaeche'),
      'Logik-Werkzeugleiste:        ' + leistenzustand(),
    ].join('\n');
  }

  /** Misst neu, sobald sich eine Fläche ändert (etwa weil die Werkzeugleiste in der Simulation anders umbricht). */
  function beobachte() {
    const beobachter = new ResizeObserver(messen);
    kasten.querySelectorAll('.le-flaeche, .sp-flaeche, ' + LOGIK_LEISTE).forEach((e) => beobachter.observe(e));
    // Sofort messen: Der Beobachter meldet sich erst mit dem nächsten gezeichneten Bild, in einem verdeckten Fenster nicht.
    messen();
  }

  if (ansicht === 'programm') {
    const behaelter = element('div', { className: 'halter' });
    kasten.append(
      element('div', { id: 'band' }, [element('strong', { textContent: 'Programm von K1' })].concat(
        ['Aus Datei laden …', 'Fertig', 'Abbrechen'].map((text) => element('button', { type: 'button', className: 'le-knopf', textContent: text })))),
      behaelter);
    window.logik = starteLogik(behaelter);
    beobachte();
  } else {
    const links = element('div', { className: 'halter' });
    const rechts = element('div', { className: 'halter' });
    kasten.append(links, rechts);
    window.logik = starteLogik(rechts);
    Promise.all([laden('aufgabe.json'), laden('loesungen/muster.json')]).then((teile) => {
      window.plan = starte(links, teile[0], teile[1]);
      beobachte();
    }).catch((f) => {
      links.textContent = 'Fehler: ' + f.message;
      console.error(f);
    });
  }
}());
