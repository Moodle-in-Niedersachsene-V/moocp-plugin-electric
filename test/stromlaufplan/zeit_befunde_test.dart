import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_editor_zugriff.dart';
import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

/// Bewertung mit Zeit an den Rändern: Impulse in Gegenbeispielen, die Grenze der
/// Ereignisse und das Rechnen in Scheiben, Wettläufe, Kurzschluss und Netze.
const _beginn = '2026-03-02T08:00:00';

const _klebstoff = '''
var Befunde = {
  uhr: 0,
  jetzt: function () { return Befunde.uhr++; },
  scheiben: function (aufgabe, plan, ms) {
    var s = PlanPruef.starteBewertung(aufgabe, plan);
    var n = 1;
    while (!s.laufe(Befunde.jetzt() + ms, Befunde.jetzt)) n++;
    return { scheiben: n, bericht: s.bericht };
  },
  // Die Uhr steht beim ersten Ablesen auf 0, danach auf `dauer`.
  nachDauer: function (aufgabe, plan, dauer) {
    var erst = true, geschrieben = [];
    var a = PlanPruef.auswerter(aufgabe, 1, 2, {
      jetzt: function () { var t = erst ? 0 : dauer; erst = false; return t; }, warte: function () {},
    });
    a.aendere(plan, function (antwort, text) { geschrieben.push(text); });
    return geschrieben.length === 1 && geschrieben[0].indexOf('Noch nicht') < 0;
  },
  // Die Uhr fällt nach der vorläufigen Auswertung aus.
  scheitert: function (aufgabe, plan) {
    var wartend = [], geschrieben = [], fehler = [], kaputt = false;
    var a = PlanPruef.auswerter(aufgabe, 1, 2, {
      budgetMs: 0, warte: function (f) { wartend.push(f); },
      jetzt: function () { if (kaputt) throw new Error('Uhr kaputt'); return Befunde.uhr++; },
    });
    a.aendere(plan, function (antwort, text) { geschrieben.push(text); }, function (f) { fehler.push(f.message); });
    kaputt = true;
    while (wartend.length > 0) wartend.shift()();
    return { geschrieben: geschrieben.length, fehler: fehler };
  },
  auswerter: function (aufgabe, plan, aenderungen, budget) {
    var wartend = [], geschrieben = [];
    var a = PlanPruef.auswerter(aufgabe, 1, 2, {
      budgetMs: budget === undefined ? 3 : budget, stueckMs: 3, jetzt: Befunde.jetzt, warte: function (f) { wartend.push(f); },
    });
    var schreibe = function (antwort, text) { geschrieben.push([antwort, text]); };
    for (var i = 0; i < aenderungen; i++) a.aendere(plan, schreibe);
    var vorlaeufig = geschrieben.length;
    var schritte = 0;
    while (wartend.length > 0) { wartend.shift()(); schritte++; }
    var sofort = null;
    PlanPruef.auswerter(aufgabe, 1, 2).aendere(plan, function (antwort, text) { sofort = [antwort, text]; });
    return { geschrieben: geschrieben, vorlaeufig: vorlaeufig, schritte: schritte, sofort: sofort };
  }
};
''';

/// Schienen und je nach [programm] eine LOGO! an S1 (I1), deren Q1 P1 schaltet.
PlanSkizze _skizze() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('S1', 'schalter_s', 'S1')
  ..bauteil('P1', 'leuchte', 'P1')
  ..kette(['L1', 'S1.o'])
  ..kette(['P1.u', 'N']);

Map<String, Object?> _logoPlan(List<Map<String, Object?>> programm) {
  final s = _skizze()
    ..bauteil('K', 'logo', 'K9')
    ..kette(['L1', 'K.l1'])
    ..kette(['K.n', 'N'])
    ..kette(['S1.u', 'K.i1'])
    ..kette(['L1', 'K.q11'])
    ..kette(['K.q12', 'P1.o']);
  return _mitProgramm(s.plan, programm);
}

Map<String, Object?> _mitProgramm(
  Map<String, Object?> plan,
  List<Map<String, Object?>> programm,
) {
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    if (b['id'] == 'K') b['inneres'] = {'bloecke': programm};
  }
  return plan;
}

List<Map<String, Object?>> _takt() => [
  {
    'id': 'B1',
    'typ': 'TAKT',
    'ein': ['I1'],
    'par': {'th': 1000, 'tl': 1000},
  },
  baustein('Q1', 'Q', ['B1']),
];

Map<String, Object?> _aufgabe(
  List<Map<String, Object?>> anforderungen, {
  List<(String, String)> betriebsmittel = const [
    ('S1', 'schalter'),
    ('P1', 'leuchte'),
  ],
  bool zeitbausteine = true,
  Map<String, Object?>? muster,
  bool rueckmeldung = false,
}) => {
  'titel': 'Zeit',
  'aufgabentext': 'Zeit',
  'betriebsmittel': [
    for (final (k, art) in betriebsmittel) {'kennzeichen': k, 'art': art},
  ],
  if (zeitbausteine) 'zeitbausteine': true,
  if (rueckmeldung) 'anzeige': {'feedback': true},
  'anforderungen': anforderungen,
  'musterloesung': ?muster,
};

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

/// [ein] nennt Schritte `(Sekunde, Namen)`, [beimEinschalten] die schon beim
/// Einschalten betätigten.
Map<String, Object?> _ablauf(
  String id,
  List<Map<String, Object?>> erwartet, {
  List<(num, List<String>)> ein = const [],
  List<String> beimEinschalten = const [],
  int punkte = 1,
}) => {
  'id': id,
  'art': 'zeitablauf',
  'punkte': punkte,
  'beginn': _beginn,
  'ein': beimEinschalten,
  'ablauf': [
    for (final (bei, namen) in ein) {'bei': bei, 'ein': namen},
  ],
  'erwartet': erwartet,
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async {
    kern = await PlanKernZugriff.laden(zusatz: _klebstoff);
  });
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> bericht(
    Map<String, Object?> aufgabe,
    Map<String, Object?> plan,
  ) {
    final b = kern.bericht(aufgabe, plan);
    expect(b['fehler'], anyOf(isNull, isEmpty), reason: '$b');
    return b;
  }

  String grundsatz(Map<String, Object?> b, String id) =>
      '${(zeile(b, id)['gegenbeispiel'] as List).last}';

  group('Impuls einer Schaltuhr in einem Gegenbeispiel', () {
    final plan = _logoPlan([
      {
        'id': 'B1',
        'typ': 'WOCHE',
        'ein': <String>[],
        'par': {
          'nocken': [
            {
              'tage': [1],
              'ein': '08:00',
              'aus': null,
            },
            null,
            null,
          ],
          'impuls': true,
        },
      },
      {
        'id': 'B2',
        'typ': 'RS',
        'ein': ['B1', null],
      },
      baustein('B3', 'AND', ['B2', 'B1'], negiert: [2]),
      baustein('Q1', 'Q', ['B3']),
    ]);
    final aufgabe = _aufgabe([
      _immer('a', 'nicht P1'),
      _immer('b', 'P1 oder nicht P1', punkte: 5),
    ]);

    test('der Bericht spielt ihn nach', () {
      final b = bericht(aufgabe, plan);
      expect(b['punkte'], 5);
      expect(verletzt(b), {'a'});
      expect(zeile(b, 'a')['gegenbeispiel'], isNotEmpty);
    });

    test('die Auswertung der Frage wird geschrieben', () {
      // Mit so viel Budget wird in einem Zug gerechnet.
      final r =
          kern.rufe('Befunde.auswerter', [aufgabe, plan, 1, 1000000]) as Map;
      expect(r['geschrieben'], hasLength(1));
    });
  });

  group('Grenze der Ereignisse und Scheiben', () {
    final plan = _logoPlan(_takt());

    /// Sieben billige Anforderungen und [lang]: je Anforderung 1500 Ereignisse.
    Map<String, Object?> acht(num lang) => _aufgabe([
      for (var i = 0; i < 7; i++)
        _ablauf('k$i', [_erwartet(0, 1, 'P1')], beimEinschalten: ['S1']),
      _ablauf(
        'lang',
        [_erwartet(0, lang, 'P1 oder nicht P1')],
        beimEinschalten: ['S1'],
      ),
    ]);

    test(
      'ein Impulsgeber mit 1 s über 1200 s passt bei acht Anforderungen',
      () {
        expect(verletzt(bericht(acht(1200), plan)), isEmpty);
      },
    );

    test('darüber gibt es keine Punkte, mit Satz', () {
      final b = bericht(acht(1600), plan);
      expect(verletzt(b), {'lang'});
      expect(
        grundsatz(b, 'lang'),
        contains('hat der Ablauf mehr als 1 500 Ereignisse.'),
      );
    });

    final kurz = _aufgabe([
      _ablauf(
        'z',
        [_erwartet(0, 100, 'P1 oder nicht P1')],
        beimEinschalten: ['S1'],
      ),
      _ablauf('falsch', [_erwartet(2, 3, 'P1')], beimEinschalten: ['S1']),
    ], rueckmeldung: true);

    test('in Scheiben kommt derselbe Bericht', () {
      final r = kern.rufe('Befunde.scheiben', [kurz, plan, 5]) as Map;
      expect(r['scheiben'] as int, greaterThan(10));
      expect(r['bericht'], bericht(kurz, plan));
    });

    test('die Frage speichert den Plan, bevor die Abläufe fertig sind', () {
      final r = kern.rufe('Befunde.auswerter', [kurz, plan, 1]) as Map;
      final geschrieben = (r['geschrieben'] as List).cast<List>();
      expect(r['vorlaeufig'], 1);
      expect(r['schritte'] as int, greaterThan(1));
      expect(geschrieben, hasLength(2));
      expect('${geschrieben.first[1]}', startsWith('0;'));
      expect('${geschrieben.first[1]}', contains('Noch nicht nachgerechnet'));
      expect('${geschrieben.first[1]}', isNot(contains('Nicht erfüllt')));
      expect(geschrieben.first[0], geschrieben.last[0]);
      expect(geschrieben.last, r['sofort']);
    });

    test('ist auch die Zustandssuche offen, zählt vorläufig nichts', () {
      final aufgabe = {
        ...kurz,
        'anforderungen': [
          ...kurz['anforderungen']! as List,
          _immer('i', 'P1 oder nicht P1'),
          {'id': 'f', 'art': 'form', 'regel': 'kennzeichen', 'punkte': 2},
        ],
      };
      final r = kern.rufe('Befunde.auswerter', [aufgabe, plan, 1, 0]) as Map;
      final geschrieben = (r['geschrieben'] as List).cast<List>();
      expect(geschrieben, hasLength(2));
      expect('${geschrieben.first[1]}', startsWith('0;'));
      expect('${geschrieben.first[1]}', contains('Noch nicht nachgerechnet'));
      expect('${geschrieben.first[1]}', isNot(contains('Nicht erfüllt')));
      expect(geschrieben.last, r['sofort']);
      expect('${geschrieben.last[1]}', isNot(startsWith('0;')));
    });

    test('bis 500 ms wird in einem Zug gerechnet', () {
      expect(kern.rufe('Befunde.nachDauer', [kurz, plan, 499]), isTrue);
      expect(kern.rufe('Befunde.nachDauer', [kurz, plan, 500]), isFalse);
    });

    test('ein fehlendes Betriebsmittel steht schon vorläufig fest', () {
      final ohne = _logoPlan(_takt());
      final aufgabe = {
        ...kurz,
        'betriebsmittel': [
          ...kurz['betriebsmittel']! as List,
          {'kennzeichen': 'Q9', 'art': 'schuetz'},
        ],
        'anforderungen': [
          ...kurz['anforderungen']! as List,
          _immer('q', 'nicht Q9'),
        ],
      };
      final r = kern.rufe('Befunde.auswerter', [aufgabe, ohne, 1, 0]) as Map;
      final geschrieben = (r['geschrieben'] as List).cast<List>();
      expect('${geschrieben.first[1]}', contains('Im Plan fehlt'));
    });

    test('ein Fehler in einer späteren Scheibe geht an den Aufrufer', () {
      final r = kern.rufe('Befunde.scheitert', [kurz, plan]) as Map;
      expect(r['geschrieben'], 1);
      expect(r['fehler'], ['Uhr kaputt']);
    });

    test('eine neue Änderung verwirft die laufende Rechnung', () {
      final r = kern.rufe('Befunde.auswerter', [kurz, plan, 3]) as Map;
      // Drei vorläufige und eine endgültige, die der letzten Änderung.
      expect(r['vorlaeufig'], 3);
      expect(r['geschrieben'], hasLength(4));
    });
  });

  group('Wettlauf mit verschieden laufenden Zeiten', () {
    /// S1 lässt Q1 und Q3 wettlaufen; der Öffner von Q3 liegt vor der Zeit.
    PlanSkizze wettlauf() => _skizze()
      ..bauteil('A1', 'spule', 'Q1')
      ..bauteil('A3', 'spule', 'Q3')
      ..bauteil('V', 'oeffner', 'Q1')
      ..bauteil('H', 'oeffner', 'Q3')
      ..kette(['S1.u', 'A1.o'])
      ..kette(['A1.u', 'N'])
      ..kette(['S1.u', 'V.o'])
      ..kette(['V.u', 'A3.o'])
      ..kette(['A3.u', 'N'])
      ..kette(['L1', 'H.o']);

    Map<String, Object?> logoPlan() => _mitProgramm(
      (wettlauf()
            ..bauteil('K', 'logo', 'K9')
            ..kette(['L1', 'K.l1'])
            ..kette(['K.n', 'N'])
            ..kette(['H.u', 'K.i1'])
            ..kette(['L1', 'K.q11'])
            ..kette(['K.q12', 'P1.o']))
          .plan,
      [
        {
          'id': 'B1',
          'typ': 'EAV',
          'ein': ['I1'],
          'par': {'th': 5000, 'tl': 0},
        },
        baustein('Q1', 'Q', ['B1']),
      ],
    );

    Map<String, Object?> relaisPlan() {
      final plan =
          (wettlauf()
                ..bauteil('T', 'spule_anzug', 'K9')
                ..bauteil('TS', 'schliesser_anzug', 'K9')
                ..kette(['H.u', 'T.o'])
                ..kette(['T.u', 'N'])
                ..kette(['L1', 'TS.o'])
                ..kette(['TS.u', 'P1.o']))
              .plan;
      for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
        if (b['id'] == 'T') b['zeit'] = 5;
      }
      return plan;
    }

    final anforderungen = [
      _ablauf(
        'an',
        [_erwartet(5, 9, 'P1')],
        ein: [
          (3, ['S1']),
        ],
      ),
    ];

    test('LOGO!: jeder Zweig behält seine Frist', () {
      final b = bericht(_aufgabe(anforderungen), logoPlan());
      expect(verletzt(b), {'an'});
    });

    test(
      'Zeitrelais: die Unterbrechung beim Schalten startet die Zeit nicht neu, '
      'in Bewertung und Simulation',
      () async {
        final aufgabe = _aufgabe(anforderungen, zeitbausteine: false);
        expect(verletzt(bericht(aufgabe, relaisPlan())), isEmpty);

        final js = await PlanEditorZugriff.laden();
        addTearDown(js.freigeben);
        js.ausfuehren('''
globalThis.lauf = function (plan) {
  var uhr = 0, takt = null;
  var anlage = PlanSim.uebersetze(null, plan);
  var st = new SimSteuerung(anlage, {
    jetzt: function () { return uhr; },
    takt: { starte: function (f) { takt = f; return 1; }, stoppe: function () {} },
  });
  var s1 = anlage.betriebsmittel.find(function (b) { return b.kennzeichen === 'S1'; });
  var leuchtet = function () {
    return st.anzeige().betriebsmittel.find(function (b) { return b.name === 'P1'; }).leuchtet;
  };
  uhr = 3000; takt(); st.setze(s1.liste, s1.platz, 1);
  uhr = 4990; takt(); var vorher = leuchtet();
  uhr = 5000; takt();
  return [vorher, leuchtet()];
};
''');
        expect(js.rufe('lauf', [relaisPlan()]), [false, true]);
      },
    );
  });

  group('Kurzschluss zu einem Zeitpunkt', () {
    /// S1 verbindet L2 über den Öffner von Q1 mit L3, bis Q1 angezogen ist; S2
    /// zieht danach ein zweites Schütz.
    final plan =
        (PlanSkizze()
              ..alleSchienen()
              ..bauteil('S1', 'schalter_s', 'S1')
              ..bauteil('S1b', 'schalter_s', 'S1')
              ..bauteil('S2', 'taster_s', 'S2')
              ..bauteil('A', 'spule', 'Q1')
              ..bauteil('O', 'oeffner', 'Q1')
              ..bauteil('A2', 'spule', 'Q2')
              ..kette(['L1', 'S1.o'])
              ..kette(['S1.u', 'A.o'])
              ..kette(['A.u', 'N'])
              ..kette(['L2', 'S1b.o'])
              ..kette(['S1b.u', 'O.o'])
              ..kette(['O.u', 'L3'])
              ..kette(['L1', 'S2.o'])
              ..kette(['S2.u', 'A2.o'])
              ..kette(['A2.u', 'N']))
            .plan;
    Map<String, Object?> aufgabe(List<Map<String, Object?>> a) => _aufgabe(
      a,
      zeitbausteine: false,
      betriebsmittel: const [
        ('S1', 'schalter'),
        ('S2', 'taster'),
        ('Q1', 'schuetz'),
      ],
    );

    test('er zählt für den ganzen Zeitpunkt, nicht nur für den letzten '
        'Schritt', () {
      final b = bericht(
        aufgabe([
          _ablauf(
            'z',
            [_erwartet(1, 2, 'nicht kurzschluss')],
            ein: [
              (1, ['S1']),
              (1, ['S2']),
            ],
          ),
        ]),
        plan,
      );
      expect(verletzt(b), {'z'});
    });

    test('danach gilt nur, was andauert', () {
      final b = bericht(
        aufgabe([
          _ablauf(
            'spaeter',
            [_erwartet(5, 9, 'nicht kurzschluss')],
            ein: [
              (1, ['S1']),
            ],
          ),
          _ablauf(
            'nie',
            [_erwartet(5, 9, 'kurzschluss', einmal: true)],
            ein: [
              (1, ['S1']),
            ],
          ),
        ]),
        plan,
      );
      expect(verletzt(b), {'nie'});
    });
  });

  group('Vergleich und Netze', () {
    /// Eine Leitung mit Weg, ohne `von` und `nach`, von S1 zur Klemme [ziel]
    /// der LOGO!.
    Map<String, Object?> plan(String ziel) {
      final plan = _logoPlan([
        {
          'id': 'B1',
          'typ': 'EAV',
          'ein': ['I1'],
          'par': {'th': 1000, 'tl': 0},
        },
        baustein('Q1', 'Q', ['B1']),
      ]);
      final leitungen = (plan['leitungen'] as List)
        ..removeWhere((l) => (l as Map)['nach'] == 'K.i1');
      List<int> lage(String id, String key) {
        final teil = (plan['bauteile'] as List).cast<Map>().singleWhere(
          (b) => b['id'] == id,
        );
        final a = (kern.rufe('PlanBibliothek.anschlussLagen', [
          {...teil, 'dreh': 0},
        ]) as List).cast<Map>().singleWhere((a) => a['key'] == key);
        return [a['x'] as int, a['y'] as int];
      }

      final a = lage('S1', 'u');
      final b = lage('K', ziel);
      final y = ziel == 'i1' ? -500 : -510;
      leitungen.add({
        'id': 'WX',
        'punkte': [
          a,
          [a[0], y],
          [b[0], y],
          b,
        ],
      });
      for (final teil in (plan['bauteile'] as List).cast<Map>()) {
        teil['dreh'] ??= 0;
      }
      return plan;
    }

    test('gleiche Bauteile an anderen Netzen sind nicht „gleich“', () {
      final aufgabe = _aufgabe([_immer('i', 'P1 -> S1')]);
      Object? vergleich(Map<String, Object?> a, Map<String, Object?> b) =>
          (kern.rufe('PlanPruef.vergleiche', [aufgabe, a, b])
              as Map)['ergebnis'];
      expect(vergleich(plan('i1'), plan('i1')), 'gleich');
      expect(vergleich(plan('i1'), plan('i2')), 'unbestimmt');
    });
  });

  group('Schwingen in einer Reihenfolge des Betätigens', () {
    test('der Ablauf ist nicht erfüllt', () {
      final plan =
          (PlanSkizze()
                ..alleSchienen()
                ..bauteil('S1', 'taster_s', 'S1')
                ..bauteil('S3', 'taster_s', 'S3')
                ..bauteil('A1', 'spule', 'Q1')
                ..bauteil('A2', 'spule', 'Q2')
                ..bauteil('O1', 'oeffner', 'Q1')
                ..bauteil('O2', 'oeffner', 'Q2')
                ..kette(['L1', 'S3.o'])
                ..kette(['S3.u', 'O1.o'])
                ..kette(['O1.u', 'O2.o'])
                ..kette(['O2.u', 'A1.o'])
                ..kette(['A1.u', 'N'])
                ..kette(['L1', 'S1.o'])
                ..kette(['S1.u', 'A2.o'])
                ..kette(['A2.u', 'N']))
              .plan;
      final aufgabe = _aufgabe(
        [
          _ablauf(
            'z',
            [_erwartet(2, 3, 'Q2')],
            ein: [
              (1, ['S1', 'S3']),
            ],
          ),
        ],
        zeitbausteine: false,
        betriebsmittel: const [
          ('S1', 'taster'),
          ('S3', 'taster'),
          ('Q1', 'schuetz'),
          ('Q2', 'schuetz'),
        ],
      );
      final a = kern.rufe('PlanPruef.intern.ablaeufe', [aufgabe, plan]) as List;
      expect((a.single as Map)['erfuellt'], isFalse);
      expect((a.single as Map)['grund'], contains('schwingt'));
    });
  });

  group('Gegenbeispiel eines Ablaufs', () {
    test('nennt die Stellung eines fremden Schalters', () {
      final plan =
          (PlanSkizze()
                ..alleSchienen()
                ..bauteil('S1', 'schalter_s', 'S1')
                ..bauteil('S9', 'schalter_s', 'S9')
                ..bauteil('P1', 'leuchte', 'P1')
                ..kette(['L1', 'S1.o'])
                ..kette(['S1.u', 'S9.o'])
                ..kette(['S9.u', 'P1.o'])
                ..kette(['P1.u', 'N']))
              .plan;
      final b = bericht(
        _aufgabe([
          _ablauf(
            'z',
            [_erwartet(2, 3, 'P1')],
            ein: [
              (1, ['S1']),
            ],
          ),
        ], zeitbausteine: false),
        plan,
      );
      expect(
        grundsatz(b, 'z'),
        endsWith('P1 ist 0, erwartet war 1 (S9 ist ausgeschaltet)'),
      );
    });

    test('nennt, wer im Wettlauf zuerst schaltet', () {
      final plan =
          (_skizze()
                ..bauteil('A1', 'spule', 'Q1')
                ..bauteil('A2', 'spule', 'Q2')
                ..bauteil('V1', 'oeffner', 'Q2')
                ..bauteil('V2', 'oeffner', 'Q1')
                ..bauteil('R', 'schliesser', 'Q1')
                ..kette(['S1.u', 'V1.o'])
                ..kette(['V1.u', 'A1.o'])
                ..kette(['A1.u', 'N'])
                ..kette(['S1.u', 'V2.o'])
                ..kette(['V2.u', 'A2.o'])
                ..kette(['A2.u', 'N'])
                ..kette(['L1', 'R.o'])
                ..kette(['R.u', 'P1.o']))
              .plan;
      final b = bericht(
        _aufgabe(
          [
            _ablauf(
              'z',
              [_erwartet(2, 3, 'P1')],
              ein: [
                (1, ['S1']),
              ],
            ),
          ],
          zeitbausteine: false,
          betriebsmittel: const [
            ('S1', 'schalter'),
            ('P1', 'leuchte'),
            ('Q1', 'schuetz'),
            ('Q2', 'schuetz'),
          ],
        ),
        plan,
      );
      expect(grundsatz(b, 'z'), contains('(Q2 zieht zuerst an)'));
    });
  });

  group('Zeiten am Rand des Rasters', () {
    for (final zeit in [0.01, 0.02]) {
      test('eine andere Zeit als $zeit s wird gemeldet', () {
        final plan =
            (_skizze()
                  ..bauteil('T', 'spule_anzug', 'K1')
                  ..bauteil('TS', 'schliesser_anzug', 'K1')
                  ..kette(['S1.u', 'T.o'])
                  ..kette(['T.u', 'N'])
                  ..kette(['L1', 'TS.o'])
                  ..kette(['TS.u', 'P1.o']))
                .plan;
        for (final b in (plan['bauteile'] as List).cast<Map>()) {
          if (b['id'] == 'T') b['zeit'] = zeit;
        }
        final saetze = kern.rufe('PlanPruef.zeitmutationen', [
          _aufgabe(
            [
              _ablauf(
                'z',
                [_erwartet(5, 6, 'P1')],
                ein: [
                  (1, ['S1']),
                ],
              ),
            ],
            zeitbausteine: false,
            betriebsmittel: const [
              ('S1', 'schalter'),
              ('P1', 'leuchte'),
              ('K1', 'zeitrelais_anzug'),
            ],
            muster: plan,
          ),
        ]) as List;
        expect(saetze, [
          'Keine Anforderung bemerkt eine andere Zeit bei K1 (Zeit)',
        ]);
      });
    }
  });
}
