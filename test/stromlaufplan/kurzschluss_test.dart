import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Auswertung auswerten(PlanSkizze s, {Set<String> ausgeloest = const {}}) =>
      kern.auswerten(kern.uebersetze(null, s.plan), ausgeloest: ausgeloest);

  PlanSkizze skizze() => PlanSkizze()..alleSchienen();

  group('Kurzschluss', () {
    test('L1 direkt an N hinter einer Sicherung: die Sicherung löst aus', () {
      final s = skizze()
        ..bauteil('F', 'sicherung1', 'F1')
        ..kette(['L1', 'F.o1'])
        ..kette(['F.u1', 'N']);
      final a = auswerten(s);
      expect(a.kurzschluss, isTrue);
      expect(a.loestAus, ['F1']);
      expect(a.ungeschuetzt, isFalse);
    });

    test('ausgelöst ist der Kurzschluss weg', () {
      final s = skizze()
        ..bauteil('F', 'sicherung1', 'F1')
        ..kette(['L1', 'F.o1'])
        ..kette(['F.u1', 'N']);
      final a = auswerten(s, ausgeloest: {'F1'});
      expect(a.kurzschluss, isFalse);
      expect(a.loestAus, isEmpty);
    });

    test('zwei parallele Sicherungen lösen beide aus', () {
      final s = skizze()
        ..bauteil('F', 'sicherung1', 'F1')
        ..bauteil('G', 'sicherung1', 'F2')
        ..kette(['L1', 'F.o1'])
        ..kette(['L1', 'G.o1'])
        ..kette(['F.u1', 'G.u1'])
        ..kette(['G.u1', 'N']);
      expect(auswerten(s).loestAus, ['F1', 'F2']);
    });

    test('eine Sicherung in einem toten Zweig löst nicht aus', () {
      final s = skizze()
        ..bauteil('F', 'sicherung1', 'F1')
        ..bauteil('G', 'sicherung1', 'F2')
        ..bauteil('P', 'leuchte', 'P1')
        ..kette(['L1', 'F.o1'])
        ..kette(['F.u1', 'N'])
        ..kette(['L2', 'G.o1'])
        ..kette(['G.u1', 'P.o'])
        ..kette(['P.u', 'N']);
      final a = auswerten(s);
      expect(a.loestAus, ['F1']);
      expect(a.leuchtet('P1'), isFalse);
    });

    test('ein Kurzschluss ohne Schutzorgan ist ungeschützt', () {
      final s = skizze()..kette(['L1', 'N']);
      final a = auswerten(s);
      expect(a.kurzschluss, isTrue);
      expect(a.ungeschuetzt, isTrue);
      expect(a.loestAus, isEmpty);
    });

    test('N an PE ist kein Kurzschluss', () {
      final s = skizze()..kette(['N', 'PE']);
      final a = auswerten(s);
      expect(a.kurzschluss, isFalse);
      expect(a.ungeschuetzt, isFalse);
    });

    test('N und PE zusammen mit einer Phase sind einer', () {
      final s = skizze()..kette(['N', 'PE', 'L1']);
      expect(auswerten(s).kurzschluss, isTrue);
    });

    test('L1 an L2 ist ein Kurzschluss', () {
      final s = skizze()..kette(['L1', 'L2']);
      expect(auswerten(s).kurzschluss, isTrue);
    });

    test('eine Spule auf einem kurzgeschlossenen Knoten ist nicht erregt', () {
      final s = skizze()
        ..bauteil('F', 'sicherung1', 'F1')
        ..bauteil('B', 'spule', 'K1')
        ..kette(['L1', 'F.o1'])
        ..kette(['F.u1', 'N'])
        ..kette(['F.u1', 'B.o'])
        ..kette(['B.u', 'N']);
      final a = auswerten(s);
      expect(a.kurzschluss, isTrue);
      expect(a.erregt('K1'), isFalse);
    });

    test('drei Phasen hinter einem Motorschutzschalter: er löst aus', () {
      final s = skizze()
        ..bauteil('Q', 'motorschutzschalter', 'Q1')
        ..kette(['L1', 'Q.o1'])
        ..kette(['L2', 'Q.o2'])
        ..kette(['L3', 'Q.o3'])
        ..kette(['Q.u1', 'Q.u2', 'Q.u3']);
      final a = auswerten(s);
      expect(a.kurzschluss, isTrue);
      expect(a.loestAus, ['Q1']);
    });

    test('ein Motorschutzrelais löst nie von selbst aus', () {
      final s = skizze()
        ..bauteil('F', 'motorschutzrelais', 'F2')
        ..kette(['L1', 'F.o1'])
        ..kette(['L2', 'F.o2'])
        ..kette(['L3', 'F.o3'])
        ..kette(['F.u1', 'F.u2', 'F.u3']);
      final a = auswerten(s);
      expect(a.kurzschluss, isTrue);
      expect(a.loestAus, isEmpty);
      expect(a.ungeschuetzt, isTrue);
    });

    test(
      'vor dem Motorschutzrelais löst nur die vorgeschaltete Sicherung aus',
      () {
        final s = skizze()
          ..bauteil('F', 'sicherung1', 'F1')
          ..bauteil('R', 'motorschutzrelais', 'F2')
          ..kette(['L1', 'F.o1'])
          ..kette(['F.u1', 'R.o1'])
          ..kette(['R.u1', 'N']);
        expect(auswerten(s).loestAus, ['F1']);
      },
    );

    test('ein Pol, dessen Enden ein Netz sind, löst nicht aus', () {
      final s = skizze()
        ..bauteil('F', 'sicherung1', 'F1')
        ..kette(['L1', 'F.o1'])
        ..kette(['L1', 'F.u1']);
      final a = auswerten(s);
      expect(a.kurzschluss, isFalse);
      expect(a.loestAus, isEmpty);
    });
  });

  test('eine Sicherung ohne Kennzeichen löst aus', () {
    final s = skizze()
      ..bauteil('F', 'sicherung1')
      ..kette(['L1', 'F.o1'])
      ..kette(['F.u1', 'N']);
    final a = auswerten(s);
    expect(a.loestAus, ['F']);
    expect(a.ungeschuetzt, isFalse);
    expect(auswerten(s, ausgeloest: {'F'}).kurzschluss, isFalse);
  });
}
