/*
 * Gemeinsame Grundhilfen der Editoren (global EditorTeile): reine Funktionen
 * ohne Oberfläche und die Kennung, mit der jede Editor-Instanz einer Seite ihre
 * Element-Ids nummeriert. Wird vor dem Editor geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

  // Ein Zähler je Seite: Zwei Editoren (auch verschiedener Art) auf einer Seite dürfen keine Id doppelt vergeben.
  // Wird die Datei zweimal geladen (zwei eingebettete Fragen), bleibt der Zähler des ersten Ladens bestehen.
  if (!EditorTeile.naechsteKennung) {
    let zaehler = 0;
    EditorTeile.naechsteKennung = () => ++zaehler;
  }

  const klemme = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
  /** Grobe Textbreite (Pixel) für die Sperrflächen der Beschriftung; lieber zu groß als zu klein. */
  const textBreite = (text, pixel, fett) => Math.ceil(String(text).length * pixel * (fett ? 0.58 : 0.52)) + 2;
  const klon = (wert) => (wert === undefined ? undefined : JSON.parse(JSON.stringify(wert)));

  /**
   * Dateiname zum Titel: Kleinbuchstaben, Umlaute aufgelöst, sonst Bindestriche („Mühle mit Band“ → muehle-mit-band.entwurf.json).
   * `endung` ersetzt „.entwurf.json“ (z. B. „-loesung.html“).
   */
  function dateiname(titel, endung) {
    const ersatz = { ä: 'ae', ö: 'oe', ü: 'ue', ß: 'ss' };
    const name = String(titel || '').trim().toLowerCase()
      .replace(/[äöüß]/g, (c) => ersatz[c])
      .normalize('NFD').replace(/[̀-ͯ]/g, '')
      .replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '')
      .slice(0, 60).replace(/-+$/, '');
    return (name || 'aufgabe') + (endung || '.entwurf.json');
  }

  /**
   * JSON-Text im Stil der Dateien unter test/logik/beispiele/: Schlüssel je Zeile, aber Bausteine, Eingänge, Anforderungen
   * je Element eine Zeile und kleine Objekte in einer Zeile.
   */
  function einzeilig(v) {
    if (Array.isArray(v)) return v.length ? '[' + v.map(einzeilig).join(', ') + ']' : '[]';
    if (v && typeof v === 'object') {
      const k = Object.keys(v).filter((n) => v[n] !== undefined);
      return k.length ? '{ ' + k.map((n) => JSON.stringify(n) + ': ' + einzeilig(v[n])).join(', ') + ' }' : '{}';
    }
    return JSON.stringify(v);
  }
  const ohneUnterstruktur = (v) => v === null || typeof v !== 'object' || !Object.keys(v).length;
  function formatiereJson(wert, einzug) {
    einzug = einzug || '';
    const innen = einzug + '  ';
    if (Array.isArray(wert)) {
      if (wert.every(ohneUnterstruktur)) return einzeilig(wert);
      return '[\n' + wert.map((x) => innen + einzeilig(x)).join(',\n') + '\n' + einzug + ']';
    }
    if (wert && typeof wert === 'object') {
      const keys = Object.keys(wert).filter((k) => wert[k] !== undefined);
      if (keys.every((k) => ohneUnterstruktur(wert[k]))) return einzeilig(wert);
      return '{\n' + keys.map((k) => innen + JSON.stringify(k) + ': ' + formatiereJson(wert[k], innen)).join(',\n') + '\n' + einzug + '}';
    }
    return JSON.stringify(wert);
  }

  Object.assign(EditorTeile, { klemme, textBreite, klon, dateiname, einzeilig, formatiereJson });
})(typeof window !== 'undefined' ? window : globalThis);
