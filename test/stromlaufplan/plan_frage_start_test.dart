// Der Startcode der erzeugten Frage von Anfang bis Ende: Er läuft in QuickJS mit
// nachgebildeter STACK-Schnittstelle, Dokument und den drei Antwortfeldern; ein
// Editor-Ersatz reicht die Pläne an die echte Auswertung, und was in `ans1` und
// `ans3` steht, geht unverändert an `lk_abnahme` in Maxima. So fällt auf, wenn
// der Auswerter ein anderes Format schreibt, als Maxima liest.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/block_umgebung.dart';
import '../support/maxima.dart';

String _codeAusFrage(String fragetext) {
  final m = RegExp(r'\[\[jsxgraph [^\]]*\]\]\n([\s\S]*?)\n\[\[/jsxgraph\]\]')
      .firstMatch(fragetext);
  return m![1]!;
}

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanStackQuellen quellen;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    quellen = await PlanStackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  test(
    'was der Start in ans1 und ans3 schreibt, nimmt Maxima mit den Punkten '
    'des Plans an',
    () async {
      final json = (jsonDecode(
        File('test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json')
            .readAsStringSync(),
      ) as Map).cast<String, Object?>();
      final aufgabe = Stromlaufplanaufgabe.ausJson(
        JsonObjekt.von({
          ...json,
          'anzeige': {'feedback': true, 'musterloesung': false},
        }, 'Aufgabe'),
      );
      final frage = PlanStackFrageErzeuger(
        kern,
        quellen,
        zufall: Random(7),
      ).erzeuge(aufgabe);
      final hoechst = frage.punkte;

      final plaene = <(String, Stromlaufplan, int)>[
        ('Musterlösung', aufgabe.musterloesung!, hoechst),
        ('leerer Plan', Stromlaufplan.leer, 0),
      ];
      final engine = JsEngine();
      try {
        void lauf(String code) {
          final r = engine.auswerten(code);
          if (r.istFehler) fail(r.text);
        }

        lauf(blockUmgebung);
        lauf(_codeAusFrage(frage.fragetext));
        final zeilen = ['load("stringproc")\$', frage.variablen];
        for (final (i, (_, plan, _)) in plaene.indexed) {
          lauf('ladePlan(${jsonEncode(plan.alsJson())});');
          final geschrieben = [
            for (final f in ['feld1', 'feld3'])
              jsonDecode(
                engine.auswerten('JSON.stringify(eingaben.$f.value)').text,
              ),
          ];
          zeilen.addAll([
            'lk_r: lk_abnahme(lk_schluessel, lk_kennung, lk_hoechst, '
                '${geschrieben[0]}, "${geschrieben[1]}")\$',
            'printf(true, "ENDE ~d ~d~%", $i, lk_r[1])\$',
          ]);
        }
        final aus = await fuehreMaximaAus(zeilen.join('\n'));
        final punkte = {
          for (final m in RegExp(
            r'^ENDE (\d+) (\d+)',
            multiLine: true,
          ).allMatches(aus))
            int.parse(m[1]!): int.parse(m[2]!),
        };
        for (final (i, (name, _, erwartet)) in plaene.indexed) {
          expect(punkte[i], erwartet, reason: name);
        }
      } finally {
        engine.freigeben();
      }
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );

  group('Meldungen des Editors in der Frage', () {
    late String code;
    late Stromlaufplanaufgabe aufgabe;

    setUpAll(() {
      final json = (jsonDecode(
        File('test/stromlaufplan/beispiele/selbsthaltung/aufgabe.json')
            .readAsStringSync(),
      ) as Map).cast<String, Object?>();
      aufgabe = Stromlaufplanaufgabe.ausJson(JsonObjekt.von(json, 'Aufgabe'));
      code = _codeAusFrage(
        PlanStackFrageErzeuger(
          kern,
          quellen,
          zufall: Random(7),
        ).erzeuge(aufgabe).fragetext,
      );
    });

    /// Startet den Block in einer frischen Umgebung; [vorher] stellt sie ein.
    /// Gibt zurück, was im Editor-Ersatz und in den Feldern steht.
    Map<String, Object?> start(String vorher, [String danach = '']) {
      final engine = JsEngine();
      try {
        for (final teil in [blockUmgebung, vorher, code, danach]) {
          final r = engine.auswerten(teil);
          if (r.istFehler) fail(r.text);
        }
        final r = engine.auswerten(
          'JSON.stringify({meldungen: meldungen, starts: starts, '
          'standDabei: !!(optionen && optionen.stand), '
          'kasten: kasten.children.length, feld1: eingaben.feld1.value, '
          'feld3: eingaben.feld3.value})',
        );
        return (jsonDecode(r.text) as Map).cast<String, Object?>();
      } finally {
        engine.freigeben();
      }
    }

    test('eine Auswertung, die wirft, meldet es im Editor', () {
      final r = start('', 'auswertungWirft = true; ladePlan(plan);');
      final meldungen = (r['meldungen'] as List).cast<Map>();
      expect(meldungen, hasLength(1));
      expect(meldungen.single['fehler'], isTrue);
      expect(
        meldungen.single['text'],
        contains('Auswertung ist fehlgeschlagen'),
      );
      expect(meldungen.single['text'], contains('Auswertung kaputt'));
    });

    test('ein Plan, den die Auswertung nicht liest, meldet es im Editor', () {
      final r = start('', 'ladePlan({ bauteile: 5, leitungen: [] });');
      final meldungen = (r['meldungen'] as List).cast<Map>();
      expect(meldungen, hasLength(1));
      expect(meldungen.single['text'], contains('nicht lesen'));
    });

    /// Uhr und Zeitgeber, mit denen nach dem ersten Stück noch Rechnung offen ist;
    /// `rechneZuEnde` führt die wartenden Stücke aus.
    const langsam =
        'var uhr = 0, kaputt = false, wartend = []; '
        'var performance = { now: function () { '
        "if (kaputt) throw new Error('Uhr kaputt'); "
        'return uhr += 1000; } }; '
        'var setTimeout = function (f) { wartend.push(f); }; '
        'function rechneZuEnde() { while (wartend.length) wartend.shift()(); }';

    /// Legt die Musterlösung in den Editor.
    String lade() =>
        'ladePlan(${jsonEncode(aufgabe.musterloesung!.alsJson())});';

    test('die endgültige Auswertung ersetzt die vorläufige', () {
      final vorher = start(langsam, lade());
      final danach = start(langsam, '${lade()} rechneZuEnde();');
      expect('${vorher['feld3']}', startsWith('0;'));
      expect('${danach['feld3']}', isNot(startsWith('0;')));
      expect(danach['meldungen'], isEmpty);
    });

    test('nach der Abgabe wird nichts mehr geschrieben', () {
      final vorher = start(langsam, lade());
      final danach = start(
        langsam,
        '${lade()} abgegeben = true; rechneZuEnde();',
      );
      expect(danach['feld3'], vorher['feld3']);
    });

    test('ein Fehler in einem späteren Stück wird im Editor gemeldet', () {
      final vorher = start(langsam, lade());
      final danach = start(langsam, '${lade()} kaputt = true; rechneZuEnde();');
      expect(danach['feld3'], vorher['feld3']);
      final meldungen = (danach['meldungen'] as List).cast<Map>();
      expect(meldungen, hasLength(1));
      expect(
        meldungen.single['text'],
        contains('Auswertung ist fehlgeschlagen'),
      );
      expect(meldungen.single['text'], contains('Uhr kaputt'));
    });

    test('ein lesbarer Plan meldet nichts', () {
      final r = start('', 'ladePlan(plan);');
      expect(r['meldungen'], isEmpty);
    });

    test('ein gespeicherter Stand, den der Editor ablehnt, startet ohne ihn mit Meldung', () {
      final r = start(
        'starteWirft = true; eingaben.feld2.value = JSON.stringify({ bauteile: [] });',
      );
      expect(r['starts'], 2);
      expect(r['standDabei'], isFalse);
      final meldungen = (r['meldungen'] as List).cast<Map>();
      expect(meldungen, hasLength(1));
      expect(meldungen.single['text'], contains('nicht laden'));
      expect(meldungen.single['text'], contains('Stand nicht ladbar'));
    });

    test('ein gespeicherter Stand, der kein Plan ist, startet mit Meldung', () {
      for (final text in ['{{', '{"x":1}']) {
        final r = start('eingaben.feld2.value = ${jsonEncode(text)};');
        expect(r['starts'], 1, reason: text);
        final meldungen = (r['meldungen'] as List).cast<Map>();
        expect(meldungen, hasLength(1), reason: text);
        expect(
          meldungen.single['text'],
          contains('nicht lesbar'),
          reason: text,
        );
      }
    });

    test('ohne gespeicherten Stand und ohne Fehler gibt es keine Meldung', () {
      final r = start('');
      expect(r['meldungen'], isEmpty);
      expect(r['starts'], 1);
    });

    test(
      'ein Editor, der auch ohne Stand nicht startet, zeigt den Startfehler',
      () {
        final r = start('editorWirft = true;');
        expect(r['kasten'], greaterThan(0));
      },
    );
  });
}
