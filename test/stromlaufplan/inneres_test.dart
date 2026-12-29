import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

/// Die Testattrappe für die Naht zu Bauteilen mit Innenleben (ADR 0020): ein
/// Stromstoßrelais mit zwei Kanälen. Eingang i schaltet Ausgang i
/// bei einer steigenden Flanke um; der Zustand hält die Ausgänge und die
/// letzten Eingänge. Die Attrappe verändert den Zustand, den sie bekommt, absichtlich
/// an Ort und Stelle: Der Kern muss ihr eine Kopie geben.
///
/// Dazu eine Attrappe mit Zeit (`test_zeit`): Ausgang 0 folgt Eingang 0 und
/// fällt 5 s später ab, Ausgang 1 folgt ihrer Schaltuhr, die in jedem Abschnitt
/// von 10 s in der zweiten Hälfte 1 ist (`inneres.impuls`: nur ein Impuls bei
/// deren Beginn). Sie braucht keinen Zeitkern.
///
/// Anschlüsse: Versorgung `l` und `n`, Eingänge `e1` und `e2`, Ausgangskontakte
/// `a1o`-`a1u` und `a2o`-`a2u`. Die Lagen sind verschieden und liegen innerhalb
/// von 100 Pixeln, damit die Skizze keine Anschlüsse zusammenfallen lässt.
const _attrappe = r'''
PlanBibliothek.ergaenze('test_stromstoss', {
  gruppe: 'Sonstiges',
  name: 'Stromstoßrelais (Testattrappe)',
  rolle: 'inneres',
  anschluesse: [
    { key: 'l', x: 0, y: 0 },
    { key: 'n', x: 20, y: 0 },
    { key: 'e1', x: 40, y: 0 },
    { key: 'e2', x: 60, y: 0 },
    { key: 'a1o', x: 0, y: 40 },
    { key: 'a1u', x: 20, y: 40 },
    { key: 'a2o', x: 40, y: 40 },
    { key: 'a2u', x: 60, y: 40 },
  ],
  inneres: 'stromstoss',
  versorgung: { leiter: 'l', neutral: 'n' },
  eingaenge: ['e1', 'e2'],
  ausgaenge: [ ['a1o', 'a1u'], ['a2o', 'a2u'] ],
});
PlanBibliothek.ergaenze('test_ohne_verhalten', {
  gruppe: 'Sonstiges',
  name: 'Bauteil ohne angemeldetes Verhalten',
  rolle: 'inneres',
  anschluesse: [
    { key: 'l', x: 0, y: 0 },
    { key: 'n', x: 20, y: 0 },
  ],
  inneres: 'gibt_es_nicht',
  versorgung: { leiter: 'l', neutral: 'n' },
  eingaenge: [],
  ausgaenge: [],
});
PlanSim.registriereInneres('stromstoss', {
  erzeuge: function (daten) {
    if (daten && daten.fehler) return { fehler: [daten.fehler], zustand: null };
    return { fehler: [], zustand: { aus: [0, 0], letzte: [0, 0] } };
  },
  schritt: function (zustand, ein) {
    for (let i = 0; i < 2; i++) {
      if (ein[i] === 1 && zustand.letzte[i] === 0) zustand.aus[i] = zustand.aus[i] === 1 ? 0 : 1;
    }
    zustand.letzte = ein.slice();
    return { zustand: zustand, aus: zustand.aus.slice(), stabil: true };
  },
  schluessel: function (zustand) {
    return JSON.stringify(zustand);
  },
  ereignisse: function (zustand) {
    return [];
  },
});
PlanBibliothek.ergaenze('test_zeit', Object.assign({}, PlanBibliothek.eintrag('test_stromstoss'), {
  inneres: 'zeitprobe',
}));
PlanSim.registriereInneres('zeitprobe', {
  erzeuge: function (daten) {
    return { zeit: true, zustand: { impuls: !!(daten && daten.impuls), aus: [0, 0], bis: null } };
  },
  schritt: function (zustand, ein, umwelt) {
    if (ein[0] === 1) {
      zustand.aus[0] = 1;
      zustand.bis = null;
    } else if (zustand.aus[0] === 1 && zustand.bis === null) {
      zustand.bis = umwelt.zeit + 5000;
    }
    zustand.aus[1] = umwelt.uhr[0];
    return { zustand: zustand, aus: zustand.aus.slice(), stabil: true };
  },
  schluessel: function (z) {
    return z.aus.join('') + (z.bis === null ? '' : 'l');
  },
  ereignisse: function (z) {
    return z.bis === null ? [] : [{ b: 0, kennung: 'T1', frist: z.bis, art: 'aus' }];
  },
  laeuftAb: function (z) {
    z.aus[0] = 0;
    z.bis = null;
    return { zustand: z };
  },
  uhren: function (z, ms) {
    return [!z.impuls && ms % 10000 >= 5000 ? 1 : 0];
  },
  naechsterSchaltpunkt: function (z, ms) {
    let bei = ms - (ms % 5000) + 5000;
    if (z.impuls && bei % 10000 !== 5000) bei += 5000;
    return { bei: bei, impuls: [z.impuls ? 1 : 0] };
  },
  uhrGraph: function (zustaende) {
    const starts = [zustaende.map(function () { return [0]; })];
    const folgen = {};
    folgen[zustaende.map(function () { return '0'; }).join(',')] = [];
    return { starts: starts, folgen: folgen };
  },
});
''';

/// Das Stromstoßrelais K9 (Kennung `K`) an L1 und N. Taster S1 liegt an Eingang
/// 0, Taster S2 an Eingang 1; hinter Ausgang 0 liegt die Leuchte P1, hinter
/// Ausgang 1 die Leuchte P2. Mit [sicherung] liegt die Sicherung F1 in der
/// Zuleitung der Versorgung, mit [neutralSchalter] der Schalter S9 im Neutralleiter.
PlanSkizze stromstossplan({
  bool sicherung = false,
  bool neutralSchalter = false,
}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('K', 'test_stromstoss', 'K9')
    ..bauteil('S1', 'taster_s', 'S1')
    ..bauteil('S2', 'taster_s', 'S2')
    ..bauteil('P1', 'leuchte', 'P1')
    ..bauteil('P2', 'leuchte', 'P2');
  if (sicherung) {
    s
      ..bauteil('F', 'sicherung1', 'F1')
      ..kette(['L1', 'F.o1'])
      ..kette(['F.u1', 'K.l']);
  } else {
    s.kette(['L1', 'K.l']);
  }
  if (neutralSchalter) {
    s
      ..bauteil('W', 'schalter_s', 'S9')
      ..kette(['N', 'W.o'])
      ..kette(['W.u', 'K.n']);
  } else {
    s.kette(['N', 'K.n']);
  }
  s
    ..kette(['L1', 'S1.o'])
    ..kette(['S1.u', 'K.e1'])
    ..kette(['L1', 'S2.o'])
    ..kette(['S2.u', 'K.e2'])
    ..kette(['L1', 'K.a1o'])
    ..kette(['K.a1u', 'P1.o'])
    ..kette(['P1.u', 'N'])
    ..kette(['L1', 'K.a2o'])
    ..kette(['K.a2u', 'P2.o'])
    ..kette(['P2.u', 'N']);
  return s;
}

/// Der Ausgang von K im Zustand eines Laufs.
List<int> _aus(Lauf l) =>
    (((l.zustand['inneres'] as Map)['K'] as Map)['aus'] as List).cast();

Map<String, Object?> _innenleben(Lauf l) =>
    ((l.anzeige['innenleben'] as Map)['K'] as Map).cast();

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden(zusatz: _attrappe));
  tearDownAll(() => kern.freigeben());

  Lauf lauf(PlanSkizze s) => kern.einschalten(kern.uebersetze(null, s.plan));

  test('ohne Funktion für die Signale gibt es keine', () {
    final plan = stromstossplan().plan;
    final l = kern.einschalten(kern.uebersetze(null, plan));
    final k = (plan['bauteile'] as List).cast<Map>().firstWhere(
      (b) => b['id'] == 'K',
    );
    expect(kern.rufe('PlanSim.werteInneres', [k, l.anzeige]), isNull);
  });

  group('Durchlauf', () {
    test('ohne Versorgung wirkt kein Eingang', () {
      final l = lauf(stromstossplan(neutralSchalter: true));
      expect(_innenleben(l)['versorgt'], isFalse);
      l.tippe('S1');
      expect(l.leuchtet('P1'), isFalse);
      expect(_aus(l), [0, 0]);
      l.kippe('S1');
      expect(_innenleben(l)['ein'], [0, 0], reason: 'Eingänge ohne Versorgung');
      l.kippe('S1');
      l.kippe('S9');
      expect(_innenleben(l)['versorgt'], isTrue);
      expect(l.leuchtet('P1'), isFalse);
      l.tippe('S1');
      expect(l.leuchtet('P1'), isTrue);
    });

    test('ein Tastendruck schließt den Ausgangskontakt, der zweite öffnet', () {
      final l = lauf(stromstossplan());
      expect(l.leuchtet('P1'), isFalse);
      l.kippe('S1');
      expect(_innenleben(l)['ein'], [1, 0]);
      expect(l.leuchtet('P1'), isTrue);
      expect(_aus(l), [1, 0]);
      l.kippe('S1');
      expect(l.leuchtet('P1'), isTrue, reason: 'Loslassen ändert nichts');
      l.kippe('S1');
      expect(l.leuchtet('P1'), isFalse, reason: 'zweiter Druck');
      l.kippe('S1');
      expect(l.leuchtet('P1'), isFalse);
      expect(l.leuchtet('P2'), isFalse);
      l.tippe('S2');
      expect(l.leuchtet('P2'), isTrue);
      expect(l.leuchtet('P1'), isFalse);
      expect(l.stabil, isTrue);
    });

    test('der Zustand erscheint unverändert in der Anzeige', () {
      final l = lauf(stromstossplan());
      l.kippe('S1');
      final a = l.anzeige;
      expect(a['inneres'], l.zustand['inneres']);
      expect((a['inneres'] as Map)['K'], {
        'zustand': {
          'aus': [1, 0],
          'letzte': [1, 0],
        },
        'aus': [1, 0],
      });
      expect(_innenleben(l), {
        'versorgt': true,
        'ein': [1, 0],
        'aus': [1, 0],
      });
    });

    test('eine Spule hinter dem Ausgang zieht an', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('K', 'test_stromstoss', 'K9')
        ..bauteil('S1', 'taster_s', 'S1')
        ..bauteil('A', 'spule', 'Q1')
        ..kette(['L1', 'K.l'])
        ..kette(['N', 'K.n'])
        ..kette(['L1', 'S1.o'])
        ..kette(['S1.u', 'K.e1'])
        ..kette(['L1', 'K.a1o'])
        ..kette(['K.a1u', 'A.o'])
        ..kette(['A.u', 'N']);
      final l = lauf(s);
      expect(l.angezogen('Q1'), isFalse);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      expect(l.durchlaeufe, greaterThan(1));
    });
  });

  group('Versorgung', () {
    test('fällt sie aus, öffnen die Ausgänge und der Zustand beginnt neu', () {
      final l = lauf(stromstossplan(sicherung: true));
      l.tippe('S1');
      expect(l.leuchtet('P1'), isTrue);
      l.kippe('F1', schutz: true);
      expect(_innenleben(l)['versorgt'], isFalse);
      expect(_aus(l), [0, 0]);
      expect(l.leuchtet('P1'), isFalse);
      expect(((l.zustand['inneres'] as Map)['K'] as Map)['zustand'], {
        'aus': [0, 0],
        'letzte': [0, 0],
      }, reason: 'ohne Strom vergisst das Bauteil');
      l.kippe('F1', schutz: true);
      expect(l.leuchtet('P1'), isFalse, reason: 'es beginnt von vorn');
      l.tippe('S1');
      expect(l.leuchtet('P1'), isTrue, reason: 'ein Druck schaltet ein');
    });

    test('ein Taster, der beim Wiederkehren gedrückt ist, schaltet ein', () {
      final l = lauf(stromstossplan(sicherung: true));
      l.kippe('F1', schutz: true);
      l.kippe('S1');
      expect(l.leuchtet('P1'), isFalse);
      l.kippe('F1', schutz: true);
      expect(l.leuchtet('P1'), isTrue);
    });
  });

  group('Stabilität und Überlappung', () {
    test('ein Bauteil, das sich selbst die Versorgung nimmt, schwingt', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('K', 'test_stromstoss', 'K9')
        ..bauteil('A', 'spule', 'Q1')
        ..bauteil('O', 'oeffner', 'Q1')
        ..kette(['L1', 'K.l'])
        ..kette(['K.n', 'O.o'])
        ..kette(['O.u', 'N'])
        ..kette(['L1', 'K.e1'])
        ..kette(['L1', 'K.a1o'])
        ..kette(['K.a1u', 'A.o'])
        ..kette(['A.u', 'N']);
      final l = lauf(s);
      expect(l.stabil, isFalse);
      expect(l.schwingend, containsAll(['K9', 'Q1']));
    });

    test('ein Bauteil mit Innenleben kann um die Wette schalten', () {
      // S1 legt das Schütz an und über dessen Öffner den Eingang 1: Schaltet
      // das Schütz zuerst, sieht K9 die Flanke nie.
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('W', 'schalter_s', 'S1')
        ..bauteil('K', 'test_stromstoss', 'K9')
        ..bauteil('O', 'oeffner', 'Q1')
        ..bauteil('A', 'spule', 'Q1')
        ..bauteil('P', 'leuchte', 'P1')
        ..kette(['L1', 'K.l'])
        ..kette(['N', 'K.n'])
        ..kette(['L1', 'W.o'])
        ..kette(['W.u', 'O.o'])
        ..kette(['O.u', 'K.e1'])
        ..kette(['W.u', 'A.o'])
        ..kette(['A.u', 'N'])
        ..kette(['L1', 'K.a1o'])
        ..kette(['K.a1u', 'P.o'])
        ..kette(['P.u', 'N']);
      final anlage = kern.uebersetze(null, s.plan);
      final r = kern.einschalten(anlage).alleEndstaende('S1');
      expect(r['schwingen'], isNull);
      expect(r['endstaende'], hasLength(2));
      final leuchtet = {
        for (final i in [1, 2])
          (kern.einschalten(anlage)..kippe('S1', endstand: i)).leuchtet('P1'),
      };
      expect(leuchtet, {true, false});
      final l = kern.einschalten(anlage)..kippe('S1');
      expect(l.letztes['wettlauf'], [
        {'art': 'umschalten', 'bm': null, 'inneres': 0, 'name': 'K9'},
        {'art': 'anziehen', 'bm': 1, 'inneres': null, 'name': 'Q1'},
      ]);
    });

    test('zwei Ausgänge, die in einem Durchlauf tauschen, werden geprüft', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('K', 'test_stromstoss', 'K9')
        ..bauteil('S1', 'taster_s', 'S1')
        ..bauteil('T1', 'taster_s', 'S2')
        ..bauteil('T2', 'taster_s', 'S2')
        ..kette(['L1', 'K.l'])
        ..kette(['N', 'K.n'])
        ..kette(['L1', 'S1.o'])
        ..kette(['S1.u', 'K.e1'])
        ..kette(['L1', 'T1.o'])
        ..kette(['T1.u', 'K.e1'])
        ..kette(['L1', 'T2.o'])
        ..kette(['T2.u', 'K.e2'])
        ..kette(['L1', 'K.a1o'])
        ..kette(['L2', 'K.a2o'])
        ..draht('K.a1u', 'K.a2u');
      final l = lauf(s);
      l.tippe('S1');
      expect(_aus(l), [1, 0]);
      expect(l.ks, isFalse);
      l.kippe('S2');
      expect(_aus(l), [0, 1]);
      expect(l.stabil, isTrue);
      expect(l.ks, isTrue, reason: 'beide Kontakte waren gleichzeitig zu');
      expect(l.anzeige['kurzschlussBleibt'], isFalse);
      l.kippe('S2');
      expect(l.ks, isFalse);
    });
  });

  group('Zustandsschlüssel', () {
    test('Zustände, die sich nur im Bauteil unterscheiden, haben andere', () {
      final l = lauf(stromstossplan());
      String schluessel(Map<String, Object?> z) =>
          kern.rufe('PlanSim.zustandsSchluessel', [l.anlage, z]) as String;
      final davor = schluessel(l.zustand);
      l.tippe('S1');
      final danach = schluessel(l.zustand);
      expect(danach, isNot(davor));

      final nurInnen = {
        ...l.zustand,
        'inneres': {
          'K': {
            'aus': [1, 0],
            'zustand': {
              'aus': [1, 0],
              'letzte': [1, 0],
            },
          },
        },
      };
      expect(schluessel(nurInnen), isNot(danach));
      expect(
        schluessel({...l.zustand, 'ks': 1 - (l.zustand['ks'] as int)}),
        danach,
        reason: 'ks gehört nicht zum Schlüssel',
      );
    });
  });

  group('Gültigkeit', () {
    test('ein Name, den niemand angemeldet hat, ist ein Fehler', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('X', 'test_ohne_verhalten', 'K7');
      final fehler = kern.uebersetze(null, s.plan)['fehler'] as List;
      expect(fehler.single, allOf(contains('K7'), contains('gibt_es_nicht')));
    });

    test('Fehler von erzeuge nennen das Bauteil', () {
      final s = stromstossplan();
      for (final b in (s.plan['bauteile'] as List).cast<Map>()) {
        if (b['id'] == 'K') b['inneres'] = {'fehler': 'Das Programm ist leer.'};
      }
      final fehler = kern.uebersetze(null, s.plan)['fehler'] as List;
      expect(
        fehler.single,
        allOf(contains('K9'), contains('Programm ist leer')),
      );
    });

    test('die Bibliothek prüft die Erklärung der Klemmen', () {
      expect(
        () => kern.rufe('PlanBibliothek.ergaenze', [
          'test_stromstoss',
          {'gruppe': 'Sonstiges', 'name': 'doppelt'},
        ]),
        throwsStateError,
      );
      expect(
        () => kern.rufe('PlanBibliothek.ergaenze', [
          'test_kaputt',
          {
            'gruppe': 'Sonstiges',
            'name': 'kaputt',
            'rolle': 'inneres',
            'inneres': 'x',
            'versorgung': {'leiter': 'o', 'neutral': 'gibt_es_nicht'},
            'eingaenge': <String>[],
            'ausgaenge': <Object>[],
          },
        ]),
        throwsStateError,
      );
      expect(kern.rufe('PlanBibliothek.eintrag', ['test_kaputt']), isNull);
    });
  });

  group('Schritt des Kerns', () {
    test('verändert den übergebenen Zustand nicht, auch nicht das Innere', () {
      final l = lauf(stromstossplan());
      final vorher = kern.rufe('JSON.stringify', [l.zustand]);
      final r = kern.rufe('PlanSim.schritt', [
        l.anlage,
        l.zustand,
        {'art': 'eingang', 'liste': 'bet', 'i': 0},
      ]);
      expect((r as Map)['zustand'], isNotNull);
      expect(kern.rufe('JSON.stringify', [l.zustand]), vorher);
      expect(
        (((l.zustand['inneres'] as Map)['K'] as Map)['zustand'] as Map)['aus'],
        [0, 0],
      );
    });

    test('der Kern kennt keine Zeitereignisse eines Bauteils', () {
      final l = lauf(stromstossplan());
      l.ereignis({
        'art': 'innen',
        'bauteil': 'K',
        'ereignis': <String, Object?>{},
      });
      expect(l.fehlerhaft, isTrue);
      expect(l.fehler, contains('Art des Ereignisses'));
      expect(l.ausstehend, isEmpty);
    });
  });

  group('Innenleben mit Zeit', () {
    PlanSkizze zeitplan() => PlanSkizze()
      ..alleSchienen()
      ..bauteil('K', 'test_zeit', 'K9')
      ..bauteil('W', 'schalter_s', 'S1')
      ..bauteil('P1', 'leuchte', 'P1')
      ..bauteil('P2', 'leuchte', 'P2')
      ..kette(['L1', 'K.l'])
      ..kette(['N', 'K.n'])
      ..kette(['L1', 'W.o'])
      ..kette(['W.u', 'K.e1'])
      ..kette(['L1', 'K.a1o'])
      ..kette(['K.a1u', 'P1.o'])
      ..kette(['P1.u', 'N'])
      ..kette(['L1', 'K.a2o'])
      ..kette(['K.a2u', 'P2.o'])
      ..kette(['P2.u', 'N']);

    Map<String, Object?> umwelt(Lauf l) => (l.zustand['umwelt'] as Map).cast();

    Object? schluessel(Lauf l, Map<String, Object?> neu) =>
        kern.rufe('PlanSim.zustandsSchluessel', [
          l.anlage,
          {
            ...l.zustand,
            'umwelt': {...umwelt(l), ...neu},
          },
        ]);

    List<Map> ereignisse(Lauf l) =>
        (kern.rufe('PlanSim.ereignisse', [l.anlage, l.zustand]) as List).cast();

    test('nur mit Zeit trägt der Zustand eine Umwelt', () {
      expect(lauf(stromstossplan()).zustand.containsKey('umwelt'), isFalse);
      expect(umwelt(lauf(zeitplan())), {
        'zeit': 0,
        'keim': 0,
        'uhr': {
          'K': [0],
        },
      });
    });

    test('die Folgezeit beginnt zum Zeitpunkt des Ereignisses', () {
      final l = lauf(zeitplan());
      l.ereignis({'art': 'eingang', 'liste': 'bet', 'i': 0, 'zeitpunkt': 1000});
      l.ereignis({'art': 'eingang', 'liste': 'bet', 'i': 0, 'zeitpunkt': 2000});
      expect(ereignisse(l), [
        {
          'art': 'innen',
          'c': 0,
          'b': 0,
          'id': 'K',
          'kennzeichen': 'K9',
          'kennung': 'T1',
          'frist': 7000,
          'was': 'aus',
        },
      ]);
      expect(l.leuchtet('P1'), isTrue);
      l.ereignis({'art': 'innen', 'c': 0, 'b': 0, 'zeitpunkt': 7000});
      expect(l.leuchtet('P1'), isFalse);
      expect(umwelt(l)['zeit'], 7000);
      expect(ereignisse(l), isEmpty);
      l.ereignis({'art': 'innen', 'c': 0, 'b': 0});
      expect(l.fehler, contains('kein Zeitablauf'));
    });

    test('die Schaltuhr gehört zum Schlüssel, Zeitpunkt und Keim nicht', () {
      final l = lauf(zeitplan());
      final davor = schluessel(l, const {});
      expect(schluessel(l, {'zeit': 500, 'keim': 3}), davor);
      l.ereignis({
        'art': 'uhr',
        'werte': {
          'K': [1],
        },
      });
      expect(l.leuchtet('P2'), isTrue);
      expect(schluessel(l, const {}), isNot(davor));
    });

    test('ein Impuls nennt den Zustand dazwischen', () {
      final l = lauf(zeitplan());
      l.ereignis({
        'art': 'uhr',
        'werte': {
          'K': [0],
        },
        'impuls': {
          'K': [1],
        },
      });
      expect(l.leuchtet('P2'), isFalse);
      final zwischen = (l.letztes['zwischen'] as Map).cast<String, Object?>();
      expect(((zwischen['inneres'] as Map)['K'] as Map)['aus'], [0, 1]);
    });

    test('die Schaltpunkte kommen aus den Bauteilen', () {
      final l = lauf(zeitplan());
      expect(kern.rufe('PlanSim.uhren', [l.anlage, 7000]), {
        'K': [1],
      });
      expect(kern.rufe('PlanSim.naechsterSchaltpunkt', [l.anlage, 7000]), {
        'bei': 10000,
        'werte': {
          'K': [0],
        },
        'impuls': {
          'K': [0],
        },
      });
      expect(kern.rufe('PlanSim.uhrGraph', [l.anlage]), {
        'starts': [
          {
            'K': [0],
          },
        ],
        'folgen': {'0': <Object?>[]},
      });
    });
  });

  group('Reihenfolge', () {
    String ansicht(Lauf l) {
      final innen = [
        for (final e in (l.anzeige['innenleben'] as Map).values) '$e',
      ];
      return '${l.beobachtung()} $innen';
    }

    List<String> ablauf(Map<String, Object?> plan) {
      final l = kern.einschalten(kern.uebersetze(null, plan));
      final aus = [ansicht(l)];
      for (final name in ['S1', 'S1', 'S2', 'S2', 'S1', 'S1', 'S2', 'S2']) {
        l.kippe(name);
        expect(l.fehlerhaft, isFalse, reason: '${l.fehler}');
        aus.add(ansicht(l));
      }
      return aus;
    }

    test('Reihenfolge und Kennungen ändern nichts', () {
      final plan = stromstossplan().plan;
      final erwartet = ablauf(plan);
      for (final variante in [0, 1]) {
        expect(ablauf(gemischt(plan, variante)), erwartet);
      }
    });
  });
}
