import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_editor_zugriff.dart';
import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

/// Die Drähte des kleinen Plans: S1 an I1, S2 an I2, die Leuchte P1 hinter Q1.
const _ketten = [
  ['L1', 'K.l1'],
  ['K.n', 'N'],
  ['L1', 'S1.o'],
  ['S1.u', 'K.i1'],
  ['L1', 'S2.o'],
  ['S2.u', 'K.i2'],
  ['L1', 'K.q11'],
  ['K.q12', 'P1.o'],
  ['P1.u', 'N'],
];

/// Der kleine Plan mit dem Programm [bloecke], dazu die Bauteile [weitere]
/// (Kennung, Typ, Kennzeichen).
Map<String, Object?> _klein(
  List<Map<String, Object?>> bloecke, {
  List<List<String>> ketten = _ketten,
  List<(String, String, String)> weitere = const [],
}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('S1', 'taster_s', 'S1')
    ..bauteil('S2', 'taster_s', 'S2')
    ..bauteil('P1', 'leuchte', 'P1');
  for (final (id, typ, bmk) in weitere) {
    s.bauteil(id, typ, bmk);
  }
  s.bauteil('K', 'logo', 'K1');
  ketten.forEach(s.kette);
  return fertigerPlan(s, bloecke);
}

/// Die Drähte ohne den, der an [klemme] hängt.
List<List<String>> _ohne(String klemme) => [
  for (final k in _ketten)
    if (!k.contains(klemme)) k,
];

/// Q1 ist 1, solange I1 und I2 es sind.
final _und = [
  baustein('B1', 'AND', ['I1', 'I2']),
  baustein('Q1', 'Q', ['B1']),
];

Map<String, Object?> _aufgabe(
  List<Map<String, Object?>> anforderungen, {
  List<Map<String, Object?>> weitere = const [],
}) => {
  'titel': 'Probe',
  'betriebsmittel': [
    {'kennzeichen': 'S1', 'art': 'taster'},
    {'kennzeichen': 'S2', 'art': 'taster'},
    {'kennzeichen': 'P1', 'art': 'leuchte'},
    {'kennzeichen': 'K1', 'art': 'logo'},
    ...weitere,
  ],
  'anforderungen': anforderungen,
};

final _leuchtet = _aufgabe([
  {'id': 'an', 'art': 'erreichbar', 'ausdruck': 'P1', 'punkte': 1},
]);

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Lauf lauf(Map<String, Object?> plan) =>
      kern.einschalten(kern.uebersetze(null, plan));

  group('Verhalten', () {
    test('ohne Versorgung vergisst sie ihren Zustand', () {
      final l = lauf(selbsthaltungMitLogo())..tippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('F1', schutz: true);
      expect(l.angezogen('Q1'), isFalse);
      l.kippe('F1', schutz: true);
      expect(l.angezogen('Q1'), isFalse, reason: 'die Selbsthaltung ist weg');
      l.tippe('S1');
      expect(l.angezogen('Q1'), isTrue);
    });

    test('nennt die Signale im Programm für eine Anzeige', () {
      final plan = selbsthaltungMitLogo();
      Object? werte(Lauf l) =>
          kern.rufe('PlanSim.werteInneres', [_logo(plan), l.anzeige]);
      Map<String, int> signale(int i1, int i2, int b1, int q1) => {
        for (var i = 1; i <= 8; i++) 'I$i': 0,
        for (var i = 2; i <= 4; i++) 'Q$i': 0,
        'I1': i1,
        'I2': i2,
        'B1': b1,
        'B2': q1,
        'Q1': q1,
      };

      final l = lauf(plan);
      expect(werte(l), signale(0, 1, 0, 0));
      l.kippe('S1');
      expect(werte(l), signale(1, 1, 1, 1));
      l.kippe('S1');
      expect(werte(l), signale(0, 1, 1, 1), reason: 'Q1 hält sich selbst');
      l.kippe('S0');
      expect(werte(l), signale(0, 0, 0, 0));
      l.kippe('F1', schutz: true);
      expect(werte(l), isNull, reason: 'ohne Versorgung läuft nichts');
    });

    test('eine Rückführung ohne Merker ist ein Fehler des Plans', () {
      final fehler = kern.uebersetze(
        null,
        _klein([
          baustein('B1', 'OR', ['I1', 'B1']),
          baustein('Q1', 'Q', ['B1']),
        ]),
      )['fehler'];
      expect(fehler, [
        allOf(startsWith('K1 (LOGO! 230RCE): '), contains('Merker')),
      ]);
    });

    for (final (name, inneres) in <(String, Object?)>[
      ('ein Text', 'x'),
      ('ohne Bausteine', {'a': 1}),
      (
        'ein Baustein ohne Typ',
        {
          'bloecke': [
            {'id': 'B1'},
          ],
        },
      ),
    ]) {
      test('nicht lesbares Programm: $name', () {
        final plan = _klein(_und);
        _logo(plan)['inneres'] = inneres;
        expect(kern.uebersetze(null, plan)['fehler'], [
          'K1 (LOGO! 230RCE): Das Programm ist nicht lesbar.',
        ]);
        expect(kern.rufe('PlanPruef.fingerabdruck', [plan]), isA<List>());
      });
    }

    test('ein schwingendes Programm lässt den Plan schwingen', () {
      final b = kern.bericht(
        _leuchtet,
        _klein([
          baustein('M1', 'M', ['M1'], negiert: [1]),
          baustein('Q1', 'Q', ['M1']),
        ]),
      );
      expect(b['schwingt'], isTrue);
      expect(b['punkte'], 0);
      expect(((b['ergebnisse'] as List).first as Map)['schwingend'], ['K1']);
    });
  });

  group('Aufgabe', () {
    for (final ausdruck in ['K1', 'nicht K1 oder P1', 'steigt(K1)']) {
      test('eine Anforderung kann sie nicht nennen: $ausdruck', () {
        final fehler = kern.pruefeAufgabe(
          _aufgabe([
            {'id': 'a', 'art': 'erreichbar', 'ausdruck': ausdruck, 'punkte': 1},
          ]),
        );
        expect(fehler, [
          allOf(
            startsWith('Anforderung a: Unbekannter Name „K1“'),
            endsWith(
              'K1 steht zwar unter „betriebsmittel“, hat aber keinen Zustand, '
              'den eine Anforderung lesen kann: Beschreibe, was die '
              'Betriebsmittel an seinen Klemmen tun sollen (Schütze, Leuchten, '
              'Motoren).',
            ),
          ),
        ]);
      });
    }

    test('sie als Betriebsmittel zu nennen ist kein Fehler', () {
      expect(kern.pruefeAufgabe(_leuchtet), isEmpty);
    });

    test('eine Teillösung hat ein leeres Programm', () {
      final muster = _klein(_und);
      final teile = (kern.rufe('PlanPruef.teilloesungen', [
        {..._leuchtet, 'musterloesung': muster},
      ]) as List).cast<Map>();
      expect([for (final t in teile) t['kennzeichen']], ['P1', 'K1']);
      expect(teile.first.containsKey('ohneInneres'), isFalse);
      final leer = teile.last;
      expect(leer['ohneInneres'], isTrue);
      expect(leer['art'], 'logo');
      expect(leer['bauteile'], ['K']);
      final b = kern.bericht(_leuchtet, leer['schaltung']);
      expect(b['gueltig'], isTrue);
      expect(b['punkte'], 0);
      expect(kern.bericht(_leuchtet, muster)['punkte'], 1);
    });
  });

  group('Formregeln', () {
    test('sie bildet und verbindet keine Strompfade', () {
      final plan = _klein(_und);
      final ohne = {
        ...plan,
        'bauteile': [
          for (final b in (plan['bauteile'] as List).cast<Map>())
            if (b['typ'] != 'logo') b,
        ],
      };
      final zweige = kern.rufe('PlanSim.zweige', [plan]) as List;
      expect(zweige, hasLength(3));
      expect(zweige, kern.rufe('PlanSim.zweige', [ohne]));
    });

    test('ihre Versorgung braucht einen Schutz, ihre Eingänge nicht', () {
      List<Object?> verstoesse(Map<String, Object?> plan) {
        final f = kern.rufe('PlanPruef.formregeln', [_leuchtet, plan]) as Map;
        final regel = (f['regeln'] as Map)['absicherung'] as Map;
        return [
          for (final v in regel['verstoesse'] as List) (v as Map)['text'],
        ];
      }

      final ungeschuetzt = verstoesse(_klein(_und));
      expect(
        ungeschuetzt,
        contains(startsWith('K1, LOGO! 230RCE ist nicht abgesichert: ')),
      );
      final nurVersorgung = _klein(
        _und,
        ketten: [
          ['L1', 'F1.o1'],
          ['F1.u1', 'K.l1'],
          ..._ketten.skip(1),
        ],
        weitere: [('F1', 'ls1', 'F1')],
      );
      expect(verstoesse(nurVersorgung), [startsWith('P1, Leuchte')]);
    });
  });

  group('Fingerabdruck und Vergleich', () {
    List<Map<String, Object?>> programm(int x, {String zweiter = 'I2'}) => [
      {
        ...baustein('B1', 'AND', ['I1', zweiter]),
        'x': x,
        'y': 40,
      },
      baustein('Q1', 'Q', ['B1']),
    ];

    test('zählt die Verbindungen des Programms, nicht seine Lagen', () {
      Object? abdruck(Object? plan) =>
          kern.rufe('PlanPruef.fingerabdruck', [plan]);
      final a = abdruck(_klein(programm(10)));
      expect(abdruck(_klein(programm(200))), a);
      expect(abdruck(_klein(programm(10, zweiter: 'I1'))), isNot(a));
    });

    test('fehlendes und leeres Programm sind dasselbe', () {
      final leer = _klein([]);
      final ohne = _klein([]);
      _logo(ohne).remove('inneres');
      expect(
        kern.rufe('PlanPruef.fingerabdruck', [ohne]),
        kern.rufe('PlanPruef.fingerabdruck', [leer]),
      );
    });

    test(
      'der Strukturschlüssel des Editors folgt derselben Prüfform',
      () async {
        final editor = await PlanEditorZugriff.laden();
        addTearDown(editor.freigeben);
        // Ohne `lade`: Der Schlüssel hängt nur an Bauteilen und Leitungen.
        editor.ausfuehren(
          'function strukturVon(plan) { const m = new PlanModell({});'
          ' m.bauteile = plan.bauteile; m.leitungen = plan.leitungen;'
          ' return m.strukturSchluessel(); }',
        );
        Object? schluessel(Object? plan) => editor.rufe('strukturVon', [plan]);
        final a = schluessel(_klein(programm(10)));
        expect(schluessel(_klein(programm(200))), a);
        expect(schluessel(_klein(programm(10, zweiter: 'I1'))), isNot(a));
      },
    );

    test('vergleiche unterscheidet Programme nach ihrem Verhalten', () {
      Map vergleiche(List<Map<String, Object?>> b) => kern.rufe(
        'PlanPruef.vergleiche',
        [_leuchtet, _klein(_und), _klein(b)],
      ) as Map;
      final gleich = vergleiche([
        baustein('B1', 'NAND', ['I2', 'I1']),
        baustein('Q1', 'Q', ['B1'], negiert: [1]),
      ]);
      expect(gleich['ergebnis'], 'gleich');
      final anders = vergleiche([
        baustein('B1', 'OR', ['I1', 'I2']),
        baustein('Q1', 'Q', ['B1']),
      ]);
      expect(anders['ergebnis'], 'verschieden');
      expect(anders['folge'], ['Einschalten', 'S1 drücken']);
      expect(anders['unterschiede'], ['P1 leuchtet: bisher nein, neu ja']);
    });
  });

  group('Beispiele mit LOGO!', () {
    test('Selbsthaltung: volle Punkte ohne Hinweis', () {
      final b = kern.bericht(
        mitK1(beispielAufgabe('selbsthaltung')),
        selbsthaltungMitLogo(),
      );
      expect([b['punkte'], b['hoechstpunkte'], b['zustaende']], [25, 25, 9]);
      expect(b['hinweise'], isEmpty);
    });

    test('Wendeschaltung mit Verriegelung im Programm und verdrahtet', () {
      final b = kern.bericht(
        mitK1(beispielAufgabe('wendeschuetz')),
        wendeschuetzMitLogo(verdrahtet: true),
      );
      expect([b['punkte'], b['hoechstpunkte'], b['zustaende']], [30, 30, 18]);
      expect(b['hinweise'], isEmpty);
    });

    test('Wendeschaltung mit Verriegelung nur im Programm ist unsicher', () {
      final b = kern.bericht(
        mitK1(beispielAufgabe('wendeschuetz')),
        wendeschuetzMitLogo(verdrahtet: false),
      );
      expect([b['punkte'], b['hoechstpunkte']], [23, 30]);
      expect(verletzt(b), {'richtung', 'verriegelt', 'kein_kurzschluss'});
      expect(b['hinweise'], isEmpty);
      expect(zeile(b, 'verriegelt')['gegenbeispiel'], [
        'Einschalten → alles aus; an K1: I3 = 1, sonst alles 0',
        'S1 drücken → an K1: I1 = 1, K1 schaltet Ausgang Q1 ein, '
            'Q1 zieht an, M1 läuft rechts',
        'S1 loslassen → an K1: I1 = 0; Q1 bleibt 1, Q2 bleibt 0',
        'S2 drücken → Kurzschluss: an K1: I2 = 1, '
            'K1 schaltet Ausgang Q2 ein und Ausgang Q1 aus, F3 löst aus, '
            'Q1 fällt ab, Q2 zieht an, M1 steht',
      ]);
    });
  });

  group('Gegenbeispiel', () {
    List<String> schritte(
      Map<String, Object?> plan,
      String ausdruck, {
      List<Map<String, Object?>> weitere = const [],
    }) {
      final b = kern.bericht(
        _aufgabe([
          {'id': 'a', 'art': 'immer', 'ausdruck': ausdruck, 'punkte': 1},
        ], weitere: weitere),
        plan,
      );
      return (zeile(b, 'a')['gegenbeispiel'] as List).cast();
    }

    test('nennt einen Eingang, auf den kein Ausgang folgt', () {
      expect(schritte(_klein(_und), 'S1 -> P1'), [
        'Einschalten → alles aus; an K1: alles 0',
        'S1 drücken → an K1: I1 = 1; Q1 bleibt 0',
      ]);
    });

    test('nennt den Verlust der Versorgung und ihre Rückkehr', () {
      final plan = _klein(
        [
          baustein('Q1', 'Q', ['I1']),
        ],
        ketten: [
          ['L1', 'S9.o'],
          ['S9.u', 'K.l1'],
          ..._ketten.skip(1),
        ],
        weitere: [('S9', 'schalter_s', 'S9')],
      );
      const s9 = [
        {'kennzeichen': 'S9', 'art': 'schalter'},
      ];
      expect(schritte(plan, 'steigt(S9) -> nicht P1', weitere: s9), [
        'Einschalten → alles aus; K1 ist nicht versorgt',
        'S1 drücken und halten → nichts ändert sich',
        'S9 einschalten (S1 ist noch gedrückt) → '
            'K1 ist jetzt versorgt, an K1: I1 = 1, Q1 = 1, sonst alles 0, '
            'P1 leuchtet',
      ]);
      expect(
        schritte(plan, 'vorher(P1) -> P1 oder nicht S1', weitere: s9).last,
        'S9 ausschalten (S1 ist noch gedrückt) → K1 verliert die Versorgung '
        'und schaltet Q1 aus, P1 erlischt',
      );
    });

    test('ein Schritt bleibt kurz, auch wenn alle Klemmen benutzt sind', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('S1', 'schalter_s', 'S1')
        ..bauteil('S2', 'schalter_s', 'S2')
        ..kette(['L1', 'S1.o'])
        ..kette(['L1', 'S2.o'])
        ..kette(['S1.u', 'K.l1'])
        ..kette(['K.n', 'N']);
      for (var i = 1; i <= 8; i++) {
        s.kette(['S2.u', 'K.i$i']);
      }
      for (var q = 1; q <= 4; q++) {
        s
          ..bauteil('P$q', 'leuchte', 'P$q')
          ..kette(['L1', 'K.q${q}1'])
          ..kette(['K.q${q}2', 'P$q.o'])
          ..kette(['P$q.u', 'N']);
      }
      s.bauteil('K', 'logo', 'K1');
      final plan = fertigerPlan(s, [
        for (var q = 1; q <= 4; q++) ...[
          baustein('B$q', 'AND', ['I$q', 'I${q + 4}']),
          baustein('Q$q', 'Q', ['B$q']),
        ],
      ]);
      final aufgabe = {
        'titel': 'Probe',
        'betriebsmittel': [
          {'kennzeichen': 'S1', 'art': 'schalter'},
          {'kennzeichen': 'S2', 'art': 'schalter'},
          for (var q = 1; q <= 4; q++) {'kennzeichen': 'P$q', 'art': 'leuchte'},
        ],
        'anforderungen': [
          for (final (id, a) in [
            ('ein', 'steigt(S1) und vorher(S2) -> nicht P1'),
            ('ein2', 'steigt(S2) und vorher(S1) -> nicht P1'),
            ('aus', 'vorher(P1) -> P1'),
            ('start', 'nicht P1'),
          ])
            {'id': id, 'art': 'immer', 'ausdruck': a, 'punkte': 1},
        ],
      };
      final b = kern.bericht(aufgabe, plan);
      final texte = [
        for (final id in ['ein', 'ein2', 'aus', 'start'])
          ...(zeile(b, id)['gegenbeispiel'] as List).cast<String>(),
      ];
      expect(
        texte,
        contains(
          'S2 einschalten → an K1: I1 = 1, I2 = 1, I3 = 1, I4 = 1, I5 = 1, '
          'I6 = 1, I7 = 1, I8 = 1, K1 schaltet die Ausgänge Q1, Q2, Q3 und '
          'Q4 ein, P1 leuchtet, P2 leuchtet, P3 leuchtet, P4 leuchtet',
        ),
      );
      expect(texte.map((t) => t.length), everyElement(lessThan(240)));
    });
  });

  group('Hinweise', () {
    List<Object?> hinweise(
      Map<String, Object?> plan, {
      Map<String, Object?>? aufgabe,
    }) => kern.bericht(aufgabe ?? _leuchtet, plan)['hinweise'] as List;

    List<Object?> imPlan(Map<String, Object?> plan) =>
        kern.uebersetze(null, plan)['hinweise'] as List;

    test('ein richtiger Plan bekommt keinen', () {
      final b = kern.bericht(_leuchtet, _klein(_und));
      expect([b['punkte'], b['hinweise']], [1, isEmpty]);
    });

    test('leeres Programm: nur das, und es ist der Grund', () {
      final b = kern.bericht(_leuchtet, _klein([]));
      const satz = 'Das Programm von K1 ist leer.';
      expect((b['hinweise'] as List).first, satz);
      expect(imPlan(_klein([])), [satz]);
      expect(zeile(b, 'an')['grund'], satz);
    });

    test('das Programm verwendet einen Eingang ohne Verdrahtung', () {
      expect(imPlan(_klein(_und, ketten: _ohne('K.i2'))), [
        'Das Programm von K1 verwendet I2, an I2 ist nichts angeschlossen.',
      ]);
    });

    test('mehrere gleiche Fälle stehen in einem Satz', () {
      final ketten = [
        for (final k in _ketten)
          if (!k.contains('K.i1') && !k.contains('K.i2')) k,
      ];
      expect(imPlan(_klein(_und, ketten: ketten)), [
        'Das Programm von K1 verwendet I1 und I2, an I1 und I2 ist nichts '
            'angeschlossen.',
      ]);
    });

    test('an einem Eingang hängt etwas, das Programm verwendet ihn nicht', () {
      expect(
        imPlan(
          _klein([
            baustein('Q1', 'Q', ['I1']),
          ]),
        ),
        [
          'An I2 von K1 ist etwas angeschlossen, das Programm verwendet I2 '
              'nicht.',
        ],
      );
    });

    test('Programm und Verdrahtung benutzen verschiedene Ausgänge', () {
      final plan = _klein([
        baustein('B1', 'AND', ['I1', 'I2']),
        baustein('Q2', 'Q', ['B1']),
      ]);
      const ungesteuert =
          'An Q1 von K1 ist etwas angeschlossen, das Programm steuert Q1 '
          'nicht an.';
      expect(imPlan(plan), [
        ungesteuert,
        'Das Programm von K1 steuert Q2 an, an Q2 ist nichts angeschlossen.',
      ]);
      expect(zeile(kern.bericht(_leuchtet, plan), 'an')['grund'], ungesteuert);
    });

    test('nur eine Klemme eines Ausgangs ist angeschlossen', () {
      expect(imPlan(_klein(_und, ketten: _ohne('K.q11'))), [
        'Das Programm von K1 steuert Q1 an, an Q1 ist nur eine der beiden '
            'Klemmen angeschlossen.',
      ]);
    });

    test('ein Ausgang, der nie 1 wird, ist Hinweis und Grund', () {
      final b = kern.bericht(
        _leuchtet,
        _klein([
          baustein('B1', 'AND', ['I1', 'I2', 'I1'], negiert: [3]),
          baustein('Q1', 'Q', ['B1']),
        ]),
      );
      const satz = 'Ausgang Q1 von K1 ist in keinem Zustand 1.';
      expect((b['hinweise'] as List).first, satz);
      expect(zeile(b, 'an')['grund'], satz);
    });

    test('ein Eingang, der sich nie ändert', () {
      final direkt = [
        for (final k in _ketten)
          if (!k.contains('S2.o') && !k.contains('S2.u')) k,
        ['L1', 'K.i2'],
      ];
      final plan = _klein(_und, ketten: direkt);
      expect(hinweise(plan), ['Eingang I2 von K1 ist immer 1.']);
      expect(imPlan(plan), isEmpty, reason: 'das sagt erst die Suche');
    });

    test('ohne Versorgung steht nur sie da', () {
      final b = kern.bericht(_leuchtet, _klein(_und, ketten: _ohne('K.n')));
      const satz =
          'K1 ist in keinem Zustand versorgt: Nötig sind ein Außenleiter und '
          'der Neutralleiter an den Versorgungsklemmen.';
      expect((b['hinweise'] as List).where((h) => '$h'.contains('K1')), [satz]);
      expect(zeile(b, 'an')['grund'], satz);
    });

    test('ein Schutzorgan, das die Suche nicht auslöst, widerlegt „immer“', () {
      Map<String, Object?> plan(List<int> negiert) => _klein(
        [
          baustein('B1', 'AND', ['I1', 'I2', 'I3'], negiert: negiert),
          baustein('Q1', 'Q', ['B1']),
        ],
        ketten: [
          ..._ketten,
          ['L1', 'H.o'],
          ['H.u', 'K.i3'],
        ],
        weitere: [('F2', 'motorschutzrelais', 'F2'), ('H', 'oeffner', 'F2')],
      );
      bool nie(Object? h) => '$h'.contains('immer') || '$h'.contains('keinem');
      expect(hinweise(plan([])).where(nie), isEmpty);
      // Die Leuchte leuchtet erst, wenn F2 auslöst.
      expect(hinweise(plan([3])).where(nie), isEmpty);
    });

    test('nur ein Ausgang, ohne den es nicht geht, ist ein Grund', () {
      // P1 hängt an Q1 und Q2; keiner von beiden allein erklärt es.
      final plan = _klein(
        [
          baustein('B1', 'AND', ['I1', 'I2', 'I1'], negiert: [3]),
          baustein('Q1', 'Q', ['B1']),
          baustein('Q2', 'Q', ['B1']),
        ],
        ketten: [
          ..._ketten,
          ['L1', 'K.q21'],
          ['K.q22', 'P1.o'],
        ],
      );
      final b = kern.bericht(_leuchtet, plan);
      expect(
        b['hinweise'],
        containsAll([
          'Ausgang Q1 von K1 ist in keinem Zustand 1.',
          'Ausgang Q2 von K1 ist in keinem Zustand 1.',
        ]),
      );
      expect(zeile(b, 'an').containsKey('grund'), isFalse);
    });

    test('der Grund reicht über Schütze bis zum Motor', () {
      final b = kern.bericht(
        mitK1(beispielAufgabe('selbsthaltung')),
        selbsthaltungMitLogo([
          baustein('B1', 'AND', ['I1', 'I2'], negiert: [1]),
          baustein('B2', 'AND', ['B1', 'I1']),
          baustein('Q1', 'Q', ['B2']),
        ]),
      );
      expect(
        zeile(b, 'laeuft')['grund'],
        'M1 bekommt in keinem Zustand Spannung. '
        'Ausgang Q1 von K1 ist in keinem Zustand 1.',
      );
      final text = kern.rufe('PlanPruef.auswertungText', [
        {
          'anzeige': {'feedback': true},
        },
        b,
        [2, 0, 0, 0, 0],
        1,
        1,
      ]);
      expect(text, contains('Ausgang Q1 von K1 ist in keinem Zustand 1.'));
    });
  });
}

/// Die LOGO! im Plan.
Map<String, Object?> _logo(Map<String, Object?> plan) =>
    (plan['bauteile'] as List).cast<Map<String, Object?>>().singleWhere(
      (b) => b['typ'] == 'logo',
    );
