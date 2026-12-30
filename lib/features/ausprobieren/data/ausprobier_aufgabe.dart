import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/json/json_lesen.dart';
import '../../logik/data/element_datei.dart' as logik;
import '../../logik/data/stack_ablage.dart' as logik;
import '../../logik/domain/logikaufgabe.dart';
import '../../stromlaufplan/data/plan_element_datei.dart' as plan;
import '../../stromlaufplan/data/plan_stack_ablage.dart' as plan;
import '../../stromlaufplan/domain/stromlaufplanaufgabe.dart';

/// Die Beispielaufgaben unter `web/`, je Aufgabenart ein Ordner mit einer Datei
/// je Aufgabe. Es sind dieselben Dateien, an denen die Tests die Prüfkerne
/// prüfen; eine zweite Fassung gibt es nicht.
const beispielOrdner = 'beispiele';

/// Eine Aufgabe für die Seite zum Ausprobieren, gleich welcher Aufgabenart.
final class AusprobierAufgabe {
  const AusprobierAufgabe(this.art, this.json, {this.beispiel});

  /// [json] in der Form, in der das Plugin die Aufgabe selbst schreibt. Wirft
  /// [FormatFehler], wenn es keine brauchbare Aufgabe ist.
  factory AusprobierAufgabe.ausJson(Map<String, Object?> json) {
    final text = jsonEncode(json);
    // Stromlaufplanaufgaben haben `betriebsmittel`, Logikaufgaben nie.
    return json.containsKey('betriebsmittel')
        ? AusprobierAufgabe(
            AufgabenArt.stromlaufplan,
            Stromlaufplanaufgabe.ausJsonText(text).alsJson(),
          )
        : AusprobierAufgabe(
            AufgabenArt.logik,
            Logikaufgabe.ausJsonText(text).alsJson(),
          );
  }

  /// Die Aufgabe aus der Datei [pfad], die moocp gelesen hat (XML einer
  /// STACK-Frage oder HTML eines Elements). Wirft [FormatFehler].
  factory AusprobierAufgabe.ausDatei(String pfad) {
    final inhalt = File(pfad).readAsStringSync();
    final istPlan =
        inhalt.contains(plan.planFrageMarke) ||
        inhalt.contains(plan.planElementBlock);
    final json = switch ((p.extension(pfad).toLowerCase(), istPlan)) {
      ('.xml', true) => plan.aufgabeAusStackXml(inhalt).alsJson(),
      ('.xml', false) => logik.aufgabeAusStackXml(inhalt).alsJson(),
      ('.html' || '.htm', true) => plan.aufgabeAusElement(inhalt).alsJson(),
      ('.html' || '.htm', false) => logik.aufgabeAusElement(inhalt).alsJson(),
      _ => throw FormatFehler(
        '„${p.basename(pfad)}“ ist weder eine XML-Datei (STACK-Frage) noch '
        'eine HTML-Datei (Element).',
      ),
    };
    return AusprobierAufgabe(
      istPlan ? AufgabenArt.stromlaufplan : AufgabenArt.logik,
      json,
    );
  }

  final AufgabenArt art;
  final Map<String, Object?> json;

  /// Der Name der Beispielaufgabe; `null`, wenn es keine ist.
  final String? beispiel;

  String get titel => json['titel'] as String? ?? '';
}

/// Die Aufgabenarten in der Reihenfolge, in der die Seite sie zeigt; der Name
/// ist der des Ordners unter [beispielOrdner] und der, den die Seite kennt.
enum AufgabenArt { logik, stromlaufplan }

/// Die Beispielaufgaben aus dem Ordner [web], je Art nach Namen geordnet.
List<AusprobierAufgabe> leseBeispiele(Directory web) => [
  for (final art in AufgabenArt.values)
    for (final datei
        in Directory(p.join(web.path, beispielOrdner, art.name))
            .listSync()
            .whereType<File>()
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      AusprobierAufgabe(
        art,
        (jsonDecode(datei.readAsStringSync()) as Map).cast<String, Object?>(),
        beispiel: p.basenameWithoutExtension(datei.path),
      ),
];
