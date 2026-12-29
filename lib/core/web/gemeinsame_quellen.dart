/// Der gemeinsame Kern mit der Sprache der Anforderungen unter `web/`.
const ausdruckDatei = 'gemeinsam/kern/ausdruck.js';

/// Der gemeinsame Kern mit der Auswertung samt Hash unter `web/`.
const auswertungDatei = 'gemeinsam/kern/auswertung.js';

/// Die gemeinsamen Kerne unter `web/` in der Reihenfolge, in der sie vor dem
/// Kern einer Aufgabenart geladen werden. Die einzige Liste in Dart: Wer Kerne
/// lädt, liest sie hier; die STACK-Frage der Logikaufgabe hängt je eine Datei
/// vor `logo-sim.js` und `logo-pruef.js` und nimmt deshalb die Namen. Ein
/// gemeinsamer Kern, den nur eine Aufgabenart braucht (`erkundung.js`), steht
/// nicht hier, sondern bei ihr.
const gemeinsameKernDateien = <String>[ausdruckDatei, auswertungDatei];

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
  'gemeinsam/editor/dateiablauf.js',
  'gemeinsam/editor/menue.js',
  'gemeinsam/editor/dialog.js',
  'gemeinsam/editor/ansicht.js',
  'gemeinsam/editor/auswahl.js',
  'gemeinsam/editor/leiste.js',
  'gemeinsam/editor/leistenzug.js',
  'gemeinsam/editor/zeigerzug.js',
  'gemeinsam/editor/tasten.js',
  'gemeinsam/editor/pruefrahmen.js',
];

/// Die Zeitfunktionen der Editoren unter `web/`, in Ladereihenfolge: nach
/// [gemeinsameEditorDateien] und vor den Dateien der Aufgabenart, [uhrStil] nach
/// [gemeinsameEditorStile]. Sie stehen nicht in jenen Listen, weil Frage und
/// Element der Logikaufgabe sie nicht tragen; der Plan-Editor lädt sie über
/// `planEditorDateien`, die beiden Seiten `erstellen.html` als Skript-Tags.
const zeitEditorDateien = <String>[
  'gemeinsam/kern/kalender.js',
  'gemeinsam/editor/zeitbasis.js',
  'gemeinsam/editor/uhr.js',
];
const uhrStil = 'gemeinsam/editor/uhr.css';

/// Das Abgeben aus dem Editor in der Aktivität Aufgabe. Es steht nur im Element
/// dafür, nach [gemeinsameEditorDateien] und vor den Dateien der Aufgabenart,
/// und in den beiden Seiten `erstellen.html`; [abgabeStil] nach allen Stilen.
const abgabeDatei = 'gemeinsam/editor/abgabe.js';
const abgabeStil = 'gemeinsam/editor/abgabe.css';

/// Die gemeinsamen Stile unter `web/`, in der Reihenfolge, in der sie vor dem
/// Stil einer Aufgabenart gelten ([StackQuellen.editorCss] liest sie hier). Die
/// beiden Seiten verweisen mit je einem `link` auf dieselben Dateien.
const gemeinsameEditorStile = <String>['gemeinsam/editor/teile.css'];

/// Der Stil der Seite um den Editor, nach allen Stilen der Editoren; nur die
/// beiden Seiten `erstellen.html` und die Entwicklerseiten laden ihn.
const seitenStil = 'gemeinsam/editor/seite.css';
