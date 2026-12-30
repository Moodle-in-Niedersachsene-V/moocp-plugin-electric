/*
 * Die Leiste mit den Bauteilen der Bibliothek im Stromlaufplan-Editor (global PlanPalette): Aufbau, was beim Ziehen und
 * Anklicken (gemeinsam/editor/leistenzug.js) wo und wie erscheint, und Setzen. Wird von editor/editor.js geladen und mit dem Kontext des Editors gebaut (siehe dort);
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
 *     zieht()             läuft ein Zug aus der Leiste?
 *     brichZiehenAb()     bricht ein Ziehen aus der Leiste ab, ohne etwas zu setzen (Esc)
 *     verwirfZug()        vergisst den Zug ohne jede Folge (der Editor baut sich um)
 */
(function (global) {
  'use strict';

  const Bib = global.PlanBibliothek;
  const Symbole = global.PlanSymbole;
  const Einrasten = global.PlanEinrasten;
  const Beschriftung = global.PlanBeschriftung;
  const EditorTeile = global.EditorTeile;
  if (!Bib || !Symbole || !Einrasten || !Beschriftung || !EditorTeile || !EditorTeile.dom || !EditorTeile.leistenzug) {
    throw new Error('PlanPalette: PlanBibliothek, PlanSymbole, PlanEinrasten, PlanBeschriftung und die gemeinsamen Editor-Dateien müssen vorher geladen sein.');
  }
  const { h, s } = EditorTeile.dom;
  /** Die Einträge der Leiste: je angebotenem Typ der Bibliothek einer, bei Schienen je Leiter einer (sie unterscheiden sich nur im Feld `leiter`). */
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
    return EditorTeile.leistenzug.eintragsKnopf({
      klasse: 'sp-eintrag', daten: { 'data-schluessel': eintrag.schluessel }, titel: eintrag.titel + ' (ziehen oder anklicken)', name: eintrag.name,
      bild: h('span', { class: 'sp-mini-feld' }, mini),
    });
  }

  function baue(k) {
    const leiste = h('div', { class: 'le-bausteine-innen' });
    const eintraege = [];
    Bib.gruppen().forEach((name) => {
      const typen = Bib.angeboteneDerGruppe(name);
      if (!typen.length) return;
      leiste.append(h('div', { class: 'le-gruppe', text: name }));
      eintraegeDerGruppe(typen).forEach((eintrag) => {
        eintrag.knopf = eintragsKnopf(eintrag, k.masse.LEISTE_PX);
        eintraege.push(eintrag);
        leiste.append(eintrag.knopf);
      });
    });
    const rahmen = h('div', { class: 'le-bausteine sp-bausteine' }, leiste);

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
      zug.vergiss();
      const r = k.modell.legeAn(eintrag.typ, lage.x, lage.y, felder);
      if (!k.ergebnisAnzeigen(r)) { k.zeichneVorschau(); k.aktualisiereAnzeige(); return; }
      k.waehle([r.id]);
      k.geaendert();
      fragePassendes(r.id);
    }

    /** Das blasse Symbol; an einer abgelehnten Stelle mit denselben Klassen wie ein Bauteil, das beim Verschieben rot wird. */
    function vorschauKnoten(b, grund) {
      const symbol = Symbole.zeichne(b, {});
      if (!grund) return s('g', { class: 'le-setzvorschau' }, symbol);
      symbol.classList.add('sp-ausgewaehlt');
      const kb = Symbole.begrenzung(b);
      const halo = s('rect', { class: 'sp-halo', x: kb.x1 - 4, y: kb.y1 - 4, width: kb.x2 - kb.x1 + 8, height: kb.y2 - kb.y1 + 8 });
      return s('g', { class: 'le-setzvorschau le-ungueltig sp-ungueltig' }, halo, symbol);
    }

    /** Die blasse Vorschau an der Stelle, an die `platziere` das Bauteil setzen würde. */
    function vorschauBei(eintrag, p) {
      const { lage, felder } = entwurf(eintrag, p);
      const neu = k.modell.neuesBauteil(eintrag.typ, lage.x, lage.y, felder);
      if (!neu.ok) return null;
      const grund = k.modell.platzFehler(neu.bauteil);
      return { knoten: vorschauKnoten(neu.bauteil, grund), fuehrung: lage.fuehrung, grund: grund };
    }

    // ---------------- Ziehen und Anklicken ----------------
    function geistFuer(eintrag) {
      const mass = Symbole.paletteMass(eintrag.typ);
      const element = h('div', { class: 'le-geist' }, s('svg', { viewBox: '0 0 ' + mass.breite + ' ' + mass.hoehe, width: mass.breite, height: mass.hoehe }, Symbole.palette(eintrag.typ)));
      return { element: element, breite: mass.breite, hoehe: mass.hoehe };
    }

    function waehlePlatzEintrag(eintrag) {
      k.platzEintrag = k.platzEintrag === eintrag ? null : eintrag;
      k.zeichneVorschau();
      k.aktualisiereAnzeige();
    }

    const zug = EditorTeile.leistenzug.baue({
      leiste: leiste,
      // Fläche und Wurzel entstehen erst nach der Leiste.
      get flaeche() { return k.flaeche; },
      get wurzel() { return k.wurzel; },
      eintragVon: (ziel) => {
        const knopf = ziel.closest ? ziel.closest('.sp-eintrag') : null;
        const eintrag = knopf ? eintraege.find((x) => x.knopf === knopf) : null;
        return eintrag ? { eintrag: eintrag, knopf: knopf } : null;
      },
      gewaehlt: () => k.platzEintrag,
      klick: waehlePlatzEintrag,
      setze: platziere,
      gesperrt: () => k.lesen || !!k.sim,
      menueZu: () => k.schliesseMenue(),
      meldungWeg: () => { k.status.meldung = ''; },
      punkt: (e) => k.punkt(e),
      geist: geistFuer,
      vorschau: vorschauBei,
      zeichneVorschau: () => k.zeichneVorschau(),
      status: () => { k.statusZeile.textContent = k.statusText(); },
      aktualisiere: () => k.aktualisiereAnzeige(),
    });

    return {
      rahmen, eintraege, platziere,
      zeigeVorschau: zug.zeigeVorschau, entferneVorschau: zug.entferneVorschau, vorschau: zug.vorschau,
      zieht: zug.zieht, brichZiehenAb: zug.brichAb, verwirfZug: zug.verwirf,
    };
  }

  global.PlanPalette = { baue };
})(typeof window !== 'undefined' ? window : globalThis);
