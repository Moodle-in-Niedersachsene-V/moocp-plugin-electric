/*
 * Etwas aus der Leiste eines Editors auf die Fläche holen (global EditorTeile.leistenzug): ziehen oder anklicken (auch mit
 * Enter und Leertaste) und dann klicken. Solange der Zeiger über der Fläche steht, zeigt die Fläche selbst blass, was dort
 * landet; außerhalb hängt ein Geist am Zeiger. Was ein Eintrag ist, wo er landen darf, wie er aussieht und auf welchem
 * Raster er sitzt, weiß nur der Editor und gibt es hinein. Läuft nur im Browser; wird nach dom.js geladen (Reihenfolge:
 * lib/core/web/gemeinsame_quellen.dart).
 *
 *   EditorTeile.leistenzug.eintragsKnopf(o)  der Knopf eines Eintrags (siehe dort)
 *   EditorTeile.leistenzug.baue(o)   hängt die Hörer an `o.leiste` an; o:
 *     leiste, flaeche, wurzel  Elemente: Leiste, rollbare Zeichenfläche, Wurzel des Editors (bekommt Fokus und Geist)
 *     eintragVon(ziel)         null oder { eintrag, knopf } zum Ziel eines Ereignisses in der Leiste
 *     gewaehlt()               der angeklickte Eintrag, der auf einen Klick in die Fläche wartet, sonst null
 *     klick(eintrag)           der Eintrag wurde angeklickt statt gezogen
 *     setze(eintrag, p)        der Eintrag wurde über der Fläche losgelassen, `p` in deren Koordinaten
 *     gesperrt()               true, wenn gerade nichts gesetzt werden darf
 *     menueZu()                schließt ein offenes Menü
 *     meldungWeg()             nimmt die Meldung der Statuszeile weg
 *     punkt(e)                 Koordinaten der Fläche zu einem Zeigerereignis
 *     geist(eintrag)           { element, breite, hoehe } in Bildschirmpixeln
 *     vorschau(eintrag, p)     was die Fläche blass zeichnet, oder null
 *     zeichneVorschau()        die Vorschau der Fläche neu zeichnen
 *     status()                 die Statuszeile während des Zugs neu schreiben
 *     aktualisiere()           die Anzeige nach einem Zug ohne Ergebnis neu schreiben
 *
 *   Ergebnis:
 *     zieht()                  läuft gerade ein Zug aus der Leiste?
 *     vorschau()               Ergebnis von o.vorschau an der gemerkten Stelle, sonst null
 *     zeigeVorschau(e, p)      merkt, dass der Zeiger mit dem Eintrag e bei p steht, und zeigt die Vorschau
 *     entferneVorschau()       nimmt die Vorschau wieder weg
 *     vergiss()                vergisst die Stelle, ohne neu zu zeichnen (vor dem Setzen)
 *     brichAb()                bricht einen Zug ab, ohne etwas zu setzen (Esc)
 *     verwirf()                vergisst den Zug ohne jede Folge (der Editor baut sich gerade um)
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { h, fange } = EditorTeile.dom;
  /** So weit muss der Zeiger in der Leiste gezogen sein, bevor aus einem Druck ein Ziehen wird (Bildschirmpixel). */
  const ZIEH_PX = 5;

  /**
   * Der Knopf eines Eintrags der Leiste: `bild` (das Mini-Symbol) und sein Name; `daten` sind die Attribute, an denen der
   * Editor den Eintrag wiedererkennt, `klasse` seine eigene Klasse neben der gemeinsamen.
   */
  function eintragsKnopf({ klasse, daten, titel, name, bild }) {
    return h('button', Object.assign({ type: 'button', class: klasse ? 'le-eintrag ' + klasse : 'le-eintrag', title: titel }, daten),
      bild, h('span', { class: 'le-eintragtext', text: name }));
  }

  function baue(o) {
    /** Laufender Zug: { eintrag, zeiger, x0, y0, geist }, sonst null. */
    let zug = null;
    /** Wo der Zeiger mit welchem Eintrag über der Fläche steht: { eintrag, punkt }, sonst null. */
    let stelle = null;

    const zeigeBeides = () => { o.zeichneVorschau(); o.status(); };

    function zeigeVorschau(eintrag, p) {
      stelle = { eintrag: eintrag, punkt: p };
      zeigeBeides();
    }

    function entferneVorschau() {
      if (!stelle) return;
      stelle = null;
      zeigeBeides();
    }

    // Die Lage wird erst beim Zeichnen bestimmt: Sie folgt so auch einem Inhalt, der sich unter dem ruhenden Zeiger ändert.
    function vorschau() {
      const aktiv = zug ? zug.eintrag : o.gewaehlt();
      if (!stelle || stelle.eintrag !== aktiv) return null;
      return o.vorschau(stelle.eintrag, stelle.punkt);
    }

    function ueberFlaeche(e) {
      const r = o.flaeche.getBoundingClientRect();
      return e.clientX >= r.left && e.clientX < r.left + o.flaeche.clientWidth && e.clientY >= r.top && e.clientY < r.top + o.flaeche.clientHeight;
    }

    function verwirf() {
      if (zug && zug.geist) zug.geist.element.remove();
      zug = null;
    }

    function beende(e, abbruch) {
      const z = zug;
      if (!z || z.zeiger !== e.pointerId) return;
      zug = null;
      if (z.geist) {
        z.geist.element.remove();
        const setzen = !abbruch && ueberFlaeche(e);
        stelle = null;
        if (setzen) { o.setze(z.eintrag, o.punkt(e)); return; }
        o.zeichneVorschau();
        o.aktualisiere();
      } else if (!abbruch) {
        stelle = null;
        o.klick(z.eintrag);
      }
    }

    o.leiste.addEventListener('pointerdown', (e) => {
      const treffer = o.eintragVon(e.target);
      if (!treffer || o.gesperrt() || (e.pointerType === 'mouse' && e.button !== 0)) return;
      e.preventDefault();                       // kein Textmarkieren, kein Bildziehen
      o.wurzel.focus({ preventScroll: true });
      o.menueZu();
      o.meldungWeg();
      fange(treffer.knopf, e);
      stelle = null;
      zug = { eintrag: treffer.eintrag, zeiger: e.pointerId, x0: e.clientX, y0: e.clientY, geist: null };
    });
    o.leiste.addEventListener('pointermove', (e) => {
      const z = zug;
      if (!z || z.zeiger !== e.pointerId) return;
      if (!z.geist && Math.hypot(e.clientX - z.x0, e.clientY - z.y0) > ZIEH_PX) {
        z.geist = o.geist(z.eintrag);
        o.wurzel.appendChild(z.geist.element);
      }
      if (!z.geist) return;
      const g = z.geist;
      g.element.style.left = (e.clientX - g.breite / 2) + 'px';
      g.element.style.top = (e.clientY - g.hoehe / 2) + 'px';
      // Über der Fläche steht statt des Geists das Symbol selbst an der Stelle, an der es landet.
      const drin = ueberFlaeche(e);
      g.element.hidden = drin;
      if (drin) zeigeVorschau(z.eintrag, o.punkt(e));
      else entferneVorschau();
    });
    o.leiste.addEventListener('pointerup', (e) => beende(e, false));
    o.leiste.addEventListener('pointercancel', (e) => beende(e, true));
    o.leiste.addEventListener('keydown', (e) => {
      const treffer = o.eintragVon(e.target);
      if (treffer && !o.gesperrt() && (e.key === 'Enter' || e.key === ' ')) {
        e.preventDefault();
        o.meldungWeg();
        stelle = null;
        o.klick(treffer.eintrag);
      }
    });

    return {
      zieht: () => !!zug,
      vorschau,
      zeigeVorschau,
      entferneVorschau,
      vergiss: () => { stelle = null; },
      brichAb: () => { if (zug) beende({ pointerId: zug.zeiger }, true); },
      verwirf,
    };
  }

  EditorTeile.leistenzug = { baue, eintragsKnopf };
})(typeof window !== 'undefined' ? window : globalThis);
