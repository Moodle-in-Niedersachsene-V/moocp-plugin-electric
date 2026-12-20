/*
 * Reine Umwandlungen des gespeicherten Stands in Text, Skriptzeile und eigenständige HTML-Seite
 * (global EditorTeile.ablage). Welche Markierungen den Stand in der Seite einrahmen, wie die Skriptvariable heißt und wie
 * der Behälter der Seite heißt, gibt der Editor als `form` mit: { variable, anfang, ende, behaelterId }. Das Erzeugen
 * und Lesen eines Stands bleibt beim Editor, denn es hängt vom Format seiner Aufgabe ab. Wird nach grund.js geladen
 * (Reihenfolge: lib/core/web/gemeinsame_quellen.dart).
 */
(function (global) {
  'use strict';

  const EditorTeile = global.EditorTeile || (global.EditorTeile = {});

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

  EditorTeile.ablage = { standAlsText, standAlsSkript, seiteAlsHtml };
})(typeof window !== 'undefined' ? window : globalThis);
