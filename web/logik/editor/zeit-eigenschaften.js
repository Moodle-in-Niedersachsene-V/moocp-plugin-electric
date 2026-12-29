/*
 * Was der Logikeditor je Zeitfunktion wissen muss (global LogoZeitEigenschaften): Formen und Zeichen der Bausteine, Vorgaben,
 * die Parameterzeilen unter dem Baustein und das Fenster der Eigenschaften. Nur Seiten mit Zeitfunktionen laden die Datei;
 * editor.js zeigt die Bausteine erst, wenn die Aufgabe `zeitbausteine` hat. Die Prüfung der Parameter gehört dem Kern
 * (LogoZeit.pruefePar), die Datei zeigt seine Sätze am Feld. Braucht beim Aufruf gemeinsam/editor/dom.js und kern/logo-zeit.js.
 */
(function (global) {
  'use strict';

  // Breiter als die übrigen Bausteine: links die Pinnamen, rechts das Zeichen.
  const form = (ein, pinNamen) => ({ w: 80, h: 60, ein, pinNamen, aus: 30, negiert: false });
  const FORMEN = {
    EAV: form([30], ['Trg']),
    WOCHE: form([], []),
    JAHR: form([], []),
    KOMFORT: form([20, 40], ['Trg', 'R']),
    TAKT: form([20, 40], ['En', 'Inv']),
    ZUFALL: form([30], ['En']),
    TREPPE: form([30], ['Trg']),
  };
  const NAMEN = {
    EAV: 'Ein-/Ausschaltverzögerung', WOCHE: 'Wochenschaltuhr', JAHR: 'Jahresschaltuhr', KOMFORT: 'Komfortschalter',
    TAKT: 'Impulsgeber', ZUFALL: 'Zufallsgenerator', TREPPE: 'Treppenlichtschalter',
  };
  /** Die langen Namen mit weichen Trennstrichen (U+00AD) für die schmale Leiste. */
  const LEISTENNAMEN = {
    EAV: 'Ein-/Aus\u00ADschalt\u00ADverzögerung', WOCHE: 'Wochen\u00ADschaltuhr', JAHR: 'Jahres\u00ADschaltuhr',
    KOMFORT: 'Komfort\u00ADschalter', ZUFALL: 'Zufalls\u00ADgenerator', TREPPE: 'Treppenlicht\u00ADschalter',
  };
  const INFO = {
    EAV: 'Schaltet später ein und später aus',
    WOCHE: 'Schaltet an Wochentagen zu festen Uhrzeiten',
    JAHR: 'Schaltet an festen Tagen im Jahr',
    KOMFORT: 'Licht mit einem Taster: kurz drücken für eine Zeit, lange drücken für Dauerlicht',
    TAKT: 'Geht immer wieder an und aus, solange En 1 ist',
    ZUFALL: 'Schaltet nach einer zufälligen Zeit',
    TREPPE: 'Licht, das nach einer Zeit von selbst ausgeht',
  };

  /** Einheiten einer Zeit; die Einheit ist nur Anzeige, gespeichert werden Millisekunden. */
  const EINHEITEN = [['ms', 1], ['s', 1000], ['min', 60000], ['h', 3600000]];
  const FAKTOR = Object.fromEntries(EINHEITEN);
  /** Vorgabe der Vorwarnung [T!, T!L] nach der Einheit von T (PDF, „Zeitbasis ändern“). */
  const VORWARNUNG = { ms: [990, 500], s: [990, 500], min: [15000, 1000], h: [900000, 60000] };

  /** Die größte Einheit, in der die Zeit mit höchstens zwei Nachkommastellen genau steht. */
  function einheitFuer(ms) {
    if (ms >= FAKTOR.h && ms % 36000 === 0) return 'h';
    if (ms >= FAKTOR.min && ms % 600 === 0) return 'min';
    return ms >= FAKTOR.s || ms === 0 ? 's' : 'ms';
  }

  /** Die Zahl zu `ms` in `einheit`. Acht Nachkommastellen: So kommt beim Lesen auch ein Bruch wieder auf dieselbe Zeit. */
  const zahlText = (ms, einheit) => String(Number((ms / FAKTOR[einheit]).toFixed(8))).replace('.', ',');

  const zeitText = (ms) => { const e = einheitFuer(ms); return zahlText(ms, e) + ' ' + e; };

  /** Die Eingabe einer Zeit → { ms } oder { fehler }. */
  function liesZeit(text, einheit) {
    const t = String(text).trim().replace(',', '.');
    if (!/^(\d+(\.\d*)?|\.\d+)$/.test(t)) return { fehler: 'Gib eine Zahl ab 0 ein.' };
    const genau = Number(t) * FAKTOR[einheit];
    const ms = Math.round(genau / 10) * 10;
    return Math.abs(genau - ms) < 0.05 ? { ms } : { fehler: 'Die Zeit muss ein Vielfaches von 10 ms sein.' };
  }

  const zwei = (n) => String(n).padStart(2, '0');

  /** Restzeit am Baustein: unter einer Minute wie am Zeitrelais, darüber mit Minuten und Stunden. */
  function restText(ms) {
    if (ms < 60000) return 'noch ' + (Math.round(ms / 100) / 10).toFixed(1).replace('.', ',') + ' s';
    const s = Math.ceil(ms / 1000), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60);
    return 'noch ' + (h ? h + ':' + zwei(m) : m) + ':' + zwei(s % 60) + (h ? ' h' : ' min');
  }

  const nocke = (tage, ein, aus) => ({ tage, ein, aus });
  const VORGABEN = {
    EAV: { th: 5000, tl: 3000 },
    WOCHE: { nocken: [nocke([1, 2, 3, 4, 5], '08:00', '17:00'), null, null], impuls: false },
    JAHR: { ein: '2026-06-01', aus: '2026-09-01', jaehrlich: true, monatlich: false, impuls: false },
    KOMFORT: { t: 60000, tl: 2000, tv: 15000, tvl: 1000 },
    TAKT: { th: 1000, tl: 1000 },
    ZUFALL: { th: 5000, tl: 5000 },
    TREPPE: { t: 60000, tv: 15000, tvl: 1000 },
  };
  const vorgabePar = (typ) => JSON.parse(JSON.stringify(VORGABEN[typ]));

  const TAGE = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  /** „Mo–Fr“ für eine Folge ab drei Tagen, sonst die Tage einzeln. */
  function tageText(tage) {
    const t = tage.slice().sort((a, b) => a - b);
    const teile = [];
    for (let i = 0; i < t.length;) {
      let j = i;
      while (j + 1 < t.length && t[j + 1] === t[j] + 1) j++;
      if (j - i >= 2) teile.push(TAGE[t[i] - 1] + '–' + TAGE[t[j] - 1]);
      else for (let k = i; k <= j; k++) teile.push(TAGE[t[k] - 1]);
      i = j + 1;
    }
    return teile.join(',');
  }

  const datumText = (text) => text.split('-').reverse().join('.');
  const vorwarnZeilen = (par) => (par.tv > 0 && par.tvl > 0 ? ['T! ' + zeitText(par.tv) + ', T!L ' + zeitText(par.tvl)] : []);

  /** Die Zeilen unter dem Baustein. */
  function parZeilen(typ, par) {
    if (typ === 'TREPPE') return ['T ' + zeitText(par.t), ...vorwarnZeilen(par)];
    if (typ === 'KOMFORT') return ['T ' + zeitText(par.t), 'TL ' + zeitText(par.tl), ...vorwarnZeilen(par)];
    if (typ === 'WOCHE') {
      const zeilen = [];
      for (const n of par.nocken) {
        if (!n || !n.tage.length || (n.ein === null && n.aus === null)) continue;
        const zeit = n.ein !== null && n.aus !== null ? n.ein + '–' + n.aus : n.ein !== null ? 'ein ' + n.ein : 'aus ' + n.aus;
        zeilen.push(tageText(n.tage) + ' ' + zeit);
      }
      if (!zeilen.length) zeilen.push('keine Schaltzeit');
      if (par.impuls) zeilen.push('Impuls');
      return zeilen;
    }
    if (typ === 'JAHR') {
      if (par.monatlich) {
        const [eJ, , eT] = par.ein.split('-'), [aJ, , aT] = par.aus.split('-');
        return [par.impuls ? eT + '. monatlich, Impuls' : eT + '.–' + aT + '. monatlich', eJ === aJ ? eJ : eJ + '–' + aJ];
      }
      const art = [par.jaehrlich ? 'jährlich' : null, par.impuls ? 'Impuls' : null].filter(Boolean);
      return [datumText(par.ein) + '–' + datumText(par.aus), ...(art.length ? [art.join(', ')] : [])];
    }
    return ['TH ' + zeitText(par.th), 'TL ' + zeitText(par.tl)];
  }

  /** Das Zeichen im Kasten (80 × 60), angelehnt an die Symbole der LOGO!. */
  function zeichen(typ) {
    const { s } = global.EditorTeile.dom;
    const linie = (d, extra) => s('path', Object.assign({ class: 'le-zeitzeichen', d, fill: 'none', stroke: '#111', 'stroke-width': 1.5 }, extra || {}));
    const text = (x, y, t) => s('text', { class: 'le-buchstabe', x, y, dy: '0.35em', 'text-anchor': 'middle', text: t });
    switch (typ) {
      case 'WOCHE': return [s('circle', { class: 'le-zeitzeichen', cx: 40, cy: 30, r: 17, fill: 'none', stroke: '#111', 'stroke-width': 2 }), linie('M40 19V30H49', { 'stroke-width': 2.5 })];
      case 'JAHR': return [text(40, 19, 'MM'), text(40, 41, 'DD')];
      case 'KOMFORT': return [linie('M32 24H37V10H45V24H57V10H65V24H72'), linie('M32 50H37V36H62V50H72'), linie('M46 38V50', { 'stroke-dasharray': '2 3' })];
      case 'TAKT': return [linie('M28 40H33V20H39V40H47V20H53V40H61V20H67V40H74')];
      case 'TREPPE': return [linie('M32 24H38V8H44V24H72'), linie('M32 50H38V34H66V50H72')];
      case 'ZUFALL': return [linie('M30 24H35V10H49V24H58'), linie('M30 50H40V36H53V50H58'), text(68, 30, '?')];
      default: return [linie('M32 24H37V10H55V24H72'), linie('M32 50H47V36H65V50H72')];
    }
  }

  // ------------------------------------------------------------------
  // Fenster der Eigenschaften
  // ------------------------------------------------------------------
  /**
   * Das Formular zu einem Baustein. `uebernimm(par)` läuft nur mit gültigen Parametern; sonst stehen die Fehler am Feld.
   * Ergebnis { form, fokus }.
   */
  function formular(typ, par, kennung, { uebernimm, abbrechen }) {
    const { h } = global.EditorTeile.dom;
    const id = (name) => `le-z-${kennung}-${name}`;
    const teile = [];
    const felder = {};   // Schlüssel des Fehlers → { zeige(satz), fokus }

    const fehlerZeile = (name, fokus, markiert) => {
      const p = h('p', { class: 'le-feld-fehler', id: id(name + '-fehler'), role: 'alert' });
      p.hidden = true;
      felder[name] = {
        fokus,
        zeige(satz) {
          p.textContent = satz || '';
          p.hidden = !satz;
          for (const e of markiert) e.setAttribute('aria-invalid', satz ? 'true' : 'false');
        },
      };
      return p;
    };
    const haken = (name, beschriftung, an) => {
      const feld = h('input', { type: 'checkbox', id: id(name) });
      feld.checked = !!an;
      return { feld, element: h('label', { class: 'le-haken', for: id(name) }, feld, h('span', { text: beschriftung })) };
    };

    /** Zeit als Zahl und Einheit. Ein Wechsel der Einheit rechnet die Zahl um. */
    function zeitFeld(name, beschriftung, ms, beiEinheit) {
      let einheit = einheitFuer(ms);
      const zahl = h('input', { class: 'le-feld le-feld-zahl', id: id(name), type: 'text', inputmode: 'decimal', autocomplete: 'off', 'aria-describedby': id(name + '-fehler') });
      zahl.value = zahlText(ms, einheit);
      const wahl = h('select', { class: 'le-feld', id: id(name + '-einheit'), 'aria-label': 'Einheit zu ' + beschriftung }, ...EINHEITEN.map(([e]) => h('option', { value: e, text: e })));
      wahl.value = einheit;
      wahl.addEventListener('change', () => {
        const alt = einheit;
        einheit = wahl.value;
        const r = liesZeit(zahl.value, alt);
        if (!r.fehler) zahl.value = zahlText(r.ms, einheit);
        if (beiEinheit) beiEinheit(alt, einheit);
      });
      teile.push(h('div', { class: 'le-formzeile' }, h('label', { for: id(name), text: beschriftung }), zahl, wahl), fehlerZeile(name, zahl, [zahl]));
      return {
        lies: () => liesZeit(zahl.value, wahl.value),
        setze(neu) { zahl.value = zahlText(neu, einheitFuer(neu)); einheit = einheitFuer(neu); wahl.value = einheit; },
      };
    }

    let lies;   // → Parameter oder null (Fehler stehen dann schon am Feld)

    if (typ === 'WOCHE') {
      const nocken = [0, 1, 2].map((i) => {
        const n = par.nocken[i] || { tage: [], ein: null, aus: null };
        const tage = TAGE.map((t, k) => haken(`n${i}-tag${k + 1}`, t, n.tage.includes(k + 1)));
        const uhrzeit = (name, beschriftung, wert) => {
          const aktiv = haken(`n${i}-${name}-aktiv`, beschriftung + ' aktiv', wert !== null);
          const feld = h('input', { class: 'le-feld', id: id(`n${i}-${name}`), type: 'time', 'aria-label': `Nocken ${i + 1}: ${beschriftung}` });
          feld.value = wert === null ? '' : wert;
          feld.disabled = wert === null;
          aktiv.feld.addEventListener('change', () => { feld.disabled = !aktiv.feld.checked; });
          return { aktiv: aktiv.feld, feld, zeile: h('div', { class: 'le-uhrzeit' }, aktiv.element, feld) };
        };
        const ein = uhrzeit('ein', 'Einschaltzeit', n.ein), aus = uhrzeit('aus', 'Ausschaltzeit', n.aus);
        teile.push(h('fieldset', { class: 'le-nocke' }, h('legend', { class: 'le-radio-titel', text: 'Nocken ' + (i + 1) }),
          h('div', { class: 'le-tage' }, ...tage.map((t) => t.element)), ein.zeile, aus.zeile,
          fehlerZeile('nocke' + i, tage[0].feld, [ein.feld, aus.feld])));
        return { tage, ein, aus };
      });
      const impuls = haken('impuls', 'Impulsausgabe', par.impuls);
      teile.push(impuls.element);
      lies = () => {
        let gut = true;
        const liste = nocken.map((n, i) => {
          let satz = '';
          const zeit = (u) => {
            if (!u.aktiv.checked) return null;
            if (!/^\d\d:\d\d/.test(u.feld.value)) { satz = 'Gib eine vollständige Uhrzeit ein oder nimm den Haken „aktiv“ weg.'; return null; }
            return u.feld.value.slice(0, 5);
          };
          const tage = [1, 2, 3, 4, 5, 6, 7].filter((t) => n.tage[t - 1].feld.checked);
          const ein = zeit(n.ein), aus = zeit(n.aus);
          felder['nocke' + i].zeige(satz);
          if (satz) gut = false;
          return !tage.length && ein === null && aus === null ? null : { tage, ein, aus };
        });
        return gut ? { nocken: liste, impuls: impuls.feld.checked } : null;
      };
    } else if (typ === 'JAHR') {
      const datum = (name, beschriftung) => {
        const feld = h('input', { class: 'le-feld', id: id(name), type: 'date', min: '2000-01-01', max: '2099-12-31', 'aria-describedby': id(name + '-fehler') });
        feld.value = par[name];
        teile.push(h('div', { class: 'le-formzeile' }, h('label', { for: id(name), text: beschriftung }), feld), fehlerZeile(name, feld, [feld]));
        return feld;
      };
      const ein = datum('ein', 'Ein-Datum'), aus = datum('aus', 'Aus-Datum');
      const jaehrlich = haken('jaehrlich', 'jährlich', par.jaehrlich);
      const monatlich = haken('monatlich', 'monatlich', par.monatlich);
      const impuls = haken('impuls', 'Impulsausgabe', par.impuls);
      const hinweis = h('p', { class: 'le-form-hinweis' });
      // Wie im Original: Monatlich schließt jährlich ein und hält es fest.
      const kopple = () => {
        if (monatlich.feld.checked) jaehrlich.feld.checked = true;
        jaehrlich.feld.disabled = monatlich.feld.checked;
        const zaehlt = impuls.feld.checked
          ? (monatlich.feld.checked ? 'Impuls am Ein-Tag jedes Monats vom Ein- bis zum Aus-Jahr. '
            : jaehrlich.feld.checked ? 'Impuls am Ein-Datum jedes Jahres vom Ein- bis zum Aus-Jahr. ' : 'Ein Impuls am Ein-Datum. ')
          : (monatlich.feld.checked ? 'In jedem Monat vom Ein- bis zum Aus-Jahr; von den Daten zählen nur Tag und Jahr. ' : '');
        hinweis.textContent = zaehlt + 'Geschaltet wird um 00:00 Uhr' + (impuls.feld.checked ? '.' : '; am Aus-Datum ist der Ausgang schon aus.');
      };
      for (const f of [jaehrlich.feld, monatlich.feld, impuls.feld]) f.addEventListener('change', kopple);
      kopple();
      teile.push(jaehrlich.element, monatlich.element, impuls.element, hinweis);
      lies = () => ({ ein: ein.value, aus: aus.value, jaehrlich: jaehrlich.feld.checked, monatlich: monatlich.feld.checked, impuls: impuls.feld.checked });
    } else {
      const zeiten = {};
      const nimm = (name, beschriftung, beiEinheit) => { zeiten[name] = zeitFeld(name, beschriftung, par[name], beiEinheit); };
      // Wer die Vorgabe der Vorwarnung nicht geändert hat, bekommt mit der Einheit von T deren Vorgabe.
      const vorwarnung = (alt, neu) => ['tv', 'tvl'].forEach((name, i) => {
        if (zeiten[name].lies().ms === VORWARNUNG[alt][i]) zeiten[name].setze(VORWARNUNG[neu][i]);
      });
      if (typ === 'TREPPE' || typ === 'KOMFORT') {
        nimm('t', 'T (Ausschaltverzögerung)', vorwarnung);
        if (typ === 'KOMFORT') nimm('tl', 'TL (Dauerlicht)');
        nimm('tv', 'T! (Vorwarnzeit)');
        nimm('tvl', 'T!L (Vorwarndauer)');
        teile.push(h('p', { class: 'le-form-hinweis', text: 'T! = 0 oder T!L = 0 heißt: keine Vorwarnung.' }));
      } else {
        nimm('th', typ === 'TAKT' ? 'TH (Impulsdauer)' : typ === 'ZUFALL' ? 'TH (höchstens)' : 'TH (Einschaltzeit)');
        nimm('tl', typ === 'TAKT' ? 'TL (Pausendauer)' : typ === 'ZUFALL' ? 'TL (höchstens)' : 'TL (Ausschaltzeit)');
      }
      lies = () => {
        const neu = {};
        let gut = true;
        for (const [name, feld] of Object.entries(zeiten)) {
          const r = feld.lies();
          felder[name].zeige(r.fehler);
          if (r.fehler) gut = false; else neu[name] = r.ms;
        }
        return gut ? neu : null;
      };
    }

    /** Zu welchem Feld ein Satz von LogoZeit.pruefePar gehört. */
    function feldZu(satz) {
      const m = /^Nocken (\d)/.exec(satz);
      if (m) return 'nocke' + (m[1] - 1);
      if (satz.includes('Ein-Datum')) return 'ein';
      if (satz.includes('Aus-Datum')) return 'aus';
      if (satz.startsWith('Die Vorwarndauer T!L')) return 'tvl';
      if (satz.startsWith('Die Vorwarnzeit T!')) return 'tv';
      const name = /^(TH|TL|T!L|T!|T) /.exec(satz);
      return name ? { TH: 'th', TL: 'tl', 'T!L': 'tvl', 'T!': 'tv', T: 't' }[name[1]] : null;
    }

    const nein = h('button', { type: 'button', class: 'le-knopf', text: 'Abbrechen' });
    nein.addEventListener('click', abbrechen);
    const allgemein = h('p', { class: 'le-feld-fehler', role: 'alert' });
    allgemein.hidden = true;
    const formElement = h('form', { class: 'le-form le-zeitform', novalidate: true }, ...teile, allgemein,
      h('div', { class: 'le-form-knoepfe' }, h('button', { type: 'submit', class: 'le-knopf le-knopf-ok', text: 'OK' }), nein));
    formElement.addEventListener('submit', (ev) => {
      ev.preventDefault();
      const neu = lies();
      if (!neu) return;
      for (const f of Object.values(felder)) f.zeige('');
      const saetze = global.LogoZeit.pruefePar(typ, neu);
      const amFeld = new Map(), ohneFeld = [];
      for (const satz of saetze) {
        const name = feldZu(satz);
        if (name && felder[name]) amFeld.set(name, (amFeld.has(name) ? amFeld.get(name) + ' ' : '') + satz);
        else ohneFeld.push(satz);
      }
      for (const [name, satz] of amFeld) felder[name].zeige(satz);
      allgemein.textContent = ohneFeld.join(' ');
      allgemein.hidden = !ohneFeld.length;
      if (!saetze.length) uebernimm(neu);
      else if (amFeld.size) felder[amFeld.keys().next().value].fokus.focus({ preventScroll: true });
    });
    const fokus = Object.keys(felder).length ? Object.values(felder)[0].fokus : nein;
    return { form: formElement, fokus };
  }

  global.LogoZeitEigenschaften = {
    TYPEN: Object.keys(FORMEN), FORMEN, NAMEN, LEISTENNAMEN, INFO, vorgabePar, parZeilen, zeitText, restText, zeichen, formular,
  };
})(typeof window !== 'undefined' ? window : globalThis);
