/*
 * Zoom und Ausschnitt einer Zeichenfläche (global EditorTeile.Ansicht): Bildschirmposition → Modellkoordinaten,
 * Zoomen auf einen Punkt, Einpassen und das Strg+Mausrad. Die Fläche ist ein scrollbarer Behälter (`flaeche`) um eine
 * SVG-Zeichnung (`svg`). Wird nach grund.js geladen (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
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
    constructor(flaeche, svg, { zeichne, inhalt, rand, zoomMin }) {
      this.flaeche = flaeche;
      this.svg = svg;
      this.zeichne = zeichne;
      this.inhalt = inhalt;
      this.rand = rand;
      this.zoomMin = zoomMin || Ansicht.ZOOM_MIN;
      this.zoom = 1;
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

  EditorTeile.Ansicht = Ansicht;
})(typeof window !== 'undefined' ? window : globalThis);
