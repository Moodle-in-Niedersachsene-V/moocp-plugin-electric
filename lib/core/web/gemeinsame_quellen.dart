/// Die gemeinsamen Editor-Dateien unter `web/`, in der Reihenfolge, in der sie
/// vor dem Editor einer Aufgabenart geladen werden. Die einzige Liste in Dart:
/// Wer Editor-Quellen zusammensetzt ([StackQuellen.editor]), liest sie hier.
/// Die beiden Seiten `erstellen.html` und `docs/images/quelle/szene.html`
/// führen dieselben Dateien als Skript-Tags auf.
const gemeinsameEditorDateien = <String>[
  'gemeinsam/editor/grund.js',
  'gemeinsam/editor/dom.js',
  'gemeinsam/editor/verlauf.js',
  'gemeinsam/editor/seiten.js',
  'gemeinsam/editor/debug.js',
  'gemeinsam/editor/ablage.js',
  'gemeinsam/editor/menue.js',
  'gemeinsam/editor/dialog.js',
  'gemeinsam/editor/ansicht.js',
  'gemeinsam/editor/auswahl.js',
  'gemeinsam/editor/leiste.js',
];

/// Die gemeinsamen Stile unter `web/`, in der Reihenfolge, in der sie vor dem
/// Stil einer Aufgabenart gelten ([StackQuellen.editorCss] liest sie hier). Die
/// beiden Seiten verweisen mit je einem `link` auf dieselben Dateien.
const gemeinsameEditorStile = <String>['gemeinsam/editor/teile.css'];
