import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

/// Erwartete Tabelle der Architektur 2.1: typ → (Gruppe, Pole, rolle, antrieb,
/// Buchstaben, Anschlussregel).
typedef _Zeile = (
  String gruppe,
  int? pole,
  String rolle,
  String? antrieb,
  List<String>? buchstaben,
  String? regel,
);

const _hilfsOhneAntrieb = ('Kontakte', 1, 'kontakt', null, null, 'hilfs');
const _verzoegert = ('Kontakte', 1, 'kontakt', null, null, 'hilfs_verzoegert');

final _tabelle = <String, _Zeile>{
  'schiene': ('Versorgung', null, 'quelle', null, <String>[], null),
  'sicherung1': ('Schutz', 1, 'schutz', 'sicherung', ['F'], 'haupt'),
  'sicherung3': ('Schutz', 3, 'schutz', 'sicherung', ['F'], 'haupt'),
  'ls1': ('Schutz', 1, 'schutz', 'leitungsschutzschalter', ['F'], 'haupt'),
  'ls3': ('Schutz', 3, 'schutz', 'leitungsschutzschalter', ['F'], 'haupt'),
  'motorschutzschalter': (
    'Schutz',
    3,
    'schutz',
    'motorschutzschalter',
    ['Q', 'F'],
    'haupt',
  ),
  'motorschutzrelais': (
    'Schutz',
    3,
    'schutz',
    'motorschutzrelais',
    ['F'],
    'haupt',
  ),
  'schliesser': _hilfsOhneAntrieb,
  'oeffner': _hilfsOhneAntrieb,
  'hauptkontakt3': ('Kontakte', 3, 'kontakt', null, null, 'haupt'),
  'schliesser_anzug': _verzoegert,
  'oeffner_anzug': _verzoegert,
  'schliesser_abfall': _verzoegert,
  'oeffner_abfall': _verzoegert,
  for (final (stamm, gruppe, antrieb, b) in [
    ('taster', 'Betätigung', 'taster', 'S'),
    ('schalter', 'Betätigung', 'schalter', 'S'),
    ('nothalt', 'Betätigung', 'not_halt', 'S'),
    ('grenztaster', 'Sensoren', 'grenztaster', 'B'),
    ('naeherung', 'Sensoren', 'naeherungsschalter', 'B'),
  ])
    for (final art in ['s', 'oe'])
      '${stamm}_$art': (gruppe, 1, 'kontakt', antrieb, [b], 'hilfs'),
  'spule': ('Spulen', null, 'spule', 'schuetz', ['Q', 'K'], 'spule'),
  'spule_anzug': ('Spulen', null, 'spule', 'zeitrelais_anzug', ['K'], 'spule'),
  'spule_abfall': (
    'Spulen',
    null,
    'spule',
    'zeitrelais_abfall',
    ['K'],
    'spule',
  ),
  'leuchte': ('Verbraucher', null, 'verbraucher', 'leuchte', ['P', 'E'], null),
  'motor3': ('Verbraucher', null, 'verbraucher', 'motor3', ['M'], 'fest'),
  'motor6': ('Verbraucher', null, 'verbraucher', 'motor6', ['M'], 'fest'),
  'text': ('Sonstiges', null, 'text', null, <String>[], null),
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> eintrag(String typ) =>
      (kern.rufe('PlanBibliothek.eintrag', [typ]) as Map).cast();

  /// Lage der Anschlüsse als key → [x, y].
  Map<String, List<int>> lagen(
    String typ,
    int dreh, [
    int x = 100,
    int y = 200,
  ]) {
    final liste = kern.rufe('PlanBibliothek.anschlussLagen', [
      {'typ': typ, 'x': x, 'y': y, 'dreh': dreh},
    ]) as List;
    return {
      for (final a in liste)
        (a as Map)['key'] as String: [a['x'] as int, a['y'] as int],
    };
  }

  group('Tabelle', () {
    test('alle Typen der Architektur sind da, und nur diese', () {
      final typen = [
        for (final e in kern.rufe('PlanBibliothek.typen') as List)
          (e as Map)['typ'],
      ];
      expect(typen, unorderedEquals(_tabelle.keys));
    });

    for (final MapEntry(key: typ, value: z) in _tabelle.entries) {
      test(typ, () {
        final e = eintrag(typ);
        expect(e['gruppe'], z.$1);
        expect(e['pole'], z.$2);
        expect(e['rolle'], z.$3);
        expect(e['antrieb'], z.$4);
        expect(e['buchstaben'], z.$5);
        expect(e['anschlussregel'], z.$6);
        expect(e['name'], isA<String>());
        expect(e['symbol'], isA<String>());
      });
    }

    test('Ruhelage und Verzögerung der Kontakte', () {
      expect(eintrag('schliesser')['ruhe'], 's');
      expect(eintrag('oeffner')['ruhe'], 'oe');
      expect(eintrag('hauptkontakt3')['ruhe'], 's');
      expect(eintrag('taster_oe')['ruhe'], 'oe');
      expect(eintrag('oeffner_abfall')['verzoegerung'], 'abfall');
      expect(eintrag('schliesser_anzug')['verzoegerung'], 'anzug');
      expect(eintrag('spule_abfall')['verzoegerung'], 'abfall');
      expect(eintrag('spule')['verzoegerung'], isNull);
    });

    test('Namen für Lernende', () {
      expect(eintrag('schliesser')['name'], 'Schließer');
      expect(eintrag('taster_oe')['name'], 'Taster (Öffner)');
      expect(eintrag('spule_anzug')['name'], 'Spule, anzugverzögert');
    });

    test('unbekannter Typ gibt null', () {
      expect(kern.rufe('PlanBibliothek.eintrag', ['gibtsnicht']), isNull);
      expect(kern.rufe('PlanBibliothek.eintrag', ['toString']), isNull);
    });

    test('Typen einer Gruppe', () {
      final namen = [
        for (final e
            in kern.rufe('PlanBibliothek.typenDerGruppe', ['Sensoren']) as List)
          (e as Map)['typ'],
      ];
      expect(namen, [
        'grenztaster_s',
        'grenztaster_oe',
        'naeherung_s',
        'naeherung_oe',
      ]);
      expect(kern.rufe('PlanBibliothek.gruppen'), contains('Kontakte'));
    });
  });

  group('Anschlusslagen', () {
    test('Schließer in allen vier Drehungen', () {
      expect(lagen('schliesser', 0), {
        'o': [100, 200],
        'u': [100, 240],
      });
      expect(lagen('schliesser', 90), {
        'o': [100, 200],
        'u': [60, 200],
      });
      expect(lagen('schliesser', 180), {
        'o': [100, 200],
        'u': [100, 160],
      });
      expect(lagen('schliesser', 270), {
        'o': [100, 200],
        'u': [140, 200],
      });
    });

    test('dreipoliges Schutzorgan in allen vier Drehungen', () {
      expect(lagen('ls3', 0), {
        'o1': [100, 200],
        'u1': [100, 240],
        'o2': [120, 200],
        'u2': [120, 240],
        'o3': [140, 200],
        'u3': [140, 240],
      });
      expect(lagen('ls3', 90), {
        'o1': [100, 200],
        'u1': [60, 200],
        'o2': [100, 220],
        'u2': [60, 220],
        'o3': [100, 240],
        'u3': [60, 240],
      });
      expect(lagen('ls3', 180), {
        'o1': [100, 200],
        'u1': [100, 160],
        'o2': [80, 200],
        'u2': [80, 160],
        'o3': [60, 200],
        'u3': [60, 160],
      });
      expect(lagen('ls3', 270), {
        'o1': [100, 200],
        'u1': [140, 200],
        'o2': [100, 180],
        'u2': [140, 180],
        'o3': [100, 160],
        'u3': [140, 160],
      });
    });

    test('einpoliges Schutzorgan heißt o1 und u1', () {
      expect(lagen('ls1', 0).keys, ['o1', 'u1']);
    });

    test('Motor mit drei Klemmen in allen vier Drehungen', () {
      expect(lagen('motor3', 0), {
        'u1': [100, 200],
        'v1': [120, 200],
        'w1': [140, 200],
      });
      expect(lagen('motor3', 90), {
        'u1': [100, 200],
        'v1': [100, 220],
        'w1': [100, 240],
      });
      expect(lagen('motor3', 180), {
        'u1': [100, 200],
        'v1': [80, 200],
        'w1': [60, 200],
      });
      expect(lagen('motor3', 270), {
        'u1': [100, 200],
        'v1': [100, 180],
        'w1': [100, 160],
      });
    });

    test('Motor mit sechs Klemmen: unten W2 U2 V2', () {
      expect(lagen('motor6', 0), {
        'u1': [100, 200],
        'v1': [120, 200],
        'w1': [140, 200],
        'w2': [100, 280],
        'u2': [120, 280],
        'v2': [140, 280],
      });
      expect(lagen('motor6', 90), {
        'u1': [100, 200],
        'v1': [100, 220],
        'w1': [100, 240],
        'w2': [20, 200],
        'u2': [20, 220],
        'v2': [20, 240],
      });
      expect(lagen('motor6', 180)['w2'], [100, 120]);
      expect(lagen('motor6', 270)['w2'], [180, 200]);
    });

    test('Zweipolige Symbole stapeln ohne Versatz', () {
      expect(lagen('schliesser', 0)['u'], lagen('spule', 0, 100, 240)['o']);
    });

    test('alle Lagen liegen auf dem Raster', () {
      final typen = (kern.rufe('PlanBibliothek.typen') as List).cast<Map>();
      for (final e in typen) {
        for (final dreh in [0, 90, 180, 270]) {
          for (final MapEntry(key: k, value: v) in lagen(
            e['typ'] as String,
            dreh,
            0,
            0,
          ).entries) {
            expect(v[0] % 10, 0, reason: '${e['typ']} $dreh $k');
            expect(v[1] % 10, 0, reason: '${e['typ']} $dreh $k');
          }
        }
      }
    });

    test('Schiene und Text haben keine Anschlüsse; die Schiene eine Linie', () {
      expect(lagen('schiene', 0), isEmpty);
      expect(lagen('text', 0), isEmpty);
      expect(
        kern.rufe('PlanBibliothek.schienenLinie', [
          {'typ': 'schiene', 'x': 40, 'y': 40, 'laenge': 600},
        ]),
        {'x1': 40, 'y1': 40, 'x2': 640, 'y2': 40},
      );
    });
  });

  group('Auswahllisten', () {
    List<String> auswahl(String typ) => [
      for (final a in eintrag(typ)['auswahl'] as List) '$a',
    ];
    bool richtig(String typ, String paar, [Object? kontext]) =>
        kern.rufe('PlanBibliothek.paarRichtig', [typ, paar, kontext]) as bool;

    test('beim Öffner stehen richtige und falsche Einträge', () {
      final liste = auswahl('oeffner');
      expect(liste, containsAll(['11-12', '21-22', '13-14', '33-34']));
      final richtige = liste.where((p) => richtig('oeffner', p)).toList();
      final falsche = liste.where((p) => !richtig('oeffner', p)).toList();
      expect(richtige, containsAll(['11-12', '21-22', '31-32']));
      expect(
        falsche,
        containsAll(['13-14', '15-16', '95-96', '1-2', '3-4', 'A1-A2']),
      );
    });

    test('Regeln der Hilfskontakte', () {
      expect(richtig('schliesser', '13-14'), isTrue);
      expect(richtig('schliesser', '14-13'), isTrue);
      expect(richtig('schliesser', '13-24'), isFalse);
      expect(richtig('schliesser', '3-4'), isFalse);
      expect(richtig('oeffner_anzug', '15-16'), isTrue);
      expect(richtig('oeffner_anzug', '11-12'), isFalse);
      expect(richtig('schliesser_abfall', '27-28'), isTrue);
    });

    test('Motorschutzrelais: Öffner 95-96, Schließer 97-98', () {
      const k = {'antrieb': 'motorschutzrelais'};
      expect(richtig('oeffner', '95-96', k), isTrue);
      expect(richtig('oeffner', '11-12', k), isFalse);
      expect(richtig('schliesser', '97-98', k), isTrue);
      expect(richtig('schliesser', '95-96', k), isFalse);
      expect(richtig('oeffner', '95-96'), isFalse);
    });

    test(
      'Hand- und Sensorbetätigung darf ohne Ordnungsziffer bezeichnet sein',
      () {
        const k = {'antrieb': 'taster'};
        expect(richtig('taster_oe', '1-2', k), isTrue);
        expect(richtig('taster_oe', '11-12', k), isTrue);
        expect(richtig('taster_s', '3-4', k), isTrue);
        expect(richtig('taster_s', '13-14', k), isTrue);
        expect(richtig('taster_oe', '3-4', k), isFalse);
        expect(richtig('taster_s', '1-2', k), isFalse);
        expect(richtig('oeffner', '1-2', {'antrieb': 'schuetz'}), isFalse);
        expect(richtig('oeffner', '1-2'), isFalse);
        expect(richtig('oeffner_anzug', '5-6', {'antrieb': 'taster'}), isFalse);
      },
    );

    test('Spule und Hauptstrombahnen', () {
      expect(richtig('spule', 'A1-A2'), isTrue);
      expect(richtig('spule', '1-2'), isFalse);
      expect(richtig('hauptkontakt3', '3-4', {'pol': 2}), isTrue);
      expect(richtig('hauptkontakt3', '3-4', {'pol': 3}), isFalse);
      expect(richtig('ls1', '1-2'), isTrue);
    });

    test('Typen ohne Regel haben keine Auswahl', () {
      expect(eintrag('leuchte')['auswahl'], isNull);
      expect(eintrag('motor3')['auswahl'], isNull);
      expect(auswahl('spule'), contains('A1-A2'));
    });
  });
}
