// Eine Frage, die jemand im Frageformular von Moodle gespeichert hat
// (`speichereImFormular`), in beiden Aufgabenarten: Der verpackte Code läuft
// danach wie vorher; unverpackter, wie ihn die Engines 0 und 1 schrieben, ist
// beschädigt, wird erkannt und durch den Austausch ersetzt. Kein Maxima nötig.
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/stack/block_verpackung.dart';
import 'package:elektro/core/stack/frage_tausch.dart';
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/core/stack/xml_teile.dart';
import 'package:elektro/features/logik/data/frage_tausch.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_frage_tausch.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/block_code.dart';
import '../support/block_umgebung.dart';
import '../support/frageformular.dart';
import '../support/moodle_export.dart';

String _lies(String name) =>
    File('test/engine/beispiele/$name.json').readAsStringSync();

String _text(StackFrageExport f, String feld) =>
    f.frage.element(feld)!.element('text')!.text;

/// [text] (die Frage oder ein Feld von ihr) mit Code, wie ihn Engine 1 schrieb:
/// unverpackt, mit ihrer Fehleranzeige.
String _wieEngine1(String text) =>
    [
      (
        'var text = (fehler || {}).message || String(fehler);\n'
            'if (window.console) window',
        'var text = fehler && fehler.message ? fehler.message : String(fehler);\n'
            'if (window.console && window.console.error) window',
      ),
      ('ziel.appendChild(technik);\n};', 'ziel.appendChild(technik);\n}'),
    ].fold(
      mitEntpacktemCode(text),
      (t, e) => t.contains(e.$1)
          ? t.replaceAll(e.$1, e.$2)
          : fail('Fehleranzeige nicht gefunden: ${e.$1}'),
    );

/// Was nach dem Start in Kasten und Feldern steht.
String _start(String umgebung, String code) {
  final js = JsEngine();
  try {
    for (final teil in [
      umgebung,
      'var setTimeout = function () {};',
      // Ein Übersetzungsfehler zeigt sich in STACK als leerer Kasten.
      code,
    ]) {
      final r = js.auswerten(teil);
      if (r.istFehler) return 'startet nicht';
    }
    return js
        .auswerten(
          'JSON.stringify([starts, kasten.children.length, optionen && '
          'Object.keys(optionen), eingaben.feld1.value, eingaben.feld2.value, '
          'eingaben.feld3.value])',
        )
        .text;
  } finally {
    js.freigeben();
  }
}

void main() {
  late JsPruefkern kern;
  late JsStromlaufplanPruefkern planKern;
  late StackFrageErzeuger logik;
  late PlanStackFrageErzeuger plan;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    planKern = await JsStromlaufplanPruefkern.laden();
    logik = StackFrageErzeuger(
      kern,
      await StackQuellen.ausWebOrdner(),
      zufall: Random(7),
    );
    plan = PlanStackFrageErzeuger(
      planKern,
      await PlanStackQuellen.ausWebOrdner(),
      zufall: Random(7),
    );
  });
  tearDownAll(() {
    kern.freigeben();
    planKern.freigeben();
  });

  for (final (name, umgebung, erzeuge, lies, tausche) in [
    (
      'logik',
      logikBlockUmgebung,
      () => logik.erzeuge(Logikaufgabe.ausJsonText(_lies('logik'))),
      logikFragenAusStackXml,
      (StackFrageExport f) => tauscheLogikFrage(logik, f),
    ),
    for (final name in ['stromlaufplan', 'stromlaufplan-logo'])
      (
        name,
        blockUmgebung,
        () => plan.erzeuge(Stromlaufplanaufgabe.ausJsonText(_lies(name))),
        planFragenAusStackXml,
        (StackFrageExport f) => tauschePlanFrage(plan, f),
      ),
  ]) {
    group(name, () {
      late String export;

      /// [export] nach dem Speichern im Formular; [vorher] macht daraus eine
      /// Frage einer anderen Engine.
      String gespeichert([String Function(String html)? vorher]) {
        final f = xmlTeile(export).single.elemente('question').single;
        final felder = [
          for (final name in textfelderImFormular)
            for (final teil in [
              ...f.elemente(name),
              ...f.element('prt')!.element('node')!.elemente(name),
            ])
              teil.element('text')!,
        ]..sort((a, b) => b.start.compareTo(a.start));
        expect(felder, hasLength(textfelderImFormular.length));
        var xml = export;
        for (final feld in felder) {
          final neu = feld.text.contains('[[jsxgraph')
              ? speichereImFormular((vorher ?? (h) => h)(feld.text))
              : speichereTextfeld(feld.text);
          xml = xml.replaceRange(
            feld.start,
            feld.ende,
            '<text>${alsCdata(neu)}</text>',
          );
        }
        expect(xml, contains('Punkten.</p>\n<p>'));
        return xml;
      }

      setUpAll(() => export = moodleExport(erzeuge()));

      test('verpackter Code startet nach dem Speichern wie vorher', () {
        final vorher = lies(export).single;
        final nachher = lies(gespeichert()).single;
        for (final feld in ['questiontext', 'generalfeedback']) {
          final alt = blockCode(_text(vorher, feld));
          final neu = blockCode(_text(nachher, feld));
          expect(neu, isNot(alt));
          expect(entpackterBlock(neu), entpackterBlock(alt));
          final start = _start(umgebung, alt);
          expect(start, startsWith('[1,0,['));
          expect(_start(umgebung, neu), start);
        }
        expect(beschaedigterCode(nachher, aktuelleEngine: true), isEmpty);
      });

      test('verpackter Code wird nach dem Speichern noch getauscht', () {
        final g = tausche(lies(gespeichert()).single);
        expect(g, isA<FrageGetauscht>());
        expect((g as FrageGetauscht).hinweise, isEmpty);
      });

      test('Code aus Engine 1 ist nach dem Speichern beschädigt, der Austausch '
          'ersetzt ihn', () {
        final alt = lies(
          export.replaceAllMapped(
            RegExp(r'<text><!\[CDATA\[[\s\S]*?\]\]></text>'),
            (m) => m[0]!.contains('[[jsxgraph') ? _wieEngine1(m[0]!) : m[0]!,
          ),
        ).single;
        expect(beschaedigterCode(alt, aktuelleEngine: false), isEmpty);

        final kaputt = lies(
          gespeichert((h) => '<p>Eigener Satz.</p>\n${_wieEngine1(h)}'),
        ).single;
        for (final feld in ['questiontext', 'generalfeedback']) {
          final code = blockCode(_text(kaputt, feld));
          expect(code, contains('&amp;&amp;'));
          expect(_start(umgebung, code), 'startet nicht');
        }
        for (final aktuell in [false, true]) {
          expect(beschaedigterCode(kaputt, aktuelleEngine: aktuell), [
            'Code des Editors',
            'Code der Musterlösung im allgemeinen Feedback',
          ]);
        }

        final g = tausche(kaputt) as FrageGetauscht;
        expect(g.hinweise.map((h) => h.satz), [
          startsWith('Der bisherige Code des Editors war nicht lesbar.'),
        ]);
        final neu = lies(fragenAlsQuiz([(frageId: 1, xml: g.xml)])).single;
        expect(beschaedigterCode(neu, aktuelleEngine: true), isEmpty);
        for (final feld in ['questiontext', 'generalfeedback']) {
          expect(_text(neu, feld), startsWith('<p>Eigener Satz.</p>'));
          expect(
            entpackterBlock(blockCode(_text(neu, feld))),
            entpackterBlock(blockCode(_text(lies(export).single, feld))),
          );
        }
      });
    });
  }

  test('fehlt der Block einer Frage der neuesten Engine, gilt sie als '
      'beschädigt', () {
    final export = moodleExport(
      logik.erzeuge(Logikaufgabe.ausJsonText(_lies('logik'))),
    ).replaceFirst('[[jsxgraph width', '[[x width');
    final frage = logikFragenAusStackXml(export).single;
    expect(beschaedigterCode(frage, aktuelleEngine: true), [
      'Code der Musterlösung im allgemeinen Feedback (nicht zu finden)',
    ]);
    expect(beschaedigterCode(frage, aktuelleEngine: false), isEmpty);
  });
}
