/*
 * Die Bearbeitungstasten beider Editoren (global EditorTeile.tasten): Strg+Z, Strg+Umschalt+Z, Strg+Y, Strg+A,
 * Entf/Rücktaste, Pfeiltasten, Enter und Esc. Wann eine Taste gar nicht beim Bearbeiten ankommt (Menü, Fenster,
 * Simulation, Eingabefelder), prüft der Editor vorher. Läuft nur im Browser; wird nach grund.js geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 *
 *   EditorTeile.tasten.bearbeite(e, o)   o:
 *     zieht              ob gerade mit dem Zeiger gezogen wird; dann wirkt nur Esc
 *     brichAb()          Esc während des Ziehens
 *     zurueck(), wieder(), waehleAlles(), loesche()
 *     gewaehlt()         ob etwas gewählt ist; sonst gehören die Pfeiltasten dem Browser (er rollt die Seite)
 *     flaechen           die Elemente, auf denen der Fokus liegen muss, damit Pfeiltasten und Enter wirken (nicht auf
 *                        einem Knopf, der sie selbst braucht)
 *     schritt            eine Rasterweite
 *     verschiebe(dx, dy) die Auswahl um einen Rasterschritt; ein Rückgängig-Schritt je Tastendruck
 *     eigenschaften()    was Enter öffnet: eine Funktion, oder null, wenn nicht genau ein Teil mit Eigenschaften gewählt ist
 *     esc()              Esc ohne Ziehen
 *     weitere            { Buchstabe: Funktion }: eigene Tasten des Editors ohne Strg und Alt (freiwillig)
 *
 *   EditorTeile.tasten.markiereNichts(e)   für Lesemodus und Simulation: Strg+A markiert nicht die ganze Seite (sonst
 *                      zöge das nächste Schieben die Markierung), außer in einem Eingabefeld.
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});
  const PFEILE = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] };

  function bearbeite(e, o) {
    const strg = e.ctrlKey || e.metaKey;
    const taste = e.key.toLowerCase();
    const weitere = o.weitere || {};
    const nimm = () => e.preventDefault();

    // Mitten im Ziehen überschriebe der nächste Zeigerschritt jede Änderung wieder; auch der Browser soll nichts tun.
    if (o.zieht) {
      if (taste === 'escape') { nimm(); o.brichAb(); }
      else if (e.key.length > 1 || strg || 'yza'.includes(taste) || Object.prototype.hasOwnProperty.call(weitere, taste)) nimm();
      return;
    }

    const aufFlaeche = o.flaechen.indexOf(e.target) >= 0;
    if (strg && taste === 'z') { nimm(); if (e.shiftKey) o.wieder(); else o.zurueck(); }
    else if (strg && taste === 'y') { nimm(); o.wieder(); }
    else if (strg && taste === 'a') { nimm(); o.waehleAlles(); }
    else if (taste === 'delete' || taste === 'backspace') { nimm(); o.loesche(); }
    else if (taste === 'escape') o.esc();
    else if (aufFlaeche && !strg && !e.altKey && PFEILE[e.key] && o.gewaehlt()) { nimm(); o.verschiebe(PFEILE[e.key][0] * o.schritt, PFEILE[e.key][1] * o.schritt); }
    else if (aufFlaeche && !strg && !e.altKey && taste === 'enter') {
      const oeffne = o.eigenschaften();
      if (oeffne) { nimm(); oeffne(); }
    } else if (!strg && !e.altKey && Object.prototype.hasOwnProperty.call(weitere, taste)) { nimm(); weitere[taste](); }
  }

  function markiereNichts(e) {
    const feld = e.target && /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName);
    if ((e.ctrlKey || e.metaKey) && !e.altKey && e.key.toLowerCase() === 'a' && !feld) e.preventDefault();
  }

  EditorTeile.tasten = { bearbeite, markiereNichts };
})(typeof window !== 'undefined' ? window : globalThis);
