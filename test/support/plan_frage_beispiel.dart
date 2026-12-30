import 'dart:io';
import 'dart:math';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:path/path.dart' as p;

/// Die Beispielaufgaben unter `web/beispiele/stromlaufplan/`.
const planBeispiele = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];

const _ordner = 'test/stromlaufplan/beispiele';

/// Die Namen der Lösungen eines Beispiels (`muster`, `leer`, …), sortiert.
List<String> planLoesungsnamen(String beispiel) => [
  for (final f in Directory(p.join(_ordner, beispiel, 'loesungen')).listSync())
    p.basenameWithoutExtension(f.path),
]..sort();

/// Der Text einer Lösungsdatei, wie der Editor ihn als `ans2` schreibt.
String planLoesungText(String beispiel, String name) =>
    File(p.join(_ordner, beispiel, 'loesungen', '$name.json'))
        .readAsStringSync();

/// Die Fragenvariablen der Frage, die das Plugin zu einem Beispiel erzeugt
/// (feste Kennung und Schlüssel durch den Startwert 7).
Future<String> planBeispielVariablen(
  JsStromlaufplanPruefkern kern,
  String beispiel,
) async {
  final aufgabe = Stromlaufplanaufgabe.ausJson(
    JsonObjekt.von(
      jsonDecodeOderFehler(
        File('web/beispiele/stromlaufplan/$beispiel.json').readAsStringSync(),
      ),
      'Aufgabe',
    ),
  );
  final quellen = await PlanStackQuellen.ausWebOrdner();
  return PlanStackFrageErzeuger(
    kern,
    quellen,
    zufall: Random(7),
  ).erzeuge(aufgabe).variablen;
}
