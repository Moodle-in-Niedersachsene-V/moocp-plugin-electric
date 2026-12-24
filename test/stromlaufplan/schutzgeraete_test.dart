// Ein anderes Schutzorgan unter dem geforderten Kennzeichen: Wann gilt es als
// vorhanden, wird es nach seinem Verhalten beurteilt, was ist es wert (weitere
// zulässige Art oder Formregel `geraeteart`), und was sagen Bericht und Rückmeldung?
import 'dart:convert';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bericht.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

/// Motor M1 über Q1 mit Selbsthaltung, im Hauptstromkreis das Gerät [typ] mit
/// dem Kennzeichen [bmk] (leer: ohne). [kontakt] ist sein Hilfskontakt in Reihe
/// zur Spule, `null`: keiner.
Map<String, Object?> _plan(String? typ, {String bmk = 'F2', String? kontakt}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('H', 'hauptkontakt3', 'Q1')
    ..bauteil('M', 'motor3', 'M1')
    ..bauteil('S0', 'taster_oe', 'S0')
    ..bauteil('S1', 'taster_s', 'S1')
    ..bauteil('K', 'schliesser', 'Q1')
    ..bauteil('A', 'spule', 'Q1');
  if (typ != null) s.bauteil('F', typ, bmk);
  if (kontakt != null) s.bauteil('FK', kontakt, bmk);
  for (final (i, klemme) in ['u1', 'v1', 'w1'].indexed) {
    final pol = i + 1;
    s.kette(['L$pol', 'H.o$pol']);
    if (typ == null) {
      s.kette(['H.u$pol', 'M.$klemme']);
    } else {
      s
        ..kette(['H.u$pol', 'F.o$pol'])
        ..kette(['F.u$pol', 'M.$klemme']);
    }
  }
  s
    ..kette(['L1', 'S0.o'])
    ..kette(['S0.u', 'S1.o'])
    ..draht('S0.u', 'K.o')
    ..kette(['S1.u', 'K.u']);
  if (kontakt == null) {
    s.kette(['K.u', 'A.o']);
  } else {
    s
      ..kette(['K.u', 'FK.o'])
      ..kette(['FK.u', 'A.o']);
  }
  s.kette(['A.u', 'N']);
  return s.plan;
}

/// Die Aufgabe zu [_plan]; [auch] und [mitRegel] sind, was die Tests ändern.
Map<String, Object?> _aufgabe({
  String art = 'motorschutzrelais',
  List<Object?>? auch,
  bool mitRegel = false,
}) => {
  'titel': 'Schutzgerät',
  'betriebsmittel': [
    {'kennzeichen': 'S0', 'art': 'taster'},
    {'kennzeichen': 'S1', 'art': 'taster'},
    {'kennzeichen': 'F2', 'art': art, 'auch_zulaessig': ?auch},
    {'kennzeichen': 'Q1', 'art': 'schuetz'},
    {'kennzeichen': 'M1', 'art': 'motor3'},
  ],
  'anforderungen': [
    {'id': 'laeuft', 'art': 'erreichbar', 'ausdruck': 'M1', 'punkte': 0},
    {
      'id': 'ein',
      'art': 'immer',
      'ausdruck': 'S1 und nicht S0 und nicht F2 -> Q1',
      'punkte': 2,
      'setzt_voraus': ['laeuft'],
      'text': 'S1 schaltet Q1 ein.',
    },
    {
      'id': 'schuetz_faellt',
      'art': 'immer',
      'ausdruck': 'F2 -> nicht Q1',
      'punkte': 3,
      'setzt_voraus': ['laeuft'],
      'text': 'Löst F2 aus, fällt Q1 ab.',
    },
    {
      'id': 'motor_steht',
      'art': 'immer',
      'ausdruck': 'F2 -> nicht M1',
      'punkte': 1,
      'setzt_voraus': ['laeuft'],
      'text': 'Löst F2 aus, steht M1.',
    },
    if (mitRegel)
      {
        'id': 'geraete',
        'art': 'form',
        'regel': 'geraeteart',
        'punkte': 1,
        'setzt_voraus': ['ein'],
        'text': 'Die Betriebsmittel sind die geforderten Geräte.',
      },
  ],
  'anzeige': {'feedback': true},
};

const _auchSchalter = ['motorschutzschalter'];

// Am Motorschutzschalter folgt der Hilfskontakt den Hauptkontakten: Ein
// Schließer ist zu, solange der Schalter eingeschaltet ist.
final _relaisMitKontakt = _plan('motorschutzrelais', kontakt: 'oeffner');
final _schalterMitKontakt = _plan('motorschutzschalter', kontakt: 'schliesser');
final _schalterOhneKontakt = _plan('motorschutzschalter');

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> befund(Map<String, Object?> bericht) =>
      (kern.rufe('PlanPruef.fehlBefund', [bericht]) as Map).cast();

  List<Map> fehlende(Map<String, Object?> bericht) =>
      (bericht['fehlende'] as List).cast();

  List<Object?> verstoesse(Map<String, Object?> bericht) => [
    for (final v in zeile(bericht, 'geraete')['verstoesse'] as List)
      (v as Map)['text'],
  ];

  group('was ein anderes Gerät wert ist, muss die Aufgabe sagen', () {
    List<Object?> offen(Map<String, Object?> aufgabe) =>
        kern.rufe('PlanPruef.offeneEntscheidungen', [aufgabe]) as List;

    void setzeRegelpunkte(Map<String, Object?> aufgabe, int punkte) =>
        (aufgabe['anforderungen'] as List).cast<Map>().last['punkte'] = punkte;

    test('eine Aufgabe ohne die Entscheidung ist lesbar, aber offen', () {
      expect(kern.pruefeAufgabe(_aufgabe()), isEmpty);
      expect(offen(_aufgabe()), [
        'F2 ist ein Motorschutzrelais; dieselbe Schutzfunktion erfüllt auch ein Motorschutzschalter. '
            'Legen Sie fest, was ein solches Gerät an dieser Stelle wert ist: als weitere zulässige Art '
            '(auch_zulaessig, volle Punkte) oder mit der Formregel „Geforderte Geräte“ (geraeteart, eigene Punkte, mindestens 1).',
      ]);
    });

    test(
      'mit weiterer Art oder mit Punkten für die Regel ist sie gefallen',
      () {
        expect(offen(_aufgabe(auch: _auchSchalter)), isEmpty);
        expect(offen(_aufgabe(mitRegel: true)), isEmpty);
      },
    );

    test('eine Zeile ohne Punkte entscheidet nichts', () {
      final a = _aufgabe(mitRegel: true);
      setzeRegelpunkte(a, 0);
      expect(offen(a), hasLength(1));
    });

    test(
      'jede entsprechende Art muss zugelassen sein, sonst nennt sie der Satz',
      () {
        expect(
          offen(_aufgabe(art: 'sicherung', auch: ['leitungsschutzschalter']))
              .single,
          startsWith(
            'F2 ist eine Sicherung oder ein Leitungsschutzschalter; dieselbe Schutzfunktion erfüllt auch ein Motorschutzschalter.',
          ),
        );
        expect(
          offen(
            _aufgabe(
              art: 'sicherung',
              auch: ['leitungsschutzschalter', 'motorschutzschalter'],
            ),
          ),
          isEmpty,
        );
      },
    );

    test('ein Schutzorgan, das keine Anforderung nennt, braucht keine', () {
      final a = _aufgabe();
      (a['betriebsmittel'] as List).add({
        'kennzeichen': 'F1',
        'art': 'sicherung',
      });
      expect(offen(a).single, startsWith('F2 '));
    });

    test('das Gerät gilt auch ohne sie als vorhanden', () {
      final b = kern.bericht(_aufgabe(), _schalterMitKontakt);
      expect(fehlende(b), isEmpty);
      expect(verletzt(b), isEmpty);
    });
  });

  group('auch_zulaessig', () {
    final aufgabe = _aufgabe(auch: _auchSchalter);

    test('beide Geräte sind gleich richtig', () {
      for (final plan in [_relaisMitKontakt, _schalterMitKontakt]) {
        final b = kern.bericht(aufgabe, plan);
        expect(verletzt(b), isEmpty);
        expect(b['punkte'], 6);
        expect(fehlende(b), isEmpty);
        expect(b['hinweise'], isEmpty);
      }
    });

    test('das andere Gerät wird nach seinem Verhalten beurteilt', () {
      final b = kern.bericht(aufgabe, _schalterOhneKontakt);
      // Der Schalter trennt den Motor selbst, aber Q1 bleibt angezogen.
      expect(verletzt(b), {'schuetz_faellt'});
      pruefeGegenbeispiel(
        kern,
        aufgabe,
        _schalterOhneKontakt,
        b,
        'schuetz_faellt',
      );
      final ablauf = zeile(b, 'schuetz_faellt')['gegenbeispiel'] as List;
      expect(ablauf.last, contains('F2 auslösen'));
    });

    test('die Quellen der Suche folgen der Aufgabe, nicht dem Plan', () {
      final mit = kern.bericht(aufgabe, _schalterMitKontakt);
      final relais = kern.bericht(aufgabe, _relaisMitKontakt);
      List<Object?> namen(Map b) => [
        for (final q in b['quellen'] as List)
          [(q as Map)['kennzeichen'], q['ort'], q['fremd']],
      ];
      expect(namen(mit), namen(relais));
      expect(namen(mit), hasLength(3));
    });

    test('eine dritte Art fehlt; die Sätze nennen alle zulässigen', () {
      final b = kern.bericht(aufgabe, _plan('sicherung3'));
      const satz =
          'F2 ist in der Aufgabe ein Motorschutzrelais oder ein Motorschutzschalter, im Plan eine Sicherung.';
      expect(fehlende(b).single['auch_zulaessig'], _auchSchalter);
      expect(fehlende(b).single['abweichung'], satz);
      expect(b['hinweise'], contains(satz));
      final f = befund(b);
      expect(
        f['fehlt'],
        'Im Plan fehlt: Motorschutzrelais oder Motorschutzschalter F2 (so nennt es die Aufgabe).',
      );
      expect(((f['hinweise'] as List).single as Map)['text'], satz);
      final text = kern.rufe('PlanPruef.auswertungText', [
        aufgabe,
        b,
        [2, 0, 0, 0, 0],
        1,
        1,
      ]) as String;
      expect(text, contains(satz));
    });

    test('Bauteile jeder zulässigen Art kommen als Vermutung vor', () {
      final b = kern.bericht(aufgabe, _plan('motorschutzschalter', bmk: ''));
      expect(fehlende(b).single['kandidaten'], [
        {'bauteil': 'F', 'kennzeichen': '', 'art': 'motorschutzschalter'},
      ]);
      expect(
        ((befund(b)['hinweise'] as List).single as Map)['text'],
        'Im Plan steht ein Motorschutzschalter ohne Kennzeichen. Soll das F2 sein, trag dort dieses Kennzeichen ein.',
      );
      final fremd = kern.bericht(
        aufgabe,
        _plan('motorschutzschalter', bmk: 'F1'),
      );
      expect(
        ((befund(fremd)['hinweise'] as List).single as Map)['text'],
        'Im Plan heißt ein Motorschutzschalter F1; die Aufgabe nennt F2.',
      );
    });
  });

  group('Prüfung der weiteren Arten', () {
    List<Object?> kombinierbar(String art) =>
        kern.rufe('PlanPruef.kombinierbareArten', [art]) as List;

    List<String> fehler(String art, List<Object?> auch) => [
      for (final f in kern.pruefeAufgabe(_aufgabe(art: art, auch: auch)))
        if (f.startsWith('Betriebsmittel F2')) f,
    ];

    test('Schutzorgane lassen sich zusammen zulassen', () {
      const schutz = {
        'sicherung',
        'leitungsschutzschalter',
        'motorschutzschalter',
        'motorschutzrelais',
      };
      for (final art in schutz) {
        expect(kombinierbar(art).toSet(), schutz.difference({art}));
        expect(fehler(art, [...schutz]), isEmpty);
      }
    });

    test('verschieden betätigte oder beobachtete Arten nicht', () {
      expect(kombinierbar('taster'), isEmpty);
      expect(kombinierbar('schalter'), isEmpty);
      expect(kombinierbar('not_halt'), isEmpty);
      expect(kombinierbar('grenztaster'), ['naeherungsschalter']);
      for (final art in [
        'schuetz',
        'zeitrelais_anzug',
        'zeitrelais_abfall',
        'leuchte',
        'motor3',
        'motor6',
        'gibtsnicht',
      ]) {
        expect(kombinierbar(art), isEmpty, reason: art);
      }
    });

    test('die Meldung sagt, warum', () {
      expect(fehler('taster', ['schalter']), [
        'Betriebsmittel F2: Ein Taster und ein Schalter lassen sich nicht zusammen zulassen. '
            'Die Bewertung betätigt oder beobachtet beide verschieden; eine Anforderung an F2 hieße je nach Gerät etwas anderes.',
      ]);
      expect(fehler('motorschutzrelais', ['schuetz']), hasLength(1));
      expect(
        fehler('motorschutzrelais', ['gibtsnicht']).single,
        contains('Die Art „gibtsnicht“ gibt es nicht'),
      );
      final keineListe = _aufgabe();
      ((keineListe['betriebsmittel'] as List)[2] as Map)['auch_zulaessig'] =
          'motorschutzschalter';
      expect(
        kern.pruefeAufgabe(keineListe).first,
        contains('muss eine Liste von Arten sein'),
      );
    });
  });

  group('geraeteart', () {
    final aufgabe = _aufgabe(mitRegel: true);

    test('das geforderte Gerät erfüllt die Regel', () {
      final b = kern.bericht(aufgabe, _relaisMitKontakt);
      expect(b['punkte'], 7);
      expect(zeile(b, 'geraete')['erfuellt'], isTrue);
    });

    test('ein entsprechendes gilt als vorhanden und ist ein Verstoß', () {
      final b = kern.bericht(aufgabe, _schalterMitKontakt);
      expect(verletzt(b), isEmpty);
      expect(fehlende(b), isEmpty);
      expect(b['punkte'], 6);
      expect(verstoesse(b), [
        'F2 ist ein Motorschutzschalter, gefordert ist ein Motorschutzrelais.',
      ]);
      expect(
        ((zeile(b, 'geraete')['verstoesse'] as List).single as Map)['bauteile'],
        ['F'],
      );
      final text = kern.rufe('PlanPruef.auswertungText', [
        aufgabe,
        b,
        [2, 0, 0, 0, 0],
        1,
        1,
      ]) as String;
      expect(
        text,
        contains('Geforderte Geräte: F2 ist ein Motorschutzschalter'),
      );
    });

    test('sein Verhalten entscheidet über die Anforderungen', () {
      final b = kern.bericht(aufgabe, _schalterOhneKontakt);
      expect(verletzt(b), {'schuetz_faellt'});
      expect(verstoesse(b), hasLength(1));
      expect(b['punkte'], 3);
    });

    test('ein Gerät ohne Entsprechung fehlt weiter', () {
      final b = kern.bericht(aufgabe, _plan('sicherung3'));
      expect(verletzt(b), containsAll(['schuetz_faellt', 'motor_steht']));
      expect(
        fehlende(b).single['abweichung'],
        'F2 ist in der Aufgabe ein Motorschutzrelais, im Plan eine Sicherung.',
      );
      expect(verstoesse(b), [
        'F2 ist eine Sicherung, gefordert ist ein Motorschutzrelais.',
      ]);
    });

    test('ein fehlendes Gerät neben einem beurteilten ist ein Verstoß', () {
      final zwei = _aufgabe(mitRegel: true);
      (zwei['betriebsmittel'] as List).add({
        'kennzeichen': 'F1',
        'art': 'sicherung',
      });
      expect(verstoesse(kern.bericht(zwei, _relaisMitKontakt)), [
        'F1 fehlt, gefordert ist eine Sicherung.',
      ]);
    });

    test('ohne jedes Schutzorgan ist nichts beurteilt: keine Punkte', () {
      final z = zeile(kern.bericht(aufgabe, _plan(null)), 'geraete');
      expect(z['erreicht'], 0);
      expect(z['erfuellt'], isFalse);
      expect(z['verstoesse'], isEmpty);
    });

    test('auch das weniger könnende Gerät gilt; was fehlt, zeigt sich anderswo', () {
      final gefordert = _aufgabe(art: 'motorschutzschalter', mitRegel: true);
      gefordert['anforderungen'] = [
        ...gefordert['anforderungen'] as List,
        for (final regel in ['absicherung', 'motorschutz'])
          {'id': regel, 'art': 'form', 'regel': regel, 'punkte': 1},
      ];
      final relais = kern.bericht(gefordert, _relaisMitKontakt);
      expect(fehlende(relais), isEmpty);
      expect(verstoesse(relais), [
        'F2 ist ein Motorschutzrelais, gefordert ist ein Motorschutzschalter.',
      ]);
      expect(zeile(relais, 'schuetz_faellt')['erfuellt'], isTrue);
      expect(zeile(relais, 'motorschutz')['erfuellt'], isTrue);
      expect(zeile(relais, 'absicherung')['erfuellt'], isFalse);
      final sicherung = kern.bericht(gefordert, _plan('sicherung3'));
      expect(fehlende(sicherung), isEmpty);
      expect(verstoesse(sicherung), hasLength(1));
      expect(zeile(sicherung, 'motorschutz')['erfuellt'], isFalse);
    });

    test('eine weitere zulässige Art ist kein Verstoß', () {
      final b = kern.bericht(
        _aufgabe(auch: _auchSchalter, mitRegel: true),
        _schalterMitKontakt,
      );
      expect(b['punkte'], 7);
      expect(verstoesse(b), isEmpty);
    });

    test('ein Schalter statt eines Tasters hat keine Entsprechung', () {
      final plan = kopie(_relaisMitKontakt);
      for (final b in (plan['bauteile'] as List).cast<Map>()) {
        if (b['id'] == 'S1') b['typ'] = 'schalter_s';
      }
      final b = kern.bericht(aufgabe, plan);
      expect(fehlende(b).single['kennzeichen'], 'S1');
      expect(verletzt(b), contains('ein'));
    });

    test('was einander entspricht, folgt aus den Schutzfunktionen', () {
      const arten = [
        'sicherung',
        'leitungsschutzschalter',
        'motorschutzschalter',
        'motorschutzrelais',
        'taster',
        'schalter',
        'schuetz',
      ];
      List<String> entsprechende(String gefordert) => [
        for (final art in arten)
          if (kern.rufe('PlanBibliothek.entspricht', [art, gefordert]) == true)
            art,
      ];
      expect(entsprechende('motorschutzrelais'), ['motorschutzschalter']);
      expect(entsprechende('motorschutzschalter'), [
        'sicherung',
        'leitungsschutzschalter',
        'motorschutzrelais',
      ]);
      expect(entsprechende('sicherung'), [
        'leitungsschutzschalter',
        'motorschutzschalter',
      ]);
      expect(entsprechende('leitungsschutzschalter'), [
        'sicherung',
        'motorschutzschalter',
      ]);
      for (final art in ['taster', 'schalter', 'schuetz']) {
        expect(entsprechende(art), isEmpty, reason: art);
      }
    });
  });

  group('Musterlösung', () {
    List<String> meldungen(Map<String, Object?> aufgabe, Object plan) => [
      for (final f in kern.pruefeAufgabe({...aufgabe, 'musterloesung': plan}))
        if (f.startsWith('Die Musterlösung') &&
            (f.contains('Motorschutz“') || f.contains('Geforderte Geräte“')))
          f,
    ];

    test('motorschutz und geraeteart gelten für sie, wenn die Aufgabe sie bewertet', () {
      final ohneSchutz = _plan('sicherung3');
      expect(meldungen(_aufgabe(), ohneSchutz), isEmpty);
      expect(meldungen(_aufgabe(mitRegel: true), ohneSchutz), hasLength(1));
      final mitMotorschutz = _aufgabe();
      (mitMotorschutz['anforderungen'] as List).add({
        'id': 'schutz',
        'art': 'form',
        'regel': 'motorschutz',
        'punkte': 1,
      });
      expect(meldungen(mitMotorschutz, ohneSchutz), hasLength(1));
      expect(meldungen(mitMotorschutz, _relaisMitKontakt), isEmpty);
    });
  });

  group('Dart-Modelle', () {
    test(
      'auch_zulaessig bleibt beim Lesen und Schreiben, leer entfällt es',
      () {
        final json = _aufgabe(auch: _auchSchalter);
        final a = Stromlaufplanaufgabe.ausJsonText(jsonEncode(json));
        expect(a.betriebsmittel[2].auchZulaessig, _auchSchalter);
        expect(a.betriebsmittel[2].art, 'motorschutzrelais');
        expect(a.alsJson()['betriebsmittel'], json['betriebsmittel']);
        final ohne = Stromlaufplanaufgabe.ausJsonText(jsonEncode(_aufgabe()));
        expect(ohne.betriebsmittel[2].auchZulaessig, isEmpty);
        expect(
          ohne.betriebsmittel[2].alsJson(),
          isNot(contains('auch_zulaessig')),
        );
      },
    );

    test(
      'der Bericht nennt die weiteren Arten und die Art eines Kandidaten',
      () {
        final b = PlanBericht.ausJson(
          JsonObjekt.von(
            kern.bericht(
              _aufgabe(auch: _auchSchalter),
              _plan('motorschutzschalter', bmk: ''),
            ),
            'Bericht',
          ),
        );
        expect(b.fehlende.single.auchZulaessig, _auchSchalter);
        expect(b.fehlende.single.kandidaten.single.art, 'motorschutzschalter');
      },
    );
  });
}
