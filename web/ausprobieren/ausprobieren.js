/*
 * Die Seite zum Ausprobieren: Eine Lehrkraft arbeitet in der Ansicht der Lernenden, ohne Moodle (docs/adr/0033-ausprobieren-ohne-moodle.md).
 * Sie bekommt vom Plugin (api/entwurf) die Beispielaufgaben, freiwillig eine eigene Aufgabe und die Dateilisten des Editors und
 * meldet ihm, was offen ist (api/stand), damit die KI es lesen kann. Entscheidungen ohne Oberfläche: ausprobier-logik.js.
 *
 * Der Editor läuft in einem eigenen Rahmen, den jede Aufgabe neu bekommt: Ein geladener Kern der LOGO! ließe sich in einer Seite
 * nicht mehr entfernen und böte das Bauteil auch in Aufgaben an, in denen Lernende es nicht haben. Der Rahmen ist ein srcdoc,
 * weil der Server das Einbetten seiner Seiten verbietet (frame-ancestors).
 */
(function () {
  'use strict';

  const Logik = window.AusprobierLogik;
  const el = (id) => document.getElementById(id);
  const web = (pfad) => new URL('../' + pfad, window.location.href);
  const EDITOR = { logik: 'LogoEditor', stromlaufplan: 'PlanEditor' };
  const HOECHSTE_DATEI = 16 * 1024 * 1024;   // eine aus einem Test gespeicherte Seite trägt den ganzen Editor mit
  const ART_NAME = { logik: 'Logikaufgaben (LOGO!)', stromlaufplan: 'Stromlaufplanaufgaben' };

  /** Was die Auswahl anbietet: { herkunft: 'beispiel' | 'eigene' | 'ohne', art, titel, text?, beispiel?, aufgabe?, schaltung?, ausgang?, pruefen, ansicht }; `ausgang` ist die Schaltung (Text), mit der die Lehrkraft begonnen hat. */
  const eintraege = [];
  let dateien = null;
  let offen = null;      // { eintrag, editor, rahmen }
  let wunsch = 0;        // zählt die Wechsel: Ein langsam geladener Rahmen soll keinen neueren verdrängen
  let beendet = false;

  function melde(text, fehler) {
    el('meldung').textContent = text || '';
    el('meldung').classList.toggle('ap-fehler', fehler === true);
    el('meldung').hidden = !text;
  }

  // ---------------- Rahmen des Editors ----------------
  function baueRahmen(name) {
    const attribut = (pfad) => web(pfad).href.replace(/&/g, '&amp;').replace(/"/g, '&quot;');
    const rahmen = document.createElement('iframe');
    rahmen.title = 'Editor';
    rahmen.className = 'ap-laedt';
    rahmen.allowFullscreen = true;
    const fertig = new Promise((weiter) => rahmen.addEventListener('load', weiter, { once: true }));
    rahmen.srcdoc = '<!doctype html><html lang="de"><head><meta charset="utf-8">'
      + dateien[name].stile.map((pfad) => '<link rel="stylesheet" href="' + attribut(pfad) + '">').join('')
      + '<style>html, body { margin: 0; height: 100%; } #editor { height: 100%; }</style></head><body><div id="editor"></div>'
      + dateien[name].skripte.map((pfad) => '<script src="' + attribut(pfad) + '"><\/script>').join('') + '</body></html>';
    el('editor').append(rahmen);
    return fertig.then(() => rahmen);
  }

  /** Der Platz des Editors ist zu sehen, solange einer offen ist oder lädt (ein Editor in einem versteckten Rahmen kennt seine Größe nicht). */
  function zeigePlatz() {
    el('editor').hidden = !offen && !el('editor').querySelector('iframe');
  }

  /** Was jetzt im Editor steht, ist der Anfang: Erst was danach gebaut wird, ginge beim Verlassen verloren. */
  function merkeAusgang() {
    offen.eintrag.ausgang = JSON.stringify(offen.editor.schaltung());
  }

  const gebaut = () => eintraege.some((e) => e.ausgang !== undefined
    && JSON.stringify(offen && offen.eintrag === e ? offen.editor.schaltung() : e.schaltung) !== e.ausgang);

  /** Startet den Editor für `eintrag` und zeigt ihn erst, wenn er steht; `loesung` lädt er dazu. Gibt `false` zurück, wenn inzwischen etwas anderes gewählt wurde. Wirft, wenn etwas scheitert; dann bleibt, was offen war. */
  async function zeige(eintrag, loesung) {
    const meiner = ++wunsch;
    if (offen) offen.eintrag.schaltung = offen.editor.schaltung();
    if (!eintrag.aufgabe) {
      const antwort = await fetch(web('beispiele/' + eintrag.art + '/' + eintrag.beispiel + '.json'));
      if (!antwort.ok) throw new Error('Das Plugin liefert die Aufgabe nicht mehr.');
      eintrag.aufgabe = await antwort.json();
    }
    if (meiner !== wunsch) return false;
    el('editor').hidden = false;
    const rahmen = await baueRahmen(Logik.dateiliste(eintrag.aufgabe));
    let editor;
    try {
      if (meiner !== wunsch) { rahmen.remove(); zeigePlatz(); return false; }
      const fenster = rahmen.contentWindow;
      fenster.addEventListener('focus', meldeNeu);
      const Editor = fenster[EDITOR[eintrag.art]];
      if (!Editor) throw new Error('Das Plugin liefert den Editor nicht mehr.');
      editor = Editor.starte(fenster.document.getElementById('editor'), Logik.fuerEditor(eintrag.aufgabe, eintrag.pruefen), {
        fuellen: true,
        vollbild: Logik.schalter(eintrag.aufgabe, 'vollbild') && eintrag.ansicht !== 'test',
        ...(eintrag.schaltung ? { stand: eintrag.schaltung } : {}),
      });
      if (loesung) {
        const geladen = editor.ladeStand(loesung.text, null, 'aus der gespeicherten Lösung');
        if (!geladen.ok) throw new Error(geladen.meldung);
      }
    } catch (fehler) {
      rahmen.remove();
      zeigePlatz();
      throw fehler;
    }
    schliesse();
    rahmen.classList.remove('ap-laedt');
    offen = { eintrag, editor, rahmen };
    if (eintrag.ausgang === undefined) merkeAusgang();
    zeigeLeiste();
    beobachte();
    return true;
  }

  function schliesse() {
    if (!offen) return;
    offen.editor.beende();
    offen.rahmen.remove();
    offen = null;
  }

  /** Wechselt zu `eintrag`; scheitert es, steht der Grund da und die Auswahl wieder auf dem, was offen ist. */
  async function wechsle(eintrag) {
    melde('');
    try {
      await zeige(eintrag);
    } catch (fehler) {
      zeigeLeiste();
      melde('„' + eintrag.titel + '“ lässt sich nicht öffnen: ' + fehler.message, true);
    }
  }

  // ---------------- Leiste, Text und Auswahl ----------------
  function zeigeLeiste() {
    const eintrag = offen ? offen.eintrag : null;
    const aufgabe = eintrag ? eintrag.aufgabe : null;
    const mitAufgabe = !!eintrag && eintrag.herkunft !== 'ohne';
    el('aufgabe').value = eintrag ? String(eintraege.indexOf(eintrag)) : '';
    el('auswahl').hidden = !!eintrag;
    zeigePlatz();
    el('beginn').hidden = !mitAufgabe;
    el('muster').disabled = !mitAufgabe || !aufgabe.musterloesung;
    el('muster').title = mitAufgabe && !aufgabe.musterloesung ? 'Diese Aufgabe hat keine Musterlösung.' : el('vorgabe').title;
    el('pruefen-feld').hidden = !mitAufgabe || Logik.schalter(aufgabe, 'feedback') || !Logik.hatAnforderungen(aufgabe);
    el('pruefen').checked = !!eintrag && eintrag.pruefen;
    el('ansicht-feld').hidden = !mitAufgabe || !Logik.schalter(aufgabe, 'vollbild');
    el('ansicht').value = (eintrag && eintrag.ansicht) || 'seite';

    const texte = !eintrag ? [] : mitAufgabe ? Logik.absaetze(aufgabe.aufgabentext) : ohneAufgabeText(eintrag);
    if (mitAufgabe && !Logik.hatAnforderungen(aufgabe)) texte.push('(Diese Aufgabe hat noch keine Anforderungen; prüfen lässt sich eine Lösung deshalb nicht.)');
    el('text-feld').replaceChildren(...texte.map(absatz));
    el('text-feld').hidden = texte.length === 0;
  }

  function absatz(text) {
    const p = document.createElement('p');
    p.textContent = text;
    return p;
  }

  function ohneAufgabeText(eintrag) {
    return ['Diese Lösung ist ohne Aufgabe geöffnet: Du kannst sie ansehen, simulieren und weiterbauen, aber eine Bewertung gibt es nicht.'
      + (eintrag.aufgabe.titel ? ' Sie stammt aus der Aufgabe „' + eintrag.aufgabe.titel + '“; ist das eine der Aufgaben oben, wähle sie und öffne die Lösung noch einmal.' : '')
      + (eintrag.art === 'logik' ? ' Welche Eingänge Schalter oder Öffner sind, steht nur in der Aufgabe; hier sind alle Taster (Schließer).' : '')];
  }

  /** Nimmt `eintrag` in die Auswahl auf, unter der Überschrift `gruppe`. */
  function nimmAuf(eintrag, gruppe) {
    const wahl = el('aufgabe');
    let kopf = Array.from(wahl.querySelectorAll('optgroup')).find((g) => g.label === gruppe);
    if (!kopf) {
      kopf = document.createElement('optgroup');
      kopf.label = gruppe;
      wahl.append(kopf);
    }
    kopf.append(new Option(eintrag.titel, String(eintraege.push(eintrag) - 1)));
    return eintrag;
  }

  function baueAuswahl() {
    Object.keys(ART_NAME).forEach((art) => {
      const h = document.createElement('h3');
      h.textContent = ART_NAME[art];
      const karten = document.createElement('div');
      karten.className = 'ap-karten';
      eintraege.filter((e) => e.herkunft === 'beispiel' && e.art === art).forEach((eintrag) => {
        const karte = document.createElement('button');
        karte.type = 'button';
        karte.className = 'ap-karte';
        const titel = document.createElement('strong');
        titel.textContent = eintrag.titel;
        const text = document.createElement('span');
        text.textContent = Logik.absaetze(eintrag.text)[0] || '';
        karte.append(titel, text);
        karte.addEventListener('click', async () => { await wechsle(eintrag); el('aufgabe').focus(); });
        karten.append(karte);
      });
      el('beispiele').append(h, karten);
    });
  }

  // ---------------- Lösung öffnen ----------------
  function zeigeOeffnen(auf) {
    el('oeffnen-feld').hidden = !auf;
    el('oeffnen').setAttribute('aria-expanded', String(auf));
    (auf ? el('text') : el('oeffnen')).focus();
  }

  async function oeffneLoesung(text) {
    const loesung = Logik.leseLoesung(text, window.EditorTeile.abgabe.leseAbgabe);
    if (loesung.fehler) { melde(loesung.fehler, true); return; }
    const fremd = 'Die Lösung gehört nicht zur gewählten Aufgabe und ist deshalb ohne Aufgabe geöffnet. Was du vorher gebaut hast, findest du unter „Aufgabe“ wieder.';
    let grund = '';
    if (offen && offen.eintrag.herkunft !== 'ohne') {
      if (!Logik.passt(offen.eintrag.aufgabe, loesung)) {
        grund = fremd;
      } else if (Logik.andereAnschluesse(offen.eintrag.aufgabe, loesung)) {
        grund = 'Die Lösung hat andere Ein- und Ausgänge als die gewählte Aufgabe und ist deshalb ohne Aufgabe geöffnet. Wahrscheinlich wurde die Aufgabe geändert, nachdem die Lösung entstand. Was du vorher gebaut hast, findest du unter „Aufgabe“ wieder.';
      } else {
        offen.editor.modus('bearbeiten');
        if (offen.editor.ladeStand(loesung.text, null, 'aus der gespeicherten Lösung').ok) { merkeAusgang(); geoeffnet('Die Lösung ist geöffnet. Strg+Z im Editor holt zurück, was vorher da war.'); return; }
        grund = fremd;
      }
    }
    const aufgabe = Logik.ohneAufgabe(loesung);
    const eintrag = { herkunft: 'ohne', art: loesung.art, titel: aufgabe.titel ? 'Lösung zu „' + aufgabe.titel + '“' : 'Lösung ohne Titel', aufgabe, pruefen: false };
    try {
      if (!await zeige(eintrag, loesung)) return;
    } catch (fehler) {
      melde('Die Lösung lässt sich nicht öffnen. ' + fehler.message, true);
      return;
    }
    nimmAuf(eintrag, 'Geöffnete Lösungen');
    zeigeLeiste();
    geoeffnet(grund);
  }

  function geoeffnet(text) {
    el('text').value = '';
    zeigeOeffnen(false);
    melde(text);
  }

  // ---------------- Meldung an das Plugin ----------------
  let nummer = 0;
  let gemeldet = -1;
  let bekannt = '';

  // Bei zwei Tabs oder Fenstern mit derselben Adresse liest die KI das, das die Lehrkraft zuletzt vor sich hatte.
  function meldeNeu() { gemeldet = -1; }

  // Mehr nimmt das Plugin nicht an (EditorDienst). Erreichbar nur über „Öffnen …“ im Editor, das keine Grenze kennt.
  const HOECHST_BYTES = 8 * 1024 * 1024;
  /** Was das Plugin statt eines Stands bekommt, der ihm zu groß ist: Sonst läse die KI weiter den vorigen. */
  const ZU_GROSS = { herkunft: 'zuGross' };

  function stand() {
    if (!offen) return { herkunft: 'keine' };
    const { eintrag, editor } = offen;
    return {
      herkunft: eintrag.herkunft, art: eintrag.art, titel: String(eintrag.aufgabe.titel || ''),
      ...(eintrag.beispiel ? { beispiel: eintrag.beispiel } : {}),
      loesungPruefen: Logik.fuerEditor(eintrag.aufgabe, eintrag.pruefen).anzeige.feedback,
      schaltung: editor.schaltung(),
    };
  }

  function beobachte() {
    const jetzt = stand();
    const text = JSON.stringify(jetzt);
    if (text !== bekannt) { bekannt = text; nummer += 1; }
    return jetzt;
  }

  function trenne() {
    beendet = true;
    el('band').textContent = 'Diese Seite ist beendet: Die KI hat eine neue geöffnet, oder moocp hat sie geschlossen. Was offen ist, kannst du weiter ausprobieren; andere Aufgaben lassen sich nicht mehr laden, und die KI liest nicht mehr mit.';
    el('band').hidden = false;
  }

  /** Meldet jede Sekunde, was sich geändert hat, und merkt, wenn das Plugin die Seite beendet. Ein einzelner Fehlschlag zählt nicht. */
  function ueberwache() {
    const api = (name) => web('api/' + name);
    let fehlgeschlagen = 0;
    let laeuft = false;
    const takt = window.setInterval(async () => {
      if (beendet) { window.clearInterval(takt); return; }
      if (laeuft) return;
      laeuft = true;
      try {
        const jetzt = beobachte();
        const gesendet = nummer;
        let antwort;
        if (gesendet === gemeldet) antwort = await fetch(api('status?nummer=' + nummer));
        else {
          const meldung = (stand) => new Blob([JSON.stringify({ nummer: gesendet, stand })], { type: 'application/json' });
          let inhalt = meldung(jetzt);
          if (inhalt.size > HOECHST_BYTES) {
            melde('Was hier offen ist, ist zu groß, um es an die KI zu geben. Du kannst weiterarbeiten, aber die KI kann es nicht lesen.', true);
            inhalt = meldung(ZU_GROSS);
          }
          antwort = await fetch(api('stand'), { method: 'POST', body: inhalt });
        }
        if (!antwort.ok) throw new Error('Antwort ' + antwort.status);
        const inhalt = await antwort.json();
        fehlgeschlagen = 0;
        if (gesendet !== gemeldet) gemeldet = gesendet;
        else if (inhalt.zustand !== 'offen') trenne();
      } catch (fehler) {
        fehlgeschlagen += 1;
        if (fehlgeschlagen >= 2) trenne();
      } finally {
        laeuft = false;
      }
    }, 1000);
  }

  // ---------------- Start ----------------
  function verdrahte() {
    el('aufgabe').addEventListener('change', () => {
      const wert = el('aufgabe').value;
      if (wert !== '') { wechsle(eintraege[Number(wert)]); return; }
      wunsch += 1;
      if (offen) offen.eintrag.schaltung = offen.editor.schaltung();
      schliesse();
      // Auch ein Rahmen, der noch lädt: Die Übersicht stünde sonst über seinem leeren Platz.
      el('editor').replaceChildren();
      melde('');
      zeigeLeiste();
    });
    const beginneMit = (schaltung) => { if (offen.editor.lade(schaltung)) merkeAusgang(); };
    el('vorgabe').addEventListener('click', () => beginneMit(offen.eintrag.aufgabe.ausgangsstellung || (offen.eintrag.art === 'logik' ? { bloecke: [] } : { bauteile: [], leitungen: [] })));
    el('muster').addEventListener('click', () => beginneMit(offen.eintrag.aufgabe.musterloesung));
    el('pruefen').addEventListener('change', () => { offen.eintrag.pruefen = el('pruefen').checked; wechsle(offen.eintrag); });
    el('ansicht').addEventListener('change', () => { offen.eintrag.ansicht = el('ansicht').value; wechsle(offen.eintrag); });
    el('oeffnen').addEventListener('click', () => zeigeOeffnen(el('oeffnen-feld').hidden));
    el('oeffnen-schliessen').addEventListener('click', () => zeigeOeffnen(false));
    el('oeffnen-feld').addEventListener('keydown', (e) => { if (e.key === 'Escape') zeigeOeffnen(false); });
    el('text-oeffnen').addEventListener('click', () => oeffneLoesung(el('text').value));
    el('datei-waehlen').addEventListener('click', () => el('datei').click());
    el('datei').addEventListener('change', async () => {
      const datei = el('datei').files[0];
      if (!datei) return;
      if (datei.size > HOECHSTE_DATEI) { el('datei').value = ''; melde(Logik.ZU_GROSS, true); return; }
      let text;
      try { text = await datei.text(); } catch (fehler) { melde('Die Datei lässt sich nicht lesen.', true); return; } finally { el('datei').value = ''; }
      await oeffneLoesung(text);
    });
  }

  async function starte() {
    let entwurf;
    try {
      const antwort = await fetch(web('api/entwurf'));
      if (!antwort.ok) throw new Error('Antwort ' + antwort.status);
      nummer = Number(antwort.headers.get('X-Elektro-Nummer')) || 0;
      entwurf = await antwort.json();
    } catch (fehler) {
      melde('Diese Seite ist beendet. Die KI kann eine neue öffnen; dieses Fenster lässt sich schließen.', true);
      el('aufgabe').disabled = true;
      el('oeffnen').disabled = true;
      return;
    }
    dateien = entwurf.dateien;
    el('aufgabe').append(new Option('Übersicht der Beispiele', ''));
    let erste = null;
    if (entwurf.aufgabe) {
      erste = nimmAuf({ herkunft: 'eigene', art: Logik.artVon(entwurf.aufgabe), titel: entwurf.aufgabe.titel || 'Aufgabe ohne Titel', aufgabe: entwurf.aufgabe, pruefen: false }, 'Deine Aufgabe');
    }
    entwurf.beispiele.forEach((b) => {
      const eintrag = nimmAuf({ herkunft: 'beispiel', beispiel: b.name, art: b.art, titel: b.titel, text: b.text, pruefen: false }, 'Beispiele: ' + ART_NAME[b.art]);
      if (b.name === entwurf.beispiel) erste = eintrag;
    });
    baueAuswahl();
    verdrahte();
    if (erste) await wechsle(erste);
    else zeigeLeiste();
    document.addEventListener('visibilitychange', () => { if (!document.hidden) meldeNeu(); });
    window.addEventListener('focus', meldeNeu);
    window.addEventListener('beforeunload', (e) => {
      if (!gebaut()) return;
      e.preventDefault();
      e.returnValue = '';
    });
    ueberwache();
  }

  starte();
})();
