// Fehlerhafte Eingaben des Prüfkerns: Eine Aufgabe, die sich nicht bewerten
// lässt, ist ein Eingabefehler ({fehler: 'Satz'}, keine Ausnahme); ein Plan mit
// Fehlern bekommt einen Bericht ohne Punkte.
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

Map<String, Object?> _aufgabe() => kopie(beispielAufgabe('selbsthaltung'));

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  final muster = beispielLoesung('selbsthaltung', 'muster');

  test('die Beispielaufgaben sind lesbar', () {
    for (final b in [
      'selbsthaltung',
      'wendeschuetz',
      'stern-dreieck',
      'wendeschuetz-logo',
    ]) {
      expect(kern.pruefeAufgabe(beispielAufgabe(b)), isEmpty, reason: b);
    }
  });

  test('die Quellen stehen in der Reihenfolge der Betriebsmittel', () {
    expect(
      [
        for (final q in kern.quellen(beispielAufgabe('stern-dreieck')))
          q.values.join(' '),
      ],
      [
        'S0 taster bet',
        'S1 taster bet',
        'F2 motorschutzrelais ausg',
        'K1 zeitrelais_anzug zeit',
      ],
    );
  });

  group('Eingabefehler statt Ausnahme', () {
    void fehler(
      String name,
      void Function(Map<String, Object?>) aendere,
      String enthaelt,
    ) {
      test(name, () {
        final a = _aufgabe();
        aendere(a);
        expect(kern.pruefeAufgabe(a), contains(contains(enthaelt)));
        final r = kern.bericht(a, muster);
        expect(r['fehler'], isA<String>());
        expect(r['fehler'], contains(enthaelt));
        expect(r.containsKey('punkte'), isFalse);
      });
    }

    fehler(
      'keine Anforderungen',
      (a) => a['anforderungen'] = [],
      'keine Anforderungen',
    );
    fehler(
      'kein Betriebsmittel',
      (a) => a['betriebsmittel'] = [],
      'keine Betriebsmittel',
    );
    fehler(
      'unbekannter Name in einer Bedingung',
      (a) => (a['anforderungen'] as List)[1]['ausdruck'] = 'S9 -> Q1',
      'Unbekannter Name „S9“',
    );
    fehler(
      'Funktion mit falscher Art',
      (a) => (a['anforderungen'] as List)[1]['ausdruck'] = 'rechts(Q1)',
      'Falsches Argument „Q1“ für „rechts“',
    );
    fehler(
      'stern am Motor mit drei Klemmen',
      (a) => (a['anforderungen'] as List)[1]['ausdruck'] = 'stern(M1)',
      'Falsches Argument „M1“ für „stern“',
    );
    fehler(
      'unbekannte Funktion',
      (a) => (a['anforderungen'] as List)[1]['ausdruck'] = 'laeuft(M1)',
      'Unbekannte Funktion „laeuft“',
    );
    fehler(
      'der reservierte Name als Kennzeichen',
      (a) => (a['betriebsmittel'] as List)[3]['kennzeichen'] = 'kurzschluss',
      '„kurzschluss“ ist ein reservierter Name',
    );
    fehler(
      'unbekannte Voraussetzung',
      (a) => (a['anforderungen'] as List)[1]['setzt_voraus'] = ['gibtesnicht'],
      'Die Voraussetzung gibtesnicht gibt es nicht',
    );
    fehler(
      'doppelte Kennung',
      (a) => (a['anforderungen'] as List)[1]['id'] = 'laeuft',
      'kommt bei mehreren Anforderungen vor',
    );
    fehler(
      'unbekannte Art der Anforderung',
      (a) => (a['anforderungen'] as List)[1]['art'] = 'manchmal',
      'Die Art „manchmal“ gibt es nicht',
    );
    fehler(
      'unbekannte Art des Betriebsmittels',
      (a) => (a['betriebsmittel'] as List)[0]['art'] = 'hebel',
      'Die Art „hebel“ gibt es nicht',
    );
    fehler(
      'doppeltes Kennzeichen',
      (a) => (a['betriebsmittel'] as List)[1]['kennzeichen'] = 'S0',
      'eigenes Kennzeichen',
    );
    fehler(
      'negative Punkte',
      (a) => (a['anforderungen'] as List)[1]['punkte'] = -1,
      'ganze Zahl ab 0',
    );
    fehler(
      'ein Kennzeichen, das die Sprache nicht schreiben kann',
      (a) => (a['betriebsmittel'] as List)[3]['kennzeichen'] = 'Q 1',
      'lässt sich in Anforderungen nicht schreiben',
    );

    test('ein Ausdruck, der nicht zu lesen ist', () {
      final a = _aufgabe();
      (a['anforderungen'] as List)[1]['ausdruck'] = 'S1 und';
      expect(kern.pruefeAufgabe(a), isNotEmpty);
      expect(kern.bericht(a, muster)['fehler'], isA<String>());
    });

    test('die Aufgabe ist kein Objekt', () {
      expect(kern.pruefeAufgabe(null), isNotEmpty);
      expect(kern.bericht(null, muster)['fehler'], isA<String>());
      expect(kern.quellen(null), isEmpty);
    });
  });

  group('mehr als 10 Quellen', () {
    Map<String, Object?> mitQuellen(int n) {
      final a = _aufgabe();
      a['betriebsmittel'] = [
        for (var i = 1; i <= n; i++) {'kennzeichen': 'S$i', 'art': 'schalter'},
        {'kennzeichen': 'P1', 'art': 'leuchte'},
      ];
      a['anforderungen'] = [
        {'id': 'a', 'art': 'erreichbar', 'ausdruck': 'P1', 'punkte': 1},
      ];
      return a;
    }

    test('zehn sind erlaubt', () {
      expect(kern.pruefeAufgabe(mitQuellen(10)), isEmpty);
    });

    test('elf werden mit dem Satz des Tickets abgelehnt', () {
      const satz =
          'Mehr als 10 Betätigungen und Schutzorgane: Die Prüfung wird zu langsam.';
      expect(kern.pruefeAufgabe(mitQuellen(11)), [satz]);
      expect(kern.bericht(mitQuellen(11), muster)['fehler'], satz);
    });

    test('Schutzorgane und Zeitrelais zählen mit', () {
      final a = mitQuellen(8);
      (a['betriebsmittel'] as List)
        ..add({'kennzeichen': 'F2', 'art': 'motorschutzrelais'})
        ..add({'kennzeichen': 'F3', 'art': 'sicherung'})
        ..add({'kennzeichen': 'K1', 'art': 'zeitrelais_abfall'});
      expect(kern.pruefeAufgabe(a), hasLength(1));
    });

    test('Schütze, Leuchten und Motoren sind keine Quellen', () {
      final a = mitQuellen(10);
      (a['betriebsmittel'] as List)
        ..add({'kennzeichen': 'Q1', 'art': 'schuetz'})
        ..add({'kennzeichen': 'M1', 'art': 'motor3'});
      expect(kern.pruefeAufgabe(a), isEmpty);
    });
  });

  group('fehlerhafter Plan', () {
    test('ein Plan mit Fehlern bekommt einen Bericht ohne Punkte', () {
      final plan = kopie(muster);
      (plan['bauteile'] as List).add({'id': 'B1', 'typ': 'schiene'});
      final r = kern.bericht(beispielAufgabe('selbsthaltung'), plan);
      expect(r['gueltig'], isFalse);
      expect(r['punkte'], 0);
      expect(r['hoechstpunkte'], 25);
      expect(r['fehler'], isNotEmpty);
      expect(r['ergebnisse'], isEmpty);
    });

    test('Müll als Plan wirft nicht', () {
      for (final plan in [null, 5, 'x', <Object?>[]]) {
        final r = kern.bericht(beispielAufgabe('selbsthaltung'), plan);
        expect(r['gueltig'], isFalse, reason: '$plan');
        expect(r['punkte'], 0);
      }
    });

    test(
      'zwei Betriebsmittel unter einem Kennzeichen sind ein Fehler des Plans',
      () {
        final plan = kopie(muster);
        for (final b in (plan['bauteile'] as List).cast<Map>()) {
          if (b['typ'] == 'leuchte') b['bmk'] = 'Q1';
        }
        final r = kern.bericht(beispielAufgabe('selbsthaltung'), plan);
        expect(r['gueltig'], isFalse);
        expect(r['punkte'], 0);
      },
    );
  });

  test(
    'ein Plan aus den Betriebsmitteln des Plans, die die Aufgabe nicht nennt',
    () {
      // Q2 und F1 nennt die Aufgabe nicht: Sie sind fremd, nie ein Fehler.
      final r = kern.bericht(beispielAufgabe('selbsthaltung'), muster);
      expect(r['gueltig'], isTrue);
      expect(r['hinweise'], isEmpty);
    },
  );
}
