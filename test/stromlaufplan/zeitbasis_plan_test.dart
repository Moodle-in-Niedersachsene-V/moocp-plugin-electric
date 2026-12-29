import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_editor_zugriff.dart';
import '../support/plan_kern_zugriff.dart';

/// Zeitrelais und Zeitbausteine der LOGO! auf der einen Zeitbasis der
/// Simulation (ADR 0030): `editor/sim-steuerung.js` mit dem Zeitkern, einer Uhr
/// und einem Takt, die der Test von Hand weiterstellt. Die Simulation beginnt am
/// Montag, dem 02.03.2026, um 07:59:50.
const _beginn = '2026-03-02T07:59:50';

/// Ein Plan mit LOGO!: Schalter S1 an I1, dazu je Relais aus [relais]
/// `(Kennzeichen, Spannung an der Spule, Sekunden)` ein anzugverzögertes
/// Zeitrelais mit Schließer. [draehte] legt die übrigen Wege; `R1` usw. sind die
/// Schließer, `P1` bis `P3` Leuchten.
Map<String, Object?> _plan(
  List<Map<String, Object?>> programm, {
  List<(String, String, num)> relais = const [],
  List<List<String>> draehte = const [],
  List<Map<String, Object?>>? zweitesProgramm,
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
      ..bauteil('R${i + 1}', 'schliesser', bmk)
      ..kette([von, 'A${i + 1}.o'])
      ..kette(['A${i + 1}.u', 'N'])
      ..kette(['L1', 'R${i + 1}.o']);
  }
  for (var i = 1; i <= 3; i++) {
    s
      ..bauteil('P$i', 'leuchte', 'P$i')
      ..kette(['P$i.u', 'N']);
  }
  s
    ..bauteil('K', 'logo', 'K9')
    ..kette(['F1.u1', 'K.l1'])
    ..kette(['K.n', 'N'])
    ..kette(['S1.u', 'K.i1'])
    ..kette(['L1', 'K.q11'])
    ..kette(['L1', 'K.q21']);
  if (zweitesProgramm != null) {
    s
      ..bauteil('M', 'logo', 'K8')
      ..kette(['L1', 'M.l1'])
      ..kette(['M.n', 'N'])
      ..kette(['S1.u', 'M.i1'])
      ..kette(['L1', 'M.q11']);
  }
  draehte.forEach(s.kette);
  final plan = s.plan;
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    if (b['id'] == 'K') b['inneres'] = {'bloecke': programm};
    if (b['id'] == 'M') b['inneres'] = {'bloecke': zweitesProgramm};
    final nummer = RegExp(r'^A(\d)$').firstMatch(b['id'] as String);
    if (nummer != null) b['zeit'] = relais[int.parse(nummer[1]!) - 1].$3;
  }
  return plan;
}

Map<String, Object?> _zeit(
  String id,
  String typ,
  Map<String, Object?> par, [
  List<String> ein = const [],
]) => {'id': id, 'typ': typ, 'ein': ein, 'par': par};

Map<String, Object?> _verzoegerung(int th, {String id = 'B1', String? an}) =>
    _zeit(id, 'EAV', {'th': th, 'tl': 0}, [an ?? 'I1']);

Map<String, Object?> _woche({bool impuls = false}) => _zeit('U1', 'WOCHE', {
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
});

/// Q1 folgt der Verzögerung von I1.
List<Map<String, Object?>> _nurVerzoegerung(int th) => [
  _verzoegerung(th),
  baustein('Q1', 'Q', ['B1']),
];

const _q1AnP1 = [
  ['K.q12', 'P1.o'],
];

void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden(zeitkern: true);
    js.ausfuehren('''
globalThis.uhr = 0;
globalThis.anlage = null;
globalThis.st = null;
globalThis.meldungen = [];
globalThis.kal = function (text) { return ElektroKalender.ausText(text); };
globalThis.neu = function (plan, beginn, keim) {
  uhr = 0; meldungen = [];
  anlage = PlanSim.uebersetze(null, plan);
  if (anlage.fehler.length) throw new Error(anlage.fehler.join(' '));
  st = new SimSteuerung(anlage, {
    jetzt: function () { return uhr; }, takt: null, beginn: kal(beginn), keim: keim,
    beiAenderung: function (art) { meldungen.push(art); },
  });
  return true;
};
globalThis.bm = function (name) {
  return anlage.betriebsmittel.find(function (b) { return b.kennzeichen === name; });
};
globalThis.kippe = function (name) { const b = bm(name); return st.kippe(b.liste, b.platz); };
globalThis.takt = function (ms) { uhr = ms; st.tick(); return true; };
globalThis.stelleAuf = function (ms, text) { uhr = ms; return st.stelleUhr(kal(text)); };
globalThis.eintrag = function (name) {
  return st.anzeige().betriebsmittel.find(function (b) { return b.name === name; });
};
globalThis.relaisRest = function (name) { return st.restzeiten().rest[bm(name).platz]; };
globalThis.innen = function () {
  return st.restzeiten().innen.map(function (e) { return [e.id, e.kennung, e.rest]; });
};
globalThis.kalender = function () { return ElektroKalender.alsText(st.kalender()); };
globalThis.ereignisse = function () {
  return PlanSim.ereignisse(anlage, st.zustand()).map(function (e) { return e.art + ' ' + e.kennzeichen; });
};
globalThis.schluesselMit = function (aenderung) {
  const z = JSON.parse(JSON.stringify(st.zustand()));
  Object.assign(z.umwelt, aenderung);
  return PlanSim.zustandsSchluessel(anlage, z);
};
''');
  });
  tearDownAll(() => js.freigeben());

  void starte(
    Map<String, Object?> plan, {
    String beginn = _beginn,
    int keim = 1,
  }) => js.rufe('neu', [plan, beginn, keim]);
  void kippe(String name) => expect(js.rufe('kippe', [name]), isNull);
  void takt(int ms) => js.rufe('takt', [ms]);
  void stelle(int ms, String uhrzeit) =>
      expect(js.rufe('stelleAuf', [ms, uhrzeit]), isNull);
  bool leuchtet(String name) =>
      (js.rufe('eintrag', [name]) as Map)['leuchtet'] == true;
  bool an(String name) =>
      (js.rufe('eintrag', [name]) as Map)['angezogen'] == true;
  num? rest(String name) => js.rufe('relaisRest', [name]) as num?;
  List<Object?> innen() => js.rufe('innen') as List;

  group('gleiche Frist', () {
    // K1 und die Verzögerung laufen 5 s. Zieht das Relais zuerst an, sieht das
    // Programm I2, solange die Verzögerung noch nicht durch ist, und merkt es
    // sich an Q2.
    Map<String, Object?> wettlauf(int th) => _plan(
      [
        _verzoegerung(th),
        baustein('N1', 'NOT', ['B1']),
        baustein('A', 'AND', ['I2', 'N1']),
        baustein('F', 'RS', ['A']),
        baustein('Q1', 'Q', ['B1']),
        baustein('Q2', 'Q', ['F']),
      ],
      relais: [('K1', 'S1.u', 5)],
      draehte: [
        ['R1.u', 'K.i2'],
        ..._q1AnP1,
        ['K.q22', 'P2.o'],
      ],
    );

    test('zuerst das Relais, dann der Zeitbaustein', () {
      starte(wettlauf(5000));
      kippe('S1');
      expect(js.rufe('ereignisse'), ['zeit K1', 'innen K9']);
      takt(5000);
      expect(leuchtet('P1'), isTrue);
      expect(leuchtet('P2'), isTrue);
    });

    test('ein früherer Zeitbaustein läuft vorher ab', () {
      starte(wettlauf(4990));
      kippe('S1');
      takt(5000);
      expect(leuchtet('P1'), isTrue);
      expect(leuchtet('P2'), isFalse);
    });

    test('eine Bedienung zur selben Zeit kommt danach', () {
      starte(wettlauf(5000));
      kippe('S1');
      js.ausfuehren('uhr = 5000;');
      kippe('S1');
      expect(
        leuchtet('P2'),
        isTrue,
        reason: 'beides lief vor dem Loslassen ab',
      );
    });
  });

  test('4,03 s am Relais und 4030 ms am Baustein sind gleichzeitig', () {
    starte(
      _plan(
        [
          _verzoegerung(4030),
          baustein('N1', 'NOT', ['B1']),
          baustein('A', 'AND', ['I2', 'N1']),
          baustein('F', 'RS', ['A']),
          baustein('Q2', 'Q', ['F']),
        ],
        relais: [('K1', 'S1.u', 4.03)],
        draehte: [
          ['R1.u', 'K.i2'],
          ['K.q22', 'P2.o'],
        ],
      ),
    );
    kippe('S1');
    takt(5000);
    expect(leuchtet('P2'), isTrue);
  });

  group('eine Bedienung hängt nicht vom Takt ab', () {
    // Q2 merkt sich, dass K1 angezogen hat; ohne Zeitbaustein.
    Map<String, Object?> merker() => _plan(
      [
        baustein('F', 'RS', ['I2']),
        baustein('Q2', 'Q', ['F']),
      ],
      relais: [('K1', 'S1.u', 5)],
      draehte: [
        ['R1.u', 'K.i2'],
        ['K.q22', 'P2.o'],
      ],
    );

    for (final (name, aktion) in [
      ('kippe', "kippe('S1');"),
      ('setze', "st.setze(bm('S1').liste, bm('S1').platz, 0);"),
    ]) {
      test('$name nach der Frist: das Relais hat angezogen', () {
        starte(merker());
        kippe('S1');
        takt(4990);
        js.ausfuehren('uhr = 5080; $aktion');
        expect(an('K1'), isFalse);
        expect(leuchtet('P2'), isTrue);
      });
    }

    test('auch vor dem Zurücksetzen läuft das Fällige ab', () {
      starte(merker());
      kippe('S1');
      js.ausfuehren('meldungen = []; uhr = 5080; st.zuruecksetze();');
      expect(js.rufe('(function () { return meldungen; })'), [
        'schritt',
        'schritt',
      ]);
    });
  });

  for (final (relais, verzoegerung) in [(3, 5), (5, 3)]) {
    test('Relais $relais s und Verzögerung $verzoegerung s', () {
      starte(
        _plan(
          _nurVerzoegerung(verzoegerung * 1000),
          relais: [('K1', 'S1.u', relais)],
          draehte: _q1AnP1,
        ),
      );
      kippe('S1');
      expect(rest('K1'), relais);
      expect(innen(), [
        ['K', 'B1', verzoegerung],
      ]);
      takt(2999);
      expect(an('K1'), isFalse);
      expect(leuchtet('P1'), isFalse);
      takt(3000);
      expect(an('K1'), relais == 3);
      expect(leuchtet('P1'), verzoegerung == 3);
      takt(5000);
      expect(an('K1'), isTrue);
      expect(leuchtet('P1'), isTrue);
      expect(innen(), isEmpty);
    });
  }

  group('Kette Relais 2 s, LOGO! 3 s, Relais 4 s', () {
    // K3 hängt an K2 und zeigt an seiner Restzeit, wann K2 angezogen hat.
    Map<String, Object?> kette() => _plan(
      [
        _verzoegerung(3000, an: 'I2'),
        baustein('Q1', 'Q', ['B1']),
      ],
      relais: [('K1', 'S1.u', 2), ('K2', 'K.q12', 4), ('K3', 'R2.u', 100)],
      draehte: [
        ['R1.u', 'K.i2'],
      ],
    );

    test('endet bei genau 9 s', () {
      starte(kette());
      kippe('S1');
      takt(8999);
      expect(an('K2'), isFalse);
      takt(9000);
      expect(an('K2'), isTrue);
    });

    test('auch wenn der einzige Takt bei 20 s kommt', () {
      starte(kette());
      kippe('S1');
      takt(20000);
      expect(an('K2'), isTrue);
      expect(rest('K3'), 89);
    });
  });

  group('Uhr', () {
    /// Q1 folgt der Verzögerung, Q2 der Wochenschaltuhr.
    Map<String, Object?> plan() => _plan(
      [
        _verzoegerung(5000),
        _woche(),
        baustein('Q1', 'Q', ['B1']),
        baustein('Q2', 'Q', ['U1']),
      ],
      relais: [('K1', 'S1.u', 3)],
      draehte: [
        ..._q1AnP1,
        ['K.q22', 'P2.o'],
      ],
    );

    test('sie läuft mit und schaltet die Schaltuhr', () {
      starte(plan());
      expect(js.rufe('kalender'), _beginn);
      takt(9999);
      expect(leuchtet('P2'), isFalse);
      takt(10000);
      expect(js.rufe('kalender'), '2026-03-02T08:00:00');
      expect(leuchtet('P2'), isTrue);
      takt(3610000);
      expect(leuchtet('P2'), isFalse);
    });

    test('vor und zurück stellen lässt laufende Zeiten laufen', () {
      starte(plan());
      kippe('S1');
      stelle(1000, '2026-03-02T08:30:00');
      expect(leuchtet('P2'), isTrue);
      expect(rest('K1'), 2);
      expect(innen(), [
        ['K', 'B1', 4],
      ]);
      stelle(2000, '2026-03-01T12:00:00');
      expect(leuchtet('P2'), isFalse);
      expect(rest('K1'), 1);
      takt(3000);
      expect(an('K1'), isTrue);
      expect(leuchtet('P1'), isFalse);
      takt(5000);
      expect(leuchtet('P1'), isTrue);
      expect(js.rufe('kalender'), '2026-03-01T12:00:03');
    });

    test('„Zurücksetzen“ behält die gestellte Uhr', () {
      starte(plan());
      stelle(1000, '2026-03-02T08:30:00');
      js.ausfuehren('uhr = 3000; st.zuruecksetze();');
      expect(js.rufe('kalender'), '2026-03-02T08:30:02');
      expect(leuchtet('P2'), isTrue);
    });

    test('ohne Versorgung läuft sie weiter, die Zeit beginnt neu', () {
      starte(plan());
      kippe('S1');
      js.ausfuehren('uhr = 1000;');
      kippe('F1');
      expect(innen(), isEmpty);
      expect(leuchtet('P1'), isFalse);
      takt(12000);
      expect(js.rufe('kalender'), '2026-03-02T08:00:02');
      expect(leuchtet('P2'), isFalse, reason: 'ohne Versorgung kein Ausgang');
      kippe('F1');
      expect(leuchtet('P2'), isTrue);
      expect(innen(), [
        ['K', 'B1', 5],
      ]);
      takt(16999);
      expect(leuchtet('P1'), isFalse);
      takt(17000);
      expect(leuchtet('P1'), isTrue);
    });

    test('außerhalb 2000 bis 2099 lässt sie sich nicht stellen', () {
      starte(plan());
      final r = js.rufe('(function () { return st.stelleUhr(-1); })') as Map;
      expect(r['fehler'], isA<String>());
      expect(js.rufe('kalender'), _beginn);
    });

    test('jeder Takt meldet, damit die Anzeige der Uhr weiterläuft', () {
      starte(plan());
      takt(1000);
      expect(js.rufe('(function () { return meldungen; })'), ['takt']);
    });
  });

  group('Impuls', () {
    // Q1 merkt sich den Impuls, K1 hängt an Q2, das während des Impulses 0 ist.
    Map<String, Object?> plan() => _plan(
      [
        _woche(impuls: true),
        baustein('F', 'RS', ['U1']),
        baustein('N1', 'NOT', ['U1']),
        baustein('Q1', 'Q', ['F']),
        baustein('Q2', 'Q', ['N1']),
      ],
      relais: [('K1', 'K.q22', 30)],
      draehte: _q1AnP1,
    );

    test('durch laufende Zeit erreicht', () {
      starte(plan());
      expect(rest('K1'), 30);
      takt(10000);
      expect(leuchtet('P1'), isTrue);
      expect(rest('K1'), 30, reason: 'der Impuls hat die Zeit abgebrochen');
    });

    test('genau eingestellt', () {
      starte(plan());
      stelle(1000, '2026-03-02T08:00:00');
      expect(leuchtet('P1'), isTrue);
      expect(rest('K1'), 30);
    });

    test('beim Start genau auf der Einschaltzeit', () {
      starte(plan(), beginn: '2026-03-02T08:00:00');
      expect(leuchtet('P1'), isTrue);
    });

    test('eine Bedienung genau zur Einschaltzeit kommt danach', () {
      starte(plan());
      js.ausfuehren('uhr = 10000;');
      kippe('S1');
      expect(leuchtet('P1'), isTrue);
    });

    test('übersprungen', () {
      starte(plan());
      stelle(1000, '2026-03-02T08:00:01');
      expect(leuchtet('P1'), isFalse);
      expect(rest('K1'), 29);
    });
  });

  test('zwei LOGO! laufen auf derselben Zeitbasis', () {
    starte(
      _plan(
        [
          _verzoegerung(5000),
          baustein('Q1', 'Q', ['B1']),
        ],
        zweitesProgramm: [
          _verzoegerung(3000),
          _woche(),
          baustein('A', 'OR', ['B1', 'U1']),
          baustein('Q1', 'Q', ['A']),
        ],
        draehte: [
          ..._q1AnP1,
          ['M.q12', 'P2.o'],
        ],
      ),
    );
    kippe('S1');
    expect(innen(), [
      ['K', 'B1', 5],
      ['M', 'B1', 3],
    ]);
    takt(3000);
    expect(leuchtet('P1'), isFalse);
    expect(leuchtet('P2'), isTrue);
    takt(5000);
    expect(leuchtet('P1'), isTrue);
    stelle(6000, '2026-03-02T08:30:00');
    kippe('S1');
    expect(leuchtet('P1'), isFalse);
    expect(leuchtet('P2'), isTrue, reason: 'die Schaltuhr hält Q1 von K8');
  });

  test('die Schaltuhren zweier LOGO! haben gemeinsame Übergänge', () {
    starte(
      _plan(
        [
          _woche(),
          baustein('Q1', 'Q', ['U1']),
        ],
        zweitesProgramm: [
          _woche(),
          baustein('Q1', 'Q', ['U1']),
        ],
      ),
    );
    final g =
        js.rufe('(function () { return PlanSim.uhrGraph(anlage); })') as Map;
    final an = {
      'K': [1],
      'M': [1],
    };
    final aus = {
      'K': [0],
      'M': [0],
    };
    expect(g['starts'], unorderedEquals([aus, an]));
    final folgen = g['folgen'] as Map;
    expect((folgen['0,0'] as List).map((f) => (f as Map)['werte']), [an]);
    expect((folgen['1,1'] as List).map((f) => (f as Map)['werte']), [aus]);
  });

  group('Zufall und Schlüssel', () {
    Map<String, Object?> zufall() => _plan([
      _zeit('B1', 'ZUFALL', {'th': 600000, 'tl': 0}, ['I1']),
      _woche(),
      baustein('Q1', 'Q', ['B1']),
      baustein('Q2', 'Q', ['U1']),
    ], draehte: _q1AnP1);

    num gezogen(int keim) {
      starte(zufall(), keim: keim);
      kippe('S1');
      return (innen().single as List)[2] as num;
    }

    test('derselbe Keim zieht dieselbe Zeit', () {
      final erste = gezogen(7);
      expect(gezogen(7), erste);
      expect(gezogen(8), isNot(erste));
    });

    test('Zeitpunkt und Keim stehen nicht im Schlüssel, die Uhren schon', () {
      starte(zufall());
      final s = js.rufe('schluesselMit', [<String, Object?>{}]);
      expect(
        js.rufe('schluesselMit', [
          {'zeit': 12345, 'keim': 99},
        ]),
        s,
      );
      expect(
        js.rufe('schluesselMit', [
          {
            'uhr': {
              'K': [1],
            },
          },
        ]),
        isNot(s),
      );
    });
  });
}
