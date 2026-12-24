/*
 * Datei, Zwischenablage und Abgabe im Stromlaufplan-Editor (global PlanDatei): das Menü „Datei“, das Speichern und Laden des
 * Stands der eigenen Lösung und im Erstellmodus der Entwurf (Neu, Öffnen, Speichern, „Fertig – an die KI geben“, Abbrechen).
 * Das Format der Dateien steht in editor/entwurf.js. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut
 * (siehe dort); läuft nur im Browser.
 *
 *   PlanDatei.baue(k)   hängt die Hörer an und gibt zurück:
 *     eintraege()           die Einträge des Menüs „Datei“ im aktuellen Zustand (leer: es gibt kein Menü)
 *     stand()               der Stand der eigenen Lösung { plan_stand, titel, schaltung }
 *     ladeStand(text, name, herkunft)   lädt einen Stand in die eigene Lösung, im Erstellmodus auf die gezeigte Seite;
 *                           gibt { ok, meldung } zurück
 *     leseDatei(datei, beiText, melde)  liest eine gewählte Datei als Text
 *     uebernimmEntwurf(quelle)          Erstellmodus: ersetzt Felder und Pläne, als Rückgängig-Schritt je Seite
 *     veraendert()          Erstellmodus: Gibt es Ungespeichertes?
 */
(function (global) {
  'use strict';

  const Entwurf = global.PlanEntwurf;
  const PlanModell = global.PlanModell;
  const Bib = global.PlanBibliothek;
  const EditorTeile = global.EditorTeile;
  if (!Entwurf || !PlanModell || !Bib || !EditorTeile || !EditorTeile.ablage) {
    throw new Error('PlanDatei: PlanEntwurf, PlanModell, PlanBibliothek und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { dateiname, formatiereJson, ablage } = EditorTeile;
  const fehlerText = (f) => (f && f.message ? f.message : f);

  function baue(k) {
    const { optionen, aufgabe, erstellen, ablageUi, entwurf } = k;
    // Der Entwurf zum Zeitpunkt des letzten Speicherns oder Ladens; verglichen damit gilt er als verändert.
    let basis = erstellen ? entwurf.schluessel() : '';
    let anKiLaeuft = false;
    const veraendert = () => erstellen && entwurf.schluessel() !== basis;
    const stand = () => Entwurf.standErzeugen(aufgabe, k.eigen.modell.schaltung());

    /** Führt `tu` aus; gibt es Ungespeichertes, fragt vorher ein Fenster. */
    function frageWennVeraendert(tu) {
      if (!veraendert()) { tu(); return; }
      k.dialoge.frage('Ungespeicherte Änderungen', 'Die Änderungen seit dem letzten Speichern gehen verloren, wenn du jetzt weitermachst.', 'Verwerfen und weitermachen', tu);
    }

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

    // ---------------- Entwurf (Erstellmodus) ----------------
    function uebernimmEntwurf(quelle) {
      if (!erstellen) throw new Error('Nur im Erstellmodus.');
      const r = entwurf.uebernimm(quelle);
      k.auswahl.leere();
      k.kopf.zeige();
      k.geaendert();
      return r;
    }

    /** „Neu“ und „Öffnen“: lädt `quelle` als neuen Stand, der als gespeichert gilt. */
    function neustart(quelle, meldung) {
      try {
        uebernimmEntwurf(quelle);
      } catch (fehler) {
        // Der Entwurf meldet eine Quelle, die er nicht lesen kann, als EntwurfFehler; alles andere ist ein Programmfehler.
        if (!(fehler instanceof Entwurf.EntwurfFehler)) throw fehler;
        k.zeigeMeldung('Nicht geladen: ' + fehlerText(fehler), true);
        return;
      }
      basis = entwurf.schluessel();
      // Der zuletzt gewählte Dateiname gehört zur vorigen Aufgabe.
      ablageUi.vergissDateiname();
      k.passeEin();
      k.zeigeMeldung(meldung, false);
    }

    // Die Frage nach Ungespeichertem kommt erst, wenn die Datei gewählt ist: Wer die Auswahl abbricht, wird nie gefragt, und gefragt wird nur einmal.
    function leseEntwurf(datei) {
      leseDatei(datei, (text) => {
        let quelle;
        try { quelle = JSON.parse(text); } catch (fehler) { k.zeigeMeldung('„' + datei.name + '“ ist keine gültige JSON-Datei.', true); return; }
        if (!Bib.istObjekt(quelle)) { k.zeigeMeldung('„' + datei.name + '“ enthält keine Aufgabe.', true); return; }
        frageWennVeraendert(() => neustart(quelle, '„' + datei.name + '“ ist geladen. Strg+Z nimmt die Pläne je Seite zurück; Titel, Texte und Einstellungen im Kopf ändert es nicht.'));
      });
    }

    function gibAnKi() {
      if (!k.anKi || anKiLaeuft) return;
      // Stand und Schlüssel werden vor dem Aufruf genommen: Was während der Übergabe geändert wird, gilt danach als ungespeichert.
      const quelle = entwurf.exportiere();
      const schluessel = entwurf.schluessel();
      anKiLaeuft = true;
      k.zeigeMeldung('Der Entwurf wird an die KI gegeben …', false);
      aktualisiereFertig();
      Promise.resolve().then(() => optionen.beiFertig(quelle)).then(
        () => { basis = schluessel; k.zeigeMeldung('Der Entwurf ist bei der KI. Sag ihr im Chat Bescheid.', false); },
        (fehler) => k.zeigeMeldung('Der Entwurf konnte nicht an die KI gegeben werden: ' + fehlerText(fehler) + ' Er bleibt hier erhalten; versuche es noch einmal.', true),
      ).then(() => { anKiLaeuft = false; aktualisiereFertig(); k.aktualisiereAnzeige(); });
    }

    /** Während der Übergabe sind der Knopf und der Menüeintrag „Fertig“ gesperrt: ein zweiter Klick gäbe den Entwurf doppelt ab. */
    function aktualisiereFertig() {
      if (k.knoepfe.fertig) k.knoepfe.fertig.disabled = anKiLaeuft;
    }

    function schreibeEntwurf() {
      // Stand und Schlüssel gehören zusammen: Was während des Speicherdialogs geändert wird, gilt als ungespeichert.
      const schluessel = entwurf.schluessel();
      const datei = { name: dateiname(entwurf.titel), text: formatiereJson(entwurf.exportiere()) + '\n', mime: 'application/json' };
      ablageUi.speichereUnterNamen(datei, {
        erstellen: true,
        gespeichert: (name, heruntergeladen) => {
          basis = schluessel;
          k.zeigeMeldung('Gespeichert als ' + name + (heruntergeladen ? ' im Download-Ordner.' : '.'), false);
        },
        misslungen: () => k.zeigeMeldung('Das Speichern ist nicht gelungen.', true),
      });
    }

    function brecheAb() {
      const tu = () => Promise.resolve().then(() => optionen.beiAbbruch()).catch((f) => k.zeigeMeldung('Das Abbrechen ist nicht gelungen: ' + fehlerText(f), true));
      if (!veraendert()) { tu(); return; }
      k.dialoge.frage('Abbrechen', 'Die Änderungen gehen verloren, und die KI bekommt keinen Entwurf.', 'Verwerfen und abbrechen', tu);
    }

    // ---------------- Menü ----------------
    function eintraege() {
      if (erstellen) {
        return [
          { text: 'Neu', titel: 'Eine leere Aufgabe beginnen', tu: () => frageWennVeraendert(() => neustart({}, 'Neue, leere Aufgabe.')) },
          { text: 'Öffnen …', kuerzel: 'Strg+O', titel: 'Einen Entwurf (*.entwurf.json) oder eine aufgabe.json öffnen', tu: () => k.entwurfWahl.click() },
          { trenner: true },
          k.anKi
            ? { text: 'Fertig – an die KI geben', kuerzel: 'Strg+S', titel: 'Gibt den Entwurf an die KI', aus: anKiLaeuft, grund: 'Der Entwurf wird gerade an die KI gegeben.', tu: gibAnKi }
            : { text: 'Speichern', kuerzel: 'Strg+S', titel: 'Speichert den Entwurf als Datei *.entwurf.json', tu: schreibeEntwurf },
          { trenner: true },
          ...ablage.dateiEintraegeZwischenablage({ angezeigteSeite: true, sim: k.sim !== null, kopieren: kopiereStand, laden: ladeAusZwischenablage }),
        ];
      }
      return ablage.dateiEintraegeLoesung({
        mitExport: k.mitExport, mitZwischenablage: k.mitZwischenablage, lesen: k.lesen, sim: k.sim !== null, speichernMoeglich: optionen.dateiErzeugen !== null,
        titel: { oeffnen: 'Lädt einen gespeicherten Plan in deine Lösung', speichern: 'Speichert deinen Plan als Datei, die du später wieder öffnen kannst' },
        oeffnen: waehleDatei, speichern: speichere, kopieren: kopiereStand, laden: ladeAusZwischenablage,
      });
    }

    function oeffneMenue() {
      const liste = eintraege();
      if (k.dialoge.offen || !liste.length) return;
      k.oeffneMenue(null, liste, k.dateiKnopf);
    }
    const offenAmKnopf = () => k.menues.offen && k.menues.offen.anker === k.dateiKnopf;
    k.dateiKnopf.addEventListener('click', () => { if (offenAmKnopf()) k.schliesseMenue(true); else oeffneMenue(); });
    k.dateiKnopf.addEventListener('keydown', (ev) => {
      if (ev.key === 'ArrowDown') { ev.preventDefault(); if (!offenAmKnopf()) oeffneMenue(); }
    });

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
    if (erstellen) {
      k.entwurfWahl.addEventListener('change', () => {
        const datei = k.entwurfWahl.files && k.entwurfWahl.files[0];
        k.entwurfWahl.value = '';
        if (datei) leseEntwurf(datei);
      });
      if (k.knoepfe.abbrechen) k.knoepfe.abbrechen.addEventListener('click', brecheAb);
      if (k.knoepfe.fertig) k.knoepfe.fertig.addEventListener('click', gibAnKi);
      if (optionen.warnungBeimVerlassen === true) {
        const vorVerlassen = (e) => {
          if (!veraendert()) return undefined;
          e.preventDefault();
          e.returnValue = '';
          return '';
        };
        global.addEventListener('beforeunload', vorVerlassen);
        k.aufraeumer.push(() => global.removeEventListener('beforeunload', vorVerlassen));
      }
    }

    return { eintraege, stand, ladeStand, leseDatei, uebernimmEntwurf, veraendert };
  }

  global.PlanDatei = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
