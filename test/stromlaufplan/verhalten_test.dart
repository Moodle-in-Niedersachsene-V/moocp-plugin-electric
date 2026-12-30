// Die Bewertung der Beispielaufgaben nach Verhalten (PlanPruef): Welche
// Anforderungen eine Lösung verletzt, welche Punkte sie bekommt und ob ihr
// Gegenbeispiel, Schritt für Schritt mit dem Simulationskern nachgespielt,
// die Anforderung wirklich verletzt.
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import '../support/zufall.dart';

/// Je Lösung: verletzte Verhaltensanforderungen und Punkte. Die Punkte sind
/// die aller Zeilen, Verhalten und Formregeln (die Formzeilen prüft
/// `formregeln_test.dart` im Einzelnen).
typedef _Fall = ({Set<String>? verletzt, int punkte});

_Fall _f(Set<String>? verletzt, int punkte) =>
    (verletzt: verletzt, punkte: punkte);

final _faelle = <String, Map<String, _Fall>>{
  'selbsthaltung': {
    'muster': _f({}, 31),
    // Ohne F1 sind Q1 und P1 nicht abgesichert: zwei Verstöße, die 2 Punkte
    // der Absicherung kosten.
    'ohne-sicherung': _f({}, 29),
    // Ein Fehler in der Leuchte kostet nur ihre Anforderung (P1 fehlt) und je
    // zwei Verstöße gegen Kennzeichen und Anschlüsse.
    'beschriftung-falsch': _f({'meldung'}, 26),
    'ohne-selbsthaltung': _f({'selbsthaltung'}, 28),
    // Der Motor am Netz erfüllt „Q1 -> M1“ trivial, nicht aber „M1 -> Q1“; dazu
    // fehlt ihm die Absicherung (ein Verstoß).
    'motor-am-netz': _f({'motor_nur_mit_schuetz'}, 22),
    // Ein Pol der Hauptkontakte von Q1 ist überbrückt: Der Motor ist bei
    // abgefallenem Q1 nicht spannungsfrei, läuft aber nicht.
    'pol-ueberbrueckt': _f({'motor_nur_mit_schuetz'}, 23),
    // Ein Zusatztaster legt L1 an L2: Ein Kurzschluss, der mit S9 allein
    // entsteht und die Funktion stört.
    'kurzschluss-taster': _f({
      'einschalten',
      'selbsthaltung',
      'kein_kurzschluss',
    }, 16),
    // Ein dauernd erregtes Schütz erfüllt die einseitigen Anforderungen trivial;
    // „einschalten“ und „selbsthaltung“ zählen nicht ohne „ausschalten“, dazu
    // kommt „nur_auf_befehl“ und die Absicherung von Q1 und P1.
    'schuetz-dauernd-erregt': _f({'ausschalten', 'nur_auf_befehl'}, 11),
    'aus-als-schliesser': _f({
      'einschalten',
      'selbsthaltung',
      'ausschalten',
      'aus_oeffner',
    }, 12),
    'leer': _f(null, 0),
    'flattert': _f(null, 0),
  },
  'wendeschuetz': {
    'muster': _f({}, 30),
    'ohne-sicherung': _f({}, 28),
    'pol-ueberbrueckt': _f({'motor_nur_mit_schuetz'}, 28),
    'kurzschluss-taster': _f({
      'einschalten',
      'einschalten_links',
      'selbsthaltung',
      'verriegelt',
      'kein_kurzschluss',
    }, 8),
    'ohne-selbsthaltung': _f({'selbsthaltung'}, 28),
    'ohne-verriegelung': _f({'richtung', 'verriegelt', 'kein_kurzschluss'}, 23),
    'beschriftung-falsch': _f({
      'richtung',
      'verriegelt',
      'kein_kurzschluss',
    }, 19),
    'motor-am-netz': _f({
      'richtung',
      'verriegelt',
      'kein_kurzschluss',
      'motor_nur_mit_schuetz',
    }, 20),
    'schuetz-q1-dauernd-erregt': _f({'ausschalten', 'nur_auf_befehl'}, 3),
    // „laeuft“ (Rechtslauf erreichbar) ist verletzt, also zählt nichts.
    'schuetz-q2-dauernd-erregt': _f(null, 0),
    // Ohne den Linkslauf sind Richtung, Verriegelung und Kurzschlussfreiheit
    // nur leer erfüllt; sie setzen „einschalten_links“ voraus.
    'ohne-linkslauf': _f({'einschalten_links'}, 21),
    'leer': _f(null, 0),
    'flattert': _f(null, 0),
  },
  'stern-dreieck': {
    'muster': _f({}, 30),
    // Ohne F1 sind drei Spulen und K1 nicht abgesichert: vier Verstöße, die die
    // 2 Punkte der Absicherung kosten.
    'ohne-sicherung': _f({}, 28),
    'pol-ueberbrueckt': _f({'motor_nur_mit_netzschuetz'}, 28),
    // Der Zusatztaster stört schon den Anlauf; was danach kommt, zählt nicht.
    'kurzschluss-taster': _f({
      'anlauf',
      'selbsthaltung',
      'verriegelt',
      'kein_kurzschluss',
    }, 7),
    'ohne-selbsthaltung': _f({'selbsthaltung'}, 28),
    'schuetz-q1-dauernd-erregt': _f({'ausschalten', 'nur_auf_befehl'}, 3),
    // selbsthaltung und umschalten setzen anlauf voraus: erfüllt, aber ohne
    // Punkte.
    'ohne-verriegelung': _f({
      'anlauf',
      'umschalten',
      'verriegelt',
      'kein_kurzschluss',
    }, 7),
    'beschriftung-falsch': _f({
      'anlauf',
      'umschalten',
      'verriegelt',
      'kein_kurzschluss',
    }, 7),
    'leer': _f(null, 0),
    'flattert': _f(null, 0),
  },
  'wendeschuetz-logo': {
    'muster': _f({}, 30),
    // Mit RS-Flipflops statt Selbsthaltung im Programm.
    'anders-richtig': _f({}, 30),
    'ohne-selbsthaltung': _f({'selbsthaltung', 'selbsthaltung_links'}, 26),
    // Das Programm trennt Q1 und schaltet Q2 im selben Augenblick ein; ohne die
    // Öffner in den Spulenkreisen entscheidet, welches Schütz schneller ist.
    'verriegelung-nur-im-programm': _f({'richtung', 'verriegelt'}, 24),
    // F2 nur im Spulenkreis: Das Programm behält den Befehl. Dazu nennt die
    // Liste F2 an einer Klemme, an der nichts liegt (ein Verstoß).
    'motorschutz-nur-im-spulenkreis': _f({'nur_auf_befehl'}, 27),
    // Nur Verstöße gegen die Form: Zuordnungsliste, Absicherung, Kennzeichen.
    'aus-in-der-liste-als-schliesser': _f({}, 29),
    'ohne-sicherung': _f({}, 28),
    'beschriftung-falsch': _f({}, 29),
    // Das Programm wartet auf I4: Kein Schütz zieht an, also zählt nichts.
    'eingang-nicht-verdrahtet': _f(null, 0),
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

      test('die Musterlösung bekommt alle Punkte', () {
        final bericht = kern.bericht(
          aufgabe,
          beispielLoesung(beispiel, 'muster'),
        );
        expect(bericht['punkte'], gesamtpunkte(aufgabe));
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
        final nach = spieleNach(kern, aufgabe, plan, bericht, stabil);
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
        'S1 drücken und halten → Q1 zieht an, Q2 zieht an, M1 läuft rechts '
            '(Stern)',
        'Die Zeit von K1 läuft ab (S1 ist noch gedrückt) → Kurzschluss: K1 '
            'zieht an, F3 löst aus, Q2 fällt ab, Q3 zieht an, M1 steht',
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

    Map<String, Object?> ohneZeile(Map<String, Object?> aufgabe, String id) {
      final kopieDavon = kopie(aufgabe);
      (kopieDavon['anforderungen'] as List).removeWhere(
        (a) => (a as Map)['id'] == id,
      );
      return kopieDavon;
    }

    test('die Leuchte direkt an der Versorgung kostet ihre Anforderung', () {
      final bericht = kern.bericht(
        beispielAufgabe('selbsthaltung'),
        mit('selbsthaltung', [('B16.o', 'B1')]),
      );
      expect(verletzt(bericht), {'meldung'});
      // meldung (1 Punkt) und die Absicherung: Q1 und P1 hängen jetzt ohne
      // Schutzorgan an L1, zwei Verstöße bei 2 Punkten.
      expect(bericht['punkte'], 31 - 1 - 2);
    });

    test('ein vorhandener Plan mit Not-Halt als Schließer wird bewertet', () {
      // Den Schließer bietet der Editor nicht mehr an; alte Pläne behalten ihn.
      final aufgabe = kopie(beispielAufgabe('selbsthaltung'));
      (aufgabe['betriebsmittel'] as List).cast<Map>().singleWhere(
        (b) => b['kennzeichen'] == 'S0',
      )['art'] = 'not_halt';
      Map<String, Object?> mitTyp(String typ) {
        final plan = kopie(beispielLoesung('selbsthaltung', 'muster'));
        (plan['bauteile'] as List).cast<Map>().singleWhere(
          (b) => b['bmk'] == 'S0',
        )['typ'] = typ;
        return plan;
      }

      final oeffner = kern.bericht(aufgabe, mitTyp('nothalt_oe'));
      expect(oeffner['punkte'], 31);
      final schliesser = kern.bericht(aufgabe, mitTyp('nothalt_s'));
      expect(schliesser['gueltig'], isTrue);
      expect(verletzt(schliesser), contains('aus_oeffner'));
    });

    test('ein dauernd erregtes Schütz bekommt höchstens die Hälfte', () {
      // Ein Mensch prüft Aus und findet, dass das Schütz nicht abfällt.
      for (final (beispiel, datei) in [
        ('selbsthaltung', 'schuetz-dauernd-erregt'),
        ('wendeschuetz', 'schuetz-q1-dauernd-erregt'),
        ('stern-dreieck', 'schuetz-q1-dauernd-erregt'),
      ]) {
        final aufgabe = beispielAufgabe(beispiel);
        final bericht = kern.bericht(aufgabe, beispielLoesung(beispiel, datei));
        expect(
          verletzt(bericht),
          containsAll(['ausschalten', 'nur_auf_befehl']),
          reason: beispiel,
        );
        expect(
          bericht['punkte'] as int,
          lessThanOrEqualTo(gesamtpunkte(aufgabe) ~/ 2),
          reason: beispiel,
        );
      }
    });

    test('„einschalten“ und „selbsthaltung“ zählen bei ihm nicht', () {
      // Sie wären trivial erfüllt; sie setzen „ausschalten“ voraus.
      final bericht = kern.bericht(
        beispielAufgabe('selbsthaltung'),
        beispielLoesung('selbsthaltung', 'schuetz-dauernd-erregt'),
      );
      expect(zeile(bericht, 'einschalten')['erfuellt'], isTrue);
      expect(zeile(bericht, 'einschalten')['erreicht'], 0);
      expect(zeile(bericht, 'selbsthaltung')['erreicht'], 0);
    });

    test('ohne diese Voraussetzung und Gegenanforderung bekäme es mehr', () {
      // Die Grenze der Bewertung nach Verhalten: Ein dauernd erregtes Schütz
      // erfüllt „S1 schaltet Q1 ein“ trivial. Die Aufgabe schließt das mit
      // „setzt_voraus“ auf die Sicherheit und der Gegenanforderung aus.
      final aufgabe = ohneZeile(
        beispielAufgabe('selbsthaltung'),
        'nur_auf_befehl',
      );
      for (final a in (aufgabe['anforderungen'] as List).cast<Map>()) {
        if (a['id'] == 'einschalten') a['setzt_voraus'] = ['laeuft'];
      }
      final plan = beispielLoesung('selbsthaltung', 'schuetz-dauernd-erregt');
      // Es verliert nur „ausschalten“ (3) und die Absicherung (2).
      expect(kern.bericht(aufgabe, plan)['punkte'], gesamtpunkte(aufgabe) - 5);
      expect(
        kern.bericht(beispielAufgabe('selbsthaltung'), plan)['punkte'],
        11,
      );
    });

    test(
      'das zweite Schütz des Wendeschützes dauernd erregt: keine Punkte',
      () {
        final bericht = kern.bericht(
          beispielAufgabe('wendeschuetz'),
          beispielLoesung('wendeschuetz', 'schuetz-q2-dauernd-erregt'),
        );
        expect(bericht['punkte'], 0);
      },
    );

    test('ohne Linkslauf zählen Richtung und Verriegelung nicht', () {
      final bericht = kern.bericht(
        beispielAufgabe('wendeschuetz'),
        beispielLoesung('wendeschuetz', 'ohne-linkslauf'),
      );
      for (final id in ['richtung', 'verriegelt', 'kein_kurzschluss']) {
        expect(zeile(bericht, id)['erfuellt'], isTrue, reason: id);
        expect(zeile(bericht, id)['erreicht'], 0, reason: id);
      }
    });

    test(
      'ein Motor direkt am Netz verliert Richtung und Kurzschlussfreiheit',
      () {
        final bericht = kern.bericht(
          beispielAufgabe('wendeschuetz'),
          beispielLoesung('wendeschuetz', 'motor-am-netz'),
        );
        expect(verletzt(bericht), {
          'richtung',
          'verriegelt',
          'kein_kurzschluss',
          'motor_nur_mit_schuetz',
        });
      },
    );

    test(
      'was die Anforderungen nicht sagen, kann der Kern nicht verlangen',
      () {
        // Ohne die Anforderung „Der Motor läuft nur mit Q1“ erfüllt ein Motor
        // direkt am Netz die Aufgabe; es bleibt der Verstoß gegen die
        // Absicherung (1 von 2 Punkten).
        final aufgabe = ohneZeile(
          beispielAufgabe('selbsthaltung'),
          'motor_nur_mit_schuetz',
        );
        final plan = beispielLoesung('selbsthaltung', 'motor-am-netz');
        final bericht = kern.bericht(aufgabe, plan);
        expect(verletzt(bericht), isEmpty);
        expect(bericht['punkte'], gesamtpunkte(aufgabe) - 1);
        final mit = kern.bericht(beispielAufgabe('selbsthaltung'), plan);
        expect(verletzt(mit), {'motor_nur_mit_schuetz'});
        pruefeGegenbeispiel(
          kern,
          beispielAufgabe('selbsthaltung'),
          plan,
          mit,
          'motor_nur_mit_schuetz',
        );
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
      expect(bericht['punkte'], lessThanOrEqualTo(5));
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
