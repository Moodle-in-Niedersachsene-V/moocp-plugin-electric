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
];
