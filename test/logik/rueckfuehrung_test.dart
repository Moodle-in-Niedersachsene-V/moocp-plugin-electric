// Merker und Rückführungsregel (ADR 0010): Jede Schleife führt über einen Q-
// oder M-Baustein, sonst ist die Schaltung ungültig. Geprüft am JS-Kern in
// QuickJS (Übersetzen, Zahlenliste, Suche nach dem Einzelfehler,
// Teillösungen) und am Modell des Editors ohne Oberfläche. Den Vergleich mit
// dem Maxima-Kern macht `kern_vergleich_test.dart` (Rückführungsregel).
import 'dart:convert';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:test/test.dart';

import '../support/kern_zugriff.dart';
import '../support/steinmuehle.dart';
import '../support/steinmuehle_pruefbeispiel.dart';

typedef _Json = Map<String, Object?>;

_Json _b(
  String id,
  String typ,
  List<String?> ein, {
  List<int>? negEin,
  bool negAus = false,
}) => {
  'id': id,
  'typ': typ,
  'ein': ein,
  'neg_ein': ?negEin,
  if (negAus) 'neg_aus': true,
};

/// Selbsthaltung: S1 startet, S2 (Öffner, betätigt = Stopp) hält an.
final _Json _aufgabe = {
  'titel': 'Selbsthaltung',
  'eingaenge': [
    {'id': 'I1', 'name': 'S1', 'art': 'taster_schliesser'},
    {'id': 'I2', 'name': 'S2', 'art': 'taster_oeffner'},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'K1'},
  ],
  'anforderungen': [
    {'id': 'laeuft', 'art': 'erreichbar', 'ausdruck': 'K1', 'punkte': 1},
    {
      'id': 'start',
      'art': 'immer',
      'ausdruck': 'steigt(K1) -> S1',
      'punkte': 1,
    },
    {
      'id': 'halt',
      'art': 'immer',
      'ausdruck': 'vorher(K1) und nicht S2 -> K1',
      'punkte': 1,
    },
    {'id': 'stopp', 'art': 'immer', 'ausdruck': 'S2 -> nicht K1', 'punkte': 1},
  ],
};

/// ODER und UND mit Rückführung; [ueber] liegt zwischen UND und ODER (null:
/// direkt, also ungültig).
_Json _selbsthaltung(String? ueber) => {
  'bloecke': [
    _b('B001', 'OR', ['I1', ueber ?? 'B002']),
    _b('B002', 'AND', ['B001', 'I2']),
    if (ueber == 'M1') _b('M1', 'M', ['B002']),
    _b('Q1', 'Q', ['B002']),
  ],
};

void main() {
  late KernZugriff kern;

  setUpAll(() async {
    kern = await KernZugriff.laden();
    kern.ladeAufgabe('s', _aufgabe);
  });
  tearDownAll(() => kern.freigeben());

  /// Ausgang Q1 nach dem Einschalten und nach den Schritten (Eingänge ab 1).
  List<Object?> folge(_Json schaltung, List<int> schritte) => kern.rufe(
    '((a, s, x) => { const n = LogoSim.uebersetze(a, s); let z = LogoSim.einschalten(n, []);'
    ' const aus = [z.aus[0]]; for (const i of x) { z = LogoSim.schritt(n, z, i); aus.push(z.aus[0]); } return aus; })',
    [_aufgabe, schaltung, schritte],
  ) as List<Object?>;

  group('Merker', () {
    test('reicht sein Signal durch, auch negiert, und offen liefert er 0', () {
      _Json mit(_Json m) => {
        'bloecke': [
          m,
          _b('Q1', 'Q', ['M1']),
        ],
      };
      expect(folge(mit(_b('M1', 'M', ['I1'])), [1, 1]), [0, 1, 0]);
      expect(folge(mit(_b('M1', 'M', ['I1'], negEin: [1])), [1, 1]), [1, 0, 1]);
      expect(folge(mit(_b('M1', 'M', ['I1'], negAus: true)), [1, 1]), [
        1,
        0,
        1,
      ]);
      expect(folge(mit(_b('M1', 'M', [null])), [1]), [0, 0]);
    });

    test('ist in der Zahlenliste Typ 9 und nie ein Ausgang der Aufgabe', () {
      final antwort = kern.antwortListe('s', _selbsthaltung('M1'));
      expect(
        jsonEncode(antwort),
        '[[[3,-1,3,0,0,0],[1,1,-2,0,0,0],[9,2,0],[8,2,0]],[4]]',
      );
    });

    test(
      'heißt M1 bis M7, nicht wie ein Eingang oder Ausgang, und nur einmal',
      () {
        List<String> fehler(List<_Json> bloecke) =>
            kern.uebersetze('s', {'bloecke': bloecke}).fehler;
        expect(
          fehler([
            _b('M8', 'M', ['I1']),
          ]),
          ['M8: Ein Merker heißt M1 bis M7.'],
        );
        expect(
          fehler([
            _b('Q1', 'M', ['I1']),
          ]),
          contains(startsWith('Q1')),
        );
        expect(
          fehler([
            _b('I1', 'M', ['I1']),
          ]),
          contains(startsWith('Bezeichnung I1')),
        );
        expect(
          fehler([
            _b('M1', 'M', ['I1']),
            _b('M1', 'M', ['I2']),
          ]),
          contains('Bezeichnung M1 kommt doppelt vor.'),
        );
      },
    );
  });

  group('Rückführungsregel', () {
    test(
      'eine Schleife ohne Q oder M ist ungültig und nennt die Bausteine',
      () {
        expect(kern.uebersetze('s', _selbsthaltung(null)).fehler, [
          'Rückführung über B001, B002: Eine Rückführung braucht einen Merker (M) oder Ausgang (Q) dazwischen.',
        ]);
        expect(
          kern.uebersetze('s', {
            'bloecke': [
              _b('B001', 'OR', ['I1', 'B001']),
              _b('Q1', 'Q', ['B001']),
            ],
          }).fehler,
          [
            'B001 liest seinen eigenen Ausgang: Eine Rückführung braucht einen Merker (M) oder Ausgang (Q) dazwischen.',
          ],
        );
        // Ein RS-Flipflop, das über ein Gatter sich selbst zurücksetzt.
        expect(
          kern.uebersetze('s', {
            'bloecke': [
              _b('B001', 'RS', ['I1', 'B002']),
              _b('B002', 'AND', ['B001', 'I2']),
              _b('Q1', 'Q', ['B001']),
            ],
          }).fehler,
          [contains('Rückführung über B001, B002')],
        );
      },
    );

    test('die Zahlenliste einer solchen Schleife bewertet der Kern nicht', () {
      expect(
        kern.bewerteListe('s', [
          [
            [3, -1, 2, 0, 0, 0],
            [1, 1, -2, 0, 0, 0],
            [8, 1, 0],
          ],
          [3],
        ]),
        false,
      );
    });

    test('dieselbe Schaltung mit Merker oder Ausgang dazwischen ist gültig und verhält sich gleich', () {
      for (final ueber in ['M1', 'Q1']) {
        final s = _selbsthaltung(ueber);
        expect(kern.uebersetze('s', s).fehler, isEmpty, reason: ueber);
        expect(kern.bericht('s', s)['punkte'], 4, reason: ueber);
        expect(folge(s, [1, 1, 2, 2]), [0, 1, 1, 0, 0], reason: ueber);
      }
      final rs = {
        'bloecke': [
          _b('B001', 'RS', ['I1', 'I2'], negEin: [2]),
          _b('Q1', 'Q', ['B001']),
        ],
      };
      expect(
        kern.rufe('LogoPruef.vergleiche', [_aufgabe, rs, _selbsthaltung('M1')]),
        containsPair('gleich', true),
      );
    });

    test(
      'ein Merker in einer Schleife lässt eine schwingende Schaltung schwingen',
      () {
        final s = {
          'bloecke': [
            _b('B001', 'NOT', ['M1']),
            _b('M1', 'M', ['B001']),
            _b('Q1', 'Q', ['B001']),
          ],
        };
        final b = kern.bericht('s', s);
        expect(b['gueltig'], isTrue);
        expect(b['schwingt'], isTrue);
      },
    );
  });

  group('Suche und Teillösungen', () {
    test('keine zulässige Änderung schließt eine Schleife ohne Q oder M; Merker sind Quelle beim Umverbinden', () {
      final antwort = kern.antwortListe('s', _selbsthaltung('M1'));
      var abgelehnt = 0, anMerker = 0;
      for (final h in kern.hinweise('s', antwort)) {
        final neu = kern.anwenden('s', antwort, h);
        if (neu == null) {
          if (h[0] == 3 && h[3] > 0) abgelehnt++;
          continue;
        }
        expect(kern.bewerteListe('s', neu), isNot(false), reason: '$h');
        if (h[0] == 3 && h[3] == 3) anMerker++;
        // Der Merker wird beim Typtausch nicht angefasst.
        expect(h[0] == 2 && h[1] == 3, isFalse);
      }
      expect(abgelehnt, greaterThan(0));
      expect(anMerker, greaterThan(0));
    });

    test('Steinmühle: keine Teillösung verletzt die Regel', () {
      final pruef = {
        ...pruefbeispielAufgabe,
        'musterloesung': pruefbeispielMuster,
      };
      for (final (name, a) in [
        ('Steinmühle', steinmuehleAufgabe),
        ('Prüfbeispiel', pruef),
      ]) {
        kern.ladeAufgabe(name, a);
        final teile = kern.rufe('LogoPruef.teilloesungen', [a]) as List;
        expect(teile, isNotEmpty);
        for (final p in teile.cast<Map>()) {
          final s = (p['schaltung'] as Map).cast<String, Object?>();
          expect(
            kern.uebersetze(name, s).fehler,
            isEmpty,
            reason: '$name: ${p['beschreibung']}',
          );
        }
      }
    });
  });

  group('Editor', () {
    late JsEngine engine;

    setUpAll(() async {
      final quellen = await StackQuellen.ausWebOrdner();
      engine = JsEngine();
      final r = engine.auswerten(
        '${quellen.logoSim}\n${quellen.editor}\n;typeof LogoEditor',
      );
      expect(r.istFehler, isFalse, reason: r.text);
    });
    tearDownAll(() => engine.freigeben());

    /// Wertet [rumpf] aus; `M` ist ein neues Modell der Aufgabe.
    String js(String rumpf) {
      final r = engine.auswerten(
        '(function(){ var M = LogoEditor._modell.neu(${jsonEncode(_aufgabe)}); $rumpf })()',
      );
      expect(r.istFehler, isFalse, reason: r.text);
      return r.text;
    }

    test('Merker bekommen die kleinste freie Nummer M1 bis M7, danach geht keiner mehr', () {
      final r = js(
        '''
        for (var i = 0; i < 7; i++) M.legeAn('M', 100, 30 + i * 60);
        var voll = [M.freierMerker(), M.legeAn('M', 300, 30)];
        M.loesche('M3');
        return JSON.stringify([M.bloecke.map(function (b) { return b.id; }).join(','), voll, M.legeAn('M', 300, 30)]);''',
      );
      expect(r, '["M1,M2,M4,M5,M6,M7",[null,null],"M3"]');
    });

    test('die Nummer eines Merkers wählt man wie bei Ausgängen unter den freien; Leitungen folgen', () {
      final r = js(
        '''
        var m = M.legeAn('M', 100, 30); M.legeAn('M', 100, 120);
        var b = M.legeAn('AND', 200, 30);
        M.verbinde(m, b, 0);
        var frei = M.freieNummern(m);
        var neu = M.aendereEigenschaften(m, { nummer: 'M5' });
        var belegt = M.aendereEigenschaften(neu, { nummer: 'M2' });
        return JSON.stringify([frei.join(','), neu, belegt, M.knoten(b).ein[0], M.rueckgaengig(), M.knoten(b).ein[0]]);''',
      );
      expect(r, '["M1,M3,M4,M5,M6,M7","M5",null,"M5",true,"M1"]');
    });

    test('Verbinden und Umhängen lehnen eine Schleife ohne Merker ab; über einen Merker geht es', () {
      final r = js(
        '''
        var e = M.legeAn('I', 30, 30);
        var oder = M.legeAn('OR', 150, 30);
        var und = M.legeAn('AND', 250, 30);
        M.verbinde(e, oder, 0);
        M.verbinde(oder, und, 0);
        var selbst = [M.schleifeOhneMerker(oder, { ziel: oder, pin: 2 }), M.verbinde(oder, oder, 2)];
        var zwei = [M.schleifeOhneMerker(und, { ziel: oder, pin: 1 }), M.verbinde(und, oder, 1)];
        var m = M.legeAn('M', 350, 30);
        var ueber = [M.verbinde(und, m, 0), M.verbinde(m, oder, 1)];
        // Umhängen: das Leitungsende von M1 an ODER Pin 2 auf ODER Pin 3 ist erlaubt,
        // das von UND (Pin 1 von M1) direkt auf ODER Pin 4 nicht.
        var umhaengen = [M.haengeUm({ ziel: oder, pin: 1 }, { ziel: oder, pin: 2 }), M.haengeUm({ ziel: m, pin: 0 }, { ziel: oder, pin: 3 })];
        return JSON.stringify([selbst, zwei, ueber, umhaengen, M.knoten(oder).ein]);''',
      );
      expect(
        r,
        '[[["B001"],false],[["B001","B002"],false],[true,true],[true,false],'
        '["E1",null,"M1",null]]',
      );
    });

    test('Laden lehnt eine Schaltung mit einer solchen Schleife ab; die Fläche bleibt, wie sie war', () {
      final r = js(
        '''
        var e = M.legeAn('I', 30, 30);
        var vor = JSON.stringify(M.schaltung());
        var s = ${jsonEncode(_selbsthaltung(null))};
        return JSON.stringify([M.ladeFehler(s), M.lade(s), JSON.stringify(M.schaltung()) === vor, M.zaehler,
          M.ladeFehler(${jsonEncode(_selbsthaltung('M1'))}), M.lade(${jsonEncode(_selbsthaltung('M1'))})]);''',
      );
      final werte = jsonDecode(r) as List;
      expect(werte[0], contains('Eine Rückführung braucht einen Merker'));
      expect(werte.sublist(1), [false, true, 0, null, true]);
    });
  });
}
