// Der verpackte Code eines Blocks: Der Start im Browser (hier QuickJS) führt
// genau den eingepackten Code aus, und nichts im Block bietet dem Texteditor,
// STACK oder einem Filter von Moodle einen Angriffspunkt.
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/stack/block_verpackung.dart';
import 'package:elektro/core/stack/stack_text.dart';
import 'package:test/test.dart';

import '../../support/frageformular.dart';

/// Zeichen von allem, was in Code vorkommt, mit Umlauten und Zeichen außerhalb
/// der Grundebene.
String _zufallstext(Random zufall, int laenge) {
  const zeichen = 'abc e\n\t"\'\\%u<>&äöüß–°§[]{}@#😀0123';
  final runen = zeichen.runes.toList();
  return String.fromCharCodes([
    for (var i = 0; i < laenge; i++) runen[zufall.nextInt(runen.length)],
  ]);
}

void main() {
  late JsEngine js;
  setUp(() {
    js = JsEngine();
    js.auswerten('var window = globalThis; var angezeigt = null;');
    js.auswerten(
      'function knoten() { return { style: {}, kinder: [], '
      'appendChild: function (k) { this.kinder.push(k); return k; } }; } '
      'var kasten = knoten(); var document = { body: knoten(), '
      'getElementById: function () { return kasten; }, '
      'createElement: function () { return knoten(); } };',
    );
  });
  tearDown(() => js.freigeben());

  String lauf(String code) {
    final r = js.auswerten(code);
    if (r.istFehler) fail(r.text);
    return r.text;
  }

  test('Entpacken gibt im Browser und in Dart denselben Code', () {
    final zufall = Random(1);
    for (final laenge in [0, 1, 5, 40, 700, 9000, 70000]) {
      final text = _zufallstext(zufall, laenge) * 3;
      final code =
          'window.ergebnis = ${jsonFuerCode(text)}; // %41 %u0041 „ä“ 😀';
      final block = verpackterBlock(code, Blockart.muster);
      expect(entpackterBlock(block), code);
      lauf(block);
      final gelesen = js.auswerten('window.ergebnis');
      expect(gelesen.text, text, reason: '$laenge');
    }
  });

  test('der Code bekommt die Namen, die STACK dem Block mitgibt', () {
    lauf("var divid = 'kasten', stack_js = 1, ans1Ref = 'a', ans2Ref = 'b';");
    lauf(
      verpackterBlock(
        'window.ergebnis = [divid, stack_js, ans1Ref, ans2Ref, ans3Ref].join();',
        Blockart.editor,
      ),
    );
    expect(lauf('ergebnis'), 'kasten,1,a,b,');
  });

  group('die Fehleranzeige kommt, wenn', () {
    setUp(() => lauf("var divid = 'kasten';"));
    void erwarteAnzeige(String technik) {
      expect(
        lauf('kasten.kinder[0].textContent'),
        startsWith('Der Schaltungseditor konnte nicht starten'),
      );
      expect(lauf('kasten.kinder[1].textContent'), contains(technik));
    }

    test('der verpackte Code abgeschnitten ist', () {
      final block = verpackterBlock(
        'window.ergebnis = "${'abc' * 500}";',
        Blockart.muster,
      );
      final m = RegExp("(?<=nutzlast = ')[^']*").firstMatch(block)!;
      lauf(block.replaceRange(m.start + m[0]!.length ~/ 2, m.end, ''));
      erwarteAnzeige('Der Code (Musterloesung) in der Frage ist defekt.');
    });

    test('ein Zeichen darin vertauscht ist: nie läuft veränderter Code', () {
      final zufall = Random(3);
      final code =
          'window.ergebnis = ${jsonFuerCode(_zufallstext(zufall, 400))};';
      final block = verpackterBlock(code, Blockart.muster);
      final m = RegExp("(?<=nutzlast = ')[^']*").firstMatch(block)!;
      final nutzlast = m[0]!;
      final soll = (js..auswerten(code)).auswerten('ergebnis').text;
      var angezeigt = 0;
      for (var i = 0; i + 1 < nutzlast.length; i++) {
        final anders = nutzlast[i] == 'A' ? 'B' : 'A';
        for (final kaputt in [
          nutzlast.replaceRange(i, i + 1, anders),
          nutzlast.replaceRange(i, i + 2, nutzlast[i + 1] + nutzlast[i]),
        ]) {
          if (kaputt == nutzlast) continue;
          lauf('ergebnis = null; kasten = knoten();');
          lauf(block.replaceRange(m.start, m.end, kaputt));
          final ergebnis = lauf("String(ergebnis === null ? '' : ergebnis)");
          // Ohne Folgen bleiben nur Kopf und Füllbits.
          if (ergebnis != soll) {
            expect(ergebnis, isEmpty, reason: 'Stelle $i');
            erwarteAnzeige('');
            angezeigt++;
          }
        }
      }
      expect(angezeigt, greaterThan(nutzlast.length));
    });

    test('ein fremdes Zeichen darin steht', () {
      final block = verpackterBlock('window.ergebnis = 1;', Blockart.muster);
      lauf(block.replaceFirst("nutzlast = '", "nutzlast = ' "));
      erwarteAnzeige('defekt');
    });

    test('der ausgepackte Code nicht übersetzbar ist oder wirft', () {
      lauf(verpackterBlock('var = ;', Blockart.muster));
      erwarteAnzeige('');
      lauf('kasten = knoten();');
      lauf(verpackterBlock("throw new Error('kaputt');", Blockart.muster));
      erwarteAnzeige('kaputt');
    });
  });

  group('der Block', () {
    final code =
        "(function () {\n  'use strict';\n  if (1 < 2 && 3 > 2) "
        "window.ergebnis = '<b>ä</b>  zwei';\n})();";
    final bloecke = [
      for (final art in Blockart.values) verpackterBlock(code, art),
    ];

    test('enthält nichts, was HTML, STACK oder ein Filter deuten', () {
      for (final block in bloecke) {
        for (final fund in [
          RegExp('[<>&\u00a0]'),
          RegExp(r'\[\[|\]\]|\{@|@\}|\{#|#\}'),
          // Formeln, Adressen, E-Mail und die Kürzel des Filters für Emoticons.
          RegExp(r'\$\$|\\\(|\\\[|https?:|www\.|\w@\w'),
          RegExp(r'\((?:n|y|h|heart|martin| )\)|[:;8B]-[)(DPpXI/o]|[:;]o?[)(]'),
          // Kommentare hingen am Zeilenumbruch.
          RegExp(r'//|/\*'),
        ]) {
          expect(fund.firstMatch(block)?[0], isNull, reason: fund.pattern);
        }
        pruefeCode(block, 'Block');
      }
    });

    test('trägt den Code nur in Wortzeichen und Stücken', () {
      final lang = verpackterBlock(_zufallstext(Random(2), 9000), .muster);
      final nutzlast = RegExp("nutzlast = '([^']*)'").firstMatch(lang)![1]!;
      expect(nutzlast, matches(RegExp(r'^\w+(,\w+)+$')));
      for (final stueck in nutzlast.split(',')) {
        expect(stueck.length, lessThanOrEqualTo(2000));
      }
    });

    test('übersteht das Speichern im Frageformular', () {
      for (final block in bloecke) {
        for (final html in [
          '[[jsxgraph width="1"]]\n$block\n[[/jsxgraph]]',
          '<div>[[jsxgraph width="1"]]\n$block\n[[/jsxgraph]]</div>',
        ]) {
          final danach = RegExp(r'\]\]([\s\S]*)\[\[')
              .firstMatch(speichereImFormular(html))![1]!;
          expect(danach, isNot(contains('\n')));
          expect(istBeschaedigt(danach, aktuelleEngine: true), isFalse);
          expect(entpackterBlock(danach), code);
          expect(blockartVon(danach), blockartVon(block));
          lauf('ergebnis = null;');
          lauf(danach);
          expect(lauf('ergebnis'), '<b>ä</b>  zwei');
        }
      }
    });

    test('gilt als beschädigt, wenn etwas fehlt oder nicht stimmt', () {
      final block = bloecke.last;
      final nutzlast = RegExp("nutzlast = '([^']*)'").firstMatch(block)![1]!;
      final zeichen = nutzlast[20];
      for (final kaputt in [
        block.replaceFirst(nutzlast, nutzlast.substring(0, 40)),
        block.replaceFirst(
          nutzlast,
          nutzlast.replaceRange(20, 21, zeichen == 'A' ? 'B' : 'A'),
        ),
        block.replaceFirst('return', '<b>return'),
        block.substring(0, block.indexOf(nutzlast) + 30),
      ]) {
        expect(istBeschaedigt(kaputt), isTrue);
        expect(istBeschaedigt(kaputt, aktuelleEngine: true), isTrue);
      }
      // Ein anderer Start kann der einer anderen Engine sein.
      final anders = block.replaceFirst('return', 'return  0 || ');
      expect(istBeschaedigt(anders), isFalse);
      expect(istBeschaedigt(anders, aktuelleEngine: true), isTrue);
    });
  });

  test('unverpackter Code: das Speichern ist an ihm zu erkennen', () {
    const code =
        "\n(function () {\n  'use strict';\n  var a = 1;\n  // Kommentar\n"
        '  if (a && a > 0) a = 2;\n})();\n';
    expect(istBeschaedigt(code), isFalse);
    expect(istBeschaedigt(code, aktuelleEngine: true), isTrue);
    final danach = speichereImFormular('[[jsxgraph x]]$code[[/jsxgraph]]');
    expect(
      istBeschaedigt(RegExp(r'\]\]([\s\S]*)\[\[').firstMatch(danach)![1]!),
      isTrue,
    );
  });
}
