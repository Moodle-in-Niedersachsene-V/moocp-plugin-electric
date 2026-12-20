/*
 * Anforderungsausdrücke: Zerlegen, Parsen und Auswerten.
 *
 * Läuft unverändert in Node (require) und im Browser und in QuickJS (global ElektroAusdruck).
 * Die Sprache gehört keiner Aufgabenart allein: Der Kern der Logikaufgabe und der des Stromlaufplans lesen
 * dieselben Anforderungen mit demselben Parser. Der Parser kennt weder Schaltungen noch Aufgaben: Er bekommt
 * einen Namensraum (Map Name -> Eintrag) und liefert einen Baum, dessen Blätter diese Einträge tragen.
 *
 * parse(text, namen, optionen) mit dem dritten Argument ist optional; ohne es liest der Parser genau die
 * Sprache der Logikaufgabe, mit denselben Meldungen:
 *   optionen.funktionen  Objekt Funktionsname -> Auflöser. Der Auflöser bekommt den Namen im Argument (Text) und
 *                        liefert einen Eintrag des Namensraums oder einen falschen Wert, wenn das Argument nicht
 *                        zulässig ist. Der Aufruf f(X) wird beim Parsen zu einer gewöhnlichen Variablen mit diesem
 *                        Eintrag; werte kennt keine Funktionen. Ein Aufruf darf überall stehen, wo ein Name stehen
 *                        darf, auch in vorher(...), steigt(...) und faellt(...).
 *   optionen.muster      Text eines regulären Ausdrucks für Namen (ohne Gruppen, ohne Anker). Er ersetzt das
 *                        Standardmuster, das keine Ziffer am Anfang erlaubt; die Zeichen 0 und 1 allein sind
 *                        weiterhin die Konstanten, wenn das Muster sie nicht als Namen liest.
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik();
  else wurzel.ElektroAusdruck = fabrik();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // Grammatik (schwächste Bindung zuerst):
  //   folge := oder ['->' folge]
  //   oder  := und {'oder' und}
  //   und   := nicht {'und' nicht}
  //   nicht := 'nicht' nicht | atom
  //   atom  := '(' folge ')' | ('vorher'|'steigt'|'faellt') '(' NAME ')' | NAME | 0 | 1 | wahr | falsch
  // NAME ist ein Eintrag des Namensraums; mit optionen.funktionen auch ein Aufruf FUNKTION '(' NAME ')'.
  const SCHLUESSELWORTE = new Set(['und', 'oder', 'nicht', 'vorher', 'steigt', 'faellt', 'fällt', 'wahr', 'falsch']);

  // Der Name der Sprache der Logikaufgabe: Buchstabe oder Unterstrich zuerst.
  const NAMENMUSTER = '[A-Za-zÄÖÜäöüß_][A-Za-z0-9ÄÖÜäöüß_]*';

  // Zeichen, die als Wort allein stehen und nie ein Name oder ein Funktionsargument sind.
  const SYMBOLE = new Set(['->', '(', ')']);

  function zerlege(text, muster) {
    const tokens = [];
    const re = new RegExp('\\s*(->|\\(|\\)|' + (muster || NAMENMUSTER) + '|[01])', 'y');
    let pos = 0;
    text = text.trim();
    while (pos < text.length) {
      re.lastIndex = pos;
      const m = re.exec(text);
      if (!m) throw new Error('Unerwartetes Zeichen bei „' + text.slice(pos) + '“');
      tokens.push(m[1]);
      pos = re.lastIndex;
      while (pos < text.length && /\s/.test(text[pos])) pos++;
    }
    return tokens;
  }

  function parse(text, namen, optionen) {
    const funktionen = optionen && optionen.funktionen;
    const t = zerlege(text, optionen && optionen.muster);
    let p = 0;
    const sieh = () => t[p];
    const nimm = (erwartet) => {
      if (erwartet !== undefined && t[p] !== erwartet) throw new Error('„' + erwartet + '“ erwartet in „' + text + '“');
      return t[p++];
    };
    const istFunktion = (n) => !!funktionen && Object.prototype.hasOwnProperty.call(funktionen, n);
    const aufruf = (n) => {
      nimm('(');
      const arg = nimm();
      const eintrag = arg === undefined || SYMBOLE.has(arg) || SCHLUESSELWORTE.has(arg) ? null : funktionen[n](arg);
      if (!eintrag) throw new Error('Falsches Argument „' + arg + '“ für „' + n + '“ in „' + text + '“');
      nimm(')');
      return eintrag;
    };
    const name = () => {
      const n = nimm();
      if (istFunktion(n)) return aufruf(n);
      if (n === undefined || SCHLUESSELWORTE.has(n) || !namen.has(n)) {
        if (funktionen && n !== undefined && !SCHLUESSELWORTE.has(n) && !SYMBOLE.has(n) && sieh() === '(') {
          throw new Error('Unbekannte Funktion „' + n + '“ in „' + text + '“');
        }
        throw new Error('Unbekannter Name „' + n + '“ in „' + text + '“');
      }
      return namen.get(n);
    };
    function folge() {
      const l = oder();
      if (sieh() === '->') { nimm(); return { op: '->', l, r: folge() }; }
      return l;
    }
    function oder() {
      let l = und();
      while (sieh() === 'oder') { nimm(); l = { op: 'oder', l, r: und() }; }
      return l;
    }
    function und() {
      let l = nicht();
      while (sieh() === 'und') { nimm(); l = { op: 'und', l, r: nicht() }; }
      return l;
    }
    function nicht() {
      if (sieh() === 'nicht') { nimm(); return { op: 'nicht', x: nicht() }; }
      return atom();
    }
    function atom() {
      const s = sieh();
      if (s === '(') { nimm(); const x = folge(); nimm(')'); return x; }
      if (s === '1' || s === 'wahr') { nimm(); return { op: 'konst', w: 1 }; }
      if (s === '0' || s === 'falsch') { nimm(); return { op: 'konst', w: 0 }; }
      if (s === 'vorher' || s === 'steigt' || s === 'faellt' || s === 'fällt') {
        nimm(); nimm('('); const v = name(); nimm(')');
        return { op: s === 'fällt' ? 'faellt' : s, v };
      }
      return { op: 'var', v: name() };
    }
    const baum = folge();
    if (p !== t.length) throw new Error('Überzähliges „' + t[p] + '“ in „' + text + '“');
    return baum;
  }

  /** Wert einer Größe in einem Zustand: Eingang = betätigt, Ausgang = Wert. */
  function wert(v, z) {
    return v.art === 'e' ? (z.maske >> v.i) & 1 : z.aus[v.k];
  }

  /** Wertet einen Ausdrucksbaum für den Schritt vor → nach aus (1/0). */
  function werte(baum, vor, nach) {
    switch (baum.op) {
      case 'konst': return baum.w;
      case 'var': return wert(baum.v, nach);
      case 'vorher': return wert(baum.v, vor);
      case 'steigt': return wert(baum.v, vor) === 0 && wert(baum.v, nach) === 1 ? 1 : 0;
      case 'faellt': return wert(baum.v, vor) === 1 && wert(baum.v, nach) === 0 ? 1 : 0;
      case 'nicht': return werte(baum.x, vor, nach) ? 0 : 1;
      case 'und': return werte(baum.l, vor, nach) && werte(baum.r, vor, nach) ? 1 : 0;
      case 'oder': return werte(baum.l, vor, nach) || werte(baum.r, vor, nach) ? 1 : 0;
      case '->': return !werte(baum.l, vor, nach) || werte(baum.r, vor, nach) ? 1 : 0;
    }
    throw new Error('Unbekannter Knoten ' + baum.op);
  }

  return { zerlege, parse, wert, werte };
});
