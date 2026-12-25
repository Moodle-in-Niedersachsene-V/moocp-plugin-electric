// Die Abnahme der Frage einer Stromlaufplanaufgabe in Maxima: Die Fragenvariablen
// der erzeugten Frage (mit `lk_abnahme` aus `logo-abnahme.mac`, unverändert) und
// ihre Testfälle laufen in Maxima, so wie STACK sie auswertet. `ans1` ist der
// Fingerabdruck des Plans, `ans3` die Auswertung des Editors. Maxima rechnet
// nicht nach, sondern prüft nur, dass die Auswertung zu diesem Fingerabdruck
// und dieser Frage gehört (ADR 0019). Mit Maxima als Prozess; ohne Maxima mit
// Hinweis übersprungen.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/maxima.dart';

const _beispiele = 'test/stromlaufplan/beispiele';
const _namen = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];
const _unbestaetigt =
    'Die Auswertung deiner Lösung konnte nicht bestätigt werden. '
    'Deine Lehrkraft sieht sie sich an.';

/// Ein Aufruf von `lk_abnahme`; [vorher] ändert vor dem Aufruf eine Zahl der
/// Frage (Maxima-Zeile).
typedef _Fall = ({String name, String ans1, String ans3, String? vorher});

String _ohneAnfuehrungszeichen(String s) => s.substring(1, s.length - 1);

Stromlaufplanaufgabe _aufgabe(String name) => Stromlaufplanaufgabe.ausJson(
  JsonObjekt.von(
    jsonDecode(
      File(p.join(_beispiele, name, 'aufgabe.json')).readAsStringSync(),
    ) as Map,
    'Aufgabe',
  ),
);

/// Ruft `lk_abnahme` mit den Fragenvariablen [variablen] für jeden Fall auf und
/// gibt Punkte und Text zurück. Die Eingaben stehen als Maxima-Ausdrücke da,
/// wie STACK sie aus den Antwortfeldern liest: `ans1` als Liste, `ans3` als
/// Zeichenkette.
Future<List<({int punkte, String text})>> _abnahme(
  String variablen,
  List<_Fall> faelle,
) async {
  final zeilen = ['load("stringproc")\$', variablen];
  for (final (i, f) in faelle.indexed) {
    zeilen.addAll([
      'lk_s0: lk_schluessel\$ lk_k0: lk_kennung\$ lk_h0: lk_hoechst\$',
      ?f.vorher,
      'lk_r: lk_abnahme(lk_schluessel, lk_kennung, lk_hoechst, ${f.ans1}, ${f.ans3})\$',
      'lk_schluessel: lk_s0\$ lk_kennung: lk_k0\$ lk_hoechst: lk_h0\$',
      'printf(true, "PLABN ~d ~d~%", $i, lk_r[1])\$',
      'printf(true, "PLTXT ~d ~a~%", $i, lk_r[2])\$',
    ]);
  }
  final aus = await fuehreMaximaAus(zeilen.join('\n'));
  final punkte = RegExp(
    r'^PLABN (\d+) (\d+)\s*$',
    multiLine: true,
  ).allMatches(aus).map((m) => int.parse(m[2]!)).toList();
  final texte = RegExp(
    r'^PLTXT (\d+) (.*)$',
    multiLine: true,
  ).allMatches(aus).map((m) => m[2]!.trimRight()).toList();
  expect(punkte, hasLength(faelle.length), reason: aus);
  expect(texte, hasLength(faelle.length), reason: aus);
  return [
    for (var i = 0; i < faelle.length; i++) (punkte: punkte[i], text: texte[i]),
  ];
}

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanStackQuellen quellen;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    quellen = await PlanStackQuellen.ausWebOrdner();
  });
  tearDownAll(() => kern.freigeben());

  test('die Frage trägt logo-abnahme.mac unverändert', () {
    final datei = File(p.join('web', 'logik', 'kern', 'logo-abnahme.mac'))
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(quellen.abnahmeMac, datei);
    final frage = PlanStackFrageErzeuger(
      kern,
      quellen,
      zufall: Random(7),
    ).erzeuge(_aufgabe('selbsthaltung'));
    expect(frage.variablen, contains(quellen.abnahmeMaxima));
    expect(quellen.abnahmeMaxima, contains('lk_abnahme(schluessel, kennung'));
  });

  for (final name in _namen) {
    test(
      '$name: Maxima nimmt jeden Testfall mit seinen Punkten an und weist '
      'Gefälschtes ab',
      () async {
        final aufgabe = _aufgabe(name);
        final frage = PlanStackFrageErzeuger(
          kern,
          quellen,
          zufall: Random(7),
        ).erzeuge(aufgabe);
        final hoechst = frage.punkte;

        final faelle = <_Fall>[];
        final erwartet = <({int punkte, String? text})>[];
        // Die Testfälle der Frage mit den Punkten, die sie erwarten.
        for (final t in frage.tests) {
          faelle.add((
            name: t.beschreibung,
            ans1: t.eingaben['ans1']!,
            ans3: t.eingaben['ans3']!,
            vorher: null,
          ));
          final text = _ohneAnfuehrungszeichen(t.eingaben['ans3']!)
              .split(';')
              .skip(2)
              .join(';');
          erwartet.add((
            punkte: (t.punkte * hoechst).round(),
            text: t.beschreibung.startsWith('Auswertung gehört nicht')
                ? _unbestaetigt
                : text,
          ));
        }
        final muster = frage.tests.first;
        final leer = frage.tests[1];
        // Eine falsche Lösung: Ihre Punkte lassen sich hochsetzen, und sie hat
        // einen Text.
        final mitText = frage.tests.skip(2).firstWhere((t) => t.punkte < 1);
        final teile = _ohneAnfuehrungszeichen(mitText.eingaben['ans3']!)
            .split(';');
        String ans3(List<String> t) => '"${t.join(';')}"';
        List<String> aendere(List<String> t, int i, String neu) =>
            [...t]..[i] = neu;
        // Der Fingerabdruck, um eine Zahl verändert.
        String anderer(String ans1) {
          final z = (jsonDecode(ans1) as List).cast<int>();
          return jsonEncode([...z.take(4), z.last + 1]);
        }

        final gefaelscht = <(String, _Fall)>[
          (
            'mehr Punkte, derselbe Hash',
            (
              name: 'mehr Punkte',
              ans1: mitText.eingaben['ans1']!,
              ans3: ans3(aendere(teile, 0, '$hoechst')),
              vorher: null,
            ),
          ),
          (
            'Punkte über dem Höchstwert',
            (
              name: 'zu viele Punkte',
              ans1: mitText.eingaben['ans1']!,
              ans3: ans3(aendere(teile, 0, '${hoechst + 1}')),
              vorher: null,
            ),
          ),
          (
            'geänderter Text',
            (
              name: 'anderer Text',
              ans1: mitText.eingaben['ans1']!,
              ans3: '"${_ohneAnfuehrungszeichen(mitText.eingaben['ans3']!)} x"',
              vorher: null,
            ),
          ),
          (
            'Fingerabdruck eines anderen Plans',
            (
              name: 'anderer Plan',
              ans1: leer.eingaben['ans1']!,
              ans3: muster.eingaben['ans3']!,
              vorher: null,
            ),
          ),
          (
            'Fingerabdruck um eine Zahl verändert',
            (
              name: 'Zahl verändert',
              ans1: anderer(muster.eingaben['ans1']!),
              ans3: muster.eingaben['ans3']!,
              vorher: null,
            ),
          ),
          (
            'andere Frage (Kennung)',
            (
              name: 'andere Kennung',
              ans1: muster.eingaben['ans1']!,
              ans3: muster.eingaben['ans3']!,
              vorher: 'lk_kennung: lk_kennung + 1\$',
            ),
          ),
          (
            'andere Frage (Schlüssel)',
            (
              name: 'anderer Schlüssel',
              ans1: muster.eingaben['ans1']!,
              ans3: muster.eingaben['ans3']!,
              vorher: 'lk_schluessel: lk_schluessel + 1\$',
            ),
          ),
          (
            'ohne Auswertung',
            (
              name: 'leer',
              ans1: muster.eingaben['ans1']!,
              ans3: '""',
              vorher: null,
            ),
          ),
          (
            'Auswertung ohne Hash',
            (
              name: 'kein Hash',
              ans1: muster.eingaben['ans1']!,
              ans3: '"$hoechst;;"',
              vorher: null,
            ),
          ),
          (
            'ans1 keine Liste',
            (
              name: 'ans1 keine Liste',
              ans1: '5',
              ans3: muster.eingaben['ans3']!,
              vorher: null,
            ),
          ),
          (
            'keine Zeichenkette',
            (
              name: 'ans3 Zahl',
              ans1: muster.eingaben['ans1']!,
              ans3: '7',
              vorher: null,
            ),
          ),
          (
            'ans3 mit Maxima-Ausdruck statt Ziffern',
            (
              name: 'kill',
              ans1: muster.eingaben['ans1']!,
              ans3: '"kill(all);1;"',
              vorher: null,
            ),
          ),
        ];
        for (final g in gefaelscht) {
          faelle.add(g.$2);
        }

        final r = await _abnahme(frage.variablen, faelle);
        for (final (i, e) in erwartet.indexed) {
          expect(r[i].punkte, e.punkte, reason: 'Punkte von ${faelle[i].name}');
          expect(r[i].text, e.text, reason: 'Text von ${faelle[i].name}');
        }
        expect(erwartet.first.punkte, hoechst, reason: 'Musterlösung voll');
        for (var i = 0; i < gefaelscht.length; i++) {
          final k = erwartet.length + i;
          expect(r[k], (
            punkte: 0,
            text: _unbestaetigt,
          ), reason: gefaelscht[i].$1);
        }
      },
      tags: 'maxima',
      skip: maximaFehlt,
    );
  }

  test(
    'Maxima nimmt Auswertungen mit „=“ und „\$\$“ im Text der Anforderungen an',
    () async {
      final j = {
        ...(jsonDecode(
          File(p.join(_beispiele, 'selbsthaltung', 'aufgabe.json'))
              .readAsStringSync(),
        ) as Map).cast<String, Object?>(),
        'anzeige': {'feedback': true},
      };
      for (final a in (j['anforderungen'] as List).cast<Map>()) {
        a['text'] = 'Kontakt = Q1 und \$\$ onclick=1 ${a['text']}';
      }
      final aufgabe = Stromlaufplanaufgabe.ausJson(
        JsonObjekt.von(j, 'Aufgabe'),
      );
      final frage = PlanStackFrageErzeuger(
        kern,
        quellen,
        zufall: Random(7),
      ).erzeuge(aufgabe);
      final faelle = [
        for (final t in frage.tests)
          if (!t.beschreibung.startsWith('Auswertung gehört nicht'))
            (
              name: t.beschreibung,
              ans1: t.eingaben['ans1']!,
              ans3: t.eingaben['ans3']!,
              vorher: null,
            ),
      ];
      final r = await _abnahme(frage.variablen, faelle);
      expect(
        r.map((x) => x.text).join(),
        contains('Kontakt ＝ Q1 und ＄＄ onclick＝1'),
      );
      for (final (i, f) in faelle.indexed) {
        final t = frage.tests.firstWhere((t) => t.beschreibung == f.name);
        expect(r[i].punkte, (t.punkte * frage.punkte).round(), reason: f.name);
        expect(r[i].text, isNot(_unbestaetigt), reason: f.name);
      }
    },
    tags: 'maxima',
    skip: maximaFehlt,
  );
}
