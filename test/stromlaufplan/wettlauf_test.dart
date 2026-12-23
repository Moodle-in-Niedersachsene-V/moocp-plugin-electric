// Wettlauf (docs/adr/0021-wettlauf.md): Schalten im selben Durchlauf mehrere
// Spulen und nimmt die eine der anderen den Grund, kann es verschieden enden.
// Der Simulationskern nennt sie alle, die Bewertung geht jedem nach, und das
// Gegenbeispiel sagt, welcher gemeint ist. Die Schaltungen sind Beispiele; die
// Regel kennt sie nicht.
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bericht.dart';
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import 'schaltungen.dart';

/// Schalter S1 legt [namen] an Spannung, jede Spule über die Öffner aller
/// anderen. [summer] fügt ein Relais K9 über seinen eigenen Öffner an.
PlanSkizze gegenseitigGesperrt(List<String> namen, {bool summer = false}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('W', 'schalter_s', 'S1')
    ..kette(['L1', 'W.o']);
  for (final q in namen) {
    var ende = 'W.u';
    for (final anderer in namen.where((x) => x != q)) {
      s
        ..bauteil('V$q$anderer', 'oeffner', anderer)
        ..kette([ende, 'V$q$anderer.o']);
      ende = 'V$q$anderer.u';
    }
    s
      ..bauteil('A$q', 'spule', q)
      ..kette([ende, 'A$q.o'])
      ..kette(['A$q.u', 'N']);
  }
  if (summer) {
    s
      ..bauteil('O9', 'oeffner', 'K9')
      ..bauteil('A9', 'spule', 'K9')
      ..kette(['W.u', 'O9.o'])
      ..kette(['O9.u', 'A9.o'])
      ..kette(['A9.u', 'N']);
  }
  return s;
}

/// Zwei abfallverzögerte Relais K1 und K2, jedes über den Öffner des anderen:
/// Beide ziehen sofort an und halten sich nach dem Öffnen der Kontakte.
PlanSkizze abfallverzoegertGesperrt() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('O1', 'oeffner_abfall', 'K2')
  ..bauteil('A1', 'spule_abfall', 'K1')
  ..bauteil('O2', 'oeffner_abfall', 'K1')
  ..bauteil('A2', 'spule_abfall', 'K2')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'O1.o'])
  ..kette(['O1.u', 'A1.o'])
  ..kette(['A1.u', 'N'])
  ..kette(['W.u', 'O2.o'])
  ..kette(['O2.u', 'A2.o'])
  ..kette(['A2.u', 'N']);

/// Zwei gesperrte Schütze, deren Selbsthaltung die Sperre umgeht: Sind einmal
/// beide angezogen, bleiben es beide.
PlanSkizze selbsthaltungUmgehtSperre() {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('W', 'schalter_s', 'S1')
    ..kette(['L1', 'W.o']);
  for (final (q, anderer) in [('Q1', 'Q2'), ('Q2', 'Q1')]) {
    s
      ..bauteil('V$q', 'oeffner', anderer)
      ..bauteil('H$q', 'schliesser', q)
      ..bauteil('A$q', 'spule', q)
      ..kette(['W.u', 'V$q.o'])
      ..kette(['V$q.u', 'A$q.o'])
      ..kette(['W.u', 'H$q.o'])
      ..kette(['H$q.u', 'A$q.o'])
      ..kette(['A$q.u', 'N']);
  }
  return s;
}

/// K1 über seinen eigenen Öffner, den ein Schließer von K2 überbrückt; K2
/// zieht im selben Durchlauf an.
PlanSkizze oeffnerUeberbrueckt() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('O', 'oeffner', 'K1')
  ..bauteil('B', 'schliesser', 'K2')
  ..bauteil('A1', 'spule', 'K1')
  ..bauteil('A2', 'spule', 'K2')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'O.o'])
  ..kette(['W.u', 'B.o'])
  ..kette(['O.u', 'A1.o'])
  ..kette(['B.u', 'A1.o'])
  ..kette(['A1.u', 'N'])
  ..kette(['W.u', 'A2.o'])
  ..kette(['A2.u', 'N']);

/// K2 liegt direkt an S1. K1 zieht über die Öffner von K1 und K2 an und hält
/// sich über ihre Schließer: Solange K2 fehlt, schaltet K1 sich selbst ab.
PlanSkizze k2BeendetDenKreis() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('O1', 'oeffner', 'K1')
  ..bauteil('O2', 'oeffner', 'K2')
  ..bauteil('H1', 'schliesser', 'K1')
  ..bauteil('H2', 'schliesser', 'K2')
  ..bauteil('A1', 'spule', 'K1')
  ..bauteil('A2', 'spule', 'K2')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'O1.o'])
  ..kette(['O1.u', 'O2.o'])
  ..kette(['O2.u', 'A1.o'])
  ..kette(['W.u', 'H1.o'])
  ..kette(['H1.u', 'H2.o'])
  ..kette(['H2.u', 'A1.o'])
  ..kette(['A1.u', 'N'])
  ..kette(['W.u', 'A2.o'])
  ..kette(['A2.u', 'N']);

/// K9 über seinen eigenen Öffner und den Öffner von K2; K2 liegt direkt an S1,
/// mit [ueberK9] über einen Schließer von K9.
PlanSkizze k2SperrtSummer({bool ueberK9 = false}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('W', 'schalter_s', 'S1')
    ..bauteil('O9', 'oeffner', 'K9')
    ..bauteil('O2', 'oeffner', 'K2')
    ..bauteil('A9', 'spule', 'K9')
    ..bauteil('A2', 'spule', 'K2')
    ..kette(['L1', 'W.o'])
    ..kette(['W.u', 'O9.o'])
    ..kette(['O9.u', 'O2.o'])
    ..kette(['O2.u', 'A9.o'])
    ..kette(['A9.u', 'N'])
    ..kette(['A2.u', 'N']);
  if (!ueberK9) return s..kette(['W.u', 'A2.o']);
  return s
    ..bauteil('H9', 'schliesser', 'K9')
    ..kette(['W.u', 'H9.o'])
    ..kette(['H9.u', 'A2.o']);
}

/// K1 oder K2 allein lässt K3 seinen Grund, beide zusammen nehmen ihn.
final erstBeideNehmenDenGrund = Relaisschaltung([
  'K1 = S1',
  'K2 = S1',
  'K3 = S1 & (!K1 | !K2 | K3)',
]);

/// S1 lässt K3 abfallen und Q1 und Q2, die sich sperren, anziehen. Schließer
/// von K3 und Q1 in Reihe legen L1 an N, solange K3 noch und Q1 schon
/// angezogen ist.
PlanSkizze ueberlappungImWettlauf() =>
    Relaisschaltung(['K3 = !S1', 'Q1 = S1 & !Q2', 'Q2 = S1 & !Q1']).skizze
      ..bauteil('X1', 'schliesser', 'K3')
      ..bauteil('X2', 'schliesser', 'Q1')
      ..kette(['L1', 'X1.o'])
      ..kette(['X1.u', 'X2.o'])
      ..kette(['X2.u', 'N']);

/// [beispiel] mit überbrückten Bauteilen: ohne [ohne], mit [leitungen].
Map<String, Object?> _ueberbrueckt(
  String beispiel,
  Set<String> ohne,
  List<List<List<int>>> leitungen,
) {
  final plan = kopie(
    (beispielAufgabe(beispiel)['musterloesung'] as Map).cast<String, Object?>(),
  );
  (plan['bauteile'] as List).removeWhere(
    (b) => ohne.contains((b as Map)['id']),
  );
  for (final (i, punkte) in leitungen.indexed) {
    (plan['leitungen'] as List).add({'id': 'V9$i', 'punkte': punkte});
  }
  return plan;
}

/// Die Musterlösung ohne die beiden Öffner der Taster: Zwei Taster zugleich
/// legen beide Schütze im selben Durchlauf an.
Map<String, Object?> _wendeschuetzOhneTasterOeffner() => _ueberbrueckt(
  'wendeschuetz',
  {'B15', 'B20'},
  [
    [
      [340, 460],
      [340, 500],
    ],
    [
      [500, 460],
      [500, 500],
    ],
  ],
);

Map<String, Object?> _sternDreieckOhneZeit() => _ueberbrueckt(
  'stern-dreieck',
  {'B18', 'B21'},
  [
    [
      [560, 480],
      [560, 520],
    ],
    [
      [640, 480],
      [640, 520],
    ],
  ],
);

Map<String, Object?> _aufgabe(
  Map<String, String> betriebsmittel,
  Map<String, (String, String)> anforderungen,
) => {
  'titel': 'Test',
  'betriebsmittel': [
    for (final e in betriebsmittel.entries)
      {'kennzeichen': e.key, 'art': e.value},
  ],
  'anforderungen': [
    for (final e in anforderungen.entries)
      {'id': e.key, 'art': e.value.$1, 'ausdruck': e.value.$2, 'punkte': 1},
  ],
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  /// Je Endstand beim Einschalten von S1 die angezogenen Betriebsmittel.
  List<List<String>> endstaende(Map<String, Object?> plan) {
    final anlage = kern.uebersetze(null, plan);
    final n =
        (kern.einschalten(anlage).alleEndstaende('S1')['endstaende'] as List)
            .length;
    return [
      for (var i = 1; i <= n; i++)
        () {
          final l = kern.einschalten(anlage)..kippe('S1', endstand: i);
          return [
            for (final b in l.anzeige['betriebsmittel'] as List)
              if ((b as Map)['angezogen'] == true) b['name'] as String,
          ]..sort();
        }(),
    ];
  }

  /// Eine Einheit eines Wettlaufs, wie der Kern sie nennt.
  Map<String, Object?> einheit(String name, [String art = 'anziehen']) => {
    'art': art,
    'bm': isA<int>(),
    'inneres': null,
    'name': name,
  };

  /// Je Endstand, wer in den Wettläufen auf dem Weg dorthin entschied:
  /// „Q1 zuerst“ oder „Q1+Q2“ für den Gleichstand.
  List<List<String>> entscheidungen(Object? endstaende) => [
    for (final e in (endstaende as List).cast<Map>())
      [
        for (final x in (e['weg'] as List).cast<Map>())
          if (x['wettlauf'] case final Map w)
            [for (final u in w['einheiten'] as List) (u as Map)['name']]
                    .join('+') +
                (w['gleichzeitig'] == true ? '' : ' zuerst'),
      ],
  ];

  Map<String, Object?> alle(PlanSkizze s) =>
      kern.einschalten(kern.uebersetze(null, s.plan)).alleEndstaende('S1');

  List<String> gegenbeispiel(Map<String, Object?> bericht, String id) =>
      (zeile(bericht, id)['gegenbeispiel'] as List).cast();

  group('Simulation', () {
    test('zwei, die sich sperren: jedes kann gewinnen, nichts schwingt', () {
      final s = gegenseitigGesperrt(['Q1', 'Q2']);
      expect(endstaende(s.plan), [
        ['Q1'],
        ['Q2'],
      ]);
      final r = alle(s);
      expect(r['schwingen'], isNull);
      final erster = (r['endstaende'] as List).first as Map;
      final [anfang, danach] = (erster['weg'] as List).cast<Map>();
      expect(anfang['wettlauf'], isNull);
      expect(danach['zustand'], erster['zustand']);
      expect(danach['wettlauf'], {
        'gleichzeitig': false,
        'beteiligte': [einheit('Q1'), einheit('Q2')],
        'einheiten': [einheit('Q1')],
      });
    });

    test('ein einzelner Schritt nimmt den ersten Endstand und nennt, wer um '
        'die Wette schaltet', () {
      final l = kern.einschalten(
        kern.uebersetze(null, gegenseitigGesperrt(['Q1', 'Q2']).plan),
      );
      expect(l.letztes['wettlauf'], isEmpty);
      l.kippe('S1');
      expect(l.stabil, isTrue);
      expect(l.angezogen('Q1'), isTrue);
      expect(l.angezogen('Q2'), isFalse);
      expect(l.letztes['wettlauf'], [einheit('Q1'), einheit('Q2')]);
      l.kippe('S1');
      expect(l.letztes['wettlauf'], isEmpty);
    });

    test('drei, die sich sperren: jedes kann gewinnen', () {
      expect(endstaende(gegenseitigGesperrt(['Q1', 'Q2', 'Q3']).plan), [
        ['Q1'],
        ['Q2'],
        ['Q3'],
      ]);
    });

    test('ein Gleichstand, in dem sich beide halten, ist ein Endstand', () {
      for (final s in [
        abfallverzoegertGesperrt(),
        selbsthaltungUmgehtSperre(),
      ]) {
        final r = endstaende(s.plan);
        expect(r, hasLength(3));
        expect(r.last, hasLength(2));
        expect(alle(s)['schwingen'], isNull);
      }
    });

    test('ohne Wettlauf schalten alle gemeinsam: ein Endstand', () {
      final s = oeffnerUeberbrueckt();
      expect(endstaende(s.plan), [
        ['K1', 'K2'],
      ]);
      expect(entscheidungen(alle(s)['endstaende']), [isEmpty]);
    });

    test(
      'ein Relais über seinen Öffner schwingt auch neben einem Wettlauf',
      () {
        final s = gegenseitigGesperrt(['Q1', 'Q2'], summer: true);
        final r = alle(s);
        expect(r['endstaende'], isEmpty);
        expect((r['schwingen'] as Map)['kreise'], [
          ['K9'],
        ]);
        expect((r['schwingen'] as Map)['immer'], isTrue);
        final l = kern.einschalten(kern.uebersetze(null, s.plan))..kippe('S1');
        expect(l.stabil, isFalse);
        expect(l.schwingend, ['K9']);
      },
    );

    test('ein Kreis, in dem ein Relais dauernd ansteht und nie schaltet, ist '
        'kein Schwingen; alle Endstände dahinter werden gefunden', () {
      final beide = k2BeendetDenKreis();
      expect(alle(beide)['schwingen'], isNull);
      expect(
        endstaende(beide.plan),
        unorderedEquals([
          ['K2'],
          ['K1', 'K2'],
        ]),
      );
      final gesperrt = k2SperrtSummer();
      expect(alle(gesperrt)['schwingen'], isNull);
      expect(endstaende(gesperrt.plan), [
        ['K2'],
      ]);
    });

    test('fällt der Grund des anderen in jeder Runde weg, schwingt es', () {
      final r = alle(k2SperrtSummer(ueberK9: true));
      expect((r['schwingen'] as Map)['kreise'], [contains('K9')]);
    });

    test('nehmen erst mehrere gemeinsam einem den Grund, ist es ein '
        'Wettlauf', () {
      final r = alle(erstBeideNehmenDenGrund.skizze);
      expect(r['schwingen'], isNull);
      expect(entscheidungen(r['endstaende']), [
        ['K3 zuerst'],
        ['K1 zuerst', 'K2 zuerst'],
      ]);
      expect(endstaende(erstBeideNehmenDenGrund.plan), [
        ['K1', 'K2', 'K3'],
        ['K1', 'K2'],
      ]);
      final erste = ((r['endstaende'] as List).first as Map)['weg'] as List;
      expect(((erste[1] as Map)['wettlauf'] as Map)['beteiligte'], [
        einheit('K1'),
        einheit('K2'),
        einheit('K3'),
      ]);
    });

    test('Unbeteiligte schalten mit dem, der zuerst schaltet', () {
      final r = alle(
        Relaisschaltung(['K5 = S1', 'Q1 = S1 & !Q2', 'Q2 = S1 & !Q1']).skizze,
      );
      expect(entscheidungen(r['endstaende']), [
        ['Q1 zuerst'],
        ['Q2 zuerst'],
      ]);
      for (final e in (r['endstaende'] as List).cast<Map>()) {
        expect(e['weg'], hasLength(2), reason: 'ein einziger Durchlauf');
        expect(((e['zustand'] as Map)['an'] as List).first, 1);
      }
    });

    test('ein Endstand nennt den Weg mit den wenigsten Gleichständen', () {
      // K1 nimmt K2 den Grund, K2 hält sich: Beide zusammen gibt es im
      // Gleichstand und ebenso, wenn K2 zuerst anzieht.
      final r = alle(
        Relaisschaltung(['K1 = S1', 'K2 = S1 & (!K1 | K2)']).skizze,
      );
      expect(entscheidungen(r['endstaende']), [
        ['K1 zuerst'],
        ['K2 zuerst'],
      ]);
    });

    test('die Überlappung im Wettlauf kann ein Kurzschluss sein; Endstände, '
        'die sich nur darin unterscheiden, sind verschieden', () {
      final s = ueberlappungImWettlauf();
      final r = alle(s);
      expect(
        [
          for (final e in (r['endstaende'] as List).cast<Map>())
            ((e['zustand'] as Map)['an'], (e['zustand'] as Map)['ks']),
        ].map((e) => '$e'),
        ['([0, 1, 0], 1)', '([0, 0, 1], 0)', '([0, 0, 1], 1)'],
      );
      expect(entscheidungen(r['endstaende']), [
        ['Q1 zuerst'],
        ['Q2 zuerst'],
        ['Q1+Q2', 'Q1 zuerst'],
      ]);
    });

    test('ein Bauteil mit anderer Reihenfolge und Kennungen: dieselben '
        'Endstände in derselben Reihenfolge', () {
      for (final s in [
        gegenseitigGesperrt(['Q1', 'Q2', 'Q3']),
        abfallverzoegertGesperrt(),
        selbsthaltungUmgehtSperre(),
        k2BeendetDenKreis(),
      ]) {
        final erwartet = endstaende(s.plan);
        for (final variante in [0, 1]) {
          expect(endstaende(gemischt(s.plan, variante)), erwartet);
        }
      }
    });
  });

  group('Bewertung', () {
    test('was bei jedem Endstand gilt, zählt; was am Gleichstand scheitert, '
        'nicht', () {
      final aufgabe = beispielAufgabe('wendeschuetz');
      final plan = _wendeschuetzOhneTasterOeffner();
      final b = kern.bericht(aufgabe, plan);
      expect(b['schwingt'], isFalse);
      expect((b['punkte'], b['hoechstpunkte']), (22, 29));
      expect(verletzt(b), {'richtung', 'verriegelt', 'kein_kurzschluss'});
      for (final id in verletzt(b)) {
        pruefeGegenbeispiel(kern, aufgabe, plan, b, id);
      }
      expect(
        gegenbeispiel(b, 'verriegelt').last,
        'S0 loslassen (S1 und S2 sind noch gedrückt) → Q1 und Q2 ziehen '
        'gleichzeitig an, Kurzschluss, F3 löst aus, Q1 fällt zuerst ab',
      );
    });

    test('eine Anforderung, die vom Gewinner abhängt, scheitert mit dem '
        'Endstand im Gegenbeispiel', () {
      final aufgabe = kopie(beispielAufgabe('wendeschuetz'));
      (aufgabe['anforderungen'] as List).add({
        'id': 'q1_gewinnt',
        'art': 'immer',
        'ausdruck':
            'S1 und S2 und nicht S0 und nicht F2 und nicht vorher(Q2) -> Q1',
        'punkte': 1,
      });
      final plan = _wendeschuetzOhneTasterOeffner();
      final b = kern.bericht(aufgabe, plan);
      pruefeGegenbeispiel(kern, aufgabe, plan, b, 'q1_gewinnt');
      expect(
        gegenbeispiel(b, 'q1_gewinnt').last,
        'S0 loslassen (S1 und S2 sind noch gedrückt) → Q2 zieht zuerst an, '
        'M1 läuft links',
      );
      final ablauf = zeile(b, 'q1_gewinnt')['ablauf'] as List;
      expect(ablauf.last, hasLength(3));
      expect(ablauf.take(ablauf.length - 1), everyElement(hasLength(2)));
    });

    test(
      'mehrere Schütze ohne Zeit umgeschaltet: Teilpunkte statt Schwingen',
      () {
        final aufgabe = beispielAufgabe('stern-dreieck');
        final plan = _sternDreieckOhneZeit();
        final b = kern.bericht(aufgabe, plan);
        expect(b['schwingt'], isFalse);
        expect((b['punkte'], b['hoechstpunkte']), (7, 29));
        for (final id in verletzt(b)) {
          pruefeGegenbeispiel(kern, aufgabe, plan, b, id);
        }
      },
    );

    test('drei, die sich sperren, erfüllen „nie zwei“ bei jedem Endstand', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz', 'Q3': 'schuetz'},
        {
          'nie_zwei': (
            'immer',
            'nicht (Q1 und Q2) und nicht (Q1 und Q3) und nicht (Q2 und Q3)',
          ),
          'eines': ('immer', 'S1 -> Q1 oder Q2 oder Q3'),
          'drittes': ('erreichbar', 'Q3'),
        },
      );
      final b = kern.bericht(
        aufgabe,
        gegenseitigGesperrt(['Q1', 'Q2', 'Q3']).plan,
      );
      expect(b['punkte'], 3);
    });

    test('halten sich nach dem Gleichstand beide, ist „nie beide“ verletzt', () {
      for (final (s, art, x, y) in [
        (abfallverzoegertGesperrt(), 'zeitrelais_abfall', 'K1', 'K2'),
        (selbsthaltungUmgehtSperre(), 'schuetz', 'Q1', 'Q2'),
      ]) {
        final aufgabe = _aufgabe(
          {'S1': 'schalter', x: art, y: art},
          {
            'nie_beide': ('immer', 'nicht ($x und $y)'),
            'eines': ('erreichbar', x),
          },
        );
        final b = kern.bericht(aufgabe, s.plan);
        expect(b['punkte'], 1);
        // Schon das Einschalten hat den Wettlauf: S1 steht dabei auf Ein.
        final z = zeile(b, 'nie_beide');
        expect(z['ablauf'], isEmpty);
        expect(z['start_endstand'], 3);
        expect(gegenbeispiel(b, 'nie_beide'), [
          'Einschalten (S1 ist eingeschaltet) → $x und $y ziehen gleichzeitig an',
        ]);
        pruefeGegenbeispiel(kern, aufgabe, s.plan, b, 'nie_beide');
      }
    });

    test('ein Relais über seinen Öffner neben einem Wettlauf: 0 Punkte', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K9': 'schuetz', 'Q1': 'schuetz', 'Q2': 'schuetz'},
        {'nie_beide': ('immer', 'nicht (Q1 und Q2)')},
      );
      final b = kern.bericht(
        aufgabe,
        gegenseitigGesperrt(['Q1', 'Q2'], summer: true).plan,
      );
      expect(b['schwingt'], isTrue);
      expect(b['punkte'], 0);
      expect(zeile(b, 'stabil')['schwingend'], ['K9']);
    });

    test('endet jeder Kreis, sobald ein anstehendes Relais schaltet, gibt es '
        'Punkte', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K1': 'schuetz', 'K2': 'schuetz'},
        {'k2': ('immer', 'S1 -> K2'), 'k1': ('erreichbar', 'K1')},
      );
      final b = kern.bericht(aufgabe, k2BeendetDenKreis().plan);
      expect(b['schwingt'], isFalse);
      expect(b['punkte'], 2);
    });

    test('ohne Wettlauf bleibt das Ergebnis eindeutig', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K1': 'schuetz', 'K2': 'schuetz'},
        {'beide': ('immer', 'S1 -> K1 und K2')},
      );
      final b = kern.bericht(aufgabe, oeffnerUeberbrueckt().plan);
      expect(b['punkte'], 1);
    });

    test('ein Betriebsmittel ohne Kennzeichen heißt nach seinem Platz im Plan, '
        'gleich welche Kennung es hat', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K5': 'schuetz', 'K6': 'schuetz'},
        {'k5': ('immer', 'S1 -> K5'), 'k6': ('immer', 'S1 -> K6')},
      );
      // K5 und K6 sperren sich; zwei namenlose Spulen verlieren ihren Grund,
      // sobald K5 anzieht.
      List<Object?> bericht(String erste, String zweite) {
        final s = Relaisschaltung(['K5 = S1 & !K6', 'K6 = S1 & !K5']).skizze
          ..bauteil('W', 'schalter_s', 'S1')
          ..bauteil('O1', 'oeffner', 'K5')
          ..bauteil(erste, 'spule')
          ..bauteil('O2', 'oeffner', 'K5')
          ..bauteil(zweite, 'spule')
          ..kette(['L1', 'W.o'])
          ..kette(['W.u', 'O1.o'])
          ..kette(['O1.u', '$erste.o'])
          ..kette(['$erste.u', 'N'])
          ..kette(['W.u', 'O2.o'])
          ..kette(['O2.u', '$zweite.o'])
          ..kette(['$zweite.u', 'N']);
        final l = kern.einschalten(kern.uebersetze(null, s.plan))..kippe('S1');
        return [
          for (final z
              in (kern.bericht(aufgabe, s.plan)['ergebnisse'] as List)
                  .cast<Map>())
            [z['id'], z['erfuellt'], z['start_endstand'], z['gegenbeispiel']],
          for (final u in (l.letztes['wettlauf'] as List).cast<Map>())
            u['name'],
        ];
      }

      final vorn = bericht('AA', 'ZZ');
      expect(vorn, bericht('ZZ', 'AA'));
      expect('$vorn', contains('Schütz in Strompfad'));
      expect('$vorn', isNot(contains('AA')));
    });

    test('ein Impuls, der vor dem anderen endet, fällt wieder ab', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K1': 'schuetz', 'K3': 'schuetz'},
        {'kein_k3': ('immer', 'nicht K3')},
      );
      final plan = Relaisschaltung([
        'K1 = S1',
        'K2 = S1 & !K1',
        'K3 = S1 & (K2 | K3)',
      ]).plan;
      final b = kern.bericht(aufgabe, plan);
      expect(gegenbeispiel(b, 'kein_k3'), [
        'Einschalten (S1 ist eingeschaltet) → K2 zieht zuerst an, K2 fällt '
            'wieder ab, K1 angezogen, K3 angezogen',
      ]);
      pruefeGegenbeispiel(kern, aufgabe, plan, b, 'kein_k3');
    });

    test('was erst mehrere gemeinsam bewirken, steht im Gegenbeispiel in der '
        'Reihenfolge des Schaltens', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K3': 'schuetz'},
        {'k3': ('immer', 'S1 -> K3')},
      );
      final b = kern.bericht(aufgabe, erstBeideNehmenDenGrund.plan);
      expect(b['punkte'], 0);
      expect(gegenbeispiel(b, 'k3'), [
        'Einschalten (S1 ist eingeschaltet) → K1 zieht zuerst an, K2 zieht als '
            'Nächstes an',
      ]);
    });

    test('ein Gegenbeispiel nennt den Gleichstand nur, wenn es ihn braucht', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K1': 'schuetz', 'K2': 'schuetz'},
        {'nie_beide': ('immer', 'nicht (K1 und K2)')},
      );
      final plan = Relaisschaltung(['K1 = S1', 'K2 = S1 & (!K1 | K2)']).plan;
      final b = kern.bericht(aufgabe, plan);
      expect(gegenbeispiel(b, 'nie_beide'), [
        'Einschalten (S1 ist eingeschaltet) → K2 zieht zuerst an, K1 angezogen',
      ]);
      pruefeGegenbeispiel(kern, aufgabe, plan, b, 'nie_beide');
    });

    test('ein Kurzschluss in der Überlappung steht vor dem, was danach '
        'geschieht', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz', 'K3': 'schuetz'},
        {'kein_ks': ('immer', 'nicht kurzschluss')},
      );
      final plan = ueberlappungImWettlauf().plan;
      final b = kern.bericht(aufgabe, plan);
      expect(
        gegenbeispiel(b, 'kein_ks').last,
        'S1 einschalten → Q1 zieht zuerst an, Kurzschluss, K3 fällt ab',
      );
      pruefeGegenbeispiel(kern, aufgabe, plan, b, 'kein_ks');
    });

    test('fehlt der Rückmeldung Platz, bleibt der letzte Schritt', () {
      final aufgabe = kopie(beispielAufgabe('wendeschuetz'));
      aufgabe['anzeige'] = {'feedback': true};
      for (final a in (aufgabe['anforderungen'] as List).cast<Map>()) {
        if (const {
          'richtung',
          'verriegelt',
          'kein_kurzschluss',
        }.contains(a['id'])) {
          a['text'] =
              '${a['text']}, und zwar ${'in jeder Lage der Anlage ' * 10}';
        }
      }
      final plan = _wendeschuetzOhneTasterOeffner();
      final b = kern.bericht(aufgabe, plan);
      final text = kern.rufe('PlanPruef.auswertungText', [
        aufgabe,
        b,
        kern.rufe('PlanPruef.fingerabdruck', [plan]),
        4711,
        815,
      ]) as String;
      expect(text, contains('Gegenbeispiel zu'));
      expect(text, matches(RegExp(r'\(\d+ weiterer? Schritte?\)')));
      expect(text, contains(gegenbeispiel(b, 'richtung').last));
    });

    test('andere Reihenfolge und Kennungen: derselbe Bericht', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz', 'Q3': 'schuetz'},
        {
          'q1': ('immer', 'S1 -> Q1'),
          'q3': ('immer', 'S1 -> Q3'),
          'nie_zwei': ('immer', 'nicht (Q1 und Q2)'),
        },
      );
      Map<String, Object?> bericht(Map<String, Object?> plan) {
        final b = kopie(kern.bericht(aufgabe, plan));
        // Die Kennungen der Bauteile sind neu vergeben.
        for (final q in (b['quellen'] as List).cast<Map>()) {
          q.remove('bauteil');
        }
        return b;
      }

      final plan = gegenseitigGesperrt(['Q1', 'Q2', 'Q3']).plan;
      final erwartet = bericht(plan);
      expect(verletzt(erwartet), {'q1', 'q3'});
      for (final variante in [0, 1]) {
        expect(bericht(gemischt(plan, variante)), erwartet);
      }
    });
  });

  group('Bericht in Dart', () {
    PlanErgebnis ergebnis(Map<String, Object?> bericht, String id) =>
        PlanBericht.ausJson(JsonObjekt.von(bericht, 'Bericht')).ergebnisse
            .singleWhere((e) => e.id == id);

    test('der Schritt mit dem Wettlauf trägt die Nummer des Endstands', () {
      final b = kern.bericht(
        beispielAufgabe('wendeschuetz'),
        _wendeschuetzOhneTasterOeffner(),
      );
      final e = ergebnis(b, 'verriegelt');
      expect(e.startEndstand, isNull);
      expect(e.ablauf!.last.endstand, isNotNull);
      expect(e.ablauf!.first.endstand, isNull);
    });

    test('ein Wettlauf beim Einschalten steht am Start', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz'},
        {'q1': ('immer', 'S1 -> Q1')},
      );
      final b = kern.bericht(aufgabe, gegenseitigGesperrt(['Q1', 'Q2']).plan);
      expect(ergebnis(b, 'q1').startEndstand, 2);
      expect(ergebnis(b, 'q1').ablauf, isEmpty);
    });

    test('ein Schritt mit zu wenigen oder zu vielen Zahlen ist ein Fehler', () {
      for (final zahlen in [
        [1],
        [1, 1, 1, 1],
      ]) {
        expect(
          () => PlanSchritt.ausZahlen(zahlen),
          throwsA(isA<FormatFehler>()),
        );
      }
    });
  });

  group('Vergleich zweier Pläne', () {
    final aufgabe = _aufgabe(
      {'S1': 'schalter', 'S2': 'taster', 'P1': 'leuchte', 'P2': 'leuchte'},
      {'an': ('erreichbar', 'P1')},
    );

    /// H1 und H2, die die Aufgabe nicht nennt, sperren sich. P1 zeigt [p1],
    /// solange S2 gedrückt ist, P2 zeigt [p2], solange nicht: nie beides
    /// zugleich.
    Map<String, Object?> versteckt(String p1, String p2) {
      final s = gegenseitigGesperrt(['H1', 'H2']);
      for (final (typ, p, h) in [
        ('taster_s', 'P1', p1),
        ('taster_oe', 'P2', p2),
      ]) {
        s
          ..bauteil('W$p', typ, 'S2')
          ..bauteil('K$p', 'schliesser', h)
          ..bauteil('L$p', 'leuchte', p)
          ..kette(['L1', 'W$p.o'])
          ..kette(['W$p.u', 'K$p.o'])
          ..kette(['K$p.u', 'L$p.o'])
          ..kette(['L$p.u', 'N']);
      }
      return s.plan;
    }

    Map<String, Object?> vergleiche(Object? a, Object? b, [Object? andere]) =>
        (kern.rufe('PlanPruef.vergleiche', [andere ?? aufgabe, a, b]) as Map)
            .cast();

    test('dieselben Endstände sind gleich, auch vertauscht benannt', () {
      final plan = versteckt('H1', 'H1');
      expect(vergleiche(plan, plan)['ergebnis'], 'gleich');
      expect(vergleiche(plan, versteckt('H2', 'H2'))['ergebnis'], 'gleich');
    });

    test('derselbe erste Schritt, aber andere Folgen: verschieden', () {
      final r = vergleiche(versteckt('H1', 'H1'), versteckt('H1', 'H2'));
      expect(r['ergebnis'], 'verschieden');
      expect((r['folge'] as List).join(' | '), contains('dabei: '));
      expect(r['unterschiede'], isNotEmpty);
    });

    test('ein Endstand mehr ist ein Unterschied, in beiden Richtungen', () {
      final schuetze = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz'},
        {'an': ('erreichbar', 'Q1')},
      );
      final offen = gegenseitigGesperrt(['Q1', 'Q2']).plan;
      final beide = selbsthaltungUmgehtSperre().plan;
      final r = vergleiche(offen, beide, schuetze);
      expect(r['ergebnis'], 'verschieden');
      expect(r['alt'], contains('je nachdem, was zuerst schaltet'));
      expect(r['neu'], contains('Q1 angezogen, Q2 angezogen'));
      expect(vergleiche(beide, offen, schuetze)['ergebnis'], 'verschieden');
    });

    test('ein Beispiel gegen den Plan mit Wettlauf', () {
      final a = beispielAufgabe('wendeschuetz');
      final r = vergleiche(
        a['musterloesung'],
        _wendeschuetzOhneTasterOeffner(),
        a,
      );
      expect(r['ergebnis'], 'verschieden');
    });
  });
}
