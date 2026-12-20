/*
 * Gemeinsame DOM- und SVG-Bausteine der Editoren (global EditorTeile.dom). Die Figurfunktionen laufen auch
 * ohne Browser (in QuickJS im Plugin, für die Papierfassung): Dann bauen sie statt DOM-Elementen einen kleinen
 * Knotenbaum, der sich als Text ausgibt. Wird nach grund.js und vor dem Editor geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

  // SVG-Namensraum vom Browser holen statt als Adresse hinzuschreiben: In
  // STACK-Fragen weist moocp jede Zeichenkette mit einer Web-Adresse ab (sie könnte
  // etwas nachladen); geladen wird hier nichts. Erst beim ersten Zeichnen
  // bestimmt, damit die Modelle ohne DOM (Tests in Node) ladbar bleiben.
  let svgNs = null;
  function SVG_NS() {
    if (ohneDom) return 'svg';
    if (!svgNs) {
      const d = document.createElement('div');
      d.innerHTML = '<svg></svg>';
      svgNs = d.firstChild.namespaceURI;
    }
    return svgNs;
  }

  let ohneDom = false;
  const xmlText = (t) => String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  class DruckKnoten {
    constructor(name) { this.name = name; this.attribute = []; this.kinder = []; }
    setAttribute(name, wert) {
      const a = this.attribute.find((x) => x[0] === name);
      if (a) a[1] = String(wert); else this.attribute.push([name, String(wert)]);
    }
    getAttribute(name) { const a = this.attribute.find((x) => x[0] === name); return a ? a[1] : null; }
    append(...kinder) { for (const k of kinder) this.kinder.push(k); }
    set textContent(text) { this.kinder = [String(text)]; }
    alsText() {
      const attr = this.attribute.map(([k, v]) => ` ${k}="${xmlText(v)}"`).join('');
      if (!this.kinder.length) return `<${this.name}${attr}/>`;
      return `<${this.name}${attr}>${this.kinder.map((k) => (typeof k === 'string' ? xmlText(k) : k.alsText())).join('')}</${this.name}>`;
    }
  }

  function bauen(ns, name, attribute, kinder) {
    const e = ohneDom ? new DruckKnoten(name) : ns ? document.createElementNS(ns, name) : document.createElement(name);
    for (const k in attribute || {}) {
      const v = attribute[k];
      if (v === null || v === undefined || v === false) continue;
      if (k === 'text') e.textContent = v;
      else e.setAttribute(k, v === true ? '' : v);
    }
    for (const kind of kinder || []) if (kind) e.append(kind);
    return e;
  }
  const h = (name, attribute, ...kinder) => bauen(null, name, attribute, kinder);
  const s = (name, attribute, ...kinder) => bauen(SVG_NS(), name, attribute, kinder);

  /** Zeiger an ein Element binden, damit Bewegung und Loslassen auch außerhalb ankommen. */
  function fange(element, e) {
    // Der Zeiger kann schon losgelassen sein, bevor der Hörer läuft; dann gibt es nichts zu fangen. Alles andere
    // ist ein Programmierfehler und geht weiter.
    try { element.setPointerCapture(e.pointerId); } catch (f) { if (!f || f.name !== 'NotFoundError') throw f; }
  }

  const pfad = (punkte) => punkte.map((p, i) => (i ? 'L' : 'M') + p.x + ' ' + p.y).join(' ');

  /**
   * Führt `f` mit dem Knotenbaum statt des DOM aus (die Figurfunktionen bauen dann Text). Läuft der Aufruf schon im
   * Baumbetrieb, bleibt es dabei: Ein verschachtelter Aufruf schaltet beim Verlassen nicht ab.
   */
  function ohneBrowser(f) {
    if (ohneDom) return f();
    ohneDom = true;
    try { return f(); } finally { ohneDom = false; }
  }

  /**
   * Eigenständiges SVG (ohne Namensraum) auf weißer Fläche: Stil, Titel, Grundfläche, Inhalt. Der Stil kommt vom
   * Editor, weil die Datei auf einer Seite ohne dessen CSS als Bild steht und ihre Stile mitbringen muss.
   */
  function druckSvg(stil, titel, breite, hoehe, inhalt) {
    return s('svg', { viewBox: `0 0 ${breite} ${hoehe}`, width: breite, height: hoehe, role: 'img' },
      s('title', { text: titel }), s('style', { text: stil }),
      s('rect', { x: 0, y: 0, width: breite, height: hoehe, fill: '#fff' }), ...inhalt).alsText();
  }

  EditorTeile.dom = { SVG_NS, ohneBrowser, xmlText, DruckKnoten, bauen, h, s, fange, pfad, druckSvg };
})(typeof window !== 'undefined' ? window : globalThis);
