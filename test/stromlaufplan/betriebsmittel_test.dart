import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

Map<String, Object?> _b(String id, String typ, String bmk, [int x = 0]) => {
  'id': id,
  'typ': typ,
  'bmk': bmk,
  'x': x,
  'y': 0,
};

Map<String, Object?> _plan(List<Map<String, Object?>> bauteile) => {
  'bauteile': bauteile,
  'leitungen': <Object?>[],
};

Map<String, Object?> _aufgabe(List<(String, String)> bm) => {
  'betriebsmittel': [
    for (final (k, art) in bm) {'kennzeichen': k, 'art': art},
  ],
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  List<Map<String, Object?>> liste(
    Map<String, Object?> anlage,
    String name,
  ) => [
    for (final e in anlage[name] as List) (e as Map).cast<String, Object?>(),
  ];

  List<String> texte(Map<String, Object?> anlage, String name) => [
    for (final e in anlage[name] as List) '$e',
  ];

  Map<String, Object?> bauteil(Map<String, Object?> anlage, String id) =>
      liste(anlage, 'bauteile').singleWhere((b) => b['id'] == id);

  group('Gruppierung', () {
    test('Symbole mit gleichem Kennzeichen sind ein Betriebsmittel', () {
      final a = kern.uebersetze(
        _aufgabe([('Q1', 'schuetz')]),
        _plan([
          _b('B3', 'hauptkontakt3', 'Q1', 100),
          _b('B1', 'spule', 'Q1'),
          _b('B2', 'schliesser', 'Q1', 50),
        ]),
      );
      expect(texte(a, 'fehler'), isEmpty);
      expect(texte(a, 'hinweise'), isEmpty);
      final bm = liste(a, 'betriebsmittel').single;
      expect(bm['kennzeichen'], 'Q1');
      expect(bm['art'], 'schuetz');
      expect(bm['haupt'], ['B1']);
      expect(bm['abhaengige'], ['B2', 'B3']);
      expect(bm['abwesend'], isFalse);
      expect(bm['fremd'], isFalse);
      expect(bm['liste'], 'an');
      expect(a['an'], [0]);
      expect(a['bet'], isEmpty);
      expect(bauteil(a, 'B2')['bm'], 0);
      expect(bauteil(a, 'B3')['bm'], 0);
    });

    test(
      'die Bauteile stehen nach id sortiert, unabhängig von der Eingabe',
      () {
        final plan = [
          _b('B3', 'schliesser', 'Q1', 100),
          _b('B1', 'spule', 'Q1'),
          _b('B2', 'oeffner', 'Q1', 50),
        ];
        final a = kern.uebersetze(null, _plan(plan));
        final b = kern.uebersetze(null, _plan(plan.reversed.toList()));
        expect(a, b);
        expect(
          [for (final x in liste(a, 'bauteile')) x['id']],
          ['B1', 'B2', 'B3'],
        );
      },
    );

    test('mehrere Kontakte eines Tasters sind erlaubt', () {
      final a = kern.uebersetze(
        _aufgabe([('S1', 'taster')]),
        _plan([
          _b('B1', 'taster_s', 'S1'),
          _b('B2', 'taster_oe', 'S1', 50),
          _b('B3', 'schliesser', 'S1', 100),
        ]),
      );
      expect(texte(a, 'fehler'), isEmpty);
      final bm = liste(a, 'betriebsmittel').single;
      expect(bm['haupt'], ['B1', 'B2']);
      expect(bm['abhaengige'], ['B3']);
      expect(a['bet'], [0]);
    });

    test('Betriebsmittel verteilen sich auf Betätigung, Schutz und Spulen', () {
      final a = kern.uebersetze(
        _aufgabe([
          ('S1', 'taster'),
          ('F2', 'motorschutzrelais'),
          ('Q1', 'schuetz'),
          ('P1', 'leuchte'),
        ]),
        _plan([
          _b('B1', 'taster_s', 'S1'),
          _b('B2', 'motorschutzrelais', 'F2', 50),
          _b('B3', 'spule', 'Q1', 100),
          _b('B4', 'leuchte', 'P1', 150),
        ]),
      );
      expect(a['bet'], [0]);
      expect(a['ausg'], [1]);
      expect(a['an'], [2]);
      final listen = [for (final b in liste(a, 'betriebsmittel')) b['liste']];
      expect(listen, ['bet', 'ausg', 'an', null]);
    });

    test('Kennzeichen ignorieren Leerraum und ein führendes Minus', () {
      final a = kern.uebersetze(
        _aufgabe([('-Q1', 'schuetz')]),
        _plan([
          _b('B1', 'spule', ' -Q1 '),
          _b('B2', 'schliesser', 'Q1', 50),
          _b('B3', 'schliesser', '1Q1', 100),
        ]),
      );
      expect(texte(a, 'fehler'), isEmpty);
      final bm = liste(a, 'betriebsmittel').single;
      expect(bm['kennzeichen'], 'Q1');
      expect(bm['haupt'], ['B1']);
      expect(bm['abhaengige'], ['B2']);
      expect(bauteil(a, 'B2')['bm'], 0);
      // 1Q1 ist ein anderes Kennzeichen und hat kein Hauptsymbol.
      expect(bauteil(a, 'B3')['bm'], -1);
    });

    test(
      'ein Kontakt ohne Hauptsymbol bleibt in Ruhelage und ist kein Fehler',
      () {
        final a = kern.uebersetze(null, _plan([_b('B1', 'schliesser', 'Q7')]));
        expect(texte(a, 'fehler'), isEmpty);
        expect(liste(a, 'betriebsmittel'), isEmpty);
        expect(bauteil(a, 'B1')['bm'], -1);
      },
    );

    test('ein Kontakt ohne Kennzeichen gehört zu keinem Betriebsmittel', () {
      final a = kern.uebersetze(null, _plan([_b('B1', 'schliesser', '  ')]));
      expect(liste(a, 'betriebsmittel'), isEmpty);
      expect(texte(a, 'fehler'), isEmpty);
      expect(bauteil(a, 'B1')['bm'], -1);
    });

    test('die Tabellen Anschluss und Netz kennen Kennzeichen und Text', () {
      final spule = {..._b('B1', 'spule', 'Q1'), 'text': 'Rechtslauf'};
      final a = kern.uebersetze(null, _plan([spule]));
      final tabelle = liste(a, 'anschluesse');
      expect(tabelle.map((z) => z['anschluss']), ['o', 'u']);
      expect(tabelle.first['bmk'], 'Q1');
      expect(tabelle.first['text'], 'Rechtslauf');
      final netz = tabelle.first['netz'] as int;
      final inNetz = (a['netzAnschluesse'] as List)[netz] as List;
      expect(inNetz, hasLength(1));
      expect((inNetz.single as Map)['bauteil'], 'B1');
    });
  });

  group('Konflikte unter einem Kennzeichen', () {
    test(
      'zwei Spulen unter einem Kennzeichen sind ein Fehler mit beiden Namen',
      () {
        final a = kern.uebersetze(
          null,
          _plan([_b('B1', 'spule', 'Q1'), _b('B2', 'spule', 'Q1', 50)]),
        );
        final fehler = texte(a, 'fehler');
        expect(fehler, hasLength(1));
        expect(
          fehler.single,
          allOf(contains('Q1'), contains('B1'), contains('B2')),
        );
      },
    );

    test('Spule und Taster unter einem Kennzeichen sind ein Fehler', () {
      final a = kern.uebersetze(
        null,
        _plan([_b('B1', 'spule', 'S1'), _b('B2', 'taster_s', 'S1', 50)]),
      );
      final fehler = texte(a, 'fehler');
      expect(fehler, hasLength(1));
      expect(
        fehler.single,
        allOf(contains('S1'), contains('B1'), contains('B2')),
      );
    });

    test('Taster und Schalter unter einem Kennzeichen sind ein Fehler', () {
      final a = kern.uebersetze(
        null,
        _plan([_b('B1', 'taster_s', 'S1'), _b('B2', 'schalter_s', 'S1', 50)]),
      );
      expect(texte(a, 'fehler'), hasLength(1));
    });

    test('Fehler beim Lesen kommen mit in die Anlage', () {
      final a = kern.uebersetze(null, _plan([_b('B1', 'gibtsnicht', 'Q1')]));
      expect(texte(a, 'fehler'), isNotEmpty);
    });
  });

  group('Abgleich mit der Aufgabe', () {
    test('eine falsche Art macht das Betriebsmittel abwesend', () {
      final a = kern.uebersetze(
        _aufgabe([('S1', 'taster')]),
        _plan([_b('B1', 'schalter_s', 'S1'), _b('B2', 'schliesser', 'S1', 50)]),
      );
      expect(texte(a, 'fehler'), isEmpty);
      expect(texte(a, 'hinweise'), [
        'S1 ist in der Aufgabe ein Taster, im Plan ein Schalter.',
      ]);
      final bm = liste(a, 'betriebsmittel').single;
      expect(bm['abwesend'], isTrue);
      expect(bm['art'], 'taster');
      expect(bm['planArt'], 'schalter');
      expect(bm['liste'], isNull);
      expect(a['bet'], isEmpty);
    });

    test('ein fehlendes Betriebsmittel ist abwesend, mit Hinweis', () {
      final a = kern.uebersetze(
        _aufgabe([('Q1', 'schuetz'), ('Q2', 'schuetz')]),
        _plan([_b('B1', 'spule', 'Q1')]),
      );
      expect(texte(a, 'fehler'), isEmpty);
      expect(texte(a, 'hinweise'), ['Q2 fehlt im Plan.']);
      final bm = liste(a, 'betriebsmittel');
      expect([for (final b in bm) b['kennzeichen']], ['Q1', 'Q2']);
      expect([for (final b in bm) b['abwesend']], [false, true]);
      expect(a['an'], [0]);
    });

    test('nur Kontakte ohne Hauptsymbol zählen als fehlend', () {
      final a = kern.uebersetze(
        _aufgabe([('Q1', 'schuetz')]),
        _plan([_b('B1', 'schliesser', 'Q1')]),
      );
      expect(texte(a, 'hinweise'), hasLength(1));
      expect(texte(a, 'hinweise').single, startsWith('Q1 fehlt im Plan'));
      expect(bauteil(a, 'B1')['bm'], 0);
      expect(liste(a, 'betriebsmittel').single['abwesend'], isTrue);
    });

    test('Betriebsmittel nur im Plan sind fremd und simulieren mit', () {
      final aufgabe = _aufgabe([('Q1', 'schuetz')]);
      final plan = _plan([
        _b('B1', 'spule', 'Q1'),
        _b('B2', 'spule', 'Q9', 50),
        _b('B3', 'spule_anzug', 'K2', 100),
        _b('B4', 'schliesser', 'Q9', 150),
      ]);
      final a = kern.uebersetze(aufgabe, plan);
      expect(texte(a, 'fehler'), isEmpty);
      final bm = liste(a, 'betriebsmittel');
      expect([for (final b in bm) b['kennzeichen']], ['Q1', 'K2', 'Q9']);
      expect([for (final b in bm) b['fremd']], [false, true, true]);
      expect(a['an'], [0, 1, 2]);
      expect(texte(a, 'hinweise'), isEmpty);
    });

    test('fremde Betriebsmittel sind nie ein Fehler, auch eine Sicherung', () {
      final aufgabe = _aufgabe([('Q1', 'schuetz')]);
      final plan = _plan([
        _b('B1', 'spule', 'Q1'),
        _b('B2', 'sicherung1', 'F7', 50),
      ]);
      final a = kern.uebersetze(aufgabe, plan);
      expect(texte(a, 'fehler'), isEmpty);
      final bm = liste(a, 'betriebsmittel');
      expect([for (final b in bm) b['kennzeichen']], ['Q1', 'F7']);
      expect([for (final b in bm) b['fremd']], [false, true]);
      expect(a['ausg'], [1]);
    });

    test('ohne Aufgabe gilt alles im Plan, nichts ist fremd oder fehlt', () {
      final a = kern.uebersetze(
        null,
        _plan([_b('B1', 'spule', 'Q1'), _b('B2', 'taster_s', 'S1', 50)]),
      );
      expect(texte(a, 'fehler'), isEmpty);
      expect(texte(a, 'hinweise'), isEmpty);
      final bm = liste(a, 'betriebsmittel');
      expect([for (final b in bm) b['kennzeichen']], ['Q1', 'S1']);
      expect([for (final b in bm) b['fremd']], [false, false]);
      expect([for (final b in bm) b['abwesend']], [false, false]);
      expect(a['an'], [0]);
      expect(a['bet'], [1]);
    });

    test('Text und Zeit der Aufgabe stehen am Betriebsmittel', () {
      final a = kern.uebersetze({
        'betriebsmittel': [
          {
            'kennzeichen': 'K1',
            'art': 'zeitrelais_anzug',
            'zeit': 5,
            'text': 'Anlauf',
          },
        ],
      }, _plan([_b('B1', 'spule_anzug', 'K1')]));
      final bm = liste(a, 'betriebsmittel').single;
      expect(bm['zeit'], 5);
      expect(bm['text'], 'Anlauf');
    });
  });

  group('Betriebsmittel ohne Kennzeichen', () {
    test(
      'zwei namenlose Spulen sind zwei Betriebsmittel, von links nach rechts',
      () {
        final a = kern.uebersetze(
          _aufgabe([('S1', 'taster')]),
          _plan([
            _b('B9', 'spule', ''),
            _b('B1', 'taster_s', 'S1', 50),
            _b('B3', 'spule', '', 100),
            _b('B5', 'schliesser', '', 150),
          ]),
        );
        expect(texte(a, 'fehler'), isEmpty);
        final bm = liste(a, 'betriebsmittel');
        expect([for (final b in bm) b['kennzeichen']], ['S1', '', '']);
        expect([for (final b in bm) b['anonymId']], [null, 'B9', 'B3']);
        expect(bm[1]['fremd'], isTrue);
        expect(bm[1]['liste'], 'an');
        expect(a['an'], [1, 2]);
        // Ein Kontakt ohne Kennzeichen gehört zu keinem Betriebsmittel.
        expect(bauteil(a, 'B5')['bm'], -1);
        expect(bauteil(a, 'B3')['bm'], 2);
      },
    );

    test(
      'mit Aufgabe ist ein namenloses Betriebsmittel fremd, kein Fehler',
      () {
        final a = kern.uebersetze(
          _aufgabe([('S1', 'taster')]),
          _plan([_b('B1', 'taster_s', 'S1'), _b('B7', 'spule', '', 50)]),
        );
        expect(texte(a, 'fehler'), isEmpty);
        final bm = liste(a, 'betriebsmittel');
        expect(bm.last['anonymId'], 'B7');
        expect(bm.last['fremd'], isTrue);
        expect(bm.last['liste'], 'an');
      },
    );

    test('ohne Aufgabe wirkt es, ist aber nicht fremd', () {
      final a = kern.uebersetze(null, _plan([_b('B7', 'taster_s', '')]));
      expect(texte(a, 'fehler'), isEmpty);
      final bm = liste(a, 'betriebsmittel').single;
      expect(bm['fremd'], isFalse);
      expect(bm['liste'], 'bet');
      expect(a['bet'], [0]);
    });
  });
}
