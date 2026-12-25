// Die Berichte aller Beispiellösungen, Gegenproben und Teillösungen gegen die
// Aufzeichnung (`test/stromlaufplan/vergleich/<beispiel>/berichte.json`):
// Punkte, Abläufe und die Sätze für Lernende. So fällt auf, wenn eine Änderung
// am Kern Pläne anders bewertet oder beschreibt, für die sie nicht gedacht war.
// Sollen sich Berichte ändern, schreibt
// `VERGLEICH_NEU=1 dart test test/stromlaufplan/beispiele_berichte_test.dart`
// die Aufzeichnungen neu; das Diff zeigt, was sich geändert hat.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  /// Eine Zeile des Berichts ohne das, was in der Aufgabe steht; eine erfüllte
  /// nennt nur ihre Punkte.
  Object? kurz(Map z) => z['erfuellt'] == true && z['nicht_angerechnet'] != true
      ? z['erreicht']
      : {
          for (final e in z.entries)
            if (!const {'id', 'art', 'ausdruck', 'kategorie'}.contains(e.key))
              e.key: e.value,
        };

  Map<String, Object?> berichte(String beispiel) {
    final aufgabe = beispielAufgabe(beispiel);
    final loesungen = [
      for (final f in Directory(
        'test/stromlaufplan/beispiele/$beispiel/loesungen',
      ).listSync())
        f.uri.pathSegments.last.replaceAll('.json', ''),
    ]..sort();
    final plaene = {
      for (final l in loesungen) l: beispielLoesung(beispiel, l),
      for (final g in (aufgabe['gegenproben'] as List? ?? []).cast<Map>())
        'Gegenprobe ${g['name']}': g['schaltung'],
      for (final t in (kern.rufe('PlanPruef.teilloesungen', [
        aufgabe,
      ]) as List).cast<Map>())
        'ohne ${t['kennzeichen']}': t['schaltung'],
    };
    return {
      for (final e in plaene.entries)
        e.key: () {
          final b = kern.bericht(aufgabe, e.value);
          return {
            'punkte': '${b['punkte']} von ${b['hoechstpunkte']}',
            'zustaende': b['zustaende'],
            if (b['gueltig'] != true) 'fehler': b['fehler'],
            'zeilen': {
              for (final z in (b['ergebnisse'] as List).cast<Map>())
                z['id'] as String: kurz(z),
            },
          };
        }(),
    };
  }

  for (final beispiel in [
    'selbsthaltung',
    'wendeschuetz',
    'stern-dreieck',
    'wendeschuetz-logo',
  ]) {
    test('$beispiel: die Berichte sind die aufgezeichneten', () {
      final ist = berichte(beispiel);
      final datei = File(
        'test/stromlaufplan/vergleich/$beispiel/berichte.json',
      );
      if (Platform.environment['VERGLEICH_NEU'] == '1') {
        datei.writeAsStringSync(
          '${const JsonEncoder.withIndent(' ').convert(ist)}\n',
        );
      }
      final soll = jsonDecode(datei.readAsStringSync()) as Map;
      expect(ist.keys, unorderedEquals(soll.keys));
      for (final name in ist.keys) {
        expect(ist[name], soll[name], reason: name);
      }
    });
  }
}
