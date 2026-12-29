// Zeitbausteine und `zeitablauf` in den Dart-Modellen der
// Stromlaufplanaufgabe: Lesen und Schreiben, Meldungen, Netzliste und die
// Parameter im Aufbauvergleich.
import 'dart:convert';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_aufbauvergleich.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_netzliste.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

/// Netze eines Plans mit nur einer LOGO!; das Innenleben ist ihr Programm als
/// Text.
class _Kern implements StromlaufplanPruefkern {
  @override
  PlanNetze netzliste(Stromlaufplan plan) => PlanNetze(
    anzahl: 1,
    anschluss: const {'B1.l': 0},
    leitung: const {},
    schiene: const {},
    leiter: const [[]],
    innenleben: {'B1': jsonEncode(plan.bauteile.single['inneres'])},
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Stromlaufplan _plan(Object? par) => Stromlaufplan.ausJsonText(
  jsonEncode({
    'bauteile': [
      {
        'id': 'B1',
        'typ': 'logo',
        'bmk': 'K1',
        'inneres': {
          'bloecke': [
            {
              'id': 'B003',
              'typ': 'EAV',
              'ein': ['I1'],
              'par': par,
            },
            {
              'id': 'Q1',
              'typ': 'Q',
              'ein': ['B003'],
            },
          ],
        },
      },
    ],
    'leitungen': <Object>[],
  }),
);

Map<String, Object?> _aufgabe() => {
  'betriebsmittel': <Object>[],
  'anforderungen': [
    {
      'id': 'nachlauf',
      'art': 'zeitablauf',
      'punkte': 2,
      'erwartet': [
        {'von': 0, 'bis': 1, 'gilt': 'P1'},
      ],
    },
  ],
  'beschriftung': {
    'kennzeichen': 'freitext',
    'anschluesse': 'freitext',
    'strompfade': 'automatisch',
  },
  'vorgabe_gesperrt': false,
  'zeitbausteine': true,
  'anzeige': <String, Object?>{},
};

void main() {
  test('zeitbausteine und zeitablauf überstehen Lesen und Schreiben', () {
    final j = _aufgabe();
    final a = Stromlaufplanaufgabe.ausJsonText(jsonEncode(j));
    expect(a.zeitbausteine, isTrue);
    expect(a.weitere, isEmpty);
    expect(a.alsJson(), j);
  });

  test('ein Formfehler im Ablauf nennt die Stelle', () {
    final j = _aufgabe();
    ((j['anforderungen'] as List).single as Map).remove('erwartet');
    expect(
      () => Stromlaufplanaufgabe.ausJsonText(jsonEncode(j)),
      throwsA(
        isA<FormatFehler>().having(
          (f) => f.meldung,
          'meldung',
          'Anforderung nachlauf: erwartet fehlt.',
        ),
      ),
    );
  });

  test('die Netzliste des Programms nennt Parameter und meldet ungültige ohne '
      'ihren Text', () {
    final kern = _Kern();
    final gut = _plan({'th': 3000, 'tl': 0});
    expect(
      planNetzliste(gut, kern.netzliste(gut)),
      contains('B003 = EAV(Trg: I1; TH 3 s, TL 0 s)'),
    );
    final schlecht = _plan({'th': 'BOESE'});
    final text = planNetzliste(schlecht, kern.netzliste(schlecht));
    expect(text, contains('B003: par.th'));
    expect(text, isNot(contains('BOESE')));
  });

  test('der Vergleich nennt die anderen Parameter des Programms', () {
    final v = vergleichePlanAufbau(
      _Kern(),
      _plan({'th': 3000, 'tl': 0}),
      _plan({'th': 5000, 'tl': 0}),
    ) as PlanAufbauVerschieden;
    expect(
      v.unterschiede,
      contains('Anderes Programm: K1 (logo). B003: TH 3 s statt 5 s.'),
    );
  });
}
