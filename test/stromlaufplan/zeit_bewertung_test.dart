import 'dart:convert';

import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_bloecke.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bewertung.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

/// Bewertung von Plänen mit Zeitrelais und Zeitbausteinen: `immer` in jeder
/// Reihenfolge der Abläufe, `zeitablauf` mit den wirklichen Zeiten
/// (docs/adr/0029). Der Ablauf beginnt am Montag, dem 02.03.2026, um 07:59:50.
const _beginn = '2026-03-02T07:59:50';

/// Ein Relais: Kennzeichen, das Ende, von dem die Spule Spannung bekommt, und
/// die Zeit in Sekunden (null: keine).
typedef _Relais = (String, String, num?);

/// Schalter S1 an I1 von K9, dazu je Relais ein anzugverzögertes Zeitrelais,
/// die Leuchten P1 bis P3 und die LOGO! mit [programm] (null: keine).
/// [oeffner] nennt Öffner `(Kennung, Kennzeichen)`.
Map<String, Object?> _plan(
  List<Map<String, Object?>>? programm, {
  List<_Relais> relais = const [],
  List<(String, String)> schliesser = const [],
  List<(String, String)> oeffner = const [],
  List<List<String>> draehte = const [],
}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('S1', 'schalter_s', 'S1')
    ..bauteil('F1', 'ls1', 'F1')
    ..kette(['L1', 'S1.o'])
    ..kette(['L1', 'F1.o1']);
  for (final (i, (bmk, von, _)) in relais.indexed) {
    s
      ..bauteil('A${i + 1}', 'spule_anzug', bmk)
      ..kette([von, 'A${i + 1}.o'])
      ..kette(['A${i + 1}.u', 'N']);
  }
  for (final (id, bmk) in schliesser) {
    s.bauteil(id, 'schliesser_anzug', bmk);
  }
  for (final (id, bmk) in oeffner) {
    s.bauteil(id, 'oeffner_anzug', bmk);
  }
  for (var i = 1; i <= 3; i++) {
    s
      ..bauteil('P$i', 'leuchte', 'P$i')
      ..kette(['P$i.u', 'N']);
  }
  if (programm != null) {
    s
      ..bauteil('K', 'logo', 'K9')
      ..kette(['F1.u1', 'K.l1'])
      ..kette(['K.n', 'N'])
      ..kette(['S1.u', 'K.i1'])
      ..kette(['L1', 'K.q11'])
      ..kette(['L1', 'K.q21']);
  }
  draehte.forEach(s.kette);
  final plan = s.plan;
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    if (b['id'] == 'K') b['inneres'] = {'bloecke': programm};
    final nummer = RegExp(r'^A(\d)$').firstMatch(b['id'] as String);
    final zeit = nummer == null ? null : relais[int.parse(nummer[1]!) - 1].$3;
    if (zeit != null) b['zeit'] = zeit;
  }
  return plan;
}

Map<String, Object?> _zeit(
  String id,
  String typ,
  Map<String, Object?> par, [
  List<String> ein = const [],
]) => {'id': id, 'typ': typ, 'ein': ein, 'par': par};

/// Q1 folgt I1 um [th] ms später.
List<Map<String, Object?>> _verzoegert(int th) => [
  _zeit('B1', 'EAV', {'th': th, 'tl': 0}, ['I1']),
  baustein('Q1', 'Q', ['B1']),
];

List<Map<String, Object?>> _woche({bool impuls = false}) => [
  _zeit('U1', 'WOCHE', {
    'nocken': [
      {
        'tage': [1, 2, 3, 4, 5, 6, 7],
        'ein': '08:00',
        'aus': '09:00',
      },
      null,
      null,
    ],
    'impuls': impuls,
  }),
  baustein('Q1', 'Q', ['U1']),
];

/// K1 (nach [relaisZeit] s) schaltet P1, die LOGO! (nach [logoMs] ms) P2.
Map<String, Object?> _beide({num relaisZeit = 3, int logoMs = 5000}) => _plan(
  _verzoegert(logoMs),
  relais: [('K1', 'S1.u', relaisZeit)],
  schliesser: [('R1', 'K1')],
  draehte: [
    ['L1', 'R1.o'],
    ['R1.u', 'P1.o'],
    ['K.q12', 'P2.o'],
  ],
);

/// Zwei Zeitrelais mit gleicher Zeit, die sich über ihre Öffner verriegeln.
Map<String, Object?> _wettlauf() => _plan(
  null,
  relais: [('K1', 'V1.u', 3), ('K2', 'V2.u', 3)],
  schliesser: [('R1', 'K1'), ('R2', 'K2')],
  oeffner: [('V1', 'K2'), ('V2', 'K1')],
  draehte: [
    ['S1.u', 'V1.o'],
    ['S1.u', 'V2.o'],
    ['L1', 'R1.o'],
    ['R1.u', 'P1.o'],
    ['L1', 'R2.o'],
    ['R2.u', 'P2.o'],
  ],
);

Map<String, Object?> _immer(String id, String ausdruck, {int punkte = 1}) => {
  'id': id,
  'art': 'immer',
  'ausdruck': ausdruck,
  'punkte': punkte,
};

Map<String, Object?> _erwartet(
  num von,
  num bis,
  String gilt, {
  bool einmal = false,
}) => {'von': von, 'bis': bis, 'gilt': gilt, if (einmal) 'einmal': true};

/// S1 wird bei 1 s betätigt.
Map<String, Object?> _ablauf(
  String id,
  List<Map<String, Object?>> erwartet, {
  List<Map<String, Object?>>? schritte,
  String? beginn = _beginn,
  int punkte = 1,
}) => {
  'id': id,
  'art': 'zeitablauf',
  'punkte': punkte,
  'beginn': ?beginn,
  'ablauf':
      schritte ??
      [
        {
          'bei': 1,
          'ein': ['S1'],
        },
      ],
  'erwartet': erwartet,
};

Map<String, Object?> _aufgabe(
  List<Map<String, Object?>> anforderungen, {
  bool zeitbausteine = true,
  Map<String, Object?>? muster,
  List<String> relais = const [],
}) => {
  'titel': 'Zeit',
  'aufgabentext': 'Zeit',
  'betriebsmittel': [
    {'kennzeichen': 'S1', 'art': 'schalter'},
    for (final k in relais) {'kennzeichen': k, 'art': 'zeitrelais_anzug'},
    for (var i = 1; i <= 3; i++) {'kennzeichen': 'P$i', 'art': 'leuchte'},
    {'kennzeichen': 'K9', 'art': 'logo'},
  ],
  if (zeitbausteine) 'zeitbausteine': true,
  'anforderungen': anforderungen,
  'ausgangsstellung': {'bauteile': <Object>[], 'leitungen': <Object>[]},
  'musterloesung': ?muster,
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async {
    kern = await PlanKernZugriff.laden();
  });

  Map<String, Object?> bericht(
    Map<String, Object?> aufgabe,
    Map<String, Object?> plan,
  ) {
    final b = kern.bericht(aufgabe, plan);
    expect(b['fehler'], anyOf(isNull, isEmpty), reason: '$b');
    return b;
  }

  List<String> saetze(Map<String, Object?> b, String id) =>
      ((zeile(b, id)['gegenbeispiel'] ?? const []) as List).cast();

  group('Zeitrelais und LOGO! auf einer Zeitbasis', () {
    final nacheinander = _ablauf('z', [
      _erwartet(1, 3.9, 'nicht P1 und nicht P2'),
      _erwartet(4, 5.9, 'P1 und nicht P2'),
      _erwartet(6, 8, 'P1 und P2'),
    ]);
    final gleichzeitig = _ablauf('z', [
      _erwartet(1, 3.9, 'nicht P1 und nicht P2'),
      _erwartet(4, 8, 'P1 und P2'),
    ]);

    test('verschiedene Zeiten: erst das Relais, dann der Baustein', () {
      final aufgabe = _aufgabe([nacheinander], relais: ['K1']);
      expect(verletzt(bericht(aufgabe, _beide())), isEmpty);
      final gleich = bericht(aufgabe, _beide(logoMs: 3000));
      expect(verletzt(gleich), {'z'});
      expect(saetze(gleich, 'z').first, startsWith('Einschalten'));
      expect(
        saetze(gleich, 'z').last,
        'Bei 4 s (Mo 02.03.2026 07:59:54): „P1 und nicht P2“ ist nicht erfüllt',
      );
    });

    test('gleiche Zeiten laufen im selben Zeitpunkt ab', () {
      final aufgabe = _aufgabe([gleichzeitig], relais: ['K1']);
      expect(verletzt(bericht(aufgabe, _beide(logoMs: 3000))), isEmpty);
      expect(verletzt(bericht(aufgabe, _beide())), {'z'});
    });

    test('richtig nur wegen 3 s vor 5 s: zeitablauf ja, immer nein', () {
      final aufgabe = _aufgabe(
        [nacheinander, _immer('i', 'P2 -> P1')],
        relais: ['K1'],
      );
      final b = bericht(aufgabe, _beide());
      expect(verletzt(b), {'i'});
      expect(
        saetze(b, 'i'),
        contains(startsWith('Bei B1 in K9 läuft die Zeit ab')),
      );
    });

    test('ein Ablauf ohne LOGO!, ohne beginn und ohne Datum im Satz', () {
      final aufgabe = _aufgabe(
        [
          _ablauf('z', [_erwartet(4, 5, 'P1')], beginn: null),
          _ablauf('falsch', [_erwartet(3, 5, 'P1')], beginn: null),
        ],
        zeitbausteine: false,
        relais: ['K1'],
      );
      final plan = _plan(
        null,
        relais: [('K1', 'S1.u', 3)],
        schliesser: [('R1', 'K1')],
        draehte: [
          ['L1', 'R1.o'],
          ['R1.u', 'P1.o'],
        ],
      );
      final b = bericht(aufgabe, plan);
      expect(verletzt(b), {'falsch'});
      expect(saetze(b, 'falsch').last, 'Bei 3 s: P1 ist 0, erwartet war 1');
    });
  });

  group('Wettlauf, fehlende Zeit, Zufall', () {
    test('zwei Endstände: jeder muss die Erwartung erfüllen', () {
      final aufgabe = _aufgabe(
        [
          _ablauf('eines', [_erwartet(5, 6, 'P1 oder P2')]),
          _ablauf('nie beide', [_erwartet(5, 6, 'nicht (P1 und P2)')]),
          _ablauf('k1', [_erwartet(5, 6, 'P1')]),
          _ablauf('k2', [_erwartet(5, 6, 'P2')]),
        ],
        zeitbausteine: false,
        relais: ['K1', 'K2'],
      );
      final b = bericht(aufgabe, _wettlauf());
      expect(verletzt(b), {'k1', 'k2'});
      expect(saetze(b, 'k1').last, contains('P1 ist 0, erwartet war 1'));
    });

    test('ein Relais ohne Zeit macht den Ablauf unerfüllt, mit Satz', () {
      final aufgabe = _aufgabe(
        [
          _ablauf('z', [_erwartet(5, 6, 'P1')]),
        ],
        relais: ['K1'],
      );
      final b = bericht(aufgabe, _plan(null, relais: [('K1', 'S1.u', null)]));
      expect(verletzt(b), {'z'});
      expect(
        saetze(b, 'z').last,
        'Für K1 nennen weder Plan noch Aufgabe eine Zeit.',
      );
    });

    test('Zufall: zeitablauf unerfüllt, immer rechnet ihn', () {
      final aufgabe = _aufgabe([
        _ablauf('z', [_erwartet(50, 60, 'P1')]),
        _immer('i', 'nicht P2'),
      ]);
      final plan = _plan(
        [
          _zeit('B1', 'ZUFALL', {'th': 2000, 'tl': 2000}, ['I1']),
          baustein('Q1', 'Q', ['B1']),
        ],
        draehte: [
          ['K.q12', 'P1.o'],
        ],
      );
      final b = bericht(aufgabe, plan);
      expect(verletzt(b), {'z'});
      expect(
        saetze(b, 'z').last,
        startsWith('Das Programm zieht eine Zufallszeit'),
      );
    });
  });

  group('Schaltuhr', () {
    Map<String, Object?> uhrPlan({bool impuls = false}) => _plan(
      _woche(impuls: impuls),
      draehte: [
        ['K.q12', 'P1.o'],
      ],
    );

    for (final impuls in [false, true]) {
      test('immer sieht die Schaltuhr, Impuls $impuls', () {
        final aufgabe = _aufgabe([_immer('i', 'nicht P1')]);
        final b = bericht(aufgabe, uhrPlan(impuls: impuls));
        expect(verletzt(b), {'i'});
        final text = saetze(b, 'i').join('\n');
        expect(text, contains('die Schaltuhr in K9'));
      });
    }

    test('zeitablauf nennt Datum und Uhrzeit, auch nach dem Stellen', () {
      final aufgabe = _aufgabe([
        _ablauf('laufen', [_erwartet(5, 15, 'nicht P1')], schritte: []),
        _ablauf(
          'stellen',
          [_erwartet(3, 4, 'nicht P1')],
          schritte: [
            {'bei': 2, 'uhr': '2026-03-03T08:30:00'},
          ],
        ),
      ]);
      final b = bericht(aufgabe, uhrPlan());
      expect(verletzt(b), {'laufen', 'stellen'});
      expect(
        saetze(b, 'laufen').last,
        'Bei 10 s (Mo 02.03.2026 08:00:00): P1 ist 1, erwartet war 0',
      );
      expect(saetze(b, 'stellen').last, contains('Di 03.03.2026'));
    });

    test('der Impuls zählt als Zwischenstand', () {
      final aufgabe = _aufgabe([
        _ablauf('z', [
          _erwartet(10, 11, 'P1', einmal: true),
          _erwartet(11, 12, 'nicht P1'),
        ], schritte: []),
      ]);
      expect(verletzt(bericht(aufgabe, uhrPlan(impuls: true))), isEmpty);
    });
  });

  group('Aufgabe', () {
    List<String> fehler(Map<String, Object?> aufgabe) =>
        kern.pruefeAufgabe(aufgabe);

    test('erreichbar gibt es mit Zeitbausteinen nicht', () {
      final a = {'id': 'e', 'art': 'erreichbar', 'ausdruck': 'P1', 'punkte': 1};
      expect(fehler(_aufgabe([a])).join(), contains('„erreichbar“'));
      expect(
        fehler(_aufgabe([a], zeitbausteine: false)).join(),
        isNot(contains('„erreichbar“')),
      );
    });

    test('beginn ist mit Zeitbausteinen Pflicht', () {
      final a = _ablauf('z', [_erwartet(1, 2, 'P1')], beginn: null);
      expect(fehler(_aufgabe([a])).join(), contains('beginn fehlt'));
      expect(
        fehler(_aufgabe([a], zeitbausteine: false)).join(),
        isNot(contains('beginn')),
      );
    });

    test('ohne zeitbausteine ist ein Programm mit Zeitbausteinen ungültig', () {
      final b = kern.bericht(
        _aufgabe([_immer('i', 'P1 -> S1')], zeitbausteine: false),
        _beide(),
      );
      expect(b['gueltig'], isFalse);
      expect('${b['fehler']}', contains('Zeitbausteine'));
    });
  });

  group('Vergleich und Fingerabdruck', () {
    List<Object?> abdruck(Map<String, Object?> plan) =>
        kern.rufe('PlanPruef.fingerabdruck', [plan]) as List<Object?>;

    /// Derselbe Plan mit Bauteilen, Leitungen und Bausteinen in anderer
    /// Reihenfolge und verschobenen Symbolen.
    Map<String, Object?> umgestellt(
      Map<String, Object?> plan, {
      bool mitBloecken = false,
    }) {
      final neu = kopie<Map<String, dynamic>>(plan);
      neu['bauteile'] = (neu['bauteile'] as List).reversed.toList();
      neu['leitungen'] = (neu['leitungen'] as List).reversed.toList();
      for (final b in neu['bauteile'] as List) {
        final teil = b as Map;
        if (teil['typ'] != 'schiene') teil['y'] = (teil['y'] as int) + 40;
        final inneres = teil['inneres'] as Map?;
        if (inneres != null && mitBloecken) {
          inneres['bloecke'] = (inneres['bloecke'] as List).reversed.toList();
        }
      }
      return neu;
    }

    test(
      'andere Parameter, nicht die Listenfolge, ändern den Fingerabdruck',
      () {
        final umsortiert = kopie<Map<String, dynamic>>(_beide());
        umsortiert['bauteile'] = (umsortiert['bauteile'] as List).reversed
            .toList();
        expect(abdruck(umsortiert), abdruck(_beide()));
        expect(abdruck(_beide(logoMs: 6000)), isNot(abdruck(_beide())));
        expect(abdruck(_beide(relaisZeit: 4)), isNot(abdruck(_beide())));
      },
    );

    test(
      'die Reihenfolge von Bauteilen und Bausteinen ändert keine Punkte',
      () {
        final aufgabe = _aufgabe(
          [
            _ablauf('z', [_erwartet(6, 8, 'P1 und P2')], punkte: 2),
            _immer('i', 'P2 -> P1', punkte: 3),
            _immer('j', 'P1 -> S1', punkte: 4),
          ],
          relais: ['K1'],
        );
        final a = bericht(aufgabe, _beide());
        final b = bericht(aufgabe, umgestellt(_beide(), mitBloecken: true));
        expect(b['punkte'], a['punkte']);
        expect(a['punkte'], 6);
        expect(verletzt(b), verletzt(a));
      },
    );

    test('mit Zeiten sagt der Vergleich nur gleich oder unbestimmt', () {
      final aufgabe = _aufgabe([_immer('i', 'P1 -> S1')], relais: ['K1']);
      Object? vergleich(Map<String, Object?> a, Map<String, Object?> b) =>
          (kern.rufe('PlanPruef.vergleiche', [aufgabe, a, b])
              as Map)['ergebnis'];
      expect(vergleich(_beide(), umgestellt(_beide())), 'gleich');
      expect(vergleich(_beide(), _beide(logoMs: 6000)), 'unbestimmt');
    });
  });

  group('Zeiten, die keine Anforderung bemerkt', () {
    List<String> mutationen(List<Map<String, Object?>> anforderungen) => [
      for (final s in kern.rufe('PlanPruef.zeitmutationen', [
        _aufgabe(anforderungen, muster: _beide(), relais: ['K1']),
      ]) as List)
        '$s',
    ];

    test('knappe Fenster bemerken jede Zeit', () {
      expect(
        mutationen([
          _ablauf('z', [
            _erwartet(1, 3.9, 'nicht P1'),
            _erwartet(4, 5, 'P1'),
            _erwartet(1, 5.9, 'nicht P2'),
            _erwartet(6, 7, 'P2'),
          ]),
        ]),
        isEmpty,
      );
    });

    test('ein weites Fenster nennt Relais und Baustein', () {
      final meldungen = mutationen([
        _ablauf('z', [_erwartet(20, 21, 'P1 und P2')]),
      ]);
      expect(
        meldungen,
        contains('Keine Anforderung bemerkt eine andere Zeit bei K1 (Zeit)'),
      );
      expect(
        meldungen,
        contains(
          'Keine Anforderung bemerkt eine andere Zeit bei B1 in K9 (TH)',
        ),
      );
    });

    test('Aufgaben ohne Zeit bekommen keine neuen Sätze', () {
      expect(
        kern.rufe('PlanPruef.zeitmutationen', [
          _aufgabe(
            [_immer('i', 'P1 -> S1')],
            zeitbausteine: false,
            muster: _beide(),
          ),
        ]),
        isEmpty,
      );
    });

    test('die Aufgabenprüfung nennt sie als Hinweis', () async {
      final dart = PlanBewertung(await JsStromlaufplanPruefkern.laden());
      final aufgabe = _aufgabeDart(
        [
          _ablauf('z', [_erwartet(20, 21, 'P1')]),
        ],
        muster: _normgerecht(),
        betriebsmittel: [
          {'kennzeichen': 'S1', 'art': 'schalter'},
          {'kennzeichen': 'K1', 'art': 'zeitrelais_anzug'},
          {'kennzeichen': 'P1', 'art': 'leuchte', 'anlaufschutz': false},
        ],
        zeitbausteine: false,
      );
      const satz = 'Keine Anforderung bemerkt eine andere Zeit bei K1 (Zeit)';
      final (:maengel, :hinweise) = dart.pruefeMitHinweisen(aufgabe);
      expect(hinweise, contains(satz));
      expect(maengel, isNot(contains(satz)));
      expect(dart.pruefeAufgabe(aufgabe), maengel);
    });
  });

  group('Frage und Element', () {
    late PlanStackQuellen quellen;

    setUpAll(() async => quellen = await PlanStackQuellen.ausWebOrdner());

    const zeitablauf = 'wurzel.ElektroZeitablauf = fabrik(';
    const zeitbausteine = 'wurzel.LogoZeit = ';
    final kalender = RegExp(r'wurzel\.ElektroKalender = ');

    test('tragen die Zeitfelder und nur die nötigen Zeitkerne', () {
      final aufgabe = _aufgabeDart([
        _ablauf('z', [_erwartet(6, 7, 'P2')]),
      ]);
      final code = planEditorCode(quellen, aufgabe, kennung: 1, schluessel: 2);
      final element = PlanElementErzeuger(quellen).erzeuge(aufgabe).html;
      for (final text in [code, element]) {
        expect(text, contains(zeitablauf));
        expect(text, contains(zeitbausteine));
        expect(kalender.allMatches(text), hasLength(1));
      }
      final zurueck = aufgabeAusElement(element).alsJson();
      expect(zurueck, aufgabe.alsJson());
      final gelesen = planEditorAufgabe(aufgabe);
      expect(gelesen['zeitbausteine'], isTrue);
      expect(
        (gelesen['anforderungen'] as List).single,
        allOf(containsPair('beginn', _beginn), contains('erwartet')),
      );
    });

    test('ohne Zeit bleibt der Inhalt ohne Zeitkerne', () {
      final aufgabe = _aufgabeDart([
        _immer('i', 'P1 -> S1'),
      ], zeitbausteine: false);
      final element = PlanElementErzeuger(quellen).erzeuge(aufgabe).html;
      expect(element, isNot(contains(zeitablauf)));
      expect(element, isNot(contains(zeitbausteine)));
      expect(planEditorAufgabe(aufgabe), isNot(contains('zeitbausteine')));
    });
  });
}

/// S1 schaltet hinter F1 das Zeitrelais K1, dessen Schließer P1: normgerecht
/// bezeichnet und so gezeichnet, dass der Editor die Leitungen verlegen kann.
Map<String, Object?> _normgerecht() {
  final s = PlanSkizze()
    ..schiene('L1')
    ..schiene('N')
    ..bauteil('F1', 'ls1', 'F1')
    ..bauteil('S1', 'schalter_s', 'S1')
    ..bauteil('A1', 'spule_anzug', 'K1')
    ..bauteil('R1', 'schliesser_anzug', 'K1')
    ..bauteil('P1', 'leuchte', 'P1')
    ..kette(['L1', 'F1.o1'])
    ..kette(['F1.u1', 'S1.o'])
    ..kette(['S1.u', 'A1.o'])
    ..kette(['A1.u', 'N'])
    ..kette(['F1.u1', 'R1.o'])
    ..kette(['R1.u', 'P1.o'])
    ..kette(['P1.u', 'N']);
  final plan = fertigerPlan(s);
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    if (b['typ'] == 'schalter_s') b['anschluesse'] = {'o': '13', 'u': '14'};
    if (b['typ'] == 'spule_anzug') {
      b['anschluesse'] = {'o': 'A1', 'u': 'A2'};
      b['zeit'] = 3;
    }
    if (b['typ'] == 'schliesser_anzug') {
      b['anschluesse'] = {'o': '17', 'u': '18'};
    }
    if (b['typ'] != 'schiene') {
      b['y'] = switch (b['id']) {
        'F1' => 400,
        'S1' || 'R1' => 600,
        _ => 800,
      };
      b['x'] = switch (b['id']) {
        'F1' || 'S1' || 'A1' => 300,
        _ => 600,
      };
    }
  }
  return plan;
}

Stromlaufplanaufgabe _aufgabeDart(
  List<Map<String, Object?>> anforderungen, {
  bool zeitbausteine = true,
  Map<String, Object?>? muster,
  List<Map<String, Object?>>? betriebsmittel,
}) => Stromlaufplanaufgabe.ausJsonText(
  jsonEncode({
    ..._aufgabe(
      anforderungen,
      zeitbausteine: zeitbausteine,
      muster: muster ?? _beide(),
      relais: ['K1'],
    ),
    'betriebsmittel': ?betriebsmittel,
    'anzeige': {'feedback': true, 'musterloesung': true, 'export': true},
    'beschriftung': {'kennzeichen': 'auswahlliste'},
  }),
);
