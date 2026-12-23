/*
 * Die Leiste mit den Bauteilen der Bibliothek im Stromlaufplan-Editor (global PlanPalette): Aufbau, Ziehen aus der Leiste auf
 * die Fläche, Anklicken und Setzen. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort);
 * läuft nur im Browser.
 *
 *   PlanPalette.baue(k)   baut die Leiste und hängt die Hörer an; gibt zurück:
 *     rahmen              das Element der Leiste
 *     eintraege           die Einträge { schluessel, typ, felder, name, titel, knopf }
 *     platziere(e, p)     setzt ein Bauteil des Eintrags e bei p (Plankoordinaten), wählt es und fragt bei einem Kontakt, wozu er gehört
 *     zeigeVorschau(e, p) merkt, dass der Zeiger mit dem Eintrag e bei p steht, und zeichnet die Vorschau samt Statuszeile
 *     entferneVorschau()  nimmt die Vorschau wieder weg
 *     vorschau()          null oder { knoten, fuehrung, grund }: das Symbol an der Stelle, an die `platziere` das Bauteil
 *                         setzen würde, die Hilfslinie dazu und, wenn die Stelle abgelehnt würde, der Satz dazu (sonst null;
 *                         das Symbol ist dann rot wie ein verschobenes Bauteil); nur solange der Eintrag gezogen oder
 *                         angeklickt ist
 *     brichZiehenAb()     bricht ein Ziehen aus der Leiste ab, ohne etwas zu setzen (Esc)
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const Symbole = global.PlanSymbole;
  const Einrasten = global.PlanEinrasten;
  const Beschriftung = global.PlanBeschriftung;
  const EditorTeile = global.EditorTeile;
  if (!Bib || !Symbole || !Einrasten || !Beschriftung || !EditorTeile || !EditorTeile.dom) {
    throw new Error('PlanPalette: PlanBibliothek, PlanSymbole, PlanEinrasten, PlanBeschriftung und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h, s, fange } = EditorTeile.dom;
  /** So weit muss der Zeiger in der Leiste gezogen sein, bevor aus einem Druck ein Ziehen wird (Bildschirmpixel). */
  const LEISTE_ZIEH_PX = 5;

  /** Die Einträge der Leiste: je Typ der Bibliothek einer, bei Schienen je Leiter einer (sie unterscheiden sich nur im Feld `leiter`). */
  function eintraegeDerGruppe(typen) {
    const liste = [];
    typen.forEach((e) => {
      const varianten = e.typ === 'schiene' ? Bib.LEITER.map((l) => ({ name: l, felder: { leiter: l }, titel: 'Schiene ' + l })) : [{ name: e.name, felder: {}, titel: e.name }];
      varianten.forEach((v) => liste.push({ schluessel: e.typ + (v.felder.leiter ? ':' + v.felder.leiter : ''), typ: e.typ, felder: v.felder, name: v.name, titel: v.titel }));
    });
    return liste;
  }

  /** Der Knopf eines Eintrags mit dem Mini-Symbol, auf `maxPx` Bildschirmpixel an der längsten Seite verkleinert. */
  function eintragsKnopf(eintrag, maxPx) {
    const mass = Symbole.paletteMass(eintrag.typ);
    const faktor = Math.min(1, maxPx / mass.breite, maxPx / mass.hoehe);
    const mini = s('svg', { class: 'sp-mini', viewBox: '0 0 ' + mass.breite + ' ' + mass.hoehe, width: Math.ceil(mass.breite * faktor), height: Math.ceil(mass.hoehe * faktor) }, Symbole.palette(eintrag.typ));
    return h('button', { type: 'button', class: 'sp-eintrag', 'data-schluessel': eintrag.schluessel, title: eintrag.titel + ' (ziehen oder anklicken)' },
      h('span', { class: 'sp-mini-feld' }, mini), h('span', { class: 'sp-eintragtext', text: eintrag.name }));
  }

  function baue(k) {
    /** Wo der Zeiger mit welchem Eintrag über der Fläche steht: { eintrag, punkt }, sonst null. */
    let setzen = null;
    const leiste = h('div', { class: 'sp-bausteine-innen' });
    const eintraege = [];
    Bib.gruppen().forEach((name) => {
      const typen = Bib.typenDerGruppe(name);
      if (!typen.length) return;
      leiste.append(h('div', { class: 'sp-gruppe', text: name }));
      eintraegeDerGruppe(typen).forEach((eintrag) => {
        eintrag.knopf = eintragsKnopf(eintrag, k.masse.LEISTE_PX);
        eintraege.push(eintrag);
        leiste.append(eintrag.knopf);
      });
    });
    const rahmen = h('div', { class: 'sp-bausteine' }, leiste);

    // ---------------- Setzen ----------------
    /**
     * Was ein neues Bauteil an Beschriftung mitbekommt: Wo die Stufe „automatisch“ gilt (und im Erstellmodus immer)
     * Kennzeichen und Bezeichnungen nach den Regeln, sonst nichts. Ein Kontakt bekommt das Kennzeichen des zuletzt
     * gesetzten Betriebsmittels; welches er meint, fragt `fragePassendes` bei der Stufe „automatisch“.
     */
    const startwerte = (typ) => Beschriftung.startwerte(k.modell.bauteile, typ, k.stufen(), k.erstellen);

    /** Stufe „automatisch“: Ein Kontakt fragt „gehört zu“; ohne Betriebsmittel im Plan sagt die Statuszeile, was fehlt. */
    function fragePassendes(id) {
      const b = k.bauteilMitId(id);
      const e = b ? Bib.eintrag(b.typ) : null;
      if (!e || e.rolle !== 'kontakt' || e.antrieb !== null || k.stufen().kennzeichen !== 'automatisch') return;
      if (Beschriftung.gehoertZuKandidaten(k.modell.bauteile).length > 0) k.eigenschaften.oeffne(id);
      else k.zeigeMeldung('Der Kontakt gehört zu einem Betriebsmittel, das es im Plan noch nicht gibt. Setze zuerst die Spule oder den Taster, dann wählst du es unter „Gehört zu“.', false);
    }

    /** Wo und mit welchen Anfangswerten das Bauteil entsteht; Vorschau und Setzen fragen beide hier. */
    function entwurf(eintrag, p) {
      const lage = Einrasten.platzLage(k.modell.bauteile, eintrag, p);
      return { lage: lage, felder: Object.assign({}, eintrag.felder, startwerte(eintrag.typ)) };
    }

    function platziere(eintrag, p) {
      const { lage, felder } = entwurf(eintrag, p);
      k.platzEintrag = null;
      setzen = null;
      const r = k.modell.legeAn(eintrag.typ, lage.x, lage.y, felder);
      if (!k.ergebnisAnzeigen(r)) { k.zeichneVorschau(); k.aktualisiereAnzeige(); return; }
      k.waehle([r.id]);
      k.geaendert();
      fragePassendes(r.id);
    }

    function zeigeVorschau(eintrag, p) {
      setzen = { eintrag: eintrag, punkt: p };
      k.zeichneVorschau();
      k.statusZeile.textContent = k.statusText();
    }

    function entferneVorschau() {
      if (!setzen) return;
      setzen = null;
      k.zeichneVorschau();
      k.statusZeile.textContent = k.statusText();
    }

    /** Das blasse Symbol; an einer abgelehnten Stelle mit denselben Klassen wie ein Bauteil, das beim Verschieben rot wird. */
    function vorschauKnoten(b, grund) {
      const symbol = Symbole.zeichne(b, {});
      if (!grund) return s('g', { class: 'sp-setzvorschau' }, symbol);
      symbol.classList.add('sp-ausgewaehlt');
      const kb = Symbole.begrenzung(b);
      const halo = s('rect', { class: 'sp-halo', x: kb.x1 - 4, y: kb.y1 - 4, width: kb.x2 - kb.x1 + 8, height: kb.y2 - kb.y1 + 8 });
      return s('g', { class: 'sp-setzvorschau sp-ungueltig' }, halo, symbol);
    }

    // Die Lage wird erst beim Zeichnen bestimmt: Sie folgt so auch einem Plan, der sich unter dem ruhenden Zeiger ändert.
    function vorschau() {
      const aktiv = k.leistenZug ? k.leistenZug.eintrag : k.platzEintrag;
      if (!setzen || setzen.eintrag !== aktiv) return null;
      const { lage, felder } = entwurf(setzen.eintrag, setzen.punkt);
      const neu = k.modell.neuesBauteil(setzen.eintrag.typ, lage.x, lage.y, felder);
      if (!neu.ok) return null;
      const grund = k.modell.platzFehler(neu.bauteil);
      return { knoten: vorschauKnoten(neu.bauteil, grund), fuehrung: lage.fuehrung, grund: grund };
    }

    // ---------------- Ziehen und Anklicken ----------------
    function geistFuer(eintrag) {
      const mass = Symbole.paletteMass(eintrag.typ);
      const geist = h('div', { class: 'sp-geist' }, s('svg', { viewBox: '0 0 ' + mass.breite + ' ' + mass.hoehe, width: mass.breite, height: mass.hoehe }, Symbole.palette(eintrag.typ)));
      k.wurzel.appendChild(geist);
      return geist;
    }

    function imFlaechenbereich(e) {
      const r = k.flaeche.getBoundingClientRect();
      return e.clientX >= r.left && e.clientX < r.left + k.flaeche.clientWidth && e.clientY >= r.top && e.clientY < r.top + k.flaeche.clientHeight;
    }

    function waehlePlatzEintrag(eintrag) {
      k.platzEintrag = k.platzEintrag === eintrag ? null : eintrag;
      setzen = null;
      k.zeichneVorschau();
      k.aktualisiereAnzeige();
    }

    const eintragVon = (ziel) => {
      const knopf = ziel.closest ? ziel.closest('.sp-eintrag') : null;
      return knopf ? eintraege.find((x) => x.knopf === knopf) || null : null;
    };

    leiste.addEventListener('pointerdown', (e) => {
      const eintrag = eintragVon(e.target);
      if (!eintrag || k.lesen || k.sim || (e.pointerType === 'mouse' && e.button !== 0)) return;
      e.preventDefault();
      k.wurzel.focus({ preventScroll: true });
      k.schliesseMenue();
      k.status.meldung = '';
      fange(eintrag.knopf, e);
      setzen = null;
      k.leistenZug = { eintrag: eintrag, zeiger: e.pointerId, x0: e.clientX, y0: e.clientY, geist: null };
    });

    leiste.addEventListener('pointermove', (e) => {
      const z = k.leistenZug;
      if (!z || z.zeiger !== e.pointerId) return;
      if (!z.geist && Math.hypot(e.clientX - z.x0, e.clientY - z.y0) > LEISTE_ZIEH_PX) z.geist = geistFuer(z.eintrag);
      if (!z.geist) return;
      const mass = Symbole.paletteMass(z.eintrag.typ);
      z.geist.style.left = (e.clientX - mass.breite / 2) + 'px';
      z.geist.style.top = (e.clientY - mass.hoehe / 2) + 'px';
      // Über der Fläche steht statt des Geists das Symbol selbst an der Stelle, an der es landet.
      const ueberFlaeche = imFlaechenbereich(e);
      z.geist.hidden = ueberFlaeche;
      if (ueberFlaeche) zeigeVorschau(z.eintrag, k.punkt(e));
      else entferneVorschau();
    });

    const leistenEnde = (e, abbruch) => {
      const z = k.leistenZug;
      if (!z || z.zeiger !== e.pointerId) return;
      k.leistenZug = null;
      if (z.geist) {
        z.geist.remove();
        if (!abbruch && imFlaechenbereich(e)) { platziere(z.eintrag, k.punkt(e)); return; }
        setzen = null;
        k.zeichneVorschau();
        k.aktualisiereAnzeige();
      } else if (!abbruch) {
        waehlePlatzEintrag(z.eintrag);
      }
    };
    function brichZiehenAb() {
      if (k.leistenZug) leistenEnde({ pointerId: k.leistenZug.zeiger }, true);
    }
    leiste.addEventListener('pointerup', (e) => leistenEnde(e, false));
    leiste.addEventListener('pointercancel', (e) => leistenEnde(e, true));
    leiste.addEventListener('keydown', (e) => {
      const eintrag = eintragVon(e.target);
      if (eintrag && !k.lesen && !k.sim && (e.key === 'Enter' || e.key === ' ')) {
        e.preventDefault();
        k.status.meldung = '';
        waehlePlatzEintrag(eintrag);
      }
    });

    return { rahmen, eintraege, platziere, zeigeVorschau, entferneVorschau, vorschau, brichZiehenAb };
  }

  global.PlanPalette = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
