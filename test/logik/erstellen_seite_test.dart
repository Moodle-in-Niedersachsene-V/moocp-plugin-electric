// Die Seite des Erstellmodus der Logikaufgabe (`web/logik/editor/erstellen.html`)
// lädt dieselben Dateien in derselben Reihenfolge, wie Dart sie zu Frage und
// Element zusammensetzt. Die Seite des Stromlaufplans prüft
// `test/stromlaufplan/plan_stack_frage_test.dart`.
import 'dart:io';

import 'package:elektro/core/web/gemeinsame_quellen.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _hilfe = 'logik/editor/hilfe.js';
const _editor = 'logik/editor/editor.js';

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

String _verbunden(Iterable<String> unterWeb) =>
    unterWeb.map((d) => _lies('web/$d')).join('\n');

void main() {
  test('erstellen.html führt die Ladeliste von Dart auf', () async {
    final html = _lies('web/logik/editor/erstellen.html');
    final seite = [
      for (final m in RegExp(r'<script src="([^"]+)"').allMatches(html))
        p.posix.normalize(p.posix.join('logik/editor', m[1]!)),
    ];
    // `erstellseite.js` lädt nur die Seite des Erstellmodus.
    expect(seite, [
      ...gemeinsameKernDateien,
      'logik/kern/logo-sim.js',
      'logik/kern/logo-pruef.js',
      _hilfe,
      ...gemeinsameEditorDateien,
      abgabeDatei,
      ...zeitEditorDateien,
      'logik/kern/logo-zeit.js',
      ...zeitPruefDateien,
      'logik/kern/logo-zeitpruef.js',
      for (final datei in logikZeitEditorDateien) 'logik/editor/$datei',
      _editor,
      logikErstellDatei,
      'gemeinsam/editor/erstellseite.js',
    ]);
    final stile = [
      for (final m in RegExp(
        r'<link rel="stylesheet" href="([^"]+)"',
      ).allMatches(html))
        p.posix.normalize(p.posix.join('logik/editor', m[1]!)),
    ];
    expect(stile, [
      ...gemeinsameEditorStile,
      uhrStil,
      'logik/editor/editor.css',
      logikErstellStil,
      seitenStil,
    ]);

    // Die Namen oben sind die, aus denen [StackQuellen] Frage und Element baut.
    final quellen = await StackQuellen.ausWebOrdner(Directory('web'));
    expect(
      quellen.logoSim,
      _verbunden([ausdruckDatei, 'logik/kern/logo-sim.js']),
    );
    expect(
      quellen.logoPruef,
      _verbunden([auswertungDatei, 'logik/kern/logo-pruef.js']),
    );
    expect(quellen.hilfe, _lies('web/$_hilfe'));
    expect(quellen.editor, _verbunden([...gemeinsameEditorDateien, _editor]));
    expect(
      quellen.editorMitAbgabe,
      _verbunden([...gemeinsameEditorDateien, abgabeDatei, _editor]),
    );
  });
}
