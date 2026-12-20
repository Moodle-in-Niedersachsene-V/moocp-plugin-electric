// Das Verhalten der Beispielaufgaben unter test/stromlaufplan/beispiele/ im
// echten Kern: Aufgabe und Lösung übersetzen, einschalten, Ereignisse nach
// Kennzeichen, beobachtet wird nach Kennzeichen.
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> anlage(
    String beispiel,
    String loesung, {
    bool fremde = true,
  }) => kern.uebersetze(
    beispielAufgabe(beispiel),
    beispielLoesung(beispiel, loesung),
    fremde: fremde,
  );

  Lauf lauf(String beispiel, String loesung) =>
      kern.einschalten(anlage(beispiel, loesung));

  void aus(Lauf l, List<String> schuetze) {
    for (final q in schuetze) {
      expect(l.angezogen(q), isFalse, reason: '$q aus');
    }
  }

  group('selbsthaltung', () {
    const b = 'selbsthaltung';

    test('muster: keine Fehler, Ruhe', () {
      final a = anlage(b, 'muster');
      expect(a['fehler'], isEmpty);
      final l = kern.einschalten(a);
      expect(l.stabil, isTrue);
      aus(l, ['Q1']);
      expect(l.leuchtet('P1'), isFalse);
      expect(l.motor('M1')['laeuft'], isFalse);
      expect(l.ks, isFalse);
    });

    test('muster: Ein, Loslassen, Aus', () {
      final l = lauf(b, 'muster');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue, reason: 'hält sich selbst');
      expect(l.leuchtet('P1'), isTrue);
      expect(l.motor('M1')['laeuft'], isTrue);
      expect(l.motor('M1')['richtung'], 'rechts');
      expect(l.ks, isFalse);
      l.kippe('S0');
      expect(l.angezogen('Q1'), isFalse);
      l.kippe('S0');
      expect(l.angezogen('Q1'), isFalse);
      expect(l.leuchtet('P1'), isFalse);
      expect(l.motor('M1')['laeuft'], isFalse);
    });

    test('muster: das Motorschutzrelais löst aus', () {
      final l = lauf(b, 'muster');
      l.tippe('S1');
      l.kippe('F2', schutz: true);
      expect(l.ausgeloest('F2'), isTrue);
      expect(l.angezogen('Q1'), isFalse);
      expect(l.motor('M1')['laeuft'], isFalse);
    });

    test('muster: der Motorschutzschalter stoppt nur den Motor', () {
      final l = lauf(b, 'muster');
      l.tippe('S1');
      l.kippe('Q2', schutz: true);
      expect(l.ausgeloest('Q2'), isTrue);
      expect(l.angezogen('Q1'), isTrue);
      expect(l.motor('M1')['laeuft'], isFalse);
    });

    test('ohne-selbsthaltung: Q1 fällt beim Loslassen ab', () {
      final l = lauf(b, 'ohne-selbsthaltung');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isFalse);
    });

    test('aus-als-schliesser: S1 allein startet Q1 nicht', () {
      final l = lauf(b, 'aus-als-schliesser');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isFalse);
    });

    test('flattert: Drücken von S1 schwingt, mit Namen', () {
      final l = lauf(b, 'flattert');
      l.kippe('S1');
      expect(l.stabil, isFalse);
      expect(l.schwingend, contains('Q1'));
    });

    for (final f in ['ohne-sicherung', 'beschriftung-falsch']) {
      test('$f: Schütz und Motor verhalten sich wie bei muster', () {
        final l = lauf(b, f);
        aus(l, ['Q1']);
        l.kippe('S1');
        l.kippe('S1');
        expect(l.angezogen('Q1'), isTrue);
        expect(l.motor('M1')['richtung'], 'rechts');
        l.kippe('S0');
        expect(l.angezogen('Q1'), isFalse);
      });
    }

    test('ohne-sicherung: P1 leuchtet wie bei muster', () {
      final l = lauf(b, 'ohne-sicherung');
      l.tippe('S1');
      expect(l.leuchtet('P1'), isTrue);
    });

    test(
      'beschriftung-falsch: die Leuchte heißt H1, P1 fehlt und leuchtet nie',
      () {
        final l = lauf(b, 'beschriftung-falsch');
        l.tippe('S1');
        expect(l.leuchtet('P1'), isFalse);
        expect(l.leuchtet('H1'), isTrue);
      },
    );

    test('leer: nichts kann geschehen', () {
      final a = anlage(b, 'leer');
      expect(a['fehler'], isEmpty);
      expect(a['hinweise'], [
        for (final k in ['S0', 'S1', 'F2', 'Q1', 'P1', 'M1'])
          '$k fehlt im Plan.',
      ]);
      expect(a['bet'], isEmpty, reason: 'keine Eingänge, nichts zu kippen');
      expect(a['an'], isEmpty);
      final l = kern.einschalten(a);
      expect(l.stabil, isTrue);
      expect(l.ausstehend, isEmpty);
      expect(l.angezogen('Q1'), isFalse);
      expect(l.leuchtet('P1'), isFalse);
      expect(l.anzeige['betriebsmittel'], isNotEmpty);
    });
  });

  group('wendeschuetz', () {
    const b = 'wendeschuetz';

    test('muster: keine Fehler', () {
      expect(anlage(b, 'muster')['fehler'], isEmpty);
    });

    test('muster: rechts, links, rechts', () {
      final l = lauf(b, 'muster');
      aus(l, ['Q1', 'Q2']);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      expect(l.motor('M1')['richtung'], 'rechts');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('S2');
      expect(l.angezogen('Q1'), isFalse);
      expect(l.angezogen('Q2'), isTrue);
      expect(l.ks, isFalse);
      expect(l.motor('M1')['richtung'], 'links');
      l.kippe('S2');
      expect(l.angezogen('Q2'), isTrue);
      l.kippe('S1');
      expect(l.angezogen('Q2'), isFalse);
      expect(l.angezogen('Q1'), isTrue);
      expect(l.ks, isFalse);
      expect(l.motor('M1')['richtung'], 'rechts');
      expect(l.ausgeloest('F2'), isFalse);
    });

    test('muster: S0 schaltet beide aus', () {
      for (final taste in ['S1', 'S2']) {
        final l = lauf(b, 'muster');
        l.tippe(taste);
        l.kippe('S0');
        aus(l, ['Q1', 'Q2']);
        expect(l.motor('M1')['laeuft'], isFalse);
      }
    });

    test('muster: das Motorschutzrelais schaltet beide aus', () {
      for (final taste in ['S1', 'S2']) {
        final l = lauf(b, 'muster');
        l.tippe(taste);
        l.kippe('F2', schutz: true);
        aus(l, ['Q1', 'Q2']);
      }
    });

    test('ohne-selbsthaltung: Q1 fällt beim Loslassen ab', () {
      final l = lauf(b, 'ohne-selbsthaltung');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isFalse);
    });

    test('ohne-verriegelung: S2 nach S1 und Loslassen: Kurzschluss', () {
      final l = lauf(b, 'ohne-verriegelung');
      l.tippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('S2');
      expect(l.ks, isTrue);
      expect(l.ausgeloest('F3'), isTrue);
    });

    test('ohne-verriegelung: S1 gehalten, dann S2: die Tasterverriegelung hält beide Schütze aus', () {
      final l = lauf(b, 'ohne-verriegelung');
      l.kippe('S1');
      l.kippe('S2');
      expect(l.ks, isFalse);
      aus(l, ['Q1', 'Q2']);
    });

    test('flattert: S1 drücken schwingt, Q1 wird genannt', () {
      final l = lauf(b, 'flattert');
      l.kippe('S1');
      expect(l.stabil, isFalse);
      expect(l.schwingend, ['Q1']);
    });

    for (final f in ['ohne-sicherung', 'beschriftung-falsch', 'leer']) {
      test('$f: übersetzt und ist stabil', () {
        final l = lauf(b, f);
        expect(l.stabil, isTrue);
      });
    }
  });

  group('stern-dreieck', () {
    const b = 'stern-dreieck';

    test('muster: keine Fehler', () {
      expect(anlage(b, 'muster')['fehler'], isEmpty);
    });

    test('muster: Stern, Zeit, Dreieck ohne Kurzschluss', () {
      final l = lauf(b, 'muster');
      aus(l, ['Q1', 'Q2', 'Q3', 'K1']);
      expect(l.ausstehend, isEmpty);
      l.kippe('S1');
      expect(l.ks, isFalse);
      expect(l.angezogen('Q1'), isTrue);
      expect(l.angezogen('Q2'), isTrue);
      expect(l.angezogen('Q3'), isFalse);
      expect(l.ausstehend, ['K1']);
      expect(l.motor('M1')['schaltung'], 'stern');
      expect(l.motor('M1')['richtung'], 'rechts');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue, reason: 'hält sich selbst');
      expect(l.ausstehend, ['K1']);
      l.zeit('K1');
      expect(l.ks, isFalse);
      expect(l.angezogen('K1'), isTrue);
      expect(l.angezogen('Q2'), isFalse);
      expect(l.angezogen('Q3'), isTrue);
      expect(l.angezogen('Q1'), isTrue);
      expect(l.motor('M1')['schaltung'], 'dreieck');
      expect(l.motor('M1')['richtung'], 'rechts');
      expect(l.ausstehend, isEmpty);
    });

    test('muster: S0 und Motorschutzrelais schalten alles aus', () {
      for (final zeitAbwarten in [false, true]) {
        for (final aus_ in ['S0', 'F2']) {
          final l = lauf(b, 'muster');
          l.tippe('S1');
          if (zeitAbwarten) l.zeit('K1');
          if (aus_ == 'S0') {
            l.kippe('S0');
          } else {
            l.kippe('F2', schutz: true);
          }
          aus(l, ['Q1', 'Q2', 'Q3', 'K1']);
          expect(l.motor('M1')['laeuft'], isFalse);
          expect(l.ausstehend, isEmpty);
        }
      }
    });

    test('ohne-selbsthaltung: Q1 fällt beim Loslassen ab', () {
      final l = lauf(b, 'ohne-selbsthaltung');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isFalse);
    });

    test('ohne-verriegelung: das Zeitereignis gibt einen Kurzschluss', () {
      final l = lauf(b, 'ohne-verriegelung');
      l.tippe('S1');
      l.zeit('K1');
      expect(l.ks, isTrue);
    });

    test('flattert: S1 drücken schwingt, Q2 wird genannt', () {
      final l = lauf(b, 'flattert');
      l.kippe('S1');
      expect(l.stabil, isFalse);
      expect(l.schwingend, ['Q2']);
    });

    for (final f in ['ohne-sicherung', 'beschriftung-falsch', 'leer']) {
      test('$f: übersetzt und ist stabil', () {
        expect(lauf(b, f).stabil, isTrue);
      });
    }
  });
}
