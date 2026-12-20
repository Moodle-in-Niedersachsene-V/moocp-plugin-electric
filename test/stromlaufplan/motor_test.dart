import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> motor(PlanSkizze s) =>
      kern.auswerten(kern.uebersetze(null, s.plan)).motor('M1');

  /// Ein Motor M1 des Typs [typ]; [klemmen] verbindet Klemme mit Schiene oder
  /// anderer Klemme.
  PlanSkizze mitMotor(String typ, List<(String, String)> klemmen) {
    final s = PlanSkizze()
      ..alleSchienen()
      ..bauteil('M', typ, 'M1');
    for (final (klemme, ziel) in klemmen) {
      s.draht('M.$klemme', ziel);
    }
    return s;
  }

  PlanSkizze dreiKlemmen(String u, String v, String w) =>
      mitMotor('motor3', [('u1', u), ('v1', v), ('w1', w)]);

  group('motor3', () {
    const rechts = [('L1', 'L2', 'L3'), ('L2', 'L3', 'L1'), ('L3', 'L1', 'L2')];
    const links = [('L1', 'L3', 'L2'), ('L3', 'L2', 'L1'), ('L2', 'L1', 'L3')];

    for (final (u, v, w) in rechts) {
      test('$u $v $w dreht rechts', () {
        final m = motor(dreiKlemmen(u, v, w));
        expect(m['laeuft'], isTrue);
        expect(m['richtung'], 'rechts');
        expect(m['schaltung'], isNull);
      });
    }
    for (final (u, v, w) in links) {
      test('$u $v $w dreht links', () {
        final m = motor(dreiKlemmen(u, v, w));
        expect(m['laeuft'], isTrue);
        expect(m['richtung'], 'links');
      });
    }

    test('mit fehlender Phase läuft er nicht', () {
      final m = motor(mitMotor('motor3', [('u1', 'L1'), ('v1', 'L2')]));
      expect(m['laeuft'], isFalse);
      expect(m['richtung'], isNull);
    });

    test('mit zwei Klemmen an derselben Phase läuft er nicht', () {
      expect(motor(dreiKlemmen('L1', 'L1', 'L2'))['laeuft'], isFalse);
    });

    test('mit N statt einer Phase läuft er nicht', () {
      expect(motor(dreiKlemmen('L1', 'L2', 'N'))['laeuft'], isFalse);
    });
  });

  group('motor6', () {
    PlanSkizze stern(String u, String v, String w, {String? sternpunkt}) {
      final s = mitMotor('motor6', [
        ('u1', u),
        ('v1', v),
        ('w1', w),
        ('u2', 'M.v2'),
        ('v2', 'M.w2'),
      ]);
      if (sternpunkt != null) s.draht('M.w2', sternpunkt);
      return s;
    }

    PlanSkizze dreieck(String u, String v, String w) => mitMotor('motor6', [
      ('u1', u),
      ('v1', v),
      ('w1', w),
      ('w2', u),
      ('u2', v),
      ('v2', w),
    ]);

    test('Stern: Sternpunkt frei, Drehrichtung rechts', () {
      final m = motor(stern('L1', 'L2', 'L3'));
      expect(m['laeuft'], isTrue);
      expect(m['schaltung'], 'stern');
      expect(m['richtung'], 'rechts');
    });

    test('Stern mit Sternpunkt an N und vertauschten Phasen: links', () {
      final m = motor(stern('L2', 'L1', 'L3', sternpunkt: 'N'));
      expect(m['schaltung'], 'stern');
      expect(m['richtung'], 'links');
    });

    test(
      'Stern mit Sternpunkt an einer Phase ist weder Stern noch Dreieck',
      () {
        final m = motor(stern('L1', 'L2', 'L3', sternpunkt: 'L1'));
        expect(m['laeuft'], isFalse);
        expect(m['schaltung'], isNull);
      },
    );

    test('Dreieck, Drehrichtung rechts', () {
      final m = motor(dreieck('L1', 'L2', 'L3'));
      expect(m['laeuft'], isTrue);
      expect(m['schaltung'], 'dreieck');
      expect(m['richtung'], 'rechts');
    });

    test('Dreieck mit vertauschten Phasen: links', () {
      final m = motor(dreieck('L2', 'L1', 'L3'));
      expect(m['schaltung'], 'dreieck');
      expect(m['richtung'], 'links');
    });

    test('falsche Brücken: weder Stern noch Dreieck', () {
      final ohneBruecken = mitMotor('motor6', [
        ('u1', 'L1'),
        ('v1', 'L2'),
        ('w1', 'L3'),
      ]);
      expect(motor(ohneBruecken)['laeuft'], isFalse);

      final nurZwei = mitMotor('motor6', [
        ('u1', 'L1'),
        ('v1', 'L2'),
        ('w1', 'L3'),
        ('u2', 'M.v2'),
      ]);
      expect(motor(nurZwei)['schaltung'], isNull);

      final strangKurz = mitMotor('motor6', [
        ('u1', 'L1'),
        ('v1', 'L2'),
        ('w1', 'L3'),
        ('u2', 'L1'),
        ('v2', 'L3'),
        ('w2', 'L2'),
      ]);
      expect(motor(strangKurz)['laeuft'], isFalse);
    });
  });
}
