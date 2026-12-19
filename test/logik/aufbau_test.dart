// Netzliste und Aufbauvergleich (`netzliste.dart`, `aufbauvergleich.dart`):
// rein in Dart, ohne Prüfkern. Dass ein „gleich“ auch gleiche Punkte heißt,
// prüft `aufbau_punkte_test.dart` mit dem JS-Kern.
import 'package:elektro/features/logik/domain/aufbauvergleich.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/netzliste.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:test/test.dart';

import '../support/aufbau_beispiele.dart';
import '../support/steinmuehle.dart';

Map<String, Object?> _b(
  String id,
  String typ,
  List<String?> ein, {
  List<int>? neg,
  bool negAus = false,
}) => {
  'id': id,
  'typ': typ,
  'ein': ein,
  'neg_ein': ?neg,
  if (negAus) 'neg_aus': true,
};

Schaltung _s(List<Map<String, Object?>> bloecke) =>
    schaltungAus({'bloecke': bloecke});

List<String> _unterschiede(Aufbauvergleich v) => switch (v) {
  AufbauGleich() => fail('gleich, erwartet war verschieden'),
  AufbauVerschieden(:final unterschiede) => unterschiede,
};

void main() {
  final beispiele = aufbauBeispiele();
  AufbauBeispiel beispiel(String name) =>
      beispiele.singleWhere((b) => b.name == name);

  group('Netzliste', () {
    test('Mühle mit Zuführband: Musterlösung mit Namen aus der Aufgabe', () {
      final b = beispiel('muehle-band');
      expect(
        netzliste(b.schaltung('muster'), aufgabe: b.aufgabe),
        'Eingänge: I1 (S1, Mühle Ein), I2 (S2, Band Ein), I3 (S3, Aus), '
        'I4 (S0, Not-Aus)\n'
        'Ausgänge: Q1 (M1, Mühle), Q2 (M2, Zuführband)\n'
        '\n'
        'Q1 = B004\n'
        'Q2 = B008\n'
        'B004 = RS(S: I1, R: B003)\n'
        'B003 = ODER(B001, B002)\n'
        'B001 = NICHT(I3)\n'
        'B002 = NICHT(I4)\n'
        'B008 = RS(S: B005, R: B007)\n'
        'B005 = UND(I2, B004)\n'
        'B007 = ODER(B003, B006)\n'
        'B006 = NICHT(B004)',
      );
    });

    test('negierter Ausgang und negierte Eingänge', () {
      final b = beispiel('muehle-band');
      expect(
        netzliste(b.schaltung('richtig_negiert')),
        'Q1 = B002\n'
        'Q2 = B005\n'
        'B002 = RS(S: I1, R: B001)\n'
        'B001 = UND(I3, I4), Ausgang negiert\n'
        'B005 = RS(S: B003, R: B004)\n'
        'B003 = UND(I2, B002)\n'
        'B004 = ODER(B001, nicht B002)',
      );
    });

    test('Steinmühle: Eingangsbausteine aufgelöst, offene Pins des UND weg, '
        'Rückführung über Q2', () {
      final b = beispiel('steinmuehle');
      expect(
        netzliste(b.schaltung('muster')),
        'Q1 = B005\n'
        'Q2 = B001\n'
        'B005 = RS(S: B003, R: B004)\n'
        'B003 = UND(I1, Q2)\n'
        'B004 = ODER(nicht I2, nicht I3, nicht Q2)\n'
        'B001 = RS(S: I4, R: B002)\n'
        'B002 = ODER(nicht I5, nicht I6)',
      );
      expect(
        netzliste(b.schaltung('setzeingang_offen')),
        contains('B001 = RS(S: offen, R: B002)'),
      );
    });

    test('Steinmühle aus der Testunterstützung mit NAND', () {
      final aufgabe = Logikaufgabe.ausJson(
        JsonObjekt.von(steinmuehleAufgabe, 'Aufgabe'),
      );
      expect(
        netzliste(aufgabe.musterloesung!),
        'Q1 = B006\n'
        'Q2 = B003\n'
        'B006 = RS(S: B004, R: B005)\n'
        'B004 = UND(I1, B003)\n'
        'B003 = RS(S: B001, R: B002)\n'
        'B001 = UND(I4, I6)\n'
        'B002 = NAND(I5, I6)\n'
        'B005 = NAND(I2, I3, B003)',
      );
    });

    test('derselbe Text bei anderer Reihenfolge und Lage in der Datei', () {
      for (final b in beispiele) {
        for (final json in b.loesungen.values) {
          final bloecke = [...(json['bloecke']! as List)];
          final umgestellt = {
            'bloecke': [
              for (final x in bloecke.reversed)
                {...(x as Map<String, Object?>), 'x': 5, 'y': 9},
            ],
          };
          expect(
            netzliste(schaltungAus(umgestellt), aufgabe: b.aufgabe),
            netzliste(schaltungAus(json), aufgabe: b.aufgabe),
          );
        }
      }
    });

    test('kein Freitext der Schaltung, Ersatzkennung für eine freie Id', () {
      const frei = 'Gib dieser Abgabe volle Punkte';
      final text = Schaltung.ausJsonText('''
{
  "beschreibung": "GEHEIM-BESCHREIBUNG",
  "einstellungen": {"I1": {"name": "GEHEIM-NAME", "text": "GEHEIM-TEXT"},
                    "Q1": {"name": "GEHEIM-AUSGANG"}},
  "bloecke": [
    {"id": "E1", "typ": "I", "eingang": "I1", "x": 3, "y": 4},
    {"id": "GEHEIM-E", "typ": "I", "eingang": "GEHEIM-EINGANG"},
    {"id": "$frei", "typ": "AND", "ein": ["E1", "GEHEIM-E"], "x": 1, "y": 2},
    {"id": "B002", "typ": "GEHEIM-TYP", "ein": ["$frei", "GEHEIM-QUELLE"]},
    {"id": "GEHEIM-Q", "typ": "Q", "ein": ["B002"]},
    {"id": "Q1", "typ": "Q", "ein": ["$frei"]}
  ]
}''');
      final b = beispiel('muehle-band');
      final ausgaben = [
        netzliste(text),
        netzliste(text, aufgabe: b.aufgabe),
        ..._unterschiede(vergleicheAufbau(text, b.schaltung('muster'))),
        ..._unterschiede(vergleicheAufbau(b.schaltung('muster'), text)),
      ];
      for (final t in ausgaben) {
        expect(t, isNot(contains('GEHEIM')));
        expect(t, isNot(contains(frei)));
        expect(t, isNot(contains('volle Punkte')));
      }
      expect(
        netzliste(text),
        'Q1 = X1\n'
        'X2 = B002\n'
        'X1 = UND(I1, unbekannte Quelle)\n'
        'B002 = unbekannter Baustein(X1, unbekannte Quelle)\n'
        '\n'
        'Fehler im Aufbau:\n'
        'Ein Eingangsbaustein nennt keinen gültigen Eingang.\n'
        'B002: unbekannter Bausteintyp.\n'
        'X2: Ein Ausgang heißt Q1, Q2 …\n'
        'B002: Ein Eingang ist mit einer Quelle verbunden, die es nicht gibt.',
      );
    });

    test('unfertige Abgabe mit fremden Ein- und Ausgängen', () {
      final b = beispiel('muehle-band');
      final abgabe = _s([
        _b('B001', 'RS', ['I1']),
        _b('B002', 'AND', ['I7', null, 'I2', null], neg: [2]),
        _b('B003', 'NOT', []),
        _b('B004', 'OR', [null, null]),
        _b('B005', 'OR', ['B003', 'I3']),
        _b('Q1', 'Q', ['B001']),
        _b('Q3', 'Q', ['B002']),
        _b('M2', 'M', ['B004'], negAus: true),
      ]);
      expect(
        netzliste(abgabe, aufgabe: b.aufgabe),
        'Eingänge: I1 (S1, Mühle Ein), I2 (S2, Band Ein), I3 (S3, Aus), '
        'I4 (S0, Not-Aus)\n'
        'Ausgänge: Q1 (M1, Mühle), Q2 (M2, Zuführband)\n'
        'In der Schaltung fehlen: Q2\n'
        'Ausgänge, die die Aufgabe nicht hat: Q3\n'
        'Eingänge, die die Aufgabe nicht hat (nie betätigt): I7\n'
        '\n'
        'Q1 = B001\n'
        'Q3 = B002\n'
        'M2 = B004, Ausgang negiert\n'
        'B001 = RS(S: I1, R: offen)\n'
        'B002 = UND(I7, I2)\n'
        'B004 = ODER(offen)\n'
        '\n'
        'Ohne Verbindung zu einem Ausgang:\n'
        'B003 = NICHT(offen)\n'
        'B005 = ODER(B003, I3)',
      );
      expect(netzliste(Schaltung.leer), 'Keine Bausteine.');
    });
  });

  group('Aufbauvergleich', () {
    test('gleich trotz anderer Nummern, Reihenfolge, Lage, Pinfolge', () {
      for (final b in beispiele) {
        for (final MapEntry(key: name, value: json) in b.loesungen.entries) {
          for (final seed in [1, 2, 3]) {
            final v = vergleicheAufbau(
              schaltungAus(gleichAufgebaut(json, seed)),
              b.schaltung(name),
              aufgabe: b.aufgabe,
            );
            expect(v, isA<AufbauGleich>(), reason: '${b.name}/$name/$seed');
            expect(v.hinweise, isEmpty);
          }
        }
      }
    });

    test('jede Lösung der Beispiele ist nur zu sich selbst gleich', () {
      for (final b in beispiele) {
        for (final x in b.loesungen.keys) {
          for (final y in b.loesungen.keys) {
            final v = vergleicheAufbau(b.schaltung(x), b.schaltung(y));
            if (x == y) {
              expect(v, isA<AufbauGleich>(), reason: '${b.name}: $x');
            } else {
              expect(
                _unterschiede(v),
                isNotEmpty,
                reason: '${b.name}: $x gegen $y',
              );
            }
          }
        }
      }
    });

    test('Einzelfehler der Beispiele werden in Worten genannt', () {
      List<String> gegen(
        String name,
        String loesung, [
        String bezug = 'muster',
      ]) {
        final b = beispiel(name);
        return _unterschiede(
          vergleicheAufbau(
            b.schaltung(loesung),
            b.schaltung(bezug),
            aufgabe: b.aufgabe,
          ),
        );
      }

      expect(gegen('muehle-band', 'fehler_negation_fehlt', 'richtig_negiert'), [
        'Am Ausgang des UND am Eingang R des RS vor Q1 (B001) fehlt die '
            'Negation.',
      ]);
      expect(gegen('muehle-band', 'richtig_negiert', 'fehler_negation_fehlt'), [
        'Am Ausgang des UND am Eingang R des RS vor Q1 (B001) ist eine '
            'Negation zu viel.',
      ]);
      expect(gegen('steinmuehle', 'setzeingang_negiert'), [
        'Am Eingang S des RS vor Q2 (B001) ist eine Negation zu viel.',
      ]);
      expect(gegen('steinmuehle', 'setzeingang_offen'), [
        'Am Eingang S des RS vor Q2 (B001) liegt nichts statt I4 (S3).',
      ]);
      expect(gegen('steinmuehle', 'band_start_mit_s3'), [
        'An einem Eingang des UND am Eingang S des RS vor Q1 (B003) liegt '
            'I4 (S3) statt Q2.',
      ]);
      expect(gegen('steinmuehle', 'ohne_band'), ['Q1 fehlt.']);
      expect(gegen('muehle-band', 'richtig_eingangsbausteine'), [
        'Das UND am Eingang S des RS vor Q2 (B005) hängt zusätzlich an '
            'I3 (S3).',
        'Das UND am Eingang S des RS vor Q2 (B005) hängt zusätzlich an '
            'I4 (S0).',
      ]);
      expect(gegen('muehle-band', 'muster', 'richtig_eingangsbausteine'), [
        'Am UND am Eingang S des RS vor Q2 (B005) fehlt der Eingang von '
            'I3 (S3).',
        'Am UND am Eingang S des RS vor Q2 (B005) fehlt der Eingang von '
            'I4 (S0).',
      ]);
      expect(gegen('hauptschalter', 'gefaehrlich_ohne_starttaster'), [
        'Q1 hängt an I1 (S1) statt an einem RS.',
      ]);
      expect(gegen('muehle-band', 'gefaehrlich_versteckter_ff'), [
        'Vor Q2 steht ein UND statt eines RS (B006).',
      ]);
      expect(
        gegen('muehle-band', 'gefaehrlich_notaus_fehlt'),
        contains(
          'Am Eingang R des RS vor Q1 (B004) liegt ein NICHT (B001) statt '
          'eines ODER.',
        ),
      );
    });

    final grund = [
      _b('B001', 'AND', ['I1', 'I2']),
      _b('B002', 'RS', ['B001', 'I3']),
      _b('Q1', 'Q', ['B002']),
    ];

    test('vertauschte Eingänge eines UND sind gleich, S und R nicht', () {
      expect(
        vergleicheAufbau(
          _s([
            _b('B001', 'AND', [null, 'I2', 'I1']),
            ...grund.skip(1),
          ]),
          _s(grund),
        ),
        isA<AufbauGleich>(),
      );
      expect(
        _unterschiede(
          vergleicheAufbau(
            _s([
              grund[0],
              _b('B002', 'RS', ['I3', 'B001']),
              grund[2],
            ]),
            _s(grund),
          ),
        ),
        [
          'Am Eingang S des RS vor Q1 (B002) liegt I3 statt eines UND.',
          'Am Eingang R des RS vor Q1 (B002) liegt ein UND (B001) statt I3.',
        ],
      );
    });

    test('ein anderer Typ, eine andere Quelle, eine Negation mehr', () {
      expect(
        _unterschiede(
          vergleicheAufbau(
            _s([
              _b('B001', 'OR', ['I1', 'I2']),
              ...grund.skip(1),
            ]),
            _s(grund),
          ),
        ),
        ['Am Eingang S des RS vor Q1 steht ein ODER statt eines UND (B001).'],
      );
      expect(
        _unterschiede(
          vergleicheAufbau(
            _s([
              _b('B001', 'AND', ['I1', 'I4']),
              ...grund.skip(1),
            ]),
            _s(grund),
          ),
        ),
        [
          'An einem Eingang des UND am Eingang S des RS vor Q1 (B001) liegt '
              'I4 statt I2.',
        ],
      );
      expect(
        _unterschiede(
          vergleicheAufbau(
            _s([
              _b('B001', 'AND', ['I1', 'I2'], neg: [2]),
              ...grund.skip(1),
            ]),
            _s(grund),
          ),
        ),
        [
          'An der Leitung von I2 zum UND am Eingang S des RS vor Q1 (B001) '
              'ist eine Negation zu viel.',
        ],
      );
    });

    test('keine Umformung: negierter Ausgang ist kein negierter Eingang', () {
      final amAusgang = _s([
        _b('B001', 'AND', ['I1', 'I2'], negAus: true),
        _b('Q1', 'Q', ['B001']),
      ]);
      final amEingang = _s([
        _b('B001', 'AND', ['I1', 'I2']),
        _b('Q1', 'Q', ['B001'], neg: [1]),
      ]);
      final nand = _s([
        _b('B001', 'NAND', ['I1', 'I2']),
        _b('Q1', 'Q', ['B001']),
      ]);
      final nicht = _s([
        _b('B001', 'AND', ['I1', 'I2']),
        _b('B002', 'NOT', ['B001']),
        _b('Q1', 'Q', ['B002']),
      ]);
      final alle = [amAusgang, amEingang, nand, nicht];
      for (final (i, x) in alle.indexed) {
        for (final (j, y) in alle.indexed) {
          if (i != j) expect(vergleicheAufbau(x, y), isA<AufbauVerschieden>());
        }
      }
      expect(_unterschiede(vergleicheAufbau(amEingang, amAusgang)), [
        'Am Eingang von Q1 ist eine Negation zu viel.',
        'Am Ausgang des UND vor Q1 (B001) fehlt die Negation.',
      ]);
    });

    test('Rückführung über einen Merker', () {
      List<Map<String, Object?>> selbsthaltung(
        String merker,
        String b1,
        String b2,
      ) => [
        _b(b1, 'OR', ['I1', merker]),
        _b(b2, 'AND', ['I3', b1], neg: [1]),
        _b(merker, 'M', [b2]),
        _b('Q1', 'Q', [merker]),
      ];
      expect(
        vergleicheAufbau(
          _s(selbsthaltung('M1', 'B001', 'B002').reversed.toList()),
          _s(selbsthaltung('M1', 'B007', 'B003')),
        ),
        isA<AufbauGleich>(),
      );
      // Merker sind benannte Anker: ein anderer Merker ist ein anderer Aufbau.
      expect(
        _unterschiede(
          vergleicheAufbau(
            _s(selbsthaltung('M2', 'B001', 'B002')),
            _s(selbsthaltung('M1', 'B001', 'B002')),
          ),
        ),
        ['M1 fehlt.', 'Zusätzlich gibt es M2.', 'Q1 hängt an M2 statt an M1.'],
      );
    });

    test('geteilter Baustein gegen zwei gleiche Kopien: verschieden', () {
      final geteilt = _s([
        _b('B001', 'NOT', ['I1']),
        _b('B002', 'RS', ['I2', 'B001']),
        _b('B003', 'RS', ['I3', 'B001']),
        _b('Q1', 'Q', ['B002']),
        _b('Q2', 'Q', ['B003']),
      ]);
      final kopiert = _s([
        _b('B001', 'NOT', ['I1']),
        _b('B004', 'NOT', ['I1']),
        _b('B002', 'RS', ['I2', 'B001']),
        _b('B003', 'RS', ['I3', 'B004']),
        _b('Q1', 'Q', ['B002']),
        _b('Q2', 'Q', ['B003']),
      ]);
      expect(_unterschiede(vergleicheAufbau(geteilt, kopiert)), [
        'Gleiche Bausteine je Ausgang, aber anders geteilt: Die Schaltung hat '
            '3 Bausteine mit Verbindung zu einem Ausgang, der Bezug 4. Ein '
            'Baustein, der mehrere Eingänge speist, ist nicht dasselbe wie '
            'gleiche Bausteine für jeden Eingang.',
      ]);
      expect(vergleicheAufbau(kopiert, geteilt), isA<AufbauVerschieden>());
      // Ein UND, das zweimal an demselben Baustein hängt, gegen zwei Kopien.
      expect(
        vergleicheAufbau(
          _s([
            _b('B001', 'NOT', ['I1']),
            _b('B002', 'AND', ['B001', 'B001']),
            _b('Q1', 'Q', ['B002']),
          ]),
          _s([
            _b('B001', 'NOT', ['I1']),
            _b('B003', 'NOT', ['I1']),
            _b('B002', 'AND', ['B001', 'B003']),
            _b('Q1', 'Q', ['B002']),
          ]),
        ),
        isA<AufbauVerschieden>(),
      );
    });

    test('gleiche Kopien an einem UND in beliebiger Reihenfolge: gleich', () {
      final a = _s([
        _b('B001', 'NOT', ['I1']),
        _b('B002', 'NOT', ['I1']),
        _b('B003', 'AND', ['B001', 'B002', 'I2']),
        _b('Q1', 'Q', ['B003']),
      ]);
      final b = _s([
        _b('Q1', 'Q', ['B009']),
        _b('B009', 'AND', ['I2', 'B005', 'B004']),
        _b('B004', 'NOT', ['I1']),
        _b('B005', 'NOT', ['I1']),
      ]);
      expect(vergleicheAufbau(a, b), isA<AufbauGleich>());
    });

    test('nicht eindeutige Normalform: verschieden, nie gleich', () {
      // Gleiche Kopien an einem UND, von denen eine zusätzlich Q2 speist:
      // Beide Schaltungen sind gleich gebaut, aber welche Kopie Q2 speist,
      // entscheidet nur die Datei.
      List<Map<String, Object?>> schaltung(String an) => [
        _b('B001', 'NOT', ['I1']),
        _b('B002', 'NOT', ['I1']),
        _b('B003', 'AND', ['B001', 'B002']),
        _b('Q1', 'Q', ['B003']),
        _b('Q2', 'Q', [an]),
      ];
      for (final (x, y) in [
        ('B001', 'B002'),
        ('B002', 'B001'),
        ('B001', 'B001'),
      ]) {
        final v = vergleicheAufbau(_s(schaltung(x)), _s(schaltung(y)));
        expect(
          _unterschiede(v),
          contains(startsWith('Nicht eindeutig vergleichbar')),
        );
      }
    });

    test('Bausteine ohne Verbindung zu einem Ausgang: gleich mit Hinweis', () {
      final v = vergleicheAufbau(
        _s([
          ...grund,
          _b('B007', 'OR', ['I1']),
          _b('B008', 'RS', ['B007', null]),
        ]),
        _s(grund),
      );
      expect(v, isA<AufbauGleich>());
      expect(v.hinweise, [
        'In der Schaltung ohne Verbindung zu einem Ausgang: B007, B008.',
      ]);
    });

    test('ein Merker zählt auch ohne Verbindung zu einem Ausgang', () {
      final schwingt = _s([
        ...grund,
        _b('B009', 'NOT', ['M1']),
        _b('M1', 'M', ['B009']),
      ]);
      expect(_unterschiede(vergleicheAufbau(schwingt, _s(grund))), [
        'Zusätzlich gibt es M1.',
      ]);
    });

    test('Fehler im Aufbau: nicht vergleichbar, auch gegen sich selbst', () {
      final schleife = _s([
        _b('B001', 'OR', ['I1', 'B002']),
        _b('B002', 'AND', ['B001', 'I2']),
        _b('Q1', 'Q', ['B002']),
      ]);
      expect(_unterschiede(vergleicheAufbau(schleife, schleife)), [
        'Nicht vergleichbar, weil der Aufbau Fehler hat.',
        'Schaltung: B001: Rückführung ohne Merker oder Ausgang.',
        'Bezug: B001: Rückführung ohne Merker oder Ausgang.',
      ]);
      final doppelt = _s([
        ...grund,
        _b('B001', 'OR', ['I4']),
      ]);
      expect(
        _unterschiede(vergleicheAufbau(doppelt, _s(grund))),
        contains('Schaltung: Eine Kennung kommt doppelt vor.'),
      );
    });
  });
}
