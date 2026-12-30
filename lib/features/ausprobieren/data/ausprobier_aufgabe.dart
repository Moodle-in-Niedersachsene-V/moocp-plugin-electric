import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/json/json_lesen.dart';
import '../../../core/moodle/element_rahmen.dart' show jsonBlockInhalt;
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
  /// STACK-Frage oder HTML eines Elements). Wirft [FormatFehler], und
  /// [BeideAufgabenarten], wenn eine XML beide enthält: Welche die Lehrkraft
  /// meint, weiß nur sie.
  factory AusprobierAufgabe.ausDatei(String pfad) {
    final inhalt = File(pfad).readAsStringSync();
    final endung = p.extension(pfad).toLowerCase();
    var istPlan = false;
    if (endung == '.xml') {
      final plaene = plan.planFragenAusStackXml(inhalt);
      final logikfragen = logik.logikFragenAusStackXml(inhalt);
      if (plaene.isNotEmpty && logikfragen.isNotEmpty) {
        throw BeideAufgabenarten(
          logik: [for (final f in logikfragen) f.name],
          stromlaufplan: [for (final f in plaene) f.name],
        );
      }
      istPlan = plaene.isNotEmpty;
    } else if (endung == '.html' || endung == '.htm') {
      istPlan = jsonBlockInhalt(inhalt, plan.planElementBlock) != null;
      if (istPlan && jsonBlockInhalt(inhalt, logik.logikElementBlock) != null) {
        throw const FormatFehler(
          'Die Datei enthält eine Logikaufgabe und eine Stromlaufplanaufgabe. '
          'Gib die Datei eines einzelnen Elements an.',
        );
      }
    }
    final json = switch ((endung, istPlan)) {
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

/// Eine XML enthält beide Aufgabenarten; die Listen nennen ihre Fragen beim
/// Namen, wie er in Moodle steht.
final class BeideAufgabenarten implements Exception {
  const BeideAufgabenarten({required this.logik, required this.stromlaufplan});

  final List<String> logik;
  final List<String> stromlaufplan;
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
