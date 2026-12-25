// Der Fingerabdruck eines Plans (`ans1` der STACK-Frage) und die Auswertung `punkte;z;text`: Er hängt nur von dem ab,
// was die Bewertung liest, nicht von Feldreihenfolge, Listenreihenfolge, Lage der Beschriftungen und freien Texten.
import 'dart:convert';

import 'package:test/test.dart';

import '../support/kern_zugriff.dart';
import '../support/plan_kern_zugriff.dart';

typedef _Plan = Map<String, Object?>;

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  List<int> abdruck(Object? plan) {
    final r = kern.rufe('PlanPruef.fingerabdruck', [plan]);
    expect(r, isA<List>(), reason: '$r');
    return [for (final z in r as List) z as int];
  }

  _Plan plan(String beispiel) => beispielLoesung(beispiel, 'muster');
  _Plan kopie(_Plan p) => jsonDecode(jsonEncode(p)) as _Plan;
  List<_Plan> liste(_Plan p, String name) => [
    for (final e in p[name] as List) (e as Map).cast<String, Object?>(),
  ];

  /// Jedes Objekt mit umgekehrter Feldreihenfolge, die Listen der Schaltung umgekehrt (Punktlisten einer Leitung
  /// behalten ihre Reihenfolge: Sie sind Koordinaten).
  Object? umgekehrt(Object? w, {bool ebene = true}) {
    if (w is List) {
      final e = [for (final x in w) umgekehrt(x, ebene: false)];
      return ebene ? e.reversed.toList() : e;
    }
    if (w is Map) {
      return {
        for (final k in w.keys.toList().reversed)
          k: umgekehrt(
            w[k],
            ebene: ['bauteile', 'leitungen', 'strompfade'].contains(k),
          ),
      };
    }
    return w;
  }

  final beispiele = [
    'selbsthaltung',
    'wendeschuetz',
    'stern-dreieck',
    'wendeschuetz-logo',
  ];

  group('Gestalt', () {
    test('Formatversion, zwei Zahlen und zwei Prüfsummen unter 2^31', () {
      for (final b in beispiele) {
        final p = plan(b);
        final a = abdruck(p);
        expect(a, hasLength(5));
        expect(a[0], 2);
        final textbauteile = liste(
          p,
          'bauteile',
        ).where((e) => e['typ'] == 'text');
        expect(a[1], (p['bauteile'] as List).length - textbauteile.length);
        expect(a[2], (p['leitungen'] as List).length);
        for (final h in a.skip(3)) {
          expect(h, inInclusiveRange(0, 2147483646), reason: b);
        }
        expect(a[3], isNot(a[4]), reason: b);
      }
    });

    test('der leere Plan hat einen Fingerabdruck', () {
      final a = abdruck({'bauteile': [], 'leitungen': []});
      expect(a.sublist(0, 3), [2, 0, 0]);
    });

    test(
      'zwei verschiedene Pläne der Beispiele haben verschiedene Abdrücke',
      () {
        final alle = {
          for (final b in beispiele)
            for (final f in ['muster', 'ohne-selbsthaltung', 'ohne-sicherung'])
              '$b/$f': abdruck(beispielLoesung(b, f)).join(','),
        };
        expect(alle.values.toSet(), hasLength(alle.length));
      },
    );
  });

  group('stabil', () {
    test('gegen Feldreihenfolge und Listenreihenfolge', () {
      for (final b in beispiele) {
        final p = plan(b);
        expect(abdruck(umgekehrt(p)), abdruck(p), reason: b);
      }
    });

    test('gegen Versatz von Beschriftungen, freie Texte und fest', () {
      final p = plan('selbsthaltung');
      final a = abdruck(p);
      final q = kopie(p);
      for (final bt in liste(q, 'bauteile')) {
        bt['lage'] = {
          'bmk': [7, -3],
          'text': [1, 1],
        };
        bt['text'] = 'anderer Text';
        bt['fest'] = true;
        bt['unbekannt'] = 'wird nicht gelesen';
      }
      for (final l in liste(q, 'leitungen')) {
        l['fest'] = true;
        l['lage'] = {'x': 1};
      }
      expect(abdruck(q), a);
    });

    test('Textbauteile gehören mit Kennung und Lage dazu, ihr Text nicht', () {
      final p = plan('selbsthaltung');
      final a = abdruck(p);
      final q = kopie(p);
      (q['bauteile'] as List).add({
        'id': 'T1',
        'typ': 'text',
        'x': 500,
        'y': 60,
        'text': 'Rechtslauf',
      });
      final mit = abdruck(q);
      expect(mit, isNot(a));
      // Die erste Zahl zählt die Bauteile ohne Text.
      expect(mit.sublist(0, 3), a.sublist(0, 3));
      final text = liste(q, 'bauteile').last;
      text['text'] = 'ganz anderer Text';
      text['lage'] = {
        'text': [3, 3],
      };
      expect(abdruck(q), mit);
      text['id'] = 'T2';
      expect(abdruck(q), isNot(mit));
      text['id'] = 'T1';
      text['x'] = 510;
      expect(abdruck(q), isNot(mit));
    });

    test('gegen Leerraum um das Kennzeichen', () {
      final p = plan('selbsthaltung');
      final q = kopie(p);
      final b = liste(q, 'bauteile').firstWhere((e) => e['bmk'] == 'Q1');
      b['bmk'] = '  Q1 ';
      expect(abdruck(q), abdruck(p));
    });

    test('ohne dreh und mit dreh 0 gleich', () {
      final p = plan('selbsthaltung');
      final q = kopie(p);
      for (final bt in liste(q, 'bauteile')) {
        if (bt['dreh'] == 0) bt.remove('dreh');
      }
      expect(abdruck(q), abdruck(p));
    });
  });

  group('ändert sich', () {
    void aenderung(String name, void Function(_Plan) tu) {
      test(name, () {
        final q = kopie(plan('selbsthaltung'));
        tu(q);
        expect(abdruck(q), isNot(abdruck(plan('selbsthaltung'))));
      });
    }

    _Plan bauteil(_Plan q, String bmk) =>
        liste(q, 'bauteile').firstWhere((e) => e['bmk'] == bmk);

    aenderung('bei geänderter Verdrahtung', (q) {
      final l = liste(q, 'leitungen').first;
      if (l['punkte'] != null) {
        ((l['punkte'] as List).last as List)[0] =
            ((l['punkte'] as List).last as List)[0] + 10;
      } else {
        l['nach'] = '${l['nach']}x';
      }
    });
    aenderung(
      'bei einer Leitung weniger',
      (q) => (q['leitungen'] as List).removeLast(),
    );
    aenderung(
      'bei einem Bauteil mehr',
      (q) => (q['bauteile'] as List).add({
        'id': 'NEU',
        'typ': 'taster_s',
        'x': 0,
        'y': 0,
      }),
    );
    aenderung(
      'bei geänderter Lage x',
      (q) => bauteil(q, 'Q1')['x'] = (bauteil(q, 'Q1')['x'] as int) + 10,
    );
    aenderung(
      'bei geänderter Lage y',
      (q) => bauteil(q, 'Q1')['y'] = (bauteil(q, 'Q1')['y'] as int) + 10,
    );
    aenderung('bei geänderter Drehung', (q) => bauteil(q, 'Q1')['dreh'] = 90);
    aenderung(
      'bei geändertem Kennzeichen',
      (q) => bauteil(q, 'Q1')['bmk'] = 'Q2',
    );
    aenderung('bei geänderter Anschlussbezeichnung', (q) {
      final an = (bauteil(q, 'Q1')['anschluesse'] as Map)
          .cast<String, Object?>();
      an[an.keys.first] = 'X9';
    });
    aenderung('bei geänderter Zeit', (q) => bauteil(q, 'Q1')['zeit'] = 5);
    aenderung('bei geänderter Schienenlänge', (q) {
      final s = liste(q, 'bauteile').firstWhere((e) => e['typ'] == 'schiene');
      s['laenge'] = (s['laenge'] as int) + 10;
    });
    aenderung('bei anderem Leiter einer Schiene', (q) {
      final s = liste(q, 'bauteile').firstWhere((e) => e['typ'] == 'schiene');
      s['leiter'] = s['leiter'] == 'L1' ? 'L2' : 'L1';
    });
    aenderung(
      'bei geändertem Inneren',
      (q) => bauteil(q, 'Q1')['inneres'] = {'a': 1},
    );
    aenderung(
      'bei einer Strompfadnummer',
      (q) => q['strompfade'] = [
        {'x': 100, 'nr': '1'},
      ],
    );

    test('bei geänderter Strompfadnummer und -lage', () {
      final q = kopie(plan('selbsthaltung'))
        ..['strompfade'] = [
          {'x': 100, 'nr': '1'},
        ];
      final r = kopie(q)
        ..['strompfade'] = [
          {'x': 100, 'nr': '2'},
        ];
      final s = kopie(q)
        ..['strompfade'] = [
          {'x': 110, 'nr': '1'},
        ];
      expect({
        abdruck(q).join(','),
        abdruck(r).join(','),
        abdruck(s).join(','),
      }, hasLength(3));
    });
  });

  group('Eingabefehler', () {
    for (final (name, eingabe) in <(String, Object?)>[
      ('null', null),
      ('eine Zahl', 5),
      ('eine Liste', []),
      ('ohne Listen', {}),
      ('ohne leitungen', {'bauteile': []}),
      ('leitungen keine Liste', {'bauteile': [], 'leitungen': 'x'}),
      (
        'strompfade keine Liste',
        {'bauteile': [], 'leitungen': [], 'strompfade': 3},
      ),
      (
        'Bauteil kein Objekt',
        {
          'bauteile': [1],
          'leitungen': [],
        },
      ),
      (
        'Leitung kein Objekt',
        {
          'bauteile': [],
          'leitungen': [null],
        },
      ),
      (
        'Strompfad kein Objekt',
        {
          'bauteile': [],
          'leitungen': [],
          'strompfade': ['x'],
        },
      ),
    ]) {
      test(name, () {
        final r = kern.rufe('PlanPruef.fingerabdruck', [eingabe]);
        expect(r, isA<Map>());
        expect((r as Map)['fehler'], isA<String>());
        expect(r['fehler'], isNotEmpty);
      });
    }

    test(
      'ein Plan mit Fehlern in seinen Werten bekommt einen Fingerabdruck',
      () {
        final r = kern.rufe('PlanPruef.fingerabdruck', [
          {
            'bauteile': [
              {'id': 'B1', 'typ': 'gibt-es-nicht', 'x': 3, 'y': 4},
            ],
            'leitungen': [],
          },
        ]);
        expect(r, isA<List>());
      },
    );
  });

  group('Auswertung punkte;z;text', () {
    final aufgabe = beispielAufgabe('selbsthaltung');

    String auswertung(Object? p, {bool feedback = true}) {
      final a = kopie(aufgabe)..['anzeige'] = {'feedback': feedback};
      final b = kern.bericht(a, p);
      final fp = abdruck(p);
      return kern.rufe('PlanPruef.auswertungText', [a, b, fp, 4711, 98765])
          as String;
    }

    test('die Punkte des Berichts, z über die Zahlen des Fingerabdrucks', () {
      final p = plan('selbsthaltung');
      final text = auswertung(p);
      final teile = text.split(';');
      expect(teile, hasLength(3));
      final bericht = kern.bericht(aufgabe, p);
      expect(int.parse(teile[0]), bericht['punkte']);
      final z = kern.rufe('ElektroAuswertung.kennzeichen', [
        98765,
        4711,
        abdruck(p),
        bericht['punkte'],
        teile[2],
      ]);
      expect(int.parse(teile[1]), z);
    });

    test(
      'ohne Feedback bleibt der Text leer, mit Feedback nennt er Verletztes',
      () {
        final leer = beispielLoesung('selbsthaltung', 'leer');
        expect(auswertung(leer, feedback: false), endsWith(';'));
        expect(auswertung(leer), contains('Nicht erfüllt'));
      },
    );
  });

  group('Text der Auswertung', () {
    final aufgabe = beispielAufgabe('selbsthaltung');

    /// Nur der Text (dritter Teil) der Auswertung von [p].
    String text(Object? p, [Map<String, Object?>? a]) {
      final ziel = kopie(a ?? aufgabe)..['anzeige'] = {'feedback': true};
      final b = kern.bericht(ziel, p);
      final r = kern.rufe('PlanPruef.auswertungText', [
        ziel,
        b,
        abdruck(p),
        1,
        2,
      ]) as String;
      return r.split(';').skip(2).join(';');
    }

    test('ein Verhaltensfehler: Anforderung mit Text und Gegenbeispiel', () {
      final t = text(beispielLoesung('selbsthaltung', 'ohne-selbsthaltung'));
      expect(
        t,
        startsWith(
          'Nicht erfüllt: „Q1 bleibt eingeschaltet, wenn S1 losgelassen wird“.',
        ),
      );
      expect(t, contains('Gegenbeispiel zu „Q1 bleibt eingeschaltet'));
      expect(t, contains('S1 drücken'));
      expect(t, isNot(contains('Formfehler')));
    });

    test('Formfehler nennen das Bauteil, ein fehlendes Betriebsmittel wird genannt', () {
      final t = text(beispielLoesung('selbsthaltung', 'beschriftung-falsch'));
      expect(
        t,
        contains('Im Plan fehlt: Leuchte P1 (so nennt es die Aufgabe).'),
      );
      expect(
        t,
        contains(
          'Formfehler: H1, Leuchte: Eine Leuchte trägt den Kennbuchstaben P oder E.',
        ),
      );
      expect(t, contains('Q1, Schließer: Die Ordnungsziffer 1'));
      // Zeilen mit Verstößen stehen nicht noch einmal bei „Nicht erfüllt“.
      expect(t, isNot(contains('Betriebsmittelkennzeichen entsprechen')));
    });

    test(
      'eine fehlende Sicherung steht unter Absicherung, ohne Gegenbeispiel',
      () {
        final t = text(beispielLoesung('selbsthaltung', 'ohne-sicherung'));
        expect(t, startsWith('Absicherung: Q1, Spule ist nicht abgesichert'));
        expect(t, isNot(contains('Gegenbeispiel')));
      },
    );

    test('ein Plan mit Fehlern nennt die Sätze des Kerns', () {
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      (plan['bauteile'] as List).add((plan['bauteile'] as List).first);
      final b = kern.bericht(aufgabe, plan);
      expect(
        text(plan),
        'Die Lösung kann nicht geprüft werden: ${(b['fehler'] as List).join(' ')}',
      );
    });

    test('ein schwingender Plan nennt, was schwingt', () {
      expect(
        text(beispielLoesung('selbsthaltung', 'flattert')),
        'Die Schaltung schwingt, es gibt 0 Punkte: Q1 schaltet ständig hin und her.',
      );
    });

    test('die Musterlösung hat keinen Text', () {
      expect(text(plan('selbsthaltung')), isEmpty);
    });

    /// Die Musterlösung, in der die Hauptsymbole mit [neu] ein anderes oder kein
    /// Kennzeichen tragen.
    Map<String, Object?> umbenannt(Map<String, String> neu) {
      final p = kopie(beispielLoesung('selbsthaltung', 'muster'));
      for (final b in (p['bauteile'] as List).cast<Map>()) {
        final ersatz = neu[b['bmk']];
        if (ersatz != null &&
            b['typ'] != 'schliesser' &&
            b['typ'] != 'hauptkontakt3') {
          b['bmk'] = ersatz;
        }
      }
      return p;
    }

    const sperre =
        'Anforderungen, die darauf aufbauen, zählen erst, wenn das behoben ist.';
    const fehltM1 =
        'Im Plan fehlt: Drehstrommotor mit drei Klemmen M1 (so nennt es die Aufgabe).';

    test('fehlt etwas, steht es vorn, mit Vermutung und Folge', () {
      final t = text(umbenannt({'M1': ''}));
      expect(
        t,
        startsWith(
          '$fehltM1 Im Plan steht ein Drehstrommotor mit drei Klemmen ohne '
          'Kennzeichen. Soll das M1 sein, trag dort dieses Kennzeichen ein. '
          '$sperre Nicht prüfbar, weil dafür im Plan etwas fehlt: „',
        ),
      );
      expect(t, isNot(contains('Nicht erfüllt')));
      expect(t, isNot(contains('Gegenbeispiel')));
    });

    test('ein fremdes Kennzeichen an gleicher Art wird genannt', () {
      expect(
        text(umbenannt({'M1': 'M2'})),
        startsWith(
          '$fehltM1 Im Plan heißt ein Drehstrommotor mit drei Klemmen M2; '
          'die Aufgabe nennt M1. $sperre ',
        ),
      );
    });

    test('ohne gleichartiges Bauteil gibt es keine Vermutung', () {
      final p = umbenannt({});
      (p['bauteile'] as List).removeWhere((b) => (b as Map)['typ'] == 'motor3');
      (p['leitungen'] as List).clear();
      final t = text(p);
      expect(t, contains('Drehstrommotor mit drei Klemmen M1'));
      expect(t, isNot(contains('Soll ')));
      expect(t, isNot(contains('die Aufgabe nennt M1')));
    });

    test('zwei Kandidaten einer Art stehen in einem Satz', () {
      expect(
        text(umbenannt({'S0': '', 'S1': ''})),
        contains(
          'Im Plan steht 2-mal ein Taster ohne Kennzeichen. Soll eines davon '
          'S1 oder S0 sein, trag dort dieses Kennzeichen ein.',
        ),
      );
    });

    test('steht etwas anderes unter dem Kennzeichen, folgt der Satz dazu', () {
      final p = umbenannt({});
      for (final b in (p['bauteile'] as List).cast<Map>()) {
        if (b['bmk'] == 'S1') b['typ'] = 'schalter_s';
      }
      expect(
        text(p),
        contains(
          '(so nennt es die Aufgabe). S1 ist in der Aufgabe ein Taster, im '
          'Plan ein Schalter. ',
        ),
      );
    });

    test('der Bericht nennt, was der Plan zum Fehlenden hat', () {
      final p = umbenannt({'M1': ''});
      final b = kern.bericht(aufgabe, p);
      final motor = (p['bauteile'] as List).cast<Map>().singleWhere(
        (x) => x['typ'] == 'motor3',
      )['id'];
      expect(b['fehlende'], [
        {
          'kennzeichen': 'M1',
          'art': 'motor3',
          'abweichung': null,
          'bauteile': <Object?>[],
          'kandidaten': [
            {'bauteil': motor, 'kennzeichen': '', 'art': 'motor3'},
          ],
        },
      ]);
      final kontakte = kern.bericht(aufgabe, umbenannt({'Q1': 'Q7'}));
      final q1 = (kontakte['fehlende'] as List).cast<Map>().single;
      expect(q1['abweichung'], startsWith('Q1 fehlt im Plan: Es gibt nur '));
      expect(q1['bauteile'], isNotEmpty);
      expect(
        (q1['kandidaten'] as List).cast<Map>().single['kennzeichen'],
        'Q7',
      );
      expect(kern.bericht(aufgabe, umbenannt({}))['fehlende'], isEmpty);
    });

    test('mit vielen Vermutungen bleibt Platz für den Rest', () {
      final p = umbenannt({'M1': '', 'S0': 'S7', 'S1': 'S8', 'P1': 'P7'});
      var nr = 0;
      for (var i = 0; i < 12; i++) {
        (p['bauteile'] as List).add({
          'id': 'Z${nr++}',
          'typ': 'leuchte',
          'x': 1000 + i * 100,
          'y': 1000,
          'bmk': 'P${20 + i}',
        });
      }
      final t = text(p);
      expect(t.length, lessThanOrEqualTo(900));
      expect(t, matches(RegExp(r'\(\d+ weitere(r Hinweis| Hinweise)\)')));
      expect(t, contains('Nicht prüfbar'));
    });

    test('höchstens 900 Zeichen; was nicht passt, wird gezählt', () {
      final leer = text(beispielLoesung('selbsthaltung', 'leer'));
      expect(leer.length, lessThanOrEqualTo(900));
      expect(leer, contains(' weitere)'));
      expect(leer, contains('Im Plan fehlen: '));
      for (final b in beispiele) {
        final a = beispielAufgabe(b);
        for (final n in [
          'leer',
          'muster',
          'ohne-sicherung',
          'beschriftung-falsch',
        ]) {
          expect(
            text(beispielLoesung(b, n), a).length,
            lessThanOrEqualTo(900),
            reason: '$b/$n',
          );
        }
      }
    });
  });

  test('LogoPruef.kennzeichen und die Hilfen sind die der gemeinsamen Datei', () async {
    final logik = await KernZugriff.laden();
    addTearDown(logik.freigeben);
    for (final name in ['kennzeichen', 'bereinigeText']) {
      expect(
        logik.rufe(
          '(function () { return LogoPruef.$name === ElektroAuswertung.$name; })',
        ),
        isTrue,
        reason: name,
      );
    }
  });
}
