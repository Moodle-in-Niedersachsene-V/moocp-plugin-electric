/*
 * Das Standnummer-Protokoll der lokalen Erstellseiten (global EditorTeile.erstellseite): Die Seite holt den Entwurf vom
 * Plugin (api/entwurf) und nach dem Neuladen den Stand davor (api/weiter), meldet den Stand der Lehrkraft laufend (api/stand), gibt den fertigen Stand (api/fertig) oder den
 * Abbruch (api/abbrechen) zurück und holt Änderungen der KI über api/status ab. Welcher Editor läuft, weiß die Seite: Sie gibt
 * die Fabrik `erstelle(behaelter, entwurf, optionen)` mit, die ihn startet und seine Schnittstelle zurückgibt
 * (`entwurf()`, `veraendert()`, `zieht()`, `meldung(text, fehler)`, `uebernimmEntwurf(entwurf)`, `beende()`, Option `beiStart`).
 *
 * Diese Datei steht bewusst nicht in gemeinsameEditorDateien (lib/core/web/gemeinsame_quellen.dart): Diese Liste wird in
 * Fragen und Elemente eingebettet, diese Datei dagegen darf nur eine lokale Seite laden, die mit dem Editor-Server des
 * Plugins spricht (fetch gegen api/...). Sie unterliegt deshalb nicht der Wortliste für eingebettete Dateien. Der Server
 * liefert alles unter web/ aus, auch diese Datei. Die Adresse der Seite trägt den Schlüssel des Plugins im Pfad; die relativen
 * Adressen der Schnittstelle (../../api/...) setzen voraus, dass die Seite zwei Ordner unter web/ liegt.
 *
 * Seitenglue: window.logoEditor zeigt auf den aktuellen Editor; der Editorcode selbst liest es nie.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

  /**
   * Startet die Erstellseite. Die Seite braucht die Elemente `#fehler` (Meldung beim Startfehler) und `#band` (Hinweis, wenn
   * die Sitzung zu Ende ist). `behaelter` ist das Element für den Editor, `editorOptionen` die Optionen des Editors für den
   * Erstellmodus (Modus, Einführung, Warnung beim Verlassen); `startMeldung`, `beiStart`, `beiFertig` und `beiAbbruch` setzt das Protokoll.
   */
  function starte(parameter) {
    const { behaelter, erstelle, editorOptionen } = parameter;
    // Erstellmodus starten. Der Entwurf kommt vom Plugin (api/entwurf), der fertige Stand geht dorthin zurück
    // (api/fertig), ebenso der Abbruch (api/abbrechen). Der Stand der Lehrkraft geht laufend an api/stand, Änderungen der KI kommen über api/status. Die Adresse trägt den Schlüssel des Plugins im Pfad
    // (/<Schlüssel>/logik/editor/erstellen.html); relative Adressen übernehmen ihn.
    // Neu und Öffnen startet der Editor selbst neu; window.logoEditor zeigt immer auf den aktuellen Editor.
    const fehler = document.getElementById('fehler');
    const band = document.getElementById('band');
    const api = (name) => new URL('../../api/' + name, window.location.href);
    let beendetMeldung = '';   // gesetzt, sobald die Sitzung nicht mehr offen ist

    function zeigeEnde(titel, text) {
      beendetMeldung = titel;   // hält auch die Überwachung an
      if (window.logoEditor) window.logoEditor.beende();
      const kasten = document.createElement('div');
      kasten.className = 'seite-ende';
      kasten.setAttribute('role', 'status');
      const h = document.createElement('h1');
      h.textContent = titel;
      const p = document.createElement('p');
      p.textContent = text;
      kasten.append(h, p);
      document.body.replaceChildren(kasten);
    }

    // Die Sitzung ist ohne Stand zu Ende (neuer Aufruf, Abbruch durch die KI, Plugin beendet): Der Editor bleibt
    // sichtbar, damit nichts verschwindet, was die Lehrkraft gebaut hat; es kommt aber nichts mehr bei der KI an.
    function sitzungEnde(text) {
      if (beendetMeldung) return;
      beendetMeldung = text;
      band.textContent = text;
      band.hidden = false;
    }

    async function sende(name, inhalt) {
      if (beendetMeldung) throw new Error(beendetMeldung);
      let antwort;
      try {
        antwort = await fetch(api(name), { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(inhalt === undefined ? null : inhalt) });
      } catch (f) {
        throw new Error('Das Plugin ist nicht erreichbar.');
      }
      if (antwort.status === 410) {
        sitzungEnde('Dieser Editor ist beendet: Die KI hat ihn beendet oder einen neuen geöffnet. Was du hier machst, kommt nicht mehr bei der KI an. Das Fenster lässt sich schließen.');
        throw new Error(beendetMeldung);
      }
      if (!antwort.ok) {
        const grund = antwort.status === 400 ? await antwort.text() : '';
        throw new Error(grund || 'Das Plugin hat die Anfrage abgelehnt (' + antwort.status + ').');
      }
    }

    // Standnummer: zählt jede Änderung der Lehrkraft am Entwurf (auch Neu und Öffnen). Die KI nennt sie bei einer
    // Änderung; stimmt sie nicht mehr, hat die Lehrkraft inzwischen etwas geändert, und die Änderung wird nicht übernommen.
    // Die Seite zählt, nicht das Plugin: Nur sie weiß, was in der Sekunde seit der letzten Meldung geschah.
    // Wo sie beginnt, sagt das Plugin mit dem Entwurf: Nach F5 oder in einem zweiten Tab bekäme sonst ein anderer Stand dieselbe Nummer.
    let nummer = 0;
    let bekannt = null;          // Stand (Text) bei der letzten Zählung; null, bis der Editor läuft
    let gemeldet = -1;           // Nummer, die das Plugin zuletzt bekommen hat
    let behandelteId = 0;        // letzte Änderung der KI, die schon bearbeitet wurde (das Plugin bietet sie bis zur Antwort an)
    let wartendeKi = null;       // Änderung der KI, die auf das Ende eines Ziehens wartet
    let wartetakt = null;

    const standText = () => JSON.stringify(window.logoEditor.entwurf());

    function beobachte() {
      if (!window.logoEditor) return;
      const text = standText();
      if (bekannt === null) bekannt = text;
      else if (text !== bekannt) { bekannt = text; nummer += 1; }
    }

    // Meldet Stand und Nummer, bei einer Änderung der KI mit der Antwort darauf (quittung: {id, ergebnis, grund?}).
    async function meldeStand(quittung) {
      const gesendet = nummer;
      const inhalt = { nummer: gesendet, stand: window.logoEditor.entwurf() };
      if (quittung) inhalt.quittung = quittung;
      await sende('stand', inhalt);
      gemeldet = Math.max(gemeldet, gesendet);
    }

    // Übernimmt die Änderung der KI in den Editor. Sie gilt als Änderung der Seite, nicht der Lehrkraft: Die Nummer
    // zählt einen Schritt weiter, und die neue Nummer geht mit der Antwort an das Plugin und damit an die KI.
    async function uebernimm(aenderung, antwort) {
      const ed = window.logoEditor;
      beobachte();
      if (aenderung.basis !== nummer) {
        // Die Lehrkraft hat zwischen Ankunft und Übernahme (Ziehen) etwas geändert.
        ed.meldung('Eine Änderung der KI wurde nicht übernommen, weil du gleichzeitig etwas geändert hast. Die KI liest den Stand neu.', false);
        if (antwort) await meldeStand({ id: aenderung.id, ergebnis: 'veraltet' });
        return;
      }
      try {
        ed.uebernimmEntwurf(aenderung.entwurf);
      } catch (f) {
        ed.meldung('Eine Änderung der KI ließ sich nicht übernehmen: ' + f.message, true);
        // Ohne Antwort wartete die KI auf eine Bestätigung, die nie kommt, und bekäme die falsche Ursache genannt.
        if (antwort) await meldeStand({ id: aenderung.id, ergebnis: 'abgelehnt', grund: String(f.message) });
        return;
      }
      const nach = standText();
      if (nach !== bekannt) nummer += 1;
      bekannt = nach;
      await meldeStand(antwort ? { id: aenderung.id, ergebnis: 'uebernommen' } : undefined);
    }

    async function behandleAenderung(aenderung) {
      behandelteId = aenderung.id;
      beobachte();
      if (aenderung.basis !== nummer) { await meldeStand({ id: aenderung.id, ergebnis: 'veraltet' }); return; }
      if (window.logoEditor.zieht()) {
        // Nicht mitten im Ziehen: danach übernehmen. Das Plugin erfährt, dass die Änderung angekommen ist.
        wartendeKi = aenderung;
        wartetakt = window.setInterval(function () {
          if (beendetMeldung || !window.logoEditor) { window.clearInterval(wartetakt); return; }
          if (window.logoEditor.zieht()) return;
          window.clearInterval(wartetakt);
          const a = wartendeKi;
          wartendeKi = null;
          uebernimm(a, false).catch(function () { /* der nächste Takt meldet den Stand erneut */ });
        }, 200);
        await meldeStand({ id: aenderung.id, ergebnis: 'aufgeschoben' });
        return;
      }
      await uebernimm(aenderung, true);
    }

    // Fragt jede Sekunde das Plugin: meldet den Stand, wenn die Lehrkraft etwas geändert hat, und holt eine Änderung
    // der KI ab. Ein einzelner Fehlschlag zählt nicht, zwei in Folge schon.
    function ueberwache() {
      let fehlgeschlagen = 0;
      let laeuft = false;
      const takt = window.setInterval(async function () {
        if (beendetMeldung) { window.clearInterval(takt); return; }
        if (laeuft) return;
        laeuft = true;
        try {
          beobachte();
          if (nummer !== gemeldet) await meldeStand();
          const antwort = await fetch(api('status?nummer=' + nummer));
          const status = antwort.ok ? await antwort.json() : { zustand: 'beendet' };
          fehlgeschlagen = 0;
          if (status.zustand === 'ersetzt') sitzungEnde('Dieser Editor ist beendet: Die KI hat einen neuen Editor geöffnet. Was du hier machst, kommt nicht mehr bei der KI an. Das Fenster lässt sich schließen.');
          else if (status.zustand === 'geschlossen') sitzungEnde('Dieser Editor ist beendet: Das Plugin hat ihn beendet oder läuft nicht mehr (etwa weil moocp endet oder das Instanzprofil abgemeldet wurde). Was du hier machst, kommt nicht mehr bei der KI an. Das Fenster lässt sich schließen.');
          else if (status.zustand === 'fertig' || status.zustand === 'abgebrochen') sitzungEnde('Dieser Editor ist beendet: „Fertig“ oder „Abbrechen“ wurde schon gedrückt. Das Fenster lässt sich schließen.');
          else if (status.zustand !== 'offen') sitzungEnde('Dieser Editor ist beendet: Die KI hat ihn beendet. Was du hier machst, kommt nicht mehr bei der KI an. Das Fenster lässt sich schließen.');
          else if (status.aenderung && status.aenderung.id !== behandelteId) await behandleAenderung(status.aenderung);
        } catch (f) {
          fehlgeschlagen += 1;
          if (fehlgeschlagen >= 2) sitzungEnde('Dieser Editor ist beendet: Das Plugin hat ihn beendet oder läuft nicht mehr (etwa weil moocp endet oder das Instanzprofil abgemeldet wurde). Was du hier machst, kommt nicht mehr bei der KI an. Das Fenster lässt sich schließen.');
        } finally {
          laeuft = false;
        }
      }, 1000);
    }

    // Setzt nach F5, Absturz oder in einem zweiten Tab fort, was dem Plugin zuletzt gemeldet war. Als Änderung am ursprünglichen
    // Entwurf, nicht an seiner Stelle: So gilt die Arbeit weiter als ungespeichert (Neu, Abbrechen und Verlassen fragen nach), und
    // Strg+Z führt je Seite zum Anfang zurück.
    function setzeFort(stand) {
      const ed = window.logoEditor;
      ed.uebernimmEntwurf(stand);
      bekannt = standText();
      ed.meldung(ed.veraendert() ? 'Dein letzter Stand ist wieder da. Strg+Z führt je Seite zurück zu der Zeichnung, mit der der Editor geöffnet wurde.' : 'Der Editor ist neu geladen.', false);
    }

    // Die erste Nummer dieser Seite, für die nächste in diesem Tab: Bei zwei Tabs bekommt so jeder nach F5 oder Absturz seine eigene
    // Arbeit wieder. In sessionStorage, weil history.state in manchen Browsern (Edge) keinen Absturz übersteht; mit dem Pfad, damit
    // eine neue Sitzung im selben Tab sie nicht erbt. Ohne den Speicher macht die Seite mit dem Stand weiter, der gerade gilt.
    const merkname = 'elektro-nummer:' + window.location.pathname;
    function vorigeNummer() {
      try { return window.sessionStorage.getItem(merkname); } catch (f) { return null; }
    }
    function merkeNummer() {
      try { window.sessionStorage.setItem(merkname, String(nummer)); } catch (f) { /* gesperrt oder voll: siehe oben */ }
    }

    async function start() {
      let entwurf = null;
      let stand = null;
      try {
        const vorher = vorigeNummer();
        const antwort = await fetch(api('entwurf' + (vorher === null ? '' : '?nummer=' + encodeURIComponent(vorher))));
        if (antwort.status === 410) { zeigeEnde('Dieser Editor ist beendet', 'Die KI hat ihn beendet oder einen neuen geöffnet, oder moocp hat ihn geschlossen. Das Fenster lässt sich schließen.'); return; }
        if (!antwort.ok) throw new Error('Antwort ' + antwort.status);
        nummer = Number(antwort.headers.get('X-Elektro-Nummer')) || 0;
        entwurf = await antwort.json();
        const vorige = await fetch(api('weiter?nummer=' + nummer));
        if (!vorige.ok) throw new Error('Antwort ' + vorige.status);
        stand = await vorige.json();
        merkeNummer();
      } catch (f) {
        zeigeEnde('Der Editor ist nicht erreichbar', 'Das Plugin hat den Editor beendet oder läuft nicht mehr (etwa weil moocp endet oder das Instanzprofil abgemeldet wurde). Das Fenster lässt sich schließen; die KI kann einen neuen Editor öffnen.');
        return;
      }
      entwurf = entwurf && typeof entwurf === 'object' ? entwurf : null;
      try {
        erstelle(behaelter, entwurf || {}, Object.assign({}, editorOptionen, stand ? { einfuehrung: false } : {}, {
          startMeldung: entwurf ? 'Entwurf der KI geladen.' : '',
          beiStart: function (editor) { window.logoEditor = editor; if (bekannt === null) bekannt = standText(); },
          beiFertig: async function (stand) {
            await sende('fertig', stand);
            zeigeEnde('Fertig – der Entwurf ist bei der KI', 'Die KI holt ihn erst ab, wenn du es ihr sagst: Wechsle jetzt in den Chat und schreib ihr, dass du fertig bist. Dieses Fenster kannst du schließen.');
          },
          beiAbbruch: async function () {
            await sende('abbrechen');
            zeigeEnde('Abgebrochen', 'Die KI hat keinen Entwurf bekommen. Du kannst dieses Fenster jetzt schließen.');
          },
        }));
      } catch (f) {
        behaelter.textContent = '';
        fehler.textContent = 'Der Editor konnte nicht gestartet werden: ' + f.message;
        fehler.hidden = false;
        return;
      }
      if (stand) {
        try {
          setzeFort(stand);
        } catch (f) {
          // Nichts melden: Der Entwurf, den der Editor jetzt zeigt, verdrängte sonst die Arbeit, die das Plugin noch hat.
          zeigeEnde('Dein letzter Stand lässt sich hier nicht wieder öffnen', 'Er ist nicht verloren: Schreib der KI, dass sie ihn lesen und den Editor damit neu öffnen soll. Dieses Fenster kannst du schließen. (Grund: ' + f.message + ')');
          return;
        }
      }
      // Bei zwei Tabs oder Fenstern mit derselben Adresse liest die KI das, das die Lehrkraft zuletzt vor sich hatte.
      const meldeNeu = function () { gemeldet = -1; };
      document.addEventListener('visibilitychange', function () { if (!document.hidden) meldeNeu(); });
      window.addEventListener('focus', meldeNeu);
      ueberwache();
    }

    start();
  }

  EditorTeile.erstellseite = { starte };
})(window);
