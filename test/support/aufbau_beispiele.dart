import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';

/// Eine Logikaufgabe aus `web/beispiele/logik/` mit ihren Lösungen aus
/// `test/logik/beispiele/`.
class AufbauBeispiel {
  AufbauBeispiel(this.name, this.aufgabe, this.loesungen);

  final String name;
  final Logikaufgabe aufgabe;

  /// Name der Lösung (Dateiname ohne Endung) → Schaltung als JSON; die
  /// Musterlösung heißt `muster`.
  final Map<String, Map<String, Object?>> loesungen;

  Schaltung schaltung(String loesung) =>
      Schaltung.ausJson(JsonObjekt.von(loesungen[loesung]!, loesung));
}

List<AufbauBeispiel> aufbauBeispiele() {
  final beispiele = <AufbauBeispiel>[];
  for (final name in ['hauptschalter', 'muehle-band', 'steinmuehle']) {
    final ordner = 'test/logik/beispiele/$name';
    final json = jsonDecode(
      File('web/beispiele/logik/$name.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final loesungen = <String, Map<String, Object?>>{
      'muster': json['musterloesung']! as Map<String, Object?>,
    };
    final dateien =
        Directory('$ordner/loesungen').listSync().whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final f in dateien) {
      final datei = f.uri.pathSegments.last;
      loesungen[datei.substring(0, datei.length - '.json'.length)] =
          jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
    }
    beispiele.add(
      AufbauBeispiel(
        name,
        Logikaufgabe.ausJson(JsonObjekt.von(json, name)),
        loesungen,
      ),
    );
  }
  return beispiele;
}

const _vertauschbar = {'AND': 4, 'NAND': 4, 'OR': 4, 'NOR': 4, 'XOR': 2};

/// Dieselbe Schaltung, wie sie ein anderer Editor-Stand schreiben könnte:
/// andere Nummern der Bausteine und Eingangsbausteine, andere Reihenfolge in
/// der Datei, andere Positionen, andere Beschreibung, und bei vertauschbaren
/// Bausteinen die Eingänge umgekehrt und bis zur Pinzahl mit offenen Pins
/// aufgefüllt (die Negationen wandern mit).
Map<String, Object?> gleichAufgebaut(Map<String, Object?> schaltung, int seed) {
  final bloecke = [
    for (final b
        in (schaltung['bloecke']! as List).cast<Map<String, Object?>>())
      Map<String, Object?>.of(b),
  ];
  final neu = <String, String>{};
  var n = 0;
  for (final b in bloecke) {
    final id = b['id']! as String;
    if (b['typ'] == 'I') {
      neu[id] = 'E${70 + n++}';
    } else if (RegExp(r'^B\d+$').hasMatch(id)) {
      neu[id] = 'B${(900 - n++).toString().padLeft(3, '0')}';
    }
  }
  for (final b in bloecke) {
    b['id'] = neu[b['id']] ?? b['id'];
    final ein = b['ein'] as List?;
    if (ein != null) {
      var liste = [for (final q in ein) neu[q] ?? q];
      final pinzahl = _vertauschbar[b['typ']];
      if (pinzahl != null) {
        final negiert = ((b['neg_ein'] as List?) ?? const []).cast<int>();
        while (liste.length < pinzahl) {
          liste.add(null);
        }
        liste = liste.reversed.toList();
        if (negiert.isNotEmpty) {
          b['neg_ein'] = [for (final k in negiert) pinzahl - k + 1];
        }
      }
      b['ein'] = liste;
    }
    b['x'] = ((b['x'] as num?) ?? 0) + 1000 + seed;
    b['y'] = ((b['y'] as num?) ?? 0) + 7;
  }
  bloecke.shuffle(Random(seed));
  return {'beschreibung': 'umgebaut $seed', 'bloecke': bloecke};
}

Schaltung schaltungAus(Map<String, Object?> json) =>
    Schaltung.ausJson(JsonObjekt.von(json, 'Schaltung'));
