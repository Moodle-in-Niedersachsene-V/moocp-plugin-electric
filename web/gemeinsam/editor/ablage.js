/*
 * Reine Umwandlungen des gespeicherten Stands in Text, Skriptzeile und eigenständige HTML-Seite
 * (global EditorTeile.ablage). Welche Markierungen den Stand in der Seite einrahmen, wie die Skriptvariable heißt und wie
 * der Behälter der Seite heißt, gibt der Editor als `form` mit: { variable, anfang, ende, behaelterId }. Das Erzeugen
 * und Lesen eines Stands bleibt beim Editor, denn es hängt vom Format seiner Aufgabe ab.
 *
 * Dazu der Oberflächenteil (global EditorTeile.AblageOberflaeche): Herunterladen, Dateiauswahl, Kopieren in die
 * Zwischenablage mit seinen Rückwegen, das Fenster zum Einfügen und der Hinweis bei gesperrtem Herunterladen, außerdem
 * die Einträge des Menüs „Datei“ für Lösungen (`ablage.dateiEintraegeLoesung`) und für die Zwischenablage allein, wie sie
 * der Erstellmodus braucht (`ablage.dateiEintraegeZwischenablage`). Wird nach dom.js geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h } = EditorTeile.dom;

  /** Der Stand als Text für die Zwischenablage. */
  function standAlsText(stand) {
    return JSON.stringify(stand);
  }

  /**
   * Der Stand als Skriptzeile für eine HTML-Seite: window.<variable> = Anfangsmarke JSON Endemarke;
   * Im JSON steht „<“ als Unicode-Escape und das Kommentarende als Sternchen, Backslash, Schrägstrich (beides gültiges
   * JSON), damit weder ein Skriptende noch ein Kommentarende im Stand die Markierungen oder die Seite stört.
   */
  function standAlsSkript(stand, form) {
    const json = JSON.stringify(stand).replace(/</g, '\\u003c').replace(/\*\//g, '*\\/');
    return 'window.' + form.variable + '=' + form.anfang + json + form.ende + ';';
  }

  /**
   * Eine eigenständige HTML-Seite zum Herunterladen: der Stand (zwischen den Markierungen) und das Skript `quelle`,
   * das den Editor startet. Sie enthält keine Web-Adresse (außer was in Titel und Stand steht) und lädt nichts nach.
   */
  function seiteAlsHtml(titel, quelle, stand, form) {
    const text = String(titel || 'Aufgabe').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
    // „<script“ wird zusammengesetzt: Der Quelltext des Editors selbst darf diese Zeichenfolge nicht enthalten (siehe stack-frage.js).
    const skriptAuf = '<' + 'script>', skriptZu = '</' + 'script>';
    const skript = String(quelle).split(/<\/script/i).join('<\\/script');
    return '<!DOCTYPE html>\n<html lang="de">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1">\n'
      + '<title>' + text + ' – Lösung</title>\n'
      + '<style>html,body{margin:0;height:100%;background:#E9EBEE}body{padding:6px;box-sizing:border-box}#' + form.behaelterId + '{height:calc(100vh - 12px)}</style>\n'
      + '</head>\n<body>\n<div id="' + form.behaelterId + '"></div>\n'
      + skriptAuf + standAlsSkript(stand, form) + skriptZu + '\n'
      + skriptAuf + '\n' + skript + '\n' + skriptZu + '\n</body>\n</html>\n';
  }

  /**
   * Die Einträge „In Zwischenablage kopieren“ und „Aus Zwischenablage laden“. `lesen` und `sim` sperren das Laden.
   * `angezeigteSeite`: Im Erstellmodus gelten die Einträge der gezeigten Seite, sonst der eigenen Lösung; danach richten
   * sich die Tooltips. `kopieren` und `laden` sind die Aktionen.
   */
  function dateiEintraegeZwischenablage(o) {
    const eintraege = [{
      text: 'In Zwischenablage kopieren',
      titel: o.angezeigteSeite ? 'Kopiert die angezeigte Seite als Text in die Zwischenablage' : 'Kopiert deine Lösung als Text in die Zwischenablage',
      tu: o.kopieren,
    }];
    if (!o.lesen) {
      eintraege.push({
        text: 'Aus Zwischenablage laden',
        titel: o.angezeigteSeite ? 'Ersetzt die angezeigte Seite durch den kopierten Stand aus der Zwischenablage' : 'Lädt eine kopierte Lösung aus der Zwischenablage in deine Lösung',
        aus: !!o.sim, grund: 'Während der Simulation lässt sich nichts laden.', tu: o.laden,
      });
    }
    return eintraege;
  }

  /**
   * Die Einträge des Menüs „Datei“ für eine Lösung (siehe Menue.baue): Öffnen und Speichern (`mitExport`), Kopieren in und
   * Laden aus der Zwischenablage (`mitZwischenablage`). `lesen` und `sim` sperren, was die Lösung ändert; Wo Speichern nie
   * gehen kann, ist `speichernMoeglich` falsch. `oeffnen`, `speichern`, `kopieren` und `laden` sind die Aktionen,
   * `titel` { oeffnen, speichern } die Tooltips der beiden ersten Einträge: Welche Dateien der Editor liest und schreibt,
   * weiß nur er.
   */
  function dateiEintraegeLoesung(o) {
    const eintraege = [];
    if (o.mitExport) {
      if (!o.lesen) {
        eintraege.push({
          text: 'Öffnen …', kuerzel: 'Strg+O', titel: o.titel.oeffnen,
          aus: !!o.sim, grund: 'Während der Simulation lässt sich nichts öffnen.', tu: o.oeffnen,
        });
      }
      // Wo Speichern nie gehen kann (STACK-Frage ohne lesbaren Quelltext), fehlt der Eintrag: Ein
      // ausgegrauter Punkt mit Begründung verwirrt Schüler mehr, als er hilft.
      if (o.speichernMoeglich) {
        eintraege.push({
          text: 'Speichern', kuerzel: 'Strg+S', titel: o.titel.speichern,
          tu: o.speichern,
        });
      }
    }
    if (o.mitZwischenablage) {
      if (eintraege.length) eintraege.push({ trenner: true });
      eintraege.push(...dateiEintraegeZwischenablage({ lesen: o.lesen, sim: o.sim, kopieren: o.kopieren, laden: o.laden }));
    }
    return eintraege;
  }

  /**
   * Der Oberflächenteil der Ablage für einen Editor: `wurzel` ist seine Wurzel, `dialoge` sein `EditorTeile.Dialog`.
   * `aufraeumer` ist die Liste des Editors, die sein `beende` abarbeitet: Jeder Hörer am Dokument und jede wartende Frist
   * trägt sich dort ein. In einem abgeschotteten Rahmen (Moodle) sperrt Chrome navigator.clipboard; dort ist der Rückweg
   * über das markierte Textfeld und zuletzt das Fenster der Normalfall und darf deshalb keine Fehlermeldung zeigen.
   */
  class AblageOberflaeche {
    constructor(wurzel, dialoge, aufraeumer) {
      this.wurzel = wurzel;
      this.dialoge = dialoge;
      this.aufraeumer = aufraeumer;
      this.speichernSeit = 0;
    }

    /**
     * Führt `f` nach `ms` Millisekunden aus. Baut der Editor vorher ab, entfällt die Frist; mit `beimAbbau` läuft `f` dann
     * sofort (so gibt der Download seine Adresse frei).
     */
    _frist(f, ms, beimAbbau) {
      const aufraeumen = () => {
        global.clearTimeout(kennung);
        if (beimAbbau) f();
      };
      const kennung = global.setTimeout(() => {
        const i = this.aufraeumer.indexOf(aufraeumen);
        if (i >= 0) this.aufraeumer.splice(i, 1);
        f();
      }, ms);
      this.aufraeumer.push(aufraeumen);
    }

    /** Lädt `text` als Datei `name` herunter (Blob und Verweis mit download; geht auch bei file://). */
    herunterladen(name, text, mime) {
      const blob = new global.Blob([text], { type: mime || 'application/json' });
      const adresse = global.URL.createObjectURL(blob);
      const verweis = h('a', { href: adresse, download: name, hidden: true });
      this.wurzel.append(verweis);
      verweis.click();
      verweis.remove();
      this._frist(() => global.URL.revokeObjectURL(adresse), 4000, true);
    }

    /** Merkt, dass gerade ein Herunterladen begonnen hat; nur dann gilt ein gemeldeter Verstoß als dessen Folge. */
    merkeSpeichern() { this.speichernSeit = Date.now(); }

    // Unter der Inhaltsrichtlinie von moocp (default-src 'none', kein frame-src) blockiert Firefox vermutlich die blob:-Adresse
    // des Verweises mit download (Mozilla-Fehler 1862553: im Rahmen wird sie gegen frame-src geprüft); gemessen ist das nicht.
    // Meldet der Browser kurz nach dem Herunterladen einen solchen Verstoß, ruft `beiVerstoss(ereignis)` der Editor auf, der
    // dann einen Fehler statt „wird heruntergeladen“ zeigt. Ohne gemeldeten Verstoß ändert sich nichts. Der Browser meldet den
    // Verstoß an jeden Hörer der Seite; nur die Instanz, die gerade ein Herunterladen begonnen hat (`speichernSeit`), reagiert.
    beobachteVerstoss(beiVerstoss) {
      const nachVerstoss = (ereignis) => {
        if (!this.wurzel.isConnected) { document.removeEventListener('securitypolicyviolation', nachVerstoss); return; }
        if (!this.speichernSeit || Date.now() - this.speichernSeit > 5000) return;
        if (String((ereignis && ereignis.blockedURI) || '').indexOf('blob') !== 0) return;
        this.speichernSeit = 0;
        beiVerstoss(ereignis);
      };
      document.addEventListener('securitypolicyviolation', nachVerstoss);
      this.aufraeumer.push(() => document.removeEventListener('securitypolicyviolation', nachVerstoss));
    }

    /** Öffnet die Dateiauswahl `dateiWahl` (ein verstecktes Eingabefeld); geht das nicht, ruft sie `beiFehler()`. */
    waehleDatei(dateiWahl, beiFehler) {
      try { dateiWahl.click(); } catch (fehler) { beiFehler(); }
    }

    /** Kopiert `text` über ein verstecktes, markiertes Textfeld (execCommand); gibt zurück, ob der Browser es erlaubt hat. */
    kopiereMitMarkierung(text) {
      const wurzel = this.wurzel;
      const feld = h('textarea', { class: 'le-zwischenfeld', readonly: true, 'aria-hidden': 'true', tabindex: '-1' });
      feld.value = text;
      wurzel.append(feld);
      let ok = false;
      try {
        feld.focus({ preventScroll: true });
        feld.select();
        feld.setSelectionRange(0, text.length);
        ok = document.execCommand('copy') === true;
      } catch (fehler) { ok = false; }
      feld.remove();
      wurzel.focus({ preventScroll: true });
      return ok;
    }

    /** Letzter Rückweg beim Kopieren: ein Fenster mit dem markierten Stand für Strg+C. */
    oeffneKopierDialog(text, titel, beiKopiert) {
      const dialoge = this.dialoge;
      const feld = h('textarea', { class: 'le-feld le-stand-text', rows: '5', readonly: true, spellcheck: 'false', 'aria-label': 'Text zum Kopieren' });
      feld.value = text;
      feld.addEventListener('focus', () => feld.select());
      // Erst nach dem Kopieren schließen: sonst verschwindet die Markierung, bevor der Browser sie liest.
      feld.addEventListener('copy', () => this._frist(() => { dialoge.schliesse(); beiKopiert(); }, 0, false));
      const zu = h('button', { type: 'button', class: 'le-knopf', text: 'Schließen' });
      zu.addEventListener('click', () => dialoge.schliesse());
      dialoge.oeffne(titel, h('div', { class: 'le-dialog-inhalt' },
        h('p', { class: 'le-frage-text', text: 'Der Browser erlaubt das Kopieren hier nicht von selbst. Der Text ist markiert: mit Strg+C kopieren.' }),
        feld, h('div', { class: 'le-form-knoepfe' }, zu)), true);
      feld.focus({ preventScroll: true });
      feld.select();
    }

    /** Kopiert `text`: clipboard.writeText, sonst execCommand über ein verstecktes Feld, zuletzt das Fenster `titel`. */
    kopiereText(text, titel, fertig) {
      const ohneSchnittstelle = () => { if (this.kopiereMitMarkierung(text)) fertig(); else this.oeffneKopierDialog(text, titel, fertig); };
      const ablage = global.navigator && global.navigator.clipboard;
      if (!ablage || typeof ablage.writeText !== 'function') { ohneSchnittstelle(); return; }
      let versprechen;
      try { versprechen = ablage.writeText(text); } catch (fehler) { ohneSchnittstelle(); return; }
      Promise.resolve(versprechen).then(fertig, ohneSchnittstelle);
    }

    /**
     * Rückweg beim Laden: ein Fenster mit einem Feld, in das Strg+V den Stand einfügt. `lade(text)` lädt ihn und gibt
     * { ok, meldung } zurück; bei einem Misserfolg steht die Meldung im Fenster. `angezeigteSeite` wie bei
     * `ablage.dateiEintraegeZwischenablage`.
     */
    oeffneEinfuegeDialog(lade, angezeigteSeite) {
      const dialoge = this.dialoge;
      const feld = h('textarea', { class: 'le-feld le-stand-text', rows: '5', spellcheck: 'false', 'aria-label': 'Stand zum Einfügen', placeholder: 'Hier mit Strg+V einfügen' });
      const meldungZeile = h('p', { class: 'le-form-hinweis', role: 'status' });
      const laden = () => {
        const r = lade(feld.value);
        if (r.ok) dialoge.schliesse(); else meldungZeile.textContent = r.meldung;
      };
      // Eingefügt wird gleich geladen: Es ist der einzige Schritt, den die Person hier noch tun muss.
      feld.addEventListener('paste', () => this._frist(laden, 0, false));
      const ok = h('button', { type: 'button', class: 'le-knopf le-knopf-ok', text: 'Laden' });
      ok.addEventListener('click', laden);
      const zu = h('button', { type: 'button', class: 'le-knopf', text: 'Abbrechen' });
      zu.addEventListener('click', () => dialoge.schliesse());
      dialoge.oeffne('Aus Zwischenablage laden', h('div', { class: 'le-dialog-inhalt' },
        h('p', { class: 'le-frage-text', text: 'Drücke Strg+V. ' + (angezeigteSeite ? 'Der kopierte Stand ersetzt dann die angezeigte Seite.' : 'Deine kopierte Lösung wird dann geladen.') }),
        feld, meldungZeile, h('div', { class: 'le-form-knoepfe' }, ok, zu)), true);
      feld.focus({ preventScroll: true });
    }
  }

  EditorTeile.ablage = { standAlsText, standAlsSkript, seiteAlsHtml, dateiEintraegeLoesung, dateiEintraegeZwischenablage };
  EditorTeile.AblageOberflaeche = AblageOberflaeche;
})(typeof window !== 'undefined' ? window : globalThis);
