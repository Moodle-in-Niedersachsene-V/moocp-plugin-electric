// Der Austausch der Engine einer Stromlaufplanaufgabe mit dem echten Erzeuger. Was im Einzelnen
// bleibt und wann die KI ran muss, prüft `test/core/stack/frage_tausch_test.dart`.
// Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/engine/engine_stand.dart';
import 'package:elektro/core/moodle/aufgabentext.dart';
import 'package:elektro/core/stack/auswertung_text.dart';
import 'package:elektro/core/stack/stack_text.dart';
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/core/stack/xml_teile.dart';
import 'package:elektro/features/engine/domain/testfaelle_zuordnen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_frage_tausch.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_abnahme.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_frage_daten.dart';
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

FrageDaten _daten(String xml) =>
    frageDatenAusFragenvariablen(planFragenAusStackXml(xml).single.variablen);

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
      // Auch Kennung und Schlüssel sind die der vorhandenen Frage.
      expect(tausche(export, zufall: 8) == export, isTrue);
    });

    test('$name: der Text über dem Editor, auch mit eigenen Blöcken', () {
      final aufgabe = _aufgabe(name);
      final erzeugt = frageTextAusStackXml(
        moodleExport(erzeuger(7).erzeuge(aufgabe)),
      )!;
      expect(
        erzeugt.html,
        fuerStackText(aufgabentextAlsHtml(aufgabe.aufgabentext)),
      );
      expect(
        (erzeugt.unklar, erzeugt.behaelter, erzeugt.uebriges),
        (null, false, ''),
      );
      const eigener =
          '<p>Davor</p>\n<div class="ab-nur-drucken"><p>Name: ____</p></div>\n'
          '[[jsxgraph width="1px"]]\nvar b = 1;\n[[/jsxgraph]]\n<p>Dahinter</p>';
      final gelesen = frageTextAusStackXml(
        moodleExport(erzeuger(7).erzeuge(aufgabe, aufgabentextHtml: eigener)),
      )!;
      expect(gelesen.html, eigener);
      expect(gelesen.uebriges, '');
    });

    // Moodle bewertet einen Versuch mit der neuesten Version neu, wenn der Platz
    // im Test keine feste hält.
    test('$name: gespeicherte Antworten zählen nach dem Austausch gleich', () {
      final aufgabe = _aufgabe(name);
      final alt = moodleExport(erzeuger(7).erzeuge(aufgabe));
      final neu = tausche(alt, zufall: 8);
      final vorher = _daten(alt), nachher = _daten(neu);
      final punkte = <int>[];
      for (final loesung in [
        aufgabe.musterloesung!,
        aufgabe.gegenproben
            .firstWhere((g) => g.name.contains('ohne Selbsthaltung'))
            .schaltung,
      ]) {
        final ans1 = jsonEncode(kern.fingerabdruck(loesung));
        final ans2 = jsonEncode(loesung.alsJson());
        final ans3 = kern
            .auswertung(
              aufgabe,
              loesung,
              kennung: vorher.kennung,
              schluessel: vorher.schluessel,
            )
            .auswertung;
        final abnahmen = [
          for (final frage in [vorher, nachher])
            rechneAbnahmeNach(kern, frage, ans1: ans1, ans2: ans2, ans3: ans3)
                as AbnahmeGerechnet,
        ];
        expect(abnahmen.map((a) => a.bestaetigt), [true, true]);
        expect(abnahmen.map((a) => a.antwortPasst), [true, true]);
        expect(nachher.hoechst, vorher.hoechst);
        punkte.add(abnahmen.last.auswertung!.punkte);
      }
      expect(punkte.first, vorher.hoechst);
      expect(punkte.last, inExclusiveRange(0, vorher.hoechst));
    });

    test('$name: die Testfälle passen zu Kennung und Schlüssel der Frage', () {
      final neu = tausche(
        moodleExport(erzeuger(7).erzeuge(_aufgabe(name))),
        zufall: 8,
      );
      final daten = _daten(neu);
      final faelle = planFragenAusStackXml(neu).single.frage.elemente('qtest');
      expect(faelle, isNotEmpty);
      for (final fall in faelle) {
        final eingaben = {
          for (final e in fall.elemente('testinput'))
            e.element('name')!.text: e.element('value')!.text,
        };
        final beschreibung = fall.element('description')!.text;
        final auswertung = auswertungAusText(eingaben['ans3']!);
        final bestaetigt = auswertungBestaetigt(
          auswertung,
          hoechst: daten.hoechst,
          kennzeichenVon: (punkte, text) => kern.kennzeichen(
            schluessel: daten.schluessel,
            kennung: daten.kennung,
            zahlen: [
              for (final z in RegExp(r'-?\d+').allMatches(eingaben['ans1']!))
                int.parse(z[0]!),
            ],
            punkte: punkte,
            text: text,
          ),
        );
        expect(
          bestaetigt,
          !beschreibung.startsWith(testfallFremdeAuswertung),
          reason: beschreibung,
        );
      }
    });
  }

  test('eine Frage ohne Nummer bekommt die neue Engine und Abgaben ab 0', () {
    final frage = erzeuger(7).erzeuge(_aufgabe(_beispiele.first));
    final export = moodleExport(frage)
        .replaceFirst('\n${neuerEngineStand(null).fragenvariablen}', '');
    final neu = tausche(export);
    expect(engineStandAusStackXml(export), EngineStand.ohneNummer);
    expect(engineStandAusStackXml(neu), EngineStand(aktuelleEngine, 0));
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
