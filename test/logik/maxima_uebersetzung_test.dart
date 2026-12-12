import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/maxima.dart';

const _beispiele = 'test/logik/beispiele';
const _vergleich = 'test/logik/vergleich';

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

/// Aufgabe mit Eingängen E1 (Schließer, Name „Start“), E2 (Öffner), Ausgängen
/// A1 (Name „Motor“) und A2.
Logikaufgabe _aufgabe(List<Anforderung> anforderungen) => Logikaufgabe(
  eingaenge: const [
    Eingang(id: 'E1', name: 'Start', art: 'taster_schliesser'),
    Eingang(id: 'E2', art: 'taster_oeffner'),
  ],
  ausgaenge: const [
    Ausgang(id: 'A1', name: 'Motor'),
    Ausgang(id: 'A2'),
  ],
  anforderungen: anforderungen,
);

void main() {
  late JsPruefkern kern;
  late MaximaUebersetzung uebersetzung;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    uebersetzung = MaximaUebersetzung(kern);
  });
  tearDownAll(() => kern.freigeben());

  final beispiele =
      Directory(_beispiele)
          .listSync()
          .whereType<Directory>()
          .map((d) => p.basename(d.path))
          .toList()
        ..sort();

  for (final name in beispiele) {
    group(name, () {
      late Logikaufgabe aufgabe;
      final loesungen =
          Directory(p.join(_beispiele, name, 'loesungen'))
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('.json'))
              .map((f) => p.basenameWithoutExtension(f.path))
              .toList()
            ..sort();

      setUpAll(() {
        aufgabe = Logikaufgabe.ausJsonText(
          _lies(p.join(_beispiele, name, 'aufgabe.json')),
        );
      });

      test('Aufgabe trifft die Maxima-Vergleichsdaten', () {
        expect(
          '${uebersetzung.aufgabeZuMaxima(aufgabe)}\n',
          _lies(p.join(_vergleich, name, 'aufgabe.maxima.txt')),
        );
      });

      for (final loesung in loesungen) {
        test('$loesung: Antwort trifft die Maxima-Vergleichsdaten', () {
          final schaltung = Schaltung.ausJsonText(
            _lies(p.join(_beispiele, name, 'loesungen', '$loesung.json')),
          );
          expect(
            '${uebersetzung.antwortZuMaxima(aufgabe, schaltung)}\n',
            _lies(p.join(_vergleich, name, '$loesung.maxima.txt')),
          );
        });
      }
    });
  }

  group('Ausdrücke', () {
    String ausdruck(String text) {
      final aufgabe = _aufgabe([
        Anforderung(id: 'a', art: 'immer', ausdruck: text),
      ]);
      final daten = uebersetzung.aufgabeZuMaxima(aufgabe);
      final anfang = daten.indexOf('is(') + 3;
      return daten.substring(anfang, daten.indexOf(')), 0, [], []'));
    }

    test('Name und Alias, Eingang und Ausgang', () {
      expect(ausdruck('E1'), '(betN[1] = 1)');
      expect(ausdruck('Start'), '(betN[1] = 1)');
      expect(ausdruck('E2'), '(betN[2] = 1)');
      expect(ausdruck('A2'), '(ausN[2] = 1)');
      expect(ausdruck('Motor'), '(ausN[1] = 1)');
    });

    test('Konstanten', () {
      expect(ausdruck('wahr'), 'true');
      expect(ausdruck('1'), 'true');
      expect(ausdruck('falsch'), 'false');
      expect(ausdruck('0'), 'false');
    });

    test('vorher, steigt, fällt', () {
      expect(ausdruck('vorher(A1)'), '(ausV[1] = 1)');
      expect(ausdruck('steigt(A1)'), '(ausV[1] = 0 and ausN[1] = 1)');
      expect(ausdruck('fällt(E1)'), '(betV[1] = 1 and betN[1] = 0)');
      expect(ausdruck('faellt(E1)'), '(betV[1] = 1 and betN[1] = 0)');
    });

    test('nicht, und, oder, Folgerung', () {
      expect(ausdruck('nicht A1'), '(not (ausN[1] = 1))');
      expect(ausdruck('E1 und A1'), '((betN[1] = 1) and (ausN[1] = 1))');
      expect(ausdruck('E1 oder A1'), '((betN[1] = 1) or (ausN[1] = 1))');
      expect(ausdruck('E1 -> A1'), '((not (betN[1] = 1)) or (ausN[1] = 1))');
    });

    test('Vorrang: nicht vor und vor oder vor ->, Folgerung rechts', () {
      expect(
        ausdruck('E1 oder E2 und nicht A1'),
        '((betN[1] = 1) or ((betN[2] = 1) and (not (ausN[1] = 1))))',
      );
      expect(
        ausdruck('E1 -> E2 -> A1'),
        '((not (betN[1] = 1)) or '
        '((not (betN[2] = 1)) or (ausN[1] = 1)))',
      );
      expect(
        ausdruck('(E1 oder E2) und A1'),
        '(((betN[1] = 1) or (betN[2] = 1)) and (ausN[1] = 1))',
      );
    });

    test('ungültige Ausdrücke melden den Parser-Fehler', () {
      for (final (text, teil) in [
        ('E1 und', 'Unbekannter Name'),
        ('Z9', 'Unbekannter Name „Z9“'),
        ('(E1', '„)“ erwartet'),
        ('E1 E2', 'Überzähliges „E2“'),
        ('steigt E1', '„(“ erwartet'),
        ('und', 'Unbekannter Name'),
      ]) {
        expect(
          () => ausdruck(text),
          throwsA(
            isA<LogikFormatFehler>().having(
              (e) => e.meldung,
              'meldung',
              contains(teil),
            ),
          ),
          reason: text,
        );
      }
    });
  });

  group('Aufgabe', () {
    test('Punkte und Voraussetzungen', () {
      final aufgabe = _aufgabe(const [
        Anforderung(id: 'a', art: 'erreichbar', ausdruck: 'A1'),
        Anforderung(
          id: 'b',
          art: 'immer',
          ausdruck: 'A2',
          punkte: 3,
          setztVoraus: ['a'],
        ),
      ]);
      expect(
        uebersetzung.aufgabeZuMaxima(aufgabe),
        '[[0, 1], 2, [\n'
        '  [2, lambda([betV, ausV, betN, ausN], is((ausN[1] = 1))), 0, [], [], false],\n'
        '  [1, lambda([betV, ausV, betN, ausN], is((ausN[2] = 1))), 3, [1], [], false]]]',
      );
    });

    test(
      'betrifft: Eingänge als Nummern, nach Nummer geordnet, ohne Doppelte',
      () {
        final aufgabe = _aufgabe(const [
          Anforderung(
            id: 'a',
            art: 'immer',
            ausdruck: 'A1',
            punkte: 1,
            betrifft: ['E2', 'Start', 'E2'],
          ),
        ]);
        expect(
          uebersetzung.aufgabeZuMaxima(aufgabe),
          '[[0, 1], 2, [\n'
          '  [1, lambda([betV, ausV, betN, ausN], is((ausN[1] = 1))), 1, [], [1, 2], false]]]',
        );
      },
    );

    test(
      'Implikation: die Bedingung steht als sechster Eintrag, nur bei immer',
      () {
        final immer = uebersetzung.aufgabeZuMaxima(
          _aufgabe(const [
            Anforderung(id: 'a', art: 'immer', ausdruck: 'E1 und A1 -> A2'),
          ]),
        );
        expect(
          immer,
          contains(
            ', [], [], lambda([betV, ausV, betN, ausN], '
            'is(((betN[1] = 1) and (ausN[1] = 1))))]',
          ),
        );
        // Eine Implikation unterhalb der obersten Ebene gehört nicht dazu.
        final innen = uebersetzung.aufgabeZuMaxima(
          _aufgabe(const [
            Anforderung(id: 'a', art: 'immer', ausdruck: 'nicht (E1 -> A1)'),
          ]),
        );
        expect(innen, endsWith(', [], [], false]]]'));
        final erreichbar = uebersetzung.aufgabeZuMaxima(
          _aufgabe(const [
            Anforderung(id: 'a', art: 'erreichbar', ausdruck: 'E1 -> A1'),
          ]),
        );
        expect(erreichbar, endsWith(', [], [], false]]]'));
      },
    );

    test('betrifft nennt einen Ausgang oder etwas Unbekanntes', () {
      for (final name in ['A1', 'X9']) {
        final aufgabe = _aufgabe([
          Anforderung(id: 'a', art: 'immer', ausdruck: 'A1', betrifft: [name]),
        ]);
        expect(
          () => uebersetzung.aufgabeZuMaxima(aufgabe),
          throwsA(isA<LogikFormatFehler>()),
          reason: name,
        );
      }
    });

    test('Antwort mit Hinweis: die Korrektur ist der dritte Eintrag', () {
      final a = _aufgabe(const []);
      final ohne = uebersetzung.antwortZuMaxima(a, Schaltung.leer);
      final mit = uebersetzung.antwortZuMaxima(
        a,
        Schaltung.leer,
        hinweis: [1, 2, 0, 0],
      );
      expect(mit, '${ohne.substring(0, ohne.length - 1)},[1,2,0,0]]');
    });

    test('ohne Anforderungen', () {
      expect(
        uebersetzung.aufgabeZuMaxima(_aufgabe(const [])),
        '[[0, 1], 2, [\n  ]]',
      );
    });

    test('unbekannte Eingangsart, Anforderungsart, Voraussetzung', () {
      expect(
        () => uebersetzung.aufgabeZuMaxima(
          const Logikaufgabe(
            eingaenge: [Eingang(id: 'E1', art: 'wippe')],
            ausgaenge: [],
          ),
        ),
        throwsA(
          isA<LogikFormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            'Eingang E1: unbekannte Art wippe',
          ),
        ),
      );
      expect(
        () => uebersetzung.aufgabeZuMaxima(
          _aufgabe(const [Anforderung(id: 'a', art: 'nie', ausdruck: 'A1')]),
        ),
        throwsA(
          isA<LogikFormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            'Anforderung a: unbekannte Art nie',
          ),
        ),
      );
      expect(
        () => uebersetzung.aufgabeZuMaxima(
          _aufgabe(const [
            Anforderung(
              id: 'a',
              art: 'immer',
              ausdruck: 'A1',
              setztVoraus: ['x'],
            ),
          ]),
        ),
        throwsA(
          isA<LogikFormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            'Anforderung a: unbekannte Voraussetzung x',
          ),
        ),
      );
    });

    test('ungültige Schaltung ergibt LogikFormatFehler', () {
      const schaltung = Schaltung(
        bloecke: [
          Baustein(id: 'A1', typ: 'NAND', ein: ['gibtsnicht']),
        ],
      );
      expect(
        () => uebersetzung.antwortZuMaxima(_aufgabe(const []), schaltung),
        throwsA(
          isA<LogikFormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('Schaltung ungültig'),
          ),
        ),
      );
    });
  });

  test(
    'Maxima nimmt die Übersetzung an und bewertet wie der JS-Kern',
    tags: 'maxima',
    skip: maximaFehlt,
    () async {
      const name = 'hauptschalter';
      const loesung = 'richtig_selbsthaltung';
      final aufgabe = Logikaufgabe.ausJsonText(
        _lies(p.join(_beispiele, name, 'aufgabe.json')),
      );
      final schaltung = Schaltung.ausJsonText(
        _lies(p.join(_beispiele, name, 'loesungen', '$loesung.json')),
      );
      final ausgabe = await fuehreMaximaAus(
        'lk_a: ${uebersetzung.aufgabeZuMaxima(aufgabe)}\$\n'
        'printf(true, "ERG ~a~%", string(lk_bewerte(lk_a, '
        '${uebersetzung.antwortZuMaxima(aufgabe, schaltung)})))\$',
      );
      final zeile = ausgabe
          .split(RegExp(r'\r?\n'))
          .firstWhere((z) => z.startsWith('ERG '), orElse: () => ausgabe);
      final punkte = kern.bewerte(aufgabe, [schaltung]).single.punkte;
      expect(zeile, startsWith('ERG [$punkte,'));
    },
  );
}
