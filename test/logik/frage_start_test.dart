// Der Startcode der erzeugten Frage von Anfang bis Ende: Er läuft in QuickJS mit
// nachgebildeter STACK-Schnittstelle, Dokument und den drei Antwortfeldern; ein
// Editor-Ersatz reicht die Schaltungen an die echte Auswertung. Was danach in
// den Feldern steht, geht unverändert an die Abnahme: an `rechneAbnahmeNach`
// (immer) und an `lk_abnahme` in Maxima (nur, wenn es Maxima gibt). So fällt
// auf, wenn der Start ein anderes Format schreibt, als die Frage liest.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/abnahme.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:test/test.dart';

import '../support/block_umgebung.dart';
import '../support/maxima.dart';

const _beispiel = 'test/logik/beispiele/muehle-band';

/// Die Suche nach dem Einzelfehler läuft auf langsamen Rechnern in Stücken
/// weiter; `rechneZuEnde` führt die wartenden aus.
const _zeitgeber =
    'var wartend = []; '
    'var setTimeout = function (f) { wartend.push(f); }; '
    'function rechneZuEnde() { while (wartend.length) wartend.shift()(); }';

/// Was in den drei Antwortfeldern steht.
typedef _Felder = ({String ans1, String ans2, String ans3});

String _codeAusFrage(String fragetext) =>
    RegExp(r'\[\[jsxgraph [^\]]*\]\]\n([\s\S]*?)\n\[\[/jsxgraph\]\]')
        .firstMatch(fragetext)![1]!;

Schaltung _loesung(String name) => Schaltung.ausJsonText(
  File('$_beispiel/loesungen/$name.json').readAsStringSync(),
);

void main() {
  late JsPruefkern kern;
  late StackFrage frage;
  late _Felder beimStart;

  /// Je Fall die Felder und die Punkte, die die Frage dafür geben muss.
  late Map<String, ({_Felder felder, int punkte})> faelle;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    final aufgabe = Logikaufgabe.ausJsonText(
      File('web/beispiele/logik/muehle-band.json').readAsStringSync(),
    );
    frage = StackFrageErzeuger(
      kern,
      await StackQuellen.ausWebOrdner(),
      zufall: Random(7),
    ).erzeuge(aufgabe);

    final engine = JsEngine();
    try {
      String lauf(String code) {
        final r = engine.auswerten(code);
        if (r.istFehler) fail(r.text);
        return r.text;
      }

      _Felder felder() {
        final werte = jsonDecode(
          lauf(
            'JSON.stringify([eingaben.feld1.value, eingaben.feld2.value, '
            'eingaben.feld3.value])',
          ),
        ) as List;
        return (
          ans1: werte[0] as String,
          ans2: werte[1] as String,
          ans3: werte[2] as String,
        );
      }

      _Felder baue(Schaltung s) {
        lauf('ladePlan(${jsonEncode(s.alsJson())}); rechneZuEnde();');
        return felder();
      }

      lauf(logikBlockUmgebung);
      lauf(_zeitgeber);
      lauf(_codeAusFrage(frage.fragetext));
      expect(lauf('kasten.children.length'), '0', reason: 'Startfehler');
      beimStart = felder();

      final muster = baue(aufgabe.musterloesung!);
      final fehlerhaft = _loesung('fehler_negation_fehlt');
      final teilweise = baue(fehlerhaft);
      final leer = baue(Schaltung.leer);
      faelle = {
        'Musterlösung': (felder: muster, punkte: frage.punkte),
        'fehlerhafte Lösung': (
          felder: teilweise,
          punkte: kern.bewerte(aufgabe, [fehlerhaft]).single.punkte,
        ),
        'leere Schaltung': (felder: leer, punkte: 0),
        'leere Schaltung mit der Auswertung der Musterlösung': (
          felder: (ans1: leer.ans1, ans2: leer.ans2, ans3: muster.ans3),
          punkte: 0,
        ),
      };
    } finally {
      engine.freigeben();
    }
  });
  tearDownAll(() => kern.freigeben());

  test('schon der Start füllt die Felder mit einer gültigen Abgabe', () {
    expect(beimStart, faelle['leere Schaltung']!.felder);
  });

  test('was der Start in die Felder schreibt, nimmt die Abnahme mit den '
      'Punkten der Schaltung an', () {
    final daten = frageDatenAusFragenvariablen(frage.variablen);
    for (final MapEntry(key: name, value: fall) in faelle.entries) {
      final (:ans1, :ans2, :ans3) = fall.felder;
      final r = rechneAbnahmeNach(
        kern,
        daten,
        ans1: ans1,
        ans2: ans2,
        ans3: ans3,
      ) as AbnahmeGerechnet;
      expect(r.antwortPasst, isTrue, reason: name);
      expect(r.bericht.punkte, fall.punkte, reason: name);
      if (name.contains('mit der Auswertung')) {
        expect(r.bestaetigt, isFalse, reason: name);
      } else {
        expect(r.bestaetigt, isTrue, reason: name);
        expect(r.auswertung!.punkte, fall.punkte, reason: name);
      }
    }
  });

  test(
    'was der Start in ans1 und ans3 schreibt, nimmt Maxima mit den Punkten '
    'der Schaltung an',
    () async {
      final aus = await fuehreMaximaAus(
        [
          'load("stringproc")\$',
          frage.variablen,
          for (final (i, fall) in faelle.values.indexed) ...[
            'lk_r: lk_abnahme(lk_schluessel, lk_kennung, lk_hoechst, '
                '${fall.felder.ans1}, ${jsonEncode(fall.felder.ans3)})\$',
            'printf(true, "ENDE ~d ~d~%", $i, lk_r[1])\$',
          ],
        ].join('\n'),
      );
      final punkte = {
        for (final m in RegExp(
          r'^ENDE (\d+) (\d+)',
          multiLine: true,
        ).allMatches(aus))
          int.parse(m[1]!): int.parse(m[2]!),
      };
      for (final (i, MapEntry(key: name, value: fall))
          in faelle.entries.indexed) {
        expect(punkte[i], fall.punkte, reason: name);
      }
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );
}
