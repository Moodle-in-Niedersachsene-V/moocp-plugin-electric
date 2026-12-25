import 'dart:convert';
import 'dart:io';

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
    List<List<int>> anschluesse = const [],
  ]) => js.rufe('PlanLeitungen.legeNeu', [
    leitungen,
    bewegung,
    koerper,
    anschluesse,
  ]);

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

    test('ein Endabschnitt verlässt einen Anschluss mit einem Stummel', () {
      final enden = {
        'anschluesse': [
          [60, 100],
        ],
        'traeger': <Object>[],
      };
      expect(
        js.rufe('PlanLeitungen.verschiebeAbschnitt', [
          z,
          2,
          [90, 0],
          enden,
        ]),
        [
          [0, 0],
          [0, 40],
          [90, 40],
          [90, 90],
          [60, 90],
          [60, 100],
        ],
      );
      expect(
        js.rufe('PlanLeitungen.verschiebeAbschnitt', [
          z,
          2,
          [60, 0],
          enden,
        ]),
        z,
      );
    });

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

    // Ein Ende, das längs einer Linie ausläuft: Der Abzweig sitzt am Knick,
    // nicht am Ende (dort geht es nur nach links und rechts weiter).
    final auslauf = [
      [90, 140],
      [90, 40],
      [110, 40],
    ];
    final schieneL1 = {'x1': 40, 'y1': 40, 'x2': 340, 'y2': 40};

    test('Auslauf längs einer Schiene: Punkt am Knick, keiner am Ende', () {
      expect(punkte([auslauf], schienen: [schieneL1]), [
        [90, 40],
      ]);
    });

    test('Auslauf längs einer Leitung: Punkt am Knick, keiner am Ende', () {
      expect(
        punkte([
          [
            [40, 40],
            [340, 40],
          ],
          auslauf,
        ]),
        [
          [90, 40],
        ],
      );
    });

    test('innerer Abschnitt auf einer Schiene: Punkt an beiden Knicken', () {
      expect(
        punkte(
          [
            [
              [90, 140],
              [90, 40],
              [200, 40],
              [200, 140],
            ],
          ],
          schienen: [schieneL1],
        ),
        [
          [90, 40],
          [200, 40],
        ],
      );
    });

    test(
      'eine Leitung, die eine Schiene gerade fortsetzt, hat keinen Punkt',
      () {
        expect(
          punkte(
            [
              [
                [340, 40],
                [400, 40],
                [400, 140],
              ],
            ],
            schienen: [schieneL1],
          ),
          isEmpty,
        );
      },
    );

    test('in den Musterplänen sitzt jeder Punkt an einem Leitungsende oder '
        'Anschluss', () {
      // Die Pläne haben keine Leitung, die längs einer anderen ausläuft: Ein
      // Punkt an einem bloßen Knick wäre dort einer zu viel.
      final dateien = Directory('test/stromlaufplan/beispiele')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.parent.path.endsWith('loesungen'));
      var gefunden = 0;
      for (final datei in dateien) {
        final plan = jsonDecode(datei.readAsStringSync()) as Map;
        final bauteile = (plan['bauteile'] as List).cast<Map>();
        final zuege = [
          for (final l in (plan['leitungen'] as List).cast<Map>())
            if (l['punkte'] != null) l['punkte'] as List,
        ];
        final anschluesse = [
          for (final b in bauteile)
            if (b['typ'] != 'schiene')
              for (final a in (js.rufe('PlanBibliothek.anschlussLagen', [
                b,
              ]) as List).cast<Map>())
                [a['x'], a['y']],
        ];
        final schienen = [
          for (final b in bauteile)
            if (b['typ'] == 'schiene')
              js.rufe('PlanBibliothek.schienenLinie', [b]),
        ];
        final enden = {
          for (final z in zuege) ...['${z.first}', '${z.last}'],
          for (final a in anschluesse) '$a',
        };
        final treffer = js.rufe('PlanLeitungen.verzweigungspunkte', [
          zuege,
          anschluesse,
          schienen,
        ]) as List;
        for (final q in treffer) {
          expect(enden, contains('$q'), reason: datei.path);
        }
        gefunden += treffer.length;
      }
      expect(gefunden, greaterThan(0));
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
  group('verlegeMitUmweg', () {
    Object? mitUmweg(
      List<int> von,
      List<int> nach, {
      List<Map<String, int>> koerper = const [],
      List<List<List<int>>> fremde = const [],
      List<List<int>> anschluesse = const [],
    }) => js.rufe('PlanLeitungen.verlegeMitUmweg', [
      von,
      nach,
      {'koerper': koerper, 'leitungen': fremde, 'anschluesse': anschluesse},
    ]);

    // Ein Kasten mit einer Reihe Anschlüsse oben und einem unten: Alle festen
    // Formen von oben nach unten durch ihn hindurch berühren einen Anschluss.
    final kasten = [koerper(60, 100, 160, 200)];
    const klemmen = [
      [80, 100],
      [100, 100],
      [120, 100],
      [100, 200],
    ];

    test('wo verlege einen Weg findet, ist es genau dieser', () {
      final fremde = [
        [
          [0, 150],
          [300, 150],
        ],
      ];
      var verglichen = 0;
      for (var x = 0; x <= 240; x += 30) {
        for (var y = 0; y <= 300; y += 30) {
          for (final von in const [
            [100, 100],
            [20, 40],
          ]) {
            final argumente = [
              von,
              [x, y],
              {'koerper': kasten, 'leitungen': fremde, 'anschluesse': klemmen},
            ];
            final einfach = js.rufe('PlanLeitungen.verlege', argumente);
            if (einfach == null) continue;
            expect(
              js.rufe('PlanLeitungen.verlegeMitUmweg', argumente),
              einfach,
              reason: '$von nach $x,$y',
            );
            verglichen++;
          }
        }
      }
      expect(verglichen, greaterThan(100));
    });

    test('führt um das eigene Bauteil herum, wenn keine Form reicht', () {
      final argumente = [
        [100, 100],
        [100, 260],
        {'koerper': kasten, 'leitungen': <Object?>[], 'anschluesse': klemmen},
      ];
      expect(js.rufe('PlanLeitungen.verlege', argumente), isNull);
      final weg = js.rufe('PlanLeitungen.verlegeMitUmweg', argumente) as List;
      // Ein Raster nach oben, links am Kasten vorbei (nicht auf seinem
      // Umriss), dann in einem Zug nach unten und zurück: die wenigsten Knicke,
      // auf der kürzeren Seite.
      expect(weg, [
        [100, 100],
        [100, 90],
        [50, 90],
        [50, 260],
        [100, 260],
      ]);
      expect(
        js.rufe('PlanLeitungen.beruehrteAnschluesse', [weg, klemmen]),
        isEmpty,
      );
    });

    test('liegt nicht längs einer fremden Leitung', () {
      final fremde = [
        [
          [50, 0],
          [50, 300],
        ],
      ];
      final weg = mitUmweg(
        [100, 100],
        [100, 260],
        koerper: kasten,
        fremde: fremde,
        anschluesse: klemmen,
      );
      expect(js.rufe('PlanLeitungen.ueberlappung', [weg, fremde.single]), 0);
    });

    test('ein umstellter Anschluss hat keinen Weg', () {
      expect(
        mitUmweg(
          [100, 100],
          [200, 200],
          anschluesse: const [
            [90, 100],
            [110, 100],
            [100, 90],
            [100, 110],
          ],
        ),
        isNull,
      );
    });

    test('gleiche Enden: nichts zu verlegen', () {
      expect(mitUmweg([20, 20], [20, 20]), isNull);
    });
  });

  group('Budget des Umwegs', () {
    /// Ein Plan der Größe [breite] mal [hoehe] voller Bauteile, das Ziel
    /// rundum von Anschlüssen versperrt oder, mit [offen], frei.
    Map<String, Object?> suche(int breite, int hoehe, {bool offen = false}) {
      js.ausfuehren('''
globalThis.miss = function (breite, hoehe, offen) {
  const koerper = [], anschluesse = [];
  for (let x = 100; x < breite; x += 120) for (let y = 100; y < hoehe; y += 120) {
    koerper.push({ x1: x, y1: y, x2: x + 40, y2: y + 40 });
    anschluesse.push([x + 20, y - 10], [x + 20, y + 50]);
  }
  const z = [breite + 50, hoehe + 50];
  if (!offen) anschluesse.push([z[0] - 10, z[1]], [z[0] + 10, z[1]], [z[0], z[1] - 10], [z[0], z[1] + 10]);
  const messung = {};
  const weg = PlanLeitungen.verlegeMitUmweg([10, 10], offen ? [130, 160] : z, { koerper, anschluesse }, messung);
  return { weg: weg, besucht: messung.besucht === undefined ? null : messung.besucht };
};
''');
      return (js.rufe('miss', [breite, hoehe, offen]) as Map).cast();
    }

    test('ein Plan von 2000 mal 1200 wird ganz durchsucht', () {
      final r = suche(2000, 1200);
      expect(r['weg'], isNull);
      expect(r['besucht'], inExclusiveRange(90000, 110000));
    });

    test('auf größeren Plänen endet die Suche beim Budget', () {
      final r = suche(3000, 2000);
      expect(r['weg'], isNull);
      expect(r['besucht'], 110000);
    });

    test('wo eine feste Form passt, wird nicht gesucht', () {
      final r = suche(1000, 800, offen: true);
      expect(r['weg'], isNotNull);
      expect(r['besucht'], isNull);
    });
  });

  group('Anschlüsse als Hindernis', () {
    Object? verlegeMit(
      List<int> von,
      List<int> nach,
      List<List<int>> anschluesse, {
      List<Map<String, int>> koerper = const [],
    }) => js.rufe('PlanLeitungen.verlege', [
      von,
      nach,
      {
        'koerper': koerper,
        'leitungen': <Object?>[],
        'anschluesse': anschluesse,
      },
    ]);

    // Ein Schließer bei (100,100): seine Anschlüsse liegen bei (100,100) und
    // (100,140); der Körper aus der Zeichnung endet auf der Anschlusslinie.
    final schliesser = [
      [100, 100],
      [100, 140],
    ];

    test('ein L über die Anschlüsse eines fremden Bauteils gilt nicht', () {
      expect(verlegeMit([100, 40], [200, 200], schliesser), [
        [100, 40],
        [200, 40],
        [200, 200],
      ]);
    });

    test('ohne die Anschlüsse gewinnt das L senkrecht wie bisher', () {
      expect(verlegeMit([100, 40], [200, 200], const []), [
        [100, 40],
        [100, 200],
        [200, 200],
      ]);
    });

    test('der eigene Anfang und das eigene Ende sind keine Hindernisse', () {
      expect(verlegeMit([100, 100], [100, 40], schliesser), [
        [100, 100],
        [100, 40],
      ]);
    });

    test('es gibt keinen Weg, wenn jeder Kandidat einen Anschluss berührt', () {
      expect(verlegeMit([100, 40], [100, 200], schliesser), isNull);
    });

    test('der Rückfall auf das senkrechte L berührt auch keinen Anschluss', () {
      // Der Körper sperrt das L waagerecht und die Z-Formen; der Rückfall
      // wäre das L senkrecht, das einen Anschluss berührt: Dann gilt der
      // erste Kandidat ohne Berührung.
      final weg = verlegeMit(
        [100, 40],
        [200, 200],
        schliesser,
        koerper: [koerper(110, 20, 200, 120), koerper(150, 20, 210, 220)],
      ) as List?;
      expect(weg, isNotNull);
      for (final a in schliesser) {
        final inneres = <List<int>>[];
        for (var i = 1; i < weg!.length - 1; i++) {
          inneres.add((weg[i] as List).cast<int>());
        }
        expect(inneres, isNot(contains(a)));
      }
    });

    test('beruehrteAnschluesse nennt nur Anschlüsse im Innern des Weges', () {
      expect(
        js.rufe('PlanLeitungen.beruehrteAnschluesse', [
          [
            [100, 40],
            [100, 200],
          ],
          [
            [100, 40],
            [100, 100],
            [100, 200],
            [300, 300],
          ],
        ]),
        [
          [100, 100],
        ],
      );
    });
  });

  group('suche', () {
    test('findet den kurzen Weg und berührt keinen Anschluss', () {
      final weg = js.rufe('PlanLeitungen.suche', [
        [100, 40],
        {
          'punkt': [100, 200],
        },
        {
          'koerper': <Object?>[],
          'leitungen': <Object?>[],
          'anschluesse': [
            [100, 100],
            [100, 140],
          ],
        },
      ]);
      expect(weg, isNotNull);
      final w = (weg as List).map((p) => (p as List).cast<int>()).toList();
      expect(w.first, [100, 40]);
      expect(w.last, [100, 200]);
      expect(
        js.rufe('PlanLeitungen.beruehrteAnschluesse', [
          w,
          [
            [100, 100],
            [100, 140],
          ],
        ]),
        isEmpty,
      );
    });

    test(
      'ein Ziel auf einer Linie endet an dem ersten freien Punkt darauf',
      () {
        final weg = js.rufe('PlanLeitungen.suche', [
          [100, 100],
          {
            'linie': {'x1': 0, 'y1': 40, 'x2': 300, 'y2': 40},
          },
          {
            'koerper': <Object?>[],
            'leitungen': <Object?>[],
            // Der Punkt darüber ist ein Anschluss: Dort darf sie nicht enden.
            'anschluesse': [
              [100, 40],
            ],
          },
        ]);
        expect(weg, isNotNull);
        final w = (weg as List).cast<List>();
        expect(w.first, [100, 100]);
        expect(w.last[1], 40);
        expect(w.last[0], isNot(100));
      },
    );

    test('ohne Weg gibt sie null zurück', () {
      // Alle vier Nachbarpunkte des Starts sind Anschlüsse.
      expect(
        js.rufe('PlanLeitungen.suche', [
          [100, 100],
          {
            'punkt': [300, 300],
          },
          {
            'koerper': <Object?>[],
            'leitungen': <Object?>[],
            'anschluesse': [
              [90, 100],
              [110, 100],
              [100, 90],
              [100, 110],
            ],
          },
        ]),
        isNull,
      );
    });
  });

  group('Neu-Verlegen in einem Zug', () {
    test('eine Abzweigung auf einer mitverlegten Leitung folgt ihr', () {
      // W1 läuft von B2.o (100,220) nach B1.u (100,140); W2 von B3.o
      // (200,220) auf W1 bei (100,180). B2 und B3 rücken 50 nach links.
      final w1 = leitung('W1', [
        [100, 220],
        [100, 140],
      ]);
      final w2 = leitung('W2', [
        [200, 220],
        [200, 180],
        [100, 180],
      ]);
      final neu = legeNeu(
        [w1, w2],
        {
          'anschluesse': [
            {
              'alt': [100, 220],
              'neu': [50, 220],
            },
            {
              'alt': [200, 220],
              'neu': [150, 220],
            },
          ],
          'schienen': <Object?>[],
        },
      );
      final ende = (punkteVon(neu, 'W2') as List).last;
      expect(
        js.rufe('PlanLeitungen.liegtAuf', [ende, punkteVon(neu, 'W1')]),
        isTrue,
        reason: 'Das Ende $ende liegt nicht auf der neuen W1.',
      );
      expect((punkteVon(neu, 'W2') as List).first, [150, 220]);
    });

    test('ein Ende auf einer bewegten Schiene folgt ihr auch bei einer '
        'Leitung, die am bewegten Anschluss endet', () {
      final w = leitung('W1', [
        [100, 100],
        [100, 40],
      ]);
      final neu = legeNeu(
        [w],
        {
          'anschluesse': [
            {
              'alt': [100, 100],
              'neu': [140, 100],
            },
          ],
          'schienen': [
            {
              'alt': {'x1': 0, 'y1': 40, 'x2': 200, 'y2': 40},
              'neu': {'x1': 0, 'y1': 20, 'x2': 200, 'y2': 20},
            },
          ],
        },
      );
      expect((punkteVon(neu, 'W1') as List).last, [100, 20]);
    });

    test('Leitungen, die in einem Zug neu verlegt werden, sind einander '
        'fremd und liegen nicht übereinander', () {
      // Eine Spule bei (100,100): Eine Leitung führt von oben nach
      // (300,300), eine von unten nach (300,50). Die Spule rückt 20 nach links.
      final oben = leitung('V1', [
        [100, 100],
        [100, 300],
        [300, 300],
      ]);
      final unten = leitung('V2', [
        [100, 140],
        [100, 50],
        [300, 50],
      ]);
      final koerperSpule = [koerper(68, 100, 92, 140)];
      for (final dx in [20, 40, 60]) {
        final neu = legeNeu(
          [oben, unten],
          {
            'anschluesse': [
              {
                'alt': [100, 100],
                'neu': [100 - dx, 100],
              },
              {
                'alt': [100, 140],
                'neu': [100 - dx, 140],
              },
            ],
            'schienen': <Object?>[],
          },
          [koerper(100 - dx - 12, 100, 100 - dx + 12, 140)],
          [
            [100 - dx, 100],
            [100 - dx, 140],
            [300, 300],
            [300, 50],
          ],
        );
        expect(
          _ueberlappt(js, punkteVon(neu, 'V1'), punkteVon(neu, 'V2')),
          isFalse,
          reason:
              'Die Leitungen liegen bei dx=$dx übereinander: '
              '${punkteVon(neu, 'V1')} ${punkteVon(neu, 'V2')}',
        );
      }
      expect(koerperSpule, isNotEmpty);
    });
  });
}

/// Ob zwei Linienzüge ein Stück gemeinsam haben (Überlappen verbindet).
bool _ueberlappt(PlanEditorZugriff js, Object? a, Object? b) {
  List<List<int>> strecken(Object? z) {
    final p = (z as List).map((q) => (q as List).cast<int>()).toList();
    return [
      for (var i = 1; i < p.length; i++) [...p[i - 1], ...p[i]],
    ];
  }

  for (final s in strecken(a)) {
    for (final t in strecken(b)) {
      final waagerecht = s[1] == s[3] && t[1] == t[3] && s[1] == t[1];
      final senkrecht = s[0] == s[2] && t[0] == t[2] && s[0] == t[0];
      if (waagerecht) {
        final von = [s[0], s[2]].reduce((x, y) => x < y ? x : y);
        final bis = [s[0], s[2]].reduce((x, y) => x > y ? x : y);
        final von2 = [t[0], t[2]].reduce((x, y) => x < y ? x : y);
        final bis2 = [t[0], t[2]].reduce((x, y) => x > y ? x : y);
        if ((von > von2 ? von : von2) < (bis < bis2 ? bis : bis2)) return true;
      }
      if (senkrecht) {
        final von = [s[1], s[3]].reduce((x, y) => x < y ? x : y);
        final bis = [s[1], s[3]].reduce((x, y) => x > y ? x : y);
        final von2 = [t[1], t[3]].reduce((x, y) => x < y ? x : y);
        final bis2 = [t[1], t[3]].reduce((x, y) => x > y ? x : y);
        if ((von > von2 ? von : von2) < (bis < bis2 ? bis : bis2)) return true;
      }
    }
  }
  return false;
}
