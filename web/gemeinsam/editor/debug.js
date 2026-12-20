/*
 * Fehlerprotokoll der Seite und Bausteine der Debug-Informationen (global EditorTeile.debug). Der Fehler-Hörer
 * ist seitenweit und wird nur einmal angelegt: Laden zwei Editor-Dateien oder zwei Fragen dieselbe Datei in dieselbe
 * Seite, teilen sie sich das Protokoll des ersten Ladens. Wird nach grund.js geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  if (EditorTeile.debug) return;

  /** Zuletzt aufgetretene Fehler der Seite (window.onerror, unhandledrejection), die ältesten fallen heraus. */
  const FEHLER_MAX = 20;
  const letzteFehler = [];
  function merkeFehler(art, text) {
    letzteFehler.push({ art, text: String(text) });
    if (letzteFehler.length > FEHLER_MAX) letzteFehler.shift();
  }
  if (typeof global.addEventListener === 'function') {
    global.addEventListener('error', (ev) => {
      merkeFehler('Fehler', `${ev.message || ev.error || 'unbekannt'}${ev.filename ? ` (${ev.filename}:${ev.lineno || '?'})` : ''}`);
    });
    global.addEventListener('unhandledrejection', (ev) => {
      const grund = ev.reason;
      merkeFehler('Abgelehntes Versprechen', grund && grund.message ? grund.message : grund);
    });
  }

  /**
   * Nimmt Schlüssel aus dem Text: Das Plugin trägt seinen Schlüssel im Pfad (/<Schlüssel>/logik/… und /<Schlüssel>/api/…),
   * und Adressen können Schlüssel als Parameter tragen.
   */
  function schwaerzeSchluessel(text) {
    return text
      .replace(/\/[^\/\s"'<>?#\\]+(\/(?:logik|api)\/)/g, '/<Schlüssel>$1')
      .replace(/([?&;](?:token|key|sesskey|schluessel|sitzung|session)=)[^&\s"'<>]+/gi, '$1<ausgelassen>');
  }

  /** JSON mit Einzug; Mengen und Tabellen werden Listen und Objekte, ein Fehler beim Umwandeln steht als Text da. */
  function debugJson(wert) {
    if (wert === undefined) return '(nicht vorhanden)';
    try {
      return JSON.stringify(wert, (k, v) => (v instanceof Set ? [...v] : v instanceof Map ? Object.fromEntries(v) : v), 2);
    } catch (fehler) {
      return JSON.stringify({ fehler: `Der Abschnitt ließ sich nicht in Text umwandeln: ${fehler && fehler.message ? fehler.message : fehler}` });
    }
  }

  /** Führt `holen` aus; scheitert es, steht die Fehlermeldung an der Stelle des Werts. */
  function versuche(holen) {
    try { return holen(); } catch (fehler) { return { fehler: fehler && fehler.message ? fehler.message : String(fehler) }; }
  }

  /**
   * Ist der Knopf in dieser Ansicht zu sehen? Im Erstellmodus immer. Seiten, die auch Lernende sehen (Schülermodus,
   * Rückblick auf einen Versuch), kann der Editor nicht von der Lehrkraft unterscheiden: Dort erscheint er erst, wenn
   * die Statuszeile fünfmal kurz nacheinander betätigt wurde (`freigeschaltet`). Das ist kein Schutz; der Text enthält
   * dort nur, was die Seite ohnehin zeigen darf (debugAufgabe des jeweiligen Editors).
   */
  function debugKnopfSichtbar({ erstellen, freigeschaltet }) {
    return !!erstellen || !!freigeschaltet;
  }

  /** Wie oft und in wie vielen Millisekunden die Statuszeile betätigt werden muss, damit der Debug-Knopf erscheint. */
  const DEBUG_KLICKS = 5;
  const DEBUG_FENSTER_MS = 3000;

  EditorTeile.debug = { letzteFehler, merkeFehler, schwaerzeSchluessel, debugJson, versuche, debugKnopfSichtbar, DEBUG_KLICKS, DEBUG_FENSTER_MS };
})(typeof window !== 'undefined' ? window : globalThis);
