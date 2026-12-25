// Bereitet die Entwicklerseite `abgabe.html` vor (nicht ausgeliefert): erzeugt
// die Elemente für die Aktivität Aufgabe mit den echten Erzeugern aus je einem
// Beispiel und legt daneben den Quelltext des Abgabebausteins aus einem
// Checkout von moocp. Beides kommt nach `build/abgabe/`, nicht ins Repository:
// Der Baustein gehört moocp und soll hier nie veralten.
//
//   dart run docs/images/quelle/abgabe.dart <Pfad zum Checkout von moocp>
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/element_datei.dart' as logik;
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';

const _anzeige = {
  'feedback': true,
  'musterloesung': false,
  'export': false,
  'zwischenablage': true,
};

String _aufgabe(String pfad) => jsonEncode({
  ...(jsonDecode(File(pfad).readAsStringSync()) as Map<String, Object?>),
  'anzeige': _anzeige,
});

Future<void> main(List<String> argumente) async {
  if (argumente.length != 1) {
    stderr.writeln(
      'Aufruf: dart run docs/images/quelle/abgabe.dart '
      '<Pfad zum Checkout von moocp>',
    );
    exitCode = 64;
    return;
  }
  final baustein = File(
    '${argumente.single}/lib/moodle/submission_block_script.dart',
  );
  if (!baustein.existsSync()) {
    stderr.writeln('${baustein.path} gibt es nicht.');
    exitCode = 66;
    return;
  }
  final ziel = Directory('build/abgabe')..createSync(recursive: true);
  final dateien = {
    'logik.html': logik.ElementErzeuger(await StackQuellen.ausWebOrdner())
        .erzeuge(
          Logikaufgabe.ausJsonText(
            _aufgabe('test/logik/beispiele/muehle-band/aufgabe.json'),
          ),
          abgabe: true,
        )
        .html,
    for (final (datei, beispiel) in [
      ('stromlaufplan.html', 'selbsthaltung'),
      ('logo.html', 'wendeschuetz-logo'),
    ])
      datei: PlanElementErzeuger(await PlanStackQuellen.ausWebOrdner())
          .erzeuge(
            Stromlaufplanaufgabe.ausJsonText(
              _aufgabe('test/stromlaufplan/beispiele/$beispiel/aufgabe.json'),
            ),
            abgabe: true,
          )
          .html,
    'baustein.txt': baustein.readAsStringSync(),
  };
  for (final MapEntry(key: name, value: inhalt) in dateien.entries) {
    File('${ziel.path}/$name').writeAsStringSync(inhalt);
    stdout.writeln('Geschrieben: ${ziel.path}/$name');
  }
}
