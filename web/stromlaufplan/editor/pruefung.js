/*
 * Die Prüfung des Plans im Browser, in Scheiben (global PlanPruefung, reine Logik ohne DOM und ohne eigene Uhr, läuft im Browser
 * und in QuickJS): „Lösung prüfen“ startet die Suche des Prüfkerns (PlanPruef.starteBewertung) und rechnet sie in Scheiben, damit
 * die Seite bedienbar bleibt. Uhr und Zeitgeber reicht der Editor herein; deshalb lässt sich der Ablauf ohne Browser prüfen.
 * Wird nach editor/rueckmeldung.js geladen; PlanPruef (kern/plan-pruef.js) muss erst beim Prüfen da sein.
 *
 *   bewertung(aufgabe, schaltung)          die Suche für einen Plan. Was der Kern als `{fehler}` meldet (eine Aufgabe, die sich nicht
 *                                          lesen lässt), ergibt eine fertige Suche mit dem Bericht eines Plans mit Fehlern, der den
 *                                          Satz nennt; jede andere Ausnahme ist ein Programmfehler und geht weiter
 *   antwort(schaltung)                     der Fingerabdruck des Plans als Text, z. B. "[1,12,14,123,456]": das Antwortfeld ans1 der
 *                                          STACK-Frage (die Auswertung dazu rechnet PlanPruef.auswerter); wirft, wenn der Kern den
 *                                          Plan als nicht lesbar meldet
 *   schluessel(schaltung)                  Text, der sich genau ändert, wenn sich ändert, was die Prüfung liest (der
 *                                          Fingerabdruck; Lage und freie Texte zählen nicht)
 *   starte(suche, optionen)                rechnet die erste Scheibe sofort und die weiteren, jede nach einem Aufruf von
 *                                          optionen.plane; gibt den Lauf zurück:
 *     fertig, abgebrochen, bericht         bericht ist null, bis die Suche fertig ist
 *     vergangen()                          Millisekunden seit dem Start
 *     bricheAb()                           beendet den Lauf; beiFertig kommt dann nie
 *   optionen: { jetzt() → Millisekunden, plane(fn) → Funktion, die den Aufruf zurücknimmt, beiFertig(bericht),
 *               erstMs (Länge der ersten Scheibe, Vorgabe 100), scheibeMs (Länge der weiteren, Vorgabe 40) }
 */
(function (global) {
  'use strict';

  const ERST_MS = 100;
  const SCHEIBE_MS = 40;

  function berichtMitFehler(satz) {
    return { gueltig: false, fehler: [satz], punkte: 0, hoechstpunkte: 0, schwingt: false, zustaende: 0, hinweise: [], quellen: [], fehlende: [], ergebnisse: [] };
  }

  function fertigeSuche(bericht) {
    return { fertig: true, laufe: () => true, laufeSchritte: () => true, bericht: bericht };
  }

  function bewertung(aufgabe, schaltung) {
    const suche = global.PlanPruef.starteBewertung(aufgabe, schaltung);
    return suche.fehler === undefined ? suche : fertigeSuche(berichtMitFehler(suche.fehler));
  }

  /** Der Fingerabdruck als Liste oder `{fehler}`, wenn der Kern den Plan nicht lesen kann. */
  const abdruck = (schaltung) => global.PlanPruef.fingerabdruck(schaltung);

  function antwort(schaltung) {
    const a = abdruck(schaltung);
    if (!Array.isArray(a)) throw new Error(a.fehler);
    return JSON.stringify(a);
  }

  function schluessel(schaltung) {
    const a = abdruck(schaltung);
    return Array.isArray(a) ? JSON.stringify(a) : 'ungültig: ' + a.fehler;
  }

  function starte(suche, optionen) {
    const jetzt = optionen.jetzt;
    const beginn = jetzt();
    let zuruecknehmen = null;
    const lauf = {
      fertig: false,
      abgebrochen: false,
      bericht: null,
      vergangen: () => jetzt() - beginn,
      bricheAb() {
        lauf.abgebrochen = true;
        if (zuruecknehmen) zuruecknehmen();
        zuruecknehmen = null;
      },
    };
    const scheibe = (ms) => suche.laufe(jetzt() + ms, jetzt);
    const abschluss = () => {
      lauf.fertig = true;
      lauf.bericht = suche.bericht;
    };
    const weiter = () => {
      zuruecknehmen = null;
      if (lauf.abgebrochen) return;
      if (scheibe(optionen.scheibeMs || SCHEIBE_MS)) {
        abschluss();
        optionen.beiFertig(lauf.bericht);
      } else {
        zuruecknehmen = optionen.plane(weiter);
      }
    };
    if (scheibe(optionen.erstMs || ERST_MS)) abschluss();
    else zuruecknehmen = optionen.plane(weiter);
    return lauf;
  }

  global.PlanPruefung = { bewertung, antwort, schluessel, starte };
})(typeof window !== 'undefined' ? window : globalThis);
