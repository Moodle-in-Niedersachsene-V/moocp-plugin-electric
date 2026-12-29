import 'dart:convert';

import 'package:test/test.dart';

import '../support/js_zugriff.dart';
import '../support/zeit_kern_zugriff.dart';
import '../support/zufall.dart';

/// Ohne die Zeitfunktionen, zum Vergleich.
class _OhneZeit extends JsZugriff {
  _OhneZeit(super.engine);

  static Future<_OhneZeit> laden() async => _OhneZeit(
    await JsZugriff.ladeEngine([
      ['gemeinsam', 'kern', 'ausdruck.js'],
      ['logik', 'kern', 'logo-sim.js'],
    ]),
  );
}

void main() {
  late ZeitKernZugriff k;
  setUpAll(() async => k = await ZeitKernZugriff.laden());
  tearDownAll(() => k.freigeben());

  // Die Zeiten in ms; die Eingänge: 1 = Trg oder En, 2 = R oder Inv.
  List<int> druck(int von, int bis, [int eingang = 1]) => [
    von,
    eingang,
    1,
    bis,
  ];
  List<List<int>> bedienung(List<List<int>> druecke) {
    final liste = [
      for (final [von, eingang, wert, bis] in druecke) ...[
        [von, eingang, wert],
        [bis, eingang, 0],
      ],
    ];
    liste.sort((a, b) => a[0] - b[0]);
    return liste;
  }

  group('Ein-/Ausschaltverzögerung', () {
    List<List<int>> eav(
      List<List<int>> aktionen, {
      int th = 5000,
      int tl = 3000,
    }) => k.lauf(
      einBaustein('EAV', {'th': th, 'tl': tl}, ['I1']),
      aktionen: aktionen,
      bis: 100000,
    );

    test('ein nach TH, aus nach TL', () {
      expect(eav(bedienung([druck(1000, 20000)])), [
        [6000, 1],
        [23000, 0],
      ]);
    });

    test('Trg kürzer als TH: Die Zeit wird zurückgesetzt', () {
      expect(eav(bedienung([druck(1000, 5990), druck(7000, 11990)])), isEmpty);
      expect(eav(bedienung([druck(1000, 6000)])), [
        [6000, 1],
        [9000, 0],
      ]);
    });

    test('Trg kurz weg während Q=1: TL bricht ab', () {
      expect(eav(bedienung([druck(0, 10000), druck(12990, 20000)])), [
        [5000, 1],
        [23000, 0],
      ]);
    });

    test('Zeit 0 wirkt im selben Schritt', () {
      expect(eav(bedienung([druck(1000, 2000)]), th: 0, tl: 0), [
        [1000, 1],
        [2000, 0],
      ]);
      expect(eav(bedienung([druck(1000, 2000)]), th: 0), [
        [1000, 1],
        [5000, 0],
      ]);
    });

    test('Trg ist beim Einschalten schon 1: steigende Flanke', () {
      expect(
        eav([
          [0, 1, 1],
        ]),
        [
          [5000, 1],
        ],
      );
    });

    test('unbeschalteter Eingang gilt als 0, auch negiert', () {
      final bloecke = einBaustein('EAV', {'th': 0, 'tl': 0});
      bloecke.first['neg_ein'] = [1];
      expect(k.lauf(bloecke, bis: 10000), isEmpty);
    });

    test('negierter Eingang und negierter Ausgang', () {
      final bloecke = einBaustein('EAV', {'th': 1000, 'tl': 0}, ['I1']);
      bloecke.first['neg_ein'] = [1];
      bloecke.first['neg_aus'] = true;
      expect(
        k.lauf(
          bloecke,
          aktionen: [
            [3000, 1, 1],
          ],
          bis: 10000,
        ),
        [
          [0, 1],
          [1000, 0],
          [3000, 1],
        ],
      );
    });
  });

  group('Asynchroner Impulsgeber', () {
    final bloecke = einBaustein('TAKT', {'th': 3000, 'tl': 1000}, ['I1', 'I2']);

    test('Zeitdiagramm: Inv und kurz unterbrochenes En', () {
      // En ab 0, Inv ab 5500, En kurz weg von 11500 bis 12000.
      final aktionen = [
        [0, 1, 1],
        [5500, 2, 1],
        [11500, 1, 0],
        [12000, 1, 1],
      ];
      expect(k.lauf(bloecke, aktionen: aktionen, bis: 18000), [
        [0, 1],
        [3000, 0],
        [4000, 1],
        [5500, 0],
        [7000, 1],
        [8000, 0],
        [11000, 1],
        [11500, 0],
        // Neuer Anlauf mit TH, invertiert.
        [15000, 1],
        [16000, 0],
      ]);
    });

    test('Inv=1 bei En=0: Q bleibt 0', () {
      expect(
        k.lauf(
          bloecke,
          aktionen: [
            [0, 2, 1],
          ],
          bis: 20000,
        ),
        isEmpty,
      );
    });

    test('En=0 beendet den Takt, das nächste En beginnt mit TH', () {
      expect(
        k.lauf(
          bloecke,
          aktionen: bedienung([druck(0, 3500), druck(9000, 10000)]),
          bis: 20000,
        ),
        [
          [0, 1],
          [3000, 0],
          [9000, 1],
          [10000, 0],
        ],
      );
    });
  });

  group('Zufallsgenerator', () {
    final bloecke = einBaustein('ZUFALL', {'th': 5000, 'tl': 3000}, ['I1']);
    final aktionen = bedienung([druck(1000, 20000), druck(30000, 50000)]);

    test('Umschaltung in 0..TH und 0..TL, im Raster 10 ms', () {
      final zeiten = <int>{};
      for (var keim = 0; keim < 100; keim++) {
        final spur = k.lauf(
          bloecke,
          aktionen: aktionen,
          bis: 100000,
          keim: keim,
        );
        expect(
          [for (final z in spur) z[1]],
          [1, 0, 1, 0],
          reason: 'Keim $keim',
        );
        final grenzen = [
          (1000, 6000),
          (20000, 23000),
          (30000, 35000),
          (50000, 53000),
        ];
        for (final (i, (von, bis)) in grenzen.indexed) {
          expect(spur[i][0], inInclusiveRange(von, bis), reason: 'Keim $keim');
          expect(spur[i][0] % 10, 0);
        }
        zeiten.add(spur.first[0]);
      }
      expect(zeiten.length, greaterThan(50));
    });

    test('gleicher Keim, gleiche Folge', () {
      expect(
        k.lauf(bloecke, aktionen: aktionen, bis: 100000, keim: 7),
        k.lauf(bloecke, aktionen: aktionen, bis: 100000, keim: 7),
      );
    });

    test('En weg vor Ablauf: Die Zeit wird zurückgesetzt', () {
      final spur = k.lauf(
        bloecke,
        aktionen: bedienung([druck(1000, 1000)]),
        bis: 100000,
      );
      expect(spur, isEmpty);
    });

    test('TH = 0 wirkt sofort', () {
      expect(
        k.lauf(
          einBaustein('ZUFALL', {'th': 0, 'tl': 0}, ['I1']),
          aktionen: bedienung([druck(1000, 2000)]),
          bis: 9000,
        ),
        [
          [1000, 1],
          [2000, 0],
        ],
      );
    });
  });

  group('Treppenlichtschalter', () {
    List<List<int>> treppe(
      List<List<int>> aktionen, {
      int t = 60000,
      int tv = 15000,
      int tvl = 1000,
    }) => k.lauf(
      einBaustein('TREPPE', {'t': t, 'tv': tv, 'tvl': tvl}, ['I1']),
      aktionen: aktionen,
      bis: 300000,
    );
    // Fallende Flanke bei 0 ist nicht möglich; die Zeiten zählen ab 1000.
    List<List<int>> ab(List<List<int>> spur) => [
      for (final z in spur) [z[0] - 1000, z[1]],
    ];

    test('Zeitdiagramm: aus bei 45, ein bei 46, aus bei 60 s', () {
      expect(ab(treppe(bedienung([druck(500, 1000)]))), [
        [-500, 1],
        [45000, 0],
        [46000, 1],
        [60000, 0],
      ]);
    });

    test('Die Zeit läuft erst ab der fallenden Flanke', () {
      expect(
        treppe([
          [1000, 1, 1],
        ]),
        [
          [1000, 1],
        ],
      );
    });

    test('Nachtriggern bei 59,9 s', () {
      expect(ab(treppe(bedienung([druck(500, 1000), druck(60900, 61000)]))), [
        [-500, 1],
        [45000, 0],
        [46000, 1],
        [105000, 0],
        [106000, 1],
        [120000, 0],
      ]);
    });

    test('Nachtriggern in der Vorwarnung: sofort wieder ein', () {
      expect(ab(treppe(bedienung([druck(500, 1000), druck(46500, 46600)]))), [
        [-500, 1],
        [45000, 0],
        [45500, 1],
        [90600, 0],
        [91600, 1],
        [105600, 0],
      ]);
    });

    test('ohne Vorwarnung: T! und T!L gleich 0, oder nur T!L', () {
      for (final tv in [0, 15000]) {
        expect(treppe(bedienung([druck(1000, 2000)]), tv: tv, tvl: 0), [
          [1000, 1],
          [62000, 0],
        ]);
      }
    });

    test('T! = T: Die Vorwarnung beginnt mit der fallenden Flanke', () {
      expect(treppe(bedienung([druck(1000, 2000)]), t: 10000, tv: 10000), [
        [1000, 1],
        [2000, 0],
        [3000, 1],
        [12000, 0],
      ]);
    });

    test('T!L = T!: Q bleibt ab der Vorwarnung aus', () {
      expect(
        treppe(bedienung([druck(1000, 2000)]), t: 10000, tv: 1000, tvl: 1000),
        [
          [1000, 1],
          [11000, 0],
        ],
      );
    });
  });

  group('Komfortschalter', () {
    List<List<int>> komfort(
      List<List<int>> aktionen, {
      int t = 60000,
      int tl = 2000,
      int tv = 15000,
      int tvl = 1000,
    }) => k.lauf(
      einBaustein(
        'KOMFORT',
        {'t': t, 'tl': tl, 'tv': tv, 'tvl': tvl},
        ['I1', 'I2'],
      ),
      aktionen: aktionen,
      bis: 300000,
    );
    const kurz = [
      [1000, 1],
      [46000, 0],
      [47000, 1],
      [61000, 0],
    ];

    test('kurzer Druck: T ab der steigenden Flanke mit Vorwarnung', () {
      expect(komfort(bedienung([druck(1000, 1100)])), kurz);
    });

    test('1,9 s Druck schaltet nach T aus, 2,0 s gibt Dauerlicht', () {
      expect(komfort(bedienung([druck(1000, 2900)])), kurz);
      expect(komfort(bedienung([druck(1000, 3000)])), [
        [1000, 1],
      ]);
    });

    test('erneuter Druck schaltet aus, auch beim Dauerlicht', () {
      expect(komfort(bedienung([druck(1000, 1100), druck(5000, 5100)])), [
        [1000, 1],
        [5000, 0],
      ]);
      expect(komfort(bedienung([druck(1000, 4000), druck(90000, 90100)])), [
        [1000, 1],
        [90000, 0],
      ]);
    });

    test('Druck in der Vorwarnung schaltet aus', () {
      expect(komfort(bedienung([druck(1000, 1100), druck(46500, 46600)])), [
        [1000, 1],
        [46000, 0],
      ]);
    });

    test('nach dem Ausschalten schaltet der nächste Druck wieder ein', () {
      expect(
        komfort(
          bedienung([druck(1000, 1100), druck(2000, 2100), druck(3000, 3100)]),
        ).take(3),
        [
          [1000, 1],
          [2000, 0],
          [3000, 1],
        ],
      );
    });

    test('R setzt Q und Ta zurück', () {
      expect(komfort(bedienung([druck(1000, 1100), druck(5000, 5100, 2)])), [
        [1000, 1],
        [5000, 0],
      ]);
    });

    test('R und Trg gleichzeitig: R hat Vorrang', () {
      expect(
        komfort(bedienung([druck(1000, 1100), druck(1000, 1100, 2)])),
        isEmpty,
      );
    });

    test('Trg gehalten, R fällt: erst eine neue Flanke schaltet ein', () {
      final aktionen = bedienung([
        druck(1000, 9000),
        druck(500, 3000, 2),
        druck(10000, 10100),
      ]);
      expect(komfort(aktionen).first, [10000, 1]);
    });

    test('Vorwarnung vor TL bei noch gehaltenem Druck, dann Dauerlicht', () {
      expect(
        komfort(bedienung([druck(1000, 20000)]), t: 10000, tl: 5000, tv: 9000),
        [
          [1000, 1],
          [2000, 0],
          [3000, 1],
        ],
      );
    });
  });

  group('Rechenrunde', () {
    test('Schwingen über einen Merker wird erkannt', () {
      final bloecke = [
        {
          'id': 'B001',
          'typ': 'NOT',
          'ein': ['M1'],
        },
        {
          'id': 'B002',
          'typ': 'EAV',
          'ein': ['B001'],
          'par': {'th': 0, 'tl': 0},
        },
        {
          'id': 'M1',
          'typ': 'M',
          'ein': ['B002'],
        },
      ];
      final r = k.wert('''(function () {
        const n = Z.netz(${jsonEncode(bloecke)});
        const r = LogoZeit.einschalten(n, [0, 0, 0, 0], { zeit: 0, uhr: [], keim: 1 });
        return [r.stabil, r.schwinger];
      })()''') as List;
      expect(r[0], false);
      expect(r[1], containsAll(['B002', 'M1']));
    });

    test('Zwischenwerte erzeugen keine falsche Flanke', () {
      // I1 und nicht I1 ist eingeschwungen immer 0.
      final bloecke = [
        {
          'id': 'B002',
          'typ': 'TREPPE',
          'ein': ['B003'],
          'par': {'t': 1000, 'tv': 0, 'tvl': 0},
        },
        {
          'id': 'B003',
          'typ': 'AND',
          'ein': ['I1', 'B001'],
        },
        {
          'id': 'B001',
          'typ': 'NOT',
          'ein': ['I1'],
        },
        {
          'id': 'Q1',
          'typ': 'Q',
          'ein': ['B002'],
        },
      ];
      expect(
        k.lauf(bloecke, aktionen: bedienung([druck(1000, 2000)]), bis: 9000),
        isEmpty,
      );
    });

    test('Zeitbausteine brechen keine Rückführung', () {
      expect(
        () => k.lauf([
          {
            'id': 'B001',
            'typ': 'EAV',
            'ein': ['B001'],
            'par': {'th': 10, 'tl': 10},
          },
        ], bis: 100),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'Meldung',
            contains('Merker'),
          ),
        ),
      );
    });

    test('Zeitbausteine in Reihe zählen ab dem Sollzeitpunkt', () {
      final bloecke = [
        {
          'id': 'B001',
          'typ': 'EAV',
          'ein': ['I1'],
          'par': {'th': 2000, 'tl': 0},
        },
        {
          'id': 'B002',
          'typ': 'EAV',
          'ein': ['B001'],
          'par': {'th': 3000, 'tl': 0},
        },
        {
          'id': 'Q1',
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
          bis: 9000,
        ),
        [
          [5000, 1],
        ],
      );
    });
  });

  group('ausstehend, laeuftAb und schluessel', () {
    test('je Baustein die nächste Schwelle; der Schlüssel ohne Zeiten', () {
      final bloecke = [
        {
          'id': 'B001',
          'typ': 'TREPPE',
          'ein': ['I1'],
          'par': {'t': 60000, 'tv': 15000, 'tvl': 1000},
        },
        {
          'id': 'B002',
          'typ': 'TAKT',
          'ein': ['I2'],
          'par': {'th': 500, 'tl': 500},
        },
        {
          'id': 'B003',
          'typ': 'ZUFALL',
          'ein': ['I2'],
          'par': {'th': 500, 'tl': 500},
        },
      ];
      final r = k.wert('''(function () {
        const n = Z.netz(${jsonEncode(bloecke)});
        const um = (zeit, keim) => ({ zeit, uhr: [], keim });
        const lauf = (t, keim) => {
          let z = LogoZeit.einschalten(n, [1, 0, 0, 0], um(t, keim)).zustand;
          z = LogoZeit.rechne(n, z, [0, 1, 0, 0], um(t + 100, keim)).zustand;
          return z;
        };
        const a = lauf(0, 1);
        const b = lauf(7000, 2);
        const faellig = LogoZeit.ausstehend(n, a);
        const spaeter = LogoZeit.laeuftAb(n, a, 0, um(45100, 1)).zustand;
        return {
          faellig: faellig.slice(0, 2),
          gleich: LogoZeit.schluessel(n, a) === LogoZeit.schluessel(n, b),
          zeiten: faellig.length,
          danach: LogoZeit.ausstehend(n, spaeter)[0],
          anders: LogoZeit.schluessel(n, a) !== LogoZeit.schluessel(n, spaeter),
          unveraendert: a.p[0].phase,
        };
      })()''') as Map;
      expect(r['faellig'], [
        {'b': 0, 'kennung': 'B001', 'frist': 45100, 'art': 'vorwarnung'},
        {'b': 1, 'kennung': 'B002', 'frist': 600, 'art': 'pause'},
      ]);
      expect(r['gleich'], true);
      expect(r['zeiten'], 3);
      expect(r['danach'], {
        'b': 0,
        'kennung': 'B001',
        'frist': 46100,
        'art': 'vorwarnende',
      });
      expect(r['anders'], true);
      expect(r['unveraendert'], 'an');
    });
  });

  group('Parameter', () {
    const gute = <String, Map<String, Object?>>{
      'EAV': {'th': 5000, 'tl': 0},
      'TAKT': {'th': 100, 'tl': 359940000},
      'ZUFALL': {'th': 0, 'tl': 10},
      'TREPPE': {'t': 60000, 'tv': 15000, 'tvl': 1000},
      'KOMFORT': {'t': 60000, 'tl': 2000, 'tv': 60000, 'tvl': 60000},
      'WOCHE': {
        'nocken': [
          {
            'tage': [1, 2, 7],
            'ein': '08:00',
            'aus': '17:05',
          },
          null,
          {'tage': <int>[], 'ein': null, 'aus': '23:59'},
        ],
        'impuls': true,
      },
      'JAHR': {
        'ein': '2026-10-01',
        'aus': '2027-04-01',
        'jaehrlich': true,
        'monatlich': false,
        'impuls': true,
      },
    };

    test('gültige Parameter gehen als Zahlen hin und zurück', () {
      for (final MapEntry(key: typ, value: par) in gute.entries) {
        expect(k.rufe('LogoZeit.pruefePar', [typ, par]), isEmpty, reason: typ);
        final zahlen = k.rufe('LogoZeit.parZuZahlen', [typ, par]) as List;
        expect(
          zahlen.length,
          k.wert('LogoZeit.TYPEN.$typ.parZahl'),
          reason: typ,
        );
        expect(zahlen.every((z) => z is int), true, reason: typ);
        expect(k.rufe('LogoZeit.zahlenZuPar', [typ, zahlen]), par, reason: typ);
      }
    });

    test('Zahlenliste eines Zeitbausteins', () {
      final r = k.wert(
        'LogoSim.antwortAusNetz(Z.netz(${jsonEncode(einBaustein('KOMFORT', {'t': 60000, 'tl': 2000, 'tv': 0, 'tvl': 0}, ['I1']))}))',
      ) as List;
      expect((r[0] as List).first, [13, -1, 0, 0, 60000, 2000, 0, 0]);
      expect(k.rufe('LogoZeit.parZuZahlen', ['WOCHE', gute['WOCHE']]), [
        67,
        480,
        1025,
        0,
        -1,
        -1,
        0,
        -1,
        1439,
        1,
      ]);
      expect(k.rufe('LogoZeit.parZuZahlen', ['JAHR', gute['JAHR']]), [
        20261001,
        20270401,
        5,
      ]);
    });

    test('ungültige Parameter werden gemeldet, auch beim Übersetzen', () {
      final schlecht = <(String, Object?)>[
        ('EAV', null),
        ('EAV', {'th': 5, 'tl': 0}),
        ('EAV', {'th': 359940010, 'tl': 0}),
        ('EAV', {'th': -10, 'tl': 0}),
        ('EAV', {'th': '5', 'tl': 0}),
        ('TAKT', {'th': 90, 'tl': 100}),
        ('TREPPE', {'t': 90, 'tv': 0, 'tvl': 0}),
        ('TREPPE', {'t': 1000, 'tv': 2000, 'tvl': 0}),
        ('TREPPE', {'t': 1000, 'tv': 500, 'tvl': 600}),
        ('KOMFORT', {'t': 1000, 'tl': 1000, 'tv': 0, 'tvl': 0}),
        (
          'WOCHE',
          {
            'nocken': [null, null],
            'impuls': false,
          },
        ),
        (
          'WOCHE',
          {
            'nocken': [
              {
                'tage': [8],
                'ein': null,
                'aus': null,
              },
              null,
              null,
            ],
            'impuls': false,
          },
        ),
        (
          'WOCHE',
          {
            'nocken': [
              {
                'tage': [1],
                'ein': '24:00',
                'aus': null,
              },
              null,
              null,
            ],
            'impuls': false,
          },
        ),
        (
          'WOCHE',
          {
            'nocken': [null, null, null],
          },
        ),
        (
          'JAHR',
          {
            'ein': '2027-02-29',
            'aus': '2027-04-01',
            'jaehrlich': true,
            'monatlich': false,
            'impuls': false,
          },
        ),
        (
          'JAHR',
          {
            'ein': '1999-01-01',
            'aus': '2100-01-01',
            'jaehrlich': true,
            'monatlich': false,
            'impuls': false,
          },
        ),
        ('JAHR', {'ein': '2026-01-01', 'aus': '2027-01-01'}),
      ];
      for (final (typ, par) in schlecht) {
        expect(
          k.rufe('LogoZeit.pruefePar', [typ, par]),
          isNotEmpty,
          reason: '$typ $par',
        );
      }
      expect(
        () => k.lauf(
          einBaustein('TAKT', {'th': 90, 'tl': 100}, ['I1']),
          bis: 100,
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'Meldung',
            contains('B001: TH muss mindestens 100 ms sein.'),
          ),
        ),
      );
    });

    test('ergaenzeTypen lehnt einen doppelten Typ ab', () {
      expect(
        () => k.ausfuehren('LogoSim.ergaenzeTypen({ EAV: { code: 99 } })'),
        throwsStateError,
      );
      expect(
        () => k.ausfuehren('LogoSim.ergaenzeTypen({ NEU: { code: 9 } })'),
        throwsStateError,
      );
    });
  });

  group('500 Zufallsschaltungen', () {
    final z = erzeugeZufallsschaltungen(500, 4, 8, 20261229);

    test('ohne Zeitbausteine wie LogoSim, Zahlenliste zeichengleich', () async {
      final ohne = await _OhneZeit.laden();
      addTearDown(ohne.freigeben);
      final zufall = Zufall(1);
      for (final (nr, s) in z.schaltungen.indexed) {
        final druecke = [for (var i = 0; i < 12; i++) zufall.ganz(4)];
        final ausdruck =
            '''(function () {
          const netz = LogoSim.uebersetze(${jsonEncode(z.aufgabe)}, ${jsonEncode(s)});
          if (netz.fehler.length) return netz.fehler;
          const liste = JSON.stringify(LogoSim.antwortAusNetz(netz));
          let maske = 0, x = LogoSim.einschalten(netz, []);
          const werte = [[x.werte, x.stabil]];
          for (const i of ${jsonEncode(druecke)}) {
            if (!x.stabil) break;
            x = LogoSim.schritt(netz, x, i + 1);
            werte.push([x.werte, x.stabil]);
          }
          return [liste, werte];
        })()''';
        final mit =
            '''(function () {
          const netz = LogoSim.uebersetze(${jsonEncode(z.aufgabe)}, ${jsonEncode(s)});
          const liste = JSON.stringify(LogoSim.antwortAusNetz(netz));
          const um = { zeit: 0, uhr: [], keim: 1 };
          const sig = (m) => LogoSim.signale(netz.eingaenge, m);
          let maske = 0, x = LogoZeit.einschalten(netz, sig(maske), um);
          const werte = [[x.werte, x.stabil]];
          for (const i of ${jsonEncode(druecke)}) {
            if (!x.stabil) break;
            maske ^= 1 << i;
            x = LogoZeit.rechne(netz, x.zustand, sig(maske), um);
            werte.push([x.werte, x.stabil]);
          }
          return [liste, werte];
        })()''';
        expect(k.wert(mit), ohne.wert(ausdruck), reason: 'Schaltung $nr');
      }
    });

    test('mit Zeitbausteinen ist rechne idempotent', () {
      final zufall = Zufall(2);
      const zeitTypen = <(String, int, Map<String, Object?>)>[
        ('EAV', 1, {'th': 0, 'tl': 1000}),
        ('EAV', 1, {'th': 2000, 'tl': 0}),
        ('TAKT', 2, {'th': 500, 'tl': 700}),
        ('ZUFALL', 1, {'th': 3000, 'tl': 3000}),
        ('TREPPE', 1, {'t': 5000, 'tv': 5000, 'tvl': 100}),
        ('KOMFORT', 2, {'t': 5000, 'tl': 0, 'tv': 1000, 'tvl': 500}),
      ];
      var stabil = 0;
      for (final (nr, s) in z.schaltungen.indexed) {
        for (final b in (s['bloecke'] as List).cast<Map<String, Object?>>()) {
          if (!(b['id'] as String).startsWith('B') || zufall.naechste() > 0.4) {
            continue;
          }
          final (typ, pins, par) = zufall.wahl(zeitTypen);
          b['typ'] = typ;
          b['par'] = par;
          final ein = b['ein'] as List;
          b['ein'] = [
            for (var i = 0; i < pins; i++) i < ein.length ? ein[i] : null,
          ];
          b.remove('neg_ein');
        }
        final schritte = [for (var i = 0; i < 15; i++) zufall.ganz(6)];
        final r = k.wert('''(function () {
          const netz = LogoSim.uebersetze(${jsonEncode(z.aufgabe)}, ${jsonEncode(s)});
          if (netz.fehler.length) throw new Error(netz.fehler.join(' '));
          let maske = 0, zeit = 0, stabile = 0;
          const um = () => ({ zeit, uhr: [], keim: $nr });
          const sig = () => LogoSim.signale(netz.eingaenge, maske);
          let x = LogoZeit.einschalten(netz, sig(), um());
          for (const i of ${jsonEncode(schritte)}) {
            if (!x.stabil) break;
            stabile++;
            if (JSON.stringify(LogoZeit.rechne(netz, x.zustand, sig(), um())) !== JSON.stringify(x)) return -1;
            let z = x.zustand;
            const faellig = LogoZeit.ausstehend(netz, z).sort((a, b) => a.frist - b.frist)[0];
            if (i < 4) { maske ^= 1 << i; zeit += 10; }
            else if (faellig) { zeit = Math.max(zeit, faellig.frist); z = LogoZeit.laeuftAb(netz, z, faellig.b, um()).zustand; }
            const vorher = JSON.stringify(z);
            x = LogoZeit.rechne(netz, z, sig(), um());
            if (JSON.stringify(z) !== vorher) return -2;
            if (JSON.stringify(LogoZeit.rechne(netz, z, sig(), um())) !== JSON.stringify(x)) return -3;
          }
          return stabile;
        })()''') as int;
        expect(r, isNonNegative, reason: 'Schaltung $nr');
        stabil += r;
      }
      expect(stabil, greaterThan(2000));
    });
  });
}
