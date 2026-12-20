import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Lauf lauf(PlanSkizze s) => kern.einschalten(kern.uebersetze(null, s.plan));

  group('anzugverzögert', () {
    test('zieht erst durch das Zeitereignis an', () {
      final l = lauf(zeitrelais('anzug'));
      expect(l.ausstehend, isEmpty);
      l.kippe('S1');
      expect(l.erregt('K1'), isTrue);
      expect(l.angezogen('K1'), isFalse);
      expect(l.leuchtet('P1'), isFalse);
      expect(l.ausstehend, ['K1']);
      l.zeit('K1');
      expect(l.angezogen('K1'), isTrue);
      expect(l.leuchtet('P1'), isTrue);
      expect(l.ausstehend, isEmpty);
    });

    test('vor Ablauf abgeschaltet zieht es nie an', () {
      final l = lauf(zeitrelais('anzug'));
      l.kippe('S1');
      l.kippe('S1');
      expect(l.ausstehend, isEmpty);
      expect(l.angezogen('K1'), isFalse);
      expect(l.zeit('K1')['fehler'], isA<String>());
      expect(l.angezogen('K1'), isFalse);
    });

    test(
      'nach dem Ablauf fällt es sofort ab, wenn die Spule stromlos wird',
      () {
        final l = lauf(zeitrelais('anzug'));
        l.kippe('S1');
        l.zeit('K1');
        l.kippe('S1');
        expect(l.angezogen('K1'), isFalse);
        expect(l.ausstehend, isEmpty);
      },
    );
  });

  group('abfallverzögert', () {
    test('zieht sofort an und fällt erst durch das Zeitereignis ab', () {
      final l = lauf(zeitrelais('abfall'));
      l.kippe('S1');
      expect(l.angezogen('K1'), isTrue);
      expect(l.leuchtet('P1'), isTrue);
      expect(l.ausstehend, isEmpty);
      l.kippe('S1');
      expect(l.angezogen('K1'), isTrue);
      expect(l.leuchtet('P1'), isTrue);
      expect(l.ausstehend, ['K1']);
      l.zeit('K1');
      expect(l.angezogen('K1'), isFalse);
      expect(l.leuchtet('P1'), isFalse);
      expect(l.ausstehend, isEmpty);
    });

    test('erneutes Erregen vor Ablauf hebt den Ablauf auf', () {
      final l = lauf(zeitrelais('abfall'));
      l.kippe('S1');
      l.kippe('S1');
      expect(l.ausstehend, ['K1']);
      l.kippe('S1');
      expect(l.ausstehend, isEmpty);
      expect(l.angezogen('K1'), isTrue);
      expect(l.zeit('K1')['fehler'], isA<String>());
    });
  });

  test('ein Zeitereignis ohne ausstehenden Ablauf ist ein Fehlerwert', () {
    final l = lauf(zeitrelais('anzug'));
    final vorher = l.zustand;
    final r = l.zeit('K1');
    expect(r['fehler'], isA<String>());
    expect(l.zustand, vorher);
  });

  test('die Ereignisse nennen die Zeit aus dem Plan', () {
    final plan = zeitrelais('anzug').plan;
    for (final b in (plan['bauteile'] as List).cast<Map>()) {
      if (b['typ'] == 'spule_anzug') b['zeit'] = 7;
    }
    final l = kern.einschalten(kern.uebersetze(null, plan));
    l.kippe('S1');
    final liste =
        kern.rufe('PlanSim.ereignisse', [l.anlage, l.zustand]) as List;
    expect((liste.single as Map)['zeit'], 7);
    expect((liste.single as Map)['verzoegerung'], 'anzug');
  });

  group('Stern-Dreieck', () {
    test('erst Stern, nach dem Zeitereignis Dreieck, nie beide', () {
      final l = lauf(sternDreieck());
      expect(l.motor('M1')['laeuft'], isFalse);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      expect(l.angezogen('Q2'), isTrue);
      expect(l.angezogen('Q3'), isFalse);
      expect(l.motor('M1')['schaltung'], 'stern');
      expect(l.ausstehend, ['K4']);
      expect(l.ks, isFalse);
      l.zeit('K4');
      expect(l.angezogen('Q2'), isFalse);
      expect(l.angezogen('Q3'), isTrue);
      expect(l.motor('M1')['schaltung'], 'dreieck');
      expect(l.motor('M1')['richtung'], 'rechts');
      expect(l.ks, isFalse);
      expect(l.ausgeloest('F1'), isFalse);
      // Q2 fällt im ersten, Q3 zieht im zweiten Durchlauf an.
      expect(l.durchlaeufe, 2);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isFalse);
      expect(l.angezogen('Q3'), isFalse);
      expect(l.angezogen('K4'), isFalse);
      expect(l.ks, isFalse);
    });
  });
}
