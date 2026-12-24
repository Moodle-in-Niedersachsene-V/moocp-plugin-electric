// Entwicklerseite: alle Schaltzeichen der Bibliothek zum Ansehen. Nicht Teil des Plugins.
(function () {
  'use strict';
  const { s } = EditorTeile.dom;
  const NS = EditorTeile.dom.SVG_NS();
  const seite = document.getElementById('seite');

  function abschnitt(titel, klasse) {
    const h = document.createElement('h2');
    h.textContent = titel;
    const d = document.createElement('div');
    d.className = klasse;
    seite.appendChild(h);
    seite.appendChild(d);
    return d;
  }

  function zelle(ziel, svg, name, breite, hoehe) {
    const z = document.createElement('div');
    z.className = 'zelle';
    z.appendChild(svg);
    const n = document.createElement('div');
    n.className = 'name';
    n.textContent = name;
    z.appendChild(n);
    ziel.appendChild(z);
  }

  function leinwand(x1, y1, x2, y2, faktor, inhalt) {
    const b = x2 - x1;
    const h = y2 - y1;
    const svg = s('svg', { viewBox: x1 + ' ' + y1 + ' ' + b + ' ' + h, width: b * faktor, height: h * faktor });
    inhalt.forEach((k) => svg.appendChild(k));
    return svg;
  }

  function punkte(bauteil) {
    return PlanBibliothek.anschlussLagen(bauteil).map((p) => s('circle', { cx: p.x, cy: p.y, r: 1.6, fill: '#e00000', 'pointer-events': 'none' }));
  }

  function beispiel(e, dreh) {
    return { id: 'B1', typ: e.typ, x: 0, y: 0, dreh: dreh || 0, laenge: 120, leiter: 'L1', text: 'Freier Text\nzweite Zeile', bmk: '' };
  }

  // Der Plan für ein Bauteil in einem Rechteck mit Rand; (x, y) liegt so, dass nichts abgeschnitten wird.
  function bild(e, dreh, zustand, faktor, mitPunkten) {
    const b = beispiel(e, dreh);
    const r = PlanSymbole.begrenzung(b);
    const rand = 6;
    const k = [PlanSymbole.zeichne(b, zustand)];
    if (mitPunkten) punkte(b).forEach((p) => k.push(p));
    const rahmen = s('rect', { x: r.x1, y: r.y1, width: r.x2 - r.x1, height: r.y2 - r.y1, fill: 'none', stroke: '#9bd', 'stroke-width': 0.4, 'stroke-dasharray': '2 2' });
    k.unshift(rahmen);
    return leinwand(r.x1 - rand, r.y1 - rand, r.x2 + rand, r.y2 + rand, faktor, k);
  }

  function zustaende(e) {
    const z = {};
    if (e.rolle === 'kontakt') z.geschlossen = e.ruhe !== 'oe';
    if (e.rolle === 'schutz') { z.ausgeloest = true; z.geschlossen = false; }
    if (e.rolle === 'spule') z.erregt = true;
    if (e.antrieb === 'leuchte') z.leuchtet = true;
    if (e.rolle === 'verbraucher' && e.antrieb !== 'leuchte') z.motor = { laeuft: true, richtung: 'links', schaltung: e.antrieb === 'motor6' ? 'stern' : null };
    if (e.rolle === 'inneres') z.innenleben = { versorgt: true, ein: [1, 0, 1, 0, 0, 0, 0, 0], aus: [1, 0, 0, 0] };
    return z;
  }

  const typen = PlanBibliothek.typen();

  const gross = abschnitt('Ungedreht, 200 %, Anschlüsse rot', 'raster');
  typen.forEach((e) => zelle(gross, bild(e, 0, {}, 2, true), e.typ));

  const gedreht = abschnitt('Gedreht um 0, 90, 180, 270 Grad', 'raster');
  typen.forEach((e) => {
    [0, 90, 180, 270].forEach((d) => zelle(gedreht, bild(e, d, {}, 1.2, true), e.typ + ' ' + d));
  });

  const stellung = abschnitt('Betätigt, erregt, leuchtend, ausgelöst, laufend', 'raster');
  typen.forEach((e) => zelle(stellung, bild(e, 0, zustaende(e), 2, false), e.typ));

  const leiste = abschnitt('Symbole der Leiste', 'reihe');
  typen.forEach((e) => {
    const m = PlanSymbole.paletteMass(e.typ);
    zelle(leiste, leinwand(0, 0, m.breite, m.hoehe, 1, [PlanSymbole.palette(e.typ)]), e.typ);
  });
})();
