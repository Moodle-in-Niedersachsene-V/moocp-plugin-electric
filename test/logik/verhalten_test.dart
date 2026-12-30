// Der Vergleich des Verhaltens zweier Schaltungen im Prüfkern, mit festen
// Beispielen aus test/logik/beispiele/.
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/pruefkern.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:test/test.dart';

const _beispiel = 'test/logik/beispiele/muehle-band';

void main() {
  late JsPruefkern kern;
  late Logikaufgabe aufgabe;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    aufgabe = Logikaufgabe.ausJsonText(
      File('web/beispiele/logik/muehle-band.json').readAsStringSync(),
    );
  });
  tearDownAll(() => kern.freigeben());

  Schaltung loesung(String name) => Schaltung.ausJsonText(
    File('$_beispiel/loesungen/$name.json').readAsStringSync(),
  );

  Verhaltensvergleich vergleiche(String alt, String neu) =>
      kern.vergleiche(aufgabe, loesung(alt), loesung(neu));

  group('gleiches Verhalten', () {
    for (final neu in ['richtig_negiert', 'richtig_eingangsbausteine']) {
      test('richtig_selbsthaltung und $neu', () {
        expect(
          vergleiche('richtig_selbsthaltung', neu),
          isA<VerhaltenGleich>(),
        );
        expect(
          vergleiche(neu, 'richtig_selbsthaltung'),
          isA<VerhaltenGleich>(),
        );
      });
    }

    test('eine Schaltung gleicht sich selbst', () {
      expect(
        vergleiche('richtig_selbsthaltung', 'richtig_selbsthaltung'),
        isA<VerhaltenGleich>(),
      );
    });

    test('zwei Schaltungen, die beide schwingen, sind gleich', () {
      expect(vergleiche('schwingt', 'schwingt'), isA<VerhaltenGleich>());
    });
  });

  group('anderes Verhalten', () {
    for (final neu in [
      'gefaehrlich_notaus_fehlt',
      'gefaehrlich_band_ohne_muehle',
      'gefaehrlich_notaus_am_ausgang',
      'gefaehrlich_versteckter_ff',
      'fehler_negation_fehlt',
      'leer',
    ]) {
      test('richtig_selbsthaltung und $neu unterscheiden sich', () {
        final v = vergleiche('richtig_selbsthaltung', neu);
        expect(v, isA<VerhaltenVerschieden>(), reason: neu);
        final u = v as VerhaltenVerschieden;
        expect(u.folge.first, startsWith('Einschalten'));
        expect(u.alt, isNot(u.neu));
      });
    }

    test('die Folge ist die kürzeste und nennt beide Ausgänge', () {
      // Ohne Not-Aus bleibt die Mühle nach S1 und S0 an: S1 betätigen, S0
      // betätigen (Öffner: er öffnet), dann zeigen beide Schaltungen etwas
      // anderes.
      final u = vergleiche(
        'richtig_selbsthaltung',
        'gefaehrlich_notaus_fehlt',
      ) as VerhaltenVerschieden;
      expect(u.folge.first, 'Einschalten');
      expect(u.folge.length, lessThanOrEqualTo(4));
      expect(u.alt, matches(RegExp(r'^M1=\d M2=\d$')));
      expect(u.neu, matches(RegExp(r'^M1=\d M2=\d$')));
      expect(u.folge.last, contains('betätigen'));
    });

    test('eine schwingende Schaltung unterscheidet sich von einer ruhigen', () {
      final u = vergleiche(
        'richtig_selbsthaltung',
        'schwingt',
      ) as VerhaltenVerschieden;
      expect(u.neu, 'Schaltung schwingt');
      expect(u.alt, isNot('Schaltung schwingt'));
    });
  });

  test('eine ungültige Schaltung ist unbestimmt, keine Ausnahme', () {
    final kaputt = Schaltung.ausJsonText(
      '{"bloecke":[{"id":"X","typ":"GIBTSNICHT","ein":[]}]}',
    );
    final v = kern.vergleiche(
      aufgabe,
      loesung('richtig_selbsthaltung'),
      kaputt,
    );
    expect(v, isA<VerhaltenUnbestimmt>());
  });
}
