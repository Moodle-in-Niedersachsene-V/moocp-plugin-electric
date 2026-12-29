// Misst die Bewertung von Plänen mit Zeit: `immer` mit Zeitbausteinen,
// Zeitrelais und Schaltuhr, `zeitablauf` und die Prüfung der Aufgabe auf
// unbemerkte Zeiten. Prüft nichts; deshalb Tag `messung`, standardmäßig
// übersprungen:
//
//   dart test test/stromlaufplan/messung_zeit_test.dart --run-skipped -t messung
@Tags(['messung'])
library;

import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_kern_zugriff.dart';

/// Schalter S1 bis S[n] an I1 bis I[n], je ein Zeitbaustein auf Qi, dazu eine
/// Schaltuhr auf Q(n+1) und das Zeitrelais K1 hinter S1.
Map<String, Object?> _plan(int n) {
  final s = PlanSkizze()..alleSchienen();
  for (var i = 1; i <= n; i++) {
    s
      ..bauteil('S$i', 'schalter_s', 'S$i')
      ..kette(['L1', 'S$i.o'])
      ..kette(['S$i.u', 'K.i$i']);
  }
  for (var i = 1; i <= n + 1; i++) {
    s
      ..bauteil('P$i', 'leuchte', 'P$i')
      ..kette(['L1', 'K.q${i}1'])
      ..kette(['K.q${i}2', 'P$i.o'])
      ..kette(['P$i.u', 'N']);
  }
  s
    ..bauteil('A1', 'spule_anzug', 'K1')
    ..kette(['S1.u', 'A1.o'])
    ..kette(['A1.u', 'N'])
    ..bauteil('K', 'logo', 'K9')
    ..kette(['L1', 'K.l1'])
    ..kette(['K.n', 'N']);
  final plan = s.plan;
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    if (b['id'] == 'A1') b['zeit'] = 3;
    if (b['id'] != 'K') continue;
    b['inneres'] = {
      'bloecke': [
        for (var i = 1; i <= n; i++) ...[
          {
            'id': 'B$i',
            'typ': 'EAV',
            'ein': ['I$i'],
            'par': {'th': 1000 * i, 'tl': 500 * i},
          },
          baustein('Q$i', 'Q', ['B$i']),
        ],
        {
          'id': 'U1',
          'typ': 'WOCHE',
          'ein': <String>[],
          'par': {
            'nocken': [
              {
                'tage': [1, 2, 3, 4, 5],
                'ein': '08:00',
                'aus': '17:00',
              },
              null,
              null,
            ],
            'impuls': false,
          },
        },
        baustein('Q${n + 1}', 'Q', ['U1']),
      ],
    };
  }
  return plan;
}

Map<String, Object?> _aufgabe(int n) => {
  'titel': 'Messung',
  'betriebsmittel': [
    for (var i = 1; i <= n; i++) {'kennzeichen': 'S$i', 'art': 'schalter'},
    for (var i = 1; i <= n + 1; i++) {'kennzeichen': 'P$i', 'art': 'leuchte'},
    {'kennzeichen': 'K1', 'art': 'zeitrelais_anzug'},
    {'kennzeichen': 'K9', 'art': 'logo'},
  ],
  'zeitbausteine': true,
  'anforderungen': [
    {'id': 'i', 'art': 'immer', 'ausdruck': 'nicht kurzschluss', 'punkte': 1},
    {
      'id': 'z',
      'art': 'zeitablauf',
      'punkte': 1,
      'beginn': '2026-03-02T07:59:50',
      'ablauf': [
        {
          'bei': 1,
          'ein': [for (var i = 1; i <= n; i++) 'S$i'],
        },
        {
          'bei': 3600,
          'aus': ['S1'],
        },
      ],
      'erwartet': [
        for (var i = 1; i <= n; i++)
          {'von': 1.5 + i, 'bis': 3000, 'gilt': 'P$i'},
      ],
    },
  ],
  'musterloesung': _plan(n),
};

void main() {
  test('Pläne mit Zeit in QuickJS', () async {
    final kern = await PlanKernZugriff.laden();
    addTearDown(kern.freigeben);
    // Die LOGO! hat vier Ausgänge: drei Zeitbausteine und die Schaltuhr.
    for (var n = 1; n <= 3; n++) {
      var uhr = Stopwatch()..start();
      final b = kern.bericht(_aufgabe(n), _plan(n));
      final bewertung = uhr.elapsedMilliseconds;
      uhr = Stopwatch()..start();
      final meldungen =
          kern.rufe('PlanPruef.zeitmutationen', [_aufgabe(n)]) as List;
      print(
        '$n Zeitbausteine: ${b['zustaende']} Zustände, $bewertung ms, '
        '${b['punkte']}/${b['hoechstpunkte']} Punkte, ${b['fehler']}; '
        'Prüfung der Zeiten ${uhr.elapsedMilliseconds} ms, '
        '${meldungen.length} Sätze${meldungen.isEmpty ? '' : ', letzter: ${meldungen.last}'}',
      );
    }
  }, timeout: Timeout.none);
}
