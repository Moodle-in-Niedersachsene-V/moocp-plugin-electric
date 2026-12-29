// Der Austausch der Engine einer Stromlaufplanaufgabe mit dem echten Erzeuger. Was im Einzelnen
// bleibt und wann die KI ran muss, prüft `test/core/stack/frage_tausch_test.dart`.
// Kein Maxima nötig.
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/core/stack/xml_teile.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_frage_tausch.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/moodle_export.dart';

const _beispiele = [
  'stromlaufplan',
  'stromlaufplan-logo',
  'stromlaufplan-zeit',
];

Stromlaufplanaufgabe _aufgabe(String name) => Stromlaufplanaufgabe.ausJsonText(
  File('test/engine/beispiele/$name.json').readAsStringSync(),
);

/// Ohne das, was von Kennung und Schlüssel der Frage abhängt.
String _ohneKennung(String xml) => xml
    .replaceAll(RegExp(r'lk_(kennung|schluessel): \d+;'), '')
    .replaceAll(RegExp(r'FRAGE_(NR|ZAHL) = \d+;'), '')
    .replaceAll(RegExp(r'<name>ans3</name><value>[^<]*</value>'), '');

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanStackQuellen quellen;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    quellen = await PlanStackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  PlanStackFrageErzeuger erzeuger(int zufall) =>
      PlanStackFrageErzeuger(kern, quellen, zufall: Random(zufall));

  String tausche(String export, {int zufall = 7}) => switch (tauschePlanFrage(
    erzeuger(zufall),
    planFragenAusStackXml(export).single,
  )) {
    FrageGetauscht(:final xml, hinweise: []) => fragenAlsQuiz([
      (frageId: 18214, xml: xml),
    ]),
    FrageGetauscht(:final hinweise) => fail('$hinweise'),
    FrageNichtTauschbar(:final grund) => fail(grund),
  };

  for (final name in _beispiele) {
    test('$name: eine eben erzeugte Frage bleibt, wie sie ist', () {
      final export = moodleExport(erzeuger(7).erzeuge(_aufgabe(name)));
      expect(tausche(export) == export, isTrue);
      final andere = tausche(export, zufall: 8);
      expect(andere == export, isFalse);
      expect(_ohneKennung(andere) == _ohneKennung(export), isTrue);
    });
  }

  test('eine Frage ohne Nummer bekommt Engine 1 und Abgaben ab 0', () {
    final frage = erzeuger(7).erzeuge(_aufgabe(_beispiele.first));
    final export = moodleExport(frage)
        .replaceFirst('\n${const EngineStand(1, 1).fragenvariablen}', '');
    final neu = tausche(export);
    expect(engineStandAusStackXml(export), EngineStand.ohneNummer);
    expect(engineStandAusStackXml(neu), const EngineStand(1, 0));
    expect(
      aufgabeAusStackXml(neu).alsJson(),
      _aufgabe(_beispiele.first).alsJson(),
    );
  });

  test('eigener Text und Abzug aus Moodle bleiben, die Testfälle folgen', () {
    const text = '<p>Eigener Text mit <img src="@@PLUGINFILE@@/a.png"></p>';
    const datei = '<file name="a.png" path="/" encoding="base64">AAAA</file>';
    final export =
        moodleExport(
              erzeuger(7)
                  .erzeuge(_aufgabe(_beispiele.first), aufgabentextHtml: text),
            )
            .replaceFirst('<file ', '$datei<file ')
            .replaceFirst('<penalty>0.1000000<', '<penalty>0.2500000<');
    final neu = tausche(export);
    final frage = planFragenAusStackXml(neu).single.frage;
    final fragetext = frage.element('questiontext')!;
    expect(
      fragetext.element('text')!.text,
      startsWith('$text\n<div class="ab-'),
    );
    expect(fragetext.element('file')!.roh, datei);
    expect(frage.element('penalty')!.text, '0.2500000');
    expect(
      {
        for (final XmlTeil t in frage.elemente('qtest'))
          t.element('expected')!.element('expectedpenalty')!.text,
      },
      {'0.0000000', '0.2500000'},
    );
  });

  test('eine Aufgabe, die sich nicht erzeugen lässt, braucht die KI', () {
    final export = moodleExport(erzeuger(7).erzeuge(_aufgabe(_beispiele.first)))
        .replaceAll('"musterloesung":{', '"x":{');
    expect(
      tauschePlanFrage(erzeuger(7), planFragenAusStackXml(export).single),
      isA<FrageNichtTauschbar>().having(
        (e) => e.grund,
        'grund',
        contains('musterloesung fehlt'),
      ),
    );
  });
}
