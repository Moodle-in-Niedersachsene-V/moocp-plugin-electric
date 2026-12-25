/*
 * Datei, Zwischenablage und Abgabe im Stromlaufplan-Editor (global PlanDatei): das Menü „Datei“, das Speichern und Laden des
 * Stands der eigenen Lösung. Im Erstellmodus übernimmt editor/erstellen.js den Entwurf (Neu, Öffnen, Speichern, „Fertig – an
 * die KI geben“, Abbrechen).
 * Das Format der Dateien steht in editor/entwurf.js. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut
 * (siehe dort); läuft nur im Browser.
 *
 *   PlanDatei.baue(k)   hängt die Hörer an (den Knopf „Datei“ verdrahtet der Editor) und gibt zurück:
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
  if (!Entwurf || !PlanModell || !EditorTeile || !EditorTeile.ablage) {
    throw new Error('PlanDatei: PlanEntwurf, PlanModell und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { dateiname, ablage } = EditorTeile;
  const fehlerText = (f) => (f && f.message ? f.message : f);

  function baue(k) {
    const { optionen, aufgabe, erstellen, ablageUi } = k;
    const stand = () => Entwurf.standErzeugen(aufgabe, k.eigen.modell.schaltung());

    // ---------------- Eigene Lösung ----------------
    /** Meldet das Ergebnis eines Download-Versuchs an beiDownload. */
    function meldeDownload(ergebnis) {
      if (typeof optionen.beiDownload === 'function') optionen.beiDownload(ergebnis);
    }

    /**
     * Speichert den Stand als Datei (optionen.dateiErzeugen oder JSON) unter dem Namen, den die Person wählt. Meldet das
     * Ergebnis an beiDownload; ein Abbruch ist keines.
     */
    function speichere() {
      const s = stand();
      const d = typeof optionen.dateiErzeugen === 'function'
        ? optionen.dateiErzeugen(s)
        : { name: dateiname(aufgabe.titel, '-loesung.json'), text: JSON.stringify(s, null, 1) + '\n', mime: 'application/json' };
      ablageUi.speichereUnterNamen(d, {
        erstellen: false,
        gespeichert: (name, heruntergeladen) => {
          k.zeigeMeldung('„' + name + (heruntergeladen ? '“ wird heruntergeladen.' : '“ ist gespeichert.'), false);
          meldeDownload({ ok: true, fehler: '' });
        },
        misslungen: (fehler) => {
          k.zeigeMeldung('Das Speichern ist nicht gelungen.', true);
          meldeDownload({ ok: false, fehler: fehlerText(fehler) });
        },
      });
    }

    /**
     * Lädt einen gespeicherten Stand in die eigene Lösung, im Erstellmodus auf die gezeigte Seite. Dort ist nichts gesperrt:
     * Eine Vorgabe wird nicht verglichen, und die Sperrzeichen eines Stands aus der Aufgabe kommen nicht in den Entwurf.
     * Gibt { ok, meldung } zurück.
     */
    function ladeStand(text, name, herkunft) {
      if (k.lesen) return { ok: false, meldung: 'Im Lesemodus lässt sich nichts laden.' };
      if (k.sim) return { ok: false, meldung: 'Während der Simulation lässt sich nichts laden.' };
      const r = Entwurf.standLesen(text);
      if (r.fehler) { k.zeigeMeldung(r.fehler, true); return { ok: false, meldung: r.fehler }; }
      const wer = name ? '„' + name + '“' : 'Der Stand' + (herkunft ? ' ' + herkunft : '');
      const abgelehnt = k.eigen.modell.ladeFehler(r.schaltung);
      if (abgelehnt) {
        const f = wer + ' wurde nicht geladen: ' + abgelehnt;
        k.zeigeMeldung(f, true);
        return { ok: false, meldung: f };
      }
      const vorgabe = erstellen ? { schaltung: PlanModell.ohneFesteTeile(r.schaltung) } : k.eigen.modell.pruefeVorgabe(r.schaltung);
      if (vorgabe.fehler) {
        const f = wer + ' wurde nicht geladen: ' + vorgabe.fehler;
        k.zeigeMeldung(f, true);
        return { ok: false, meldung: f };
      }
      k.editor.lade(vorgabe.schaltung, erstellen ? k.seite.id : undefined);
      const m = wer + ' ist geladen. Strg+Z macht es rückgängig.';
      k.zeigeMeldung(m, false);
      return { ok: true, meldung: m };
    }

    /** Liest eine Datei als Text; `beiText` bekommt ihn. `melde(text, fehler)` sagt, dass es nicht ging (ohne Angabe: die Statuszeile). */
    function leseDatei(datei, beiText, melde) {
      const leser = new global.FileReader();
      leser.onerror = () => (melde || k.zeigeMeldung)('„' + datei.name + '“ konnte nicht gelesen werden.', true);
      leser.onload = () => beiText(String(leser.result));
      leser.readAsText(datei, 'utf-8');
    }

    function waehleDatei() {
      if (k.lesen || k.sim) return;
      ablageUi.waehleDatei(k.dateiWahl, () => {
        k.zeigeMeldung('Die Dateiauswahl lässt sich hier nicht öffnen.' + (k.mitZwischenablage ? ' „Aus Zwischenablage laden“ im Menü „Datei“ nimmt den gespeicherten Stand an.' : ''), true);
      });
    }

    function kopiereStand() {
      const kopie = erstellen ? Entwurf.standErzeugen(aufgabe, k.modell.schaltung()) : stand();
      ablageUi.kopiereText(JSON.stringify(kopie), 'In Zwischenablage kopieren', () => k.zeigeMeldung('In die Zwischenablage kopiert.', false));
    }

    function ladeAusZwischenablage() {
      if (k.lesen || k.sim) return;
      ablageUi.oeffneEinfuegeDialog((text) => ladeStand(text, null, 'aus der Zwischenablage'), erstellen);
    }

    // ---------------- Menü ----------------
    function eintraege() {
      if (entwurfMenue) return entwurfMenue.eintraege();
      return ablage.dateiEintraegeLoesung({
        mitExport: k.mitExport, mitZwischenablage: k.mitZwischenablage, lesen: k.lesen, sim: k.sim !== null, speichernMoeglich: optionen.dateiErzeugen !== null,
        titel: { oeffnen: 'Lädt einen gespeicherten Plan in deine Lösung', speichern: 'Speichert deinen Plan als Datei, die du später wieder öffnen kannst' },
        oeffnen: waehleDatei, speichern: speichere, kopieren: kopiereStand, laden: ladeAusZwischenablage,
      });
    }

    // ---------------- Hörer ----------------
    if (k.mitExport) {
      ablageUi.beobachteVerstoss((ereignis) => {
        k.zeigeMeldung('Speichern ist in diesem Browser hier nicht möglich.' + (k.mitZwischenablage ? ' Kopiere deinen Plan über die Zwischenablage.' : ''), true);
        meldeDownload({ ok: false, fehler: 'Verstoß gegen die Inhaltsrichtlinie: ' + ereignis.blockedURI });
      });
      k.dateiWahl.addEventListener('change', () => {
        const datei = k.dateiWahl.files && k.dateiWahl.files[0];
        k.dateiWahl.value = '';
        if (datei) leseDatei(datei, (text) => ladeStand(text, datei.name));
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
