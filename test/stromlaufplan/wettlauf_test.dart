// Wettlauf (docs/adr/0021-wettlauf.md): Schalten im selben Durchlauf mehrere
// Spulen und nimmt die eine der anderen den Grund, ist jeder Ausgang möglich.
// Der Simulationskern nennt sie alle, die Bewertung geht jedem nach, und das
// Gegenbeispiel sagt, welcher gemeint ist. Die Schaltungen sind Beispiele; die
// Regel kennt sie nicht.
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bericht.dart';
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import 'schaltungen.dart';

/// Schalter S1 legt [namen] an Spannung, jede Spule über die Öffner aller
/// anderen. [summer] fügt ein Relais K9 über seinen eigenen Öffner an.
PlanSkizze gegenseitigGesperrt(List<String> namen, {bool summer = false}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('W', 'schalter_s', 'S1')
    ..kette(['L1', 'W.o']);
  for (final q in namen) {
    var ende = 'W.u';
    for (final anderer in namen.where((x) => x != q)) {
      s
        ..bauteil('V$q$anderer', 'oeffner', anderer)
        ..kette([ende, 'V$q$anderer.o']);
      ende = 'V$q$anderer.u';
    }
    s
      ..bauteil('A$q', 'spule', q)
      ..kette([ende, 'A$q.o'])
      ..kette(['A$q.u', 'N']);
  }
  if (summer) {
    s
      ..bauteil('O9', 'oeffner', 'K9')
      ..bauteil('A9', 'spule', 'K9')
      ..kette(['W.u', 'O9.o'])
      ..kette(['O9.u', 'A9.o'])
      ..kette(['A9.u', 'N']);
  }
  return s;
}

/// Zwei abfallverzögerte Relais K1 und K2, jedes über den Öffner des anderen:
/// Beide ziehen sofort an und halten sich nach dem Öffnen der Kontakte.
PlanSkizze abfallverzoegertGesperrt() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('O1', 'oeffner_abfall', 'K2')
  ..bauteil('A1', 'spule_abfall', 'K1')
  ..bauteil('O2', 'oeffner_abfall', 'K1')
  ..bauteil('A2', 'spule_abfall', 'K2')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'O1.o'])
  ..kette(['O1.u', 'A1.o'])
  ..kette(['A1.u', 'N'])
  ..kette(['W.u', 'O2.o'])
  ..kette(['O2.u', 'A2.o'])
  ..kette(['A2.u', 'N']);

/// Zwei gesperrte Schütze, deren Selbsthaltung die Sperre umgeht: Sind einmal
/// beide angezogen, bleiben es beide.
PlanSkizze selbsthaltungUmgehtSperre() {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('W', 'schalter_s', 'S1')
    ..kette(['L1', 'W.o']);
  for (final (q, anderer) in [('Q1', 'Q2'), ('Q2', 'Q1')]) {
    s
      ..bauteil('V$q', 'oeffner', anderer)
      ..bauteil('H$q', 'schliesser', q)
      ..bauteil('A$q', 'spule', q)
      ..kette(['W.u', 'V$q.o'])
      ..kette(['V$q.u', 'A$q.o'])
      ..kette(['W.u', 'H$q.o'])
      ..kette(['H$q.u', 'A$q.o'])
      ..kette(['A$q.u', 'N']);
  }
  return s;
}

/// K1 über seinen eigenen Öffner, den ein Schließer von K2 überbrückt; K2
/// zieht im selben Durchlauf an.
PlanSkizze oeffnerUeberbrueckt() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('O', 'oeffner', 'K1')
  ..bauteil('B', 'schliesser', 'K2')
  ..bauteil('A1', 'spule', 'K1')
  ..bauteil('A2', 'spule', 'K2')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'O.o'])
  ..kette(['W.u', 'B.o'])
  ..kette(['O.u', 'A1.o'])
  ..kette(['B.u', 'A1.o'])
  ..kette(['A1.u', 'N'])
  ..kette(['W.u', 'A2.o'])
  ..kette(['A2.u', 'N']);

/// K2 liegt direkt an S1. K1 zieht über die Öffner von K1 und K2 an und hält
/// sich über ihre Schließer: Solange K2 fehlt, schaltet K1 sich selbst ab.
PlanSkizze k2BeendetDenKreis() => PlanSkizze()
  ..alleSchienen()
  ..bauteil('W', 'schalter_s', 'S1')
  ..bauteil('O1', 'oeffner', 'K1')
  ..bauteil('O2', 'oeffner', 'K2')
  ..bauteil('H1', 'schliesser', 'K1')
  ..bauteil('H2', 'schliesser', 'K2')
  ..bauteil('A1', 'spule', 'K1')
  ..bauteil('A2', 'spule', 'K2')
  ..kette(['L1', 'W.o'])
  ..kette(['W.u', 'O1.o'])
  ..kette(['O1.u', 'O2.o'])
  ..kette(['O2.u', 'A1.o'])
  ..kette(['W.u', 'H1.o'])
  ..kette(['H1.u', 'H2.o'])
  ..kette(['H2.u', 'A1.o'])
  ..kette(['A1.u', 'N'])
  ..kette(['W.u', 'A2.o'])
  ..kette(['A2.u', 'N']);

/// K9 über seinen eigenen Öffner und den Öffner von K2; K2 liegt direkt an S1,
/// mit [ueberK9] über einen Schließer von K9.
PlanSkizze k2SperrtSummer({bool ueberK9 = false}) {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('W', 'schalter_s', 'S1')
    ..bauteil('O9', 'oeffner', 'K9')
    ..bauteil('O2', 'oeffner', 'K2')
    ..bauteil('A9', 'spule', 'K9')
    ..bauteil('A2', 'spule', 'K2')
    ..kette(['L1', 'W.o'])
    ..kette(['W.u', 'O9.o'])
    ..kette(['O9.u', 'O2.o'])
    ..kette(['O2.u', 'A9.o'])
    ..kette(['A9.u', 'N'])
    ..kette(['A2.u', 'N']);
  if (!ueberK9) return s..kette(['W.u', 'A2.o']);
  return s
    ..bauteil('H9', 'schliesser', 'K9')
    ..kette(['W.u', 'H9.o'])
    ..kette(['H9.u', 'A2.o']);
}

/// [beispiel] mit überbrückten Bauteilen: ohne [ohne], mit [leitungen].
Map<String, Object?> _ueberbrueckt(
  String beispiel,
  Set<String> ohne,
  List<List<List<int>>> leitungen,
) {
  final plan = kopie(
    (beispielAufgabe(beispiel)['musterloesung'] as Map).cast<String, Object?>(),
  );
  (plan['bauteile'] as List).removeWhere(
    (b) => ohne.contains((b as Map)['id']),
  );
  for (final (i, punkte) in leitungen.indexed) {
    (plan['leitungen'] as List).add({'id': 'V9$i', 'punkte': punkte});
  }
  return plan;
}

/// Die Musterlösung ohne die beiden Öffner der Taster: Zwei Taster zugleich
/// legen beide Schütze im selben Durchlauf an.
Map<String, Object?> _wendeschuetzOhneTasterOeffner() => _ueberbrueckt(
  'wendeschuetz',
  {'B15', 'B20'},
  [
    [
      [340, 460],
      [340, 500],
    ],
    [
      [500, 460],
      [500, 500],
    ],
  ],
);

Map<String, Object?> _sternDreieckOhneZeit() => _ueberbrueckt(
  'stern-dreieck',
  {'B18', 'B21'},
  [
    [
      [560, 480],
      [560, 520],
    ],
    [
      [640, 480],
      [640, 520],
    ],
  ],
);

Map<String, Object?> _aufgabe(
  Map<String, String> betriebsmittel,
  Map<String, (String, String)> anforderungen,
) => {
  'titel': 'Test',
  'betriebsmittel': [
    for (final e in betriebsmittel.entries)
      {'kennzeichen': e.key, 'art': e.value},
  ],
  'anforderungen': [
    for (final e in anforderungen.entries)
      {'id': e.key, 'art': e.value.$1, 'ausdruck': e.value.$2, 'punkte': 1},
  ],
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  /// Je Ausgang beim Einschalten von S1 die angezogenen Betriebsmittel.
  List<List<String>> ausgaenge(Map<String, Object?> plan) {
    final anlage = kern.uebersetze(null, plan);
    final n =
        (kern.einschalten(anlage).alleAusgaenge('S1')['ausgaenge'] as List)
            .length;
    return [
      for (var i = 1; i <= n; i++)
        () {
          final l = kern.einschalten(anlage)..kippe('S1', ausgang: i);
          return [
            for (final b in l.anzeige['betriebsmittel'] as List)
              if ((b as Map)['angezogen'] == true) b['name'] as String,
          ]..sort();
        }(),
    ];
  }

  Map<String, Object?> alle(PlanSkizze s) =>
      kern.einschalten(kern.uebersetze(null, s.plan)).alleAusgaenge('S1');

  List<String> gegenbeispiel(Map<String, Object?> bericht, String id) =>
      (zeile(bericht, id)['gegenbeispiel'] as List).cast();

  group('Simulation', () {
    test('zwei, die sich sperren: jedes kann gewinnen, nichts schwingt', () {
      final s = gegenseitigGesperrt(['Q1', 'Q2']);
      expect(ausgaenge(s.plan), [
        ['Q1'],
        ['Q2'],
      ]);
      final r = alle(s);
      expect(r['schwingen'], isNull);
      final erster = (r['ausgaenge'] as List).first as Map;
      expect(erster['wettlauf'], [
        {
          'gleichzeitig': false,
          'ks': 0,
          'beteiligte': ['Q1', 'Q2'],
          'einheiten': [
            {'art': 'anziehen', 'bm': isA<int>(), 'name': 'Q1'},
          ],
        },
      ]);
    });

    test('ein einzelner Schritt nimmt den ersten Ausgang und nennt, wer um '
        'die Wette schaltet', () {
      final l = kern.einschalten(
        kern.uebersetze(null, gegenseitigGesperrt(['Q1', 'Q2']).plan),
      );
      expect(l.letztes['wettlauf'], isEmpty);
      l.kippe('S1');
      expect(l.stabil, isTrue);
      expect(l.angezogen('Q1'), isTrue);
      expect(l.angezogen('Q2'), isFalse);
      expect(l.letztes['wettlauf'], ['Q1', 'Q2']);
      l.kippe('S1');
      expect(l.letztes['wettlauf'], isEmpty);
    });

    test('drei, die sich sperren: jedes kann gewinnen', () {
      expect(ausgaenge(gegenseitigGesperrt(['Q1', 'Q2', 'Q3']).plan), [
        ['Q1'],
        ['Q2'],
        ['Q3'],
      ]);
    });

    test('ein Gleichstand, in dem sich beide halten, ist ein Ausgang', () {
      for (final s in [
        abfallverzoegertGesperrt(),
        selbsthaltungUmgehtSperre(),
      ]) {
        final r = ausgaenge(s.plan);
        expect(r, hasLength(3));
        expect(r.last, hasLength(2));
        expect(alle(s)['schwingen'], isNull);
      }
    });

    test('ohne Wettlauf schalten alle gemeinsam: ein Ausgang', () {
      final s = oeffnerUeberbrueckt();
      expect(ausgaenge(s.plan), [
        ['K1', 'K2'],
      ]);
      expect(
        ((alle(s)['ausgaenge'] as List).single as Map)['wettlauf'],
        isEmpty,
      );
    });

    test(
      'ein Relais über seinen Öffner schwingt auch neben einem Wettlauf',
      () {
        final s = gegenseitigGesperrt(['Q1', 'Q2'], summer: true);
        final r = alle(s);
        expect(r['ausgaenge'], isEmpty);
        expect((r['schwingen'] as Map)['schwingend'], ['K9']);
        final l = kern.einschalten(kern.uebersetze(null, s.plan))..kippe('S1');
        expect(l.stabil, isFalse);
        expect(l.schwingend, ['K9']);
      },
    );

    test('ein Kreis, in dem ein Relais dauernd ansteht und nie schaltet, ist '
        'kein Schwingen; alle Ausgänge dahinter werden gefunden', () {
      final beide = k2BeendetDenKreis();
      expect(alle(beide)['schwingen'], isNull);
      expect(
        ausgaenge(beide.plan),
        unorderedEquals([
          ['K2'],
          ['K1', 'K2'],
        ]),
      );
      final gesperrt = k2SperrtSummer();
      expect(alle(gesperrt)['schwingen'], isNull);
      expect(ausgaenge(gesperrt.plan), [
        ['K2'],
      ]);
    });

    test('fällt der Grund des anderen in jeder Runde weg, schwingt es', () {
      final r = alle(k2SperrtSummer(ueberK9: true));
      expect((r['schwingen'] as Map)['schwingend'], contains('K9'));
    });

    test('ein Bauteil mit anderer Reihenfolge und Kennungen: dieselben '
        'Ausgänge in derselben Reihenfolge', () {
      for (final s in [
        gegenseitigGesperrt(['Q1', 'Q2', 'Q3']),
        abfallverzoegertGesperrt(),
        selbsthaltungUmgehtSperre(),
        k2BeendetDenKreis(),
      ]) {
        final erwartet = ausgaenge(s.plan);
        for (final variante in [0, 1]) {
          expect(ausgaenge(gemischt(s.plan, variante)), erwartet);
        }
      }
    });
  });

  group('Bewertung', () {
    test('was bei jedem Ausgang gilt, zählt; was am Gleichstand scheitert, '
        'nicht', () {
      final aufgabe = beispielAufgabe('wendeschuetz');
      final plan = _wendeschuetzOhneTasterOeffner();
      final b = kern.bericht(aufgabe, plan);
      expect(b['schwingt'], isFalse);
      expect((b['punkte'], b['hoechstpunkte']), (22, 29));
      expect(b['zustaende'], 44);
      expect(verletzt(b), {'richtung', 'verriegelt', 'kein_kurzschluss'});
      for (final id in verletzt(b)) {
        pruefeGegenbeispiel(kern, aufgabe, plan, b, id);
      }
      expect(
        gegenbeispiel(b, 'verriegelt').last,
        'S0 loslassen (S1 und S2 sind noch gedrückt) → Q1 und Q2 ziehen '
        'gleichzeitig an, Kurzschluss, Q1 fällt zuerst ab, F3 löst aus',
      );
    });

    test('eine Anforderung, die vom Gewinner abhängt, scheitert mit dem '
        'Ausgang im Gegenbeispiel', () {
      final aufgabe = kopie(beispielAufgabe('wendeschuetz'));
      (aufgabe['anforderungen'] as List).add({
        'id': 'q1_gewinnt',
        'art': 'immer',
        'ausdruck':
            'S1 und S2 und nicht S0 und nicht F2 und nicht vorher(Q2) -> Q1',
        'punkte': 1,
      });
      final plan = _wendeschuetzOhneTasterOeffner();
      final b = kern.bericht(aufgabe, plan);
      pruefeGegenbeispiel(kern, aufgabe, plan, b, 'q1_gewinnt');
      expect(
        gegenbeispiel(b, 'q1_gewinnt').last,
        'S0 loslassen (S1 und S2 sind noch gedrückt) → Q2 zieht zuerst an, '
        'M1 läuft links',
      );
      final ablauf = zeile(b, 'q1_gewinnt')['ablauf'] as List;
      expect(ablauf.last, hasLength(3));
      expect(ablauf.take(ablauf.length - 1), everyElement(hasLength(2)));
    });

    test(
      'mehrere Schütze ohne Zeit umgeschaltet: Teilpunkte statt Schwingen',
      () {
        final aufgabe = beispielAufgabe('stern-dreieck');
        final plan = _sternDreieckOhneZeit();
        final b = kern.bericht(aufgabe, plan);
        expect(b['schwingt'], isFalse);
        expect((b['punkte'], b['hoechstpunkte']), (7, 29));
        for (final id in verletzt(b)) {
          pruefeGegenbeispiel(kern, aufgabe, plan, b, id);
        }
      },
    );

    test('drei, die sich sperren, erfüllen „nie zwei“ bei jedem Ausgang', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz', 'Q3': 'schuetz'},
        {
          'nie_zwei': (
            'immer',
            'nicht (Q1 und Q2) und nicht (Q1 und Q3) und nicht (Q2 und Q3)',
          ),
          'eines': ('immer', 'S1 -> Q1 oder Q2 oder Q3'),
          'drittes': ('erreichbar', 'Q3'),
        },
      );
      final b = kern.bericht(
        aufgabe,
        gegenseitigGesperrt(['Q1', 'Q2', 'Q3']).plan,
      );
      expect(b['punkte'], 3);
    });

    test('halten sich nach dem Gleichstand beide, ist „nie beide“ verletzt', () {
      for (final (s, art, x, y) in [
        (abfallverzoegertGesperrt(), 'zeitrelais_abfall', 'K1', 'K2'),
        (selbsthaltungUmgehtSperre(), 'schuetz', 'Q1', 'Q2'),
      ]) {
        final aufgabe = _aufgabe(
          {'S1': 'schalter', x: art, y: art},
          {
            'nie_beide': ('immer', 'nicht ($x und $y)'),
            'eines': ('erreichbar', x),
          },
        );
        final b = kern.bericht(aufgabe, s.plan);
        expect(b['punkte'], 1);
        // Schon das Einschalten hat den Wettlauf: S1 steht dabei auf Ein.
        final z = zeile(b, 'nie_beide');
        expect(z['ablauf'], isEmpty);
        expect(z['start_ausgang'], 3);
        expect(gegenbeispiel(b, 'nie_beide'), [
          'Einschalten (S1 ist eingeschaltet) → $x und $y ziehen gleichzeitig an',
        ]);
        pruefeGegenbeispiel(kern, aufgabe, s.plan, b, 'nie_beide');
      }
    });

    test('ein Relais über seinen Öffner neben einem Wettlauf: 0 Punkte', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K9': 'schuetz', 'Q1': 'schuetz', 'Q2': 'schuetz'},
        {'nie_beide': ('immer', 'nicht (Q1 und Q2)')},
      );
      final b = kern.bericht(
        aufgabe,
        gegenseitigGesperrt(['Q1', 'Q2'], summer: true).plan,
      );
      expect(b['schwingt'], isTrue);
      expect(b['punkte'], 0);
      expect(zeile(b, 'stabil')['schwingend'], ['K9']);
    });

    test('endet jeder Kreis, sobald ein anstehendes Relais schaltet, gibt es '
        'Punkte', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K1': 'schuetz', 'K2': 'schuetz'},
        {'k2': ('immer', 'S1 -> K2'), 'k1': ('erreichbar', 'K1')},
      );
      final b = kern.bericht(aufgabe, k2BeendetDenKreis().plan);
      expect(b['schwingt'], isFalse);
      expect(b['punkte'], 2);
    });

    test('ohne Wettlauf bleibt das Ergebnis eindeutig', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'K1': 'schuetz', 'K2': 'schuetz'},
        {'beide': ('immer', 'S1 -> K1 und K2')},
      );
      final b = kern.bericht(aufgabe, oeffnerUeberbrueckt().plan);
      expect(b['punkte'], 1);
    });

    test('andere Reihenfolge und Kennungen: derselbe Bericht', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz', 'Q3': 'schuetz'},
        {
          'q1': ('immer', 'S1 -> Q1'),
          'q3': ('immer', 'S1 -> Q3'),
          'nie_zwei': ('immer', 'nicht (Q1 und Q2)'),
        },
      );
      Map<String, Object?> bericht(Map<String, Object?> plan) {
        final b = kopie(kern.bericht(aufgabe, plan));
        // Die Kennungen der Bauteile sind neu vergeben.
        for (final q in (b['quellen'] as List).cast<Map>()) {
          q.remove('bauteil');
        }
        return b;
      }

      final plan = gegenseitigGesperrt(['Q1', 'Q2', 'Q3']).plan;
      final erwartet = bericht(plan);
      expect(verletzt(erwartet), {'q1', 'q3'});
      for (final variante in [0, 1]) {
        expect(bericht(gemischt(plan, variante)), erwartet);
      }
    });
  });

  group('Bericht in Dart', () {
    PlanErgebnis ergebnis(Map<String, Object?> bericht, String id) =>
        PlanBericht.ausJson(JsonObjekt.von(bericht, 'Bericht')).ergebnisse
            .singleWhere((e) => e.id == id);

    test('der Schritt mit dem Wettlauf trägt die Nummer des Ausgangs', () {
      final b = kern.bericht(
        beispielAufgabe('wendeschuetz'),
        _wendeschuetzOhneTasterOeffner(),
      );
      final e = ergebnis(b, 'verriegelt');
      expect(e.startAusgang, isNull);
      expect(e.ablauf!.last.ausgang, isNotNull);
      expect(e.ablauf!.first.ausgang, isNull);
    });

    test('ein Wettlauf beim Einschalten steht am Start', () {
      final aufgabe = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz'},
        {'q1': ('immer', 'S1 -> Q1')},
      );
      final b = kern.bericht(aufgabe, gegenseitigGesperrt(['Q1', 'Q2']).plan);
      expect(ergebnis(b, 'q1').startAusgang, 2);
      expect(ergebnis(b, 'q1').ablauf, isEmpty);
    });

    test('ein Schritt mit zu wenigen oder zu vielen Zahlen ist ein Fehler', () {
      for (final zahlen in [
        [1],
        [1, 1, 1, 1],
      ]) {
        expect(
          () => PlanSchritt.ausZahlen(zahlen),
          throwsA(isA<FormatFehler>()),
        );
      }
    });
  });

  group('Vergleich zweier Pläne', () {
    final aufgabe = _aufgabe(
      {'S1': 'schalter', 'S2': 'taster', 'P1': 'leuchte', 'P2': 'leuchte'},
      {'an': ('erreichbar', 'P1')},
    );

    /// H1 und H2, die die Aufgabe nicht nennt, sperren sich. P1 zeigt [p1],
    /// solange S2 gedrückt ist, P2 zeigt [p2], solange nicht: nie beides
    /// zugleich.
    Map<String, Object?> versteckt(String p1, String p2) {
      final s = gegenseitigGesperrt(['H1', 'H2']);
      for (final (typ, p, h) in [
        ('taster_s', 'P1', p1),
        ('taster_oe', 'P2', p2),
      ]) {
        s
          ..bauteil('W$p', typ, 'S2')
          ..bauteil('K$p', 'schliesser', h)
          ..bauteil('L$p', 'leuchte', p)
          ..kette(['L1', 'W$p.o'])
          ..kette(['W$p.u', 'K$p.o'])
          ..kette(['K$p.u', 'L$p.o'])
          ..kette(['L$p.u', 'N']);
      }
      return s.plan;
    }

    Map<String, Object?> vergleiche(Object? a, Object? b, [Object? andere]) =>
        (kern.rufe('PlanPruef.vergleiche', [andere ?? aufgabe, a, b]) as Map)
            .cast();

    test('dieselben Ausgänge sind gleich, auch vertauscht benannt', () {
      final plan = versteckt('H1', 'H1');
      expect(vergleiche(plan, plan)['ergebnis'], 'gleich');
      expect(vergleiche(plan, versteckt('H2', 'H2'))['ergebnis'], 'gleich');
    });

    test('derselbe erste Schritt, aber andere Folgen: verschieden', () {
      final r = vergleiche(versteckt('H1', 'H1'), versteckt('H1', 'H2'));
      expect(r['ergebnis'], 'verschieden');
      expect((r['folge'] as List).join(' | '), contains('dabei: '));
      expect(r['unterschiede'], isNotEmpty);
    });

    test('ein Ausgang mehr ist ein Unterschied, in beiden Richtungen', () {
      final schuetze = _aufgabe(
        {'S1': 'schalter', 'Q1': 'schuetz', 'Q2': 'schuetz'},
        {'an': ('erreichbar', 'Q1')},
      );
      final offen = gegenseitigGesperrt(['Q1', 'Q2']).plan;
      final beide = selbsthaltungUmgehtSperre().plan;
      final r = vergleiche(offen, beide, schuetze);
      expect(r['ergebnis'], 'verschieden');
      expect(r['alt'], contains('je nachdem, was zuerst schaltet'));
      expect(r['neu'], contains('Q1 angezogen, Q2 angezogen'));
      expect(vergleiche(beide, offen, schuetze)['ergebnis'], 'verschieden');
    });

    test('ein Beispiel gegen den Plan mit Wettlauf', () {
      final a = beispielAufgabe('wendeschuetz');
      final r = vergleiche(
        a['musterloesung'],
        _wendeschuetzOhneTasterOeffner(),
        a,
      );
      expect(r['ergebnis'], 'verschieden');
    });
  });
}
