import 'dart:convert';

import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

Map<String, Object?> _gueltig() =>
    (jsonDecode(jsonEncode(_roh())) as Map).cast<String, Object?>();

Map<String, Object?> _roh() => {
  'bauteile': [
    {
      'id': 'B1',
      'typ': 'schiene',
      'leiter': 'L1',
      'x': 40,
      'y': 40,
      'laenge': 600,
    },
    {
      'id': 'B2',
      'typ': 'ls1',
      'x': 120,
      'y': 80,
      'bmk': 'F1',
      'text': 'Steuersicherung',
      'anschluesse': {'o1': '1', 'u1': '2'},
      'lage': {
        'bmk': [-30, 0],
      },
    },
    {
      'id': 'B7',
      'typ': 'spule_anzug',
      'x': 300,
      'y': 400,
      'bmk': 'K1',
      'zeit': 5,
    },
    {'id': 'B9', 'typ': 'text', 'x': 500, 'y': 60, 'text': 'Rechtslauf'},
  ],
  'leitungen': [
    {
      'id': 'V1',
      'punkte': [
        [120, 40],
        [120, 80],
      ],
    },
    {'id': 'V2', 'von': 'B2.u1', 'nach': 'B7.o'},
    {'id': 'V3', 'von': 'B1', 'nach': 'V1'},
  ],
  'strompfade': [
    {'x': 120, 'nr': '1'},
  ],
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  /// Fehler der gültigen Schaltung, nachdem [aendere] sie verändert hat.
  List<String> fehlerNach(void Function(Map<String, Object?> s) aendere) {
    final s = _gueltig();
    aendere(s);
    return kern.fehler(s);
  }

  List<Map<String, Object?>> bauteile(Map<String, Object?> s) =>
      (s['bauteile']! as List).cast();
  List<Map<String, Object?>> leitungen(Map<String, Object?> s) =>
      (s['leitungen']! as List).cast();

  group('gültige Schaltung', () {
    test('wird ohne Fehler gelesen, beide Schreibweisen der Leitungen', () {
      final r = kern.lies(_gueltig());
      expect(r['fehler'], isEmpty);
      expect(r['bauteile'], hasLength(4));
      expect(r['leitungen'], hasLength(3));
      expect(r['strompfade'], [
        {'x': 120, 'nr': '1'},
      ]);
    });

    test('Vorgabewerte werden gesetzt', () {
      final liste = kern.lies(_gueltig())['bauteile']! as List;
      final b = liste[0] as Map;
      expect(b['dreh'], 0);
      expect(b['bmk'], '');
      expect(b['anschluesse'], <String, Object?>{});
      expect(b['lage'], <String, Object?>{});
      final f1 = liste[1] as Map;
      expect(f1['bmk'], 'F1');
      expect(f1['lage'], {
        'bmk': [-30, 0],
      });
    });

    test('unbekannte Felder bleiben unverändert', () {
      final s = _gueltig();
      bauteile(s)[1]['fest'] = true;
      bauteile(s)[1]['weitere'] = {'a': 1};
      leitungen(s)[0]['farbe'] = 'rot';
      final r = kern.lies(s);
      expect((r['bauteile']! as List)[1], containsPair('fest', true));
      expect((r['bauteile']! as List)[1], containsPair('weitere', {'a': 1}));
      expect((r['leitungen']! as List)[0], containsPair('farbe', 'rot'));
    });

    test('negative Lagen auf dem Raster sind gültig', () {
      expect(
        fehlerNach((s) {
          bauteile(s)[3]['x'] = -20;
        }),
        isEmpty,
      );
    });
  });

  group('Fehler', () {
    test('keine Schaltung', () {
      for (final falsch in [null, 5, 'x', <Object?>[]]) {
        expect(kern.fehler(falsch), hasLength(1), reason: '$falsch');
      }
    });

    test('Listen fehlen oder haben die falsche Art', () {
      expect(kern.fehler({'leitungen': []}).single, contains('„bauteile“'));
      expect(kern.fehler({'bauteile': []}).single, contains('„leitungen“'));
      expect(kern.fehler({'bauteile': {}, 'leitungen': 'x'}), hasLength(2));
      expect(
        kern.fehler({'bauteile': [], 'leitungen': [], 'strompfade': 3}),
        hasLength(1),
      );
    });

    test('Einträge, die keine Objekte sind', () {
      expect(
        kern.fehler({
          'bauteile': [5],
          'leitungen': ['x'],
        }),
        [contains('Bauteil Nr. 1'), contains('Leitung Nr. 1')],
      );
    });

    test('unbekannter Typ nennt das Bauteil', () {
      final f = fehlerNach((s) {
        bauteile(s)[3]['typ'] = 'dampfmaschine';
      });
      expect(
        f.single,
        allOf(contains('Bauteil B9'), contains('dampfmaschine')),
      );
    });

    test('doppelte Kennung, auch zwischen Bauteil und Leitung', () {
      final f = fehlerNach((s) {
        leitungen(s)[2]['id'] = 'B2';
      });
      expect(f.single, allOf(contains('B2'), contains('mehrfach')));
    });

    test('fehlende Kennung', () {
      final f = fehlerNach((s) {
        bauteile(s)[3].remove('id');
      });
      expect(f.single, contains('Kennung'));
    });

    test('Lage nicht auf dem Raster oder keine ganze Zahl', () {
      for (final wert in [15, 10.5, '10']) {
        final f = fehlerNach((s) {
          bauteile(s)[1]['x'] = wert;
        });
        expect(
          f.single,
          allOf(
            startsWith('F1 (Leitungsschutzschalter, einpolig)'),
            contains('Raster'),
          ),
          reason: '$wert',
        );
      }
      expect(
        fehlerNach((s) {
          bauteile(s)[1].remove('y');
        }),
        hasLength(1),
      );
    });

    test('ohne Kennzeichen heißt das Bauteil nach Typ und Kennung', () {
      final f = fehlerNach((s) {
        bauteile(s)[3]['y'] = 5;
      });
      expect(f.single, startsWith('Freier Text B9'));
    });

    test('Drehung', () {
      for (final wert in [45, '90', 360]) {
        final f = fehlerNach((s) {
          bauteile(s)[1]['dreh'] = wert;
        });
        expect(f.single, allOf(startsWith('F1'), contains('Drehung')));
      }
      expect(
        fehlerNach((s) {
          bauteile(s)[1]['dreh'] = 270;
        }),
        isEmpty,
      );
    });

    test('Schiene ohne gültigen Leiter', () {
      for (final wert in ['L4', null, 1]) {
        final f = fehlerNach((s) {
          bauteile(s)[0]['leiter'] = wert;
        });
        expect(f.single, allOf(startsWith('Schiene B1'), contains('Leiter')));
      }
      expect(
        fehlerNach((s) {
          bauteile(s)[0].remove('leiter');
        }),
        hasLength(1),
      );
    });

    test('Schiene ohne gültige Länge', () {
      for (final wert in [0, -100, 55, 'lang', null]) {
        final f = fehlerNach((s) {
          bauteile(s)[0]['laenge'] = wert;
        });
        expect(f.single, allOf(startsWith('Schiene B1'), contains('Länge')));
      }
    });

    test('Zeit an einem Typ ohne Zeit', () {
      final f = fehlerNach((s) {
        bauteile(s)[1]['zeit'] = 3;
      });
      expect(f.single, allOf(startsWith('F1'), contains('Zeit')));
    });

    test('Zeit keine positive Zahl', () {
      for (final wert in [0, -1, '5', null]) {
        final f = fehlerNach((s) {
          bauteile(s)[2]['zeit'] = wert;
        });
        expect(f.single, allOf(startsWith('K1'), contains('Zeit')));
      }
      expect(
        fehlerNach((s) {
          bauteile(s)[2]['zeit'] = 2.5;
        }),
        isEmpty,
      );
    });

    test('Leitung mit weniger als zwei Punkten', () {
      final f = fehlerNach((s) {
        leitungen(s)[0]['punkte'] = [
          [120, 40],
        ];
      });
      expect(
        f.single,
        allOf(startsWith('Leitung V1'), contains('zwei Punkte')),
      );
    });

    test('Leitung schräg', () {
      final f = fehlerNach((s) {
        leitungen(s)[0]['punkte'] = [
          [120, 40],
          [130, 80],
        ];
      });
      expect(f.single, allOf(startsWith('Leitung V1'), contains('schräg')));
    });

    test('Leitungspunkt neben dem Raster', () {
      final f = fehlerNach((s) {
        leitungen(s)[0]['punkte'] = [
          [120, 40],
          [120, 85],
        ];
      });
      expect(f.single, allOf(startsWith('Leitung V1'), contains('(120, 85)')));
    });

    test('Leitung ohne Punkte und ohne beide Enden', () {
      for (final rest in [
        <String, Object?>{},
        {'von': 'B2.u1'},
        {'nach': 'B2.u1'},
      ]) {
        final f = fehlerNach((s) {
          leitungen(s)[0]
            ..remove('punkte')
            ..addAll(rest);
        });
        expect(f.single, allOf(startsWith('Leitung V1'), contains('Punkte')));
      }
    });

    test('Ende mit falscher Schreibweise', () {
      for (final wert in ['B2.', '.o', 'B2.o.x', 'B 2', 5]) {
        final f = fehlerNach((s) {
          leitungen(s)[1]['von'] = wert;
        });
        expect(
          f.single,
          allOf(startsWith('Leitung V2'), contains('nicht lesbar')),
          reason: '$wert',
        );
      }
    });

    test('Ende nennt etwas, das es nicht gibt', () {
      var f = fehlerNach((s) {
        leitungen(s)[1]['nach'] = 'B8.o';
      });
      expect(f.single, allOf(contains('Leitung V2'), contains('B8')));
      f = fehlerNach((s) {
        leitungen(s)[1]['nach'] = 'V9';
      });
      expect(f.single, contains('V9'));
    });

    test('Ende nennt einen Anschluss, den das Bauteil nicht hat', () {
      var f = fehlerNach((s) {
        leitungen(s)[1]['von'] = 'B2.o';
      });
      expect(
        f.single,
        allOf(contains('F1'), contains('„o“'), contains('o1, u1')),
      );
      f = fehlerNach((s) {
        leitungen(s)[1]['von'] = 'B1.s';
      });
      expect(f.single, contains('Schiene B1'));
    });

    test('Ende nennt ein Bauteil ohne Anschluss, das keine Schiene ist', () {
      final f = fehlerNach((s) {
        leitungen(s)[1]['von'] = 'B2';
      });
      expect(
        f.single,
        allOf(contains('Leitung V2'), contains('keine Schiene')),
      );
    });

    test('Leitung darf auf eine später genannte zeigen', () {
      expect(
        fehlerNach((s) {
          leitungen(s)[0]['von'] = 'V3';
          leitungen(s)[0]['nach'] = 'V2';
        }),
        isEmpty,
      );
    });

    test('Strompfad ohne Zahl x oder ohne Nummer als Text', () {
      for (final eintrag in [
        <String, Object?>{'nr': '1'},
        {'x': '120', 'nr': '1'},
        {'x': 120},
        {'x': 120, 'nr': 1},
      ]) {
        final f = fehlerNach((s) {
          s['strompfade'] = [eintrag];
        });
        expect(f.single, contains('Strompfadnummer'), reason: '$eintrag');
      }
    });

    test('mehrere Fehler kommen alle, in der Reihenfolge der Eingabe', () {
      final f = fehlerNach((s) {
        bauteile(s)[1]['x'] = 15;
        bauteile(s)[3]['dreh'] = 7;
      });
      expect(f, [startsWith('F1'), startsWith('Freier Text B9')]);
    });
  });
}
