import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

Map<String, Object?> _schiene(String id, int y, {String leiter = 'L1'}) => {
  'id': id,
  'typ': 'schiene',
  'leiter': leiter,
  'x': 0,
  'y': y,
  'laenge': 100,
};

Map<String, Object?> _kontakt(String id, int x, int y, {int dreh = 0}) => {
  'id': id,
  'typ': 'schliesser',
  'x': x,
  'y': y,
  'dreh': dreh,
};

Map<String, Object?> _leitung(String id, List<List<int>> punkte) => {
  'id': id,
  'punkte': punkte,
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Map<String, int> abschnitt(Map<String, Object?> n, String name) => {
    for (final e in (n[name] as Map).entries) '${e.key}': e.value as int,
  };

  Map<String, Object?> netze(
    List<Map<String, Object?>> bauteile,
    List<Map<String, Object?>> leitungen,
  ) => kern.netze({'bauteile': bauteile, 'leitungen': leitungen});

  group('Verbindungsregel', () {
    test('das Ende einer Leitung auf einem Anschluss verbindet', () {
      final n = netze(
        [_kontakt('S1', 20, 20)],
        [
          _leitung('V1', [
            [20, 0],
            [20, 20],
          ]),
        ],
      );
      expect(abschnitt(n, 'anschluss')['S1.o'], abschnitt(n, 'leitung')['V1']);
      expect(
        abschnitt(n, 'anschluss')['S1.u'],
        isNot(abschnitt(n, 'leitung')['V1']),
      );
      expect(n['anzahl'], 2);
    });

    test('das Ende einer Leitung auf einer anderen Leitung verbindet', () {
      final n = netze([], [
        _leitung('V1', [
          [20, 20],
          [20, 60],
        ]),
        _leitung('V2', [
          [0, 40],
          [20, 40],
        ]),
      ]);
      expect(abschnitt(n, 'leitung')['V1'], abschnitt(n, 'leitung')['V2']);
    });

    test('das Ende einer Leitung auf einer Schiene verbindet', () {
      final n = netze(
        [_schiene('R1', 0)],
        [
          _leitung('V1', [
            [50, 0],
            [50, 30],
          ]),
        ],
      );
      expect(abschnitt(n, 'leitung')['V1'], abschnitt(n, 'schiene')['R1']);
      expect((n['leiter'] as List)[abschnitt(n, 'schiene')['R1']!], ['L1']);
    });

    test('zwei Leitungen, die sich nur kreuzen, sind nicht verbunden', () {
      final n = netze([], [
        _leitung('V1', [
          [0, 20],
          [40, 20],
        ]),
        _leitung('V2', [
          [20, 0],
          [20, 40],
        ]),
      ]);
      expect(
        abschnitt(n, 'leitung')['V1'],
        isNot(abschnitt(n, 'leitung')['V2']),
      );
      expect(n['anzahl'], 2);
    });

    test('Leitungen, die ein Stück übereinanderliegen, sind verbunden', () {
      // Keine Endpunkte der einen auf der anderen: nur das Stück von (10,20) bis (30,20) liegt doppelt.
      final n = netze([], [
        _leitung('V1', [
          [0, 20],
          [40, 20],
        ]),
        _leitung('V2', [
          [10, 60],
          [10, 20],
          [30, 20],
          [30, 60],
        ]),
      ]);
      expect(abschnitt(n, 'leitung')['V1'], abschnitt(n, 'leitung')['V2']);
    });

    test(
      'ein Zug mitten durch eine andere Leitung ohne Ende dort verbindet nicht',
      () {
        final n = netze([], [
          _leitung('V1', [
            [0, 20],
            [40, 20],
          ]),
          _leitung('V4', [
            [20, 0],
            [20, 20],
            [20, 40],
          ]),
        ]);
        expect(
          abschnitt(n, 'leitung')['V1'],
          isNot(abschnitt(n, 'leitung')['V4']),
        );
      },
    );

    test('zwei Anschlüsse auf demselben Rasterpunkt sind verbunden', () {
      final n = netze([_kontakt('A', 20, 20), _kontakt('B', 20, 60)], []);
      final a = abschnitt(n, 'anschluss');
      expect(a['A.u'], a['B.o']);
      expect(a['A.o'], isNot(a['A.u']));
      expect(a['B.u'], isNot(a['B.o']));
    });

    test('ein Anschluss auf einer Schiene hängt am Netz der Schiene', () {
      final n = netze([
        _schiene('R1', 0, leiter: 'N'),
        _kontakt('S1', 30, 0),
      ], []);
      expect(abschnitt(n, 'anschluss')['S1.o'], abschnitt(n, 'schiene')['R1']);
      expect((n['leiter'] as List)[abschnitt(n, 'schiene')['R1']!], ['N']);
    });

    test('ein Anschluss mitten auf einer Leitung hängt an der Leitung', () {
      final n = netze(
        [_kontakt('S1', 20, 20)],
        [
          _leitung('V1', [
            [0, 20],
            [60, 20],
          ]),
        ],
      );
      expect(abschnitt(n, 'anschluss')['S1.o'], abschnitt(n, 'leitung')['V1']);
    });

    test('ein gedrehtes Bauteil legt seine Anschlüsse gedreht', () {
      // Gedreht um 90 Grad liegt u links von o: o bei (60,20), u bei (20,20).
      final n = netze(
        [_schiene('R1', 0), _kontakt('S1', 60, 20, dreh: 90)],
        [
          _leitung('V1', [
            [20, 20],
            [20, 0],
          ]),
        ],
      );
      final a = abschnitt(n, 'anschluss');
      expect(a['S1.u'], abschnitt(n, 'schiene')['R1']);
      expect(a['S1.o'], isNot(a['S1.u']));
    });

    test('zwei Schienen verschiedener Leiter bleiben getrennte Netze', () {
      final n = netze([_schiene('R1', 0), _schiene('R2', 20, leiter: 'N')], []);
      expect(n['anzahl'], 2);
      expect(n['leiter'], [
        ['L1'],
        ['N'],
      ]);
    });
  });

  group('von und nach', () {
    test('Bauteil.Anschluss, Schiene und Leitung als Ende', () {
      final n = netze(
        [
          _schiene('R1', 0),
          _kontakt('S1', 20, 20),
          _kontakt('S2', 60, 20),
          _kontakt('S3', 100, 20),
        ],
        [
          {'id': 'V1', 'von': 'S1.o', 'nach': 'R1'},
          {'id': 'V2', 'von': 'S2.u', 'nach': 'S3.u'},
          {'id': 'V3', 'von': 'V2', 'nach': 'S1.u'},
        ],
      );
      final a = abschnitt(n, 'anschluss');
      expect(a['S1.o'], abschnitt(n, 'schiene')['R1']);
      expect(abschnitt(n, 'leitung')['V1'], a['S1.o']);
      expect(a['S2.u'], a['S3.u']);
      expect(a['S1.u'], a['S2.u']);
      expect(a['S2.o'], isNot(a['S1.o']));
    });

    test('ein Ende, das es nicht gibt, ist ein Fehler von lies und verbindet nichts', () {
      final plan = {
        'bauteile': [_kontakt('S1', 20, 20)],
        'leitungen': [
          {'id': 'V1', 'von': 'S1.o', 'nach': 'X9.o'},
        ],
      };
      expect(kern.fehler(plan), isNotEmpty);
      final n = kern.netze(plan);
      expect(abschnitt(n, 'anschluss')['S1.o'], abschnitt(n, 'leitung')['V1']);
      expect(n['anzahl'], 2);
    });
  });

  group('Reihenfolge', () {
    final bauteile = [
      _schiene('R1', 0),
      _schiene('R2', 200, leiter: 'N'),
      _kontakt('S1', 20, 20),
      _kontakt('S2', 20, 60),
      _kontakt('S3', 60, 20, dreh: 90),
    ];
    final leitungen = [
      _leitung('V1', [
        [20, 0],
        [20, 20],
      ]),
      _leitung('V2', [
        [20, 100],
        [20, 200],
      ]),
      {'id': 'V3', 'von': 'S3.o', 'nach': 'R2'},
      _leitung('V4', [
        [100, 20],
        [100, 60],
      ]),
    ];

    test('umgekehrte und vertauschte Listen ergeben dieselben Netze', () {
      final soll = netze(bauteile, leitungen);
      expect(
        netze(bauteile.reversed.toList(), leitungen.reversed.toList()),
        soll,
      );
      final gemischt = [
        bauteile[3],
        bauteile[0],
        bauteile[4],
        bauteile[2],
        bauteile[1],
      ];
      final gemischteLeitungen = [
        leitungen[2],
        leitungen[0],
        leitungen[3],
        leitungen[1],
      ];
      expect(netze(gemischt, gemischteLeitungen), soll);
    });
  });
}
