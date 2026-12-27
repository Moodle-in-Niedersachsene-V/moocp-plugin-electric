// Entwicklerseite für das Abgeben aus dem Editor (nicht ausgeliefert): spielt die Aktivität Aufgabe ohne Moodle durch. Sie
// ahmt die Seiten der Aufgabe so weit nach, wie der Abgabebaustein von moocp sie liest, mit dem erzeugten Element im
// abgeschotteten Rahmen und dem echten Baustein aus build/abgabe/ (vorher: dart run docs/images/quelle/abgabe.dart <moocp>).
//
// Aufruf: abgabe.html?aufgabe=stromlaufplan|logo|logik&stand=leer|gespeichert|abgegeben&seite=aufgabe|bearbeiten
//   aufgabe    welches Element in der Beschreibung steht
//   stand      womit es beginnt: nichts gespeichert, ein gespeicherter Entwurf, endgültig abgegeben
//   seite      die Aufgabenseite oder Moodles Seite „Abgabe bearbeiten“
//   feld       fremd: Im Abgabefeld steht schon ein anderer Text; beschaedigt: der gespeicherte Stand hat einen Fehler
//   baustein   andere Adresse des Bausteins (eine Datei, die ihn zwischen seinen Marken enthält); aus: ohne Baustein
//   element    andere Adresse der Element-Datei
// Der Baustein öffnet „Abgabe bearbeiten“ wie in Moodle mit ?id=…&action=editsubmission; deshalb merkt sich die Seite die
// Einstellungen und die Abgabe im sessionStorage des Tabs. Eine Adresse mit den Parametern oben beginnt neu.
// Die Seite muss von einem Server am Wurzelordner des Projekts kommen (etwa python -m http.server 8123).
(function () {
  'use strict';
  const MERK = 'probe-abgabe';
  const CMID = 4711;
  const BAU = '../../../build/abgabe/';
  const BEISPIEL = {
    logik: { titel: 'Mühle mit Zuführband', aufgabe: 'test/logik/beispiele/muehle-band/aufgabe.json', loesung: 'test/logik/beispiele/muehle-band/loesungen/fehler_negation_fehlt.json' },
    stromlaufplan: { titel: 'Motorsteuerung mit Selbsthaltung', aufgabe: 'test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json', loesung: 'test/stromlaufplan/beispiele/selbsthaltung/loesungen/ohne-selbsthaltung.json' },
    logo: { titel: 'Wendeschaltung mit LOGO!', aufgabe: 'test/stromlaufplan/beispiele/wendeschuetz-logo/aufgabe.json', loesung: 'test/stromlaufplan/beispiele/wendeschuetz-logo/loesungen/ohne-selbsthaltung.json' },
  };
  const q = new URLSearchParams(location.search);

  function el(name, attribute, ...kinder) {
    const e = document.createElement(name);
    Object.keys(attribute || {}).forEach((a) => e.setAttribute(a, attribute[a]));
    e.append(...kinder);
    return e;
  }
  const lade = (url) => fetch(url).then((r) => { if (!r.ok) throw new Error(url + ': ' + r.status); return r.text(); });

  function crc32(text) {
    let crc = -1;
    for (const c of text) {
      crc ^= c.charCodeAt(0);
      for (let k = 0; k < 8; k++) crc = (crc >>> 1) ^ (crc & 1 ? 0xEDB88320 : 0);
    }
    return ((crc ^ -1) >>> 0).toString(16).padStart(8, '0');
  }

  /** Die gespeicherte Abgabe zum Beginn: eine Beispiellösung in der Form, in der der Baustein sie einträgt. */
  async function beispielAbgabe(art) {
    const b = BEISPIEL[art];
    const aufgabe = JSON.parse(await lade('../../../' + b.aufgabe));
    const schaltung = JSON.parse(await lade('../../../' + b.loesung));
    const stand = art === 'logik'
      ? { logo_stand: 1, titel: aufgabe.titel, eingaenge: aufgabe.eingaenge.map((e) => e.id), ausgaenge: aufgabe.ausgaenge.map((a) => a.id), schaltung: schaltung }
      : { plan_stand: 1, titel: aufgabe.titel, schaltung: schaltung };
    const base64 = btoa(String.fromCharCode(...new TextEncoder().encode(JSON.stringify(stand))));
    return '<p>Stand des interaktiven Elements dieser Aufgabe. Bitte nicht verändern.</p><pre>MOOCP-STAND:1:' + crc32(base64) + ':' + base64 + '</pre>';
  }

  /** Die Einstellungen aus der Adresse, oder nach einem Seitenwechsel die gemerkten. */
  async function einstellungen() {
    const gemerkt = JSON.parse(sessionStorage.getItem(MERK) || 'null');
    const neu = ['aufgabe', 'stand', 'seite', 'feld', 'baustein', 'element'].some((n) => q.has(n));
    if (gemerkt && !neu) return gemerkt;
    const e = {
      aufgabe: BEISPIEL[q.get('aufgabe')] ? q.get('aufgabe') : 'stromlaufplan', stand: q.get('stand') || 'leer', feld: q.get('feld') || '',
      baustein: q.get('baustein') || BAU + 'baustein.txt', element: q.get('element') || '', gespeichert: '',
    };
    if (e.stand !== 'leer') e.gespeichert = await beispielAbgabe(e.aufgabe);
    if (e.feld === 'fremd') e.gespeichert = '<p>Ein anderer Text, von Hand geschrieben.</p>';
    if (e.feld === 'beschaedigt') e.gespeichert = (await beispielAbgabe(e.aufgabe)).replace('MOOCP-STAND:1:', 'MOOCP-STAND:1:0');
    return e;
  }

  function merke(e) { sessionStorage.setItem(MERK, JSON.stringify(e)); }

  function geheZu(bearbeiten) { location.assign(location.pathname + '?id=' + CMID + (bearbeiten ? '&action=editsubmission' : '')); }

  function leiste(e, bearbeiten) {
    const l = document.getElementById('leiste');
    const gruppe = (name, wert, werte) => {
      l.append(name + ': ');
      werte.forEach((w) => {
        const p = new URLSearchParams({ aufgabe: e.aufgabe, stand: e.stand, seite: bearbeiten ? 'bearbeiten' : 'aufgabe' });
        p.set(name, w);
        const a = el('a', { href: '?' + p.toString() }, w);
        if (w === wert) a.className = 'aktiv';
        l.append(a);
      });
      l.append(' | ');
    };
    gruppe('aufgabe', e.aufgabe, ['stromlaufplan', 'logo', 'logik']);
    gruppe('stand', e.stand, ['leer', 'gespeichert', 'abgegeben']);
    gruppe('seite', bearbeiten ? 'bearbeiten' : 'aufgabe', ['aufgabe', 'bearbeiten']);
    l.append('(ein Wechsel beginnt neu; die Knöpfe unten verhalten sich wie die von Moodle)');
  }

  const versteckt = (name, wert) => el('input', { type: 'hidden', name: name, value: wert });

  /** Ein kleines Formular von Moodle mit einem Knopf. */
  function knopfFormular(aktion, text, tu) {
    const f = el('form', { method: 'post' }, versteckt('id', CMID), versteckt('action', aktion), el('button', { type: 'submit' }, text));
    f.addEventListener('submit', (ev) => { ev.preventDefault(); tu(); });
    return f;
  }

  function aufgabenseite(e, kasten) {
    const fertig = e.stand === 'abgegeben';
    const text = el('div', { class: 'no-overflow' });
    text.innerHTML = e.gespeichert;
    const status = fertig ? 'Zur Bewertung abgegeben' : e.gespeichert ? 'Entwurf (nicht abgegeben)' : 'Bisher wurden keine Lösungen abgegeben';
    const tabelle = el('table', { class: 'generaltable' }, el('tr', {}, el('th', {}, 'Abgabestatus'), el('td', {}, status)));
    if (e.gespeichert) {
      tabelle.append(el('tr', {}, el('th', {}, 'Texteingabe online'), el('td', {}, el('div', { class: 'full_assignsubmission_onlinetext_1' }, text))));
    }
    kasten.append(el('h2', {}, 'Abgabestatus'), el('div', { class: 'submissionstatustable' }, tabelle));
    if (fertig) return;
    kasten.append(knopfFormular('editsubmission', e.gespeichert ? 'Lösung bearbeiten' : 'Abgabe hinzufügen', () => geheZu(true)));
    if (e.gespeichert) kasten.append(knopfFormular('submit', 'Aufgabe abgeben', () => { merke(Object.assign(e, { stand: 'abgegeben' })); geheZu(false); }));
  }

  function bearbeitungsseite(e, kasten) {
    const feld = el('textarea', { name: 'onlinetext_editor[text]', id: 'id_onlinetext_editor' });
    feld.defaultValue = e.gespeichert;
    // Zum Speichern-Knopf rollt der Baustein; er findet ihn am Namen und seine Zeile an der Klasse.
    const f = el('form', { method: 'post', class: 'mform' }, versteckt('id', CMID), versteckt('userid', '7'), versteckt('action', 'savesubmission'),
      el('label', { for: 'id_onlinetext_editor' }, 'Texteingabe online'), feld,
      el('div', { class: 'fitem' }, el('input', { type: 'submit', name: 'submitbutton', value: 'Änderungen speichern' })));
    f.addEventListener('submit', (ev) => {
      ev.preventDefault();
      merke(Object.assign(e, { gespeichert: feld.value, stand: feld.value ? 'gespeichert' : 'leer', feld: '' }));
      geheZu(false);
    });
    const abbrechen = el('button', { type: 'button' }, 'Abbrechen');
    abbrechen.addEventListener('click', () => geheZu(false));
    kasten.append(el('h2', {}, 'Abgabe bearbeiten'), f, abbrechen);
  }

  /** Der Baustein, so wie Moodle ihn ausliefert: als Skript in der Beschreibung. */
  async function setzeBaustein(e, beschreibung) {
    if (e.baustein === 'aus') return;
    const text = await lade(e.baustein);
    const versionen = text.match(/\/\* moocp:abgabebaustein:\d+:anfang \*\/[\s\S]*?\/\* moocp:abgabebaustein:ende \*\//g);
    if (!versionen) throw new Error(e.baustein + ' enthält keinen Abgabebaustein.');
    beschreibung.append(el('script', {}, versionen[versionen.length - 1]));
  }

  async function start() {
    const e = await einstellungen();
    const bearbeiten = q.get('action') === 'editsubmission' || q.get('seite') === 'bearbeiten';
    merke(e);
    leiste(e, bearbeiten);
    window.M = { cfg: { contextInstanceId: CMID, userId: 7 } };
    document.getElementById('titel').textContent = BEISPIEL[e.aufgabe].titel;
    // Moodles Seite steht fertig da, bevor das Skript der Beschreibung antwortet.
    (bearbeiten ? bearbeitungsseite : aufgabenseite)(e, document.getElementById('moodle'));
    const beschreibung = document.getElementById('beschreibung');
    const adresse = e.element || BAU + e.aufgabe + '.html';
    await lade(adresse);
    // Wie in Moodle steht der Rahmen schon da, wenn der Baustein dahinter läuft.
    beschreibung.prepend(el('iframe', { sandbox: 'allow-scripts', src: adresse, title: BEISPIEL[e.aufgabe].titel, height: '760' }));
    await setzeBaustein(e, beschreibung);
  }

  start().catch((fehler) => {
    document.getElementById('beschreibung').textContent = 'Es fehlt etwas: ' + fehler.message
      + ' Bereite die Seite mit „dart run docs/images/quelle/abgabe.dart <Pfad zum Checkout von moocp>“ vor.';
    console.error(fehler);
  });
}());
