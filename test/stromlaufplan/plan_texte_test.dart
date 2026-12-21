// Gewöhnliche Texte der Lehrkraft dürfen weder die Frage noch das Element
// scheitern lassen, auch wenn sie Wörter und Zeichen enthalten, die moocp oder
// STACK in Code und Text abweisen oder umdeuten (Adressen, `import`, `{@`,
// `]]>`, `</script`, `<`, `&`). Der Text kommt unverändert wieder heraus.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/stack/stack_text.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

const _texte = [
  'siehe https://example.org und //cdn.example.org/x',
  'Die Funktion import und fetch ( 1 ) laden nichts',
  'Im Text {@a@} und {#b#} stehen',
  'Ein <!-- Kommentar --> und </script> und <script>',
  'Ende ]]> und [[jsxgraph]] und [[input:ans1]]',
  'wenn I<In dann S1 & S2 "x" \'y\'',
  'XMLHttpRequest WebSocket EventSource sendBeacon importScripts',
  'localStorage sessionStorage indexedDB document.cookie parent.top.x opener.x',
  'Zeilen\numbruch und Tab\t und \\ Rückstrich und Umlaute äöüß und \u{1F600}',
];

Map<String, Object?> _json() => (jsonDecode(
  File('test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json')
      .readAsStringSync(),
) as Map).cast<String, Object?>();

/// Die Aufgabe mit [text] an allen Stellen, an denen die Lehrkraft freien
/// Text schreibt.
Stromlaufplanaufgabe _mitText(String text) {
  final j = _json();
  j['aufgabentext'] = text;
  for (final a in (j['anforderungen'] as List).cast<Map>()) {
    a['text'] = text;
  }
  for (final b in (j['betriebsmittel'] as List).cast<Map>()) {
    b['text'] = text;
  }
  j['anzeige'] = {
    'feedback': true,
    'musterloesung': true,
    'export': false,
    'zwischenablage': true,
  };
  for (final plan in [j['ausgangsstellung'], j['musterloesung']]) {
    for (final b in ((plan as Map)['bauteile'] as List).cast<Map>()) {
      if (b['typ'] == 'schiene') continue;
      b['text'] = text;
    }
  }
  return Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanStackQuellen quellen;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    quellen = await PlanStackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  for (final text in _texte) {
    final name = text.replaceAll('\n', ' ');
    test('Frage: „$name“ geht durch und kommt unverändert zurück', () {
      final aufgabe = _mitText(text);
      final frage = PlanStackFrageErzeuger(
        kern,
        quellen,
        zufall: Random(7),
      ).erzeuge(aufgabe);
      final xml = frage.alsXml('2026101500');
      expect(aufgabeAusStackXml(xml).alsJson(), aufgabe.alsJson());
      // Der Text der Frage ist maskiert: Er erscheint als Text, nicht als
      // HTML, und STACK findet darin kein CAS und keinen Block.
      final vorEditor = frage.fragetext.split('[[jsxgraph').first;
      expect(vorEditor, contains('<p>'));
      expect(vorEditor, isNot(contains('{@')));
      expect(vorEditor, isNot(contains('{#')));
      expect(vorEditor, isNot(contains('[[')));
      expect(
        vorEditor.contains('<!--') || vorEditor.contains('<script'),
        isFalse,
      );
      // Die Blöcke bestehen die Prüfung, und der Text steht darin unverändert
      // (als JSON-Zeichenkette).
      for (final block in [
        RegExp(r'\[\[jsxgraph [^\]]*\]\]\n([\s\S]*?)\n\[\[/jsxgraph\]\]')
            .allMatches(frage.fragetext)
            .single[1]!,
        RegExp(r'\[\[jsxgraph [^\]]*\]\]\n([\s\S]*?)\n\[\[/jsxgraph\]\]')
            .allMatches(frage.allgemeinesFeedback)
            .single[1]!,
      ]) {
        expect(() => pruefeCode(block, 'Block'), returnsNormally);
      }
      final literal = RegExp(r'var AUFGABE = (.*);\n  var DIAGNOSE')
          .firstMatch(frage.fragetext)![1]!;
      final editor = (jsonDecode(literal) as Map).cast<String, Object?>();
      expect(editor['aufgabentext'], text);
    });

    test('Element: „$name“ geht durch und kommt unverändert zurück', () {
      final aufgabe = _mitText(text);
      final datei = PlanElementErzeuger(quellen).erzeuge(aufgabe);
      expect(elementFehler(datei.html), isEmpty);
      expect(aufgabeAusElement(datei.html).alsJson(), aufgabe.alsJson());
    });
  }

  test('der Aufgabentext steht in Frage und Element maskiert', () {
    final aufgabe = _mitText('wenn I<In dann S1 & S2');
    final frage = PlanStackFrageErzeuger(
      kern,
      quellen,
      zufall: Random(7),
    ).erzeuge(aufgabe);
    final element = PlanElementErzeuger(quellen).erzeuge(aufgabe);
    expect(frage.fragetext, contains('<p>wenn I&lt;In dann S1 &amp; S2</p>'));
    expect(element.papierfassung, isNotEmpty);
    expect(
      element.html,
      isNot(contains('wenn I<In')),
      reason: 'im Block steht < nur als \\u003c',
    );
  });
}
