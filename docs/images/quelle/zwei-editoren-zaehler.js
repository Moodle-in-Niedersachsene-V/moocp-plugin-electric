// Zählt, welche Hörer an document und window hängen, nach Art des Ereignisses. Läuft vor allen Editoren, damit auch deren
// Hörer erfasst sind. Dieselbe Funktion mit derselben Erfassungsart zählt wie im Browser nur einmal.
(function () {
  'use strict';
  const ziele = [['document', document], ['window', window]];
  const hoerer = new Map();       // "ziel:art" -> Liste { fn, erfassen }
  const erfassen = (o) => (typeof o === 'boolean' ? o : !!(o && o.capture));
  for (const [name, ziel] of ziele) {
    const hinzu = ziel.addEventListener.bind(ziel);
    const weg = ziel.removeEventListener.bind(ziel);
    ziel.addEventListener = function (art, fn, optionen) {
      const liste = hoerer.get(name + ':' + art) || [];
      hoerer.set(name + ':' + art, liste);
      if (fn && !liste.some((x) => x.fn === fn && x.erfassen === erfassen(optionen))) liste.push({ fn, erfassen: erfassen(optionen) });
      return hinzu(art, fn, optionen);
    };
    ziel.removeEventListener = function (art, fn, optionen) {
      const liste = hoerer.get(name + ':' + art);
      if (liste) {
        const i = liste.findIndex((x) => x.fn === fn && x.erfassen === erfassen(optionen));
        if (i >= 0) liste.splice(i, 1);
      }
      return weg(art, fn, optionen);
    };
  }
  const stand = () => {
    const teile = [];
    let summe = 0;
    for (const [schluessel, liste] of [...hoerer].sort()) if (liste.length) { teile.push(schluessel + '=' + liste.length); summe += liste.length; }
    return 'gesamt ' + summe + (teile.length ? ' (' + teile.join(', ') + ')' : '');
  };
  const protokoll = [];
  window.HoererZaehler = {
    stand,
    /** Hält den Stand mit einer Überschrift fest und zeigt ihn. */
    merke(text) { protokoll.push(text + ': ' + stand()); zeige(); },
    protokoll,
  };
  function zeige() {
    const feld = document.getElementById('zaehler');
    if (feld) feld.textContent = protokoll.join('\n') + '\nJetzt: ' + stand();
  }
  window.HoererZaehler.zeige = zeige;
  window.setInterval(zeige, 500);
})();
