/*
 * Der Kopf der Aufgabe im Erstellmodus des Stromlaufplan-Editors (global PlanAufgabenkopf): Titel, Aufgabentext, die Schalter für
 * Lernende, die Sperre der Vorgabe, die Stufen der Beschriftung und die Texte der Betriebsmittel. Wie im Kopf des Logikeditors steht der Kopf über der
 * Werkzeugleiste, und jede Eingabe gilt sofort für den Entwurf. Wird von editor/editor.js geladen und mit dem Kontext des Editors
 * gebaut (siehe dort); läuft nur im Browser.
 *
 *   PlanAufgabenkopf.baue(k)   gibt zurück:
 *     rahmen     der Kopf
 *     zeige()    schreibt den Stand des Entwurfs in die Felder (nach einer Änderung der KI oder nach „Öffnen“ und „Neu“)
 *     aktualisiere()  folgt den Plänen: Den Schalter „Zeitfunktionen“ gibt es, sobald die Aufgabe eine LOGO! anbietet, und
 *                er sagt, warum er sich nicht ausschalten lässt
 *
 * Die Betriebsmittel (Kennzeichen und Art) legt die KI mit der Lehrkraft fest; hier trägt die Lehrkraft ihren Text ein, mit dem
 * Lernende sie in der Aufgabe wiederfinden, und wählt, welche anderen Arten ebenso richtig sind (nur die, die PlanPruef neben der
 * geforderten zulässt, etwa bei Schutzorganen).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile;
  const Bib = global.PlanBibliothek;
  const Beschriftung = global.PlanBeschriftung;
  const PlanSim = global.PlanSim;
  if (!EditorTeile || !EditorTeile.dom || !Bib || !PlanSim || !Beschriftung) {
    throw new Error('PlanAufgabenkopf: EditorTeile.dom, PlanBibliothek, PlanSim und PlanBeschriftung müssen vorher geladen sein.');
  }
  const { h } = EditorTeile.dom;

  /** Die Schalter für Lernende: Feld im Entwurf, Beschriftung (so heißt der Knopf oder Eintrag, den er freigibt) und Erklärung. */
  const SCHALTER = [
    ['feedback', 'Lösung prüfen',
      'Lernende bekommen den Knopf „Lösung prüfen“. Er zeigt, welche Anforderungen ihr Plan erfüllt und wo es fehlt. Für Übungen an, für bewertete Tests meist aus.'],
    ['musterloesung', 'Musterlösung',
      'Lernende bekommen den Knopf „Musterlösung“ und schalten damit zwischen ihrem Plan und der Musterlösung um. Für bewertete Tests aus.'],
    ['export', 'Speichern und Öffnen',
      'Lernende bekommen im Menü „Datei“ die Einträge „Speichern“ und „Öffnen …“: Sie speichern ihren Plan als Datei und arbeiten später daran weiter. Für bewertete Tests aus.'],
    ['zwischenablage', 'Zwischenablage',
      'Lernende bekommen im Menü „Datei“ die Einträge „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“. So sichern sie ihren Stand auch dort, wo Speichern als Datei nicht geht.'],
  ];

  const ZEIT_ERKLAERUNG = 'Das Programm der LOGO! bekommt die Bausteine mit Zeit: Verzögerungen, Schaltuhren, Impulsgeber und weitere. Die Simulation des Plans zeigt dann eine Uhr zum Stellen. Ausschalten geht, solange keiner dieser Bausteine in einem Programm liegt.';

  const ARTEN_ERKLAERUNG = 'Zeichnen Lernende unter diesem Kennzeichen eines der angekreuzten Geräte, gilt es als ebenso richtig und gibt volle Punkte. '
    + 'Ohne Häkchen fehlt es; nur ein Schutzorgan, das vor demselben schützt wie das genannte, gilt trotzdem als vorhanden und kostet einen Punkt (Formregel „Geforderte Geräte“). Lernende erfahren es nur, wenn es im Aufgabentext steht.';

  const SPERRE_ERKLAERUNG = 'Lernende können die Bauteile und Leitungen der Vorgabe nicht verschieben, drehen, löschen oder umbeschriften; sie schließen nur neue Leitungen daran an. '
    + 'Zeilen der Zuordnungsliste, die in der Vorgabe stehen, können sie nicht löschen und nur dort ausfüllen, wo du ein Feld leer gelassen hast; eigene Zeilen können sie dazuschreiben. '
    + 'Geladene Stände, die die Vorgabe verändern, lehnt der Editor ab. Die Bewertung liest die Sperre nie. Hier im Erstellmodus bleibt alles änderbar.';

  /** Die Gruppen der Beschriftung mit den Namen, die Lernende kennen, und den Wörtern der Stufen. */
  const GRUPPEN = [
    ['kennzeichen', 'Kennzeichen', 'Wie Lernende die Betriebsmittelkennzeichen (Q1, S2 …) setzen: frei eintippen, aus einer Auswahlliste wählen oder vom Editor vorschlagen lassen. Im Erstellmodus siehst du die Auswahlliste.'],
    ['anschluesse', 'Anschlüsse', 'Wie Lernende die Anschlussbezeichnungen (A1, 13-14 …) setzen: in ein Bild des Symbols eintippen oder vom Editor vergeben lassen. Im Erstellmodus siehst du die Felder, schon ausgefüllt.'],
    ['strompfade', 'Strompfade', 'Ob der Editor die Strompfadnummern an die Strompfade selbst schreibt oder Lernende sie von Hand eintragen.'],
  ];
  const STUFENNAME = { automatisch: 'automatisch', auswahlliste: 'Auswahlliste', freitext: 'Freitext', von_hand: 'von Hand' };

  function baue(k) {
    const entwurf = k.entwurf;
    const fid = (name) => 'sp-ek-' + k.kennung + '-' + name;
    const feldMit = (beschriftung, element, name, klasse) =>
      h('div', { class: 'sp-ek-feld' + (klasse ? ' ' + klasse : '') }, h('label', { for: fid(name), text: beschriftung }), element);
    // Die Erklärung erscheint beim Zeigen auf „?“ oder mit Tab darauf; ein title-Tooltip erschiene mit der Tastatur nicht.
    const info = (erklaerung) => h('span', { class: 'sp-ek-info', tabindex: '0', 'data-tipp': erklaerung, text: '?' });

    const titel = h('input', { class: 'le-feld', id: fid('titel'), type: 'text', maxlength: '120', autocomplete: 'off', placeholder: 'z. B. Motor mit Selbsthaltung' });
    const text = h('textarea', {
      class: 'le-feld sp-ek-text', id: fid('text'), rows: '2',
      placeholder: 'Was soll die Anlage tun? Bedienung, Sicherheit, Besonderheiten – so, dass die KI daraus Anforderungen ableiten kann.',
    });
    const textMehr = h('button', { type: 'button', class: 'le-knopf sp-ek-mehr', 'aria-expanded': 'false', 'aria-controls': fid('text'), title: 'Aufgabentext groß oder klein anzeigen', text: 'Text aufklappen' });

    const schalterFelder = {};
    const schalter = h('div', { class: 'sp-ek-schalter', role: 'group', 'aria-labelledby': fid('schalter') },
      h('span', { class: 'sp-ek-schalter-titel', id: fid('schalter'), text: 'Für Lernende freigeben:' }),
      ...SCHALTER.map(([name, beschriftung, erklaerung]) => {
        const feld = h('input', { type: 'checkbox', id: fid(name) });
        schalterFelder[name] = feld;
        return h('div', { class: 'sp-ek-pruef' }, feld, h('label', { for: fid(name), text: beschriftung }), info(erklaerung));
      }));

    const zeit = h('input', { type: 'checkbox', id: fid('zeit') });
    const zeitZeile = h('div', { class: 'sp-ek-pruef' }, zeit, h('label', { for: fid('zeit'), text: 'Zeitfunktionen' }), info(ZEIT_ERKLAERUNG));
    schalter.append(zeitZeile);

    const sperre = h('input', { type: 'checkbox', id: fid('sperre') });
    const sperreGruppe = h('div', { class: 'sp-ek-schalter', role: 'group', 'aria-labelledby': fid('vorgabe') },
      h('span', { class: 'sp-ek-schalter-titel', id: fid('vorgabe'), text: 'Vorgabe:' }),
      h('div', { class: 'sp-ek-pruef' }, sperre, h('label', { for: fid('sperre'), text: 'Vorgabe sperren' }), info(SPERRE_ERKLAERUNG)));

    const stufenFelder = {};
    const stufen = h('div', { class: 'sp-ek-schalter', role: 'group', 'aria-labelledby': fid('stufen') },
      h('span', { class: 'sp-ek-schalter-titel', id: fid('stufen'), text: 'Beschriftung der Lernenden:' }),
      ...GRUPPEN.map(([name, beschriftung, erklaerung]) => {
        const wahl = h('select', { class: 'le-feld sp-ek-wahl', id: fid('stufe-' + name) },
          ...Beschriftung.erlaubteStufen(name).map((wert) => h('option', { value: wert, text: STUFENNAME[wert] })));
        stufenFelder[name] = wahl;
        return h('div', { class: 'sp-ek-pruef' }, h('label', { for: fid('stufe-' + name), text: beschriftung }), wahl, info(erklaerung));
      }));

    const zaehler = h('span', { class: 'sp-ek-zaehler' });
    const tabelle = h('div', { class: 'sp-ek-bm' });
    const betriebsmittel = h('details', { class: 'sp-ek-betriebsmittel' },
      h('summary', null, 'Betriebsmittel der Aufgabe ', zaehler), tabelle);

    const rahmen = h('div', { class: 'sp-erstellkopf' },
      h('div', { class: 'sp-ek-zeile' }, feldMit('Titel', titel, 'titel', 'sp-ek-breit'), schalter),
      h('div', { class: 'sp-ek-zeile sp-ek-textzeile' }, feldMit('Aufgabentext (für die KI: Was soll die Anlage tun?)', text, 'text', 'sp-ek-breit'), textMehr),
      h('div', { class: 'sp-ek-zeile' }, stufen, sperreGruppe),
      betriebsmittel);

    const bmName = (bm) => bm.kennzeichen + ' (' + PlanSim.artName(bm.art) + ')';
    const bmText = (bm) => (typeof bm.text === 'string' ? bm.text : '');
    const auchZulaessig = (bm, art) => Array.isArray(bm.auch_zulaessig) && bm.auch_zulaessig.indexOf(art) >= 0;
    /** Die angezeigten Betriebsmittel: { name, eingabe, arten: [{ art, feld }] } in der Reihenfolge des Entwurfs. */
    let zeilen = [];

    /** Die Häkchen für die Arten, die neben der des Betriebsmittels zulässig sein können; null, wenn es keine gibt. */
    function artenKnoten(bm, index, arten) {
      if (arten.length === 0) return null;
      const titelId = fid('bm-arten-' + index);
      return h('div', { class: 'sp-ek-bmarten', role: 'group', 'aria-labelledby': titelId },
        h('span', { id: titelId, text: 'auch zulässig:' }),
        ...arten.map(({ art, feld }) => {
          feld.id = titelId + '-' + art;
          feld.addEventListener('change', () => {
            entwurf.setzeAuchZulaessig(index, arten.filter((a) => a.feld.checked).map((a) => a.art));
            k.aktualisiereAnzeige();
            k.rueckmeldung.nachAenderung();
          });
          return h('label', { for: feld.id }, feld, ' ' + PlanSim.artName(art));
        }), info(ARTEN_ERKLAERUNG));
    }

    /** Die Zeile eines Betriebsmittels: Kennzeichen und Art stehen fest, der Text und die weiteren zulässigen Arten sind änderbar. */
    function zeileKnoten(bm, index) {
      const eingabe = h('input', {
        class: 'le-feld', id: fid('bm-' + index), type: 'text', maxlength: '120', autocomplete: 'off',
        placeholder: 'z. B. Hauptschütz', value: bmText(bm),
      });
      eingabe.addEventListener('input', () => {
        entwurf.setzeBetriebsmitteltext(index, eingabe.value);
        k.aktualisiereAnzeige();
      });
      const arten = global.PlanPruef.kombinierbareArten(bm.art).map((art) => {
        const feld = h('input', { type: 'checkbox' });
        feld.checked = auchZulaessig(bm, art);
        return { art, feld };
      });
      zeilen.push({ name: bmName(bm), eingabe, arten });
      return h('div', { class: 'sp-ek-bmzeile' },
        h('label', { for: fid('bm-' + index), class: 'sp-ek-bmname', text: bmName(bm) }), eingabe, artenKnoten(bm, index, arten));
    }

    function zeigeBetriebsmittel() {
      const liste = entwurf.betriebsmittel;
      zaehler.textContent = '(' + liste.length + ')';
      // Ein Feld, in das gerade getippt wird, bleibt bestehen: Die Eingabe ändert nur den Text, nicht die Liste.
      const gleich = liste.length > 0 && zeilen.length === liste.length && liste.every((bm, i) => zeilen[i].name === bmName(bm));
      if (gleich) {
        // Eine Änderung von außen kann Text und weitere Arten ändern, ohne dass Kennzeichen oder Art sich ändern.
        liste.forEach((bm, i) => {
          const { eingabe, arten } = zeilen[i];
          if (eingabe.value !== bmText(bm)) eingabe.value = bmText(bm);
          arten.forEach(({ art, feld }) => { feld.checked = auchZulaessig(bm, art); });
        });
        return;
      }
      zeilen = [];
      tabelle.replaceChildren(...(liste.length
        ? liste.map((bm, i) => zeileKnoten(bm, i))
        : [h('p', { class: 'sp-ek-leer', text: 'Noch keine Betriebsmittel: Die KI trägt sie aus dem Aufgabentext ein.' })]));
    }

    function aktualisiere() {
      zeitZeile.hidden = !entwurf.zeitbausteine && !entwurf.bietetLogo();
      zeit.checked = entwurf.zeitbausteine;
      const grund = entwurf.zeitGesperrtGrund();
      zeit.setAttribute('aria-disabled', grund ? 'true' : 'false');
      zeit.title = grund;
    }

    /** Schreibt den Stand des Entwurfs in die Felder. */
    function zeige() {
      titel.value = entwurf.titel;
      text.value = entwurf.aufgabentext;
      SCHALTER.forEach(([name]) => { schalterFelder[name].checked = entwurf.anzeige[name] === true; });
      sperre.checked = entwurf.vorgabeGesperrt === true;
      const aktuell = Beschriftung.stufen(entwurf.beschriftung, false);
      GRUPPEN.forEach(([name]) => { stufenFelder[name].value = aktuell[name]; });
      zeigeBetriebsmittel();
      aktualisiere();
    }

    zeit.addEventListener('change', () => {
      const grund = entwurf.zeitGesperrtGrund();
      if (grund && !zeit.checked) {
        zeit.checked = true;
        k.zeigeMeldung(grund, true);
        return;
      }
      // Uhr und Programm folgen der Freigabe; eine laufende Simulation endet, weil sie sich unter ihr ändert.
      if (k.sim) k.simModus.beende();
      entwurf.zeitbausteine = zeit.checked;
      k.aktualisiereAnzeige();
      k.rueckmeldung.nachAenderung();
    });
    titel.addEventListener('input', () => { entwurf.titel = titel.value; k.aktualisiereAnzeige(); });
    text.addEventListener('input', () => { entwurf.aufgabentext = text.value; k.aktualisiereAnzeige(); });
    textMehr.addEventListener('click', () => {
      const auf = text.rows === 2;
      text.rows = auf ? 8 : 2;
      textMehr.textContent = auf ? 'Text zuklappen' : 'Text aufklappen';
      textMehr.setAttribute('aria-expanded', auf ? 'true' : 'false');
    });
    SCHALTER.forEach(([name]) => schalterFelder[name].addEventListener('change', () => {
      entwurf.anzeige[name] = schalterFelder[name].checked;
      k.aktualisiereAnzeige();
      k.rueckmeldung.zeige();
    }));
    sperre.addEventListener('change', () => {
      entwurf.vorgabeGesperrt = sperre.checked;
      k.aktualisiereAnzeige();
    });
    GRUPPEN.forEach(([name]) => stufenFelder[name].addEventListener('change', () => {
      entwurf.setzeStufe(name, stufenFelder[name].value);
      // Die Stufe der Strompfade ändert Nummern und Felder im Plan, und jede Stufe, was die Prüfung liest.
      k.zeichne();
      k.rueckmeldung.nachAenderung();
    }));
    zeige();
    return { rahmen, zeige, aktualisiere };
  }

  global.PlanAufgabenkopf = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
