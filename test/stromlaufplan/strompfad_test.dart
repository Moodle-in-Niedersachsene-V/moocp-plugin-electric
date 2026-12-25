import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Die Zweige des Stromlaufplans (`PlanSim.zweige`): Grundlage der automatischen
/// Strompfadnummern. Ein Zweig entsteht aus Bauteilen, deren waagerechte
/// Anschlussausdehnung sich überlappt; nur die Lage der Bauteile zählt.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async => js = await PlanEditorZugriff.laden());
  tearDownAll(() => js.freigeben());

  List<Map<String, Object?>> zweige(Object? plan) =>
      (js.rufe('PlanSim.zweige', [plan]) as List).cast();

  List<String> nummern(Object? plan) => [
    for (final z in zweige(plan)) z['nr'] as String,
  ];

  Map<String, Object?> b(String id, String typ, int x, int y, [int? dreh]) => {
    'id': id,
    'typ': typ,
    'x': x,
    'y': y,
    'dreh': ?dreh,
  };

  Map<String, Object?> plan(List<Map<String, Object?>> bauteile) => {
    'bauteile': bauteile,
    'leitungen': <Object?>[],
  };

  Map<String, Object?> muster(String beispiel) => jsonDecode(
    File('test/stromlaufplan/beispiele/$beispiel/loesungen/muster.json')
        .readAsStringSync(),
  ) as Map<String, Object?>;

  group('Zweige', () {
    test('ein leerer Plan hat keinen Zweig', () {
      expect(zweige(plan([])), isEmpty);
    });

    test('Bauteile untereinander sind ein Zweig, nebeneinander zwei', () {
      expect(
        nummern(
          plan([b('A', 'schliesser', 100, 100), b('B', 'spule', 100, 200)]),
        ),
        ['1'],
      );
      expect(
        nummern(
          plan([b('A', 'schliesser', 100, 100), b('B', 'spule', 200, 200)]),
        ),
        ['1', '2'],
      );
    });

    test('die Nummern gehen von links nach rechts, von 1 an', () {
      final z = zweige(
        plan([
          b('C', 'spule', 300, 100),
          b('A', 'spule', 100, 100),
          b('B', 'spule', 200, 100),
        ]),
      );
      expect([for (final e in z) e['nr']], ['1', '2', '3']);
      expect(
        [for (final e in z) e['bauteile']],
        [
          ['A'],
          ['B'],
          ['C'],
        ],
      );
      expect([for (final e in z) e['x1']], [100, 200, 300]);
    });

    test('ein dreipoliges Symbol zählt als ein Zweig', () {
      final z = zweige(plan([b('Q', 'hauptkontakt3', 100, 200)]));
      expect(z, hasLength(1));
      expect(z.single['x2'] as num, greaterThan(z.single['x1'] as num));
    });

    test('ein Bauteil im Nebenzweig bekommt eine eigene Nummer', () {
      final z = zweige(
        plan([
          b('S1', 'taster_s', 100, 100),
          b('Q1', 'schliesser', 160, 100),
          b('K', 'spule', 100, 200),
        ]),
      );
      expect(z, hasLength(2));
      expect(z.first['bauteile'], ['K', 'S1']);
      expect(z.last['bauteile'], ['Q1']);
    });

    test('ein gedrehtes Bauteil überdeckt seine ganze Breite', () {
      final ungedreht = zweige(plan([b('A', 'schliesser', 100, 100)]));
      final gedreht = zweige(plan([b('A', 'schliesser', 100, 100, 90)]));
      expect(ungedreht.single['x1'], ungedreht.single['x2']);
      expect(
        gedreht.single['x2'] as num,
        greaterThan(gedreht.single['x1'] as num),
      );
      // Das gedrehte Bauteil reicht über das daneben und macht daraus einen Zweig.
      final verbunden = zweige(
        plan([
          b('A', 'schliesser', 100, 100, 90),
          b('B', 'spule', gedreht.single['x2'] as int, 200),
        ]),
      );
      expect(verbunden, hasLength(1));
    });

    test('die Reihenfolge der Bauteile ändert nichts', () {
      for (final beispiel in [
        'selbsthaltung',
        'wendeschuetz',
        'stern-dreieck',
        'wendeschuetz-logo',
      ]) {
        final p = muster(beispiel);
        final bauteile = (p['bauteile'] as List).cast<Object?>();
        final umgekehrt = {...p, 'bauteile': bauteile.reversed.toList()};
        expect(zweige(umgekehrt), zweige(p), reason: beispiel);
      }
    });

    test('die Musterlösungen der Beispiele haben die erwarteten Zweige', () {
      expect(zweige(muster('selbsthaltung')), hasLength(5));
      expect(zweige(muster('wendeschuetz')), hasLength(7));
      expect(zweige(muster('stern-dreieck')), hasLength(8));
    });

    test('Zweige ohne Anschlüsse und nicht lesbare Bauteile zählen nicht', () {
      expect(zweige(plan([b('T', 'text', 100, 100)])), isEmpty);
      expect(
        nummern(
          plan([
            b('A', 'schliesser', 100, 100),
            b('X', 'gibtEsNicht', 100, 100),
            {'id': 'Y', 'typ': 'spule', 'x': 'links', 'y': 1},
          ]),
        ),
        ['1'],
      );
    });

    test('Fehler werfen nie: ein unlesbarer Plan hat keine Zweige', () {
      expect(zweige(null), isEmpty);
      expect(zweige(<String, Object?>{}), isEmpty);
      expect(zweige('Text'), isEmpty);
      expect(zweige({'bauteile': 5}), isEmpty);
    });
  });
}
