/*
 * Abgeben aus dem Editor in der Moodle-Aktivität Aufgabe (global EditorTeile.abgabe). Die einzige Stelle, die mit der
 * Moodle-Seite spricht, und nur über die Nachrichten des Abgabebausteins von moocp (dort docs/plugins/abgabe-aus-elementen.md):
 * anmelden, Stand senden, Änderungen melden, Stand empfangen. moocp und lib/core/moodle/element_regeln.dart erkennen die
 * drei gesendeten Nachrichten am Wortlaut; wer ihn ändert, ändert ihn dort mit.
 * Entscheidung: docs/adr/0026-abgabe-ueber-den-abgabebaustein.md.
 *
 * Die Datei steht nur im Element für eine Aufgabe (nach den gemeinsamen Editor-Dateien, vor dem Editor) und in den
 * Erstellseiten, die einen abgegebenen Stand aus der Zwischenablage lesen. STACK-Fragen und andere Elemente tragen sie
 * nicht. Deshalb hängt sie sich von außen an den Editor, über seine Optionen und seine Schnittstelle: Die Editoren wissen
 * nichts von der Abgabe.
 *
 *   starte(Editor, kasten, aufgabe, optionen)   startet LogoEditor oder PlanEditor im Behälter und verbindet ihn mit der
 *                       Abgabe: Knopf „Abgeben“ rechts in der Werkzeugleiste und ein Band über der Statuszeile. Ohne
 *                       Antwort der Seite bleibt beides verborgen. Gibt die Schnittstelle des Editors zurück.
 *   leseAbgabe(text)    der Stand aus einem kopierten Online-Text: { text }, { fehler } oder null, wenn der Text keine Marke hat
 *   Abgabe              der Ablauf ohne Oberfläche (Test: test/gemeinsam/abgabe_test.dart)
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  if (!EditorTeile || !EditorTeile.dom || !EditorTeile.leiste || !EditorTeile.AblageOberflaeche) {
    throw new Error('EditorTeile.abgabe: Die gemeinsamen Editor-Dateien (gemeinsam/editor/) müssen vorher geladen sein.');
  }
  const { h } = EditorTeile.dom;

  const VERSION = 1;
  const ANMELDUNGEN = 10;
  const ABSTAND_MS = 500;
  const MAX_BYTES = 65536;

  // ==================================================================
  // Form der Abgabe: MOOCP-STAND:1:<CRC-32 des Base64-Textes>:<Base64 des Stands in UTF-8>
  // ==================================================================
  const BASE64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

  function pruefsumme(text) {
    let crc = -1;
    for (let i = 0; i < text.length; i++) {
      crc ^= text.charCodeAt(i);
      for (let k = 0; k < 8; k++) crc = (crc >>> 1) ^ (crc & 1 ? 0xEDB88320 : 0);
    }
    return ('0000000' + ((crc ^ -1) >>> 0).toString(16)).slice(-8);
  }

  /** Base64 als Text in UTF-8; null, wenn die Bytes kein gültiges UTF-8 sind (decodeURIComponent prüft es). */
  function ausBase64(base64) {
    let kodiert = '';
    let puffer = 0;
    let bits = 0;
    for (const zeichen of base64.replace(/=+$/, '')) {
      puffer = (puffer << 6) | BASE64.indexOf(zeichen);
      bits += 6;
      if (bits >= 8) {
        bits -= 8;
        kodiert += '%' + ('0' + ((puffer >> bits) & 255).toString(16)).slice(-2);
        puffer &= (1 << bits) - 1;
      }
    }
    try { return decodeURIComponent(kodiert); } catch (fehler) { return null; }
  }

  const bytes = (text) => encodeURIComponent(text).replace(/%../g, 'x').length;

  /**
   * Moodle zeigt in der Übersicht der Abgaben neben dem vollen Text einen gekürzten: Eine beschädigte Marke zählt deshalb nur,
   * wenn es keine unbeschädigte gibt. Zwei verschiedene Stände werden abgewiesen, sonst sähe die Lehrkraft den falschen.
   */
  function leseAbgabe(text) {
    const marken = String(text).match(/MOOCP-STAND:\S*/g);
    if (!marken) return null;
    const staende = new Set();
    let fremd = false;
    marken.forEach((marke) => {
      const teile = /^MOOCP-STAND:(\d+):([0-9a-f]{8}):([A-Za-z0-9+/]+={0,2})/.exec(marke);
      if (!teile) return;
      if (teile[1] !== '1') { fremd = true; return; }
      const stand = pruefsumme(teile[3]) === teile[2] ? ausBase64(teile[3]) : null;
      if (stand) staende.add(stand);
    });
    if (staende.size === 1) return { text: Array.from(staende)[0] };
    if (staende.size) return { fehler: 'Im eingefügten Text stehen mehrere Abgaben. Kopiere nur eine.' };
    if (fremd) return { fehler: 'Diese Abgabe hat eine Form, die dieser Editor nicht kennt.' };
    return { fehler: 'Der Stand aus der Abgabe ist beschädigt oder nicht ganz kopiert. Kopiere ihn noch einmal, von „MOOCP-STAND“ bis zum Ende.' };
  }

  /** „Aus Zwischenablage laden“ nimmt auch den Text einer Abgabe; alles andere geht unverändert an den Editor. */
  class AblageMitAbgabe extends EditorTeile.AblageOberflaeche {
    oeffneEinfuegeDialog(lade, angezeigteSeite) {
      super.oeffneEinfuegeDialog((text) => {
        const abgabe = leseAbgabe(text);
        if (abgabe && abgabe.fehler) return { ok: false, meldung: abgabe.fehler };
        return lade(abgabe ? abgabe.text : text);
      }, angezeigteSeite);
    }
  }
  EditorTeile.AblageOberflaeche = AblageMitAbgabe;

  // ==================================================================
  // Ablauf
  // ==================================================================
  const HINWEIS = 'Seit dem letzten Abgeben hast du etwas geändert. Drücke noch einmal „Abgeben“, damit es mitkommt, und speichere dann mit dem Knopf von Moodle.';
  const UEBERGEBEN = 'Deine Lösung ist an die Moodle-Seite übergeben. Gespeichert ist sie erst, wenn du dort den Knopf von Moodle drückst.';
  const NICHT_GELADEN = 'Du hattest schon angefangen, deshalb ist deine gespeicherte Lösung nicht geladen. Lade die Seite neu, wenn du sie haben willst.';
  const ERSETZT = ' „Abgeben“ ersetzt sie durch deine jetzige.';

  /**
   * Was wann geschieht, ohne Oberfläche. `anschluss` ist die Verbindung nach außen: melde(), sende(text) und
   * meldeOffen(offen) schicken die drei Nachrichten, warte(tu, ms) ist eine Frist, stand() der Stand als Objekt, lade(text) lädt
   * einen Stand ({ ok, meldung }), beschaeftigt() sagt, ob gerade etwas gezogen wird, zeige(knopf, art, text) zeichnet Knopf und
   * Band ('' heißt kein Band),
   * aufheben ist der Satz, wie sich eine Lösung ohne Abgabe aufheben lässt.
   *
   * Unberührt ist der Editor, bis die Person den Plan ändert, etwas eintippt oder gerade zieht. Ansehen, Zoom und
   * Simulation berühren ihn nicht; einmal berührt bleibt er es, auch nach „Rückgängig“.
   */
  class Abgabe {
    constructor(anschluss) {
      this.anschluss = anschluss;
      this.beantwortet = false;
      this.beruehrt = false;
      this.abgebbar = false;
      this.laedt = false;
      this.problem = '';
      // Der Stand als Text, der zuletzt aus der Abgabe kam oder an sie ging; null: keiner.
      this.abgegeben = null;
      this.ebenUebergeben = false;
      // Ohne Stand aus oder an die Abgabe ist beim Verlassen nur verloren, was vom Anfang abweicht.
      this.anfang = this.standText();
      // Ob die Seite zuletzt offene Änderungen kennt.
      this.offen = false;
    }

    /** Meldet das Element an, bis die Seite antwortet: Ihr Skript kann später fertig sein als der Rahmen. */
    melde() {
      let versuche = 0;
      const versuch = () => {
        if (this.beantwortet || versuche === ANMELDUNGEN) return;
        versuche += 1;
        this.anschluss.melde();
        this.anschluss.warte(versuch, ABSTAND_MS);
      };
      versuch();
    }

    /** Eine Nachricht der Seite. Nur die erste bringt einen Stand; spätere ändern höchstens, ob sich abgeben lässt. */
    empfange(nachricht) {
      if (!nachricht || nachricht.moocpSubmission !== VERSION || nachricht.type !== 'load') return;
      const erste = !this.beantwortet;
      this.beantwortet = true;
      this.abgebbar = nachricht.canSubmit === true;
      if (erste && typeof nachricht.state === 'string' && nachricht.state !== '') this.stelleWiederHer(nachricht.state);
      this.zeige();
    }

    stelleWiederHer(text) {
      if (this.beruehrt || this.anschluss.beschaeftigt()) {
        this.problem = NICHT_GELADEN + (this.abgebbar ? ERSETZT : '');
        return;
      }
      this.laedt = true;
      let ergebnis;
      try { ergebnis = this.anschluss.lade(text); } finally { this.laedt = false; }
      // Verglichen wird mit dem Stand, wie der Editor ihn schreibt, nicht mit dem empfangenen Text: Der kann anders formatiert sein.
      if (ergebnis.ok) this.abgegeben = this.standText();
      else this.problem = 'Deine gespeicherte Lösung lässt sich hier nicht laden: ' + ergebnis.meldung + ' Sie bleibt in deiner Abgabe, bis du neu abgibst.';
    }

    standText() { return JSON.stringify(this.anschluss.stand()); }

    beruehre() { this.beruehrt = true; }

    geaendert() {
      if (this.laedt) return;
      this.beruehre();
      this.ebenUebergeben = false;
      this.zeige();
    }

    /** Läuft ganz im Klick auf „Abgeben“: Die Seite nimmt einen Stand nur unmittelbar danach an. */
    gibAb() {
      const stand = this.standText();
      if (bytes(stand) > MAX_BYTES) {
        this.problem = 'Deine Lösung ist zu groß für das Abgabefeld und wurde nicht übergeben. Lösche, was du nicht brauchst, und drücke noch einmal „Abgeben“.' + this.anschluss.aufheben;
      } else {
        this.anschluss.sende(stand);
        this.abgegeben = stand;
        this.problem = '';
        this.ebenUebergeben = true;
        // Die Rückfrage nimmt der Baustein selbst zurück, und nur, wenn er den Stand annimmt; ein `open: false` von hier
        // nähme sie auch dann, wenn er ihn abweist. Danach wird jede Änderung wieder gemeldet.
        this.offen = false;
      }
      this.zeige();
    }

    /**
     * Sagt der Seite, ob Änderungen noch nicht abgegeben sind, damit der Browser vor dem Verlassen nachfragt: nur beim Wechsel
     * und nur, solange sich abgeben lässt. Der abgeschottete Rahmen kann selbst nicht nachfragen.
     */
    meldeAenderungen() {
      if (!this.abgebbar) return;
      const offen = this.standText() !== (this.abgegeben === null ? this.anfang : this.abgegeben);
      if (offen === this.offen) return;
      this.offen = offen;
      this.anschluss.meldeOffen(offen);
    }

    zeige() {
      this.meldeAenderungen();
      const zeige = (art, text) => this.anschluss.zeige(this.abgebbar, art, text);
      if (this.problem) zeige('fehler', this.problem);
      else if (!this.abgebbar || this.abgegeben === null) zeige('', '');
      else if (this.standText() !== this.abgegeben) zeige('hinweis', HINWEIS);
      else if (this.ebenUebergeben) zeige('uebergeben', UEBERGEBEN);
      else zeige('', '');
    }
  }

  // ==================================================================
  // Verbindung mit Editor und Seite
  // ==================================================================
  function aufhebenSatz(anzeige) {
    const wege = [];
    if (anzeige.export === true) wege.push('„Speichern“');
    if (anzeige.zwischenablage === true) wege.push('„In Zwischenablage kopieren“');
    return wege.length ? ' Aufheben kannst du sie im Menü „Datei“ mit ' + wege.join(' oder ') + '.' : '';
  }

  function starte(Editor, kasten, aufgabe, optionen) {
    let abgabe = null;
    const editor = Editor.starte(kasten, aufgabe, Object.assign({}, optionen, { beiAenderung: () => { if (abgabe) abgabe.geaendert(); } }));
    const knopf = h('button', {
      type: 'button', class: 'le-knopf le-knopf-ok le-knopf-abgeben', hidden: true, text: 'Abgeben',
      title: 'Trägt deine Lösung in deine Abgabe ein. Gespeichert wird sie danach mit dem Knopf von Moodle.',
    });
    const band = EditorTeile.leiste.seitenband('le-abgabeband', { role: 'status', hidden: true });
    kasten.querySelector('.le-werkzeugleiste').append(knopf);
    // Unten statt unter der Werkzeugleiste: Erscheint es nach einer Änderung, bleibt die Zeichnung stehen, wo sie ist.
    kasten.querySelector('.le-statusleiste').before(band);

    abgabe = new Abgabe({
      melde: () => { parent.postMessage({ moocpSubmission: 1, type: 'register' }, '*'); },
      sende: (stand) => { parent.postMessage({ moocpSubmission: 1, type: 'submit', state: stand }, '*'); },
      meldeOffen: (offen) => { parent.postMessage({ moocpSubmission: 1, type: 'changes', open: offen }, '*'); },
      warte: (tu, ms) => global.setTimeout(tu, ms),
      stand: () => editor.stand(),
      lade: (text) => {
        if (editor.modus() === 'simulation') editor.modus('bearbeiten');
        return editor.ladeStand(text, null, 'aus deiner Abgabe');
      },
      beschaeftigt: () => editor.zieht(),
      zeige: (sichtbar, art, text) => {
        knopf.hidden = !sichtbar;
        band.hidden = !text;
        band.className = 'le-seitenband le-abgabeband' + (art ? ' le-abgabeband-' + art : '');
        if (band.textContent !== text) band.textContent = text;
      },
      aufheben: aufhebenSatz(aufgabe.anzeige || {}),
    });

    const beiNachricht = (e) => { if (e.source === parent) abgabe.empfange(e.data); };
    const beiEingabe = () => abgabe.beruehre();
    knopf.addEventListener('click', () => abgabe.gibAb());
    kasten.addEventListener('input', beiEingabe, true);
    global.addEventListener('message', beiNachricht);
    const beende = editor.beende;
    editor.beende = () => {
      global.removeEventListener('message', beiNachricht);
      kasten.removeEventListener('input', beiEingabe, true);
      beende();
    };
    abgabe.melde();
    return editor;
  }

  EditorTeile.abgabe = { starte, leseAbgabe, Abgabe, pruefsumme, bytes, MAX_BYTES };
})(typeof window !== 'undefined' ? window : globalThis);
