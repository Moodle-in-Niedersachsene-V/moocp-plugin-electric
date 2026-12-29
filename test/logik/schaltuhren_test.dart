import 'dart:convert';

import 'package:test/test.dart';

import '../support/zeit_kern_zugriff.dart';

const _alleTage = [1, 2, 3, 4, 5, 6, 7];

Map<String, Object?> _nocke(List<int> tage, String? ein, String? aus) => {
  'tage': tage,
  'ein': ein,
  'aus': aus,
};

Map<String, Object?> _woche(
  Map<String, Object?>? n1, [
  Map<String, Object?>? n2,
  Map<String, Object?>? n3,
  bool impuls = false,
]) => {
  'nocken': [n1, n2, n3],
  'impuls': impuls,
};

Map<String, Object?> _jahr(
  String ein,
  String aus, {
  bool jaehrlich = false,
  bool monatlich = false,
  bool impuls = false,
}) => {
  'ein': ein,
  'aus': aus,
  'jaehrlich': jaehrlich,
  'monatlich': monatlich,
  'impuls': impuls,
};

Map<String, Object?> _monatlich(String ein, String aus) =>
    _jahr(ein, aus, jaehrlich: true, monatlich: true);

void main() {
  late ZeitKernZugriff k;
  setUpAll(() async => k = await ZeitKernZugriff.laden());
  tearDownAll(() => k.freigeben());

  /// Die Umschaltungen der Uhr im Zeitraum `(von, bis]` als „Zeitpunkt Wert“;
  /// ein Impuls steht als „Zeitpunkt Impuls“.
  List<String> schaltungen(
    String typ,
    Map<String, Object?> par,
    String von,
    String bis,
  ) => (k.wert('''(function () {
        const n = Z.netz(${jsonEncode(einBaustein(typ, par))});
        const ende = ElektroKalender.ausText('$bis');
        const liste = [];
        let t = ElektroKalender.ausText('$von');
        for (let i = 0; i < 10000; i++) {
          const s = LogoZeit.naechsterSchaltpunkt(n, t);
          if (!s || s.bei > ende) return liste;
          t = s.bei;
          liste.push(ElektroKalender.anzeige(t) + ' ' + (s.impuls[0] ? 'Impuls' : s.werte[0]));
        }
        return 'kein Ende';
      })()''') as List).cast<String>();

  int wert(String typ, Map<String, Object?> par, String zeit) =>
      (k.wert(
            "LogoZeit.uhren(Z.netz(${jsonEncode(einBaustein(typ, par))}), ElektroKalender.ausText('$zeit'))",
          ) as List).single
          as int;

  group('Wochenschaltuhr', () {
    test('07:59:59 aus, 08:00:00 ein, im Lauf', () {
      final par = _woche(_nocke([1], '08:00', '17:00'));
      expect(wert('WOCHE', par, '2026-03-02T07:59:59'), 0);
      expect(wert('WOCHE', par, '2026-03-02T08:00:00'), 1);
      expect(
        k.lauf(
          einBaustein('WOCHE', par),
          kalender: '2026-03-02T07:59:59',
          bis: 5000,
        ),
        [
          [1000, 1],
        ],
      );
    });

    test('Zeitdiagramm: täglich, Dienstag, Wochenende', () {
      final par = _woche(
        _nocke(_alleTage, '06:30', '08:00'),
        _nocke([2], '03:10', '04:15'),
        _nocke([6, 7], '16:30', '23:10'),
      );
      expect(
        schaltungen('WOCHE', par, '2026-03-02T00:00:00', '2026-03-04T00:00:00'),
        [
          'Mo 02.03.2026 06:30:00 1',
          'Mo 02.03.2026 08:00:00 0',
          'Di 03.03.2026 03:10:00 1',
          'Di 03.03.2026 04:15:00 0',
          'Di 03.03.2026 06:30:00 1',
          'Di 03.03.2026 08:00:00 0',
        ],
      );
      expect(
        schaltungen('WOCHE', par, '2026-03-07T00:00:00', '2026-03-08T00:00:00'),
        [
          'Sa 07.03.2026 06:30:00 1',
          'Sa 07.03.2026 08:00:00 0',
          'Sa 07.03.2026 16:30:00 1',
          'Sa 07.03.2026 23:10:00 0',
        ],
      );
    });

    test('Nocken über Mitternacht und die Folge für den Samstag', () {
      final par = _woche(_nocke([1, 2, 3, 4, 5], '22:00', '06:00'));
      expect(
        schaltungen('WOCHE', par, '2026-03-05T12:00:00', '2026-03-09T12:00:00'),
        [
          'Do 05.03.2026 22:00:00 1',
          'Fr 06.03.2026 06:00:00 0',
          'Fr 06.03.2026 22:00:00 1',
          'Mo 09.03.2026 06:00:00 0',
        ],
      );
      expect(wert('WOCHE', par, '2026-03-08T12:00:00'), 1);
    });

    test('nur Ein und nur Aus', () {
      final ein = _woche(_nocke([3], '10:00', null));
      expect(
        schaltungen('WOCHE', ein, '2026-03-02T00:00:00', '2026-03-30T00:00:00'),
        isEmpty,
      );
      // Das Ereignis der Vorwoche gilt noch.
      expect(wert('WOCHE', ein, '2026-03-02T00:00:00'), 1);
      final aus = _woche(_nocke([3], null, '10:00'));
      expect(wert('WOCHE', aus, '2026-03-04T12:00:00'), 0);
      expect(
        schaltungen('WOCHE', aus, '2026-03-02T00:00:00', '2026-03-30T00:00:00'),
        isEmpty,
      );
    });

    test('Ein in einem Nocken, Aus in einem anderen', () {
      final par = _woche(
        _nocke([1], '10:00', null),
        _nocke([2], null, '10:00'),
      );
      expect(
        schaltungen('WOCHE', par, '2026-03-02T00:00:00', '2026-03-10T00:00:00'),
        [
          'Mo 02.03.2026 10:00:00 1',
          'Di 03.03.2026 10:00:00 0',
          'Mo 09.03.2026 10:00:00 1',
        ],
      );
    });

    test('ohne Ereignis ist Q = 0', () {
      for (final par in [
        _woche(null),
        _woche(_nocke([], '08:00', '09:00')),
        _woche(_nocke([1], null, null)),
      ]) {
        expect(wert('WOCHE', par, '2026-03-02T08:30:00'), 0);
        expect(
          schaltungen(
            'WOCHE',
            par,
            '2026-03-02T00:00:00',
            '2026-04-02T00:00:00',
          ),
          isEmpty,
        );
      }
    });

    test('gleiche Minute in zwei Nocken: der höhere Nocken gilt', () {
      final einGewinnt = _woche(
        _nocke([1], null, '08:00'),
        _nocke([1], '08:00', null),
      );
      final ausGewinnt = _woche(
        _nocke([1], '08:00', null),
        _nocke([1], null, '08:00'),
        _nocke([1], '07:00', null),
      );
      expect(wert('WOCHE', einGewinnt, '2026-03-02T08:00:00'), 1);
      expect(wert('WOCHE', ausGewinnt, '2026-03-02T08:00:00'), 0);
    });

    test('Grenzen 2000 und 2099', () {
      final par = _woche(_nocke([6], '00:00', '01:00'));
      expect(wert('WOCHE', par, '2000-01-01T00:00:00'), 1);
      expect(
        schaltungen('WOCHE', par, '2099-12-26T00:30:00', '2099-12-31T23:59:59'),
        ['Sa 26.12.2099 01:00:00 0'],
      );
    });

    test(
      'Impuls beim Durchlaufen, beim genauen Stellen, nicht beim Überspringen',
      () {
        final par = _woche(_nocke([1], '08:00', '17:00'), null, null, true);
        expect(wert('WOCHE', par, '2026-03-02T08:00:00'), 0);
        expect(
          schaltungen(
            'WOCHE',
            par,
            '2026-03-02T00:00:00',
            '2026-03-09T12:00:00',
          ),
          ['Mo 02.03.2026 08:00:00 Impuls', 'Mo 09.03.2026 08:00:00 Impuls'],
        );
        final bloecke = einBaustein('WOCHE', par);
        expect(k.lauf(bloecke, kalender: '2026-03-02T07:59:59', bis: 5000), [
          [1000, 1],
          [1000, 0],
        ]);
        expect(
          k.lauf(
            bloecke,
            stellen: [
              [500, '2026-03-02T08:00:00'],
            ],
            bis: 5000,
          ),
          [
            [500, 1],
            [500, 0],
          ],
        );
        expect(
          k.lauf(
            bloecke,
            stellen: [
              [500, '2026-03-02T08:00:01'],
            ],
            bis: 5000,
          ),
          isEmpty,
        );
      },
    );

    test('Uhr stellen lässt laufende Zeiten ungestört', () {
      final bloecke = [
        {
          'id': 'B001',
          'typ': 'EAV',
          'ein': ['I1'],
          'par': {'th': 5000, 'tl': 0},
        },
        {
          'id': 'B002',
          'typ': 'WOCHE',
          'ein': <String>[],
          'par': _woche(_nocke([1], '08:00', '17:00')),
        },
        {
          'id': 'Q1',
          'typ': 'Q',
          'ein': ['B001'],
        },
        {
          'id': 'Q2',
          'typ': 'Q',
          'ein': ['B002'],
        },
      ];
      expect(
        k.lauf(
          bloecke,
          aktionen: [
            [0, 1, 1],
          ],
          stellen: [
            [2000, '2026-03-02T09:00:00'],
          ],
          ausgaenge: 2,
          bis: 9000,
        ),
        [
          [2000, 0, 1],
          [5000, 1, 1],
        ],
      );
    });
  });

  group('Jahresschaltuhr', () {
    test('einmal von Datum bis Datum, Aus-Tag um 00:00', () {
      final par = _jahr('2026-03-01', '2026-03-03');
      expect(
        schaltungen('JAHR', par, '2000-01-01T00:00:00', '2099-12-31T00:00:00'),
        ['So 01.03.2026 00:00:00 1', 'Di 03.03.2026 00:00:00 0'],
      );
      expect(wert('JAHR', par, '2026-03-02T23:59:59'), 1);
      expect(wert('JAHR', par, '2026-03-03T00:00:00'), 0);
      expect(
        schaltungen(
          'JAHR',
          _jahr('2026-03-03', '2026-03-01'),
          '2000-01-01T00:00:00',
          '2099-12-31T00:00:00',
        ),
        isEmpty,
      );
    });

    test('jährlich 01.11. bis 01.03. über Neujahr, Jahre des Bereichs', () {
      final par = _jahr('2026-11-01', '2028-03-01', jaehrlich: true);
      expect(
        schaltungen('JAHR', par, '2026-01-01T00:00:00', '2099-12-31T00:00:00'),
        [
          'So 01.11.2026 00:00:00 1',
          'Mo 01.03.2027 00:00:00 0',
          'Mo 01.11.2027 00:00:00 1',
          'Mi 01.03.2028 00:00:00 0',
        ],
      );
      expect(wert('JAHR', par, '2026-01-15T00:00:00'), 0);
      expect(wert('JAHR', par, '2027-01-15T00:00:00'), 1);
    });

    test('29.2.: In 2027 entfällt das Einschalten, 2028 nicht', () {
      final par = _jahr('2028-02-29', '2028-03-10', jaehrlich: true);
      final breit = {...par, 'ein': '2028-02-29', 'aus': '2029-03-10'};
      expect(
        schaltungen(
          'JAHR',
          {...breit, 'ein': '2027-03-01'},
          '2027-01-01T00:00:00',
          '2027-03-02T00:00:00',
        ),
        ['Mo 01.03.2027 00:00:00 1'],
      );
      expect(
        schaltungen(
          'JAHR',
          breit,
          '2027-01-01T00:00:00',
          '2030-01-01T00:00:00',
        ),
        ['Di 29.02.2028 00:00:00 1', 'Fr 10.03.2028 00:00:00 0'],
      );
    });

    test('29.2. als Aus-Tag: 2027 am 1.3., 2028 am 29.2.', () {
      final par = _jahr('2027-02-01', '2028-02-29', jaehrlich: true);
      expect(
        schaltungen('JAHR', par, '2027-01-01T00:00:00', '2029-01-01T00:00:00'),
        [
          'Mo 01.02.2027 00:00:00 1',
          'Mo 01.03.2027 00:00:00 0',
          'Di 01.02.2028 00:00:00 1',
          'Di 29.02.2028 00:00:00 0',
        ],
      );
    });

    test('Handbuch: 15.12.2008 bis 07.01.2010 schaltet 2010 nicht mehr', () {
      final par = _jahr('2008-12-15', '2010-01-07', jaehrlich: true);
      expect(
        schaltungen('JAHR', par, '2000-01-01T00:00:00', '2099-12-31T00:00:00'),
        [
          'Mo 15.12.2008 00:00:00 1',
          'Mi 07.01.2009 00:00:00 0',
          'Di 15.12.2009 00:00:00 1',
          'Do 07.01.2010 00:00:00 0',
        ],
      );
    });

    test('Handbuch: monatlich vom 1. bis 5. in jedem Monat 2008 bis 2010', () {
      // Die Monate der Daten zählen nicht.
      for (final (ein, aus) in [
        ('2008-01-01', '2010-12-05'),
        ('2008-06-01', '2010-02-05'),
      ]) {
        final liste = schaltungen(
          'JAHR',
          _monatlich(ein, aus),
          '2000-01-01T00:00:00',
          '2099-01-01T00:00:00',
        );
        expect(liste, hasLength(2 * 36));
        expect(liste.take(4), [
          'Di 01.01.2008 00:00:00 1',
          'Sa 05.01.2008 00:00:00 0',
          'Fr 01.02.2008 00:00:00 1',
          'Di 05.02.2008 00:00:00 0',
        ]);
        expect(liste.skip(70), [
          'Mi 01.12.2010 00:00:00 1',
          'So 05.12.2010 00:00:00 0',
        ]);
      }
    });

    test('monatlich über den Monatswechsel, zuletzt im November', () {
      final liste = schaltungen(
        'JAHR',
        _monatlich('2026-01-20', '2026-01-10'),
        '2000-01-01T00:00:00',
        '2099-01-01T00:00:00',
      );
      expect(liste, hasLength(2 * 11));
      expect(liste.take(2), [
        'Di 20.01.2026 00:00:00 1',
        'Di 10.02.2026 00:00:00 0',
      ]);
      expect(liste.skip(20), [
        'Fr 20.11.2026 00:00:00 1',
        'Do 10.12.2026 00:00:00 0',
      ]);
    });

    test('monatlich: Der 31. fehlt im April', () {
      // Einschalten am 31. entfällt, Ausschalten am 1. des Folgemonats.
      expect(
        schaltungen(
          'JAHR',
          _monatlich('2026-01-31', '2026-12-02'),
          '2026-03-15T00:00:00',
          '2026-06-15T00:00:00',
        ),
        [
          'Di 31.03.2026 00:00:00 1',
          'Do 02.04.2026 00:00:00 0',
          'So 31.05.2026 00:00:00 1',
          'Di 02.06.2026 00:00:00 0',
        ],
      );
      expect(
        schaltungen(
          'JAHR',
          _monatlich('2026-01-20', '2026-12-31'),
          '2026-04-15T00:00:00',
          '2026-06-15T00:00:00',
        ),
        [
          'Mo 20.04.2026 00:00:00 1',
          'Fr 01.05.2026 00:00:00 0',
          'Mi 20.05.2026 00:00:00 1',
          'So 31.05.2026 00:00:00 0',
        ],
      );
    });

    test('monatlich 1. bis 31.: Aus am 1. fällt auf Ein, es bleibt an', () {
      final par = _monatlich('2026-01-01', '2026-12-31');
      expect(
        schaltungen('JAHR', par, '2026-03-15T00:00:00', '2026-07-15T00:00:00'),
        [
          'Di 31.03.2026 00:00:00 0',
          'Mi 01.04.2026 00:00:00 1',
          'So 31.05.2026 00:00:00 0',
          'Mo 01.06.2026 00:00:00 1',
        ],
      );
    });

    test('Impulsausgabe: Vom Aus-Datum zählt nur das Jahr', () {
      List<String> pulse(Map<String, Object?> par) => schaltungen(
        'JAHR',
        par,
        '2000-01-01T00:00:00',
        '2099-12-31T00:00:00',
      );
      // Handbuch: jährlich am 15.03. in 2008, 2009 und 2010.
      expect(
        pulse(_jahr('2008-03-15', '2010-01-01', jaehrlich: true, impuls: true)),
        [
          'Sa 15.03.2008 00:00:00 Impuls',
          'So 15.03.2009 00:00:00 Impuls',
          'Mo 15.03.2010 00:00:00 Impuls',
        ],
      );
      expect(pulse(_jahr('2008-03-15', '2008-01-01', impuls: true)), [
        'Sa 15.03.2008 00:00:00 Impuls',
      ]);
      expect(
        pulse({..._monatlich('2008-01-31', '2008-01-31'), 'impuls': true}),
        hasLength(7),
      );
    });

    test('monatlich ohne jährlich ist ungültig', () {
      final par = _jahr('2026-01-01', '2026-01-05', monatlich: true);
      expect(k.rufe('LogoZeit.pruefePar', ['JAHR', par]), [
        'Monatlich geht nur zusammen mit jährlich.',
      ]);
    });

    test('Grenzen 2000 und 2099', () {
      final par = _jahr('2000-01-01', '2099-12-31');
      expect(wert('JAHR', par, '2000-01-01T00:00:00'), 1);
      expect(
        schaltungen('JAHR', par, '2000-01-01T00:00:00', '2099-12-31T23:59:59'),
        ['Do 31.12.2099 00:00:00 0'],
      );
      expect(
        schaltungen(
          'JAHR',
          _jahr('2000-12-31', '2099-01-02', jaehrlich: true),
          '2098-06-01T00:00:00',
          '2099-12-31T23:59:59',
        ),
        ['Mi 31.12.2098 00:00:00 1', 'Fr 02.01.2099 00:00:00 0'],
      );
    });

    test('Impuls beim Durchlaufen und beim genauen Stellen', () {
      final par = _jahr('2026-03-03', '2026-03-05', impuls: true);
      expect(wert('JAHR', par, '2026-03-04T00:00:00'), 0);
      final bloecke = einBaustein('JAHR', par);
      expect(k.lauf(bloecke, kalender: '2026-03-02T23:59:59', bis: 5000), [
        [1000, 1],
        [1000, 0],
      ]);
      expect(
        k
            .lauf(
              bloecke,
              stellen: [
                [10, '2026-03-03T00:00:00'],
              ],
              bis: 5000,
            )
            .length,
        2,
      );
      expect(
        k.lauf(
          bloecke,
          stellen: [
            [10, '2026-03-04T00:00:00'],
          ],
          bis: 5000,
        ),
        isEmpty,
      );
    });
  });

  group('uhrGraph', () {
    Map<String, Object?> graph(List<Map<String, Object?>> bloecke) =>
        (k.wert('LogoZeit.uhrGraph(Z.netz(${jsonEncode(bloecke)}))') as Map)
            .cast();

    Map<String, Object?> uhr(String id, String typ, Map<String, Object?> par) =>
        {'id': id, 'typ': typ, 'ein': <String>[], 'par': par};

    test('ohne Uhren ein Start und kein Übergang', () {
      expect(graph([]), {
        'starts': [<int>[]],
        'folgen': {'': <Object>[]},
      });
    });

    test('Wochenschaltuhren schalten nur an ihren Schaltpunkten', () {
      final g = graph([
        uhr('B001', 'WOCHE', _woche(_nocke([1], '08:00', '10:00'))),
        uhr('B002', 'WOCHE', _woche(_nocke([1], '09:00', '11:00'))),
      ]);
      expect(
        g['starts'],
        unorderedEquals([
          [0, 0],
          [1, 0],
          [1, 1],
          [0, 1],
        ]),
      );
      final folgen = g['folgen'] as Map;
      List<Object?> nach(String von) => [
        for (final f in folgen[von] as List) (f as Map)['werte'],
      ];
      expect(nach('00'), [
        [1, 0],
      ]);
      expect(nach('10'), [
        [1, 1],
      ]);
      expect(nach('11'), [
        [0, 1],
      ]);
      expect(nach('01'), [
        [0, 0],
      ]);
    });

    test('beide Gruppen unabhängig, um 00:00 auch gemeinsam', () {
      final g = graph([
        uhr('B001', 'JAHR', _jahr('2026-03-01', '2026-03-03')),
        uhr('B002', 'WOCHE', _woche(_nocke([1], '00:00', '10:00'))),
      ]);
      final folgen = g['folgen'] as Map;
      Set<String> nach(String von) => {
        for (final f in folgen[von] as List)
          ((f as Map)['werte'] as List).join(),
      };
      expect(nach('00'), {'01', '10', '11'});
      // Beide zugleich aus geht nicht: Die Wochenschaltuhr schaltet um 00:00 nur ein.
      expect(nach('11'), {'10', '01'});
    });

    test('Impulse stehen an den Übergängen', () {
      final g = graph([
        uhr(
          'B001',
          'WOCHE',
          _woche(_nocke([1], '08:00', null), null, null, true),
        ),
      ]);
      expect(g, {
        'starts': [
          [0],
        ],
        'folgen': {
          '0': [
            {
              'werte': [0],
              'impuls': [1],
            },
          ],
        },
      });
    });
  });
}
