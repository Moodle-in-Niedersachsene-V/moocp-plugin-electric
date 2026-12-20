import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Die reine Leitungslogik des Stromlaufplan-Editors (`editor/leitungen.js`):
/// Verlegen, Enden auf Leitungen, Aufschneiden, Neu-Verlegen und
/// Verbindungspunkte. Die Rechtecke sind Körper von Bauteilen, ihr Inneres ist
/// gesperrt.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
  });

  tearDownAll(() => js.freigeben());

  Map<String, int> koerper(int x1, int y1, int x2, int y2) => {
    'x1': x1,
    'y1': y1,
    'x2': x2,
    'y2': y2,
  };

  Object? verlege(
    List<int> von,
    List<int> nach, {
    List<Map<String, int>> koerper = const [],
    List<List<List<int>>> fremde = const [],
  }) => js.rufe('PlanLeitungen.verlege', [
    von,
    nach,
    {'koerper': koerper, 'leitungen': fremde},
  ]);

  Object? legeNeu(
    List<Map<String, Object?>> leitungen,
    Map<String, Object?> bewegung, [
    List<Map<String, int>> koerper = const [],
  ]) => js.rufe('PlanLeitungen.legeNeu', [leitungen, bewegung, koerper]);

  Map<String, Object?> leitung(String id, List<List<int>> punkte) => {
    'id': id,
    'punkte': punkte,
  };

  Object? punkteVon(Object? ergebnis, String id) => (ergebnis as List)
      .cast<Map>()
      .singleWhere((l) => l['id'] == id)['punkte'];

  group('verlege: Reihenfolge der Kandidaten', () {
    // Von (0,0) nach (40,60); die Kandidaten sind, in dieser Reihenfolge:
    // L senkrecht zuerst, L waagerecht zuerst, Z senkrecht zuerst (Knick bei
    // y = 30), Z waagerecht zuerst (Knick bei x = 20).
    final vonA = [0, 0];
    final nachB = [40, 60];
    // Sperrt den senkrechten Abschnitt des ersten L (x = 0, y 40 bis 60).
    final sperreL1 = koerper(-5, 40, 5, 50);
    // Sperrt den senkrechten Abschnitt des zweiten L (x = 40, y 0 bis 60).
    final sperreL2 = koerper(35, 5, 45, 15);
    // Sperrt den waagerechten Abschnitt des ersten Z (y = 30).
    final sperreZ1 = koerper(28, 25, 35, 35);
    // Sperrt den waagerechten Abschnitt am Ende des zweiten Z (y = 60).
    final sperreZ2 = koerper(25, 55, 30, 65);

    test('gerade, wenn beide Enden auf einer Geraden liegen', () {
      expect(verlege([100, 100], [100, 160]), [
        [100, 100],
        [100, 160],
      ]);
      expect(verlege([160, 100], [100, 100]), [
        [160, 100],
        [100, 100],
      ]);
    });

    test('ohne Hindernis: L senkrecht zuerst', () {
      expect(verlege(vonA, nachB), [
        [0, 0],
        [0, 60],
        [40, 60],
      ]);
    });

    test('L waagerecht zuerst, wenn der erste L gesperrt ist', () {
      expect(verlege(vonA, nachB, koerper: [sperreL1]), [
        [0, 0],
        [40, 0],
        [40, 60],
      ]);
    });

    test('Z senkrecht zuerst, wenn beide L gesperrt sind', () {
      expect(verlege(vonA, nachB, koerper: [sperreL1, sperreL2]), [
        [0, 0],
        [0, 30],
        [40, 30],
        [40, 60],
      ]);
    });

    test('Z waagerecht zuerst, wenn auch das erste Z gesperrt ist', () {
      expect(verlege(vonA, nachB, koerper: [sperreL1, sperreL2, sperreZ1]), [
        [0, 0],
        [20, 0],
        [20, 60],
        [40, 60],
      ]);
    });

    test('sind alle gesperrt, gilt der L senkrecht zuerst', () {
      expect(
        verlege(vonA, nachB, koerper: [sperreL1, sperreL2, sperreZ1, sperreZ2]),
        [
          [0, 0],
          [0, 60],
          [40, 60],
        ],
      );
    });

    test('gesperrte Gerade fällt auf die Gerade zurück', () {
      expect(verlege([0, 0], [0, 60], koerper: [koerper(-5, 20, 5, 30)]), [
        [0, 0],
        [0, 60],
      ]);
    });

    test('der Rand eines Körpers ist frei, nur sein Inneres gesperrt', () {
      // Der Anschluss sitzt am Rand; die Leitung führt am Rand entlang weg.
      expect(verlege([0, 0], [0, 60], koerper: [koerper(0, 0, 40, 40)]), [
        [0, 0],
        [0, 60],
      ]);
    });

    test('ein Körper im Weg sperrt den Abschnitt durch sein Inneres', () {
      expect(verlege([0, 0], [40, 60], koerper: [koerper(-10, 10, 10, 40)]), [
        [0, 0],
        [40, 0],
        [40, 60],
      ]);
    });

    test('Verlauf entlang einer fremden Leitung sperrt, Kreuzen nicht', () {
      final entlang = [
        [0, 10],
        [0, 40],
      ];
      expect(verlege(vonA, nachB, fremde: [entlang]), [
        [0, 0],
        [40, 0],
        [40, 60],
      ]);
      final quer = [
        [-10, 30],
        [10, 30],
      ];
      expect(verlege(vonA, nachB, fremde: [quer]), [
        [0, 0],
        [0, 60],
        [40, 60],
      ]);
      final beruehrend = [
        [-10, 0],
        [0, 0],
      ];
      expect(verlege(vonA, nachB, fremde: [beruehrend]), [
        [0, 0],
        [0, 60],
        [40, 60],
      ]);
    });

    test('gleiche Enden: nichts zu verlegen', () {
      expect(verlege([20, 20], [20, 20]), isNull);
    });

    test('Eingaben neben dem Raster werden auf das Raster gerundet', () {
      expect(verlege([3, 2], [38, 61]), [
        [0, 0],
        [0, 60],
        [40, 60],
      ]);
    });

    test('Ergebnisse liegen auf dem Raster, sind rechtwinklig und ohne '
        'Überflüssiges', () {
      final punkte = [
        for (final x in [-30, 0, 40, 70])
          for (final y in [-20, 0, 30, 90]) [x, y],
      ];
      final hindernisse = [koerper(10, 10, 30, 50), koerper(-20, 60, 20, 80)];
      final fremde = [
        [
          [20, -30],
          [20, 100],
        ],
      ];
      for (final von in punkte) {
        for (final nach in punkte) {
          if (von[0] == nach[0] && von[1] == nach[1]) continue;
          final weg = (verlege(
            von,
            nach,
            koerper: hindernisse,
            fremde: fremde,
          ) as List).cast<List>();
          final name = '$von nach $nach: $weg';
          expect(weg.first, von, reason: name);
          expect(weg.last, nach, reason: name);
          for (final p in weg) {
            expect((p[0] as int) % 10, 0, reason: name);
            expect((p[1] as int) % 10, 0, reason: name);
          }
          for (var i = 1; i < weg.length; i++) {
            final waagerecht = weg[i][1] == weg[i - 1][1];
            final senkrecht = weg[i][0] == weg[i - 1][0];
            expect(waagerecht != senkrecht, isTrue, reason: name);
            if (i >= 2) {
              final davor = weg[i - 1][1] == weg[i - 2][1];
              expect(davor != waagerecht, isTrue, reason: '$name: kollinear');
            }
          }
        }
      }
    });

    test('die Reihenfolge der Hindernislisten ändert nichts', () {
      final k = [sperreL1, sperreL2, sperreZ1];
      final f = [
        [
          [0, 10],
          [0, 20],
        ],
        [
          [-10, 30],
          [10, 30],
        ],
      ];
      expect(
        verlege(
          vonA,
          nachB,
          koerper: k.reversed.toList(),
          fremde: f.reversed.toList(),
        ),
        verlege(vonA, nachB, koerper: k, fremde: f),
      );
    });
  });

  group('normalisiere', () {
    Object? normal(List<List<int>> p) =>
        js.rufe('PlanLeitungen.normalisiere', [p]);

    test('entfernt doppelte Punkte und Punkte mitten auf einer Geraden', () {
      expect(
        normal([
          [0, 0],
          [0, 0],
          [0, 10],
          [0, 20],
          [10, 20],
          [20, 20],
        ]),
        [
          [0, 0],
          [0, 20],
          [20, 20],
        ],
      );
    });

    test('eine Spitze, die zurückläuft, fällt weg', () {
      expect(
        normal([
          [0, 0],
          [0, 20],
          [0, 0],
        ]),
        [
          [0, 0],
        ],
      );
      expect(
        normal([
          [0, 0],
          [0, 40],
          [0, 20],
          [30, 20],
        ]),
        [
          [0, 0],
          [0, 20],
          [30, 20],
        ],
      );
    });
  });

  group('Ende auf einer Leitung oder Schiene', () {
    Object? projiziere(List<int> punkt, Object linie) =>
        js.rufe('PlanLeitungen.projiziere', [punkt, linie]);
    final ziel = [
      [0, 0],
      [0, 100],
      [100, 100],
    ];

    test('auf den nächsten Abschnitt einer Leitung', () {
      expect(projiziere([55, 48], ziel), [60, 100]);
      expect(projiziere([-40, 30], ziel), [0, 30]);
    });

    test('hinter das Ende der Leitung wird auf das Ende geklemmt', () {
      expect(projiziere([140, 160], ziel), [100, 100]);
    });

    test('auf die Linie einer Schiene', () {
      final schiene = {'x1': 40, 'y1': 40, 'x2': 640, 'y2': 40};
      expect(projiziere([200, 80], schiene), [200, 40]);
      expect(projiziere([700, 80], schiene), [640, 40]);
      expect(projiziere([0, 0], schiene), [40, 40]);
    });

    test(
      'die Leitung zum projizierten Punkt endet quer auf der Zielleitung',
      () {
        final ende = (projiziere([60, 50], ziel) as List).cast<int>();
        expect(ende, [60, 100]);
        // Der L senkrecht zuerst liefe auf der Zielleitung entlang und ist
        // gesperrt; der waagerechte endet quer darauf.
        expect(verlege([100, 200], ende, fremde: [ziel]), [
          [100, 200],
          [60, 200],
          [60, 100],
        ]);
      },
    );
  });

  group('verschiebeAbschnitt', () {
    Object? verschiebe(List<List<int>> p, int index, List<int> ziel) =>
        js.rufe('PlanLeitungen.verschiebeAbschnitt', [p, index, ziel]);
    final z = [
      [0, 0],
      [0, 40],
      [60, 40],
      [60, 100],
    ];

    test('nur die Nachbarn strecken sich, auf dem Raster', () {
      expect(verschiebe(z, 1, [30, 73]), [
        [0, 0],
        [0, 70],
        [60, 70],
        [60, 100],
      ]);
    });

    test('ein Nachbar, der die Länge 0 bekommt, fällt weg', () {
      expect(verschiebe(z, 1, [30, 0]), [
        [0, 0],
        [60, 0],
        [60, 100],
      ]);
    });

    test('ein senkrechter Abschnitt rückt seitwärts', () {
      expect(
        verschiebe(
          [
            [0, 0],
            [0, 40],
            [60, 40],
            [60, 80],
            [100, 80],
          ],
          2,
          [80, 0],
        ),
        [
          [0, 0],
          [0, 40],
          [80, 40],
          [80, 80],
          [100, 80],
        ],
      );
    });

    test('ein Endabschnitt ist nicht verschiebbar', () {
      expect(verschiebe(z, 0, [30, 20]), isNull);
      expect(verschiebe(z, 2, [30, 20]), isNull);
      expect(verschiebe(z.sublist(0, 3), 1, [30, 20]), isNull);
    });
  });

  group('Bauteil auf eine Leitung fallen lassen', () {
    Object? schneide(List<List<int>> zug, List<List<int>> anschluesse) =>
        js.rufe('PlanLeitungen.schneideLeitung', [zug, anschluesse]);

    List<List<int>> senkrecht(int x) => [
      [x, 40],
      [x, 200],
    ];

    test('zweipoliges Bauteil: die Leitung wird zwischen den Anschlüssen '
        'aufgeschnitten', () {
      expect(
        schneide(senkrecht(100), [
          [100, 100],
          [100, 140],
        ]),
        {
          'vorn': [
            [100, 40],
            [100, 100],
          ],
          'hinten': [
            [100, 140],
            [100, 200],
          ],
        },
      );
    });

    test('die Reihenfolge der Anschlüsse ändert nichts', () {
      expect(
        schneide(senkrecht(100), [
          [100, 140],
          [100, 100],
        ]),
        schneide(senkrecht(100), [
          [100, 100],
          [100, 140],
        ]),
      );
    });

    test('ein Knick der Leitung kann auf einem Anschluss liegen', () {
      expect(
        schneide(
          [
            [100, 40],
            [100, 120],
            [160, 120],
          ],
          [
            [100, 80],
            [100, 120],
          ],
        ),
        {
          'vorn': [
            [100, 40],
            [100, 80],
          ],
          'hinten': [
            [100, 120],
            [160, 120],
          ],
        },
      );
    });

    test('ein Stück ohne Länge entfällt', () {
      expect(
        schneide(
          [
            [100, 100],
            [100, 200],
          ],
          [
            [100, 100],
            [100, 140],
          ],
        ),
        {
          'vorn': isNull,
          'hinten': [
            [100, 140],
            [100, 200],
          ],
        },
      );
      expect(
        schneide(
          [
            [100, 100],
            [100, 140],
          ],
          [
            [100, 140],
            [100, 100],
          ],
        ),
        {'vorn': isNull, 'hinten': isNull},
      );
    });

    test('dreipoliges Bauteil über drei Leitungen: jede wird geschnitten', () {
      final anschluesse = [
        for (final x in [100, 120, 140]) ...[
          [x, 100],
          [x, 140],
        ],
      ];
      for (final x in [100, 120, 140]) {
        expect(schneide(senkrecht(x), anschluesse), {
          'vorn': [
            [x, 40],
            [x, 100],
          ],
          'hinten': [
            [x, 140],
            [x, 200],
          ],
        }, reason: 'Leitung bei x = $x');
      }
    });

    test('ein Anschluss auf der Leitung schneidet nicht', () {
      expect(
        schneide(senkrecht(100), [
          [100, 100],
          [160, 100],
        ]),
        isNull,
      );
    });

    test('mehr als zwei Anschlüsse auf der Leitung schneiden nicht', () {
      expect(
        schneide(
          [
            [60, 100],
            [200, 100],
          ],
          [
            [100, 100],
            [120, 100],
            [140, 100],
          ],
        ),
        isNull,
      );
    });
  });

  group('Verschieben', () {
    final w1 = leitung('W1', [
      [100, 40],
      [100, 100],
    ]);
    final w2 = leitung('W2', [
      [100, 140],
      [100, 200],
    ]);
    final w3 = leitung('W3', [
      [300, 40],
      [300, 80],
    ]);
    // W4 endet seitlich auf W2.
    final w4 = leitung('W4', [
      [60, 170],
      [100, 170],
    ]);
    final bauteil = {
      'anschluesse': [
        {
          'alt': [100, 100],
          'neu': [200, 100],
        },
        {
          'alt': [100, 140],
          'neu': [200, 140],
        },
      ],
    };

    test('angeschlossene Leitungen werden vom neuen Anschluss neu verlegt, '
        'aufsitzende Enden folgen, sonst bleibt alles', () {
      final r = legeNeu([w1, w2, w3, w4], bauteil);
      expect(punkteVon(r, 'W1'), [
        [100, 40],
        [100, 100],
        [200, 100],
      ]);
      expect(punkteVon(r, 'W2'), [
        [200, 140],
        [200, 200],
        [100, 200],
      ]);
      expect(punkteVon(r, 'W3'), w3['punkte']);
      expect(punkteVon(r, 'W4'), [
        [60, 170],
        [100, 170],
        [100, 200],
      ]);
    });

    test('die Körper nach der Bewegung sperren Wege', () {
      final r = legeNeu([w1, w2, w3, w4], bauteil, [koerper(95, 60, 105, 80)]);
      expect(punkteVon(r, 'W1'), [
        [100, 40],
        [200, 40],
        [200, 100],
      ]);
    });

    test('ein Ende auf einer bewegten Schiene wird auf die neue Linie '
        'projiziert, Ketten werden nachgezogen', () {
      final schiene = {
        'schienen': [
          {
            'alt': {'x1': 40, 'y1': 40, 'x2': 640, 'y2': 40},
            'neu': {'x1': 40, 'y1': 80, 'x2': 640, 'y2': 80},
          },
        ],
      };
      final r1 = leitung('R1', [
        [100, 40],
        [100, 200],
      ]);
      final r2 = leitung('R2', [
        [700, 40],
        [700, 100],
      ]);
      // R5 endet bei y = 60 auf R1; R1 beginnt nach der Bewegung erst bei
      // y = 80.
      final r5 = leitung('R5', [
        [100, 60],
        [60, 60],
      ]);
      final r = legeNeu([r1, r2, r5], schiene);
      expect(punkteVon(r, 'R1'), [
        [100, 80],
        [100, 200],
      ]);
      expect(punkteVon(r, 'R2'), r2['punkte']);
      expect(punkteVon(r, 'R5'), [
        [100, 80],
        [100, 60],
        [60, 60],
      ]);
    });

    test('verkürzte Schiene: das Ende rückt auf ihr Ende, die Leitung '
        'bekommt einen Knick', () {
      final schiene = {
        'schienen': [
          {
            'alt': {'x1': 40, 'y1': 40, 'x2': 640, 'y2': 40},
            'neu': {'x1': 40, 'y1': 40, 'x2': 300, 'y2': 40},
          },
        ],
      };
      final r = legeNeu([
        leitung('R1', [
          [400, 40],
          [400, 100],
        ]),
      ], schiene);
      expect(punkteVon(r, 'R1'), [
        [300, 40],
        [400, 40],
        [400, 100],
      ]);
    });

    test('fällt ein Ende mit dem anderen zusammen, bleibt ein Punkt', () {
      final r = legeNeu(
        [
          leitung('R1', [
            [100, 40],
            [100, 80],
          ]),
        ],
        {
          'schienen': [
            {
              'alt': {'x1': 40, 'y1': 40, 'x2': 640, 'y2': 40},
              'neu': {'x1': 40, 'y1': 80, 'x2': 640, 'y2': 80},
            },
          ],
        },
      );
      expect(punkteVon(r, 'R1'), [
        [100, 80],
      ]);
    });

    test('Leitungen ohne Punkte bleiben unverändert', () {
      final nurEnden = {'id': 'N', 'von': 'B1.o', 'nach': 'B2.u'};
      final r = legeNeu([nurEnden, w1], bauteil);
      expect((r as List).first, nurEnden);
    });

    test('Ergebnis in der Reihenfolge der Eingabe, unabhängig von ihr', () {
      final vor = (legeNeu([w1, w2, w3, w4], bauteil) as List).cast<Map>();
      final rueck = (legeNeu([w4, w3, w2, w1], bauteil) as List).cast<Map>();
      expect([for (final l in vor) l['id']], ['W1', 'W2', 'W3', 'W4']);
      expect([for (final l in rueck) l['id']], ['W4', 'W3', 'W2', 'W1']);
      expect(rueck.reversed.toList(), vor);
    });
  });

  group('verzweigungspunkte', () {
    Object? punkte(
      List<List<List<int>>> leitungen, {
      List<List<int>> anschluesse = const [],
      List<Map<String, int>> schienen = const [],
    }) => js.rufe('PlanLeitungen.verzweigungspunkte', [
      leitungen,
      anschluesse,
      schienen,
    ]);

    final waagerecht = [
      [0, 50],
      [100, 50],
    ];

    test('T-Verbindung: ein Ende auf einer Leitung', () {
      expect(
        punkte([
          waagerecht,
          [
            [50, 0],
            [50, 50],
          ],
        ]),
        [
          [50, 50],
        ],
      );
    });

    test('bloßes Kreuzen verbindet nicht und hat keinen Punkt', () {
      expect(
        punkte([
          waagerecht,
          [
            [50, 0],
            [50, 100],
          ],
        ]),
        isEmpty,
      );
    });

    test('vier Richtungen: zwei Enden gegenüber auf einer Leitung', () {
      expect(
        punkte([
          waagerecht,
          [
            [50, 0],
            [50, 50],
          ],
          [
            [50, 50],
            [50, 100],
          ],
        ]),
        [
          [50, 50],
        ],
      );
    });

    test('zwei Knicke, die sich nur berühren, haben keinen Punkt', () {
      expect(
        punkte([
          [
            [0, 20],
            [20, 20],
            [20, 0],
          ],
          [
            [20, 40],
            [20, 20],
            [40, 20],
          ],
        ]),
        isEmpty,
      );
    });

    test('ein Ende auf dem Knick einer anderen Leitung verbindet', () {
      expect(
        punkte([
          [
            [0, 20],
            [20, 20],
            [20, 0],
          ],
          [
            [20, 60],
            [20, 20],
          ],
        ]),
        [
          [20, 20],
        ],
      );
    });

    test('Anschluss mit zwei Leitungen', () {
      final a = [
        [50, 0],
        [50, 50],
      ];
      final b = [
        [50, 50],
        [100, 50],
      ];
      expect(
        punkte(
          [a, b],
          anschluesse: [
            [50, 50],
          ],
        ),
        [
          [50, 50],
        ],
      );
    });

    test('Anschluss mit einer Leitung hat keinen Punkt, ohne Anschluss '
        'laufen zwei Enden nur weiter', () {
      final a = [
        [50, 0],
        [50, 50],
      ];
      final b = [
        [50, 50],
        [50, 100],
      ];
      expect(
        punkte(
          [a],
          anschluesse: [
            [50, 50],
          ],
        ),
        isEmpty,
      );
      expect(punkte([a, b]), isEmpty);
    });

    test('Leitung auf einer Schiene: Punkt in der Mitte, nicht am Ende', () {
      final schiene = {'x1': 0, 'y1': 50, 'x2': 100, 'y2': 50};
      expect(
        punkte(
          [
            [
              [50, 0],
              [50, 50],
            ],
          ],
          schienen: [schiene],
        ),
        [
          [50, 50],
        ],
      );
      expect(
        punkte(
          [
            [
              [100, 0],
              [100, 50],
            ],
          ],
          schienen: [schiene],
        ),
        isEmpty,
      );
    });

    test('sortiert nach x, dann y, unabhängig von der Eingabereihenfolge', () {
      final t1 = [
        [30, 0],
        [30, 50],
      ];
      final t2 = [
        [70, 0],
        [70, 50],
      ];
      final vor = punkte([waagerecht, t2, t1]);
      expect(vor, [
        [30, 50],
        [70, 50],
      ]);
      expect(punkte([t1, t2, waagerecht]), vor);
      expect(punkte([waagerecht.reversed.toList(), t1, t2]), vor);
    });
  });
}
