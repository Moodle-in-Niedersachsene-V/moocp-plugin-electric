// Gegenproben mit Soll-Punkten: Lesen und Schreiben, Aufgabenprüfung, Testfall.
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/aenderung.dart';
import 'package:elektro/features/logik/domain/bewertung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:test/test.dart';

const _aufgabePfad = 'test/logik/beispiele/hauptschalter/aufgabe.json';

Logikaufgabe _mitGegenprobe(Map<String, Object?> gegenprobe) {
  final j = Logikaufgabe.ausJsonText(File(_aufgabePfad).readAsStringSync())
      .alsJson();
  j['gegenproben'] = [gegenprobe];
  return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

Map<String, Object?> _leereGegenprobe({Object? punkte}) => {
  'name': 'nichts gebaut',
  'schaltung': {'bloecke': <Object?>[]},
  'punkte': ?punkte,
};

void main() {
  late JsPruefkern kern;
  late Bewertung bewertung;
  late StackQuellen quellen;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    bewertung = Bewertung(kern);
    quellen = await StackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  group('Lesen und Schreiben', () {
    test('punkte bleibt erhalten', () {
      final a = _mitGegenprobe(_leereGegenprobe(punkte: 4));
      expect(a.gegenproben.single.punkte, 4);
      final zurueck = Logikaufgabe.ausJson(
        JsonObjekt.von(a.alsJson(), 'Aufgabe'),
      );
      expect(zurueck.gegenproben.single.punkte, 4);
      expect(zurueck.alsJson(), a.alsJson());
    });

    test('ohne punkte fehlt der Schlüssel', () {
      final a = _mitGegenprobe(_leereGegenprobe());
      expect(a.gegenproben.single.punkte, isNull);
      final gegenprobe = (a.alsJson()['gegenproben']! as List).single as Map;
      expect(gegenprobe.containsKey('punkte'), isFalse);
    });

    test('punkte muss eine ganze Zahl sein', () {
      expect(
        () => _mitGegenprobe(_leereGegenprobe(punkte: 'viel')),
        throwsA(isA<LogikFormatFehler>()),
      );
    });

    test('eine geänderte Soll-Punktzahl ist eine Änderung der Gegenproben', () {
      final alt = _mitGegenprobe(_leereGegenprobe(punkte: 0));
      final neu = _mitGegenprobe(_leereGegenprobe(punkte: 3));
      final aenderung = ordneAenderungEin(alt, neu);
      expect(aenderung.gegenprobenGeaendert, isTrue);
    });
  });

  group('Aufgabenprüfung', () {
    test('Soll gleich Ist: keine Meldung', () {
      final a = _mitGegenprobe(_leereGegenprobe(punkte: 0));
      expect(bewertung.pruefeAufgabe(a), isEmpty);
    });

    test('ohne punkte: keine Meldung', () {
      final a = _mitGegenprobe(_leereGegenprobe());
      expect(bewertung.pruefeAufgabe(a), isEmpty);
    });

    test('abweichende Punkte werden in Worten gemeldet', () {
      final a = _mitGegenprobe(_leereGegenprobe(punkte: 7));
      expect(bewertung.pruefeAufgabe(a), [
        'Die Gegenprobe „nichts gebaut“ bekommt 0 Punkte, '
            'die Lehrkraft hat 7 Punkte festgelegt. Frag die Lehrkraft: '
            'Passen die neuen Punkte, setze punkte der Gegenprobe auf 0 oder '
            'entferne die Gegenprobe; sonst passe die Anforderungen an.',
      ]);
    });

    test('ein Punkt steht in der Einzahl', () {
      final a = _mitGegenprobe(_leereGegenprobe(punkte: 1));
      expect(
        bewertung.pruefeAufgabe(a).single,
        contains('die Lehrkraft hat 1 Punkt festgelegt.'),
      );
    });
  });

  group('STACK-Frage', () {
    test('Testfall mit genau den festgelegten Punkten', () {
      final a = _mitGegenprobe(_leereGegenprobe(punkte: 3));
      final hoechst = a.anforderungen.fold(0, (s, x) => s + x.punkte);
      final frage = StackFrageErzeuger(kern, quellen).erzeuge(a);
      final test = frage.tests.firstWhere(
        (t) => t.beschreibung.startsWith('nichts gebaut'),
      );
      expect(test.beschreibung, contains('3 von $hoechst Punkten'));
      expect(test.punkte, closeTo(3 / hoechst, 0.00005));
    });

    test('ohne punkte zählt das Ergebnis des Prüfkerns', () {
      final a = _mitGegenprobe(_leereGegenprobe());
      final frage = StackFrageErzeuger(kern, quellen).erzeuge(a);
      final test = frage.tests.firstWhere(
        (t) => t.beschreibung.startsWith('nichts gebaut'),
      );
      expect(test.punkte, 0);
    });
  });
}
