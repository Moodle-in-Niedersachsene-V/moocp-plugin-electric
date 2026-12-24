// Korrekturen am Prüfkern nach den Reviews zu Meilenstein 3 (Umfang A): Was die
// Aufgabe nicht nennt, gehört trotzdem zur Suche (Zeitrelais, Schalter und
// Taster im Plan), `spannung(M)` und der Fingerabdruck der Prüfform. Die Pläne
// sind die der Reviews, auf der Musterlösung der Beispiele gebaut.
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';
import 'schaltungen.dart';

typedef _Plan = Map<String, Object?>;

/// Hängt ein Bauteil an den Plan.
void _teil(
  _Plan plan,
  String id,
  String typ,
  String bmk,
  int x,
  int y, [
  Map<String, Object?> extra = const {},
]) {
  (plan['bauteile'] as List).add({
    'id': id,
    'typ': typ,
    'bmk': bmk,
    'x': x,
    'y': y,
    ...extra,
  });
}

int _wege = 0;

void _draht(_Plan plan, String von, String nach) {
  (plan['leitungen'] as List).add({
    'id': 'X${++_wege}',
    'von': von,
    'nach': nach,
  });
}

/// Ausgang der Steuersicherung F1 und N der Musterlösung der Selbsthaltung.
const _f1 = 'B9.u1';
const _n = 'B4';

/// Q1.A1 der Musterlösung.
const _spuleQ1 = 'B14.o';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  final aufgabe = beispielAufgabe('selbsthaltung');
  final muster = beispielLoesung('selbsthaltung', 'muster');

  group('Zeitrelais, das die Aufgabe nicht nennt (1)', () {
    // K9 liegt dauernd am Ausgang von F1; sein anzugverzögerter Schließer
    // speist die Spule von Q1 an F2, S0 und S1 vorbei.
    _Plan mitK9() {
      final p = kopie(muster);
      _teil(p, 'Z2', 'spule_anzug', 'K9', 800, 300, {
        'anschluesse': {'o': 'A1', 'u': 'A2'},
        'zeit': 5,
      });
      _draht(p, _f1, 'Z2.o');
      _draht(p, 'Z2.u', _n);
      _teil(p, 'Z3', 'schliesser_anzug', 'K9', 900, 300, {
        'anschluesse': {'o': '17', 'u': '18'},
      });
      _draht(p, _f1, 'Z3.o');
      _draht(p, 'Z3.u', _spuleQ1);
      return p;
    }

    test('die Musterlösung hat alle Punkte', () {
      final b = kern.bericht(aufgabe, muster);
      expect(b['punkte'], b['hoechstpunkte']);
    });

    test('der Ablauf der Zeit ist ein Ereignis der Suche', () {
      final plan = mitK9();
      final b = kern.bericht(aufgabe, plan);
      expect(verletzt(b), contains('ausschalten'));
      expect(b['punkte'] as int, lessThanOrEqualTo(14));
      pruefeGegenbeispiel(kern, aufgabe, plan, b, 'ausschalten');
      final text = (zeile(b, 'ausschalten')['gegenbeispiel'] as List).join(' ');
      expect(text, contains('Die Zeit von K9 läuft ab'));
    });
  });

  group('Schalter und Taster, die die Aufgabe nicht nennt (2)', () {
    _Plan mitS9({String bmk = 'S9', String typ = 'schalter_s'}) {
      final p = kopie(muster);
      _teil(p, 'Z4', typ, bmk, 1000, 300, {
        'anschluesse': {'o': '13', 'u': '14'},
      });
      _draht(p, _f1, 'Z4.o');
      _draht(p, 'Z4.u', _spuleQ1);
      return p;
    }

    test('ein fremder Schalter vom Ausgang von F1 an die Spule ist Quelle', () {
      final plan = mitS9();
      final b = kern.bericht(aufgabe, plan);
      expect(verletzt(b), contains('ausschalten'));
      expect(b['punkte'] as int, lessThan(22));
      pruefeGegenbeispiel(kern, aufgabe, plan, b, 'ausschalten');
      final text = (zeile(b, 'ausschalten')['gegenbeispiel'] as List).join(' ');
      expect(text, contains('S9'));
    });

    test(
      'ein fremder Taster ohne Kennzeichen heißt nach Art und Strompfad',
      () {
        final plan = mitS9(bmk: '', typ: 'taster_s');
        final b = kern.bericht(aufgabe, plan);
        expect(verletzt(b), contains('ausschalten'));
        pruefeGegenbeispiel(kern, aufgabe, plan, b, 'ausschalten');
        final text = (zeile(b, 'ausschalten')['gegenbeispiel'] as List).join(
          ' ',
        );
        expect(text, matches(RegExp(r'Taster in Strompfad \d+')));
        final quellen = (b['quellen'] as List).cast<Map>();
        expect(quellen.last['fremd'], isTrue);
        expect(quellen.last['kennzeichen'], '');
        expect(quellen.last['bauteil'], 'Z4');
      },
    );

    test('Quellen der Aufgabe behalten ihre Nummern, fremde kommen danach', () {
      final b = kern.bericht(aufgabe, mitS9());
      final quellen = (b['quellen'] as List).cast<Map>();
      final namen = [for (final q in quellen) q['name']];
      expect(namen, ['S0', 'S1', 'F2', 'S9']);
      expect(
        [for (final q in quellen) q['fremd']],
        [false, false, false, true],
      );
      expect(
        [for (final q in kern.quellen(aufgabe)) q['kennzeichen']],
        ['S0', 'S1', 'F2'],
      );
    });

    test('zwei Kontakte eines fremden Tasters sind eine Quelle', () {
      final p = mitS9(typ: 'taster_s');
      _teil(p, 'Z5', 'taster_oe', 'S9', 1100, 300, {
        'anschluesse': {'o': '11', 'u': '12'},
      });
      _draht(p, _f1, 'Z5.o');
      _draht(p, 'Z5.u', _spuleQ1);
      final b = kern.bericht(aufgabe, p);
      final fremde = (b['quellen'] as List).cast<Map>().where(
        (q) => q['fremd'] == true,
      );
      expect(fremde, hasLength(1));
    });

    /// Ein fremder Taster, dessen Kontakt nur an den Enden eines Drahts hängt,
    /// den sonst nichts berührt.
    void lose(_Plan p, int k) {
      _teil(p, 'T$k', 'taster_s', 'S${20 + k}', 1200 + 40 * k, 300, {
        'anschluesse': {'o': '13', 'u': '14'},
      });
    }

    test('Quellen ohne Wirkung auf ein Netz zählen nicht', () {
      final p = kopie(muster);
      for (var k = 0; k < 12; k++) {
        lose(p, k);
      }
      final b = kern.bericht(aufgabe, p);
      expect(b['gueltig'], isTrue);
      expect(b['punkte'], 25);
      expect((b['quellen'] as List), hasLength(3));
    });

    /// Jeder fremde Taster überbrückt seinen Teil einer Reihe aus L1 und N
    /// ohne Wirkung auf die Anforderungen: Er liegt als Parallelzweig zu sich.
    _Plan mitTastern(int anzahl) {
      final p = kopie(muster);
      for (var k = 0; k < anzahl; k++) {
        _teil(p, 'T$k', 'taster_s', 'S${20 + k}', 1200 + 40 * k, 300, {
          'anschluesse': {'o': '13', 'u': '14'},
        });
        _teil(p, 'U$k', 'leuchte', 'P${20 + k}', 1200 + 40 * k, 400);
        _draht(p, _f1, 'T$k.o');
        _draht(p, 'T$k.u', 'U$k.o');
        _draht(p, 'U$k.u', _n);
      }
      return p;
    }

    test('bis zur Obergrenze der Quellen wird geprüft', () {
      final b = kern.bericht(aufgabe, mitTastern(7));
      expect(b['gueltig'], isTrue, reason: '${b['fehler']}');
      expect((b['quellen'] as List), hasLength(10));
      expect(b['punkte'], b['hoechstpunkte']);
    });

    test('mit mehr Quellen als erlaubt ist der Plan nicht prüfbar', () {
      final b = kern.bericht(aufgabe, mitTastern(8));
      expect(b['gueltig'], isFalse);
      expect(b['punkte'], 0);
      final satz = (b['fehler'] as List).join(' ');
      expect(satz, contains('11'));
      expect(satz, contains('S20'));
      expect(satz, contains('weitere'));
      expect(satz, contains('entfernt'));
    });
  });

  group('Sätze der Gegenbeispiele (4)', () {
    Map<String, Object?> aufgabeAus(
      Map<String, String> betriebsmittel,
      String ausdruck,
    ) => {
      'titel': 'Test',
      'betriebsmittel': [
        for (final e in betriebsmittel.entries)
          {'kennzeichen': e.key, 'art': e.value},
      ],
      'anforderungen': [
        {'id': 'a', 'art': 'immer', 'ausdruck': ausdruck, 'punkte': 1},
      ],
    };

    List<String> gegenbeispiel(Map<String, Object?> b) =>
        (zeile(b, 'a')['gegenbeispiel'] as List).cast();

    test(
      'ein Schutzorgan, das die Aufgabe nicht nennt, löst aus und bleibt',
      () {
        final a = aufgabeAus({
          'S1': 'schalter',
          'S2': 'schalter',
        }, 'nicht (vorher(S1) und S2)');
        final plan = kurzschlussHinterSicherung().plan;
        final b = kern.bericht(a, plan);
        pruefeGegenbeispiel(kern, a, plan, b, 'a');
        final text = gegenbeispiel(b);
        expect(text.first, startsWith('Einschalten'));
        expect(text.join(' '), contains('F1 ausgelöst'));
        expect(text.last, 'S2 einschalten → F1 ist noch ausgelöst');
      },
    );

    test('gehaltene Taster sind erkennbar', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('T', 'taster_s', 'S1')
        ..bauteil('U', 'taster_s', 'S2')
        ..bauteil('P', 'leuchte', 'P1')
        ..kette(['L1', 'T.o'])
        ..kette(['L1', 'U.o'])
        ..kette(['T.u', 'P.o'])
        ..kette(['U.u', 'P.o'])
        ..kette(['P.u', 'N']);
      final a = aufgabeAus({
        'S1': 'taster',
        'S2': 'taster',
        'P1': 'leuchte',
      }, 'nicht (S1 und S2)');
      final b = kern.bericht(a, s.plan);
      pruefeGegenbeispiel(kern, a, s.plan, b, 'a');
      expect(gegenbeispiel(b), [
        'Einschalten → alles aus',
        'S1 drücken und halten → P1 leuchtet',
        'S2 drücken (S1 ist noch gedrückt) → nichts ändert sich',
      ]);
    });

    test('Schalter und Sensoren stehen beim Einschalten in ihren Worten, '
        'im Plural richtig', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('A', 'schalter_s', 'S1')
        ..bauteil('B', 'grenztaster_s', 'B1')
        ..bauteil('C', 'naeherung_s', 'B2')
        ..bauteil('P', 'leuchte', 'P1')
        ..kette(['L1', 'A.o'])
        ..kette(['A.u', 'B.o'])
        ..kette(['B.u', 'C.o'])
        ..kette(['C.u', 'P.o'])
        ..kette(['P.u', 'N']);
      final a = aufgabeAus({
        'S1': 'schalter',
        'B1': 'grenztaster',
        'B2': 'naeherungsschalter',
        'P1': 'leuchte',
      }, 'nicht P1');
      final b = kern.bericht(a, s.plan);
      pruefeGegenbeispiel(kern, a, s.plan, b, 'a');
      expect(gegenbeispiel(b), [
        'Einschalten (S1 ist eingeschaltet, B1 und B2 sind betätigt) '
            '→ P1 leuchtet',
      ]);
    });

    test(
      'ein Sensor wird betätigt und nicht mehr betätigt, nicht losgelassen',
      () {
        final s = PlanSkizze()
          ..alleSchienen()
          ..bauteil('B', 'grenztaster_s', 'B1')
          ..bauteil('P', 'leuchte', 'P1')
          ..kette(['L1', 'B.o'])
          ..kette(['B.u', 'P.o'])
          ..kette(['P.u', 'N']);
        final a = aufgabeAus({
          'B1': 'grenztaster',
          'P1': 'leuchte',
        }, 'nicht (vorher(P1) und nicht P1)');
        final b = kern.bericht(a, s.plan);
        pruefeGegenbeispiel(kern, a, s.plan, b, 'a');
        expect(gegenbeispiel(b), [
          'Einschalten (B1 ist betätigt) → P1 leuchtet',
          'B1 nicht mehr betätigen → P1 erlischt',
        ]);
      },
    );

    test('ein Taster, der wieder losgelassen wird, wird nicht gehalten', () {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('T', 'taster_s', 'S1')
        ..bauteil('P', 'leuchte', 'P1')
        ..kette(['L1', 'T.o'])
        ..kette(['T.u', 'P.o'])
        ..kette(['P.u', 'N']);
      final a = aufgabeAus({
        'S1': 'taster',
        'P1': 'leuchte',
      }, 'nicht (vorher(P1) und nicht P1)');
      final b = kern.bericht(a, s.plan);
      pruefeGegenbeispiel(kern, a, s.plan, b, 'a');
      expect(gegenbeispiel(b), [
        'Einschalten → alles aus',
        'S1 drücken → P1 leuchtet',
        'S1 loslassen → P1 erlischt',
      ]);
    });

    test('ein Ausdruck, der für den Plan fest steht, bekommt einen Satz', () {
      final aufgabe = beispielAufgabe('selbsthaltung');
      final plan = beispielLoesung('selbsthaltung', 'aus-als-schliesser');
      final b = kern.bericht(aufgabe, plan);
      final z = zeile(b, 'aus_oeffner');
      expect(z['erfuellt'], isFalse);
      expect(z['gegenbeispiel'], ['S0 ist im Plan als Schließer gezeichnet.']);
      expect(z.containsKey('start'), isFalse);
      expect(z.containsKey('ablauf'), isFalse);
      // Ein Ausdruck, der auch Verhalten liest, behält seinen Ablauf.
      expect(zeile(b, 'ausschalten').containsKey('ablauf'), isTrue);
    });
  });

  group('Sätze der Rückmeldung (7)', () {
    final aufgabe = beispielAufgabe('selbsthaltung');
    String text(String loesung) {
      final ziel = kopie(aufgabe)..['anzeige'] = {'feedback': true};
      final plan = beispielLoesung('selbsthaltung', loesung);
      final b = kern.bericht(ziel, plan);
      final r = kern.rufe('PlanPruef.auswertungText', [
        ziel,
        b,
        kern.rufe('PlanPruef.fingerabdruck', [plan]),
        1,
        2,
      ]) as String;
      return r.split(';').skip(2).join(';');
    }

    test('ein fehlendes Betriebsmittel nennt seine Art', () {
      expect(
        text('beschriftung-falsch'),
        contains('Im Plan fehlt: Leuchte P1 (so nennt es die Aufgabe).'),
      );
    });

    test('ein Kontakt ohne Hauptsymbol nennt Kennzeichen und Art', () {
      expect(
        text('beschriftung-falsch'),
        contains('Q3, Schließer: Im Plan gibt es kein Betriebsmittel Q3'),
      );
    });

    test('die Absicherung steht unter eigener Überschrift', () {
      final t = text('ohne-sicherung');
      expect(t, contains('Absicherung: Q1, Spule ist nicht abgesichert'));
      expect(
        t,
        contains(
          'Zwischen L1 und Q1 liegt kein Schutz gegen Kurzschluss (Sicherung, Leitungsschutzschalter oder Motorschutzschalter).',
        ),
      );
      expect(t, isNot(contains('Formfehler')));
    });

    test('eine doppelte Ordnungsziffer nennt ein Beispiel, das passt', () {
      final t = text('beschriftung-falsch');
      expect(
        t,
        contains('Die Ordnungsziffer 1 trägt an Q1 schon ein anderer Kontakt.'),
      );
      expect(t, contains('(zum Beispiel '));
    });

    test('ein schwingender Plan sagt es einmal, mit 0 Punkten', () {
      final t = text('flattert');
      expect(t, startsWith('Die Schaltung schwingt, es gibt 0 Punkte: '));
      expect(t, isNot(contains('Keine Bewertung möglich')));
    });

    test('eine nicht angerechnete Zeile sagt, was sie braucht', () {
      final ziel = kopie(aufgabe);
      final b = kern.bericht(
        ziel,
        beispielLoesung('selbsthaltung', 'schuetz-dauernd-erregt'),
      );
      final offen = (b['ergebnisse'] as List).cast<Map>().where(
        (r) => r['nicht_angerechnet'] == true,
      );
      expect(offen, isNotEmpty);
      for (final r in offen) {
        expect(r['grund'], startsWith('Zählt erst, wenn '));
      }
    });
  });

  group('spannung(M)', () {
    _Plan motor(String typ, List<(String, String)> drahte) {
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('M', typ, 'M1');
      for (final (a, b) in drahte) {
        s.draht(a, b);
      }
      return s.plan;
    }

    final aufg3 = {
      'titel': 'Spannung',
      'betriebsmittel': [
        {'kennzeichen': 'M1', 'art': 'motor3'},
      ],
      'anforderungen': [
        {
          'id': 'liegt',
          'art': 'erreichbar',
          'ausdruck': 'spannung(M1)',
          'punkte': 1,
        },
        {
          'id': 'ohne_lauf',
          'art': 'erreichbar',
          'ausdruck': 'spannung(M1) und nicht M1',
          'punkte': 1,
        },
      ],
    };
    final aufg6 = {
      ...aufg3,
      'betriebsmittel': [
        {'kennzeichen': 'M1', 'art': 'motor6'},
      ],
    };

    Map<String, bool> erfuellt(Map<String, Object?> a, _Plan p) {
      final b = kern.bericht(a, p);
      return {
        for (final z in (b['ergebnisse'] as List).cast<Map>())
          z['id'] as String: z['erfuellt'] == true,
      };
    }

    test('an einem Pol allein liegt Spannung, der Motor läuft nicht', () {
      final e = erfuellt(aufg3, motor('motor3', [('L1', 'M.u1')]));
      expect(e['liegt'], isTrue);
      expect(e['ohne_lauf'], isTrue);
    });

    test('an zwei Polen liegt Spannung, der Motor läuft nicht', () {
      final e = erfuellt(
        aufg3,
        motor('motor3', [('L1', 'M.u1'), ('L2', 'M.v1')]),
      );
      expect(e['liegt'], isTrue);
      expect(e['ohne_lauf'], isTrue);
    });

    test('an allen Polen läuft der Motor und es liegt Spannung', () {
      final e = erfuellt(
        aufg3,
        motor('motor3', [('L1', 'M.u1'), ('L2', 'M.v1'), ('L3', 'M.w1')]),
      );
      expect(e['liegt'], isTrue);
      expect(e['ohne_lauf'], isFalse);
    });

    test('an N allein oder an PE liegt keine Spannung', () {
      expect(
        erfuellt(aufg3, motor('motor3', [('N', 'M.u1')]))['liegt'],
        isFalse,
      );
      expect(
        erfuellt(aufg3, motor('motor3', [('PE', 'M.u1')]))['liegt'],
        isFalse,
      );
      expect(erfuellt(aufg3, motor('motor3', []))['liegt'], isFalse);
    });

    test('bei sechs Klemmen zählt jede Klemme der Wicklungen', () {
      for (final klemme in ['u1', 'v1', 'w1', 'u2', 'v2', 'w2']) {
        final e = erfuellt(aufg6, motor('motor6', [('L3', 'M.$klemme')]));
        expect(e['liegt'], isTrue, reason: klemme);
        expect(e['ohne_lauf'], isTrue, reason: klemme);
      }
      expect(
        erfuellt(aufg6, motor('motor6', [('N', 'M.u2')]))['liegt'],
        isFalse,
      );
    });

    test('ein Motor, den der Plan nicht hat, hat keine Spannung', () {
      final e = erfuellt(aufg3, PlanSkizze().plan);
      expect(e['liegt'], isFalse);
    });

    test('nur Motoren haben spannung', () {
      final a = {
        ...aufg3,
        'betriebsmittel': [
          {'kennzeichen': 'M1', 'art': 'motor3'},
          {'kennzeichen': 'S1', 'art': 'taster'},
        ],
      };
      expect(kern.bericht(a, PlanSkizze().plan)['ergebnisse'], isA<List>());
      final falsch = {
        ...a,
        'anforderungen': [
          {'id': 'x', 'art': 'erreichbar', 'ausdruck': 'spannung(S1)'},
        ],
      };
      expect(kern.pruefeAufgabe(falsch), isNotEmpty);
    });

    test('ein überbrückter Pol am Hauptschütz bleibt nicht unbemerkt', () {
      final a = kopie(aufgabe);
      (a['anforderungen'] as List).add({
        'id': 'spannungsfrei',
        'art': 'immer',
        'ausdruck': 'nicht Q1 -> nicht spannung(M1)',
        'punkte': 1,
        'setzt_voraus': ['laeuft'],
      });
      final gut = kern.bericht(a, muster);
      expect(zeile(gut, 'spannungsfrei')['erreicht'], 1);
      final plan = kopie(muster);
      _draht(plan, 'B6.o1', 'B6.u1');
      final b = kern.bericht(a, plan);
      expect(verletzt(b), contains('spannungsfrei'));
      pruefeGegenbeispiel(kern, a, plan, b, 'spannungsfrei');
    });
  });

  group('Fingerabdruck der Prüfform (5)', () {
    List<int> abdruck(Object? plan) {
      final r = kern.rufe('PlanPruef.fingerabdruck', [plan]);
      expect(r, isA<List>(), reason: '$r');
      return [for (final z in r as List) z as int];
    }

    late List<int> grund;
    setUpAll(() => grund = abdruck(muster));

    Map<String, Object?> bauteil(_Plan p, String id) =>
        ((p['bauteile'] as List).cast<Map>().singleWhere((b) => b['id'] == id))
            .cast();

    void unterschied(String name, void Function(_Plan) tu) {
      test(name, () {
        final p = kopie(muster);
        tu(p);
        expect(abdruck(p), isNot(grund));
      });
    }

    test('die Version ist 2', () {
      expect(grund.first, 2);
    });

    unterschied('text ist keine Zeichenkette', (p) {
      bauteil(p, 'B14')['text'] = 5;
    });
    unterschied('text ist null', (p) {
      bauteil(p, 'B14')['text'] = null;
    });
    unterschied('lage ist kein Objekt', (p) {
      bauteil(p, 'B14')['lage'] = 'x';
    });
    unterschied('lage ist null', (p) {
      bauteil(p, 'B14')['lage'] = null;
    });
    unterschied('zeit ist null an einer gewöhnlichen Spule', (p) {
      bauteil(p, 'B14')['zeit'] = null;
    });
    unterschied('zeit ist eine Zahl an einer gewöhnlichen Spule', (p) {
      bauteil(p, 'B14')['zeit'] = 3;
    });
    unterschied('ein Textbauteil mit doppelter Kennung', (p) {
      (p['bauteile'] as List).add({
        'id': 'B14',
        'typ': 'text',
        'x': 0,
        'y': 0,
        'text': 'hallo',
      });
    });
    unterschied('ein Textbauteil neben dem Raster', (p) {
      (p['bauteile'] as List).add({
        'id': 'T1',
        'typ': 'text',
        'x': 3,
        'y': 0,
        'text': 'hallo',
      });
    });
    unterschied('ein Textbauteil mit unzulässiger Kennung', (p) {
      (p['bauteile'] as List).add({'id': 'T 1', 'typ': 'text', 'x': 0, 'y': 0});
    });
    unterschied('ein Textbauteil mit zeit', (p) {
      (p['bauteile'] as List).add({
        'id': 'T2',
        'typ': 'text',
        'x': 0,
        'y': 0,
        'zeit': 3,
      });
    });

    test('Gültigkeit und Fingerabdruck gehen zusammen', () {
      // Jede der Änderungen oben macht den Plan ungültig; ein Textbauteil mit
      // Kennung und Lage im Raster ändert den Fingerabdruck, ohne ihn
      // ungültig zu machen, denn die Kennung gehört zur Prüfform.
      final p = kopie(muster);
      (p['bauteile'] as List).add({
        'id': 'T9',
        'typ': 'text',
        'x': 500,
        'y': 60,
        'text': 'Rechtslauf',
      });
      expect(kern.fehler(p), isEmpty);
      expect(abdruck(p), isNot(grund));
    });

    test(
      'der Inhalt freier Texte und die Lage der Beschriftung zählen nicht',
      () {
        final p = kopie(muster);
        for (final b in (p['bauteile'] as List).cast<Map>()) {
          b['lage'] = {
            'bmk': [7, -3],
          };
          if (b['text'] is String) b['text'] = 'anderer Text';
          b['fest'] = true;
        }
        expect(abdruck(p), grund);
        (p['bauteile'] as List).add({
          'id': 'T9',
          'typ': 'text',
          'x': 500,
          'y': 60,
          'text': 'a',
        });
        final mit = abdruck(p);
        (p['bauteile'] as List).last['text'] = 'ganz anders';
        expect(abdruck(p), mit);
      },
    );
  });
}
