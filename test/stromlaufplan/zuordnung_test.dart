// Die Zuordnungsliste eines Bauteils mit Innenleben (Feld `zuordnung`): was der
// Plan davon annimmt, was die Verdrahtung über jede Adresse sagt
// (`PlanPruef.zuordnung`), die Formregel `zuordnung`, Fingerabdruck und
// Rückmeldung.
import 'dart:math';

import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

/// Eine Zeile der Liste.
Map<String, Object?> _z(
  String adresse,
  String bmk, [
  String? verhalten,
  String? kommentar,
]) => {
  'adresse': adresse,
  'bmk': bmk,
  'verhalten': ?verhalten,
  'kommentar': ?kommentar,
};

typedef _Teil = (String id, String typ, String bmk);

/// Ein Plan mit den Schienen, den Bauteilen [teile] und den LOGO!s [logos]
/// (Kennung und zugleich Kennzeichen), alle versorgt; [liste] und [programm]
/// gehören zur ersten.
Map<String, Object?> _plan(
  List<_Teil> teile,
  List<List<String>> ketten, {
  Object? liste,
  List<Map<String, Object?>> programm = const [],
  List<String> logos = const ['K1'],
}) {
  final s = PlanSkizze()..alleSchienen();
  for (final (id, typ, bmk) in teile) {
    s.bauteil(id, typ, bmk);
  }
  ketten.forEach(s.kette);
  for (final (i, id) in logos.indexed) {
    // Jede LOGO! ist breiter als der Abstand der Bauteile in der Skizze.
    for (var k = 0; k < 4 * i; k++) {
      s.bauteil('X$i$k', 'text');
    }
    s
      ..bauteil(id, 'logo', id)
      ..kette(['L1', '$id.l1'])
      ..kette(['$id.n', 'N']);
  }
  final plan = fertigerPlan(s, programm);
  if (liste != null) _logo(plan)['zuordnung'] = liste;
  return plan;
}

Map<String, Object?> _logo(Map<String, Object?> plan) =>
    (plan['bauteile'] as List).cast<Map<String, Object?>>().firstWhere(
      (b) => b['typ'] == 'logo',
    );

/// Der Plan mit der Liste [liste].
Map<String, Object?> _mit(Map<String, Object?> plan, Object? liste) {
  final p = kopie(plan);
  _logo(p)['zuordnung'] = liste;
  return p;
}

/// Die Liste, die zu [selbsthaltungMitLogo] passt.
final _passend = [
  _z('I1', 'S1', 'schliesser', 'Ein'),
  _z('I2', 'S0', 'oeffner', 'Aus'),
  _z('Q1', 'Q1', null, 'Motorschütz'),
];

Map<String, Object?> _aufgabe({int punkte = 3, Object? musterloesung}) => {
  'titel': 'Probe',
  'betriebsmittel': [
    {'kennzeichen': 'S0', 'art': 'taster'},
    {'kennzeichen': 'S1', 'art': 'taster'},
    {'kennzeichen': 'Q1', 'art': 'schuetz'},
    {'kennzeichen': 'P1', 'art': 'leuchte'},
    {'kennzeichen': 'M1', 'art': 'motor3'},
  ],
  'anforderungen': [
    {'id': 'laeuft', 'art': 'erreichbar', 'ausdruck': 'Q1', 'punkte': 1},
    {
      'id': 'liste',
      'art': 'form',
      'regel': 'zuordnung',
      'punkte': punkte,
      'text': 'Die Zuordnungsliste stimmt.',
    },
  ],
  'musterloesung': ?musterloesung,
  'anzeige': {'feedback': true},
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Map regel(Map<String, Object?> plan) {
    final r = kern.rufe('PlanPruef.formregeln', [_aufgabe(), plan]) as Map;
    expect(r['fehler'], isEmpty);
    return (r['regeln'] as Map)['zuordnung'] as Map;
  }

  List<Object?> saetze(Map<String, Object?> plan) => [
    for (final v in regel(plan)['verstoesse'] as List) (v as Map)['text'],
  ];

  /// Die Tatsachen zu [adresse] am ersten Bauteil mit Innenleben.
  Map bezug(Map<String, Object?> plan, String adresse) {
    final r = kern.rufe('PlanPruef.zuordnung', [plan]) as Map;
    expect(r['fehler'], isEmpty);
    return (((r['bauteile'] as List).first as Map)['adressen'] as List)
        .cast<Map>()
        .singleWhere((a) => a['adresse'] == adresse);
  }

  List<Object?> namen(Map x, String feld) => [
    for (final g in x[feld] as List) (g as Map)['kennzeichen'],
  ];

  /// Unmittelbar und mittelbar an [adresse].
  List<Object?> an(Map<String, Object?> plan, String adresse) {
    final x = bezug(plan, adresse);
    return [namen(x, 'unmittelbar'), namen(x, 'mittelbar')];
  }

  group('Format', () {
    final plan = _plan([], []);
    const satz = 'K1 (LOGO! 230RCE): Die Zuordnungsliste ist nicht lesbar.';

    for (final (name, liste, fehler) in <(String, Object?, List<String>)>[
      ('leer', <Object?>[], []),
      ('mehrere Zeilen je Adresse', [_z('I1', 'S1'), _z('I1', 'S2')], []),
      (
        'Zeile ohne Betriebsmittel',
        [
          {'adresse': 'I8', 'kommentar': 'Reserve'},
        ],
        [],
      ),
      ('keine Liste', {'I1': 'S1'}, [satz]),
      ('ein Text', 'I1=S1', [satz]),
      ('null', null, [satz]),
      ('ein Eintrag ist kein Objekt', ['I1'], [satz]),
      ('unbekannte Adresse', [_z('I9', 'S1')], [satz]),
      (
        'ohne Adresse',
        [
          {'bmk': 'S1'},
        ],
        [satz],
      ),
      (
        'Kennzeichen ist eine Zahl',
        [
          {'adresse': 'I1', 'bmk': 1},
        ],
        [satz],
      ),
      (
        'Kommentar ist null',
        [
          {'adresse': 'I1', 'kommentar': null},
        ],
        [satz],
      ),
      ('unbekanntes Schaltverhalten', [_z('I1', 'S1', 'wechsler')], [satz]),
      (
        'zu langer Kommentar',
        [_z('I1', 'S1', null, 'x' * 501)],
        [
          'K1 (LOGO! 230RCE): Ein Kommentar der Zuordnungsliste darf höchstens '
              '500 Zeichen lang sein.',
        ],
      ),
      (
        'zu viele Zeilen',
        List.filled(65, _z('I1', '')),
        [
          'K1 (LOGO! 230RCE): Die Zuordnungsliste darf höchstens 64 Zeilen haben.',
        ],
      ),
    ]) {
      test(name, () {
        final p = _mit(plan, liste);
        expect(kern.fehler(p), fehler);
        expect(kern.rufe('PlanPruef.fingerabdruck', [p]), isA<List>());
        final r = kern.rufe('PlanPruef.zuordnung', [p]) as Map;
        expect(r['gueltig'], fehler.isEmpty);
        expect(r['fehler'], fehler);
      });
    }

    test('an einem anderen Bauteil zählt das Feld nicht', () {
      final p = _plan([('S1', 'taster_s', 'S1')], []);
      final a = kern.rufe('PlanPruef.fingerabdruck', [p]);
      (p['bauteile'] as List).cast<Map>().firstWhere(
        (b) => b['id'] == 'S1',
      )['zuordnung'] = 7;
      expect(kern.fehler(p), isEmpty);
      expect(kern.rufe('PlanPruef.fingerabdruck', [p]), a);
    });

    test('Adressen der Bibliothek: je Klemme ein eigener Name', () {
      Object? ergaenze(Object? adressen) =>
          kern.rufe('Adressen.probiere', [adressen]);
      kern.ausfuehren('''
        var Adressen = { nr: 0, probiere: function (adressen) {
          const e = Object.assign({}, PlanBibliothek.eintrag('logo'), { adressen: adressen });
          try { PlanBibliothek.ergaenze('probe' + (++Adressen.nr), e); return ''; } catch (x) { return x.message; }
        } };''');
      final ein = [for (var i = 1; i <= 8; i++) 'I$i'];
      final aus = [for (var i = 1; i <= 4; i++) 'Q$i'];
      expect(ergaenze({'eingaenge': ein, 'ausgaenge': aus}), '');
      expect(ergaenze(null), '', reason: 'das Feld darf fehlen');
      expect(
        ergaenze({'eingaenge': aus, 'ausgaenge': ein}),
        contains('je Eingang und je Ausgang einen Namen'),
      );
      expect(
        ergaenze({
          'eingaenge': ein,
          'ausgaenge': ['Q1', 'Q2', 'Q3', 'I1'],
        }),
        contains('Jede Adresse muss ein eigener Name sein.'),
      );
    });
  });

  group('Was an einer Adresse angeschlossen ist', () {
    test('ein Taster', () {
      final p = _plan(
        [('S1', 'taster_s', 'S1')],
        [
          ['L1', 'S1.o'],
          ['S1.u', 'K1.i1'],
        ],
      );
      expect(an(p, 'I1'), [
        ['S1'],
        <Object?>[],
      ]);
      expect(bezug(p, 'I1')['angeschlossen'], isTrue);
      expect(bezug(p, 'I2')['angeschlossen'], isFalse);
      expect((bezug(p, 'I1')['unmittelbar'] as List).single, {
        'kennzeichen': 'S1',
        'verhalten': 'schliesser',
      });
    });

    test('zwei parallele Taster', () {
      final p = _plan(
        [('S1', 'taster_s', 'S1'), ('S2', 'taster_s', 'S2')],
        [
          ['L1', 'S1.o'],
          ['L1', 'S2.o'],
          ['S1.u', 'K1.i1'],
          ['S2.u', 'K1.i1'],
        ],
      );
      expect(an(p, 'I1').first, ['S1', 'S2']);
      expect(saetze(_mit(p, [_z('I1', 'S1', 'schliesser')])), [
        'I1: S2 ist angeschlossen, fehlt aber in der Liste.',
      ]);
      expect(
        saetze(
          _mit(p, [
            _z('I1', 'S2', 'schliesser'),
            _z('I1', '-S1 ', 'schliesser'),
          ]),
        ),
        isEmpty,
        reason: 'zwei Zeilen; „-S1“ ist S1',
      );
    });

    test('eine Reihe vor dem Eingang: nur das letzte Gerät ist Pflicht', () {
      final p = selbsthaltungMitLogo();
      expect(an(p, 'I2'), [
        ['S0'],
        ['F1', 'F2'],
      ]);
      expect(saetze(_mit(p, _passend)), isEmpty);
      expect(
        saetze(_mit(p, [..._passend, _z('I2', 'F2', 'oeffner')])),
        isEmpty,
        reason: 'F2 darf dabei stehen',
      );
      expect(
        saetze(_mit(p, [_passend[0], _z('I2', 'F2', 'oeffner'), _passend[2]])),
        ['I2: S0 ist angeschlossen, fehlt aber in der Liste.'],
      );
    });

    test('ein gemeinsamer Öffner vor zwei Tastern', () {
      final p = _plan(
        [
          ('S0', 'taster_oe', 'S0'),
          ('S1', 'taster_s', 'S1'),
          ('S2', 'taster_s', 'S2'),
        ],
        [
          ['L1', 'S0.o'],
          ['S0.u', 'S1.o'],
          ['S0.u', 'S2.o'],
          ['S1.u', 'K1.i1'],
          ['S2.u', 'K1.i2'],
        ],
      );
      expect(an(p, 'I1'), [
        ['S1'],
        ['S0'],
      ]);
      expect(
        saetze(
          _mit(p, [_z('I1', 'S2', 'schliesser'), _z('I2', 'S2', 'schliesser')]),
        ),
        [
          'I1: S1 ist angeschlossen, fehlt aber in der Liste.',
          'I1: Die Liste nennt S2, an I1 ist S2 nicht angeschlossen.',
        ],
      );
    });

    test('was ständig versorgt ist, schaltet kein Ausgang', () {
      // Q1 und die Hand S9 speisen dieselbe Spule von zwei Sicherungen aus: Der
      // Weg zur Leuchte P9 hinter F3 führt auch über Q1, sie leuchtet aber immer.
      final p = _plan(
        [
          ('F3', 'ls1', 'F3'),
          ('P9', 'leuchte', 'P9'),
          ('A', 'spule', 'Q5'),
          ('S9', 'schalter_s', 'S9'),
        ],
        [
          ['L1', 'F3.o1'],
          ['F3.u1', 'P9.o'],
          ['P9.u', 'N'],
          ['F3.u1', 'K1.q11'],
          ['K1.q12', 'A.o'],
          ['A.u', 'N'],
          ['L1', 'S9.o'],
          ['S9.u', 'K1.q12'],
        ],
      );
      expect(an(p, 'Q1'), [
        ['Q5'],
        <Object?>[],
      ]);
      expect(saetze(_mit(p, [_z('Q1', 'Q5'), _z('Q1', 'P9')])), [
        'Q1: Die Liste nennt P9, der Ausgang schaltet P9 nicht.',
      ]);
    });

    test('hinter der verdrahteten Verriegelung liegt die Spule mittelbar', () {
      final p = wendeschuetzMitLogo(verdrahtet: true);
      expect(an(p, 'Q1'), [
        <Object?>[],
        ['Q1'],
      ]);
      final eingaenge = [
        _z('I1', 'S1', 'schliesser'),
        _z('I2', 'S2', 'schliesser'),
        _z('I3', 'S0', 'oeffner'),
      ];
      expect(
        saetze(_mit(p, [...eingaenge, _z('Q1', 'Q1'), _z('Q2', 'Q2')])),
        isEmpty,
      );
      expect(saetze(_mit(p, [...eingaenge, _z('Q2', 'Q2')])), [
        'Q1: In der Liste fehlt, was der Ausgang schaltet.',
      ]);
      expect(
        saetze(
          _mit(p, [
            ...eingaenge,
            _z('Q1', 'Q1'),
            _z('Q1', 'Q2'),
            _z('Q2', 'Q2'),
          ]),
        ),
        ['Q1: Die Liste nennt Q2, der Ausgang schaltet Q2 nicht.'],
      );
    });

    test('ein Ausgang auf der Seite des Neutralleiters', () {
      final p = _plan(
        [('A', 'spule', 'Q5'), ('P1', 'leuchte', 'P1')],
        [
          ['L1', 'A.o'],
          ['L1', 'P1.o'],
          ['A.u', 'K1.q11'],
          ['P1.u', 'K1.q11'],
          ['K1.q12', 'N'],
        ],
      );
      expect(an(p, 'Q1').first, ['P1', 'Q5']);
      expect(saetze(_mit(p, [_z('Q1', 'Q5'), _z('Q1', 'P1')])), isEmpty);
    });

    test('ein Eingang unmittelbar an der Schiene', () {
      final p = _plan(
        [('S1', 'taster_s', 'S1')],
        [
          ['L1', 'K1.i1'],
          ['L1', 'S1.o'],
          ['S1.u', 'K1.i2'],
        ],
        liste: [_z('I2', 'S1', 'schliesser')],
      );
      expect(an(p, 'I1'), [<Object?>[], <Object?>[]]);
      expect(bezug(p, 'I1')['angeschlossen'], isTrue);
      expect(bezug(p, 'I1')['leiter'], ['L1']);
      expect(saetze(p), isEmpty, reason: 'dort lässt sich nichts nennen');
      expect(saetze(_mit(p, [_z('I1', 'S1'), _z('I2', 'S1', 'schliesser')])), [
        'I1: Die Liste nennt S1, I1 liegt aber direkt an L1.',
      ]);
    });

    test('die Rückseite eines Tasters zu berühren genügt nicht', () {
      final p = _plan(
        [('F3', 'ls1', 'F3'), ('S1', 'taster_s', 'S1')],
        [
          ['L1', 'F3.o1'],
          ['F3.u1', 'S1.o'],
          ['F3.u1', 'K1.i1'],
          ['S1.u', 'K1.i2'],
        ],
      );
      expect(
        saetze(
          _mit(p, [
            _z('I1', 'F3'),
            _z('I1', 'S1', 'schliesser'),
            _z('I2', 'S1', 'schliesser'),
          ]),
        ),
        ['I1: Die Liste nennt S1, S1 schaltet I1 nicht.'],
      );
    });

    test('ein Symbol ohne Kennzeichen lässt sich nicht nennen', () {
      final p = _plan(
        [('S1', 'taster_s', '')],
        [
          ['L1', 'S1.o'],
          ['S1.u', 'K1.i1'],
        ],
      );
      expect(an(p, 'I1'), [<Object?>[], <Object?>[]]);
      expect(regel(p), {'verstoesse': <Object?>[], 'beurteilt': 1});
    });

    test('eine LOGO! am Eingang einer anderen', () {
      final p = _plan(
        [],
        [
          ['L1', 'K1.q11'],
          ['K1.q12', 'K2.i3'],
        ],
        logos: ['K1', 'K2'],
      );
      expect(an(p, 'Q1'), [
        <Object?>[],
        ['K2'],
      ]);
      expect(saetze(p), [
        'K1, Q1: In der Liste fehlt, was der Ausgang schaltet.',
        'K2, I3: K1 ist angeschlossen, fehlt aber in der Liste.',
      ]);
    });

    test('die Rückmeldung eines Ausgangs an einen Eingang ist freiwillig', () {
      final p = _plan(
        [('A', 'spule', 'Q5')],
        [
          ['L1', 'K1.q11'],
          ['K1.q12', 'A.o'],
          ['K1.q12', 'K1.i3'],
          ['A.u', 'N'],
        ],
        liste: [_z('Q1', 'Q5'), _z('I3', 'K1')],
      );
      expect(an(p, 'Q1'), [
        ['Q5'],
        ['K1'],
      ]);
      expect(saetze(p), isEmpty);
    });

    test('Zufallsnetze: genau die Kontakte auf einfachen Wegen', () {
      final zufall = Random(20);
      for (var lauf = 0; lauf < 60; lauf++) {
        // Knoten 0 und 1 sind die Schienen L1 und N, Knoten 2 ist der Eingang.
        final knoten = 4 + zufall.nextInt(4);
        final kanten = [
          for (var i = 0; i < 4 + zufall.nextInt(7); i++)
            (zufall.nextInt(knoten), zufall.nextInt(knoten)),
        ];
        final haken = {0: 'L1', 1: 'N', 2: 'K1.i1'};
        final ketten = <List<String>>[];
        void haenge(int k, String anschluss) {
          if (haken.containsKey(k)) {
            ketten.add([haken[k]!, anschluss]);
          } else {
            haken[k] = anschluss;
          }
        }

        for (final (i, (a, b)) in kanten.indexed) {
          haenge(a, 'S$i.o');
          haenge(b, 'S$i.u');
        }
        final p = _plan([
          for (var i = 0; i < kanten.length; i++) ('S$i', 'taster_s', 'S$i'),
        ], ketten);
        final erwartet = <String>{};
        void suche(int hier, Set<int> gesehen, Set<int> weg) {
          if (hier <= 1) {
            erwartet.addAll([for (final i in weg) 'S$i']);
            return;
          }
          for (final (i, (a, b)) in kanten.indexed) {
            for (final (von, nach) in [(a, b), (b, a)]) {
              if (von != hier || gesehen.contains(nach)) continue;
              suche(nach, {...gesehen, nach}, {...weg, i});
            }
          }
        }

        suche(2, {2}, {});
        final x = bezug(p, 'I1');
        expect(
          {...namen(x, 'unmittelbar'), ...namen(x, 'mittelbar')},
          erwartet,
          reason: 'Lauf $lauf: $kanten',
        );
        expect(namen(x, 'unmittelbar').toSet(), {
          for (final (i, (a, b)) in kanten.indexed)
            if ((a == 2 || b == 2) && erwartet.contains('S$i')) 'S$i',
        }, reason: 'Lauf $lauf: $kanten');
      }
    });

    test('eine sehr lange Kette von Kontakten', () {
      const n = 3000;
      final p = _plan(
        [for (var i = 0; i < n; i++) ('S$i', 'taster_s', 'S$i')],
        [
          ['L1', 'S0.o'],
          for (var i = 1; i < n; i++) ['S${i - 1}.u', 'S$i.o'],
          ['S${n - 1}.u', 'K1.i1'],
        ],
      );
      // Der Platz reicht nicht für eine Reihe.
      for (final (i, b)
          in (p['bauteile'] as List).cast<Map<String, Object?>>().indexed) {
        if (b['typ'] != 'schiene') {
          b['x'] = 100 * (i % 500);
          b['y'] = 1000 + 200 * (i ~/ 500);
        }
      }
      final x = bezug(p, 'I1');
      expect(namen(x, 'unmittelbar'), ['S${n - 1}']);
      expect(x['mittelbar'], hasLength(n - 1));
    });
  });

  group('Verstöße', () {
    final plan = selbsthaltungMitLogo();
    List<Object?> mit(List<Map<String, Object?>> liste) =>
        saetze(_mit(plan, liste));

    test('ohne Liste fehlt jedes unmittelbare Betriebsmittel', () {
      expect(saetze(plan), [
        'I1: S1 ist angeschlossen, fehlt aber in der Liste.',
        'I2: S0 ist angeschlossen, fehlt aber in der Liste.',
        'Q1: Der Ausgang schaltet Q1, in der Liste fehlt Q1.',
      ]);
      expect(regel(plan)['beurteilt'], 3);
      expect(((regel(plan)['verstoesse'] as List).first as Map)['bauteile'], [
        'K',
        'S1',
      ]);
    });

    test('doppelte Zeile', () {
      expect(
        mit([
          ..._passend,
          _z('I1', 'S1', 'oeffner'),
          _z('I1', ' -S1', 'schliesser'),
        ]),
        [
          'I1: Die Liste nennt S1 mehrfach.',
          'I1: Die Liste nennt S1 mehrfach.',
        ],
      );
    });

    test('ein Betriebsmittel, das es im Plan nicht gibt', () {
      expect(mit([..._passend, _z('I1', 'S7'), _z('Q1', 'Q8')]), [
        'I1: Die Liste nennt S7; im Plan gibt es kein S7.',
        'Q1: Die Liste nennt Q8; im Plan gibt es kein Q8.',
      ]);
    });

    test('falsches und fehlendes Schaltverhalten', () {
      expect(
        mit([
          _z('I1', 'S1'),
          _z('I2', 'S0', 'schliesser'),
          // An einem Ausgang wird es nicht gelesen.
          _z('Q1', 'Q1', 'oeffner'),
        ]),
        [
          'I1: Für S1 fehlt das Schaltverhalten.',
          'I2: S0 ist als Öffner angeschlossen, die Liste sagt Schließer.',
        ],
      );
    });

    test('nicht angeschlossen, aber genannt oder vom Programm benutzt', () {
      expect(
        mit([..._passend, _z('I7', 'S0'), _z('I7', 'S1'), _z('Q3', 'P1')]),
        [
          'I7: Die Liste nennt S0, im Plan ist I7 nicht angeschlossen.',
          'I7: Die Liste nennt S1, im Plan ist I7 nicht angeschlossen.',
          'Q3: Die Liste nennt P1, im Plan ist Q3 nicht angeschlossen.',
        ],
      );
      final p = selbsthaltungMitLogo([
        baustein('B1', 'OR', ['I1', 'I5']),
        baustein('Q1', 'Q', ['B1']),
        baustein('Q2', 'Q', ['B1']),
      ]);
      expect(saetze(_mit(p, [..._passend, _z('I5', 'S1')])), [
        'I5: Das Programm verwendet I5, im Plan ist I5 nicht angeschlossen.',
        'Q2: Das Programm steuert Q2 an, im Plan ist Q2 nicht angeschlossen.',
      ]);
      expect(bezug(p, 'I5')['verwendet'], isTrue);
      expect(bezug(p, 'I2')['verwendet'], isFalse);
      expect(
        kern.uebersetze(null, p)['hinweise'],
        containsAll([
          'Das Programm von K1 verwendet I5, an I5 ist nichts angeschlossen.',
          'Das Programm von K1 steuert Q2 an, an Q2 ist nichts angeschlossen.',
        ]),
        reason: 'Regel und Hinweise sagen dasselbe',
      );
    });

    test('etwas hängt daran, führt aber nirgends hin', () {
      final p = _plan(
        [('S1', 'taster_s', 'S1'), ('P1', 'leuchte', 'P1')],
        [
          ['S1.u', 'K1.i1'],
          ['S1.u', 'P1.o'],
          ['K1.q12', 'P1.u'],
        ],
        programm: [
          baustein('Q1', 'Q', ['I1']),
        ],
      );
      expect(saetze(p), [
        'I1: Das Programm verwendet I1, im Plan führt von I1 kein Weg zu einer '
            'Schiene.',
        'Q1: Das Programm steuert Q1 an, im Plan schaltet der Ausgang nichts.',
      ]);
      expect(
        (kern.uebersetze(null, p)['hinweise'] as List).where(
          (h) => '$h'.contains('nichts'),
        ),
        isEmpty,
      );
    });

    test('angeschlossen und genannt, vom Programm nicht verwendet', () {
      final p = selbsthaltungMitLogo([
        baustein('Q1', 'Q', ['I1']),
      ]);
      expect(saetze(_mit(p, _passend)), isEmpty);
      expect(bezug(p, 'I2')['verwendet'], isFalse);
    });

    test('mittelbar allein: eines davon muss genannt sein', () {
      final p = _plan(
        [('S0', 'taster_oe', 'S0'), ('S1', 'taster_s', '')],
        [
          ['L1', 'S0.o'],
          ['S0.u', 'S1.o'],
          ['S1.u', 'K1.i1'],
        ],
      );
      expect(saetze(p), [
        'I1: In der Liste fehlt, was an I1 angeschlossen ist.',
      ]);
      expect(saetze(_mit(p, [_z('I1', 'S0', 'oeffner')])), isEmpty);
    });

    test('Schließer und Öffner desselben Tasters sind nicht entscheidbar', () {
      final p = _plan(
        [('S1', 'taster_s', 'S1'), ('S1B', 'taster_oe', 'S1')],
        [
          ['L1', 'S1.o'],
          ['L1', 'S1B.o'],
          ['S1.u', 'K1.i1'],
          ['S1B.u', 'K1.i1'],
        ],
      );
      for (final verhalten in [null, 'schliesser', 'oeffner']) {
        expect(saetze(_mit(p, [_z('I1', 'S1', verhalten)])), isEmpty);
      }
    });

    test('ein Hauptpol hat kein Schaltverhalten', () {
      final p = _plan(
        [('F3', 'ls1', 'F3')],
        [
          ['L1', 'F3.o1'],
          ['F3.u1', 'K1.i1'],
        ],
      );
      for (final verhalten in [null, 'schliesser', 'oeffner']) {
        expect(saetze(_mit(p, [_z('I1', 'F3', verhalten)])), isEmpty);
      }
    });

    test('eine Zeile ohne Betriebsmittel wird nie beurteilt', () {
      final p = _mit(plan, [
        ..._passend,
        _z('I8', ' - ', 'oeffner', 'Reserve'),
      ]);
      expect(regel(p), {'verstoesse': <Object?>[], 'beurteilt': 3});
    });

    test('nichts zu beurteilen', () {
      expect(regel(_plan([], [])), {'verstoesse': <Object?>[], 'beurteilt': 0});
      final ohne = beispielLoesung('selbsthaltung', 'muster');
      expect(regel(ohne), {'verstoesse': <Object?>[], 'beurteilt': 0});
      expect(kern.rufe('PlanPruef.zuordnung', [ohne]), {
        'gueltig': true,
        'fehler': <Object?>[],
        'bauteile': <Object?>[],
      });
      final z = zeile(kern.bericht(_aufgabe(), ohne), 'liste');
      expect(
        [z['erfuellt'], z['erreicht'], z['grund']],
        [
          false,
          0,
          'Im Plan gibt es nichts, was diese Regel beurteilen könnte.',
        ],
      );
    });
  });

  test('die Tatsachen geben Liste und Kommentar der Abgabe wieder', () {
    final r = kern.rufe('PlanPruef.zuordnung', [
      _mit(selbsthaltungMitLogo(), _passend),
    ]) as Map;
    final k1 = (r['bauteile'] as List).single as Map;
    expect([k1['kennung'], k1['kennzeichen']], ['K', 'K1']);
    expect(k1['adressen'], hasLength(12));
    expect((k1['adressen'] as List).first, {
      'adresse': 'I1',
      'eingang': true,
      'verwendet': true,
      'angeschlossen': true,
      'leiter': <Object?>[],
      'unmittelbar': [
        {'kennzeichen': 'S1', 'verhalten': 'schliesser'},
      ],
      'mittelbar': [
        {'kennzeichen': 'F1', 'verhalten': null},
      ],
      'zeilen': [
        {'kennzeichen': 'S1', 'verhalten': 'schliesser', 'kommentar': 'Ein'},
      ],
    });
  });

  group('Bewertung', () {
    test('ein Punkt weniger je Verstoß', () {
      final plan = selbsthaltungMitLogo();
      int punkte(Object? liste) =>
          zeile(
                kern.bericht(_aufgabe(), _mit(plan, liste)),
                'liste',
              )['erreicht']
              as int;
      expect(punkte(_passend), 3);
      expect(punkte([_passend[0], _passend[1]]), 2);
      expect(punkte(<Object?>[]), 0);
    });

    test('ein Vertausch, der im Programm ausgeglichen ist, ist richtig', () {
      // S0 an I1 und S1 an I2 statt umgekehrt: Welche Adresse wofür steht, ist
      // Sache der Lösung.
      final p = selbsthaltungMitLogo([
        baustein('B1', 'OR', ['I2', 'Q1']),
        baustein('B2', 'AND', ['B1', 'I1']),
        baustein('Q1', 'Q', ['B2']),
      ]);
      for (final l in (p['leitungen'] as List).cast<Map>()) {
        l['nach'] = switch (l['nach']) {
          'K.i1' => 'K.i2',
          'K.i2' => 'K.i1',
          final n => n,
        };
      }
      final liste = [
        _z('I1', 'S0', 'oeffner'),
        _z('I2', 'S1', 'schliesser'),
        _z('Q1', 'Q1'),
      ];
      expect(kern.bericht(_aufgabe(), _mit(p, liste))['punkte'], 4);
    });

    test('die Musterlösung braucht sie nur, wenn die Aufgabe sie bewertet', () {
      List<String> meldungen(Object? liste, {bool mitRegel = true}) {
        final a = _aufgabe(musterloesung: _mit(selbsthaltungMitLogo(), liste));
        if (!mitRegel) (a['anforderungen'] as List).removeLast();
        return kern.pruefeAufgabe(a);
      }

      expect(meldungen(_passend), isEmpty);
      expect(meldungen([_passend[0], _passend[1]]), [
        'Die Musterlösung verstößt gegen die Regel „Zuordnungsliste“: '
            'Q1: Der Ausgang schaltet Q1, in der Liste fehlt Q1.',
      ]);
      expect(meldungen(<Object?>[], mitRegel: false), isEmpty);
    });

    test(
      'Rückmeldung: eigener Block, höchstens 900 Zeichen, kein Kommentar',
      () {
        final liste = [
          for (var i = 1; i <= 8; i++) ...[
            _z('I$i', 'S9$i', 'oeffner', 'Geheim'),
            _z('I$i', 'S8$i', 'oeffner', 'Geheim'),
          ],
          for (var q = 1; q <= 4; q++) _z('Q$q', 'P9$q', null, 'Geheim'),
        ];
        final plan = _mit(selbsthaltungMitLogo(), liste);
        final b = kern.bericht(_aufgabe(punkte: 30), plan);
        expect(
          (zeile(b, 'liste')['verstoesse'] as List).length,
          greaterThanOrEqualTo(12),
        );
        final text = kern.rufe('PlanPruef.auswertungText', [
          _aufgabe(),
          b,
          [2, 0, 0, 0, 0],
          1,
          1,
        ]) as String;
        final satz = text.split(';').skip(2).join(';');
        expect(satz.length, lessThanOrEqualTo(900));
        expect(satz, contains('Zuordnungsliste: I1: S1 ist angeschlossen'));
        expect(satz, contains(' weitere)'));
        expect(satz, isNot(contains('Formfehler')));
        expect('$b$text', isNot(contains('Geheim')));
      },
    );
  });

  group('Fingerabdruck', () {
    final plan = selbsthaltungMitLogo();
    Object? abdruck(Object? liste) =>
        kern.rufe('PlanPruef.fingerabdruck', [_mit(plan, liste)]);

    test('Reihenfolge, Kommentar und leere Zeilen ändern ihn nicht', () {
      final a = abdruck(_passend);
      expect(abdruck(_passend.reversed.toList()), a);
      expect(
        abdruck([
          _z('I1', '-S1', 'schliesser', 'etwas anderes'),
          _passend[1],
          _z('Q1', 'Q1', 'oeffner'),
          _z('I8', '', null, 'Reserve'),
        ]),
        a,
      );
      expect(
        abdruck(<Object?>[]),
        kern.rufe('PlanPruef.fingerabdruck', [plan]),
        reason: 'eine leere Liste ist keine',
      );
    });

    test('Betriebsmittel, Adresse und Schaltverhalten ändern ihn', () {
      final alle = [
        abdruck(_passend),
        abdruck([_z('I1', 'S2', 'schliesser'), _passend[1], _passend[2]]),
        abdruck([_z('I1', 'S1', 'oeffner'), _passend[1], _passend[2]]),
        abdruck([_z('I1', 'S1'), _passend[1], _passend[2]]),
        abdruck([_z('I3', 'S1', 'schliesser'), _passend[1], _passend[2]]),
        abdruck([_passend[0], ..._passend]),
        abdruck('x'),
        abdruck([_z('I1', 'S1', null, 'x' * 501)]),
      ];
      expect({for (final a in alle) '$a'}, hasLength(alle.length));
    });
  });
}
