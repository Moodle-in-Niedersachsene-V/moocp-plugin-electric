import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

/// Die Hilfskontakte eines Schutzorgans folgen je nach Bibliothekszeile dem
/// Einschalten der Hauptpole (Sicherung, Leitungsschutz- und Motorschutzschalter)
/// oder dem Auslösen (Motorschutzrelais).
void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  /// Das Schutzorgan [typ] mit Kennzeichen `F1` und hinter dem Hilfskontakt
  /// [kontakt] (`schliesser`, `oeffner`, Kennzeichen `F1`) die Leuchte `P1`.
  Lauf mitLeuchte(String typ, String kontakt) {
    final s = PlanSkizze()
      ..alleSchienen()
      ..bauteil('F', typ, 'F1')
      ..bauteil('C', kontakt, 'F1')
      ..bauteil('P', 'leuchte', 'P1')
      ..kette(['L1', 'C.o'])
      ..kette(['C.u', 'P.o'])
      ..kette(['P.u', 'N']);
    return kern.einschalten(kern.uebersetze(null, s.plan));
  }

  /// Dasselbe mit der Spule `K1` statt der Leuchte.
  Lauf mitSpule(String typ) {
    final s = PlanSkizze()
      ..alleSchienen()
      ..bauteil('F', typ, 'F1')
      ..bauteil('C', 'schliesser', 'F1')
      ..bauteil('A', 'spule', 'K1')
      ..kette(['L1', 'C.o'])
      ..kette(['C.u', 'A.o'])
      ..kette(['A.u', 'N']);
    return kern.einschalten(kern.uebersetze(null, s.plan));
  }

  for (final typ in [
    'sicherung1',
    'ls1',
    'sicherung3',
    'ls3',
    'motorschutzschalter',
  ]) {
    group('$typ: Hilfskontakte folgen den Hauptpolen', () {
      test(
        'ein Schließer ist eingeschaltet geschlossen und öffnet beim Auslösen',
        () {
          final l = mitLeuchte(typ, 'schliesser');
          expect(l.leuchtet('P1'), isTrue);
          l.kippe('F1', schutz: true);
          expect(l.ausgeloest('F1'), isTrue);
          expect(l.leuchtet('P1'), isFalse);
          l.kippe('F1', schutz: true);
          expect(l.leuchtet('P1'), isTrue);
        },
      );

      test('ein Öffner ist eingeschaltet offen und schließt beim Auslösen', () {
        final l = mitLeuchte(typ, 'oeffner');
        expect(l.leuchtet('P1'), isFalse);
        l.kippe('F1', schutz: true);
        expect(l.leuchtet('P1'), isTrue);
      });

      test('die Anzeige der Kontakte stimmt mit der Auswertung überein', () {
        final l = mitLeuchte(typ, 'schliesser');
        expect((l.anzeige['kontakte'] as Map)['C'], [true]);
        l.kippe('F1', schutz: true);
        expect((l.anzeige['kontakte'] as Map)['C'], [false]);
      });

      test(
        'eine Spule hinter dem Schließer zieht an und fällt beim Auslösen ab',
        () {
          final l = mitSpule(typ);
          expect(l.angezogen('K1'), isTrue);
          l.kippe('F1', schutz: true);
          expect(l.angezogen('K1'), isFalse);
          l.kippe('F1', schutz: true);
          expect(l.angezogen('K1'), isTrue);
        },
      );
    });
  }

  group('Motorschutzrelais: Hilfskontakte folgen dem Auslösen', () {
    test('der Schließer schließt beim Auslösen', () {
      final l = mitLeuchte('motorschutzrelais', 'schliesser');
      expect(l.leuchtet('P1'), isFalse);
      l.kippe('F1', schutz: true);
      expect(l.leuchtet('P1'), isTrue);
    });

    test('der Öffner öffnet beim Auslösen', () {
      final l = mitLeuchte('motorschutzrelais', 'oeffner');
      expect(l.leuchtet('P1'), isTrue);
      l.kippe('F1', schutz: true);
      expect(l.leuchtet('P1'), isFalse);
    });
  });

  group('Bibliothek erklärt es', () {
    test('die Felder stehen an den Zeilen der Schutzorgane', () {
      final erwartet = {
        'sicherung1': ('hauptpole', true, false),
        'sicherung3': ('hauptpole', true, false),
        'ls1': ('hauptpole', true, false),
        'ls3': ('hauptpole', true, false),
        'motorschutzschalter': ('hauptpole', true, true),
        'motorschutzrelais': ('ausloesung', false, true),
      };
      for (final MapEntry(key: typ, value: (folgt, schutz, ueberlast))
          in erwartet.entries) {
        final e = kern.rufe('PlanBibliothek.eintrag', [typ]) as Map;
        expect(e['hilfskontakte'], folgt, reason: typ);
        expect(e['kurzschlussschutz'], schutz, reason: typ);
        expect(e['ueberlastschutz'], ueberlast, reason: typ);
      }
      final kontakt =
          kern.rufe('PlanBibliothek.eintrag', ['schliesser']) as Map;
      expect(kontakt['hilfskontakte'], isNull);
      expect(kontakt['kurzschlussschutz'], isFalse);
      expect(kontakt['ueberlastschutz'], isFalse);
    });
  });
}
