// Der Prüfer für `zeitablauf` (`web/gemeinsam/kern/zeitablauf.js`) mit einer
// Spielzeugmaschine, deren Verhalten jeder Test selbst festlegt.
import 'dart:convert';

import 'package:test/test.dart';

import '../support/js_zugriff.dart';

// Zustand: { w: {Name: Wert}, f: [{ frist, kennung }] }. Ein Schalter setzt den
// Wert seines Namens; `regeln` legt fest, was sonst geschieht. Fällig wird die
// früheste Frist, bei gleicher die zuerst eingetragene.
const _spielzeug = r'''
var protokoll = [];
function kopie(z) { return JSON.parse(JSON.stringify(z)); }
function baue(regeln) {
  var r = regeln || {};
  function liste(x) { return Array.isArray(x) ? x : [x]; }
  function frueheste(z) {
    var n = null;
    z.f.forEach(function (e) { if (n === null || e.frist < n.frist) n = e; });
    return n;
  }
  return {
    einschalten: function (betaetigt, uhr) {
      protokoll.push(['ein', betaetigt, uhr]);
      var z = { w: {}, f: [] };
      betaetigt.forEach(function (n) { z.w[n] = 1; });
      return r.einschalten ? liste(r.einschalten(z, uhr)) : [z];
    },
    stelle: function (z, namen, wert, zeit) {
      protokoll.push([wert ? 'betaetige' : 'lasse', namen, zeit]);
      var neu = kopie(z);
      namen.forEach(function (n) { neu.w[n] = wert; });
      return r.stelle ? liste(r.stelle(neu, namen, wert, zeit)) : [neu];
    },
    stelleUhr: function (z, uhr, zeit) {
      protokoll.push(['uhr', ElektroKalender.alsText(uhr), zeit]);
      return r.stelleUhr ? liste(r.stelleUhr(kopie(z), uhr, zeit)) : [z];
    },
    naechstes: function (z) {
      var e = frueheste(z);
      return e === null ? null : { frist: e.frist, ereignis: e.kennung };
    },
    fuehreAus: function (z, kennung, zeit) {
      protokoll.push(['faellig', kennung, zeit]);
      var neu = kopie(z);
      var e = frueheste(neu);
      neu.f.splice(neu.f.indexOf(e), 1);
      return liste(r.faellig(neu, kennung, zeit));
    },
    wert: function (z, text) {
      var m = /^\s*(nicht\s+)?(\S+)\s*$/.exec(text);
      var w = z.w[m[2]] || 0;
      return m[1] && w !== 2 ? 1 - w : w;
    },
    schluessel: r.schluessel || function (z) { return JSON.stringify([z.w, z.f]); },
  };
}
// Q1 folgt S1 und fällt erst 3 s nach dem Loslassen ab.
var nachlauf = {
  stelle: function (z, namen, wert, zeit) {
    if (wert) { z.w.Q1 = 1; z.f = []; } else z.f = [{ frist: zeit + 3000, kennung: 'ab' }];
    return z;
  },
  faellig: function (z) { z.w.Q1 = 0; return z; },
};
function pruefe(anforderung, regeln) {
  protokoll = [];
  return ElektroZeitablauf.pruefe(anforderung, baue(regeln));
}
var namen = {
  bedienbar: new Set(['S1', 'S2']),
  groessen: new Map([['Q1', { art: 'a', k: 0 }], ['Q2', { art: 'a', k: 1 }]]),
};
''';

/// Eine Erwartung.
Map<String, Object?> erw(
  num von,
  num bis,
  String gilt, [
  bool einmal = false,
]) => {'von': von, 'bis': bis, 'gilt': gilt, if (einmal) 'einmal': true};

/// S1 bei 1 s betätigt und bei 3 s losgelassen.
const taste = [
  {
    'bei': 1,
    'ein': ['S1'],
  },
  {
    'bei': 3,
    'aus': ['S1'],
  },
];

class _Spielzeug extends JsZugriff {
  _Spielzeug(super.engine);
}

void main() {
  late _Spielzeug js;

  setUp(() async {
    js = _Spielzeug(
      await JsZugriff.ladeEngine([
        ['gemeinsam', 'kern', 'ausdruck.js'],
        ['gemeinsam', 'kern', 'kalender.js'],
        ['gemeinsam', 'kern', 'zeitablauf.js'],
      ], zusatz: _spielzeug),
    );
  });
  tearDown(() => js.freigeben());

  /// Prüft [anforderung] mit den Regeln [regeln] (JavaScript-Ausdruck).
  Map<String, Object?> pruefe(
    Map<String, Object?> anforderung, [
    String regeln = 'nachlauf',
  ]) {
    js.ausfuehren('var regeln = $regeln;');
    return (js.wert('pruefe(${_json(anforderung)}, regeln)') as Map)
        .cast<String, Object?>();
  }

  Object? grund(
    Map<String, Object?> anforderung, [
    String regeln = 'nachlauf',
  ]) => pruefe(anforderung, regeln)['grund'];

  group('Fenster', () {
    Map<String, Object?> mit(List<Map<String, Object?>> erwartet) => {
      'ablauf': taste,
      'erwartet': erwartet,
    };

    test('ein Wechsel genau bei von gilt schon, genau bei bis noch nicht', () {
      final r = pruefe(mit([erw(1, 6, 'Q1'), erw(6, 8, 'nicht Q1')]));
      expect(r, {'erfuellt': true, 'spur': <Object?>[], 'grund': null});
    });

    test('bis einen Rasterschritt nach dem Wechsel scheitert dort', () {
      expect(
        grund(mit([erw(1, 6.01, 'Q1')])),
        'Bei 6 s: Q1 ist 0, erwartet war 1',
      );
    });

    test('von einen Rasterschritt vor dem Wechsel scheitert bei von', () {
      expect(
        grund(mit([erw(5.99, 8, 'nicht Q1')])),
        'Bei 5,99 s: Q1 ist 1, erwartet war 0',
      );
    });

    test('ein Wechsel im Fenster wird gefunden', () {
      expect(
        grund(mit([erw(0, 8, 'nicht Q1')])),
        'Bei 1 s: Q1 ist 1, erwartet war 0',
      );
    });

    test('der früheste Fehler wird gemeldet, nicht der zuerst genannte', () {
      expect(
        grund(mit([erw(7, 8, 'Q1'), erw(2, 8, 'nicht Q1')])),
        'Bei 2 s: Q1 ist 1, erwartet war 0',
      );
    });

    test('Sekunden mit Nachkommastellen treffen das Raster genau', () {
      final r = pruefe({
        'ablauf': [
          {
            'bei': 0.07,
            'ein': ['S1'],
          },
          {
            'bei': 0.29,
            'aus': ['S1'],
          },
        ],
        'erwartet': [erw(0.07, 3.29, 'Q1'), erw(3.29, 3.3, 'nicht Q1')],
      });
      expect(r['grund'], null);
      expect(js.wert('protokoll'), [
        ['ein', <Object?>[], null],
        [
          'betaetige',
          ['S1'],
          70,
        ],
        [
          'lasse',
          ['S1'],
          290,
        ],
        ['faellig', 'ab', 3290],
      ]);
    });
  });

  group('Reihenfolge zu einem Zeitpunkt', () {
    test('Fälliges, dann die Schritte (uhr, ein, aus), dann die Folgen', () {
      final r = pruefe(
        {
          'beginn': '2026-03-02T00:00:00',
          'ablauf': [
            {
              'bei': 5,
              'aus': ['S2'],
              'ein': ['S1'],
              'uhr': '2026-03-02T12:00:00',
            },
            {
              'bei': 5,
              'ein': ['S2'],
            },
          ],
          'erwartet': [erw(5, 6, 'Q1')],
        },
        r'''{
  einschalten: function (z) { z.f = [{ frist: 5000, kennung: 'vorher' }]; return z; },
  stelle: function (z, namen, wert, zeit) {
    if (namen[0] === 'S2' && wert) z.f.push({ frist: zeit, kennung: 'sofort' });
    return z;
  },
  faellig: function (z, k) { if (k === 'sofort') z.w.Q1 = 1; return z; },
}''',
      );
      expect(r['grund'], null);
      expect(js.wert('protokoll.map(function (p) { return p.slice(0, 2); })'), [
        ['ein', <Object?>[]],
        ['faellig', 'vorher'],
        ['uhr', '2026-03-02T12:00:00'],
        [
          'betaetige',
          ['S1'],
        ],
        [
          'lasse',
          ['S2'],
        ],
        [
          'betaetige',
          ['S2'],
        ],
        ['faellig', 'sofort'],
      ]);
    });

    test('gilt sieht nur den Zustand nach allem, was fällig ist', () {
      // Bei 6 s fällt Q1 ab und wird im selben Zeitpunkt neu geschaltet.
      final r = pruefe({
        'ablauf': [
          ...taste,
          {
            'bei': 6,
            'ein': ['S1'],
          },
        ],
        'erwartet': [erw(1, 8, 'Q1')],
      });
      expect(r['grund'], null);
    });
  });

  group('einmal', () {
    // Impuls bei 2 s: Q1 wird 1 und im selben Zeitpunkt wieder 0.
    const impuls = r'''{
  einschalten: function (z) { z.f = [{ frist: 2000, kennung: 'an' }]; return z; },
  faellig: function (z, k, zeit) {
    if (k === 'an') { z.w.Q1 = 1; z.f.push({ frist: zeit, kennung: 'weg' }); } else z.w.Q1 = 0;
    return z;
  },
}''';
    Map<String, Object?> nur(Map<String, Object?> e) => {
      'erwartet': [e],
    };

    test('sieht den Zwischenzustand, gilt ohne einmal nicht', () {
      expect(grund(nur(erw(1, 3, 'Q1', true)), impuls), null);
      expect(grund(nur(erw(1, 3, 'nicht Q1')), impuls), null);
      expect(
        grund(nur(erw(2, 3, 'Q1')), impuls),
        'Bei 2 s: Q1 ist 0, erwartet war 1',
      );
    });

    test('genau bei von zählt, genau bei bis nicht', () {
      expect(grund(nur(erw(2, 3, 'Q1', true)), impuls), null);
      expect(
        grund(nur(erw(1, 2, 'Q1', true)), impuls),
        'Bei 2 s: Zwischen 1 s und 2 s war Q1 nie sicher 1',
      );
    });

    test('ein gehaltener Zustand genügt, auch ohne Ereignis im Fenster', () {
      final r = pruefe({
        'ablauf': taste,
        'erwartet': [erw(4, 5, 'Q1', true)],
      });
      expect(r['grund'], null);
    });

    test('zwischen zwei Schritten desselben Zeitpunkts', () {
      final r = pruefe({
        'ablauf': [
          {
            'bei': 1,
            'ein': ['Q2'],
            'aus': ['Q2'],
          },
        ],
        'erwartet': [erw(1, 2, 'Q2', true)],
      });
      expect(r['grund'], null);
    });

    test('ohne Zeugen scheitert es an seinem Ende, vor späteren Fehlern', () {
      final r = pruefe({
        'erwartet': [
          erw(5, 9, 'Q1'),
          erw(1, 4, 'nicht Q2', true),
          erw(1, 3, 'Q1', true),
        ],
      });
      expect(r['grund'], 'Bei 3 s: Zwischen 1 s und 3 s war Q1 nie sicher 1');
    });
  });

  group('unbestimmt', () {
    const offen = r'''{
  einschalten: function (z) { z.w.Q1 = 2; return z; },
}''';

    test('erfüllt weder die Größe noch ihr Gegenteil, auch nicht einmal', () {
      for (final gilt in ['Q1', 'nicht Q1']) {
        final soll = gilt == 'Q1' ? 1 : 0;
        expect(
          grund({
            'erwartet': [erw(0, 1, gilt)],
          }, offen),
          'Bei 0 s: Q1 ist unbestimmt, erwartet war $soll',
        );
        expect(
          grund({
            'erwartet': [erw(0, 1, gilt, true)],
          }, offen),
          'Bei 1 s: Zwischen 0 s und 1 s war Q1 nie sicher $soll',
        );
      }
    });
  });

  group('Wettlauf', () {
    // Beim Einschalten gewinnt einer von zweien; `a` und `b` sagen, was in den
    // beiden Zweigen fällig ist.
    String wettlauf(String a, String b, String faellig, [String mehr = '']) =>
        '''{
  einschalten: function (z) {
    var x = kopie(z), y = kopie(z);
    x.f = $a; y.f = $b;
    return [x, y];
  },
  faellig: function (z, k, zeit) { $faellig return z; },$mehr
}''';
    const setze = r'''
if (k === 'q') z.w.Q1 = 1; else if (k === 'aus') z.w.Q1 = 0; else if (k === 'q2') z.w.Q2 = 1;''';

    test('jeder Endstand muss die Erwartung erfüllen', () {
      final r = wettlauf("[{ frist: 1000, kennung: 'q' }]", '[]', setze);
      expect(
        grund({
          'erwartet': [erw(2, 3, 'Q1')],
        }, r),
        'Bei 2 s: Q1 ist 0, erwartet war 1',
      );
    });

    test('einmal braucht in jedem Zweig einen Zeugen, wann er will', () {
      const frueh =
          "[{ frist: 1000, kennung: 'q' }, { frist: 1500, kennung: 'aus' }]";
      const spaet =
          "[{ frist: 2000, kennung: 'q' }, { frist: 2500, kennung: 'aus' }]";
      final anforderung = {
        'erwartet': [erw(0, 3, 'Q1', true)],
      };
      expect(grund(anforderung, wettlauf(frueh, spaet, setze)), null);
      expect(
        grund(anforderung, wettlauf(frueh, '[]', setze)),
        'Bei 3 s: Zwischen 0 s und 3 s war Q1 nie sicher 1',
      );
    });

    test('gleiche Zustände mit verschiedenen Zeugen bleiben getrennt', () {
      // Nach 1,5 s sind beide Zweige gleich; nur einer hatte Q1.
      final r = wettlauf(
        "[{ frist: 1000, kennung: 'q' }, { frist: 1500, kennung: 'aus' }]",
        "[{ frist: 1000, kennung: 'nix' }, { frist: 1500, kennung: 'aus' }]",
        setze,
      );
      expect(
        grund({
          'erwartet': [erw(0, 3, 'Q1', true)],
        }, r),
        'Bei 3 s: Zwischen 0 s und 3 s war Q1 nie sicher 1',
      );
    });

    test('verschiedene nächste Fristen werden nie zusammengelegt', () {
      final r = wettlauf(
        "[{ frist: 1000, kennung: 'q' }]",
        "[{ frist: 2000, kennung: 'q' }]",
        setze,
        ' schluessel: function (z) { return JSON.stringify(z.w); },',
      );
      expect(
        grund({
          'erwartet': [erw(1.5, 3, 'Q1')],
        }, r),
        'Bei 1,5 s: Q1 ist 0, erwartet war 1',
      );
    });

    test('gleiche Verläufe werden zusammengelegt', () {
      // Jede Sekunde zwei gleiche Ausgänge: ohne Zusammenlegen 2^50 Zweige.
      final r = pruefe(
        {
          'erwartet': [erw(0, 50, 'nicht Q1')],
        },
        r'''{
  einschalten: function (z) { z.f = [{ frist: 1000, kennung: 't' }]; return z; },
  faellig: function (z, k, zeit) {
    z.f.push({ frist: zeit + 1000, kennung: 't' });
    return [z, kopie(z)];
  },
}''',
      );
      expect(r['grund'], null);
    });

    test('mehr als 1000 Verläufe: nicht erfüllt', () {
      final r = pruefe(
        {
          'erwartet': [erw(0, 50, 'nicht Q1')],
        },
        r'''{
  einschalten: function (z) { z.f = [{ frist: 1000, kennung: 't' }]; return z; },
  faellig: function (z, k, zeit) {
    z.f.push({ frist: zeit + 1000, kennung: 't' });
    var y = kopie(z);
    z.w.spur = (z.w.spur || '') + 'a';
    y.w.spur = (y.w.spur || '') + 'b';
    return [z, y];
  },
}''',
      );
      expect(r['erfuellt'], false);
      expect(r['grund'], 'Bei 10 s gibt es mehr als 1000 mögliche Verläufe.');
    });
  });

  group('Grenzen', () {
    const takt = r'''{
  einschalten: function (z) { z.f = [{ frist: 10, kennung: 't' }]; return z; },
  faellig: function (z, k, zeit) { z.f.push({ frist: zeit + 10, kennung: 't' }); return z; },
}''';

    test('10 000 Ereignisse gehen, eines mehr nicht', () {
      expect(
        grund({
          'erwartet': [erw(0, 100.01, 'nicht Q1')],
        }, takt),
        null,
      );
      expect(
        grund({
          'erwartet': [erw(0, 100.02, 'nicht Q1')],
        }, takt),
        'Bis 100,01 s hat der Ablauf mehr als 10 000 Ereignisse.',
      );
    });

    test('eine Folge ohne Ende im selben Zeitpunkt bricht ab', () {
      expect(
        grund(
          {
            'erwartet': [erw(0, 1, 'nicht Q1')],
          },
          r'''{
  einschalten: function (z) { z.f = [{ frist: 0, kennung: 't' }]; return z; },
  faellig: function (z) { z.f.push({ frist: 0, kennung: 't' }); return z; },
}''',
        ),
        'Bis 0 s hat der Ablauf mehr als 10 000 Ereignisse.',
      );
    });

    test('mehr als 100 Jahre werden nicht gerechnet', () {
      expect(
        grund({
          'erwartet': [erw(0, 3155760001, 'Q1')],
        }),
        'Der Ablauf dauert länger als 100 Jahre.',
      );
      expect(js.wert('protokoll'), isEmpty);
    });

    test('eine schwingende Schaltung ist nie erfüllt', () {
      for (final regeln in [
        '{ einschalten: function () { return []; } }',
        '{ einschalten: function () { return null; } }',
      ]) {
        expect(
          grund({
            'erwartet': [erw(0, 1, 'nicht Q1')],
          }, regeln),
          'Die Schaltung kommt nicht zur Ruhe (sie schwingt).',
        );
      }
    });

    test('ohne Erwartung ist nichts erfüllt', () {
      expect(pruefe({})['erfuellt'], false);
    });

    test('ein Satz der Maschine wird zum Grund', () {
      expect(
        grund(
          {
            'erwartet': [erw(0, 1, 'Q1')],
          },
          "{ einschalten: function () { throw { satz: 'K1T hat keinen Zeitwert.' }; } }",
        ),
        'K1T hat keinen Zeitwert.',
      );
    });

    test('ein Programmfehler der Maschine geht weiter', () {
      expect(
        () => pruefe({
          'erwartet': [erw(0, 1, 'Q1')],
        }, "{ einschalten: function () { throw new Error('kaputt'); } }"),
        throwsA(anything),
      );
    });
  });

  group('Uhr und Spur', () {
    final anforderung = {
      'beginn': '2026-03-02T07:59:50',
      'ein': ['S2'],
      'ablauf': [
        ...taste,
        {'bei': 60, 'uhr': '2026-03-02T21:59:55'},
      ],
      'erwartet': [erw(63.5, 70, 'nicht Q1')],
    };
    // Die Uhr zu stellen betätigt hier Q1.
    const regeln = r'''{
  stelleUhr: function (z) { z.w.Q1 = 1; return z; },
  stelle: nachlauf.stelle,
  faellig: nachlauf.faellig,
}''';

    test('der Satz nennt Laufzeit und Kalenderzeit', () {
      final r = pruefe(anforderung, regeln);
      expect(
        r['grund'],
        'Bei 63,5 s (Mo 02.03.2026 21:59:58): Q1 ist 1, erwartet war 0',
      );
    });

    test('die Spur reicht zum Nachspielen', () {
      final spur = (pruefe(anforderung, regeln)['spur'] as List).cast<Map>();
      final gestellt =
          js.wert("ElektroKalender.ausText('2026-03-02T21:59:55')") as num;
      final beginn =
          js.wert("ElektroKalender.ausText('2026-03-02T07:59:50')") as num;
      expect(spur.map((s) => s['text']), [
        'Einschalten, S2 betätigt',
        'S1 betätigt',
        'S1 losgelassen',
        'Uhr gestellt auf Mo 02.03.2026 21:59:55',
        'Bei 63,5 s (Mo 02.03.2026 21:59:58): Q1 ist 1, erwartet war 0',
      ]);
      expect(spur.map((s) => s['bei']), [0, 1, 3, 60, 63.5]);
      expect(spur.map((s) => s['uhr']), [
        beginn,
        beginn + 1000,
        beginn + 3000,
        gestellt,
        gestellt + 3500,
      ]);
      expect(spur.first['ein'], ['S2']);
      expect(spur[2]['aus'], ['S1']);
      expect(spur[3]['stellen'], gestellt);
      expect(spur.last['fenster'], {
        'nr': 0,
        'von': 63.5,
        'bis': 70,
        'gilt': 'nicht Q1',
        'einmal': false,
      });
    });

    test('ohne Kalender fehlt die Klammer', () {
      final r = pruefe({
        'erwartet': [erw(0, 1, 'Q1')],
      });
      expect(r['grund'], 'Bei 0 s: Q1 ist 0, erwartet war 1');
      expect((r['spur'] as List).cast<Map>().first['uhr'], null);
    });

    test('ein zusammengesetzter Ausdruck steht selbst im Satz', () {
      js.ausfuehren(
        'var eigen = baue(); eigen.wert = function () { return 0; };',
      );
      expect(
        js.wert(
          "ElektroZeitablauf.pruefe({ erwartet: [{ von: 0, bis: 1, gilt: 'Q1 oder Q2' }] }, eigen).grund",
        ),
        'Bei 0 s: „Q1 oder Q2“ ist nicht erfüllt',
      );
    });
  });

  group('pruefeForm', () {
    List<Object?> form(Map<String, Object?> anforderung) =>
        js.wert('ElektroZeitablauf.pruefeForm(${_json(anforderung)}, namen)')
            as List<Object?>;

    final gut = erw(0, 1, 'Q1');

    test('eine richtige Anforderung hat keine Fehler', () {
      expect(
        form({
          'beginn': '2026-03-02T07:59:50',
          'ein': ['S2'],
          'ablauf': [
            ...taste,
            {'bei': 60.01, 'uhr': '2026-03-02T21:59:55'},
          ],
          'erwartet': [gut, erw(1, 2, 'Q1 -> nicht Q2', true)],
        }),
        isEmpty,
      );
    });

    test('jeder Formfehler wird genannt', () {
      const zeitpunkt =
          'muss ein Zeitpunkt JJJJ-MM-TTTHH:MM:SS von 2000 bis 2099 sein.';
      const sekunden = 'muss eine Zahl von Sekunden ab 0 im Raster 10 ms sein.';
      final faelle = <Map<String, Object?>, String>{
        {'beginn': '2026-02-30T00:00:00'}: 'beginn $zeitpunkt',
        {'beginn': 5}: 'beginn $zeitpunkt',
        {'ein': 'S1'}: 'ein muss eine Liste sein.',
        {
          'ein': [1],
        }: 'ein[0] muss ein Text sein.',
        {
          'ein': ['S9'],
        }: 'ein: „S9“ kann man nicht betätigen.',
        {'ablauf': 1}: 'ablauf muss eine Liste sein.',
        {
          'ablauf': [1],
        }: 'ablauf[0] muss ein Objekt sein.',
        {
          'ablauf': [<String, Object?>{}],
        }: 'ablauf[0].bei fehlt.',
        {
          'ablauf': [
            {'bei': -1},
          ],
        }: 'ablauf[0].bei $sekunden',
        {
          'ablauf': [
            {'bei': 0.005},
          ],
        }: 'ablauf[0].bei $sekunden',
        {
          'ablauf': [
            {'bei': '1'},
          ],
        }: 'ablauf[0].bei $sekunden',
        {
          'ablauf': [
            {
              'bei': 1,
              'ein': ['Q1'],
            },
          ],
        }: 'ablauf[0].ein: „Q1“ kann man nicht betätigen.',
        {
          'ablauf': [
            {
              'bei': 1,
              'aus': [null],
            },
          ],
        }: 'ablauf[0].aus[0] muss ein Text sein.',
        {
          'ablauf': [
            {'bei': 1, 'uhr': '12:00'},
          ],
        }: 'ablauf[0].uhr $zeitpunkt',
        {'erwartet': <Object?>[]}: 'erwartet fehlt.',
        {
          'erwartet': [1],
        }: 'erwartet[0] muss ein Objekt sein.',
        {
          'erwartet': [
            {'bis': 1, 'gilt': 'Q1'},
          ],
        }: 'erwartet[0].von fehlt.',
        {
          'erwartet': [
            {'von': 0, 'gilt': 'Q1'},
          ],
        }: 'erwartet[0].bis fehlt.',
        {
          'erwartet': [erw(0.001, 1, 'Q1')],
        }: 'erwartet[0].von $sekunden',
        {
          'erwartet': [erw(1, 1, 'Q1')],
        }: 'erwartet[0].bis muss größer als von sein.',
        {
          'erwartet': [
            {'von': 0, 'bis': 1},
          ],
        }: 'erwartet[0].gilt fehlt.',
        {
          'erwartet': [
            {'von': 0, 'bis': 1, 'gilt': 1},
          ],
        }: 'erwartet[0].gilt muss ein Text sein.',
        {
          'erwartet': [erw(0, 1, 'Q7')],
        }: 'erwartet[0].gilt: Unbekannter Name „Q7“ in „Q7“',
        {
          'erwartet': [
            {'von': 0, 'bis': 1, 'gilt': 'Q1', 'einmal': 'ja'},
          ],
        }: 'erwartet[0].einmal muss wahr oder falsch sein.',
        for (final gilt in [
          'vorher(Q1)',
          'Q2 und steigt(Q1)',
          'nicht faellt(Q1)',
        ])
          {
            'erwartet': [erw(0, 1, gilt)],
          }: 'erwartet[0].gilt darf weder vorher noch steigt noch faellt verwenden.',
      };
      for (final MapEntry(key: falsch, value: satz) in faelle.entries) {
        expect(
          form({
            'erwartet': [gut],
            ...falsch,
          }),
          [satz],
          reason: '$falsch',
        );
      }
      expect(form({}), ['erwartet fehlt.']);
    });
  });
}

String _json(Object? wert) => jsonEncode(wert);
