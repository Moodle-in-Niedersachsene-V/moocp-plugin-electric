// Der Trockenlauf einer Stromlaufplanaufgabe vor dem Austausch der Engine: mit
// den Testfällen, die der Erzeuger schreibt, und mit Abweichungen davon. Kein
// Maxima nötig.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/stack/stack_xml.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_trockenlauf.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/moodle_export.dart';

const _wende = 'test/engine/loesungen/0/stromlaufplan/wendeschuetz-logo/';

/// Die Beispielaufgaben, die ihre Prüfung bestehen, auch mit LOGO!; die mit
/// Zeitbausteinen folgt unten.
const _beispiele = [
  'test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json',
  'test/stromlaufplan/beispiele/stern-dreieck/aufgabe.json',
  'test/stromlaufplan/beispiele/wendeschuetz/aufgabe.json',
  'test/stromlaufplan/beispiele/wendeschuetz-logo/aufgabe.json',
  '${_wende}aufgabe.json',
];

Map<String, Object?> _json(String pfad) =>
    (jsonDecode(File(pfad).readAsStringSync()) as Map).cast();

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanStackQuellen quellen;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    quellen = await PlanStackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  StackFrageExport frage(Stromlaufplanaufgabe aufgabe) => planFragenAusStackXml(
    moodleExport(
      PlanStackFrageErzeuger(kern, quellen, zufall: Random(7)).erzeuge(aufgabe),
    ),
  ).single;

  int hoechst(Stromlaufplanaufgabe a) =>
      a.anforderungen.fold(0, (s, x) => s + x.punkte);

  List<String> lauf(
    Stromlaufplanaufgabe aufgabe,
    List<GespeicherterTestfall> tests,
  ) => planTrockenlaufFrage(kern, aufgabe, tests, hoechst: hoechst(aufgabe));

  for (final pfad in _beispiele) {
    test('$pfad: bestanden mit den Testfällen des Erzeugers', () {
      final aufgabe = Stromlaufplanaufgabe.ausJsonText(
        File(pfad).readAsStringSync(),
      );
      expect(lauf(aufgabe, frage(aufgabe).tests), isEmpty);
      expect(planTrockenlaufElement(kern, aufgabe), isEmpty);
    });
  }

  test('LOGO! mit Zeitbausteinen und Zeitablauf: bestanden', () {
    final json = _json('test/engine/beispiele/stromlaufplan-zeit.json');
    // Das Beispiel des Fingerabdrucks lässt Punkte ohne Voraussetzung.
    for (final a in (json['anforderungen'] as List).cast<Map>()) {
      if (a['id'] == 'ausschalten' || a['id'] == 'nur_auf_befehl') {
        a['setzt_voraus'] = ['laeuft_nach_start'];
      }
    }
    json['anzeige'] = {
      'feedback': true,
      'musterloesung': true,
      'export': false,
    };
    final aufgabe = Stromlaufplanaufgabe.ausJsonText(jsonEncode(json));
    expect(aufgabe.zeitbausteine, isTrue);
    expect(lauf(aufgabe, frage(aufgabe).tests), isEmpty);
  });

  Stromlaufplanaufgabe wende(void Function(Map<String, Object?> json) aendere) {
    final json = _json('${_wende}aufgabe.json');
    aendere(json);
    return Stromlaufplanaufgabe.ausJsonText(jsonEncode(json));
  }

  test('eine Musterlösung, die nicht mehr voll ist', () {
    final aufgabe = wende(
      (j) => j['musterloesung'] = {'bauteile': [], 'leitungen': []},
    );
    expect(
      planTrockenlaufElement(kern, aufgabe).first,
      startsWith('Die Musterlösung bekommt mit der neuen Engine nicht'),
    );
  });

  test('Gegenproben mit und ohne festgelegte Punkte weichen ab', () {
    final mit = wende(
      (j) => j['gegenproben'] = [
        {'name': 'wie fertig', 'schaltung': j['musterloesung'], 'punkte': 1},
      ],
    );
    expect(
      planTrockenlaufElement(kern, mit).single,
      contains('Die Gegenprobe „wie fertig“ bekommt jetzt'),
    );

    final ohne = wende(
      (j) => j['gegenproben'] = [
        {'name': 'wie fertig', 'schaltung': j['musterloesung']},
      ],
    );
    final max = hoechst(ohne);
    final tests = [
      for (final t in frage(ohne).tests)
        t.beschreibung.startsWith('wie fertig')
            ? (
                beschreibung: t.beschreibung,
                anteil: (4 / max * 10000).round() / 10000,
              )
            : t,
    ];
    expect(
      lauf(ohne, tests).single,
      contains('bekam bisher 4 von $max Punkten, jetzt $max'),
    );
  });

  test('ein Testfall, den keine Lösung erklärt', () {
    final aufgabe = wende((_) {});
    expect(
      lauf(aufgabe, [
        ...frage(aufgabe).tests,
        (beschreibung: 'eigener', anteil: 1.0),
      ]).single,
      contains('erklärt keine Lösung'),
    );
  });

  test('ein Element ohne Anforderungen und Musterlösung besteht', () {
    final aufgabe = wende((j) {
      j.remove('musterloesung');
      j.remove('anforderungen');
      j.remove('gegenproben');
    });
    expect(planTrockenlaufElement(kern, aufgabe), isEmpty);
  });
}
