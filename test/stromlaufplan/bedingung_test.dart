// Die Sprache der Anforderungen im Prüfkern des Stromlaufplans: Beobachtungs-
// größen, vorher/steigt/faellt, die Bedingung `A -> B`, die eintreten muss,
// die Hülle von setzt_voraus und die Namen der Betriebsmittel. Kleine Aufgaben
// über kleinen Plänen aus schaltungen.dart; ob ein Gegenbeispiel stimmt, prüft
// das Nachspielen mit dem Simulationskern.
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import 'schaltungen.dart';

const _grundNie =
    'Die Situation, die diese Anforderung prüft, kommt in dieser Schaltung '
    'nie vor.';

Map<String, Object?> _aufgabe(
  Map<String, String> betriebsmittel,
  List<Map<String, Object?>> anforderungen,
) => {
  'titel': 'Test',
  'betriebsmittel': [
    for (final e in betriebsmittel.entries)
      {'kennzeichen': e.key, 'art': e.value},
  ],
  'anforderungen': anforderungen,
};

Map<String, Object?> _anf(
  String id,
  String art,
  String ausdruck, {
  int punkte = 1,
  List<String> voraus = const [],
}) => {
  'id': id,
  'art': art,
  'ausdruck': ausdruck,
  'punkte': punkte,
  if (voraus.isNotEmpty) 'setzt_voraus': voraus,
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  final tasterLeuchte = tasterUndSchalter().plan;
  final tasterAufgabe = {
    'S1': 'taster',
    'S2': 'schalter',
    'P1': 'leuchte',
    'P2': 'leuchte',
  };

  group('Bedingung muss eintreten', () {
    test('eine Bedingung, die nie eintritt, zählt nicht und hat keines', () {
      final aufgabe = _aufgabe(tasterAufgabe, [
        _anf('p1', 'erreichbar', 'P1'),
        // P2 leuchtet genau dann, wenn S2 an ist: Die Bedingung gilt nie.
        _anf(
          'nie',
          'immer',
          'P2 und nicht S2 -> P1',
          punkte: 2,
          voraus: ['p1'],
        ),
        _anf('folge', 'immer', 'nicht P1 oder S1', punkte: 3, voraus: ['nie']),
        _anf('gut', 'immer', 'S1 -> P1', punkte: 4, voraus: ['p1']),
      ]);
      final bericht = kern.bericht(aufgabe, tasterLeuchte);
      final nie = zeile(bericht, 'nie');
      expect(nie['erfuellt'], isTrue);
      expect(nie['erreicht'], 0);
      expect(nie['nicht_angerechnet'], isTrue);
      expect(nie['grund'], _grundNie);
      expect(nie.containsKey('gegenbeispiel'), isFalse);
      // Was sie voraussetzt, zählt ebenfalls nicht, mit dem Namen des Grundes.
      final folge = zeile(bericht, 'folge');
      expect(folge['erreicht'], 0);
      expect(folge['grund_id'], 'nie');
      expect(
        folge['grund'],
        'Zählt erst, wenn die Situation eintritt, die „nie“ prüft; sie kommt in dieser Schaltung nie vor.',
      );
      // Eine Bedingung, die eintritt, zählt.
      expect(zeile(bericht, 'gut')['erreicht'], 4);
      expect(bericht['punkte'], 5);
    });

    test('mit dem Text der Anforderung im Grund der Folge', () {
      final aufgabe = _aufgabe(tasterAufgabe, [
        _anf('p1', 'erreichbar', 'P1'),
        {..._anf('nie', 'immer', 'P2 und nicht S2 -> P1'), 'text': 'Nie'},
        _anf('folge', 'immer', 'S1 -> P1', punkte: 1, voraus: ['nie']),
      ]);
      final folge = zeile(kern.bericht(aufgabe, tasterLeuchte), 'folge');
      expect(
        folge['grund'],
        'Zählt erst, wenn die Situation eintritt, die „Nie“ prüft; sie kommt in dieser Schaltung nie vor.',
      );
    });

    test('ist die Bedingung erfüllt, gilt die Implikation wie jede andere', () {
      final aufgabe = _aufgabe(tasterAufgabe, [
        _anf('p1', 'erreichbar', 'P1'),
        _anf('falsch', 'immer', 'S2 -> P1', voraus: ['p1']),
      ]);
      final plan = tasterLeuchte;
      final bericht = kern.bericht(aufgabe, plan);
      expect(verletzt(bericht), {'falsch'});
      pruefeGegenbeispiel(kern, aufgabe, plan, bericht, 'falsch');
    });

    test('nur die Implikation auf oberster Ebene braucht ihre Bedingung', () {
      final aufgabe = _aufgabe(tasterAufgabe, [
        _anf('p1', 'erreichbar', 'P1'),
        // Eine Implikation in Klammern unter „nicht“ ist keine Bedingung.
        _anf('innen', 'immer', 'nicht (P2 und nicht S2 und nicht P1)'),
      ]);
      final z = zeile(kern.bericht(aufgabe, tasterLeuchte), 'innen');
      expect(z['erfuellt'], isTrue);
      expect(z['erreicht'], 1);
    });
  });

  group('Beobachtungsgrößen', () {
    test('Taster, Schalter und Leuchte', () {
      final aufgabe = _aufgabe(tasterAufgabe, [
        _anf('a', 'immer', 'S1 -> P1 und nicht P2 oder S2'),
        _anf('b', 'immer', 'S2 -> P2'),
        _anf('c', 'immer', 'P2 -> S2'),
        _anf('d', 'erreichbar', 'P1 und P2'),
      ]);
      final bericht = kern.bericht(aufgabe, tasterLeuchte);
      expect(verletzt(bericht), isEmpty);
      // S1 (Taster) und S2 (Schalter): zwei Startstellungen, vier mit Taster.
      expect(bericht['zustaende'], 4);
    });

    test('der Start enthält jede Stellung der Schalter', () {
      final aufgabe = _aufgabe(tasterAufgabe, [
        _anf('aus', 'immer', 'nicht P2'),
      ]);
      final bericht = kern.bericht(aufgabe, tasterLeuchte);
      final z = zeile(bericht, 'aus');
      expect(z['erfuellt'], isFalse);
      // Kürzestes Gegenbeispiel: S2 steht schon beim Einschalten auf Ein.
      expect(z['ablauf'], isEmpty);
      expect(z['start'], [2]);
      pruefeGegenbeispiel(kern, aufgabe, tasterLeuchte, bericht, 'aus');
    });

    test('oeffner und schliesser kommen aus den Kontaktsymbolen', () {
      final aufgabe = _aufgabe(
        {'S0': 'taster', 'S1': 'taster', 'Q1': 'schuetz'},
        [
          _anf('o0', 'immer', 'oeffner(S0)'),
          _anf('s1', 'immer', 'schliesser(S1)'),
          _anf('o1', 'immer', 'oeffner(S1)'),
          _anf('s0', 'immer', 'schliesser(S0)'),
        ],
      );
      final plan = selbsthaltung().plan;
      final bericht = kern.bericht(aufgabe, plan);
      expect(verletzt(bericht), {'o1', 's0'});
      for (final id in ['o1', 's0']) {
        pruefeGegenbeispiel(kern, aufgabe, plan, bericht, id);
      }
    });

    test('ein Kontakt, der nirgends angeschlossen ist, zählt nicht', () {
      final aufgabe = _aufgabe(
        {'S0': 'taster', 'S1': 'taster', 'Q1': 'schuetz'},
        [_anf('o0', 'immer', 'oeffner(S0)')],
      );
      final s = selbsthaltung()..bauteil('LOS', 'taster_s', 'S0');
      expect(verletzt(kern.bericht(aufgabe, s.plan)), isEmpty);
    });

    test('ein angeschlossener Schließer am selben Taster hebt oeffner auf', () {
      final aufgabe = _aufgabe(
        {'S0': 'taster', 'S1': 'taster', 'Q1': 'schuetz'},
        [_anf('o0', 'immer', 'oeffner(S0)')],
      );
      final s = selbsthaltung()
        ..bauteil('ZU', 'taster_s', 'S0')
        ..kette(['ZU.o', 'L2'])
        ..kette(['ZU.u', 'N']);
      expect(verletzt(kern.bericht(aufgabe, s.plan)), {'o0'});
    });

    test(
      'Schutzorgan: ausgelöst; Auslösen und Zurücksetzen sind Ereignisse',
      () {
        final aufgabe = _aufgabe(
          {
            'S0': 'taster',
            'S1': 'taster',
            'F2': 'motorschutzrelais',
            'Q1': 'schuetz',
          },
          [
            _anf('q1', 'erreichbar', 'Q1'),
            _anf('aus', 'immer', 'F2 -> nicht Q1', voraus: ['q1']),
            _anf(
              'weg',
              'immer',
              'nicht (vorher(F2) und nicht F2)',
              voraus: ['q1'],
            ),
          ],
        );
        final plan = selbsthaltung(schutzrelais: true).plan;
        final bericht = kern.bericht(aufgabe, plan);
        expect(verletzt(bericht), {'weg'});
        final text = (zeile(bericht, 'weg')['gegenbeispiel'] as List)
            .cast<String>();
        expect(text.last, startsWith('F2 zurücksetzen'));
        pruefeGegenbeispiel(kern, aufgabe, plan, bericht, 'weg');
      },
    );

    test('rechts, links und kurzschluss beim Wendeschütz', () {
      final aufgabe = _aufgabe(
        {
          'S1': 'schalter',
          'F1': 'sicherung',
          'Q1': 'schuetz',
          'Q2': 'schuetz',
          'M1': 'motor3',
        },
        [
          _anf('r', 'erreichbar', 'rechts(M1)'),
          _anf('l', 'erreichbar', 'links(M1)'),
          _anf(
            'q1',
            'immer',
            'Q1 und nicht F1 -> rechts(M1) und nicht links(M1)',
          ),
          _anf(
            'q2',
            'immer',
            'Q2 und nicht F1 -> links(M1) und nicht rechts(M1)',
          ),
          _anf('nie', 'immer', 'nicht (Q1 und Q2)'),
          _anf(
            'ks',
            'immer',
            'nicht kurzschluss',
            punkte: 5,
            voraus: ['r', 'l'],
          ),
        ],
      );
      final mit = kern.bericht(aufgabe, wendeschuetz(verriegelt: true).plan);
      expect(verletzt(mit), isEmpty);
      expect(mit['punkte'], 10);

      // Ohne Verriegelung schaltet ein Schütz ab, während das andere anzieht:
      // Beide Hauptkontakte sind einen Augenblick zugleich zu.
      final plan = wendeschuetz(verriegelt: false).plan;
      final ohne = kern.bericht(aufgabe, plan);
      expect(verletzt(ohne), {'ks'});
      expect(zeile(ohne, 'ks')['erreicht'], 0);
      final text = (zeile(ohne, 'ks')['gegenbeispiel'] as List).cast<String>();
      expect(text.last, startsWith('S1 '));
      expect(text.last, contains('Kurzschluss'));
      expect(text.last, contains('F1 löst aus'));
      pruefeGegenbeispiel(kern, aufgabe, plan, ohne, 'ks');
    });

    test('Kurzschluss: ungeschützt und hinter einer Sicherung', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'S2': 'schalter', 'F1': 'sicherung'},
        [_anf('ks', 'immer', 'nicht kurzschluss')],
      );
      final ohneSicherung = _aufgabe(
        {'S1': 'schalter', 'S2': 'schalter'},
        [_anf('ks', 'immer', 'nicht kurzschluss')],
      );
      for (final (aufg, s) in [
        (aufgabe, kurzschlussHinterSicherung()),
        (ohneSicherung, kurzschlussUngeschuetzt()),
      ]) {
        final bericht = kern.bericht(aufg, s.plan);
        expect(verletzt(bericht), {'ks'});
        // Der kürzeste Weg: S1 steht schon beim Einschalten auf Ein.
        expect(zeile(bericht, 'ks')['ablauf'], isEmpty);
        pruefeGegenbeispiel(kern, aufg, s.plan, bericht, 'ks');
      }
    });

    test('vorher, steigt und faellt', () {
      final aufgabe = _aufgabe(
        {'S0': 'taster', 'S1': 'taster', 'Q1': 'schuetz'},
        [
          _anf('q1', 'erreichbar', 'Q1'),
          _anf('an', 'immer', 'steigt(Q1) -> S1', voraus: ['q1']),
          _anf('ab', 'immer', 'faellt(Q1) -> S0', voraus: ['q1']),
          _anf(
            'halt',
            'immer',
            'vorher(Q1) und nicht S0 -> Q1',
            voraus: ['q1'],
          ),
          _anf('falsch', 'immer', 'steigt(Q1) -> S0', voraus: ['q1']),
        ],
      );
      final plan = selbsthaltung().plan;
      final bericht = kern.bericht(aufgabe, plan);
      expect(verletzt(bericht), {'falsch'});
      pruefeGegenbeispiel(kern, aufgabe, plan, bericht, 'falsch');
    });

    test('der Ablauf einer Zeit ist ein Ereignis: steigt und faellt', () {
      for (final (typ, ausdruck) in [
        ('anzug', 'steigt(K1) -> S1 und P1'),
        ('abfall', 'faellt(K1) -> nicht S1 und nicht P1'),
      ]) {
        final aufgabe = _aufgabe(
          {'S1': 'schalter', 'K1': 'zeitrelais_$typ', 'P1': 'leuchte'},
          [
            _anf('p1', 'erreichbar', 'P1'),
            _anf('zeit', 'immer', ausdruck, voraus: ['p1']),
          ],
        );
        final bericht = kern.bericht(aufgabe, zeitrelais(typ).plan);
        expect(verletzt(bericht), isEmpty, reason: typ);
        expect(bericht['punkte'], 2, reason: typ);
      }
    });

    test('ein Zeitablauf steht im Gegenbeispiel in Worten', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K1': 'zeitrelais_anzug', 'P1': 'leuchte'},
        [_anf('nie', 'immer', 'nicht P1')],
      );
      final plan = zeitrelais('anzug').plan;
      final bericht = kern.bericht(aufgabe, plan);
      final z = zeile(bericht, 'nie');
      expect(
        (z['gegenbeispiel'] as List).last,
        startsWith('Die Zeit von K1 läuft ab'),
      );
      expect(z['ablauf'], [
        [2, 1],
      ]);
      pruefeGegenbeispiel(kern, aufgabe, plan, bericht, 'nie');
    });

    test('Stern und Dreieck am Motor mit sechs Klemmen', () {
      final aufgabe = _aufgabe(
        {
          'S1': 'schalter',
          'F1': 'sicherung',
          'Q1': 'schuetz',
          'Q2': 'schuetz',
          'Q3': 'schuetz',
          'K4': 'zeitrelais_anzug',
          'M1': 'motor6',
        },
        [
          _anf('s', 'erreichbar', 'stern(M1)'),
          _anf('d', 'erreichbar', 'dreieck(M1)'),
          _anf(
            'um',
            'immer',
            'steigt(K4) und nicht F1 -> dreieck(M1) und nicht stern(M1)',
          ),
          _anf('ks', 'immer', 'nicht kurzschluss', voraus: ['s', 'd']),
        ],
      );
      final bericht = kern.bericht(aufgabe, sternDreieck().plan);
      expect(verletzt(bericht), isEmpty);
      expect(bericht['punkte'], 4);
    });
  });

  group('Namen', () {
    test('mit Anlagenziffer und führendem Minuszeichen im Plan', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('S0', 'taster_oe', '1S0')
        ..bauteil('S1', 'taster_s', '-1S1')
        ..bauteil('K', 'schliesser', '1Q1')
        ..bauteil('A', 'spule', '1Q1')
        ..kette(['L1', 'S0.o'])
        ..kette(['S0.u', 'S1.o'])
        ..draht('S0.u', 'K.o')
        ..kette(['S1.u', 'K.u', 'A.o'])
        ..kette(['A.u', 'N']);
      final aufgabe = _aufgabe(
        {'1S0': 'taster', '1S1': 'taster', '1Q1': 'schuetz'},
        [
          _anf('q', 'erreichbar', '1Q1'),
          _anf(
            'halt',
            'immer',
            'vorher(1Q1) und nicht 1S0 -> 1Q1',
            voraus: ['q'],
          ),
          _anf('ein', 'immer', '1S1 und nicht 1S0 -> 1Q1', voraus: ['q']),
        ],
      );
      expect(kern.pruefeAufgabe(aufgabe), isEmpty);
      final bericht = kern.bericht(aufgabe, s.plan);
      expect(verletzt(bericht), isEmpty);
      expect(bericht['punkte'], 3);
    });

    test('Stichworte der Sprache sind kein Kennzeichen', () {
      final aufgabe = _aufgabe(
        {'und': 'taster', 'stern': 'taster'},
        [_anf('a', 'immer', '1')],
      );
      expect(kern.pruefeAufgabe(aufgabe), hasLength(2));
    });
  });

  group('Voraussetzungen', () {
    test(
      'die Hülle: eine verletzte Voraussetzung im Kreis oder in der Kette',
      () {
        final aufgabe = _aufgabe(tasterAufgabe, [
          _anf('p1', 'erreichbar', 'P1'),
          _anf('a', 'immer', 'S2 -> P1', voraus: ['b']),
          _anf('b', 'immer', 'S1 -> P1', voraus: ['c']),
          _anf('c', 'immer', 'nicht P2', voraus: ['b']),
        ]);
        final bericht = kern.bericht(aufgabe, tasterLeuchte);
        // c ist verletzt (S2 schaltet P2); a und b hängen daran, auch im Kreis.
        expect(verletzt(bericht), {'a', 'c'});
        expect(zeile(bericht, 'b')['erreicht'], 0);
        expect(zeile(bericht, 'b')['grund_id'], 'c');
      },
    );

    test('es gibt keine Korrektur im Bericht', () {
      final bericht = kern.bericht(
        beispielAufgabe('selbsthaltung'),
        beispielLoesung('selbsthaltung', 'ohne-selbsthaltung'),
      );
      expect(bericht.containsKey('korrektur'), isFalse);
    });
  });
}
