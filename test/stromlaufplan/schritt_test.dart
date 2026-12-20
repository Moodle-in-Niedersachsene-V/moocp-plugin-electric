import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  Lauf lauf(PlanSkizze s) => kern.einschalten(kern.uebersetze(null, s.plan));

  group('Selbsthaltung', () {
    test('Taster drücken, loslassen und Aus drücken', () {
      final l = lauf(selbsthaltung());
      expect(l.angezogen('Q1'), isFalse);
      l.kippe('S1');
      expect(l.betaetigt('S1'), isTrue);
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('S1');
      expect(l.betaetigt('S1'), isFalse);
      expect(l.angezogen('Q1'), isTrue, reason: 'hält sich selbst');
      l.kippe('S0');
      expect(l.angezogen('Q1'), isFalse);
      l.kippe('S0');
      expect(l.angezogen('Q1'), isFalse);
      expect(l.stabil, isTrue);
    });

    test('ein Taster ist ein Ereignispaar, ein Schalter rastet', () {
      final l = lauf(tasterUndSchalter());
      l.kippe('S1');
      expect(l.leuchtet('P1'), isTrue);
      l.kippe('S1');
      expect(l.leuchtet('P1'), isFalse);
      l.kippe('S2');
      expect(l.leuchtet('P2'), isTrue);
      l.kippe('S1');
      l.kippe('S1');
      expect(l.leuchtet('P2'), isTrue, reason: 'der Schalter rastet');
      l.kippe('S2');
      expect(l.leuchtet('P2'), isFalse);
    });

    test('das Auslösen des Motorschutzrelais lässt Q1 abfallen', () {
      final l = lauf(selbsthaltung(schutzrelais: true));
      l.kippe('S1');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      l.kippe('F2', schutz: true);
      expect(l.ausgeloest('F2'), isTrue);
      expect(l.angezogen('Q1'), isFalse);
      l.kippe('F2', schutz: true);
      expect(l.ausgeloest('F2'), isFalse);
      expect(l.angezogen('Q1'), isFalse, reason: 'kein Wiedereinschalten');
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
    });
  });

  group('Auslösen und Kurzschluss', () {
    test('eine Sicherung lässt sich auslösen und zurücksetzen', () {
      final l = lauf(sicherungMitLeuchte());
      expect(l.leuchtet('P1'), isTrue);
      l.kippe('F1', schutz: true);
      expect(l.ausgeloest('F1'), isTrue);
      expect(l.leuchtet('P1'), isFalse);
      l.kippe('F1', schutz: true);
      expect(l.ausgeloest('F1'), isFalse);
      expect(l.leuchtet('P1'), isTrue);
    });

    test('ein Kurzschluss hinter der Sicherung löst im selben Schritt aus', () {
      final l = lauf(kurzschlussHinterSicherung());
      expect(l.ks, isFalse);
      l.kippe('S1');
      expect(l.stabil, isTrue);
      expect(l.ausgeloest('F1'), isTrue);
      expect(l.ks, isTrue);
      l.kippe('S2');
      expect(l.ks, isFalse, reason: 'im Folgeschritt wieder 0');
      expect(l.ausgeloest('F1'), isTrue, reason: 'bleibt ausgelöst');
    });

    test(
      'ein ungeschützter Kurzschluss hält ks gesetzt, solange er besteht',
      () {
        final l = lauf(kurzschlussUngeschuetzt());
        l.kippe('S1');
        expect(l.ks, isTrue);
        l.kippe('S2');
        expect(l.ks, isTrue);
        expect(l.anzeige['kurzschlussBleibt'], isTrue);
        expect(l.anzeige['ungeschuetzt'], isTrue);
        l.kippe('S1');
        expect(l.ks, isFalse);
      },
    );

    test('mit Verriegelung gibt es beim Umschalten keinen Kurzschluss', () {
      final l = lauf(wendeschuetz(verriegelt: true));
      expect(l.angezogen('Q2'), isTrue);
      expect(l.motor('M1')['richtung'], 'links');
      expect(l.ks, isFalse);
      l.kippe('S1');
      expect(l.angezogen('Q1'), isTrue);
      expect(l.angezogen('Q2'), isFalse);
      expect(l.motor('M1')['richtung'], 'rechts');
      expect(l.ks, isFalse);
      expect(l.ausgeloest('F1'), isFalse);
      // Q2 fällt in Durchlauf 1 ab, Q1 zieht erst in Durchlauf 2 an.
      expect(l.durchlaeufe, 2);
      l.kippe('S1');
      expect(l.angezogen('Q2'), isTrue);
      expect(l.ks, isFalse);
      expect(l.ausgeloest('F1'), isFalse);
    });

    test('ohne Verriegelung erkennt die Überlappungsprobe den Kurzschluss', () {
      final l = lauf(wendeschuetz(verriegelt: false));
      expect(l.angezogen('Q2'), isTrue);
      expect(l.ks, isFalse);
      l.kippe('S1');
      expect(l.stabil, isTrue);
      expect(l.durchlaeufe, 1, reason: 'beide schalten im selben Durchlauf');
      expect(l.ks, isTrue);
      expect(l.ausgeloest('F1'), isTrue);
      l.kippe('S1');
      expect(l.ks, isFalse);
    });
  });

  group('Flattern und Fehler des Aufrufers', () {
    test('ein Relais über seinen eigenen Öffner schwingt und wird genannt', () {
      final l = lauf(selbstOeffner());
      expect(l.stabil, isFalse);
      expect(l.schwingend, ['K1']);
      expect(
        l.durchlaeufe,
        2,
        reason: 'der Zustand kehrt nach zwei Durchläufen wieder',
      );
    });

    test(
      'ein Schritt aus einem nicht eingeschwungenen Zustand ist ein Fehler',
      () {
        final l = lauf(selbstOeffner());
        final vorher = l.zustand;
        final r = l.ereignis({'art': 'eingang', 'liste': 'bet', 'i': 0});
        expect(r['fehler'], isA<String>());
        expect(l.zustand, vorher);
      },
    );

    test('nicht erlaubte Ereignisse liefern einen Fehlerwert', () {
      final l = lauf(selbsthaltung());
      final vorher = l.zustand;
      for (final e in <Map<String, Object?>>[
        {'art': 'eingang', 'liste': 'bet', 'i': 99},
        {'art': 'eingang', 'liste': 'bet', 'i': -1},
        {'art': 'eingang', 'liste': 'an', 'i': 0},
        {'art': 'eingang', 'liste': 'ausg', 'i': 0},
        {'art': 'zeit', 'k': 0},
        {'art': 'taste'},
      ]) {
        final r = l.ereignis(e);
        expect(r['fehler'], isA<String>(), reason: '$e');
        expect(l.fehlerhaft, isTrue);
        expect(l.zustand, vorher);
      }
    });

    test('schritt verändert den übergebenen Zustand nicht', () {
      final anlage = kern.uebersetze(
        null,
        wendeschuetz(verriegelt: false).plan,
      );
      final l = kern.einschalten(anlage);
      final unveraendert = kern.rufe(
        '(function (a, z, e) {'
        ' var vorher = JSON.stringify(z);'
        ' PlanSim.schritt(a, z, e);'
        ' return vorher === JSON.stringify(z); })',
        [
          anlage,
          l.zustand,
          {'art': 'eingang', 'liste': 'bet', 'i': 0},
        ],
      );
      expect(unveraendert, isTrue);
    });

    test('einschalten mit gedrückter Betätigung', () {
      final l = kern.einschalten(
        kern.uebersetze(null, wendeschuetz(verriegelt: true).plan),
        betaetigt: {'S1'},
      );
      expect(l.angezogen('Q1'), isTrue);
      expect(l.angezogen('Q2'), isFalse);
    });
  });
}
