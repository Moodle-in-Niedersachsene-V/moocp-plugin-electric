// Schutz gegen ein falsches „gleich“ des Aufbauvergleichs: Für alle Paare aus
// den Lösungen der Beispiele und ihren umgebauten Fassungen (andere Nummern,
// Reihenfolge, Lage, Pinfolge) gilt: Sagt der Vergleich „gleich“, bekommen
// beide Schaltungen beim JS-Kern dieselben Punkte und dieselben verletzten
// Anforderungen.
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/domain/aufbauvergleich.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:test/test.dart';

import '../support/aufbau_beispiele.dart';

void main() {
  late JsPruefkern kern;
  setUpAll(() async {
    kern = await JsPruefkern.laden(webOrdner: Directory('web'));
  });
  tearDownAll(() => kern.freigeben());

  for (final b in aufbauBeispiele()) {
    test('${b.name}: gleicher Aufbau, gleiche Punkte', () {
      final namen = <String>[];
      final pool = <Schaltung>[];
      for (final MapEntry(key: name, value: json) in b.loesungen.entries) {
        namen.add(name);
        pool.add(b.schaltung(name));
        for (final seed in [11, 12]) {
          namen.add(name);
          pool.add(schaltungAus(gleichAufgebaut(json, seed)));
        }
      }
      final berichte = kern.bewerte(b.aufgabe, pool, abgabe: true);
      List<String> verletzt(int i) => [
        for (final e in berichte[i].ergebnisse)
          if (!e.erfuellt) e.id,
      ];

      var gleich = 0;
      for (var i = 0; i < pool.length; i++) {
        for (var j = 0; j < pool.length; j++) {
          final v = vergleicheAufbau(pool[i], pool[j], aufgabe: b.aufgabe);
          if (v is! AufbauGleich) continue;
          gleich++;
          final wo = '${namen[i]} gegen ${namen[j]}';
          expect(namen[i], namen[j], reason: wo);
          expect(berichte[i].punkte, berichte[j].punkte, reason: wo);
          expect(berichte[i].gueltig, berichte[j].gueltig, reason: wo);
          expect(verletzt(i), verletzt(j), reason: wo);
        }
      }
      // Jede Lösung ist zu sich und ihren beiden Umbauten gleich, sonst ist
      // der Test leer.
      expect(gleich, 9 * b.loesungen.length);
    });
  }
}
