/*
 * Ein kleines Ersatz-DOM für die gemeinsamen Editor-Teile in QuickJS (test/support/gemeinsam_zugriff.dart): nur, was
 * diese Teile anfassen. Ereignisse laufen wie im Browser (Fangen vom Dokument abwärts, dann Aufsteigen). Maße und Lagen
 * sind 0, solange ein Test sie nicht setzt (`element.rechteck`, `element.breite`, `element.hoehe`).
 */
(function (global) {
  'use strict';

  class Ereignis {
    constructor(type, felder) {
      this.type = type;
      this.defaultPrevented = false;
      this.gestoppt = false;
      this.bubbles = true;
      Object.assign(this, felder || {});
    }
    preventDefault() { this.defaultPrevented = true; }
    stopPropagation() { this.gestoppt = true; }
  }

  class Ziel {
    constructor() { this.hoerer = []; }
    addEventListener(type, f, optionen) {
      const fangen = optionen === true || !!(optionen && optionen.capture);
      if (!this.hoerer.some((x) => x.type === type && x.f === f && x.fangen === fangen)) {
        this.hoerer.push({ type, f, fangen, passiv: optionen && optionen.passive });
      }
    }
    removeEventListener(type, f, optionen) {
      const fangen = optionen === true || !!(optionen && optionen.capture);
      this.hoerer = this.hoerer.filter((x) => !(x.type === type && x.f === f && x.fangen === fangen));
    }
    rufe(ev, fangen) {
      for (const x of this.hoerer.slice()) if (x.type === ev.type && x.fangen === fangen) { ev.currentTarget = this; x.f(ev); }
    }
    dispatchEvent(ev) {
      if (!ev.target) ev.target = this;
      const weg = [];
      for (let e = this.parentNode; e; e = e.parentNode) weg.push(e);
      if (this !== dokument) weg.push(dokument);
      for (let i = weg.length - 1; i >= 0; i--) weg[i].rufe(ev, true);
      this.rufe(ev, true);
      this.rufe(ev, false);
      for (let i = 0; ev.bubbles && !ev.gestoppt && i < weg.length; i++) weg[i].rufe(ev, false);
      return !ev.defaultPrevented;
    }
  }

  class Element extends Ziel {
    constructor(name) {
      super();
      this.tagName = name.toUpperCase();
      this.attribute = {};
      this.kinder = [];
      this.parentNode = null;
      this.style = {};
      this.hidden = false;
      this.rechteck = { left: 0, top: 0, right: 0, bottom: 0, width: 0, height: 0 };
      this.breite = 0;
      this.hoehe = 0;
      this.scrollLeft = 0;
      this.scrollTop = 0;
      const element = this;
      const klassen = () => (element.attribute.class || '').split(' ').filter(Boolean);
      this.classList = {
        contains: (k) => klassen().indexOf(k) >= 0,
        add: (k) => { if (!element.classList.contains(k)) element.attribute.class = klassen().concat(k).join(' '); },
        remove: (k) => { element.attribute.class = klassen().filter((x) => x !== k).join(' '); },
        toggle: (k, an) => { if (an === undefined) an = !element.classList.contains(k); element.classList[an ? 'add' : 'remove'](k); return an; },
      };
    }
    setAttribute(name, wert) {
      this.attribute[name] = String(wert);
      if (name === 'title') this.title = String(wert);
      if (name === 'id') this.id = String(wert);
    }
    getAttribute(name) { return name in this.attribute ? this.attribute[name] : null; }
    removeAttribute(name) { delete this.attribute[name]; }
    hasAttribute(name) { return name in this.attribute; }
    set title(t) { this.attribute.title = String(t); }
    get title() { return this.attribute.title || ''; }
    append(...kinder) {
      for (const k of kinder) {
        if (typeof k === 'string') { this.kinder.push(k); continue; }
        k.remove();
        k.parentNode = this;
        this.kinder.push(k);
      }
    }
    appendChild(k) { this.append(k); return k; }
    replaceChildren(...kinder) { this.textContent = ''; this.append(...kinder); }
    remove() {
      const p = this.parentNode;
      if (!p) return;
      p.kinder = p.kinder.filter((x) => x !== this);
      this.parentNode = null;
      // Ein Element, das den Fokus hat, gibt ihn beim Entfernen ab.
      if (this.contains(dokument.activeElement)) dokument.activeElement = dokument.body;
    }
    get children() { return this.kinder.filter((k) => typeof k !== 'string'); }
    set textContent(t) { for (const k of this.children) k.parentNode = null; this.kinder = t === '' ? [] : [String(t)]; }
    get textContent() { return this.kinder.map((k) => (typeof k === 'string' ? k : k.textContent)).join(''); }
    // Nur „<svg></svg>“: So fragt dom.js den Namensraum ab.
    set innerHTML(t) {
      this.textContent = '';
      const svg = new Element('svg');
      svg.namespaceURI = 'http://www.w3.org/2000/svg';
      this.append(svg);
    }
    get firstChild() { return this.kinder[0] || null; }
    contains(e) {
      for (; e; e = e.parentNode) if (e === this) return true;
      return false;
    }
    get isConnected() { return dokument.documentElement.contains(this); }
    /** Nur eine Klasse („.name“), ein Elementname oder name[attribut="wert"]. */
    querySelector(wahl) {
      const mit = /^(\w+)\[([\w-]+)="([^"]*)"\]$/.exec(wahl);
      const passt = mit ? (k) => k.tagName === mit[1].toUpperCase() && k.getAttribute(mit[2]) === mit[3]
        : wahl[0] === '.' ? (k) => k.classList.contains(wahl.slice(1)) : (k) => k.tagName === wahl.toUpperCase();
      for (const k of this.children) {
        if (passt(k)) return k;
        const t = k.querySelector(wahl);
        if (t) return t;
      }
      return null;
    }
    /** Nur „[attribut]“: das nächste Element aufwärts, das es trägt. */
    closest(wahl) {
      const name = wahl.slice(1, -1);
      for (let e = this; e && e.getAttribute; e = e.parentNode) if (e.getAttribute(name) !== null) return e;
      return null;
    }
    scrollIntoView() { this.gerollt = true; }
    focus() { dokument.activeElement = this; }
    setPointerCapture(id) { this.gefangen = id; }
    getBoundingClientRect() { return this.rechteck; }
    get clientWidth() { return this.breite; }
    get clientHeight() { return this.hoehe; }
    get offsetWidth() { return this.breite; }
    get offsetHeight() { return this.hoehe; }
    get offsetTop() { return this.rechteck.top; }
    requestFullscreen() { return dokument.schalteVollbild(this); }
  }

  const dokument = new Ziel();
  dokument.createElement = (name) => new Element(name);
  dokument.createElementNS = (ns, name) => new Element(name);
  dokument.documentElement = new Element('html');
  dokument.body = new Element('body');
  dokument.documentElement.append(dokument.body);
  dokument.activeElement = dokument.body;
  dokument.fullscreenElement = null;
  dokument.fullscreenEnabled = true;
  // Ein Test setzt hier eine Ausnahme oder eine abgelehnte Antwort an die Stelle des Browsers.
  dokument.vollbildAntwort = null;
  dokument.schalteVollbild = (element) => {
    if (dokument.vollbildAntwort) return dokument.vollbildAntwort();
    dokument.fullscreenElement = element;
    dokument.dispatchEvent(new Ereignis('fullscreenchange'));
    return undefined;
  };
  dokument.exitFullscreen = () => dokument.schalteVollbild(null);

  global.document = dokument;
  global.CustomEvent = Ereignis;

  /** Löst `type` an `element` aus und gibt das Ereignis zurück. */
  global.ausloesen = (element, type, felder) => {
    const ev = new Ereignis(type, felder);
    element.dispatchEvent(ev);
    return ev;
  };
  /** So viele Hörer für `type` hängen an `ziel`. */
  global.hoererZahl = (ziel, type) => ziel.hoerer.filter((x) => x.type === type).length;
})(globalThis);
