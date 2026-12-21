/*
 * Auswertungshilfen für das Antwortfeld einer STACK-Frage: Hash, Text, Punkte-Zeichenkette und Hülle der Voraussetzungen.
 *
 * Läuft unverändert in Node (require) und im Browser und in QuickJS (global ElektroAuswertung).
 * Der Kern der Logikaufgabe und der des Stromlaufplans schreiben dieselbe Auswertung „punkte;z;text“ und lesen dieselben
 * Voraussetzungen von Anforderungen; Maxima (kern/logo-abnahme.mac) rechnet den Hash nach. Wer hier etwas ändert,
 * ändert auch dort.
 *
 *   kennzeichen(schluessel, kennung, zahlen, punkte, text) → z
 *   bereinigeText(text) → Text für Maxima
 *   formatiere(punkte, z, text) → "punkte;z;text"
 *   huelle(k, voraus) → Indizes aller direkt oder über andere vorausgesetzten Anforderungen
 *   angerechnet(k, erfl, anf) → true, wenn k erfüllt ist und seine ganze Hülle erfüllt ist
 *   textHash(text, multiplikator) → Hash über die UTF-16-Einheiten eines Textes
 */
(function (wurzel, fabrik) {
  if (typeof module === 'object' && module.exports) module.exports = fabrik();
  else wurzel.ElektroAuswertung = fabrik();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // Ein einfacher Hash über ganze Zahlen (Modul 2^31-1); die Produkte bleiben unter 2^53, wenn der Multiplikator
  // unter 2^22 liegt. Beide Seiten (JavaScript und Maxima) müssen das Gleiche rechnen.
  const MODUL = 2147483647;
  const mische = (h, x) => (h * 1000003 + x + 7) % MODUL;

  /** z aus Schlüssel, Kennung, den Zahlen der Antwort (flach), Punkten und Text (UTF-16-Einheiten). */
  function kennzeichen(schluessel, kennung, zahlen, punkte, text) {
    let h = schluessel % MODUL;
    h = mische(h, kennung);
    for (const x of zahlen) h = mische(h, x);
    h = mische(h, punkte);
    for (let i = 0; i < text.length; i++) h = mische(h, text.charCodeAt(i));
    return h;
  }

  /**
   * Ein Hash über die UTF-16-Einheiten eines Textes mit eigenem Multiplikator; zwei Multiplikatoren geben zwei
   * unabhängige Hashes. Das Ergebnis ist eine ganze Zahl von 0 bis 2^31-2.
   */
  function textHash(text, multiplikator) {
    let h = 0;
    for (let i = 0; i < text.length; i++) h = (h * multiplikator + text.charCodeAt(i) + 7) % MODUL;
    return h;
  }

  /**
   * Text der Rückmeldung für Maxima: eine Zeile ohne Zeichen, die dort stören (Anführungszeichen,
   * Rückstrich, Umbrüche, spitze Klammern, &) und ohne Zeichen außerhalb der Grundebene. STACK schreibt Eingaben um
   * (`$$`, `on…=`, `href=`, `src=`); ein umgeschriebener Text stimmt nicht mehr mit dem Hash überein. Deshalb steht für
   * jedes `=` und `$` das Zeichen derselben Form in Vollbreite: Es bleibt lesbar, und keine der Regeln trifft es.
   */
  function bereinigeText(text) {
    return text
      .replace(/[\ud800-\udbff][\udc00-\udfff]|[\ud800-\udfff]/g, '?')
      .replace(/[\u0000-\u001f<>&]/g, ' ')
      .replace(/[=$]/g, (z) => String.fromCharCode(z.charCodeAt(0) + 0xfee0))
      .replace(/"/g, "'")
      .replace(/\\/g, '/')
      .replace(/\s+/g, ' ')
      .trim()
      .slice(0, 900);
  }

  /** Die Auswertung für das Antwortfeld: Punkte, z und Text, durch Semikolon getrennt. */
  function formatiere(punkte, z, text) {
    return punkte + ';' + z + ';' + text;
  }

  /**
   * Hülle der Voraussetzungen von k (lk_huelle): alle direkt oder über andere
   * vorausgesetzten Anforderungen; Kreise sind erlaubt.
   */
  function huelle(k, voraus) {
    const h = new Set();
    const offen = voraus[k].slice();
    while (offen.length) {
      const v = offen.shift();
      if (!h.has(v)) { h.add(v); offen.push(...voraus[v]); }
    }
    return [...h];
  }

  /** Angerechnet (lk_ang): erfüllt, und jede Anforderung in der Hülle der Voraussetzungen ist erfüllt. */
  function angerechnet(k, erfl, anf) {
    return erfl[k] === 1 && huelle(k, anf.map((a) => a.voraus)).every((v) => erfl[v] === 1);
  }

  return { kennzeichen, textHash, bereinigeText, formatiere, huelle, angerechnet };
});
