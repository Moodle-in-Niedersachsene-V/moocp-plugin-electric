import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:elektro/features/logik/domain/bewertung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/pruefkern.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiele = 'test/logik/beispiele';
const _vergleich = 'test/logik/vergleich';

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

final _json = const JsonEncoder.withIndent('  ');

void main() {
  late JsPruefkern kern;
  late Bewertung bewertung;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    bewertung = Bewertung(kern);
  });
  tearDownAll(() => kern.freigeben());

  final beispiele =
      Directory(_beispiele)
          .listSync()
          .whereType<Directory>()
          .map((d) => p.basename(d.path))
          .toList()
        ..sort();

  test('es gibt Beispiele und Vergleichsdaten', () {
    expect(beispiele, isNotEmpty);
  });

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

      test('pruefeAufgabe trifft die Vergleichsdaten', () {
        final meldungen = bewertung.pruefeAufgabe(aufgabe);
        final erwartet = _lies(
          p.join(_vergleich, name, 'aufgabe.pruefeAufgabe.json'),
        );
        expect('${_json.convert({'meldungen': meldungen})}\n', erwartet);
      });

      for (final loesung in loesungen) {
        final pfad = p.join(_beispiele, name, 'loesungen', '$loesung.json');
        final vergleich = p.join(_vergleich, name, loesung);

        test('$loesung trifft erwartet', () {
          final daten = jsonDecode(_lies(pfad)) as Map<String, Object?>;
          final erwartet = daten['erwartet'] as Map<String, Object?>;
          final bericht = bewertung.bewerte(aufgabe, [
            Schaltung.ausJsonText(_lies(pfad)),
          ]).single;

          expect(bericht.gueltig, isTrue, reason: bericht.fehler.join(' '));
          final verletzt = bericht.ergebnisse
              .where((r) => !r.erfuellt)
              .toList();
          expect(
            [for (final r in verletzt) r.id]..sort(),
            ((erwartet['verletzt'] as List).cast<String>().toList())..sort(),
            reason: 'verletzte Anforderungen',
          );
          expect(bericht.punkte, erwartet['punkte']);
          final start = erwartet['start'];
          if (start != null) {
            expect(verletzt, isNotEmpty);
            expect(verletzt.first.start, start);
          }
        });

        test(
          '$loesung: Bericht als Text und JSON trifft die Vergleichsdaten',
          () {
            final bericht = bewertung
                .bewerte(aufgabe, [Schaltung.ausJsonText(_lies(pfad))])
                .single
                .mitMs(
                  0,
                ); // Die Vergleichsdaten haben die Laufzeit auf 0 gesetzt.

            expect(
              '${berichtText(bericht)}\n',
              _lies('$vergleich.bericht.txt'),
            );
            expect(
              '${_json.convert(bericht.alsJson())}\n',
              _lies('$vergleich.bericht.json'),
            );
          },
        );
      }
    });
  }

  group('Fehlerfälle', () {
    test('ungültiges JSON der Aufgabe gibt LogikFormatFehler', () {
      expect(
        () => Logikaufgabe.ausJsonText('{ nicht json'),
        throwsA(
          isA<LogikFormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('Kein gültiges JSON'),
          ),
        ),
      );
    });

    test('falscher Typ nennt die Stelle', () {
      expect(
        () => Logikaufgabe.ausJsonText(
          '{"eingaenge": [], "ausgaenge": [], "anforderungen": '
          '[{"id": "a", "art": "immer", "ausdruck": "x", "punkte": "viel"}]}',
        ),
        throwsA(
          isA<LogikFormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('anforderungen[0].punkte'),
          ),
        ),
      );
    });

    test('fehlende Eingänge werden benannt', () {
      expect(
        () => Logikaufgabe.ausJsonText('{"ausgaenge": []}'),
        throwsA(
          isA<LogikFormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('eingaenge fehlt'),
          ),
        ),
      );
    });

    test('unbekannte Art einer Anforderung wird als Meldung der Aufgabenprüfung gemeldet', () {
      final aufgabe = Logikaufgabe.ausJsonText(
        '{"eingaenge": [{"id": "I1", "art": "schalter"}], '
        '"ausgaenge": [{"id": "Q1", "anlaufschutz": false}], '
        '"anforderungen": [{"id": "a", "art": "irgendwann", "ausdruck": "I1"}]}',
      );
      final meldungen = bewertung.pruefeAufgabe(aufgabe);
      expect(meldungen, contains('Anforderung a: unbekannte Art irgendwann'));
    });

    test(
      'Schaltung mit unbekanntem Baustein gibt einen ungültigen Bericht',
      () {
        final aufgabe = Logikaufgabe.ausJsonText(
          _lies(p.join(_beispiele, beispiele.first, 'aufgabe.json')),
        );
        final bericht = bewertung.bewerte(aufgabe, [
          Schaltung.ausJsonText(
            '{"bloecke": [{"id": "B1", "typ": "GIBTSNICHT"}]}',
          ),
        ]).single;
        expect(bericht.gueltig, isFalse);
        expect(bericht.fehler, isNotEmpty);
        expect(berichtText(bericht), startsWith('Schaltung ungültig:'));
      },
    );

    test('ein Fehler im Kern kommt als PruefkernFehler, nicht als Absturz', () {
      // Aufgabe mit Anforderung, deren Ausdruck der Kern nicht lesen kann:
      // bewerte wirft im Kern, die Engine bleibt benutzbar.
      final aufgabe = Logikaufgabe.ausJsonText(
        '{"eingaenge": [{"id": "I1", "art": "schalter"}], '
        '"ausgaenge": [{"id": "Q1"}], '
        '"anforderungen": [{"id": "a", "art": "immer", "ausdruck": "((("}]}',
      );
      expect(
        () => kern.bewerte(aufgabe, [Schaltung.leer]),
        throwsA(isA<PruefkernFehler>()),
      );
      expect(kern.aufgabeFehler(aufgabe), isNotNull);
      final ok = Logikaufgabe.ausJsonText(
        _lies(p.join(_beispiele, beispiele.first, 'aufgabe.json')),
      );
      expect(kern.bewerte(ok, [Schaltung.leer]), hasLength(1));
    });

    test('fehlender web-Ordner gibt eine klare Meldung', () async {
      final leer = Directory.systemTemp.createTempSync('elektro_web_');
      addTearDown(() => leer.deleteSync(recursive: true));
      await expectLater(
        JsPruefkern.laden(webOrdner: leer),
        throwsA(
          isA<PruefkernFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('logo-sim.js'),
          ),
        ),
      );
      await expectLater(
        findeWebOrdner(
          programm: p.join(leer.path, 'bin', 'elektro.exe'),
          paketAdresse: () async => null,
        ),
        throwsA(
          isA<PruefkernFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('web/logik/kern'),
          ),
        ),
      );
    });

    test(
      'findeWebOrdner findet web/ neben bin/ eines gebauten Plugins',
      () async {
        final plugin = Directory.systemTemp.createTempSync('elektro_plugin_');
        addTearDown(() => plugin.deleteSync(recursive: true));
        final kernOrdner = Directory(
          p.join(plugin.path, 'web', 'logik', 'kern'),
        )..createSync(recursive: true);
        File(p.join(kernOrdner.path, 'logo-sim.js')).writeAsStringSync('');
        final gefunden = await findeWebOrdner(
          programm: p.join(plugin.path, 'bin', 'elektro.exe'),
          paketAdresse: () async => null,
        );
        expect(gefunden.path, p.join(plugin.path, 'web'));
      },
    );

    test('findeWebOrdner findet web/ des Pakets bei dart test', () async {
      final gefunden = await findeWebOrdner();
      expect(
        File(p.join(gefunden.path, 'logik', 'kern', 'logo-sim.js'))
            .existsSync(),
        isTrue,
      );
    });
  });
}
