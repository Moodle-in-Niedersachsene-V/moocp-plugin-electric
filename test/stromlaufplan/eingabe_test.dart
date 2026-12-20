import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

/// Ein Merker als Testattrappe: Ausgang 0 folgt Eingang 0. Klemmen: Versorgung
/// `l` und `n`, Eingang `e1`, Ausgangskontakt `a1o`-`a1u`. `wirft` wirft in
/// `erzeuge`, `meldet` meldet einen Fehler und liefert keinen Zustand.
const _attrappen = r'''
function klemmen() {
  return [
    { key: 'l', x: 0, y: 0 },
    { key: 'n', x: 20, y: 0 },
    { key: 'e1', x: 40, y: 0 },
    { key: 'a1o', x: 0, y: 40 },
    { key: 'a1u', x: 20, y: 40 },
  ];
}
['merker', 'wirft', 'meldet'].forEach(function (name) {
  PlanBibliothek.ergaenze('test_' + name, {
    gruppe: 'Sonstiges',
    name: 'Testattrappe ' + name,
    rolle: 'inneres',
    anschluesse: klemmen(),
    inneres: name,
    versorgung: { leiter: 'l', neutral: 'n' },
    eingaenge: ['e1'],
    ausgaenge: [ ['a1o', 'a1u'] ],
  });
});
function verhalten(erzeuge) {
  return {
    erzeuge: erzeuge,
    schritt: function (zustand, ein) { return { zustand: zustand, aus: [ein[0]], stabil: true }; },
    schluessel: function (zustand) { return 'x'; },
    ereignisse: function (zustand) { return []; },
  };
}
PlanSim.registriereInneres('merker', verhalten(function (daten) { return { fehler: [], zustand: { n: 1 } }; }));
PlanSim.registriereInneres('wirft', verhalten(function (daten) { throw new Error('kaputt'); }));
PlanSim.registriereInneres('meldet', verhalten(function (daten) { return { fehler: ['Das geht nicht.'] }; }));
''';

const _namen = ['__proto__', 'constructor', 'toString', 'hasOwnProperty'];

/// Ein Plan, in dem Schiene L1, Schiene N, der Merker und der Taster die Kennungen
/// [l], [n], [merker] und [taster] tragen: Der Taster `S1` legt L1 an den
/// Eingang, hinter dem Ausgang liegt die Leuchte `P1`.
Map<String, Object?> _merkerPlan(
  String l,
  String n,
  String merker,
  String taster,
) => {
  'bauteile': [
    {
      'id': l,
      'typ': 'schiene',
      'leiter': 'L1',
      'x': 3000,
      'y': 200,
      'laenge': 10,
    },
    {
      'id': n,
      'typ': 'schiene',
      'leiter': 'N',
      'x': 3000,
      'y': 250,
      'laenge': 10,
    },
    {'id': merker, 'typ': 'test_merker', 'bmk': 'K9', 'x': 0, 'y': 0},
    {'id': taster, 'typ': 'taster_s', 'bmk': 'S1', 'x': 300, 'y': 0},
    {'id': 'P', 'typ': 'leuchte', 'bmk': 'P1', 'x': 500, 'y': 0},
  ],
  'leitungen': [
    {'id': 'w1', 'von': l, 'nach': '$merker.l'},
    {'id': 'w2', 'von': n, 'nach': '$merker.n'},
    {'id': 'w3', 'von': l, 'nach': '$taster.o'},
    {'id': 'w4', 'von': '$taster.u', 'nach': '$merker.e1'},
    {'id': 'w5', 'von': l, 'nach': '$merker.a1o'},
    {'id': 'w6', 'von': '$merker.a1u', 'nach': 'P.o'},
    {'id': 'w7', 'von': 'P.u', 'nach': n},
  ],
};

/// Zwei Schienen und eine Leuchte zwischen ihnen, als Ausgangspunkt für
/// Eingaben, die verändert werden.
Map<String, Object?> _lampe() =>
    (PlanSkizze()
          ..alleSchienen()
          ..bauteil('P', 'leuchte', 'P1')
          ..kette(['L1', 'P.o'])
          ..kette(['P.u', 'N']))
        .plan;

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden(zusatz: _attrappen));
  tearDownAll(() => kern.freigeben());

  List<Map<String, Object?>> bauteile(Map<String, Object?> s) =>
      (s['bauteile']! as List).cast();
  List<Map<String, Object?>> leitungen(Map<String, Object?> s) =>
      (s['leitungen']! as List).cast();

  Map<String, Object?> plan(void Function(Map<String, Object?> s) aendere) {
    final s = _lampe();
    aendere(s);
    return s;
  }

  group('Grenzen der Eingabe (lies)', () {
    test('eine Zahl wie 1e20 ist keine gültige Lage, Länge oder Punkt', () {
      for (final aendere in <void Function(Map<String, Object?>)>[
        (s) => bauteile(s).last['x'] = 1e20,
        (s) => bauteile(s).last['y'] = 100010,
        (s) => bauteile(s).first['laenge'] = 1e20,
        (s) => leitungen(s).first
          ..remove('von')
          ..remove('nach')
          ..['punkte'] = [
            [0, 0],
            [1e20, 0],
          ],
      ]) {
        expect(kern.fehler(plan(aendere)), isNotEmpty);
      }
    });

    test('die Grenze selbst ist gültig', () {
      expect(kern.fehler(plan((s) => bauteile(s).last['x'] = 100000)), isEmpty);
      expect(
        kern.fehler(plan((s) => bauteile(s).last['x'] = -100000)),
        isEmpty,
      );
      expect(
        kern.fehler(plan((s) => bauteile(s).last['x'] = -100010)),
        isNotEmpty,
      );
    });

    test(
      'eine Kennung mit Punkt, Leerraum oder Sonderzeichen ist ein Fehler',
      () {
        for (final id in ['a.b', 'a b', 'a/b', 'ä']) {
          final f = kern.fehler(plan((s) => bauteile(s).last['id'] = id));
          expect(f.any((x) => x.contains('„$id“')), isTrue, reason: id);
          final g = kern.fehler(plan((s) => leitungen(s).first['id'] = id));
          expect(g.any((x) => x.contains('„$id“')), isTrue, reason: id);
        }
        final mitText = plan(
          (s) =>
              bauteile(s).add({'id': 'Q_1-b', 'typ': 'text', 'x': 0, 'y': 0}),
        );
        expect(kern.fehler(mitText), isEmpty);
      },
    );

    test('eine gedrehte Schiene ist ein Fehler', () {
      final f = kern.fehler(plan((s) => bauteile(s).first['dreh'] = 90));
      expect(f.single, contains('Eine Schiene liegt waagerecht'));
      expect(kern.fehler(plan((s) => bauteile(s).first['dreh'] = 0)), isEmpty);
    });
  });

  group('Kennungen wie __proto__ sind Kennungen wie jede andere', () {
    for (var k = 0; k < _namen.length; k++) {
      final l = _namen[k];
      final n = _namen[(k + 1) % 4];
      final merker = _namen[(k + 2) % 4];
      final taster = _namen[(k + 3) % 4];

      test('Schienen $l und $n, Merker $merker, Taster $taster', () {
        final p = _merkerPlan(l, n, merker, taster);
        expect(kern.fehler(p), isEmpty);
        final netze = kern.netze(p);
        expect((netze['schiene']! as Map).keys, containsAll([l, n]));
        expect((netze['anschluss']! as Map).keys, contains('$merker.l'));

        final anlage = kern.uebersetze(null, p);
        expect((anlage['fehler'] as List), isEmpty);
        final lauf = kern.einschalten(anlage);
        expect(lauf.fehlerhaft, isFalse);
        expect(lauf.leuchtet('P1'), isFalse);
        expect((lauf.zustand['inneres'] as Map).keys, [merker]);
        lauf.kippe('S1');
        expect(lauf.leuchtet('P1'), isTrue);
        final anzeige = lauf.anzeige;
        expect(
          ((anzeige['innenleben'] as Map)[merker] as Map)['versorgt'],
          isTrue,
        );
        expect(((anzeige['kontakte'] as Map)[taster] as List), [true]);
        expect((anzeige['inneres'] as Map).keys, [merker]);
        expect(
          kern.rufe('PlanSim.zustandsSchluessel', [anlage, lauf.zustand]),
          isA<String>(),
        );
        lauf.kippe('S1');
        expect(lauf.leuchtet('P1'), isFalse);
      });
    }

    test('die Namen ohne Prototyp: ein fehlender Eintrag ist keiner', () {
      final p = _merkerPlan('L', 'N', 'constructor', 'T');
      final lauf = kern.einschalten(kern.uebersetze(null, p));
      final z = lauf.zustand;
      (z['inneres'] as Map).clear();
      final r = kern.rufe('PlanSim.schritt', [
        lauf.anlage,
        z,
        {'art': 'eingang', 'liste': 'bet', 'i': 0},
      ]);
      expect((r as Map)['fehler'], isA<String>());
    });
  });

  group('Ergebnisse gehören dem Aufrufer nicht', () {
    Lauf merker() => kern.einschalten(
      kern.uebersetze(null, _merkerPlan('L', 'N', 'K', 'T')),
    );

    test('Verändern von anzeige ändert kein späteres Ergebnis', () {
      final l = merker();
      l.kippe('S1');
      final r = kern.rufe(
        '''((a, z) => {
          const vorher = JSON.stringify(PlanSim.anzeige(a, z));
          const x = PlanSim.anzeige(a, z);
          x.diagnosen.push({ kennzeichen: 'X', text: 'Y' });
          x.netze.push([]);
          x.netze[0].push('Z');
          x.betriebsmittel.push({});
          x.kontakte.T.push(false);
          x.inneres.K.aus[0] = 7;
          x.inneres.K.zustand.n = 99;
          x.innenleben.K.ein.push(5);
          x.ereignisse.push({});
          const y = PlanSim.anzeige(a, z);
          return { gleich: JSON.stringify(y) === vorher, zustand: z.inneres.K.zustand.n };
        })''',
        [l.anlage, l.zustand],
      );
      expect((r as Map)['gleich'], isTrue);
      expect(r['zustand'], 1);
    });

    test('das Ergebnis von auswerten ist eingefroren und wird gehalten', () {
      final l = merker();
      final r = kern.rufe(
        '''((a, z) => {
          const st = { bet: z.bet, ausg: z.ausg, an: z.an, aus: z.inneres.K.aus };
          const r = PlanSim.auswerten(a, st);
          const tief = Object.isFrozen(r) && Object.isFrozen(r.potentiale) &&
            Object.isFrozen(r.potentiale[0]) && Object.isFrozen(r.erregt) && Object.isFrozen(r.innere[0]);
          return { tief: tief, gleich: PlanSim.auswerten(a, st) === r };
        })''',
        [l.anlage, l.zustand],
      );
      expect(r, {'tief': true, 'gleich': true});
    });

    test('auswerten, einschalten und schritt arbeiten mit einer eingefrorenen Anlage', () {
      final anlage = kern.uebersetze(null, _merkerPlan('L', 'N', 'K', 'T'));
      final r = kern.rufe(
        '''((a) => {
          const friere = (o) => {
            if (o !== null && typeof o === 'object' && !Object.isFrozen(o)) {
              Object.freeze(o);
              Object.keys(o).forEach((k) => friere(o[k]));
            }
          };
          friere(a);
          const e = PlanSim.einschalten(a, { bet: [0] });
          const s = PlanSim.schritt(a, e.zustand, { art: 'eingang', liste: 'bet', i: 0 });
          const st = { bet: s.zustand.bet, ausg: [], an: [], aus: s.zustand.inneres.K.aus };
          return { stabil: s.stabil, an: PlanSim.anzeige(a, s.zustand).betriebsmittel.map((b) => b.leuchtet),
            erregt: PlanSim.auswerten(a, st).leuchtet };
        })''',
        [anlage],
      );
      expect((r as Map)['stabil'], isTrue);
      expect(r['an'], contains(true));
      expect(r['erregt'], contains(1));
    });
  });

  group('Diagnosen sind nicht Teil der Auswertung', () {
    test(
      'auswerten hat kein Feld diagnosen, die Funktion diagnosen die Liste',
      () {
        final anlage = kern.uebersetze(
          null,
          (PlanSkizze()
                ..alleSchienen()
                ..bauteil('P', 'leuchte', 'P1')
                ..kette(['L1', 'P.o']))
              .plan,
        );
        final stellung = {
          'bet': <int>[],
          'ausg': <int>[],
          'an': <int>[],
          'aus': <int>[],
        };
        expect(
          (kern.rufe('PlanSim.auswerten', [anlage, stellung]) as Map)
              .containsKey('diagnosen'),
          isFalse,
        );
        final d = kern.rufe('PlanSim.diagnosen', [anlage, stellung]) as List;
        expect((d.single as Map)['kennzeichen'], 'P1');
        expect((d.single as Map)['text'], contains('Rückleiter fehlt'));
        final l = kern.einschalten(anlage);
        expect(l.anzeige['diagnosen'], d);
      },
    );

    test(
      'ein Rückleiter an N und PE zugleich bekommt eine eigene Diagnose',
      () {
        final anlage = kern.uebersetze(
          null,
          (PlanSkizze()
                ..alleSchienen()
                ..bauteil('P', 'leuchte', 'P1')
                ..kette(['L1', 'P.o'])
                ..kette(['P.u', 'N'])
                ..kette(['P.u', 'PE']))
              .plan,
        );
        final a = kern.auswerten(anlage);
        expect(a.leuchtet('P1'), isFalse);
        expect(a.diagnosen('P1'), ['Der Rückleiter N ist mit PE verbunden.']);
      },
    );
  });

  group('Prüfung an der Grenze der öffentlichen Funktionen', () {
    late Map<String, Object?> anlage;
    late Map<String, Object?> zustand;

    setUp(() {
      anlage = kern.uebersetze(null, _merkerPlan('L', 'N', 'K', 'T'));
      zustand = kern.einschalten(anlage).zustand;
    });

    bool istFehler(Object? r) =>
        r is Map && r['fehler'] is String && !r.containsKey('zustand');

    Map<String, Object?> kopie(Map<String, Object?> z) =>
        (kern.rufe('JSON.parse', [
          kern.rufe('JSON.stringify', [z]),
        ]) as Map).cast();

    List<Map<String, Object?>> kaputteZustaende() {
      final liste = <Map<String, Object?>>[];
      void mit(void Function(Map<String, Object?> z) aendere) {
        final z = kopie(zustand);
        aendere(z);
        liste.add(z);
      }

      mit((z) => z['bet'] = ['0']);
      mit((z) => z['bet'] = [false]);
      mit((z) => z['bet'] = <int>[]);
      mit((z) => z['bet'] = [2]);
      mit((z) => z['ausg'] = [1]);
      mit((z) => z['an'] = [0]);
      mit((z) => z['ks'] = '0');
      mit((z) => z.remove('ks'));
      mit((z) => z['inneres'] = <String, Object?>{});
      mit((z) => z.remove('inneres'));
      mit((z) => ((z['inneres'] as Map)['K'] as Map)['aus'] = ['1']);
      mit((z) => ((z['inneres'] as Map)['K'] as Map).remove('zustand'));
      return liste;
    }

    test(
      'schritt, ereignisse, anzeige und zustandsSchluessel antworten gleich',
      () {
        for (final z in kaputteZustaende()) {
          expect(
            istFehler(
              kern.rufe('PlanSim.schritt', [
                anlage,
                z,
                {'art': 'eingang', 'liste': 'bet', 'i': 0},
              ]),
            ),
            isTrue,
            reason: '$z',
          );
          expect(
            istFehler(kern.rufe('PlanSim.ereignisse', [anlage, z])),
            isTrue,
            reason: '$z',
          );
          expect(
            istFehler(kern.rufe('PlanSim.anzeige', [anlage, z])),
            isTrue,
            reason: '$z',
          );
          expect(
            istFehler(kern.rufe('PlanSim.zustandsSchluessel', [anlage, z])),
            isTrue,
            reason: '$z',
          );
        }
      },
    );

    test('die Fehlerwerte sind von den Ergebnissen zu unterscheiden', () {
      expect(kern.rufe('PlanSim.ereignisse', [anlage, zustand]), isA<List>());
      expect(
        kern.rufe('PlanSim.zustandsSchluessel', [anlage, zustand]),
        isA<String>(),
      );
      expect(
        (kern.rufe('PlanSim.anzeige', [anlage, zustand]) as Map).containsKey(
          'fehler',
        ),
        isFalse,
      );
      expect(
        kern.rufe('PlanSim.ereignisse', [
          anlage,
          kopie(zustand)..['bet'] = ['0'],
        ]),
        isA<Map>(),
      );
    });

    test('eine Anlage, die keine ist, wird von jeder Funktion gemeldet', () {
      for (final falsch in [null, 5, 'x', <Object?>[], <String, Object?>{}]) {
        for (final f in ['ereignisse', 'anzeige', 'zustandsSchluessel']) {
          expect(
            istFehler(kern.rufe('PlanSim.$f', [falsch, zustand])),
            isTrue,
            reason: '$f $falsch',
          );
        }
        expect(
          istFehler(kern.rufe('PlanSim.einschalten', [falsch, null])),
          isTrue,
        );
        expect(
          istFehler(kern.rufe('PlanSim.schritt', [falsch, zustand, {}])),
          isTrue,
        );
        expect(
          istFehler(
            kern.rufe('PlanSim.auswerten', [
              falsch,
              {'bet': [], 'ausg': [], 'an': [], 'aus': []},
            ]),
          ),
          isTrue,
        );
      }
    });

    test('einschalten prüft start', () {
      for (final start in [
        {
          'bet': ['1'],
        },
        {
          'bet': [true],
        },
        {
          'bet': [1, 0],
        },
        {'bet': 1},
        5,
      ]) {
        expect(
          istFehler(kern.rufe('PlanSim.einschalten', [anlage, start])),
          isTrue,
          reason: '$start',
        );
      }
      for (final start in [
        null,
        <String, Object?>{},
        {
          'bet': [1],
        },
      ]) {
        final r = kern.rufe('PlanSim.einschalten', [anlage, start]);
        expect((r as Map)['stabil'], isTrue, reason: '$start');
      }
    });

    test('auswerten verlangt Listen aus 0 und 1 in der Länge der Anlage', () {
      final gut = {
        'bet': [0],
        'ausg': <int>[],
        'an': <int>[],
        'aus': [0],
      };
      expect(istFehler(kern.rufe('PlanSim.auswerten', [anlage, gut])), isFalse);
      for (final aendere in <void Function(Map<String, Object?>)>[
        (s) => s['bet'] = ['0'],
        (s) => s['bet'] = <int>[],
        (s) => s['aus'] = <int>[],
        (s) => s.remove('aus'),
        (s) => s['an'] = [1],
      ]) {
        final s = Map<String, Object?>.of(gut);
        aendere(s);
        expect(
          istFehler(kern.rufe('PlanSim.auswerten', [anlage, s])),
          isTrue,
          reason: '$s',
        );
      }
      expect(istFehler(kern.rufe('PlanSim.auswerten', [anlage, null])), isTrue);
    });
  });

  group('Bauteile mit Innenleben melden sich selbst', () {
    Map<String, Object?> mit(String typ) =>
        (PlanSkizze()
              ..alleSchienen()
              ..bauteil('K', typ, 'K9')
              ..kette(['L1', 'K.l'])
              ..kette(['N', 'K.n']))
            .plan;

    test(
      'eine Ausnahme aus erzeuge ist ein Programmierfehler und kommt durch',
      () {
        expect(
          () => kern.uebersetze(null, mit('test_wirft')),
          throwsA(isA<StateError>()),
        );
      },
    );

    test(
      'die Fehler aus erzeuge kommen vor dem fehlenden Zustand, mit dem Namen',
      () {
        final a = kern.uebersetze(null, mit('test_meldet'));
        expect(a['fehler'], ['K9 (Testattrappe meldet): Das geht nicht.']);
      },
    );

    test('ein Name, der schon angemeldet ist, wirft', () {
      expect(
        () => kern.rufe('''(() => PlanSim.registriereInneres('merker', {
            erzeuge: () => ({ fehler: [], zustand: 1 }), schritt: () => null,
            schluessel: () => '', ereignisse: () => [],
          }))'''),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Meldungen', () {
    List<String> fehler(void Function(Map<String, Object?> s) aendere) =>
        kern.fehler(plan(aendere));

    test(
      'das Ende einer Leitung heißt „Das Ende“, der Anfang „Der Anfang“',
      () {
        for (final falsch in ['a..b', 'P', 'W9', 'X.o']) {
          final f = fehler((s) => leitungen(s).first['nach'] = falsch);
          expect(f.single, contains(': Das Ende '), reason: falsch);
          expect(f.single, isNot(contains('Der Ende')));
          final g = fehler((s) => leitungen(s).first['von'] = falsch);
          expect(g.single, contains(': Der Anfang '), reason: falsch);
        }
      },
    );

    test('ein Text, der kein Text ist, und Objekte statt Listen', () {
      final f = fehler((s) => bauteile(s).last['text'] = 5);
      expect(f.single, isNot(contains('Der Text muss ein Text sein')));
      expect(f.single, contains('„text“'));
      final g = fehler((s) => bauteile(s).last['anschluesse'] = 5);
      expect(g.single, isNot(contains('Liste')));
      final h = fehler((s) => bauteile(s).last['lage'] = 5);
      expect(h.single, isNot(contains('Liste')));
    });

    test('Eingang und Zeitablauf, die es nicht gibt, ohne interne Namen', () {
      final l = kern.einschalten(
        kern.uebersetze(null, _merkerPlan('L', 'N', 'K', 'T')),
      );
      final a = l.ereignis({'art': 'eingang', 'liste': 'bet', 'i': 99});
      expect(a['fehler'], startsWith('Den Eingang 99 gibt es'));
      expect(a['fehler'], contains('Betätigungen'));
      expect(a['fehler'], isNot(contains('bet')));
      final b = l.ereignis({'art': 'eingang', 'liste': 'ausg', 'i': 99});
      expect(b['fehler'], contains('Schutzorgane'));
      expect(b['fehler'], isNot(contains('ausg')));
      final c = l.ereignis({'art': 'eingang', 'liste': 'xyz', 'i': 0});
      expect(
        c['fehler'],
        allOf(isNot(contains('bet')), isNot(contains('ausg'))),
      );
      final d = l.ereignis({'art': 'zeit', 'k': 99});
      expect(d['fehler'], contains('Nummer 99'));
    });

    test('ein Zeitablauf, der nicht aussteht, nennt das Relais', () {
      final l = kern.einschalten(
        kern.uebersetze(null, zeitrelais('anzug').plan),
      );
      expect(l.zeit('K1')['fehler'], contains('K1'));
    });
  });

  group('Bibliothek', () {
    bool richtig(String typ, String paar, Object? kontext) =>
        kern.rufe('PlanBibliothek.paarRichtig', [typ, paar, kontext]) as bool;

    test('ein verzögerter Kontakt am Motorschutzrelais hat keine eigene Bezeichnung', () {
      final regeln = kern.rufe('(() => PlanBibliothek.ANSCHLUSSREGELN)') as Map;
      expect(
        ((regeln['hilfs_verzoegert'] as Map)['besonders'] as Map),
        isEmpty,
      );
      expect(
        richtig('oeffner_anzug', '15-16', {'antrieb': 'motorschutzrelais'}),
        isTrue,
      );
    });

    test('Namen wie constructor als Art sind keine besondere Regel', () {
      expect(
        richtig('schliesser', '13-14', {'antrieb': 'constructor'}),
        isTrue,
      );
      expect(richtig('schliesser', '13-14', {'antrieb': '__proto__'}), isTrue);
    });
  });
}
