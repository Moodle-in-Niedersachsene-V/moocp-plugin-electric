/*
 * Der Stand eines Stromlaufplans als Datei und die Grundlagen der Seiten (global PlanEntwurf, reine Logik ohne DOM, läuft
 * im Browser und in QuickJS). Wird nach editor/modell.js geladen. Der Entwurf der Lehrkraft (PlanEntwurf.Entwurf) kommt
 * mit editor/erstellen.js dazu.
 *
 *   leererPlan()                   die leere Schaltung { bauteile: [], leitungen: [] }
 *   neuesModell(aufgabe)           ein PlanModell für eine Seite (mit der Sperre der Vorgabe, wenn die Aufgabe sie verlangt)
 *   standErzeugen(aufgabe, s)      der Stand der eigenen Lösung für Datei und Zwischenablage { plan_stand, titel, schaltung }
 *   standLesen(text)               liest einen Stand (JSON) oder eine bloße Schaltung; { schaltung } oder { fehler }
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const PlanModell = global.PlanModell;
  if (!EditorTeile || !EditorTeile.Seiten || !PlanModell) {
    throw new Error('PlanEntwurf: EditorTeile.Seiten (gemeinsam/editor/seiten.js) und PlanModell müssen vorher geladen sein.');
  }
  const { klon } = EditorTeile;
  const istObjekt = global.PlanBibliothek.istObjekt;

  function leererPlan() {
    return { bauteile: [], leitungen: [] };
  }

  // Das Modell liest `vorgabe_gesperrt` der Aufgabe; die Aufgabe eines Entwurfs hat das Feld nie, die Lehrkraft darf alles ändern.
  const neuesModell = (aufgabe) => new PlanModell(aufgabe || {});

  /** Der Stand der eigenen Lösung für Datei und Zwischenablage. */
  function standErzeugen(aufgabe, schaltung) {
    return { plan_stand: 1, titel: aufgabe && typeof aufgabe.titel === 'string' ? aufgabe.titel : '', schaltung: klon(schaltung) };
  }

  /** Liest einen Stand (JSON) oder eine bloße Schaltung; gibt { schaltung } oder { fehler } zurück. */
  function standLesen(text) {
    let wert;
    try {
      wert = JSON.parse(String(text));
    } catch (fehler) {
      return { fehler: 'Das ist keine Datei mit einem Stromlaufplan (kein gültiges JSON).' };
    }
    const schaltung = istObjekt(wert) ? (wert.plan_stand !== undefined ? wert.schaltung : Array.isArray(wert.bauteile) ? wert : null) : null;
    if (!istObjekt(schaltung)) return { fehler: 'Die Datei enthält keinen Stromlaufplan.' };
    return { schaltung: schaltung };
  }

  global.PlanEntwurf = { leererPlan, neuesModell, standErzeugen, standLesen };
})(typeof window !== 'undefined' ? window : globalThis);
