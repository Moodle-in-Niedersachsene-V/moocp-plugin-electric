/*
 * Datei, Zwischenablage und Abgabe im Stromlaufplan-Editor (global PlanDatei): das Menü „Datei“, das Speichern und Laden des
 * Stands der eigenen Lösung. Im Erstellmodus übernimmt editor/erstellen.js den Entwurf (Neu, Öffnen, Speichern, „Fertig – an
 * die KI geben“, Abbrechen).
 * Das Format der Dateien steht in editor/entwurf.js. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut
 * (siehe dort); läuft nur im Browser.
 *
 *   PlanDatei.baue(k)   verdrahtet die Dateiwege (gemeinsam/editor/dateiablauf.js; den Knopf „Datei“ verdrahtet der
 *                       Editor) und gibt zurück:
 *     eintraege()           die Einträge des Menüs „Datei“ im aktuellen Zustand (leer: es gibt kein Menü)
 *     stand()               der Stand der eigenen Lösung { plan_stand, titel, schaltung }
 *     ladeStand(text, name, herkunft)   lädt einen Stand in die eigene Lösung, im Erstellmodus auf die gezeigte Seite;
 *                           gibt { ok, meldung } zurück
 *     leseDatei(datei, beiText, melde)  liest eine gewählte Datei als Text
 *     uebernimmEntwurf(quelle)          Erstellmodus: ersetzt Felder und Pläne, als Rückgängig-Schritt je Seite
 *     veraendert()          Erstellmodus: Gibt es Ungespeichertes? (sonst immer false)
 */
(function (global) {
  'use strict';

  const Entwurf = global.PlanEntwurf;
  const PlanModell = global.PlanModell;
  const EditorTeile = global.EditorTeile;
  if (!Entwurf || !PlanModell || !EditorTeile || !EditorTeile.verdrahteDateiablauf) {
    throw new Error('PlanDatei: PlanEntwurf, PlanModell und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { ablage, verdrahteDateiablauf } = EditorTeile;

  function baue(k) {
    const { optionen, aufgabe, erstellen, ablageUi } = k;
    const stand = () => Entwurf.standErzeugen(aufgabe, k.eigen.modell.schaltung());

    // ---------------- Eigene Lösung ----------------
    const dateiAblauf = verdrahteDateiablauf({
      wurzel: k.wurzel, ablageUi, optionen, mitZwischenablage: k.mitZwischenablage,
      annahme: k.mitExport ? '.json,application/json' : null,
      angezeigteSeite: erstellen,
      name: 'PlanEditor',
      titel: () => aufgabe.titel,
      stand,
      kopie: () => (erstellen ? Entwurf.standErzeugen(aufgabe, k.modell.schaltung()) : stand()),
      lies: (text) => Entwurf.standLesen(text),
      // Im Erstellmodus ist nichts gesperrt: Eine Vorgabe wird nicht verglichen, und die Sperrzeichen eines Stands aus der
      // Aufgabe kommen nicht in den Entwurf.
      pruefe: (schaltung) => {
        const abgelehnt = k.eigen.modell.ladeFehler(schaltung);
        if (abgelehnt) return { fehler: abgelehnt };
        return erstellen ? { schaltung: PlanModell.ohneFesteTeile(schaltung) } : k.eigen.modell.pruefeVorgabe(schaltung);
      },
      lade: (schaltung) => { k.editor.lade(schaltung, erstellen ? k.seite.id : undefined); return ''; },
      lesen: () => k.lesen,
      sim: () => k.sim !== null,
      melde: (text, fehler) => k.zeigeMeldung(text, fehler),
      texte: { kopiereHinweis: 'Kopiere deinen Plan über die Zwischenablage.' },
    });
    const { ladeStand, kopiere: kopiereStand, ladeAusZwischenablage } = dateiAblauf;
    /** Liest eine Datei als Text; `beiText` bekommt ihn. `melde(text, fehler)` sagt, dass es nicht ging (ohne Angabe: die Statuszeile). */
    const leseDatei = (datei, beiText, melde) => EditorTeile.leseDatei(datei, beiText, melde || k.zeigeMeldung);

    // ---------------- Menü ----------------
    function eintraege() {
      if (entwurfMenue) return entwurfMenue.eintraege();
      return ablage.dateiEintraegeLoesung({
        mitExport: k.mitExport, mitZwischenablage: k.mitZwischenablage, lesen: k.lesen, sim: k.sim !== null, speichernMoeglich: optionen.dateiErzeugen !== null,
        titel: { oeffnen: 'Lädt einen gespeicherten Plan in deine Lösung', speichern: 'Speichert deinen Plan als Datei, die du später wieder öffnen kannst' },
        oeffnen: dateiAblauf.waehleDatei, speichern: dateiAblauf.speichere, kopieren: kopiereStand, laden: ladeAusZwischenablage,
      });
    }

    // Entwurf laden, speichern und an die KI geben (editor/erstellen.js); nur im Erstellmodus.
    const entwurfMenue = erstellen ? global.PlanErstellen.datei(k, { leseDatei, kopiereStand, ladeAusZwischenablage }) : null;

    return {
      eintraege, stand, ladeStand, leseDatei,
      uebernimmEntwurf: (quelle) => {
        if (!entwurfMenue) throw new Error('Nur im Erstellmodus.');
        return entwurfMenue.uebernimmEntwurf(quelle);
      },
      veraendert: () => !!entwurfMenue && entwurfMenue.veraendert(),
    };
  }

  global.PlanDatei = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
