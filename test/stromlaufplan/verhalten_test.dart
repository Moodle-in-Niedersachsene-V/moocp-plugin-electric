// Die Bewertung der Beispielaufgaben nach Verhalten (PlanPruef): Welche
// Anforderungen eine Lösung verletzt, welche Punkte sie bekommt und ob ihr
// Gegenbeispiel, Schritt für Schritt mit dem Simulationskern nachgespielt,
// die Anforderung wirklich verletzt.
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import '../support/zufall.dart';

/// Je Lösung: verletzte Verhaltensanforderungen und Punkte. Die Punkte sind
/// die der Verhaltensanforderungen; Formregeln wertet dieser Kern nicht aus.
typedef _Fall = ({Set<String>? verletzt, int punkte});

_Fall _f(Set<String>? verletzt, int punkte) =>
    (verletzt: verletzt, punkte: punkte);

final _faelle = <String, Map<String, _Fall>>{
  'selbsthaltung': {
    'muster': _f({}, 11),
    'ohne-sicherung': _f({}, 11),
    // Ein Fehler in der Leuchte kostet nur ihre Anforderung (P1 fehlt).
    'beschriftung-falsch': _f({'meldung'}, 10),
    'ohne-selbsthaltung': _f({'selbsthaltung'}, 8),
    'aus-als-schliesser': _f({
      'einschalten',
      'selbsthaltung',
      'ausschalten',
      'aus_oeffner',
    }, 2),
    'leer': _f(null, 0),
    'flattert': _f(null, 0),
  },
  'wendeschuetz': {
    'muster': _f({}, 14),
    'ohne-sicherung': _f({}, 14),
    'ohne-selbsthaltung': _f({'selbsthaltung'}, 12),
    'ohne-verriegelung': _f({'richtung', 'kein_kurzschluss'}, 10),
    'beschriftung-falsch': _f({'richtung', 'kein_kurzschluss'}, 10),
    'leer': _f(null, 0),
    'flattert': _f(null, 0),
  },
  'stern-dreieck': {
    'muster': _f({}, 16),
    'ohne-sicherung': _f({}, 16),
    'ohne-selbsthaltung': _f({'selbsthaltung'}, 14),
    // selbsthaltung und umschalten setzen anlauf voraus: erfüllt, aber ohne
    // Punkte.
    'ohne-verriegelung': _f({'anlauf', 'umschalten', 'kein_kurzschluss'}, 6),
    'beschriftung-falsch': _f({'anlauf', 'umschalten', 'kein_kurzschluss'}, 6),
    'leer': _f(null, 0),
    'flattert': _f(null, 0),
  },
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  for (final MapEntry(key: beispiel, value: faelle) in _faelle.entries) {
    group(beispiel, () {
      final aufgabe = beispielAufgabe(beispiel);

      for (final MapEntry(key: name, value: fall) in faelle.entries) {
        test(name, () {
          final plan = beispielLoesung(beispiel, name);
          final bericht = kern.bericht(aufgabe, plan);
          expect(bericht['gueltig'], isTrue, reason: '${bericht['fehler']}');
          expect(bericht['punkte'], fall.punkte);
          final erwartet = fall.verletzt;
          if (erwartet == null) return;
          expect(verletzt(bericht), erwartet);
          for (final id in erwartet) {
            pruefeGegenbeispiel(kern, aufgabe, plan, bericht, id);
          }
        });
      }

      test('die Musterlösung bekommt alle Punkte des Verhaltens', () {
        final bericht = kern.bericht(
          aufgabe,
          beispielLoesung(beispiel, 'muster'),
        );
        expect(bericht['punkte'], verhaltenspunkte(aufgabe));
        expect(bericht['schwingt'], isFalse);
        expect(zeile(bericht, 'stabil')['erfuellt'], isTrue);
      });

      test('der leere Plan bekommt 0 Punkte und nennt, was fehlt', () {
        final bericht = kern.bericht(
          aufgabe,
          beispielLoesung(beispiel, 'leer'),
        );
        expect(bericht['punkte'], 0);
        expect(bericht['hinweise'], contains('M1 fehlt im Plan.'));
      });

      test('ein Flattern bekommt 0 Punkte und ein Gegenbeispiel', () {
        final plan = beispielLoesung(beispiel, 'flattert');
        final bericht = kern.bericht(aufgabe, plan);
        expect(bericht['schwingt'], isTrue);
        expect(bericht['punkte'], 0);
        final stabil = zeile(bericht, 'stabil');
        expect(stabil['erfuellt'], isFalse);
        expect(stabil['schwingend'], isNotEmpty);
        final nach = spieleNach(kern, aufgabe, plan, stabil);
        expect(nach.schwingt, isTrue);
        expect(nach.lauf.schwingend, stabil['schwingend']);
        // Was nicht prüfbar ist, zählt nicht, und der Bericht sagt es.
        for (final z in (bericht['ergebnisse'] as List).cast<Map>()) {
          if (z['nicht_angerechnet'] == true) {
            expect(z['grund'], contains('schwingt'));
          }
        }
      });
    });
  }

  group('ohne Verriegelung geht die Sicherheit verloren', () {
    for (final beispiel in ['wendeschuetz', 'stern-dreieck']) {
      test(beispiel, () {
        final aufgabe = beispielAufgabe(beispiel);
        final bericht = kern.bericht(
          aufgabe,
          beispielLoesung(beispiel, 'ohne-verriegelung'),
        );
        expect(verletzt(bericht), contains('kein_kurzschluss'));
        final z = zeile(bericht, 'kein_kurzschluss');
        expect(z['erreicht'], 0);
        expect(
          (z['gegenbeispiel'] as List).cast<String>().last,
          contains('Kurzschluss'),
        );
      });
    }
  });

  group('Gegenbeispiele in Worten', () {
    test('benennen Betätigung und Wirkung', () {
      final bericht = kern.bericht(
        beispielAufgabe('stern-dreieck'),
        beispielLoesung('stern-dreieck', 'ohne-verriegelung'),
      );
      final text = (zeile(bericht, 'umschalten')['gegenbeispiel'] as List)
          .cast<String>();
      expect(text, [
        'Einschalten → alles aus',
        'S1 betätigen → Q1 zieht an, Q2 zieht an, M1 läuft rechts (Stern)',
        'Die Zeit von K1 läuft ab → Kurzschluss: Q2 fällt ab, Q3 zieht an, '
            'K1 zieht an, M1 steht',
      ]);
      expect(zeile(bericht, 'umschalten')['ablauf'], [
        [2, 1],
        [4, 1],
      ]);
      expect(zeile(bericht, 'umschalten')['start'], isEmpty);
    });

    test('ein Schutzorgan wird ausgelöst und zurückgesetzt', () {
      final aufgabe = kopie(beispielAufgabe('selbsthaltung'));
      // Eine Anforderung, die nur ein Auslösen und Zurücksetzen von F2 sieht.
      (aufgabe['anforderungen'] as List).add({
        'id': 'frei',
        'art': 'immer',
        'ausdruck': 'nicht (vorher(F2) und nicht F2)',
        'punkte': 1,
        'setzt_voraus': ['laeuft'],
      });
      final bericht = kern.bericht(
        aufgabe,
        beispielLoesung('selbsthaltung', 'muster'),
      );
      final z = zeile(bericht, 'frei');
      expect(z['erfuellt'], isFalse);
      final text = (z['gegenbeispiel'] as List).cast<String>();
      expect(text.any((t) => t.startsWith('F2 auslösen')), isTrue);
      expect(text.last, startsWith('F2 zurücksetzen'));
      pruefeGegenbeispiel(
        kern,
        aufgabe,
        beispielLoesung('selbsthaltung', 'muster'),
        bericht,
        'frei',
      );
    });
  });

  group('schmeichelnde Pläne', () {
    Map<String, Object?> mit(
      String beispiel,
      List<(String, String)> drahte, {
      String? ohneBauteil,
    }) {
      final plan = kopie(beispielLoesung(beispiel, 'muster'));
      (plan['bauteile'] as List).removeWhere(
        (b) => (b as Map)['id'] == ohneBauteil,
      );
      for (final (i, (von, nach)) in drahte.indexed) {
        (plan['leitungen'] as List).add({
          'id': 'X$i',
          'von': von,
          'nach': nach,
        });
      }
      return plan;
    }

    test('die Leuchte direkt an der Versorgung kostet ihre Anforderung', () {
      final bericht = kern.bericht(
        beispielAufgabe('selbsthaltung'),
        mit('selbsthaltung', [('B16.o', 'B1')]),
      );
      expect(verletzt(bericht), {'meldung'});
      expect(bericht['punkte'], 10);
    });

    test('ein dauernd erregtes Schütz verliert die Sicherheit', () {
      // Ein Mensch prüft Aus und findet, dass das Schütz nicht abfällt.
      for (final (beispiel, spule, punkteHoechstens) in [
        ('selbsthaltung', 'B14.o', 8),
        ('wendeschuetz', 'B17.o', 12),
        ('stern-dreieck', 'B16.o', 6),
      ]) {
        final bericht = kern.bericht(
          beispielAufgabe(beispiel),
          mit(beispiel, [(spule, 'B1')]),
        );
        expect(verletzt(bericht), contains('ausschalten'), reason: beispiel);
        expect(
          bericht['punkte'] as int,
          lessThanOrEqualTo(punkteHoechstens),
          reason: beispiel,
        );
      }
    });

    test(
      'das zweite Schütz des Wendeschützes dauernd erregt: keine Punkte',
      () {
        for (final spule in ['B22.o']) {
          final bericht = kern.bericht(
            beispielAufgabe('wendeschuetz'),
            mit('wendeschuetz', [(spule, 'B1')]),
          );
          expect(bericht['punkte'], 0);
        }
      },
    );

    test(
      'ein Motor direkt am Netz verliert Richtung und Kurzschlussfreiheit',
      () {
        final bericht = kern.bericht(
          beispielAufgabe('wendeschuetz'),
          mit('wendeschuetz', [
            ('B9.u1', 'B1'),
            ('B9.v1', 'B2'),
            ('B9.w1', 'B3'),
          ]),
        );
        expect(verletzt(bericht), {'richtung', 'kein_kurzschluss'});
      },
    );

    test(
      'was die Anforderungen nicht sagen, kann der Kern nicht verlangen',
      () {
        // Die Aufgabe verlangt nirgends, dass der Motor nur mit Q1 läuft;
        // ein Motor direkt am Netz erfüllt sie daher. Mit der Anforderung
        // „Der Motor läuft nur mit Q1“ verliert er sie.
        final plan = mit('selbsthaltung', [
          ('B8.u1', 'B1'),
          ('B8.v1', 'B2'),
          ('B8.w1', 'B3'),
        ]);
        final aufgabe = kopie(beispielAufgabe('selbsthaltung'));
        expect(kern.bericht(aufgabe, plan)['punkte'], 11);
        (aufgabe['anforderungen'] as List).add({
          'id': 'nur_mit_schuetz',
          'art': 'immer',
          'ausdruck': 'rechts(M1) -> Q1',
          'punkte': 1,
          'setzt_voraus': ['laeuft'],
        });
        final bericht = kern.bericht(aufgabe, plan);
        expect(verletzt(bericht), {'nur_mit_schuetz'});
        pruefeGegenbeispiel(kern, aufgabe, plan, bericht, 'nur_mit_schuetz');
      },
    );

    test(
      'mit setzt_voraus auf die Sicherheit zählt ein Dauerschütz nichts',
      () {
        // Die Grenze der Bewertung nach Verhalten: Ein dauernd erregtes Schütz
        // erfüllt „S1 schaltet Q1 ein“ trivial. Wer das ausschließen will,
        // lässt die Funktion die Sicherheit voraussetzen.
        final aufgabe = kopie(beispielAufgabe('selbsthaltung'));
        final plan = mit('selbsthaltung', [('B14.o', 'B1')]);
        expect(kern.bericht(aufgabe, plan)['punkte'], 8);
        for (final a in (aufgabe['anforderungen'] as List).cast<Map>()) {
          if (a['id'] == 'einschalten') {
            a['setzt_voraus'] = ['laeuft', 'ausschalten'];
          }
        }
        final bericht = kern.bericht(aufgabe, plan);
        expect(zeile(bericht, 'einschalten')['erreicht'], 0);
        expect(zeile(bericht, 'selbsthaltung')['erreicht'], 0);
        expect(bericht['punkte'], lessThanOrEqualTo(3));
      },
    );

    test('was der Plan nicht hat, hält nichts ein', () {
      // Ohne die Spule Q1 und mit dem Motor am Netz läuft M1; „Q1 fällt ab“
      // gälte nur, weil Q1 immer 0 bleibt.
      final plan = mit('selbsthaltung', [
        ('B8.u1', 'B1'),
        ('B8.v1', 'B2'),
        ('B8.w1', 'B3'),
      ], ohneBauteil: 'B14');
      final bericht = kern.bericht(beispielAufgabe('selbsthaltung'), plan);
      final z = zeile(bericht, 'ausschalten');
      expect(z['erfuellt'], isFalse);
      expect(z['fehlt'], contains('Q1'));
      expect(bericht['hinweise'], contains(startsWith('Q1 fehlt im Plan')));
      expect(bericht['punkte'], lessThanOrEqualTo(1));
    });
  });

  group('unabhängig von der Reihenfolge der Eingabe', () {
    List<T> gemischt<T>(List<T> liste, Zufall z) {
      final l = [...liste];
      for (var i = l.length - 1; i > 0; i--) {
        final j = z.ganz(i + 1);
        final t = l[i];
        l[i] = l[j];
        l[j] = t;
      }
      return l;
    }

    for (final beispiel in _faelle.keys) {
      for (final name in [
        'muster',
        'ohne-verriegelung',
        'ohne-selbsthaltung',
      ]) {
        if (!_faelle[beispiel]!.containsKey(name)) continue;
        test('$beispiel/$name', () {
          final aufgabe = beispielAufgabe(beispiel);
          final plan = beispielLoesung(beispiel, name);
          final erwartet = kern.bericht(aufgabe, plan);
          for (var seed = 1; seed <= 3; seed++) {
            final z = Zufall(seed);
            final mix = kopie(plan);
            mix['bauteile'] = gemischt(mix['bauteile'] as List, z);
            mix['leitungen'] = gemischt(mix['leitungen'] as List, z);
            // Bauteile und Leitungen: derselbe Bericht bis aufs Wort.
            expect(kern.bericht(aufgabe, mix), erwartet, reason: 'Seed $seed');

            final a = kopie(aufgabe);
            a['betriebsmittel'] = gemischt(a['betriebsmittel'] as List, z);
            // Die Reihenfolge der Betriebsmittel bestimmt die Reihenfolge der
            // Suche, nicht das Urteil.
            final anders = kern.bericht(a, mix);
            expect(anders['punkte'], erwartet['punkte']);
            expect(verletzt(anders), verletzt(erwartet));
            expect(anders['zustaende'], erwartet['zustaende']);
          }
        });
      }
    }
  });

  group('wiederaufnehmbare Suche', () {
    test('in Scheiben dasselbe Ergebnis wie in einem Zug', () {
      final aufgabe = beispielAufgabe('stern-dreieck');
      final plan = beispielLoesung('stern-dreieck', 'ohne-verriegelung');
      final ganz = kern.bericht(aufgabe, plan);
      final scheiben = kern.rufe('Scheiben.lauf', [aufgabe, plan, 1]);
      expect(scheiben, ganz);
      final grob = kern.rufe('Scheiben.lauf', [aufgabe, plan, 7]);
      expect(grob, ganz);
    });

    test('der Bericht gibt es erst, wenn die Suche fertig ist', () {
      final r = kern.rufe('Scheiben.zwischen', [
        beispielAufgabe('stern-dreieck'),
        beispielLoesung('stern-dreieck', 'muster'),
      ]) as Map;
      expect(r['vorher'], isNull);
      expect(r['fertigVorher'], isFalse);
      expect(r['fertigNachher'], isTrue);
      expect(r['nachher'], isNotNull);
    });

    test('über die Grenze bleibt der Plan ungeprüft mit 0 Punkten', () {
      final bericht = kern.bericht(
        beispielAufgabe('stern-dreieck'),
        beispielLoesung('stern-dreieck', 'muster'),
        {'grenze': 5},
      );
      expect(bericht['gueltig'], isFalse);
      expect(bericht['punkte'], 0);
      expect((bericht['fehler'] as List).single, contains('5'));
    });
  });
}
