import 'package:test/test.dart';

import '../support/erkundung_zugriff.dart';

/// Die Spielmaschine ist ein Zähler von 0 bis `max`: `plus` zählt hoch,
/// `reset` setzt auf 0 zurück. Beobachtet wird `[n]`. Mit den Optionen
/// (JSON) wird sie verbogen:
/// - `starts`: Startwerte (Standard `[0]`)
/// - `schwingtBei`: `plus` auf diesen Wert schwingt (`schritt` gibt null)
/// - `abweichungBei`: bei diesem Wert beobachtet die Maschine 9 statt n
/// - `zeitBei`: bei diesem Wert steht ein Zeitereignis an, das um 1 hochzählt
/// - `startSchwingt`: das Einschalten der zweiten Startstellung schwingt
/// - `umgekehrt`: Ereignisfelder in anderer Reihenfolge angelegt
const _spielmaschine = '''
var Spiel = {
  maschine: function (opt) {
    var starts = opt.starts || [0];
    var max = opt.max === undefined ? 5 : opt.max;
    function ev(q) { return opt.umgekehrt ? { x: 1, q: q } : { q: q, x: 1 }; }
    return {
      quellen: ['plus', 'reset'],
      starts: function () {
        if (opt.startSchwingt) return [{ n: 1 }, null];
        return starts.map(function (n) { return { n: n }; }); },
      moegliche: function (z) {
        var l = [];
        if (z.n < max) l.push(ev('plus'));
        if (z.n > 0) l.push(ev('reset'));
        if (opt.zeitBei === z.n) l.push(ev('zeit'));
        return l;
      },
      schritt: function (z, e) {
        if (e.q === 'reset') return { n: 0 };
        if (e.q === 'zeit') return { n: z.n + 1 };
        if (opt.schwingtBei === z.n + 1) return null;
        return { n: z.n + 1 };
      },
      schluessel: function (z) { return 'n' + z.n; },
      beobachte: function (z) { return [opt.abweichungBei === z.n ? 9 : z.n]; }
    };
  },
  pruefung: function (p) {
    return {
      art: p.art,
      pruefe: function (v, n) {
        if (p.sprung) return !(v[0] === p.sprung[0] && n[0] === p.sprung[1]);
        return p.gleich ? n[0] === p.wert : n[0] !== p.wert;
      }
    };
  },
  erkunde: function (opt, pruefungen, grenze) {
    return ElektroErkundung.erkunde(Spiel.maschine(opt), pruefungen.map(Spiel.pruefung), grenze);
  },
  einmal: function (opt, pruefungen, grenze) {
    var s = Spiel.erkunde(opt, pruefungen, grenze);
    s.laufe();
    return s.ergebnis;
  },
  inSchritten: function (opt, pruefungen, grenze, schritte) {
    var s = Spiel.erkunde(opt, pruefungen, grenze);
    var scheiben = 0;
    while (!s.fertig) { s.laufeSchritte(schritte); scheiben++; }
    return { ergebnis: s.ergebnis, scheiben: scheiben };
  },
  mitUhr: function (opt, pruefungen, grenze, budget) {
    var s = Spiel.erkunde(opt, pruefungen, grenze);
    var t = 0;
    var uhr = function () { t++; return t; };
    var scheiben = 0;
    while (!s.fertig) { s.laufe(t + budget, uhr); scheiben++; }
    return { ergebnis: s.ergebnis, scheiben: scheiben };
  },
  vergleiche: function (a, b, grenze) {
    var s = ElektroErkundung.vergleiche(Spiel.maschine(a), Spiel.maschine(b), grenze);
    s.laufe();
    return s.ergebnis;
  },
  vergleicheInSchritten: function (a, b, grenze, schritte) {
    var s = ElektroErkundung.vergleiche(Spiel.maschine(a), Spiel.maschine(b), grenze);
    while (!s.fertig) s.laufeSchritte(schritte);
    return s.ergebnis;
  }
};
''';

Map<String, Object?> _map(Object? o) => (o as Map).cast();

Map<String, Object?> _plus(int x) => {'q': 'plus', 'x': 1};
Map<String, Object?> _ev(String q) => {'q': q, 'x': 1};

void main() {
  late ErkundungZugriff kern;

  setUpAll(
    () async => kern = await ErkundungZugriff.laden(zusatz: _spielmaschine),
  );
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> erkunde(
    Map<String, Object?> opt,
    List<Map<String, Object?>> pruefungen, [
    int grenze = 1000,
  ]) => _map(kern.rufe('Spiel.einmal', [opt, pruefungen, grenze]));

  Map<String, Object?> pruefung(Map<String, Object?> ergebnis, int i) =>
      _map((ergebnis['pruefungen'] as List)[i]);

  group('Suche', () {
    test('das kürzeste Gegenbeispiel einer immer-Prüfung', () {
      final e = erkunde({}, [
        {'art': 'immer', 'wert': 3},
      ]);
      final p = pruefung(e, 0);
      expect(p['erfuellt'], isFalse);
      expect(p['spur'], {
        'startNr': 0,
        'start': {'n': 0},
        'ablauf': [_plus(0), _plus(0), _plus(0)],
      });
      expect(e['status'], 'fertig');
    });

    test('mehrere Startzustände: der kürzeste Weg gewinnt', () {
      final e = erkunde(
        {
          'starts': [0, 2],
        },
        [
          {'art': 'immer', 'wert': 3},
        ],
      );
      expect(pruefung(e, 0)['spur'], {
        'startNr': 1,
        'start': {'n': 2},
        'ablauf': [_plus(0)],
      });
    });

    test('die Prüfung sieht Schritte: ein verbotener Sprung', () {
      final e = erkunde({}, [
        {
          'art': 'immer',
          'sprung': [2, 3],
        },
        {
          'art': 'immer',
          'sprung': [4, 0],
        },
      ]);
      expect(pruefung(e, 0)['spur'], {
        'startNr': 0,
        'start': {'n': 0},
        'ablauf': [_plus(0), _plus(0), _plus(0)],
      });
      // Der Sprung 4 -> 0 über reset: erst nach vier plus, dann reset.
      expect((pruefung(e, 1)['spur'] as Map)['ablauf'], [
        _plus(0),
        _plus(0),
        _plus(0),
        _plus(0),
        _ev('reset'),
      ]);
    });

    test('das Einschalten ist ein Schritt aus lauter Nullen', () {
      final e = erkunde(
        {
          'starts': [2],
        },
        [
          {
            'art': 'immer',
            'sprung': [0, 2],
          },
        ],
      );
      final p = pruefung(e, 0);
      expect(p['erfuellt'], isFalse);
      expect((p['spur'] as Map)['ablauf'], isEmpty);
    });

    test('eine Prüfung, die überall gilt', () {
      final e = erkunde({}, [
        {'art': 'immer', 'wert': 9},
      ]);
      expect(pruefung(e, 0), {'art': 'immer', 'erfuellt': true, 'spur': null});
      expect(e['zustaende'], 6);
      expect(e['status'], 'fertig');
    });

    test('erreichbar: der kürzeste Zeuge, oder nie erreicht', () {
      final e = erkunde({}, [
        {'art': 'erreichbar', 'gleich': true, 'wert': 3},
        {'art': 'erreichbar', 'gleich': true, 'wert': 7},
      ]);
      expect(pruefung(e, 0)['erfuellt'], isTrue);
      expect((pruefung(e, 0)['spur'] as Map)['ablauf'], [
        _plus(0),
        _plus(0),
        _plus(0),
      ]);
      expect(pruefung(e, 1), {
        'art': 'erreichbar',
        'erfuellt': false,
        'spur': null,
      });
    });

    test('ein Schritt, der nicht einschwingt, beendet die Suche', () {
      final e = erkunde(
        {'schwingtBei': 3},
        [
          {'art': 'immer', 'wert': 9},
          {'art': 'immer', 'wert': 1},
        ],
      );
      expect(e['status'], 'schwingt');
      expect(e['schwingt'], {
        'startNr': 0,
        'start': {'n': 0},
        'ablauf': [_plus(0), _plus(0), _plus(0)],
      });
      // Offen bleibt, was die Suche nicht mehr entscheiden konnte; was
      // vorher feststand, bleibt stehen.
      expect(pruefung(e, 0)['erfuellt'], isNull);
      expect(pruefung(e, 1)['erfuellt'], isFalse);
    });

    test('schwingt schon das Einschalten, ist der Ablauf leer', () {
      final e = erkunde(
        {'startSchwingt': true},
        [
          {'art': 'immer', 'wert': 99},
        ],
      );
      expect(e['status'], 'schwingt');
      expect(e['schwingt'], {'startNr': 1, 'start': null, 'ablauf': []});
    });

    test('die Grenze: unbestimmt, was nicht entschieden ist', () {
      final e = erkunde(
        {'max': 50},
        [
          {'art': 'immer', 'wert': 99},
          {'art': 'immer', 'wert': 2},
          {'art': 'erreichbar', 'gleich': true, 'wert': 40},
        ],
        10,
      );
      expect(e['status'], 'grenze');
      expect(pruefung(e, 0)['erfuellt'], isNull);
      expect(pruefung(e, 1)['erfuellt'], isFalse);
      expect(pruefung(e, 2)['erfuellt'], isNull);
    });

    test('Wiederaufnahme in Scheiben gibt dasselbe Ergebnis', () {
      final pruefungen = [
        {'art': 'immer', 'wert': 4},
        {'art': 'erreichbar', 'gleich': true, 'wert': 5},
        {'art': 'immer', 'wert': 9},
      ];
      final einmal = erkunde({'max': 8}, pruefungen);
      final scheiben = _map(
        kern.rufe('Spiel.inSchritten', [
          {'max': 8},
          pruefungen,
          1000,
          1,
        ]),
      );
      expect(scheiben['scheiben'], greaterThan(3));
      expect(scheiben['ergebnis'], einmal);
    });

    test('Wiederaufnahme mit einer hereingereichten Uhr', () {
      final pruefungen = [
        {'art': 'immer', 'wert': 4},
      ];
      final einmal = erkunde({'max': 8}, pruefungen);
      final mitUhr = _map(
        kern.rufe('Spiel.mitUhr', [
          {'max': 8},
          pruefungen,
          1000,
          2,
        ]),
      );
      expect(mitUhr['scheiben'], greaterThan(1));
      expect(mitUhr['ergebnis'], einmal);
    });

    test('das Ergebnis ist erst nach dem Ende da', () {
      final ergebnis = kern.rufe('''(function () {
        var s = Spiel.erkunde({}, [], 1000);
        var vorher = s.ergebnis;
        s.laufeSchritte(1);
        return { vorher: vorher, fertig: s.fertig };
      })''', []);
      expect(_map(ergebnis), {'vorher': null, 'fertig': false});
    });

    test('eine unbekannte Art der Prüfung wird abgelehnt', () {
      expect(
        () => kern.rufe('Spiel.einmal', [
          <String, Object?>{},
          [
            {'art': 'irgendwann', 'wert': 1},
          ],
          10,
        ]),
        throwsStateError,
      );
    });
  });

  group('Produktsuche', () {
    Map<String, Object?> vergleiche(
      Map<String, Object?> a,
      Map<String, Object?> b, [
      int grenze = 1000,
    ]) => _map(kern.rufe('Spiel.vergleiche', [a, b, grenze]));

    test('zwei gleiche Maschinen sind gleich', () {
      final e = vergleiche({}, {});
      expect(e['ergebnis'], 'gleich');
      expect(e['spur'], isNull);
      expect(e['zustaende'], 6);
    });

    test('Ereignisse gleich, auch wenn die Felder anders liegen', () {
      expect(vergleiche({}, {'umgekehrt': true})['ergebnis'], 'gleich');
    });

    test(
      'ein Unterschied erst nach mehreren Schritten, mit kürzester Spur',
      () {
        final e = vergleiche({}, {'abweichungBei': 4});
        expect(e['ergebnis'], 'verschieden');
        expect(e['spur'], {
          'startNr': 0,
          'startA': {'n': 0},
          'startB': {'n': 0},
          'ablauf': [_plus(0), _plus(0), _plus(0), _plus(0)],
        });
        expect(e['beobachtungA'], [4]);
        expect(e['beobachtungB'], [9]);
      },
    );

    test('ein Unterschied schon beim Einschalten', () {
      final e = vergleiche({}, {'abweichungBei': 0});
      expect(e['ergebnis'], 'verschieden');
      expect((e['spur'] as Map)['ablauf'], isEmpty);
    });

    test(
      'nur ein Zeitereignis in einer Maschine: die andere bleibt stehen',
      () {
        final e = vergleiche({}, {'zeitBei': 2});
        expect(e['ergebnis'], 'verschieden');
        expect((e['spur'] as Map)['ablauf'], [_plus(0), _plus(0), _ev('zeit')]);
        expect(e['beobachtungA'], [2]);
        expect(e['beobachtungB'], [3]);
      },
    );

    test('schwingt nur eine Maschine, ist das ein Unterschied', () {
      final e = vergleiche({}, {'schwingtBei': 2});
      expect(e['ergebnis'], 'verschieden');
      expect((e['spur'] as Map)['ablauf'], [_plus(0), _plus(0)]);
      expect(e['beobachtungA'], [2]);
      expect(e['beobachtungB'], isNull);
    });

    test('schwingen beide an derselben Stelle, sind sie gleich', () {
      final e = vergleiche({'schwingtBei': 2}, {'schwingtBei': 2});
      expect(e['ergebnis'], 'gleich');
    });

    test('die Grenze: unbestimmt', () {
      final e = vergleiche({'max': 50}, {'max': 50}, 10);
      expect(e['ergebnis'], 'unbestimmt');
      expect(e['spur'], isNull);
    });

    test('Scheiben geben dasselbe Ergebnis wie ein Lauf', () {
      final a = <String, Object?>{};
      final b = {'abweichungBei': 4};
      expect(
        kern.rufe('Spiel.vergleicheInSchritten', [a, b, 1000, 1]),
        vergleiche(a, b),
      );
    });

    test('verschiedene Quellen oder Startzahlen sind ein Programmfehler', () {
      expect(
        () => kern.rufe('Spiel.vergleiche', [
          <String, Object?>{},
          {
            'starts': [0, 1],
          },
          10,
        ]),
        throwsStateError,
      );
    });
  });
}
