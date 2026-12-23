/*
 * Die Debug-Informationen, die beide Editoren gleich machen (global EditorTeile.debug): das Fehlerprotokoll der Seite,
 * das Zusammensetzen des Texts aus Abschnitten, die Liste der erlaubten Felder, der Knopf mit dem Kopieren und das
 * Freischalten über die Statuszeile. Welche Abschnitte und Felder es gibt, sagt jeder Editor selbst. Der Fehler-Hörer
 * ist seitenweit und wird nur einmal angelegt: Laden zwei Editor-Dateien oder zwei Fragen dieselbe Datei in dieselbe
 * Seite, teilen sie sich das Protokoll des ersten Ladens. Wird nach grund.js geladen;
 * den Knopf baut es erst beim Aufruf mit dom.js (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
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
   * Nimmt Schlüssel aus dem Text: Das Plugin trägt seinen Schlüssel als erstes Segment im Pfad jeder Seite, jedes Skripts und
   * jedes Aufrufs (/<Schlüssel>/logik/…, /stromlaufplan/…, /gemeinsam/…, /api/…), und Adressen können Schlüssel als
   * Parameter tragen.
   */
  function schwaerzeSchluessel(text) {
    return text
      .replace(/\/[^\/\s"'<>?#\\]+(\/(?:logik|stromlaufplan|gemeinsam|api)\/)/g, '/<Schlüssel>$1')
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
   * Der Text der Debug-Informationen: die Zeilen `kopf`, dann je Abschnitt eine Überschrift und JSON. `abschnitte` ist eine
   * Liste [Name, Funktion]; scheitert eine Funktion, steht ihre Fehlermeldung im Abschnitt, und die übrigen bleiben.
   */
  function debugText(kopf, abschnitte) {
    const teile = kopf.slice();
    for (const [name, holen] of abschnitte) {
      teile.push('', `## ${name}`, debugJson(versuche(holen)));
    }
    return schwaerzeSchluessel(teile.join('\n')) + '\n';
  }

  /**
   * Die Aufgabe im Text der Debug-Informationen auf Seiten für Lernende: Mit dem Schalter „Musterlösung“ ganz, sonst nur
   * die Felder in `erlaubt`; was fehlt, nennt ein Vermerk. Eine Liste der erlaubten Felder statt der verbotenen, damit
   * ein unbekanntes Feld nicht hineingerät und der Editor in der STACK-Frage die Namen verborgener Felder nicht mitbringt.
   */
  function nurErlaubte(aufgabe, erlaubt) {
    if ((aufgabe.anzeige || {}).musterloesung === true) return aufgabe;
    const ergebnis = {};
    const fehlt = [];
    for (const k of Object.keys(aufgabe)) {
      if (erlaubt.includes(k)) ergebnis[k] = aufgabe[k];
      else fehlt.push(k);
    }
    if (fehlt.length) ergebnis.ausgelassen = `Nur mit dem Schalter „Musterlösung“ steht hier die ganze Aufgabe (ausgelassen: ${fehlt.join(', ')}).`;
    return ergebnis;
  }

  /** Was der Abschnitt „Allgemein“ über Zeit, Browser und Seite sagt; `version` ist die Option des Editors. */
  function umgebung(version) {
    const ort = global.location;
    return {
      zeitpunkt: new Date().toISOString(),
      browser: global.navigator ? global.navigator.userAgent : null,
      adresse: ort ? `${ort.pathname}${ort.search}` : null,
      version: version || null,
    };
  }

  /**
   * Ist der Knopf in dieser Ansicht zu sehen? Im Erstellmodus immer. Seiten, die auch Lernende sehen (Schülermodus,
   * Rückblick auf einen Versuch), kann der Editor nicht von der Lehrkraft unterscheiden: Dort erscheint er erst, wenn
   * die Statuszeile fünfmal kurz nacheinander betätigt wurde (`freigeschaltet`). Das ist kein Schutz; der Text enthält
   * dort nur, was die Seite ohnehin zeigen darf (nurErlaubte).
   */
  function debugKnopfSichtbar({ erstellen, freigeschaltet }) {
    return !!erstellen || !!freigeschaltet;
  }

  /** Wie oft und in wie vielen Millisekunden die Statuszeile betätigt werden muss, damit der Debug-Knopf erscheint. */
  const DEBUG_KLICKS = 5;
  const DEBUG_FENSTER_MS = 3000;

  const KNOPF_TITEL = 'Debug-Informationen kopieren';

  /** Der Knopf rechts in der Statuszeile; sichtbar macht ihn der Editor nach debugKnopfSichtbar. */
  function baueKnopf() {
    return EditorTeile.dom.h('button', {
      type: 'button', class: 'le-knopf le-debugknopf', hidden: true, text: KNOPF_TITEL,
      title: 'Kopiert den ganzen Stand des Werkzeugs (Aufgabe, Schaltung, Bewertung, Simulation) als Text, zum Einfügen in ein Gespräch mit der KI, wenn etwas seltsam läuft',
    });
  }

  /**
   * Hängt an den Knopf das Kopieren (`ablageUi` ist die AblageOberflaeche des Editors, `text()` liefert den Text,
   * `melde(satz)` zeigt einen Satz in der Statuszeile) und außerhalb des Erstellmodus an die Statuszeile das Freischalten:
   * DEBUG_KLICKS Klicks, oder mit Fokus Enter oder Leertaste, in DEBUG_FENSTER_MS Millisekunden rufen `freischalten()` einmal.
   */
  function verdrahteKnopf({ knopf, statusZeile, erstellen, ablageUi, text, melde, freischalten }) {
    const beschriftung = knopf.textContent;
    let timer = null;
    function kopiert() {
      knopf.textContent = 'Kopiert ✓';
      melde('Debug-Informationen in die Zwischenablage kopiert: In das Gespräch mit der KI einfügen.');
      global.clearTimeout(timer);
      timer = global.setTimeout(() => { knopf.textContent = beschriftung; }, 2500);
    }
    knopf.addEventListener('click', () => ablageUi.kopiereText(text(), KNOPF_TITEL, kopiert));
    if (erstellen) return;
    let frei = false;
    let druecke = [];
    function betaetigt() {
      if (frei) return;
      const jetzt = Date.now();
      druecke = druecke.filter((t) => jetzt - t < DEBUG_FENSTER_MS).concat(jetzt);
      if (druecke.length < DEBUG_KLICKS) return;
      frei = true;
      freischalten();
    }
    statusZeile.addEventListener('click', betaetigt);
    statusZeile.addEventListener('keydown', (e) => {
      if (e.key !== 'Enter' && e.key !== ' ') return;
      e.preventDefault();
      betaetigt();
    });
  }

  EditorTeile.debug = {
    letzteFehler, merkeFehler, schwaerzeSchluessel, debugJson, versuche, debugText, nurErlaubte, umgebung,
    debugKnopfSichtbar, baueKnopf, verdrahteKnopf, DEBUG_KLICKS, DEBUG_FENSTER_MS,
  };
})(typeof window !== 'undefined' ? window : globalThis);
