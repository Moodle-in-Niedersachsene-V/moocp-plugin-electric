import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Auswertung auswerten(
    PlanSkizze s, {
    Set<String> betaetigt = const {},
    Set<String> ausgeloest = const {},
  }) => kern.auswerten(
    kern.uebersetze(null, s.plan),
    betaetigt: betaetigt,
    ausgeloest: ausgeloest,
  );

  /// L1 – S1 – K1 – N mit dem Kontakt [kontakt] (`taster_s`, `taster_oe`).
  PlanSkizze mitTaster(String kontakt) => PlanSkizze()
    ..alleSchienen()
    ..bauteil('T', kontakt, 'S1')
    ..bauteil('B1', 'spule', 'K1')
    ..kette(['L1', 'T.o'])
    ..kette(['T.u', 'B1.o'])
    ..kette(['B1.u', 'N']);

  group('Spule und Leuchte', () {
    test('eine Spule zwischen L1 und N ist erregt', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('B1', 'spule', 'K1')
        ..kette(['L1', 'B1.o'])
        ..kette(['B1.u', 'N']);
      final a = auswerten(s);
      expect(a.erregt('K1'), isTrue);
      expect(a.kurzschluss, isFalse);
      expect(a.diagnosen('K1'), isEmpty);
    });

    test('über einen offenen Schließer nicht, über einen geschlossenen ja', () {
      final s = mitTaster('taster_s');
      expect(auswerten(s).erregt('K1'), isFalse);
      expect(auswerten(s).diagnosen('K1'), isEmpty);
      expect(auswerten(s, betaetigt: {'S1'}).erregt('K1'), isTrue);
    });

    test('ein Öffner leitet in Ruhe und sperrt betätigt', () {
      final s = mitTaster('taster_oe');
      expect(auswerten(s).erregt('K1'), isTrue);
      expect(auswerten(s, betaetigt: {'S1'}).erregt('K1'), isFalse);
    });

    test('die Kontakte eines Schützes folgen seinem Anzugszustand', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('A', 'spule', 'K1')
        ..bauteil('C', 'schliesser', 'K1')
        ..bauteil('B', 'spule', 'K2')
        ..kette(['L1', 'A.o'])
        ..kette(['A.u', 'N'])
        ..kette(['L1', 'C.o'])
        ..kette(['C.u', 'B.o'])
        ..kette(['B.u', 'N']);
      final a = kern.auswerten(
        kern.uebersetze(null, s.plan),
        angezogen: {'K1'},
      );
      expect(a.erregt('K1'), isTrue);
      expect(a.erregt('K2'), isTrue);
      expect(auswerten(s).erregt('K2'), isFalse);
    });

    test(
      'zwei Spulen in Reihe sind nicht erregt, die Diagnose nennt die andere',
      () {
        final s = PlanSkizze()
          ..alleSchienen()
          ..bauteil('A', 'spule', 'K1')
          ..bauteil('B', 'spule', 'K2')
          ..kette(['L1', 'A.o'])
          ..kette(['A.u', 'B.o'])
          ..kette(['B.u', 'N']);
        final a = auswerten(s);
        expect(a.erregt('K1'), isFalse);
        expect(a.erregt('K2'), isFalse);
        expect(a.diagnosen('K1').single, contains('in Reihe mit K2'));
        expect(a.diagnosen('K2').single, contains('in Reihe mit K1'));
      },
    );

    test('ohne Rückleiter: Rückleiter fehlt', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('A', 'spule', 'K1')
        ..kette(['L1', 'A.o']);
      final a = auswerten(s);
      expect(a.erregt('K1'), isFalse);
      expect(a.diagnosen('K1').single, contains('Rückleiter fehlt'));
    });

    test('Rückleiter an PE ist kein Rückleiter', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('A', 'spule', 'K1')
        ..kette(['L1', 'A.o'])
        ..kette(['A.u', 'PE']);
      final a = auswerten(s);
      expect(a.erregt('K1'), isFalse);
      expect(a.diagnosen('K1').single, contains('PE ist kein Rückleiter'));
    });

    test('zwischen L1 und L2 liegt keine Spannung gegen N', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('A', 'spule', 'K1')
        ..kette(['L1', 'A.o'])
        ..kette(['A.u', 'L2']);
      final a = auswerten(s);
      expect(a.erregt('K1'), isFalse);
      expect(a.kurzschluss, isFalse);
      expect(a.diagnosen('K1').single, contains('zwischen zwei Außenleitern'));
      expect(a.diagnosen('K1').single, contains('L1 und L2'));
    });

    test('eine Leuchte zwischen L2 und N leuchtet, auch mit N oben', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('P', 'leuchte', 'P1')
        ..kette(['N', 'P.o'])
        ..kette(['P.u', 'L2']);
      expect(auswerten(s).leuchtet('P1'), isTrue);
    });

    test(
      'ein Kontakt zu einem fehlenden Betriebsmittel bleibt in Ruhelage',
      () {
        PlanSkizze mit(String typ) => PlanSkizze()
          ..alleSchienen()
          ..bauteil('C', typ, 'K9')
          ..bauteil('B1', 'spule', 'K1')
          ..kette(['L1', 'C.o'])
          ..kette(['C.u', 'B1.o'])
          ..kette(['B1.u', 'N']);
        expect(auswerten(mit('schliesser')).erregt('K1'), isFalse);
        expect(auswerten(mit('oeffner')).erregt('K1'), isTrue);
      },
    );

    test('eine ausgelöste Sicherung unterbricht', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('F', 'sicherung1', 'F1')
        ..bauteil('B1', 'spule', 'K1')
        ..kette(['L1', 'F.o1'])
        ..kette(['F.u1', 'B1.o'])
        ..kette(['B1.u', 'N']);
      expect(auswerten(s).erregt('K1'), isTrue);
      expect(auswerten(s, ausgeloest: {'F1'}).erregt('K1'), isFalse);
    });

    test(
      'die Pole des Motorschutzrelais leiten ausgelöst, sein Öffner öffnet',
      () {
        final s = PlanSkizze()
          ..alleSchienen()
          ..bauteil('F', 'motorschutzrelais', 'F2')
          ..bauteil('H', 'oeffner', 'F2')
          ..bauteil('P', 'leuchte', 'P1')
          ..bauteil('B1', 'spule', 'K1')
          ..kette(['L1', 'F.o1'])
          ..kette(['F.u1', 'P.o'])
          ..kette(['P.u', 'N'])
          ..kette(['L1', 'H.o'])
          ..kette(['H.u', 'B1.o'])
          ..kette(['B1.u', 'N']);
        final ruhe = auswerten(s);
        expect(ruhe.leuchtet('P1'), isTrue);
        expect(ruhe.erregt('K1'), isTrue);
        final aus = auswerten(s, ausgeloest: {'F2'});
        expect(aus.leuchtet('P1'), isTrue);
        expect(aus.erregt('K1'), isFalse);
        expect(aus.loestAus, isEmpty);
      },
    );

    test('das Ergebnis hängt nicht von der Reihenfolge der Eingabe ab', () {
      final s = mitTaster('taster_s');
      final plan = s.plan;
      final umgekehrt = {
        'bauteile': (plan['bauteile'] as List).reversed.toList(),
        'leitungen': (plan['leitungen'] as List).reversed.toList(),
      };
      Object? roh(Map<String, Object?> p) {
        final anlage = kern.uebersetze(null, p);
        return kern.auswerten(anlage, betaetigt: {'S1'}).roh;
      }

      expect(roh(plan), roh(umgekehrt));
    });
  });

  group('Verbraucher ohne Kennzeichen', () {
    test('eine Leuchte ohne Kennzeichen leuchtet', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('P', 'leuchte')
        ..kette(['L1', 'P.o'])
        ..kette(['P.u', 'N']);
      expect(auswerten(s).leuchtet('P'), isTrue);
    });

    test('zwei Spulen ohne Kennzeichen ziehen unabhängig an', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('A', 'spule')
        ..bauteil('B', 'spule')
        ..kette(['L1', 'A.o'])
        ..kette(['A.u', 'N']);
      final a = auswerten(s);
      expect(a.erregt('A'), isTrue);
      expect(a.erregt('B'), isFalse);
    });
  });
}
