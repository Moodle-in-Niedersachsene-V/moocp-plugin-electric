/*
 * Speichern, Öffnen und Zwischenablage eines Stands in einem Editor (global EditorTeile.verdrahteDateiablauf und
 * EditorTeile.leseDatei), auf dem Oberflächenteil der Ablage (ablage.js). Der Ablauf und seine Meldungen stehen hier; was
 * ein Stand ist, wie er gelesen und geprüft wird und was das Laden ändert, gibt der Editor mit.
 * Wird nach ablage.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h } = EditorTeile.dom;
  const { dateiname, ablage } = EditorTeile;

  /** Liest `datei` als UTF-8-Text; `beiText` bekommt ihn, `melde(text, fehler)` sagt, dass es nicht ging. */
  function leseDatei(datei, beiText, melde) {
    const leser = new global.FileReader();
    leser.onerror = () => melde('„' + datei.name + '“ konnte nicht gelesen werden.', true);
    leser.onload = () => beiText(String(leser.result));
    leser.readAsText(datei, 'utf-8');
  }

  /**
   * Die Dateiwege einer Editor-Instanz.
   *   wurzel, ablageUi   Wurzel des Editors und seine AblageOberflaeche
   *   optionen           die Optionen des Editors; genutzt werden dateiErzeugen(stand) und beiDownload(ergebnis)
   *   annahme            accept der Dateiauswahl; null: ohne Speichern und Öffnen als Datei
   *   mitZwischenablage  Gibt es die Einträge der Zwischenablage? Danach richten sich die Hinweise.
   *   angezeigteSeite    Gelten die Einträge der gezeigten Seite (Erstellmodus) statt der eigenen Lösung?
   *   name               Name des Editors für die Konsole
   *   titel()            Titel der Aufgabe, aus dem der Dateiname entsteht
   *   stand()            der Stand der eigenen Lösung, der gespeichert wird
   *   kopie()            der Stand, der in die Zwischenablage kommt
   *   lies(text)         liest einen Stand: { schaltung, zusatz } oder { fehler }
   *   pruefe(schaltung)  darf sie geladen werden (auch: gesperrte Teile)? { schaltung } oder { fehler }
   *   lade(schaltung, zusatz)  lädt sie und gibt den Zusatz zur Erfolgsmeldung zurück (auch leer)
   *   lesen(), sim()     Lesemodus und Simulation sperren Öffnen und Laden
   *   melde(text, fehler)  die Meldung des Editors
   *   texte              { kopiereHinweis }: der Hinweis auf die Zwischenablage, wenn Speichern gesperrt ist
   * Zurück kommen speichere(), waehleDatei(), kopiere(), ladeAusZwischenablage() und ladeStand(text, name, herkunft), das
   * { ok, meldung } zurückgibt; `name` ist der Dateiname, `herkunft` sonst ein Satzteil wie „aus der Zwischenablage“.
   */
  function verdrahteDateiablauf(o) {
    const { ablageUi, optionen, melde, mitZwischenablage } = o;

    function meldeDownload(ergebnis) {
      if (typeof optionen.beiDownload !== 'function') return;
      try { optionen.beiDownload(ergebnis); } catch (fehler) { console.error(o.name + ': beiDownload', fehler); }
    }

    /**
     * Speichert den Stand als Datei (optionen.dateiErzeugen, sonst JSON) unter dem Namen, den die Person wählt. Meldet das
     * Ergebnis an beiDownload; ein Abbruch ist keines.
     */
    function speichere() {
      const misslungen = (fehler) => {
        melde('Das Speichern ist nicht gelungen.', true);
        meldeDownload({ ok: false, fehler: fehler && fehler.message ? fehler.message : String(fehler) });
      };
      let datei;
      try {
        const stand = o.stand();
        datei = typeof optionen.dateiErzeugen === 'function'
          ? optionen.dateiErzeugen(stand)
          : { name: dateiname(o.titel(), '-loesung.json'), text: JSON.stringify(stand, null, 1) + '\n', mime: 'application/json' };
      } catch (fehler) { misslungen(fehler); return; }
      ablageUi.speichereUnterNamen(datei, {
        erstellen: false,
        gespeichert: (name, heruntergeladen) => {
          melde('„' + name + (heruntergeladen ? '“ wird heruntergeladen.' : '“ ist gespeichert.'), false);
          meldeDownload({ ok: true, fehler: '' });
        },
        misslungen,
      });
    }

    function ladeStand(text, name, herkunft) {
      if (o.lesen()) return { ok: false, meldung: 'Im Lesemodus lässt sich nichts laden.' };
      if (o.sim()) return { ok: false, meldung: 'Während der Simulation lässt sich nichts laden.' };
      const gelesen = o.lies(text);
      if (gelesen.fehler) { melde(gelesen.fehler, true); return { ok: false, meldung: gelesen.fehler }; }
      const wer = name ? '„' + name + '“' : 'Der Stand' + (herkunft ? ' ' + herkunft : '');
      const geprueft = o.pruefe(gelesen.schaltung);
      if (geprueft.fehler) {
        const f = wer + ' wurde nicht geladen: ' + geprueft.fehler;
        melde(f, true);
        return { ok: false, meldung: f };
      }
      const dazu = o.lade(geprueft.schaltung, gelesen.zusatz);
      const m = wer + ' ist geladen.' + (dazu || '') + ' Strg+Z macht es rückgängig.';
      melde(m, false);
      return { ok: true, meldung: m };
    }

    const wahl = o.annahme ? h('input', { type: 'file', accept: o.annahme, hidden: true, 'aria-hidden': 'true', tabindex: '-1' }) : null;

    function waehleDatei() {
      if (!wahl || o.lesen() || o.sim()) return;
      ablageUi.waehleDatei(wahl, () => {
        melde('Die Dateiauswahl lässt sich hier nicht öffnen.' + (mitZwischenablage ? ' „Aus Zwischenablage laden“ im Menü „Datei“ nimmt den gespeicherten Stand an.' : ''), true);
      });
    }

    function kopiere() {
      ablageUi.kopiereText(ablage.standAlsText(o.kopie()), 'In Zwischenablage kopieren', () => melde('In die Zwischenablage kopiert.', false));
    }

    /**
     * Immer das Fenster mit dem Feld für Strg+V: clipboard.readText ist im Moodle-Rahmen in Chrome und Edge gesperrt und
     * öffnet in Firefox ein zusätzliches Menü „Einfügen“; ein Weg für alle ist einfacher.
     */
    function ladeAusZwischenablage() {
      if (o.lesen() || o.sim()) return;
      ablageUi.oeffneEinfuegeDialog((text) => ladeStand(text, null, 'aus der Zwischenablage'), o.angezeigteSeite);
    }

    if (wahl) {
      o.wurzel.append(wahl);
      wahl.addEventListener('change', () => {
        const datei = wahl.files && wahl.files[0];
        wahl.value = ''; // dieselbe Datei darf noch einmal gewählt werden
        if (datei) leseDatei(datei, (text) => ladeStand(text, datei.name), melde);
      });
      ablageUi.beobachteVerstoss((ereignis) => {
        melde('Speichern ist in diesem Browser hier nicht möglich.' + (mitZwischenablage ? ' ' + o.texte.kopiereHinweis : ''), true);
        meldeDownload({ ok: false, fehler: 'Verstoß gegen die Inhaltsrichtlinie: ' + ereignis.blockedURI });
      });
    }

    return { speichere, ladeStand, waehleDatei, kopiere, ladeAusZwischenablage };
  }

  EditorTeile.leseDatei = leseDatei;
  EditorTeile.verdrahteDateiablauf = verdrahteDateiablauf;
})(typeof window !== 'undefined' ? window : globalThis);
