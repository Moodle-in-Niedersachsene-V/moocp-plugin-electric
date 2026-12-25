/*
 * Zoom und Ausschnitt einer Zeichenfläche (global EditorTeile.Ansicht): Bildschirmposition → Modellkoordinaten,
 * Zoomen auf einen Punkt, Einpassen und das Strg+Mausrad. Die Fläche ist ein scrollbarer Behälter (`flaeche`) um eine
 * SVG-Zeichnung (`svg`). Wird nach dom.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const { klemme } = EditorTeile;

  class Ansicht {
    /**
     * `zeichne()` zeichnet nach einer Änderung von `zoom` neu; `inhalt()` liefert die Ausdehnung { x, y } der Zeichnung
     * in Modellpixeln; `rand` ist der Abstand, den Einpassen rundherum lässt; `zoomMin` (freiwillig) ersetzt ZOOM_MIN.
     */
    constructor(flaeche, svg, { zeichne, inhalt, rand, zoomMin, welt, muster, raster }) {
      this.flaeche = flaeche;
      this.svg = svg;
      this.zeichne = zeichne;
      this.inhalt = inhalt;
      this.rand = rand;
      this.zoomMin = zoomMin || Ansicht.ZOOM_MIN;
      this.welt = welt;
      this.muster = muster;
      this.raster = raster;
      this.zoom = 1;
    }

    /**
     * Passt nach jedem Zeichnen die Zeichnung an ihren Inhalt `groesse` { x, y } (Modellpixel) und den Zoom an: Größe der
     * SVG-Zeichnung, Maßstab der Gruppe `welt` und Weite des Rasters `muster`, das beim Verkleinern nur jeden zweiten
     * Punkt zeigt.
     */
    passeGroesseAn(groesse) {
      this.svg.setAttribute('width', Math.ceil(groesse.x * this.zoom));
      this.svg.setAttribute('height', Math.ceil(groesse.y * this.zoom));
      this.welt.setAttribute('transform', 'scale(' + this.zoom + ')');
      const schritt = (this.zoom >= 0.6 ? this.raster : 2 * this.raster) * this.zoom;
      this.muster.setAttribute('width', schritt);
      this.muster.setAttribute('height', schritt);
    }

    /** Bildschirmposition → Modellkoordinaten (berücksichtigt Scrollen und Zoom). */
    punkt(e) {
      const r = this.svg.getBoundingClientRect();
      return { x: (e.clientX - r.left) / this.zoom, y: (e.clientY - r.top) / this.zoom };
    }

    /** Setzt den Zoom so, dass der Modellpunkt unter dem Anker (Bildschirmposition) stehen bleibt. */
    setzeZoom(neu, ankerX, ankerY) {
      const flaeche = this.flaeche;
      neu = klemme(neu, this.zoomMin, Ansicht.ZOOM_MAX);
      if (Math.abs(neu - this.zoom) < 1e-6) return;
      const r = flaeche.getBoundingClientRect();
      const ox = ankerX === undefined ? flaeche.clientWidth / 2 : ankerX - r.left;
      const oy = ankerY === undefined ? flaeche.clientHeight / 2 : ankerY - r.top;
      const mx = (flaeche.scrollLeft + ox) / this.zoom, my = (flaeche.scrollTop + oy) / this.zoom;
      this.zoom = neu;
      this.zeichne();
      flaeche.scrollLeft = mx * this.zoom - ox;
      flaeche.scrollTop = my * this.zoom - oy;
    }

    /**
     * Wählt Zoom und Ausschnitt so, dass die ganze Schaltung sichtbar ist. Mit `nurBreite` zählt nur
     * die Breite und es wird höchstens verkleinert (beim Laden: kein waagerechtes Scrollen).
     */
    einpassen(nurBreite) {
      const { ZOOM_MAX, ZOOM_EINPASSEN_MAX } = Ansicht;
      const { zoomMin } = this;
      const flaeche = this.flaeche;
      if (!flaeche.clientWidth || !flaeche.clientHeight) return;     // Editor ist nicht sichtbar
      const inhalt = this.inhalt();
      const breite = inhalt.x + this.rand, hoehe = inhalt.y + this.rand;
      const rechne = () => {
        let z = flaeche.clientWidth / breite;
        if (!nurBreite) z = Math.min(z, flaeche.clientHeight / hoehe);
        return klemme(Math.min(z, nurBreite ? 1 : ZOOM_EINPASSEN_MAX), zoomMin, ZOOM_MAX);
      };
      this.zoom = rechne();
      this.zeichne();
      // Erscheint durch das Verkleinern eine senkrechte Bildlaufleiste, ist die Fläche schmaler geworden.
      for (let i = 0; i < 2 && flaeche.scrollWidth > flaeche.clientWidth + 1 && this.zoom > zoomMin; i++) {
        this.zoom = klemme(Math.min(this.zoom, rechne()) * 0.97, zoomMin, ZOOM_MAX);
        this.zeichne();
      }
      flaeche.scrollLeft = 0; flaeche.scrollTop = 0;
    }

    /** Strg+Mausrad zoomt auf den Mauszeiger; ohne Strg scrollt die Fläche wie gewohnt. Als Hörer mit `{ passive: false }` eintragen. */
    rad(e) {
      if (!e.ctrlKey) return;
      e.preventDefault();
      const delta = e.deltaMode === 1 ? e.deltaY * 33 : e.deltaY;
      this.setzeZoom(this.zoom * Math.exp(-delta * 0.0015), e.clientX, e.clientY);
    }
  }

  Ansicht.ZOOM_MIN = 0.4;
  Ansicht.ZOOM_MAX = 3;
  Ansicht.ZOOM_EINPASSEN_MAX = 1.5;   // „Einpassen“ vergrößert höchstens so weit

  /** Das Raster der Zeichenfläche als SVG-Muster: ein Punkt der Klasse `klasse` alle `raster` Modellpixel. */
  function rastermuster(id, raster, klasse) {
    const { s } = EditorTeile.dom;
    return s('pattern', { id, width: raster, height: raster, patternUnits: 'userSpaceOnUse' },
      s('circle', { class: klasse, cx: 0.5, cy: 0.5, r: 0.7 }));
  }

  EditorTeile.Ansicht = Ansicht;
  EditorTeile.rastermuster = rastermuster;
})(typeof window !== 'undefined' ? window : globalThis);
