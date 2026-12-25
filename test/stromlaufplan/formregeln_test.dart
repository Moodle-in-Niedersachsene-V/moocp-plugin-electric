// Die Formregeln des Prüfkerns (PlanPruef.formregeln und die Zeilen mit
// art "form"): Kennzeichen, Anschlüsse, Strompfade, Absicherung,
// Motorschutz, Zeitrelais (geraeteart: schutzgeraete_test.dart).
// Je Art von Verstoß ein Fall, dazu saubere Pläne, die Punkteformel, die
// Hülle von setzt_voraus, die Prüfung der Aufgabe und die Vorschläge des
// Editors, die gegen keine Regel verstoßen dürfen.
import 'dart:io';

import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import '../support/zufall.dart';

typedef _Regel = ({List<Map<String, Object?>> verstoesse, int beurteilt});

/// Ein Bauteil des Plans; Lage und Kennung genügen den Formregeln.
Map<String, Object?> _b(
  String id,
  String typ, {
  String? bmk,
  Map<String, String>? an,
  int x = 0,
  int y = 0,
  num? zeit,
  String? text,
}) => {
  'id': id,
  'typ': typ,
  'x': x,
  'y': y,
  'bmk': ?bmk,
  'anschluesse': ?an,
  'zeit': ?zeit,
  'text': ?text,
};

Map<String, Object?> _plan(
  List<Map<String, Object?>> bauteile, {
  List<(String, String)> drahte = const [],
  List<Map<String, Object?>>? strompfade,
}) => {
  'bauteile': bauteile,
  'leitungen': [
    for (final (i, (von, nach)) in drahte.indexed)
      {'id': 'V$i', 'von': von, 'nach': nach},
  ],
  'strompfade': ?strompfade,
};

Map<String, Object?> _schiene(String id, String leiter, int y) => {
  'id': id,
  'typ': 'schiene',
  'x': 0,
  'y': y,
  'leiter': leiter,
  'laenge': 600,
};

const _hauptpaare = {
  'o1': '1',
  'u1': '2',
  'o2': '3',
  'u2': '4',
  'o3': '5',
  'u3': '6',
};

/// Die Aufgabe, die die Formregeln lesen: Stufe der Strompfade und Zeiten.
Map<String, Object?> _aufgabe({
  String strompfade = 'von_hand',
  Map<String, Object?>? zeiten,
}) => {
  'beschriftung': {'strompfade': strompfade},
  'betriebsmittel': [
    if (zeiten != null)
      for (final e in zeiten.entries)
        {'kennzeichen': e.key, 'art': 'zeitrelais_anzug', 'zeit': e.value},
  ],
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  _Regel regel(
    String name,
    Map<String, Object?> plan, {
    Map<String, Object?>? aufgabe,
  }) {
    final r =
        kern.rufe('PlanPruef.formregeln', [aufgabe ?? _aufgabe(), plan]) as Map;
    expect(r['gueltig'], isTrue, reason: '${r['fehler']}');
    final eine = ((r['regeln'] as Map)[name] as Map).cast<String, Object?>();
    return (
      verstoesse: [
        for (final v in eine['verstoesse'] as List) (v as Map).cast(),
      ],
      beurteilt: eine['beurteilt'] as int,
    );
  }

  List<String> texte(_Regel r) => [
    for (final v in r.verstoesse) v['text'] as String,
  ];

  List<Object?> ids(_Regel r, int k) =>
      (r.verstoesse[k]['bauteile'] as List).cast();

  void sauber(String name, Map<String, Object?> plan, [int? beurteilt]) {
    final r = regel(name, plan);
    expect(texte(r), isEmpty);
    expect(r.beurteilt, beurteilt ?? greaterThan(0));
  }

  group('kennzeichen', () {
    test('richtige Kennzeichen, auch mit Anlagenziffer und führendem „-“', () {
      sauber(
        'kennzeichen',
        _plan([
          _b('A', 'spule', bmk: 'Q1'),
          _b('B', 'schliesser', bmk: 'Q1'),
          _b('C', 'spule', bmk: '1K12'),
          _b('D', 'leuchte', bmk: '-P3'),
          _b('E', 'taster_s', bmk: ' S1 '),
          _b('F', 'schliesser', bmk: 'S1'),
          _b('G', 'motor3', bmk: 'M1'),
          _b('H', 'motorschutzschalter', bmk: 'Q2'),
          _b('I', 'ls1', bmk: 'F1'),
        ]),
        9,
      );
    });

    test('ein leeres Kennzeichen ist ein Verstoß', () {
      final r = regel(
        'kennzeichen',
        _plan([_b('A', 'spule'), _b('B', 'leuchte', bmk: '  ')]),
      );
      expect(r.verstoesse, hasLength(2));
      expect(ids(r, 0), ['A']);
      expect(ids(r, 1), ['B']);
      expect(texte(r).first, contains('Kennzeichen'));
    });

    test('die Form: Großbuchstabe und Zahl, davor Anlagenziffern', () {
      for (final falsch in [
        'q1',
        'Q',
        '1',
        'QQ1',
        'Q1a',
        'Q 1',
        '--Q1',
        'Q-1',
      ]) {
        final r = regel('kennzeichen', _plan([_b('A', 'spule', bmk: falsch)]));
        expect(r.verstoesse, hasLength(1), reason: falsch);
        expect(texte(r).single, contains('Zählnummer'), reason: falsch);
      }
    });

    test('der Kennbuchstabe muss zum Betriebsmittel passen', () {
      final r = regel(
        'kennzeichen',
        _plan([
          _b('A', 'taster_s', bmk: 'T1'),
          _b('B', 'leuchte', bmk: 'H1'),
          _b('C', 'sicherung3', bmk: 'S3'),
          _b('D', 'spule', bmk: 'F1'),
          _b('E', 'motor3', bmk: 'Q1'),
        ]),
      );
      expect(r.verstoesse, hasLength(5));
      expect(
        texte(r)[0],
        'T1, Taster (Schließer): Ein Taster trägt den Kennbuchstaben S.',
      );
      expect(texte(r)[1], contains('P oder E'));
      expect(texte(r)[3], contains('Q oder K'));
    });

    test('ein Kontakt braucht ein Betriebsmittel mit seinem Kennzeichen', () {
      final r = regel(
        'kennzeichen',
        _plan([
          _b('A', 'spule', bmk: 'Q1'),
          _b('B', 'schliesser', bmk: 'Q1'),
          _b('C', 'schliesser', bmk: 'Q3'),
          _b('D', 'oeffner'),
        ]),
      );
      expect(r.verstoesse, hasLength(2));
      expect(ids(r, 0), ['C']);
      expect(texte(r)[0], contains('kein Betriebsmittel'));
      expect(ids(r, 1), ['D']);
    });

    test(
      'ein falscher Buchstabe am Hauptsymbol trifft auch seine Kontakte',
      () {
        // Jedes Symbol ist eine Einheit: Die Spule H1 und ihr Kontakt zählen je
        // einmal (docs/adr/0013-formregeln-mit-eigenen-punkten.md).
        final r = regel(
          'kennzeichen',
          _plan([
            _b('A', 'spule', bmk: 'H1'),
            _b('B', 'schliesser', bmk: 'H1'),
          ]),
        );
        expect(r.verstoesse, hasLength(2));
      },
    );

    test('Schienen und freier Text werden nie beurteilt', () {
      final r = regel(
        'kennzeichen',
        _plan([
          _schiene('L1', 'L1', 0),
          _b('T', 'text', text: 'Rechtslauf'),
          _b('A', 'spule', bmk: 'Q1'),
        ]),
      );
      expect(r.verstoesse, isEmpty);
      expect(r.beurteilt, 1);
    });
  });

  group('anschluesse', () {
    Map<String, Object?> eins(
      String typ,
      String o,
      String u, {
      String bmk = 'Q1',
      String id = 'A',
    }) => _plan([
      _b(id, typ, bmk: bmk, an: {'o': o, 'u': u}),
    ]);

    test('die Bezeichnungen der Regeln sind richtig', () {
      sauber('anschluesse', eins('spule', 'A1', 'A2'), 1);
      sauber('anschluesse', eins('spule', 'A2', 'A1'), 1);
      sauber(
        'anschluesse',
        _plan([
          _b('H', 'hauptkontakt3', bmk: 'Q1', an: _hauptpaare),
          _b('S', 'sicherung3', bmk: 'F1', an: _hauptpaare),
          _b('L', 'ls1', bmk: 'F2', an: {'o1': '1', 'u1': '2'}),
        ]),
        3,
      );
    });

    test(
      'Hilfskontakte: Öffner 1-2, Schließer 3-4, davor die Ordnungsziffer',
      () {
        for (final (typ, o, u) in [
          ('oeffner', '11', '12'),
          ('oeffner', '22', '21'),
          ('schliesser', '13', '14'),
          ('schliesser', '33', '34'),
          ('schliesser_anzug', '17', '18'),
          ('oeffner_anzug', '25', '26'),
        ]) {
          sauber('anschluesse', eins(typ, o, u), 1);
        }
      },
    );

    test('ein Öffner mit den Ziffern eines Schließers (und umgekehrt)', () {
      var r = regel('anschluesse', eins('oeffner', '13', '14'));
      expect(
        texte(r).single,
        contains('13-14 bezeichnet einen Schließer; ein Öffner endet auf 1-2.'),
      );
      r = regel('anschluesse', eins('schliesser', '21', '22'));
      expect(texte(r).single, contains('bezeichnet einen Öffner'));
      r = regel('anschluesse', eins('schliesser_anzug', '13', '14'));
      expect(r.verstoesse, hasLength(1));
      r = regel('anschluesse', eins('schliesser', '33', '34'), aufgabe: null);
      expect(r.verstoesse, isEmpty);
    });

    test('die Ordnungsziffer: gleich an beiden Anschlüssen, 1 bis 9', () {
      for (final (o, u) in [
        ('13', '24'),
        ('03', '04'),
        ('3', '4'),
        ('103', '104'),
        ('1a', '1b'),
      ]) {
        final r = regel('anschluesse', eins('schliesser', o, u));
        expect(r.verstoesse, hasLength(1), reason: '$o-$u');
      }
    });

    test('ein Kontakt eines Schützes ohne Ordnungsziffer ist falsch', () {
      final r = regel(
        'anschluesse',
        _plan([
          _b('A', 'spule', bmk: 'Q1', an: {'o': 'A1', 'u': 'A2'}),
          _b('B', 'schliesser', bmk: 'Q1', an: {'o': '3', 'u': '4'}),
        ]),
      );
      expect(ids(r, 0), ['B']);
    });

    test('an Taster und Sensoren darf die Ordnungsziffer fehlen', () {
      sauber(
        'anschluesse',
        _plan([
          _b('A', 'taster_oe', bmk: 'S0', an: {'o': '1', 'u': '2'}),
          _b('B', 'taster_s', bmk: 'S1', an: {'o': '3', 'u': '4'}),
          _b('C', 'grenztaster_s', bmk: 'B1', an: {'o': '3', 'u': '4'}),
        ]),
        3,
      );
    });

    test('ein Motorschutzrelais trägt 95-96 und 97-98', () {
      final plan = _plan([
        _b('R', 'motorschutzrelais', bmk: 'F2', an: _hauptpaare),
        _b('A', 'oeffner', bmk: 'F2', an: {'o': '95', 'u': '96'}),
        _b('B', 'schliesser', bmk: 'F2', an: {'o': '97', 'u': '98'}),
      ]);
      sauber('anschluesse', plan, 3);
      final falsch = _plan([
        _b('R', 'motorschutzrelais', bmk: 'F2', an: _hauptpaare),
        _b('A', 'oeffner', bmk: 'F2', an: {'o': '11', 'u': '12'}),
      ]);
      expect(regel('anschluesse', falsch).verstoesse, hasLength(1));
      // Dieselbe Bezeichnung an einem Schütz ist richtig.
      final schuetz = _plan([
        _b('R', 'spule', bmk: 'Q1', an: {'o': 'A1', 'u': 'A2'}),
        _b('A', 'oeffner', bmk: 'Q1', an: {'o': '11', 'u': '12'}),
        _b('B', 'oeffner', bmk: 'Q1', an: {'o': '95', 'u': '96'}),
      ]);
      expect(regel('anschluesse', schuetz).verstoesse, hasLength(1));
    });

    test('95-96 ohne Hauptsymbol des Betriebsmittels: der Satz sagt, was '
        'fehlt, und rät keine anderen Nummern', () {
      final r = regel(
        'anschluesse',
        _plan([
          _b('A', 'oeffner', bmk: 'F2', an: {'o': '95', 'u': '96'}),
        ]),
      );
      final satz = texte(r).single;
      expect(satz, allOf(contains('F2'), contains('kein Hauptsymbol')));
      expect(satz, isNot(contains('passt nicht')));
      expect(satz, isNot(contains('11-12')));
      // Die Punkte bleiben: Die Bezeichnung gilt weiter als nicht richtig.
      expect(r.verstoesse, hasLength(1));
      // Eine Bezeichnung, die für keine Art stimmt, bekommt den Satz mit Rat.
      final falsch = regel(
        'anschluesse',
        _plan([
          _b('A', 'oeffner', bmk: 'F2', an: {'o': '17', 'u': '18'}),
        ]),
      );
      expect(texte(falsch).single, contains('passt nicht zu einem Öffner'));
    });

    test('zwei Symbole mit demselben falschen Kennzeichen haben zwei '
        'unterscheidbare Zeilen', () {
      final r = regel(
        'kennzeichen',
        _plan([
          _b('A', 'schliesser', bmk: 'Q9', x: 0),
          _b('B', 'schliesser', bmk: 'Q9', x: 100),
        ]),
      );
      final satz = texte(r);
      expect(satz, hasLength(2));
      expect(satz[0], isNot(satz[1]));
      expect(satz[0], allOf(contains('Q9, Schließer'), contains('Strompfad')));
    });

    test('die Spule trägt A1 und A2', () {
      for (final (o, u) in [
        ('A1', 'A1'),
        ('1', '2'),
        ('13', '14'),
        ('A2', 'B1'),
      ]) {
        final r = regel('anschluesse', eins('spule', o, u));
        expect(r.verstoesse, hasLength(1), reason: '$o-$u');
        expect(texte(r).single, contains('Spule'));
      }
    });

    test('Hauptstrombahnen: Pol 1 trägt 1-2, Pol 2 3-4, Pol 3 5-6', () {
      final falsch = Map<String, String>.of(_hauptpaare)
        ..['o2'] = '1'
        ..['u2'] = '2';
      final r = regel(
        'anschluesse',
        _plan([_b('H', 'hauptkontakt3', bmk: 'Q1', an: falsch)]),
      );
      expect(r.verstoesse, hasLength(1));
      expect(texte(r).single, contains('Pol 2'));
      // Ein Symbol ist eine Einheit: Mehrere falsche Pole zählen einmal.
      final alle = {for (final k in _hauptpaare.keys) k: 'x'};
      expect(
        regel(
          'anschluesse',
          _plan([_b('H', 'hauptkontakt3', bmk: 'Q1', an: alle)]),
        ).verstoesse,
        hasLength(1),
      );
    });

    test('eine fehlende Bezeichnung ist ein Verstoß', () {
      var r = regel('anschluesse', _plan([_b('A', 'spule', bmk: 'Q1')]));
      expect(texte(r).single, contains('Es fehlt'));
      r = regel(
        'anschluesse',
        _plan([
          _b(
            'H',
            'hauptkontakt3',
            bmk: 'Q1',
            an: {..._hauptpaare}..remove('u3'),
          ),
        ]),
      );
      expect(texte(r).single, contains('Pol 3'));
      r = regel(
        'anschluesse',
        _plan([
          _b('A', 'schliesser', bmk: 'Q1', an: {'o': '13'}),
        ]),
      );
      expect(r.verstoesse, hasLength(1));
    });

    test('die Reihenfolge der beiden Anschlussnummern wird nicht geprüft', () {
      sauber('anschluesse', eins('schliesser', '14', '13'), 1);
      sauber('anschluesse', eins('oeffner', '12', '11'), 1);
    });

    test('Lampe und Motor tragen keine geprüften Bezeichnungen', () {
      final r = regel(
        'anschluesse',
        _plan([
          _b('L', 'leuchte', bmk: 'P1', an: {'o': 'X1', 'u': 'X2'}),
          _b('M', 'motor3', bmk: 'M1'),
          _schiene('S', 'L1', 0),
        ]),
      );
      expect(r.verstoesse, isEmpty);
      expect(r.beurteilt, 0);
    });

    test(
      'doppelte Ordnungsziffer: der zweite Kontakt in Kennungsreihenfolge',
      () {
        final plan = _plan([
          _b('K3', 'schliesser', bmk: 'Q1', an: {'o': '13', 'u': '14'}),
          _b('K1', 'schliesser', bmk: 'Q1', an: {'o': '13', 'u': '14'}),
          _b('K2', 'oeffner', bmk: 'Q1', an: {'o': '21', 'u': '22'}),
          _b('Q', 'spule', bmk: 'Q1', an: {'o': 'A1', 'u': 'A2'}),
        ]);
        final r = regel('anschluesse', plan);
        expect(r.verstoesse, hasLength(1));
        expect(ids(r, 0), ['K3']);
        expect(texte(r).single, contains('Ordnungsziffer 1'));
        // Dieselbe Ziffer an einem Öffner und einem Schließer desselben
        // Betriebsmittels ist ebenfalls doppelt.
        final gemischt = _plan([
          _b('A', 'schliesser', bmk: 'Q1', an: {'o': '13', 'u': '14'}),
          _b('B', 'oeffner', bmk: 'Q1', an: {'o': '11', 'u': '12'}),
        ]);
        expect(ids(regel('anschluesse', gemischt), 0), ['B']);
        // An zwei Betriebsmitteln darf dieselbe Ziffer stehen.
        sauber(
          'anschluesse',
          _plan([
            _b('A', 'schliesser', bmk: 'Q1', an: {'o': '13', 'u': '14'}),
            _b('B', 'schliesser', bmk: 'Q2', an: {'o': '13', 'u': '14'}),
          ]),
          2,
        );
      },
    );

    test('ohne Ordnungsziffer: höchstens ein Kontakt je Betriebsmittel', () {
      final r = regel(
        'anschluesse',
        _plan([
          _b('A', 'taster_oe', bmk: 'S1', an: {'o': '1', 'u': '2'}),
          _b('B', 'taster_s', bmk: 'S1', an: {'o': '3', 'u': '4'}),
        ]),
      );
      expect(ids(r, 0), ['B']);
      expect(texte(r).single, contains('ohne Ordnungsziffer'));
      sauber(
        'anschluesse',
        _plan([
          _b('A', 'taster_oe', bmk: 'S1', an: {'o': '1', 'u': '2'}),
          _b('B', 'taster_s', bmk: 'S1', an: {'o': '23', 'u': '24'}),
        ]),
        2,
      );
    });

    test('ein falsch bezeichneter Kontakt belegt keine Ordnungsziffer', () {
      final r = regel(
        'anschluesse',
        _plan([
          _b('A', 'schliesser', bmk: 'Q1', an: {'o': '13', 'u': '15'}),
          _b('B', 'schliesser', bmk: 'Q1', an: {'o': '13', 'u': '14'}),
        ]),
      );
      expect(r.verstoesse, hasLength(1));
      expect(ids(r, 0), ['A']);
    });
  });

  group('strompfade', () {
    // Drei Zweige: ein Schließer (x 100), eine Spule (x 200) und ein dreipoliger
    // Kontakt (x 300 bis 340), der trotz drei Polen nur einmal zählt.
    final bauteile = [
      _b('A', 'schliesser', bmk: 'Q1', x: 100, y: 100),
      _b('B', 'spule', bmk: 'Q1', x: 200, y: 100),
      _b('C', 'hauptkontakt3', bmk: 'Q1', x: 300, y: 100),
      _schiene('L1', 'L1', 20),
      _b('T', 'text', x: 400, y: 100, text: 'Hinweis'),
    ];

    Map<String, Object?> mit(List<Map<String, Object?>>? marken) =>
        _plan(bauteile, strompfade: marken);

    Map<String, Object?> m(int x, String nr) => {'x': x, 'nr': nr};

    test('jeder Zweig hat eine Nummer, von links nach rechts steigend', () {
      sauber('strompfade', mit([m(100, '1'), m(200, '2'), m(320, '3')]), 3);
      // Die Nummern müssen nicht lückenlos sein, nur steigen.
      sauber('strompfade', mit([m(100, '2'), m(200, '5'), m(320, '10')]), 3);
      // Eine Nummer darf bis 10 Pixel neben dem Zweig stehen.
      sauber('strompfade', mit([m(90, '1'), m(210, '2'), m(350, '3')]), 3);
    });

    test('ein Zweig ohne Nummer', () {
      final r = regel('strompfade', mit([m(100, '1'), m(320, '3')]));
      expect(r.verstoesse, hasLength(1));
      expect(ids(r, 0), ['B']);
      expect(texte(r).single, 'Der Zweig mit Q1 hat keine Strompfadnummer.');
    });

    test('ohne jede Nummer fehlt jedem Zweig eine', () {
      expect(regel('strompfade', mit(null)).verstoesse, hasLength(3));
    });

    test('ein Zweig mit zwei Nummern', () {
      final r = regel(
        'strompfade',
        mit([m(100, '1'), m(102, '2'), m(200, '3'), m(320, '4')]),
      );
      expect(r.verstoesse, hasLength(1));
      expect(texte(r).single, contains('mehr als eine'));
    });

    test('eine Nummer über keinem Zweig', () {
      final r = regel(
        'strompfade',
        mit([m(100, '1'), m(200, '2'), m(320, '3'), m(500, '4')]),
      );
      expect(r.verstoesse, hasLength(1));
      expect(ids(r, 0), isEmpty);
      expect(texte(r).single, contains('über keinem Zweig'));
      // 11 Pixel neben dem Zweig gehört nicht mehr dazu.
      expect(
        regel(
          'strompfade',
          mit([m(100, '1'), m(200, '2'), m(351, '3')]),
        ).verstoesse,
        hasLength(2),
      );
    });

    test('doppelte und absteigende Nummern', () {
      var r = regel('strompfade', mit([m(100, '1'), m(200, '2'), m(320, '2')]));
      expect(r.verstoesse, hasLength(1));
      expect(ids(r, 0), ['C']);
      r = regel('strompfade', mit([m(100, '3'), m(200, '2'), m(320, '1')]));
      expect(r.verstoesse, hasLength(2));
      expect(texte(r).first, contains('nicht größer'));
    });

    test('eine Nummer ohne Zahl', () {
      for (final nr in ['a', '', '1.5', '-1']) {
        final r = regel(
          'strompfade',
          mit([m(100, nr), m(200, '2'), m(320, '3')]),
        );
        expect(r.verstoesse, hasLength(1), reason: '"$nr"');
        expect(texte(r).single, contains('keine Zahl'));
      }
    });

    test('Schienen und Text bilden keinen Zweig', () {
      expect(
        regel(
          'strompfade',
          mit([m(100, '1'), m(200, '2'), m(320, '3')]),
        ).beurteilt,
        3,
      );
    });

    test('auf der Stufe „automatisch“ gibt es nichts zu beurteilen', () {
      final r = regel(
        'strompfade',
        mit(null),
        aufgabe: _aufgabe(strompfade: 'automatisch'),
      );
      expect(r.verstoesse, isEmpty);
      expect(r.beurteilt, 3);
    });

    test('Zweige: überlappende Ausdehnungen bilden einen Zweig', () {
      final reihe = _plan(
        [
          _b('A', 'schliesser', bmk: 'S1', x: 100, y: 100),
          _b('B', 'spule', bmk: 'Q1', x: 100, y: 200),
          _b('C', 'schliesser', bmk: 'Q1', x: 120, y: 100),
        ],
        strompfade: [m(100, '1'), m(120, '2')],
      );
      final r = regel('strompfade', reihe);
      expect(r.beurteilt, 2);
      expect(r.verstoesse, isEmpty);
    });
  });

  group('absicherung', () {
    Map<String, Object?> kreis(
      List<Map<String, Object?>> teile,
      List<(String, String)> drahte,
    ) => _plan([
      _schiene('L1', 'L1', 20),
      _schiene('L2', 'L2', 40),
      _schiene('L3', 'L3', 60),
      _schiene('N', 'N', 700),
      ...teile,
    ], drahte: drahte);

    final spule = _b('Q', 'spule', bmk: 'Q1', x: 100, y: 300);
    final fuse = _b('F', 'ls1', bmk: 'F1', x: 100, y: 100);

    test('ein Verbraucher hinter einem Schutzorgan ist abgesichert', () {
      sauber(
        'absicherung',
        kreis([spule, fuse], [('L1', 'F.o1'), ('F.u1', 'Q.o'), ('Q.u', 'N')]),
        1,
      );
    });

    test('ohne Schutzorgan: ein Verstoß mit Namen und Außenleiter', () {
      final r = regel(
        'absicherung',
        kreis([spule], [('L1', 'Q.o'), ('Q.u', 'N')]),
      );
      expect(texte(r), [
        'Q1, Spule ist nicht abgesichert: Zwischen L1 und Q1 liegt kein Schutz gegen Kurzschluss (Sicherung, Leitungsschutzschalter oder Motorschutzschalter).',
      ]);
      expect(ids(r, 0), ['Q']);
    });

    test(
      'ohne Kennzeichen nennt der Satz das Bauteil auch beim zweiten Mal',
      () {
        final r = regel(
          'absicherung',
          kreis(
            [_b('Q', 'spule', x: 100, y: 300)],
            [('L1', 'Q.o'), ('Q.u', 'N')],
          ),
        );
        expect(texte(r), [
          'Spule ohne Kennzeichen ist nicht abgesichert: Zwischen L1 und Spule ohne Kennzeichen liegt kein Schutz gegen Kurzschluss (Sicherung, Leitungsschutzschalter oder Motorschutzschalter).',
        ]);
      },
    );

    test(
      'Kontakte sind geschlossen angenommen: ein Umweg am Schutzorgan vorbei',
      () {
        final umweg = _b('K', 'schliesser', bmk: 'Q9', x: 200, y: 100);
        final r = regel(
          'absicherung',
          kreis(
            [spule, fuse, umweg],
            [
              ('L1', 'F.o1'),
              ('F.u1', 'Q.o'),
              ('L1', 'K.o'),
              ('K.u', 'Q.o'),
              ('Q.u', 'N'),
            ],
          ),
        );
        expect(r.verstoesse, hasLength(1));
      },
    );

    test('ein Motorschutzrelais schützt nicht vor dem Kurzschluss', () {
      final relais = _b('R', 'motorschutzrelais', bmk: 'F2', x: 100, y: 100);
      final r = regel(
        'absicherung',
        kreis([spule, relais], [('L1', 'R.o1'), ('R.u1', 'Q.o'), ('Q.u', 'N')]),
      );
      expect(r.verstoesse, hasLength(1));
    });

    test('Sicherung, Leitungsschutz- und Motorschutzschalter schützen', () {
      for (final typ in ['sicherung1', 'ls1', 'motorschutzschalter']) {
        final geraet = _b(
          'F',
          typ,
          bmk: typ == 'motorschutzschalter' ? 'Q2' : 'F1',
          x: 100,
          y: 100,
        );
        final r = regel(
          'absicherung',
          kreis(
            [spule, geraet],
            [('L1', 'F.o1'), ('F.u1', 'Q.o'), ('Q.u', 'N')],
          ),
        );
        expect(r.verstoesse, isEmpty, reason: typ);
      }
    });

    test('ein Verbraucher ohne Weg zu einem Außenleiter ist kein Verstoß', () {
      final r = regel(
        'absicherung',
        kreis([spule], [('Q.o', 'N'), ('Q.u', 'N')]),
      );
      expect(r.verstoesse, isEmpty);
      expect(r.beurteilt, 1);
      final lose = regel('absicherung', kreis([spule], []));
      expect(lose.verstoesse, isEmpty);
    });

    test('jeder Außenleiter braucht sein Schutzorgan', () {
      final kontakt = _b('K', 'schliesser', bmk: 'Q9', x: 300, y: 100);
      final r = regel(
        'absicherung',
        kreis(
          [spule, fuse, kontakt],
          [('L1', 'F.o1'), ('F.u1', 'Q.o'), ('L2', 'K.o'), ('K.u', 'Q.u')],
        ),
      );
      expect(r.verstoesse, hasLength(1));
      expect(texte(r).single, contains('Zwischen L2 und'));
    });

    test('ein Motor: ein ungesicherter Außenleiter genügt für den Verstoß', () {
      final motor = _b('M', 'motor3', bmk: 'M1', x: 100, y: 300);
      final sicherung = _b(
        'S',
        'sicherung3',
        bmk: 'F3',
        x: 100,
        y: 100,
        an: _hauptpaare,
      );
      final gut = [
        ('L1', 'S.o1'),
        ('L2', 'S.o2'),
        ('L3', 'S.o3'),
        ('S.u1', 'M.u1'),
        ('S.u2', 'M.v1'),
        ('S.u3', 'M.w1'),
      ];
      expect(
        regel('absicherung', kreis([motor, sicherung], gut)).verstoesse,
        isEmpty,
      );
      final schlecht = [...gut.take(5), ('L3', 'M.w1')];
      final r = regel('absicherung', kreis([motor, sicherung], schlecht));
      expect(r.verstoesse, hasLength(1));
      expect(texte(r).single, contains('Zwischen L3 und'));
    });

    test('mehrere Verbraucher: je einer ein Verstoß', () {
      final lampe = _b('P', 'leuchte', bmk: 'P1', x: 300, y: 300);
      final r = regel(
        'absicherung',
        kreis(
          [spule, lampe],
          [('L1', 'Q.o'), ('L1', 'P.o'), ('Q.u', 'N'), ('P.u', 'N')],
        ),
      );
      expect(r.verstoesse, hasLength(2));
      expect(r.beurteilt, 2);
    });

    test('Schienen, Schutzorgane und Kontakte sind keine Verbraucher', () {
      expect(
        regel('absicherung', kreis([fuse], [('L1', 'F.o1')])).beurteilt,
        0,
      );
    });
  });

  group('motorschutz', () {
    Map<String, Object?> kreis(
      List<Map<String, Object?>> teile,
      List<(String, String)> drahte,
    ) => _plan([
      _schiene('L1', 'L1', 20),
      _schiene('L2', 'L2', 40),
      _schiene('L3', 'L3', 60),
      ...teile,
    ], drahte: drahte);

    Map<String, Object?> geraet(String id, String typ) =>
        _b(id, typ, bmk: 'F2', x: 100, y: 100);

    /// L1 bis L3 an [id] oben, seine Pole unten an die Klemmen [klemmen].
    List<(String, String)> ueber(String id, List<String> klemmen) => [
      for (final (i, k) in klemmen.indexed) ...[
        ('L${i + 1}', '$id.o${i + 1}'),
        ('$id.u${i + 1}', k),
      ],
    ];

    final motor = _b('M', 'motor3', bmk: 'M1', x: 100, y: 300);
    const klemmen = ['M.u1', 'M.v1', 'M.w1'];

    test('Motorschutzrelais und Motorschutzschalter schützen den Motor', () {
      for (final typ in ['motorschutzrelais', 'motorschutzschalter']) {
        sauber(
          'motorschutz',
          kreis([motor, geraet('F', typ)], ueber('F', klemmen)),
          1,
        );
      }
    });

    test('Sicherung und Leitungsschutzschalter schützen ihn nicht', () {
      for (final typ in ['sicherung3', 'ls3', 'hauptkontakt3']) {
        final r = regel(
          'motorschutz',
          kreis([motor, geraet('F', typ)], ueber('F', klemmen)),
        );
        expect(texte(r), [
          'M1, Drehstrommotor, drei Klemmen hat keinen Motorschutz: Zwischen L1, L2 und L3 und M1 liegt kein Motorschutzrelais und kein Motorschutzschalter.',
        ], reason: typ);
        expect(ids(r, 0), ['M']);
      }
    });

    test('ein Außenleiter am Schutz vorbei genügt für den Verstoß', () {
      final r = regel(
        'motorschutz',
        kreis(
          [motor, geraet('F', 'motorschutzrelais')],
          [...ueber('F', klemmen).take(4), ('L3', 'M.w1')],
        ),
      );
      expect(texte(r).single, contains('Zwischen L3 und M1'));
    });

    test('jeder Motor braucht seinen Schutz; je einer ein Verstoß', () {
      final zweiter = _b('N', 'motor3', bmk: 'M2', x: 300, y: 300);
      final r = regel(
        'motorschutz',
        kreis(
          [motor, zweiter, geraet('F', 'motorschutzrelais')],
          [
            ...ueber('F', klemmen),
            ('L1', 'N.u1'),
            ('L2', 'N.v1'),
            ('L3', 'N.w1'),
          ],
        ),
      );
      expect(r.beurteilt, 2);
      expect(ids(r, 0), ['N']);
      expect(r.verstoesse, hasLength(1));
    });

    test('ohne Motor ist nichts zu beurteilen, eine Spule zählt nicht', () {
      final r = regel(
        'motorschutz',
        kreis([_b('Q', 'spule', bmk: 'Q1')], [('L1', 'Q.o')]),
      );
      expect(r.beurteilt, 0);
      expect(r.verstoesse, isEmpty);
    });

    group('Motor mit sechs Klemmen', () {
      final sechs = _b('M', 'motor6', bmk: 'M1', x: 100, y: 300);
      final stern = _b('S', 'hauptkontakt3', bmk: 'Q2', x: 100, y: 500);
      final dreieck = _b('D', 'hauptkontakt3', bmk: 'Q3', x: 300, y: 100);
      const sternDraehte = [
        ('M.u2', 'S.o1'),
        ('M.v2', 'S.o2'),
        ('M.w2', 'S.o3'),
        ('S.u1', 'S.u2'),
        ('S.u2', 'S.u3'),
      ];
      const amNetz = [('L1', 'D.o1'), ('L2', 'D.o2'), ('L3', 'D.o3')];
      const hinterSchutz = [
        ('F.u1', 'D.o1'),
        ('F.u2', 'D.o2'),
        ('F.u3', 'D.o3'),
      ];
      const dreieckUnten = [
        ('D.u1', 'M.w2'),
        ('D.u2', 'M.u2'),
        ('D.u3', 'M.v2'),
      ];

      List<Map<String, Object?>> teile(String typ) => [
        sechs,
        stern,
        dreieck,
        geraet('F', typ),
      ];

      test('Schutz in der Zuleitung vor beiden Schützen', () {
        sauber(
          'motorschutz',
          kreis(teile('motorschutzrelais'), [
            ...ueber('F', klemmen),
            ...sternDraehte,
            ...hinterSchutz,
            ...dreieckUnten,
          ]),
          1,
        );
      });

      test('Schutz im Wicklungsstrang: das Dreieckschütz liegt am Netz', () {
        final draehte = [
          ...ueber('F', klemmen),
          ...sternDraehte,
          ...amNetz,
          ...dreieckUnten,
        ];
        sauber('motorschutz', kreis(teile('motorschutzrelais'), draehte), 1);
        expect(
          regel('motorschutz', kreis(teile('ls3'), draehte)).verstoesse,
          hasLength(1),
        );
      });

      test('Schutz nur vor dem Dreieckschütz: in Stern ungeschützt', () {
        final r = regel(
          'motorschutz',
          kreis(teile('motorschutzrelais'), [
            ('L1', 'M.u1'),
            ('L2', 'M.v1'),
            ('L3', 'M.w1'),
            ('L1', 'F.o1'),
            ('L2', 'F.o2'),
            ('L3', 'F.o3'),
            ...sternDraehte,
            ...hinterSchutz,
            ...dreieckUnten,
          ]),
        );
        expect(r.verstoesse, hasLength(1));
      });

      test('ein offenes Wicklungsende ersetzt keinen Schutz', () {
        final r = regel(
          'motorschutz',
          kreis([sechs], [('L1', 'M.u1'), ('L2', 'M.v1'), ('L3', 'M.w1')]),
        );
        expect(r.verstoesse, hasLength(1));
      });
    });
  });

  group('zeitrelais', () {
    final spuleK1 = _b('A', 'spule_anzug', bmk: 'K1', zeit: 5);

    test('Zeitrelais mit passenden Kontakten und der geforderten Zeit', () {
      final r = regel(
        'zeitrelais',
        _plan([
          spuleK1,
          _b('B', 'schliesser_anzug', bmk: 'K1'),
          _b('C', 'oeffner_anzug', bmk: 'K1'),
          _b('D', 'spule', bmk: 'Q1'),
          _b('E', 'schliesser', bmk: 'Q1'),
        ]),
        aufgabe: _aufgabe(zeiten: {'K1': 5}),
      );
      expect(r.verstoesse, isEmpty);
      expect(r.beurteilt, 5);
    });

    test('die Zeit der Spule muss die der Aufgabe sein', () {
      final aufgabe = _aufgabe(zeiten: {'K1': 5});
      var r = regel(
        'zeitrelais',
        _plan([_b('A', 'spule_anzug', bmk: 'K1', zeit: 3)]),
        aufgabe: aufgabe,
      );
      expect(
        texte(r).single,
        'K1, Spule, anzugverzögert: Die eingestellte Zeit passt nicht zur Aufgabe (eingestellt: 3 s).',
      );
      r = regel(
        'zeitrelais',
        _plan([_b('A', 'spule_anzug', bmk: 'K1')]),
        aufgabe: aufgabe,
      );
      expect(r.verstoesse, hasLength(1));
      // Die Meldung nennt nicht den richtigen Wert.
      expect(texte(r).single, isNot(contains('5')));
      expect(texte(r).single, contains('keine Zeit eingestellt'));
      r = regel(
        'zeitrelais',
        _plan([_b('A', 'spule_anzug', bmk: 'K1', zeit: 5.0)]),
        aufgabe: aufgabe,
      );
      expect(r.verstoesse, isEmpty);
    });

    test('nennt die Aufgabe keine Zeit, wird keine geprüft', () {
      expect(
        regel(
          'zeitrelais',
          _plan([_b('A', 'spule_anzug', bmk: 'K1', zeit: 99)]),
        ).verstoesse,
        isEmpty,
      );
      expect(
        regel(
          'zeitrelais',
          _plan([_b('A', 'spule_anzug', bmk: 'K1')]),
        ).verstoesse,
        isEmpty,
      );
    });

    test(
      'ein verzögerter Kontakt gehört zu einem Zeitrelais derselben Art',
      () {
        final r = regel(
          'zeitrelais',
          _plan([
            spuleK1,
            _b('B', 'schliesser_abfall', bmk: 'K1'),
            _b('C', 'schliesser_anzug', bmk: 'Q1'),
            _b('D', 'spule', bmk: 'Q1'),
            _b('E', 'oeffner_anzug', bmk: 'K7'),
            _b('F', 'schliesser_anzug'),
          ]),
          aufgabe: _aufgabe(zeiten: {'K1': 5}),
        );
        expect(r.verstoesse.map((v) => (v['bauteile'] as List).single), [
          'B',
          'C',
          'E',
          'F',
        ]);
        expect(
          texte(r).first,
          contains(
            'abfallverzögerter Kontakt gehört zu einem abfallverzögerten Zeitrelais',
          ),
        );
      },
    );

    test('ein gewöhnlicher Kontakt an einem Zeitrelais passt nicht', () {
      final r = regel(
        'zeitrelais',
        _plan([
          spuleK1,
          _b('B', 'schliesser', bmk: 'K1'),
          _b('C', 'hauptkontakt3', bmk: 'K1'),
          _b('D', 'schliesser', bmk: 'K2'),
        ]),
      );
      expect(r.verstoesse.map((v) => (v['bauteile'] as List).single), [
        'B',
        'C',
      ]);
    });

    test('ohne Zeitrelais und Kontakte beurteilt die Regel nichts', () {
      expect(
        regel('zeitrelais', _plan([_b('A', 'leuchte', bmk: 'P1')])).beurteilt,
        0,
      );
    });
  });

  group('der Plan mit Fehlern hat keine Regeln', () {
    test('formregeln nennt die Fehler des Plans', () {
      final r = kern.rufe('PlanPruef.formregeln', [
        _aufgabe(),
        _plan([_b('A', 'unbekannt')]),
      ]) as Map;
      expect(r['gueltig'], isFalse);
      expect(r['fehler'], isNotEmpty);
      expect(r['regeln'], isEmpty);
    });
  });

  group('Punkte einer Formzeile', () {
    final aufgabe = beispielAufgabe('selbsthaltung');

    /// Die Musterlösung mit [n] zusätzlichen Kontakten ohne Kennzeichen, aber
    /// mit richtiger Bezeichnung: Jeder verstößt einmal gegen „kennzeichen“
    /// und gegen keine andere Regel.
    Map<String, Object?> mitUnbenannten(int n) {
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      for (var i = 0; i < n; i++) {
        (plan['bauteile'] as List).add(
          _b(
            'Z$i',
            'schliesser',
            x: 700 + 40 * i,
            y: 900,
            an: {'o': '13', 'u': '14'},
          ),
        );
      }
      return plan;
    }

    test('max(0, Punkte - Verstöße): ein Punkt Abzug je Verstoß', () {
      for (final (n, erwartet) in [(0, 3), (1, 2), (2, 1), (3, 0)]) {
        final bericht = kern.bericht(aufgabe, mitUnbenannten(n));
        final z = zeile(bericht, 'form_kennzeichen');
        expect(z['verstoesse'], hasLength(n));
        expect(z['erreicht'], erwartet, reason: '$n Verstöße');
        expect(z['erfuellt'], n == 0);
        // Die anderen Formzeilen sind unberührt.
        expect(zeile(bericht, 'form_anschluesse')['erreicht'], 3);
      }
    });

    test('mehr Verstöße als Punkte geben nie weniger als 0', () {
      final bericht = kern.bericht(aufgabe, mitUnbenannten(7));
      final z = zeile(bericht, 'form_kennzeichen');
      expect(z['verstoesse'], hasLength(7));
      expect(z['erreicht'], 0);
      expect(bericht['punkte'], 25 - 3);
    });

    test('mit einem Punkt ist die Zeile alles oder nichts', () {
      final a = kopie(aufgabe);
      for (final z in (a['anforderungen'] as List).cast<Map>()) {
        if (z['id'] == 'form_kennzeichen') z['punkte'] = 1;
      }
      expect(
        zeile(
          kern.bericht(a, mitUnbenannten(0)),
          'form_kennzeichen',
        )['erreicht'],
        1,
      );
      expect(
        zeile(
          kern.bericht(a, mitUnbenannten(1)),
          'form_kennzeichen',
        )['erreicht'],
        0,
      );
      expect(
        zeile(
          kern.bericht(a, mitUnbenannten(4)),
          'form_kennzeichen',
        )['erreicht'],
        0,
      );
    });

    test('die Berichtszeile hat art, kategorie, regel und Verstöße', () {
      final a = kopie(aufgabe);
      for (final z in (a['anforderungen'] as List).cast<Map>()) {
        if (z['id'] == 'form_kennzeichen') z['kategorie'] = 'sicherheit';
      }
      final z = zeile(kern.bericht(a, mitUnbenannten(2)), 'form_kennzeichen');
      expect(z['art'], 'form');
      expect(z['regel'], 'kennzeichen');
      expect(z['kategorie'], 'sicherheit');
      final v = (z['verstoesse'] as List).cast<Map>();
      expect(v.map((x) => x['bauteile']), [
        ['Z0'],
        ['Z1'],
      ]);
      expect(v.first['text'], isA<String>());
      // Eine Verhaltenszeile hat kein `regel` und keine `verstoesse`.
      expect(
        zeile(kern.bericht(a, mitUnbenannten(0)), 'einschalten'),
        isNot(contains('verstoesse')),
      );
      // Eine Zeile ohne Verstoß hat eine leere Liste.
      expect(
        zeile(
          kern.bericht(a, mitUnbenannten(0)),
          'form_anschluesse',
        )['verstoesse'],
        isEmpty,
      );
    });

    test('die Musterlösung der Aufgabe wird nie gelesen', () {
      final ohne = kopie(aufgabe)..remove('musterloesung');
      final falsche = kopie(aufgabe);
      ((falsche['musterloesung'] as Map)['bauteile'] as List).clear();
      final plan = mitUnbenannten(2);
      final erwartet = kern.bericht(aufgabe, plan);
      expect(kern.bericht(ohne, plan), erwartet);
      expect(kern.bericht(falsche, plan), erwartet);
    });
  });

  group('Hülle von setzt_voraus', () {
    final aufgabe = beispielAufgabe('selbsthaltung');

    test('ohne den Motor (laeuft) zählt keine Formzeile, trotz Sauberkeit', () {
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      (plan['bauteile'] as List).removeWhere((b) => (b as Map)['id'] == 'B8');
      final bericht = kern.bericht(aufgabe, plan);
      for (final id in [
        'form_absicherung',
        'form_kennzeichen',
        'form_anschluesse',
      ]) {
        final z = zeile(bericht, id);
        expect(z['erreicht'], 0, reason: id);
        expect(z['erfuellt'], isTrue, reason: id);
        expect(z['nicht_angerechnet'], isTrue, reason: id);
        expect(z['grund_id'], 'laeuft', reason: id);
        expect(z['erreicht_ohne_voraussetzung'], z['punkte'], reason: id);
      }
    });

    test('auch eine Voraussetzung über mehrere Stufen', () {
      // selbsthaltung setzt einschalten voraus, das wieder laeuft und
      // ausschalten: Die Zeile zählt nur, wenn die ganze Hülle erfüllt ist.
      final a = kopie(aufgabe);
      for (final z in (a['anforderungen'] as List).cast<Map>()) {
        if (z['id'] == 'form_kennzeichen') {
          z['setzt_voraus'] = ['selbsthaltung'];
        }
      }
      final gut = kern.bericht(a, beispielLoesung('selbsthaltung', 'muster'));
      expect(zeile(gut, 'form_kennzeichen')['erreicht'], 3);
      final ohne = kern.bericht(
        a,
        beispielLoesung('selbsthaltung', 'aus-als-schliesser'),
      );
      final z = zeile(ohne, 'form_kennzeichen');
      expect(z['erreicht'], 0);
      expect(verletzt(ohne), containsAll(['einschalten', 'ausschalten']));
      // Eine Zeile, die selbst nicht verletzt ist, aber deren Hülle es ist.
      expect(z['nicht_angerechnet'], isTrue);
    });

    test('der Wert ohne Voraussetzung zieht die Verstöße ab', () {
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      (plan['bauteile'] as List).removeWhere((b) => (b as Map)['id'] == 'B8');
      for (final b in (plan['bauteile'] as List).cast<Map>()) {
        if (b['id'] == 'B16') b['bmk'] = 'X';
      }
      final ohne = kopie(aufgabe);
      for (final z in (ohne['anforderungen'] as List).cast<Map>()) {
        if (z['art'] == 'form') z.remove('setzt_voraus');
      }
      final gesperrt = zeile(kern.bericht(aufgabe, plan), 'form_kennzeichen');
      final frei = zeile(kern.bericht(ohne, plan), 'form_kennzeichen');
      expect(gesperrt['erreicht'], 0);
      expect(frei['erreicht'], lessThan(frei['punkte'] as int));
      expect(gesperrt['erreicht_ohne_voraussetzung'], frei['erreicht']);
      expect(frei.containsKey('erreicht_ohne_voraussetzung'), isFalse);
    });

    test('schwingt der Plan, zählt auch ohne Voraussetzung nichts', () {
      final bericht = kern.bericht(
        aufgabe,
        beispielLoesung('selbsthaltung', 'flattert'),
      );
      final gesperrt = (bericht['ergebnisse'] as List).cast<Map>().where(
        (z) => z['nicht_angerechnet'] == true,
      );
      expect(gesperrt, isNotEmpty);
      for (final z in gesperrt) {
        expect(z['erreicht_ohne_voraussetzung'], 0, reason: '${z['id']}');
      }
    });

    test(
      'eine Formzeile ohne Voraussetzung zählt auch bei verletztem Verhalten',
      () {
        final a = kopie(aufgabe);
        for (final z in (a['anforderungen'] as List).cast<Map>()) {
          if (z['art'] == 'form') z.remove('setzt_voraus');
        }
        final bericht = kern.bericht(
          a,
          beispielLoesung('selbsthaltung', 'ohne-selbsthaltung'),
        );
        expect(zeile(bericht, 'form_kennzeichen')['erreicht'], 3);
      },
    );

    test('ein schwingender Plan bekommt keine Formpunkte', () {
      final bericht = kern.bericht(
        aufgabe,
        beispielLoesung('selbsthaltung', 'flattert'),
      );
      expect(bericht['schwingt'], isTrue);
      expect(bericht['punkte'], 0);
      for (final id in ['form_absicherung', 'form_kennzeichen']) {
        expect(zeile(bericht, id)['erreicht'], 0);
      }
    });
  });

  group('ein Plan ohne Bauteile bekommt keine Formpunkte', () {
    test('auch ohne setzt_voraus nicht', () {
      // Nicht wendeschuetz-logo: Dessen Vorgabe hat mit der LOGO! schon ein
      // Betriebsmittel, das die Formregeln beurteilen.
      for (final beispiel in [
        'selbsthaltung',
        'wendeschuetz',
        'stern-dreieck',
      ]) {
        final a = kopie(beispielAufgabe(beispiel));
        for (final z in (a['anforderungen'] as List).cast<Map>()) {
          if (z['art'] == 'form') z.remove('setzt_voraus');
        }
        for (final plan in [
          beispielLoesung(beispiel, 'leer'),
          {'bauteile': <Object?>[], 'leitungen': <Object?>[]},
        ]) {
          final bericht = kern.bericht(a, plan);
          expect(bericht['punkte'], 0, reason: beispiel);
          for (final z in (bericht['ergebnisse'] as List).cast<Map>()) {
            if (z['art'] != 'form') continue;
            expect(z['erreicht'], 0, reason: '${z['id']}');
            expect(z['erfuellt'], isFalse, reason: '${z['id']}');
            expect(z['verstoesse'], isEmpty);
            expect(z['grund'], contains('nichts'));
          }
        }
      }
    });

    test('jede Regel beurteilt im leeren Plan nichts', () {
      final r = kern.rufe('PlanPruef.formregeln', [
        _aufgabe(),
        {'bauteile': <Object?>[], 'leitungen': <Object?>[]},
      ]) as Map;
      for (final e in (r['regeln'] as Map).entries) {
        expect((e.value as Map)['beurteilt'], 0, reason: '${e.key}');
        expect((e.value as Map)['verstoesse'], isEmpty);
      }
    });
  });

  group('unabhängig von der Reihenfolge', () {
    List<T> gemischt<T>(List<T> liste, Zufall z) {
      final l = [...liste];
      for (var i = l.length - 1; i > 0; i--) {
        final j = z.ganz(i + 1);
        final t = l[i];
        l[i] = l[j];
        l[j] = t;
      }
      return l;
    }

    test('Verstöße und Beurteilte bleiben, wenn Listen gemischt werden', () {
      final pruefplaene = <(Map<String, Object?>, Map<String, Object?>)>[
        for (final b in [
          'selbsthaltung',
          'wendeschuetz',
          'stern-dreieck',
          'wendeschuetz-logo',
        ])
          for (final n in ['beschriftung-falsch', 'ohne-sicherung'])
            (beispielAufgabe(b), beispielLoesung(b, n)),
        (
          _aufgabe(zeiten: {'K1': 5}),
          _plan(
            [
              _b('A', 'schliesser', bmk: 'Q1', x: 100, y: 100),
              _b('B', 'spule_anzug', bmk: 'K1', x: 200, y: 100, zeit: 4),
              _b('C', 'hauptkontakt3', bmk: 'Q1', x: 300, y: 100),
              _b('D', 'oeffner_anzug', bmk: 'Q1', x: 500, y: 100),
            ],
            strompfade: [
              {'x': 100, 'nr': '2'},
              {'x': 102, 'nr': '1'},
              {'x': 320, 'nr': '2'},
              {'x': 800, 'nr': '9'},
            ],
          ),
        ),
      ];
      for (final (aufgabe, plan) in pruefplaene) {
        final erwartet = kern.rufe('PlanPruef.formregeln', [aufgabe, plan]);
        for (var seed = 1; seed <= 4; seed++) {
          final z = Zufall(seed);
          final mix = kopie(plan);
          mix['bauteile'] = gemischt(mix['bauteile'] as List, z);
          mix['leitungen'] = gemischt(mix['leitungen'] as List, z);
          if (mix['strompfade'] != null) {
            mix['strompfade'] = gemischt(mix['strompfade'] as List, z);
          }
          expect(
            kern.rufe('PlanPruef.formregeln', [aufgabe, mix]),
            erwartet,
            reason: 'Seed $seed',
          );
        }
      }
    });
  });

  group('Prüfung der Aufgabe', () {
    final selbst = beispielAufgabe('selbsthaltung');

    Map<String, Object?> mitZeile(Map<String, Object?> zeile) {
      final a = kopie(selbst);
      (a['anforderungen'] as List).add(zeile);
      return a;
    }

    test(
      'die Beispielaufgaben sind in Ordnung, ihre Musterlösung normgerecht',
      () {
        for (final b in [
          'selbsthaltung',
          'wendeschuetz',
          'stern-dreieck',
          'wendeschuetz-logo',
        ]) {
          expect(kern.pruefeAufgabe(beispielAufgabe(b)), isEmpty, reason: b);
        }
      },
    );

    /// Die Aufgabe ohne ihre Formzeilen, dafür mit einer Zeile für [regel].
    Map<String, Object?> nurFormzeile(String regel, int punkte) {
      final a = kopie(selbst);
      (a['anforderungen'] as List).removeWhere(
        (z) => (z as Map)['art'] == 'form',
      );
      (a['anforderungen'] as List).add({
        'id': 'f',
        'art': 'form',
        'regel': regel,
        'punkte': punkte,
      });
      return a;
    }

    List<String> geschenkt(Map<String, Object?> a) => [
      for (final f in kern.pruefeAufgabe(a))
        if (f.contains('geschenkt')) f,
    ];

    test('Punkte für eine Regel, die der Editor selbst erfüllt: geschenkt', () {
      for (final (regel, erlaubt) in [
        ('kennzeichen', ['freitext', 'auswahlliste']),
        ('anschluesse', ['freitext']),
        ('strompfade', ['von_hand']),
      ]) {
        final a = nurFormzeile(regel, 1);
        (a['beschriftung'] as Map)[regel] = 'automatisch';
        final f = kern.pruefeAufgabe(a);
        expect(f, hasLength(1), reason: regel);
        expect(f.single, contains('geschenkt'));
        expect(f.single, contains('Anforderung f'));
        // Auf den anderen Stufen ist dieselbe Zeile in Ordnung.
        for (final stufe in erlaubt) {
          (a['beschriftung'] as Map)[regel] = stufe;
          expect(geschenkt(a), isEmpty, reason: '$regel $stufe');
        }
        // Mit 0 Punkten ist nichts geschenkt.
        final ohnePunkte = nurFormzeile(regel, 0);
        (ohnePunkte['beschriftung'] as Map)[regel] = 'automatisch';
        expect(geschenkt(ohnePunkte), isEmpty, reason: '$regel ohne Punkte');
      }
    });

    test('ohne Angabe gilt Freitext, bei Strompfaden „automatisch“', () {
      final a = nurFormzeile('strompfade', 1)..remove('beschriftung');
      expect(geschenkt(a), hasLength(1));
      final k = nurFormzeile('kennzeichen', 1)..remove('beschriftung');
      expect(geschenkt(k), isEmpty);
      // Ein unbekannter Wert zählt wie keine Angabe.
      final u = nurFormzeile('kennzeichen', 1);
      (u['beschriftung'] as Map)['kennzeichen'] = 'zauberei';
      expect(geschenkt(u), isEmpty);
    });

    test('Regeln ohne Beschriftung lassen sich nie automatisch erfüllen', () {
      for (final regel in [
        'absicherung',
        'motorschutz',
        'zeitrelais',
        'geraeteart',
        'zuordnung',
      ]) {
        final a = nurFormzeile(regel, 2);
        a['beschriftung'] = {
          'kennzeichen': 'automatisch',
          'anschluesse': 'automatisch',
          'strompfade': 'automatisch',
        };
        expect(kern.pruefeAufgabe(a), isEmpty, reason: regel);
      }
    });

    test('setzt_voraus auf eine Formzeile', () {
      final a = kopie(selbst);
      for (final z in (a['anforderungen'] as List).cast<Map>()) {
        if (z['id'] == 'einschalten') {
          z['setzt_voraus'] = ['laeuft', 'form_kennzeichen'];
        }
      }
      final f = kern.pruefeAufgabe(a);
      expect(f, hasLength(1));
      expect(f.single, contains('form_kennzeichen'));
      expect(f.single, contains('Formregel'));
      // Auch eine Formzeile darf keine andere voraussetzen.
      final b = kopie(selbst);
      for (final z in (b['anforderungen'] as List).cast<Map>()) {
        if (z['id'] == 'form_kennzeichen') {
          z['setzt_voraus'] = ['form_anschluesse'];
        }
      }
      expect(kern.pruefeAufgabe(b).single, contains('Formregel'));
    });

    test('eine unbekannte Regel', () {
      final f = kern.pruefeAufgabe(
        mitZeile({'id': 'f', 'art': 'form', 'regel': 'farbe', 'punkte': 1}),
      );
      expect(f.single, contains('„farbe“'));
      expect(f.single, contains('gibt es nicht'));
      final ohne = kern.pruefeAufgabe(
        mitZeile({'id': 'f', 'art': 'form', 'punkte': 1}),
      );
      expect(ohne.single, contains('Es fehlt die Regel'));
    });

    test('ein Aufgabe mit solchen Fehlern lässt sich nicht bewerten', () {
      final a = mitZeile({
        'id': 'f',
        'art': 'form',
        'regel': 'farbe',
        'punkte': 1,
      });
      final r = kern.bericht(a, beispielLoesung('selbsthaltung', 'muster'));
      expect(r['fehler'], isA<String>());
    });

    group('Musterlösung', () {
      Map<String, Object?> mitFehler(
        void Function(Map<String, Map<String, Object?>>) aendere,
      ) {
        final a = kopie(selbst);
        final bauteile = {
          for (final b
              in ((a['musterloesung'] as Map)['bauteile'] as List).cast<Map>())
            b['id'] as String: b.cast<String, Object?>(),
        };
        aendere(bauteile);
        return a;
      }

      test(
        'Öffnerziffern an einem Schließer (statt 33-34 die falsche Paarung)',
        () {
          final a = mitFehler(
            (b) => b['B15']!['anschluesse'] = {'o': '21', 'u': '22'},
          );
          final f = kern.pruefeAufgabe(a);
          expect(f, hasLength(1));
          expect(f.single, contains('Anschlussbezeichnungen'));
          expect(f.single, contains('bezeichnet einen Öffner'));
          expect(f.single, startsWith('Die Musterlösung verstößt'));
        },
      );

      test('eine doppelte Ordnungsziffer', () {
        final a = mitFehler(
          (b) => b['B15']!['anschluesse'] = {'o': '13', 'u': '14'},
        );
        final f = kern.pruefeAufgabe(a);
        expect(f, hasLength(1));
        expect(f.single, contains('Ordnungsziffer 1'));
      });

      test('ein falscher Kennbuchstabe', () {
        final a = mitFehler((b) => b['B16']!['bmk'] = 'H1');
        final f = kern.pruefeAufgabe(a);
        expect(f, hasLength(1));
        expect(f.single, contains('Betriebsmittelkennzeichen'));
        expect(f.single, contains('Kennbuchstaben P oder E'));
      });

      test('auch wenn die Aufgabe die Regel gar nicht bewertet', () {
        final a = mitFehler((b) => b['B16']!['bmk'] = 'H1');
        (a['anforderungen'] as List).removeWhere(
          (z) => (z as Map)['art'] == 'form',
        );
        expect(kern.pruefeAufgabe(a), hasLength(1));
      });

      test('ein Schutzgerät ohne Kurzschlussschutz in der Musterlösung', () {
        final a = mitFehler((b) => b['B9']!['typ'] = 'motorschutzrelais');
        expect(
          kern.pruefeAufgabe(a).where((s) => s.contains('Absicherung')),
          isNotEmpty,
        );
      });

      test('die Zeit des Zeitrelais in der Musterlösung', () {
        final a = kopie(beispielAufgabe('stern-dreieck'));
        for (final b
            in ((a['musterloesung'] as Map)['bauteile'] as List).cast<Map>()) {
          if (b['typ'] == 'spule_anzug') b['zeit'] = 7;
        }
        final f = kern.pruefeAufgabe(a);
        expect(f.single, contains('Zeitrelais'));
        expect(f.single, contains('Zeit passt nicht'));
      });

      test(
        'Strompfadnummern der Musterlösung nur auf der Stufe „von Hand“',
        () {
          final a = kopie(selbst);
          expect(kern.pruefeAufgabe(a), isEmpty);
          (a['beschriftung'] as Map)['strompfade'] = 'von_hand';
          final f = kern.pruefeAufgabe(a);
          expect(f, isNotEmpty);
          expect(f.every((s) => s.contains('Strompfadnummern')), isTrue);
          expect(f.first, contains('keine Strompfadnummer'));
        },
      );

      test('eine Musterlösung, die kein Plan ist', () {
        final a = kopie(selbst);
        ((a['musterloesung'] as Map)['bauteile'] as List).add({
          'id': 'B1',
          'typ': 'schiene',
        });
        expect(
          kern.pruefeAufgabe(a).single,
          startsWith('Die Musterlösung ist kein gültiger Plan'),
        );
      });

      test('ohne Musterlösung gibt es nichts zu prüfen', () {
        final ohne = Map<String, Object?>.of(selbst)..remove('musterloesung');
        expect(kern.pruefeAufgabe(ohne), isEmpty);
      });
    });
  });

  group(
    'Vorschläge des Editors verstoßen nie gegen Kennzeichen und Anschlüsse',
    () {
      late PlanKernZugriff editor;

      setUpAll(() async {
        final web = await findeWebOrdner();
        final quelle = File(
          p.join(web.path, 'stromlaufplan', 'editor', 'beschriftung.js'),
        ).readAsStringSync();
        editor = await PlanKernZugriff.laden(zusatz: '$quelle\n$_platzierung');
      });
      tearDownAll(() => editor.freigeben());

      Map<String, Object?> baue(List<String> typen) =>
          (editor.rufe('Platzierung.baue', [typen]) as Map).cast();

      void pruefe(List<String> typen) {
        final plan = baue(typen);
        final r =
            editor.rufe('PlanPruef.formregeln', [_aufgabe(), plan]) as Map;
        expect(r['gueltig'], isTrue, reason: '${r['fehler']}');
        for (final name in ['kennzeichen', 'anschluesse']) {
          final eine = (r['regeln'] as Map)[name] as Map;
          expect(
            eine['verstoesse'],
            isEmpty,
            reason: '$name: ${eine['verstoesse']}',
          );
        }
      }

      test('ein Wendeschütz Schritt für Schritt', () {
        final typen = <String>[];
        for (final t in [
          'sicherung3',
          'ls1',
          'taster_oe',
          'taster_s',
          'spule',
          'hauptkontakt3',
          'schliesser',
          'schliesser',
          'oeffner',
          'spule',
          'hauptkontakt3',
          'schliesser',
          'oeffner',
          'motorschutzrelais',
          'oeffner',
          'schliesser',
          'motor3',
          'leuchte',
        ]) {
          typen.add(t);
          pruefe(typen);
        }
      });

      test('jeder Typ der Bibliothek für sich und zweimal hintereinander', () {
        final alle = (editor.rufe('Platzierung.typen') as List).cast<String>();
        expect(alle, isNotEmpty);
        for (final t in alle) {
          // Ein Kontakt gehört zu einem Betriebsmittel, das schon da ist.
          final davor = (editor.rufe('Platzierung.istKontakt', [t]) as bool)
              ? ['spule']
              : <String>[];
          pruefe([...davor, t]);
          pruefe([...davor, t, t]);
        }
      });

      test('Hauptsymbole und Kontakte gemischt, bis die Ordnungsziffern knapp werden', () {
        pruefe([
          'spule',
          'schliesser',
          'schliesser',
          'schliesser',
          'oeffner',
          'oeffner',
          'schliesser',
          'oeffner',
          'schliesser',
        ]);
        pruefe([
          'motorschutzrelais',
          'oeffner',
          'schliesser',
          'spule_anzug',
          'schliesser_anzug',
          'oeffner_anzug',
          'spule_abfall',
          'schliesser_abfall',
          'nothalt_oe',
          'schalter_s',
          'grenztaster_s',
          'naeherung_oe',
          'motorschutzschalter',
          'sicherung1',
          'leuchte',
          'motor6',
        ]);
      });
    },
  );
}

/// Setzt Bauteile wie der Editor: Hauptsymbole bekommen den Vorschlag für das
/// Kennzeichen, Kontakte gehören zum zuletzt gesetzten Betriebsmittel, alle
/// bekommen die Anschlussbezeichnungen nach Regel.
const _platzierung = '''
var Platzierung = {
  istKontakt: function (typ) {
    var e = PlanBibliothek.eintrag(typ);
    return e.rolle === 'kontakt' && e.antrieb === null;
  },
  typen: function () {
    return PlanBibliothek.typen().map(function (e) { return e.typ; }).filter(function (t) {
      var e = PlanBibliothek.eintrag(t);
      return e.rolle !== 'quelle' && e.rolle !== 'text' && e.rolle !== 'inneres';
    });
  },
  baue: function (typen) {
    var bauteile = [];
    typen.forEach(function (typ, i) {
      var e = PlanBibliothek.eintrag(typ);
      var bmk = '';
      if (e.antrieb !== null) bmk = PlanBeschriftung.vorschlagKennzeichen(bauteile, typ);
      else if (e.rolle === 'kontakt') {
        var g = PlanBeschriftung.vorschlagGehoertZu(bauteile);
        bmk = g ? g.bmk : '';
      }
      var b = { id: 'B' + (i + 1), typ: typ, x: 100 + 100 * i, y: 100, bmk: bmk, anschluesse: {} };
      b.anschluesse = PlanBeschriftung.anschlussVorschlag(bauteile.concat([b]), b);
      bauteile.push(b);
    });
    return { bauteile: bauteile, leitungen: [] };
  }
};
''';
