import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';
import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

/// Warum ein Motor trotz Spannung nicht läuft: die Diagnosen des Kerns, der
/// Grund an der verletzten „erreichbar“-Anforderung und wie die Rückmeldung ihn
/// zeigt.
void main() {
  group('Diagnose eines Motors mit Spannung, der nicht läuft', () {
    late PlanKernZugriff kern;

    setUpAll(() async => kern = await PlanKernZugriff.laden());
    tearDownAll(() => kern.freigeben());

    /// Die Diagnosen eines Motors M1, dessen [klemmen] mit Schienen oder
    /// anderen Klemmen verbunden sind, als `[Satz, gefahr]`.
    List<(String, bool)> diagnosen(String typ, List<(String, String)> klemmen) {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('M', typ, 'M1');
      for (final (klemme, ziel) in klemmen) {
        s.draht('M.$klemme', ziel);
      }
      final a = kern.uebersetze(null, s.plan);
      final liste = kern.rufe('PlanSim.diagnosen', [
        a,
        {'bet': <int>[], 'ausg': <int>[], 'an': <int>[], 'aus': <int>[]},
      ]) as List;
      return [
        for (final d in liste.cast<Map>())
          (
            kern.rufe('PlanSim.diagnoseSatz', [d]) as String,
            d['gefahr'] as bool,
          ),
      ];
    }

    List<(String, bool)> drei(String u, String v, String w) =>
        diagnosen('motor3', [('u1', u), ('v1', v), ('w1', w)]);

    test('derselbe Außenleiter an allen Klemmen: er steht', () {
      expect(drei('L3', 'L3', 'L3'), [
        (
          'M1 läuft nicht: An U1, V1 und W1 liegt derselbe Außenleiter (L3); '
              'ohne Spannung zwischen den Klemmen entsteht kein Drehfeld, der '
              'Motor steht.',
          false,
        ),
      ]);
    });

    test('nur zwei Außenleiter: er wird heiß', () {
      expect(drei('L1', 'L1', 'L2'), [
        (
          'M1 läuft nicht: An U1 und V1 liegt derselbe Außenleiter (L1); mit '
              'nur zwei Außenleitern entsteht kein Drehfeld, der Motor brummt '
              'und wird heiß.',
          true,
        ),
      ]);
    });

    const heiss =
        '; es fließt Strom, ohne dass der Motor läuft: Er brummt und wird heiß.';

    test('zwei Außenleiter und eine offene Klemme: er wird heiß', () {
      expect(diagnosen('motor3', [('u1', 'L1'), ('v1', 'L2')]), [
        (
          'M1 läuft nicht: An U1 liegt L1; an V1 liegt L2; an W1 liegt kein '
              'Leiter$heiss',
          true,
        ),
      ]);
    });

    test('mit N oder PE fließt Strom, und der Satz nennt die Leiter', () {
      expect(drei('L1', 'L1', 'N'), [
        (
          'M1 läuft nicht: An U1 und V1 liegt derselbe Außenleiter (L1); an W1 '
              'liegt N$heiss',
          true,
        ),
      ]);
      expect(drei('L1', 'L2', 'N'), [
        (
          'M1 läuft nicht: An U1 liegt L1; an V1 liegt L2; an W1 liegt N$heiss',
          true,
        ),
      ]);
      expect(drei('L1', 'L1', 'PE').single.$2, isTrue);
      expect(diagnosen('motor3', [('u1', 'L1'), ('v1', 'N')]), [
        (
          'M1 läuft nicht: An U1 liegt L1; an V1 liegt N; an W1 liegt kein '
              'Leiter$heiss',
          true,
        ),
      ]);
    });

    test('ohne Strom steht er nur', () {
      expect(diagnosen('motor3', [('u1', 'L1')]), [
        (
          'M1 läuft nicht: An U1 liegt L1; an V1 und W1 liegt kein Leiter.',
          false,
        ),
      ]);
      expect(diagnosen('motor3', [('u1', 'L1'), ('v1', 'L1')]), [
        (
          'M1 läuft nicht: An U1 und V1 liegt derselbe Außenleiter (L1); an W1 '
              'liegt kein Leiter.',
          false,
        ),
      ]);
    });

    test('ohne Außenleiter und Strom, mit drei verschiedenen oder im '
        'Kurzschluss gibt es keine', () {
      expect(diagnosen('motor3', []), isEmpty);
      expect(drei('N', 'N', 'N'), isEmpty);
      expect(drei('N', 'N', 'PE'), isEmpty);
      expect(drei('L1', 'L2', 'L3'), isEmpty);
      expect(
        diagnosen('motor3', [
          ('u1', 'L1'),
          ('v1', 'L1'),
          ('w1', 'L2'),
          ('w1', 'N'),
        ]),
        isEmpty,
      );
    });

    group('sechs Klemmen', () {
      const stern = [('u2', 'M.v2'), ('v2', 'M.w2')];
      const drehstrom = [('u1', 'L1'), ('v1', 'L2'), ('w1', 'L3')];

      test('richtig versorgt, alle Wicklungen offen: kein Strom', () {
        expect(diagnosen('motor6', drehstrom), [
          (
            'M1 läuft nicht: Die Wicklungsenden U2, V2 und W2 sind weder zum '
                'Stern noch zum Dreieck verbunden.',
            false,
          ),
        ]);
        // Jede Wicklung mit beiden Enden an demselben Leiter.
        expect(
          diagnosen('motor6', [
            ...drehstrom,
            ('u2', 'L1'),
            ('v2', 'L2'),
            ('w2', 'L3'),
          ]).single.$2,
          isFalse,
        );
      });

      test('richtig versorgt, Wicklungsenden falsch: heiß, sobald Strom '
          'fließt', () {
        const satz =
            'M1 läuft nicht: Die Wicklungsenden U2, V2 und W2 sind weder zum '
            'Stern noch zum Dreieck verbunden$heiss';
        // Eine Wicklung zwischen zwei Außenleitern.
        expect(diagnosen('motor6', [...drehstrom, ('u2', 'L2')]), [
          (satz, true),
        ]);
        // Zwei Wicklungen hintereinander: U1 nach U2, U2 an V2, V2 nach V1.
        expect(diagnosen('motor6', [...drehstrom, ('u2', 'M.v2')]), [
          (satz, true),
        ]);
      });

      test('der Sternpunkt an einem Außenleiter wird genannt', () {
        expect(diagnosen('motor6', [...drehstrom, ...stern, ('w2', 'L1')]), [
          (
            'M1 läuft nicht: Der Sternpunkt (U2, V2 und W2) liegt an L1$heiss',
            true,
          ),
        ]);
      });

      test('Strom nur über die Wicklungsenden', () {
        expect(diagnosen('motor6', [('u1', 'N'), ('u2', 'L1')]), [
          (
            'M1 läuft nicht: An U1 liegt N; an V1, W1, V2 und W2 liegt kein '
                'Leiter; an U2 liegt L1$heiss',
            true,
          ),
        ]);
      });

      test('zwei Außenleiter: heiß nur, wenn Strom fließen kann', () {
        const oben = [('u1', 'L1'), ('v1', 'L1'), ('w1', 'L2')];
        final offen = diagnosen('motor6', oben).single;
        expect(offen.$1, endsWith('entsteht kein Drehfeld.'));
        expect(offen.$2, isFalse);
        final geschaltet = diagnosen('motor6', [...oben, ...stern]).single;
        expect(geschaltet.$1, endsWith('der Motor brummt und wird heiß.'));
        expect(geschaltet.$2, isTrue);
      });
    });
  });

  group('Grund an der „erreichbar“-Anforderung', () {
    late PlanEditorZugriff js;
    final aufgabe = beispielAufgabe('selbsthaltung');

    setUpAll(() async => js = await PlanEditorZugriff.laden());
    tearDownAll(() => js.freigeben());

    /// Die Musterlösung, deren drei Zuleitungen zum Motorschutzschalter an den
    /// Schienen [schienen] beginnen.
    Map<String, Object?> verdrahtet(List<String> schienen) {
      const hoehe = {'L1': 40, 'L2': 60, 'L3': 80};
      final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
      for (final (i, schiene) in schienen.indexed) {
        final leitung = (plan['leitungen'] as List).cast<Map>().singleWhere(
          (l) => l['id'] == 'V${i + 1}',
        );
        ((leitung['punkte'] as List).first as List)[1] = hoehe[schiene];
      }
      return plan;
    }

    Map<String, Object?> bericht(Map<String, Object?> plan, [Object? a]) =>
        (js.rufe('PlanPruef.bericht', [a ?? aufgabe, plan]) as Map).cast();

    const steht =
        'M1 läuft nicht: An U1, V1 und W1 liegt derselbe Außenleiter (L3); '
        'ohne Spannung zwischen den Klemmen entsteht kein Drehfeld, der Motor '
        'steht.';

    test('nennt die Störung, ohne an den Punkten etwas zu ändern', () {
      final b = bericht(verdrahtet(['L3', 'L3', 'L3']));
      expect(zeile(b, 'laeuft')['grund'], steht);
      expect(zeile(b, 'laeuft')['erfuellt'], isFalse);
      expect(b['hinweise'], contains(steht));
    });

    test('die Musterlösung hat keinen Grund und keinen Hinweis', () {
      final b = bericht(beispielLoesung('selbsthaltung', 'muster'));
      expect(zeile(b, 'laeuft').containsKey('grund'), isFalse);
      expect(b['hinweise'], isEmpty);
    });

    test('ohne Spannung in jedem Zustand sagt er das', () {
      final plan = verdrahtet(['L1', 'L2', 'L3']);
      (plan['leitungen'] as List).removeWhere(
        (l) => const ['V10', 'V11', 'V12'].contains((l as Map)['id']),
      );
      expect(
        zeile(bericht(plan), 'laeuft')['grund'],
        'M1 bekommt in keinem Zustand Spannung.',
      );
    });

    test('ein Motor, der andersherum läuft, erklärt nichts', () {
      final b = bericht(verdrahtet(['L2', 'L1', 'L3']));
      expect(zeile(b, 'laeuft')['erfuellt'], isFalse);
      expect(zeile(b, 'laeuft').containsKey('grund'), isFalse);
    });

    test('ein verneinter Motor verlangt keinen Lauf', () {
      final a = kopie(aufgabe);
      final erste = (a['anforderungen'] as List).first as Map;
      erste['ausdruck'] = 'nicht rechts(M1) und kurzschluss';
      final b = bericht(verdrahtet(['L3', 'L3', 'L3']), a);
      expect(zeile(b, 'laeuft')['erfuellt'], isFalse);
      expect(zeile(b, 'laeuft').containsKey('grund'), isFalse);
    });

    test('die Rückmeldung im Editor zeigt ihn in der Zeile, nicht noch einmal '
        'unter den Hinweisen', () {
      final an = js.rufe('PlanRueckmeldung.anzeige', [
        bericht(verdrahtet(['L3', 'L3', 'L3'])),
      ]) as Map;
      final zeilen = [
        for (final g in (an['gruppen'] as List).cast<Map>())
          ...(g['zeilen'] as List).cast<Map>(),
      ];
      expect(zeilen.singleWhere((z) => z['id'] == 'laeuft')['grund'], steht);
      expect(an['hinweise'], isNot(contains(steht)));
    });

    test('der Text der Testfrage nennt ihn', () {
      final a = kopie(aufgabe)..['anzeige'] = {'feedback': true};
      final plan = verdrahtet(['L1', 'L1', 'L2']);
      final fingerabdruck = js.rufe('PlanPruef.fingerabdruck', [plan]);
      final text = js.rufe('PlanPruef.auswertungText', [
        a,
        bericht(plan, a),
        fingerabdruck,
        4711,
        98765,
      ]) as String;
      expect(text, contains('der Motor brummt und wird heiß.'));
      expect(text.split(';').length, greaterThan(2));
    });
  });
}
