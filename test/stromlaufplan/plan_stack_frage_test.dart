// Die STACK-Frage, die `PlanStackFrageErzeuger` baut: Aufbau, was sie Lernenden
// zeigt (Positivliste), Testfälle, Rundweg der Ablage, die Abnahme in Dart und
// der Vergleich mit der aufgezeichneten Frage je Beispiel
// (`test/stromlaufplan/vergleich/<beispiel>/aufgabe.stack.xml`). Ändert sich der
// eingebettete Code absichtlich, schreibt
// `VERGLEICH_NEU=1 dart test test/stromlaufplan/plan_stack_frage_test.dart` die
// Aufzeichnungen neu; das Diff zeigt dann, was sich in der Frage geändert hat.
// Die Abnahme in Maxima prüft `plan_frage_abnahme_test.dart`. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/stack/stack_text.dart';
import 'package:elektro/core/web/gemeinsame_quellen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_druck_fassung.dart';
import 'package:elektro/features/stromlaufplan/data/plan_quellen.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_abnahme.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/block_code.dart';
import '../support/logo_plaene.dart';

const _beispiele = 'test/stromlaufplan/beispiele';
const _vergleich = 'test/stromlaufplan/vergleich';
const _version = '2026101500';
const _namen = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Map<String, Object?> _json(String name) =>
    (jsonDecode(_lies(p.join(_beispiele, name, 'aufgabe.json'))) as Map)
        .cast<String, Object?>();

Stromlaufplanaufgabe _ausJson(Map<String, Object?> j) =>
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

Stromlaufplanaufgabe _aufgabe(String name) => _ausJson(_json(name));

/// Die Aufgabe mit anderen Schaltern; der Rest bleibt.
Stromlaufplanaufgabe _mit(
  Map<String, Object?> j, {
  bool feedback = false,
  bool muster = false,
  bool export = false,
  Map<String, Object?> weitere = const {},
}) => _ausJson({
  ...j,
  'anzeige': {
    'feedback': feedback,
    'musterloesung': muster,
    'export': export,
    'zwischenablage': true,
    ...weitere,
  },
});

/// Alles, was Lernende nicht erreichen darf, trägt diese Kennung: Felder, die
/// die Fassung nicht kennt, und Entscheidungen der Lehrkraft.
const _geheim = 'GEHEIM';

Map<String, Object?> _mitGeheimem(Map<String, Object?> j) {
  final k = (jsonDecode(jsonEncode(j)) as Map).cast<String, Object?>();
  k['x_aufgabe'] = '$_geheim-aufgabe';
  for (final (i, b) in (k['betriebsmittel'] as List).indexed) {
    (b as Map)
      ..['anlaufschutz'] = false
      ..['x_betriebsmittel'] = '$_geheim-bm$i';
  }
  for (final a in k['anforderungen'] as List) {
    (a as Map)['x_anforderung'] = '$_geheim-anf';
  }
  (k['beschriftung'] as Map)['x_beschriftung'] = '$_geheim-beschriftung';
  (k['anzeige'] as Map)['x_anzeige'] = '$_geheim-anzeige';
  (k['ausgangsstellung'] as Map)['x_plan'] = '$_geheim-vorgabe';
  (k['musterloesung'] as Map)['x_plan'] = '$_geheim-muster';
  for (final g in k['gegenproben'] as List) {
    (g as Map)['x_gegenprobe'] = '$_geheim-gegenprobe';
    (g['schaltung'] as Map)['x_plan'] = '$_geheim-gegenplan';
  }
  return k;
}

/// Die Kerndateien des Prüfkerns mit Schrägstrichen.
final _kernDateien = [
  for (final d in PlanQuellen.dateien) d.replaceAll(r'\', '/'),
];

/// Die Spur jeder Datei, ihre erste lange Codezeile, steht in [block] in der
/// Reihenfolge von [dateien].
void _erwarteInReihenfolge(String block, List<String> dateien) {
  var ab = 0;
  for (final d in dateien) {
    final zeile = fuerStack(ohneKommentareUndEinzug(_lies(p.join('web', d))))
        .split('\n')
        .firstWhere((z) => z.trim().length > 30);
    final stelle = block.indexOf(zeile, ab);
    expect(stelle, greaterThanOrEqualTo(0), reason: '$d ab Stelle $ab');
    ab = stelle;
  }
}

/// Die Fragenvariablen und die Testfälle sind nur für Lehrkräfte da; Moodle
/// zeigt sie Lernenden nicht.
String _fuerLernende(String xml) => xml
    .replaceAll(RegExp(r'<questionvariables>[\s\S]*?</questionvariables>'), '')
    .replaceAll(RegExp(r'<qtest>[\s\S]*?</qtest>'), '');

String _variablen(String xml) =>
    RegExp(r'<questionvariables><text>([\s\S]*?)</text>')
        .firstMatch(xml)!
        .group(1)!;

({int kennung, int schluessel}) _zahlen(String variablen) {
  int zahl(String name) => int.parse(
    RegExp('^lk_$name: (\\d+);', multiLine: true).firstMatch(variablen)![1]!,
  );
  return (kennung: zahl('kennung'), schluessel: zahl('schluessel'));
}

/// Ein Bauteil der Musterlösung, das die Vorgabe nicht hat: Steht es im
/// Fragetext, steht die Musterlösung darin.
String _nurImMuster(Stromlaufplanaufgabe a) {
  final vorgabe = {for (final b in a.ausgangsstellung!.bauteile) jsonEncode(b)};
  return jsonEncode(
    a.musterloesung!.bauteile.firstWhere(
      (b) => !vorgabe.contains(jsonEncode(b)),
    ),
  );
}

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanStackQuellen quellen;
  late PlanStackFrageErzeuger erzeuger;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    quellen = await PlanStackQuellen.ausWebOrdner();
    erzeuger = PlanStackFrageErzeuger(kern, quellen, zufall: Random(7));
  });
  tearDownAll(() => kern.freigeben());

  group('Vergleich mit der aufgezeichneten Frage', () {
    for (final name in _namen) {
      test(name, () {
        final xml = mitEntpacktemCode(
          PlanStackFrageErzeuger(
            kern,
            quellen,
            zufall: Random(7),
          ).erzeuge(_aufgabe(name)).alsXml(_version),
        );
        final datei = File(p.join(_vergleich, name, 'aufgabe.stack.xml'));
        if (Platform.environment['VERGLEICH_NEU'] == '1') {
          datei.createSync(recursive: true);
          datei.writeAsStringSync(xml);
        }
        expect(xml, _lies(datei.path));
      });
    }

    test('gleiche Zufallszahlen, gleiche Frage; andere, andere Zahlen', () {
      final a = _aufgabe('selbsthaltung');
      PlanStackFrageErzeuger mit(int start) =>
          PlanStackFrageErzeuger(kern, quellen, zufall: Random(start));
      final eins = mit(1).erzeuge(a);
      expect(eins.alsXml(_version), mit(1).erzeuge(a).alsXml(_version));
      final zwei = mit(2).erzeuge(a);
      expect(
        _zahlen(eins.variablen).kennung,
        isNot(_zahlen(zwei.variablen).kennung),
      );
      expect(
        _zahlen(eins.variablen).schluessel,
        isNot(_zahlen(zwei.variablen).schluessel),
      );
    });
  });

  group('Aufbau der Frage', () {
    late StackFrage frage;
    late String xml;

    setUpAll(() {
      frage = erzeuger.erzeuge(_aufgabe('wendeschuetz'));
      xml = frage.alsXml(_version);
    });

    test('Fragenvariablen: Kommentar, Abnahme unverändert, Zahlen, Muster', () {
      final z = frage.variablen.split('\n');
      expect(z.first, startsWith('/* ELEKTRO_STROMLAUFPLANAUFGABE {'));
      expect(z.first, endsWith('*/'));
      final ab = frage.variablen.indexOf(quellen.abnahmeMaxima);
      expect(ab, greaterThan(0));
      final nach = frage.variablen
          .substring(ab + quellen.abnahmeMaxima.length)
          .trim()
          .split('\n');
      expect(nach, [
        matches(RegExp(r'^lk_schluessel: \d+;$')),
        matches(RegExp(r'^lk_kennung: \d+;$')),
        matches(RegExp(r'^lk_hoechst: 30;$')),
        matches(RegExp(r'^lk_muster: \[2,\d+,\d+,\d+,\d+\];$')),
        'lk_engine: $aktuelleEngine;',
        'lk_abgaben_ab: $aktuelleEngine;',
      ]);
      final muster = kern.fingerabdruck(
        _aufgabe('wendeschuetz').musterloesung!,
      );
      expect(nach[3], 'lk_muster: ${jsonEncode(muster)};');
    });

    test(
      'drei Eingaben: Fingerabdruck algebraisch, Plan und Auswertung Text',
      () {
        String typ(String n) =>
            RegExp('<input>\\s*<name>$n</name>\\s*<type>(\\w+)</type>')
                .firstMatch(xml)![1]!;
        expect(typ('ans1'), 'algebraic');
        expect(typ('ans2'), 'string');
        expect(typ('ans3'), 'string');
        expect(xml, contains('<tans>lk_muster</tans>'));
        expect(
          xml,
          contains('lk_abnahme(lk_schluessel, lk_kennung, lk_hoechst'),
        );
      },
    );

    test('Fragetext: ein Block mit den drei Eingaben', () {
      expect(
        frage.fragetext,
        contains(
          '[[jsxgraph input-ref-ans1="ans1Ref" input-ref-ans2="ans2Ref" '
          'input-ref-ans3="ans3Ref" width="100%" height="760px"]]',
        ),
      );
      expect(frage.fragetext, endsWith('[[/jsxgraph]]</div>'));
      expect(frage.allgemeinesFeedback, contains('<h4>Musterlösung</h4>'));
    });

    test(
      'Papierfassung zwischen Aufgabentext und Editor, Bilder als Dateien',
      () {
        final papier = PlanDruckFassungErzeuger(quellen).erzeuge(
          _aufgabe('selbsthaltung'),
          'motorsteuerung-mit-selbsthaltung',
        );
        final f = erzeuger.erzeuge(_aufgabe('selbsthaltung'));
        expect(f.dateien, papier.dateien);
        expect(
          f.dateien.keys,
          contains('motorsteuerung-mit-selbsthaltung-bauteile.svg'),
        );
        final t = f.fragetext;
        expect(
          t,
          contains(
            '\n${papier.html}\n<div class="ab-nicht-drucken">[[jsxgraph ',
          ),
        );
        expect(t.indexOf('<p>'), lessThan(t.indexOf(papier.html)));
        expect(t.indexOf(papier.html), lessThan(t.indexOf('[[jsxgraph')));
        expect(f.allgemeinesFeedback, isNot(contains('ab-nur-drucken')));
        final xml = f.alsXml(_version);
        expect(
          xml,
          contains(
            '<file name="motorsteuerung-mit-selbsthaltung-bauteile.svg" path="/" encoding="base64">',
          ),
        );
      },
    );

    test('der Start gehört dem Plan-Editor und lebt nur in STACK', () {
      final t = mitEntpacktemCode(frage.fragetext);
      expect(t, contains('window.PlanEditor'));
      expect(t, contains('window.PlanPruef.auswerter(AUFGABE'));
      expect(t, contains('Array.isArray(d.bauteile)'));
      expect(t, contains('request_access_to_input(ans3Ref, true)'));
      for (final nicht in [
        'LOGO_STAND',
        'logoHaupt',
        'Function.prototype.toString',
        'DATEINAME',
        'LogoEditor',
        'LogoPruef',
        '.bloecke',
        'global.PlanAndockfeld = ',
        'global.PlanZuordnung = ',
        'global.PlanProgramm = ',
        'global.PlanProgrammAnzeige = ',
      ]) {
        expect(t.contains(nicht), isFalse, reason: nicht);
      }
    });

    test('der Block trägt alle Dateien des Editors in Ladereihenfolge', () {
      _erwarteInReihenfolge(mitEntpacktemCode(frage.fragetext), [
        for (final d in _kernDateien)
          if (!planLogoKernDateien.contains(d)) d,
        ...planEditorDateien,
      ]);
    });

    test(
      'mit LOGO! trägt er auch ihren Kern und den Editor ihres Programms',
      () {
        final j = _json('selbsthaltung');
        final mitLogo = erzeuger.erzeuge(
          _ausJson({
            ...mitK1(j),
            'musterloesung': selbsthaltungMitLogo(),
            'gegenproben': <Object?>[],
          }),
        );
        final text = mitEntpacktemCode(mitLogo.fragetext);
        final feedback = mitEntpacktemCode(mitLogo.allgemeinesFeedback);
        _erwarteInReihenfolge(text, [
          ..._kernDateien,
          ...planEditorDateien,
          ...planLogoEditorDateien,
        ]);
        // Die Musterlösung zeigt das Programm, aber nur im Lesemodus: ohne die
        // Hilfetexte zu den Bausteinen.
        _erwarteInReihenfolge(feedback, [
          for (final d in planLogoEditorDateien)
            if (d != logikHilfeDatei) d,
        ]);
        expect(text, contains('LOGO_HILFE = '));
        expect(feedback, isNot(contains('LOGO_HILFE = ')));
      },
    );

    test('planEditorDateien ist die Liste von erstellen.html', () {
      final html = _lies('web/stromlaufplan/editor/erstellen.html');
      final seite = [
        for (final m in RegExp(r'<script src="([^"]+)"').allMatches(html))
          p.posix.normalize(p.posix.join('stromlaufplan/editor', m[1]!)),
      ];
      // `erstellseite.js` lädt nur die Seite des Erstellmodus, und `abgabe.js`
      // steht in keiner Frage: Die Seite liest damit abgegebene Stände.
      // Die Seite bekommt jede Aufgabe und nennt deshalb auch die Zeitkerne.
      expect(seite, [
        for (final d in PlanQuellen.alleDateien) d.replaceAll(r'\', '/'),
        ...gemeinsameEditorDateien,
        abgabeDatei,
        ...planEditorDateien.skip(gemeinsameEditorDateien.length),
        ...planErstellDateien,
        ...planLogoEditorDateien,
        ...planLogoZeitEditorDateien,
        'gemeinsam/editor/erstellseite.js',
      ]);
      final stile = [
        for (final m in RegExp(
          r'<link rel="stylesheet" href="([^"]+)"',
        ).allMatches(html))
          p.posix.normalize(p.posix.join('stromlaufplan/editor', m[1]!)),
      ];
      expect(stile, [
        ...planEditorStile,
        planErstellStil,
        ...planLogoStile,
        seitenStil,
      ]);
    });

    test('kein Testfall fehlt, jede Eingabe passt in 255 Zeichen', () {
      final a = _aufgabe('wendeschuetz');
      expect(frage.ausgelasseneTests, 0);
      expect(frage.tests, hasLength(2 + a.gegenproben.length + 1));
      for (final t in frage.tests) {
        expect(t.eingaben.keys, ['ans1', 'ans2', 'ans3']);
        for (final e in t.eingaben.entries) {
          expect(
            utf8.encode(e.value).length,
            lessThanOrEqualTo(255),
            reason: '${t.beschreibung} ${e.key}',
          );
          expect(e.value.runes.length, lessThanOrEqualTo(255));
          // Die XML maskiert in den Eingaben nichts.
          expect(RegExp('[&<>]').hasMatch(e.value), isFalse, reason: e.value);
        }
        expect(t.eingaben['ans2'], '"{}"');
        expect(t.eingaben['ans1'], matches(RegExp(r'^\[2(,\d+){4}\]$')));
      }
    });
  });

  group('Testfälle', () {
    for (final name in _namen) {
      test(name, () {
        final a = _aufgabe(name);
        final frage = erzeuger.erzeuge(a);
        final hoechst = a.anforderungen.fold(0, (s, x) => s + x.punkte);
        final faelle = [
          ('Musterlösung', a.musterloesung!, null),
          ('leere Abgabe', Stromlaufplan.leer, null),
          for (final g in a.gegenproben) (g.name, g.schaltung, g.punkte),
        ];
        expect(frage.tests, hasLength(faelle.length + 1));
        final berichte = kern.bewerte(a, [for (final f in faelle) f.$2]);
        for (final (i, f) in faelle.indexed) {
          final t = frage.tests[i];
          expect(t.beschreibung, startsWith('${f.$1}: '));
          final erwartet = f.$3 ?? berichte[i].punkte;
          expect(t.punkte, closeTo(erwartet / hoechst, 0.0001), reason: f.$1);
          expect(t.hinweis, erwartet == hoechst ? 'prt1-1-T' : 'prt1-1-F');
          expect(t.abzug, erwartet == hoechst ? 0 : 0.1);
        }
        // Die Musterlösung hat alle Punkte, der leere Plan keine.
        expect(frage.tests.first.punkte, 1);
        expect(frage.tests[1].punkte, 0);
        final fremd = frage.tests.last;
        expect(
          fremd.beschreibung,
          'Auswertung gehört nicht zur Schaltung: 0 von $hoechst Punkten',
        );
        expect(fremd.punkte, 0);
        // Die Antwort des leeren Plans mit der Auswertung der Musterlösung.
        expect(fremd.eingaben['ans1'], frage.tests[1].eingaben['ans1']);
        expect(fremd.eingaben['ans3'], isNot(frage.tests[1].eingaben['ans3']));
      });
    }

    test('festgelegte Punkte der Lehrkraft gelten, sonst der Kern', () {
      final j = _json('selbsthaltung');
      final erste = Map<String, Object?>.from(
        (j['gegenproben'] as List).first as Map,
      )..['punkte'] = 7;
      final frage = erzeuger.erzeuge(
        _ausJson({
          ...j,
          'gegenproben': [erste],
        }),
      );
      expect(frage.tests[2].punkte, closeTo(7 / 31, 0.0001));
    });

    test('ein zu langer Rückmeldetext wird gekürzt, der Hash passt dazu', () {
      var gekuerzt = 0;
      for (final name in _namen) {
        final a = _aufgabe(name);
        final frage = erzeuger.erzeuge(a);
        final d = frageDatenAusFragenvariablen(frage.variablen);
        for (final (i, plan) in [
          a.musterloesung!,
          Stromlaufplan.leer,
          ...[for (final g in a.gegenproben) g.schaltung],
        ].indexed) {
          final ans3 = frage.tests[i].eingaben['ans3']!;
          expect(utf8.encode(ans3).length, lessThanOrEqualTo(255));
          if (!ans3.endsWith('…"')) continue;
          gekuerzt++;
          final r = rechneAbnahmeNach(
            kern,
            d,
            ans1: frage.tests[i].eingaben['ans1']!,
            ans2: jsonEncode(plan.alsJson()),
            ans3: ans3,
          );
          expect((r as AbnahmeGerechnet).bestaetigt, isTrue);
        }
      }
      expect(
        gekuerzt,
        greaterThan(0),
        reason: 'die Beispiele haben lange Texte',
      );
    });
  });

  group('Was die Lernenden erreicht', () {
    for (final name in _namen) {
      final basis = _json(name);
      for (final feedback in [false, true]) {
        for (final muster in [false, true]) {
          test('$name, feedback=$feedback, musterloesung=$muster', () {
            final a = _ausJson(
              _mitGeheimem({
                ...basis,
                'anzeige': {
                  ...(basis['anzeige'] as Map),
                  'feedback': feedback,
                  'musterloesung': muster,
                },
              }),
            );
            final frage = erzeuger.erzeuge(a);
            final text = mitEntpacktemCode(frage.fragetext);
            final feedbackText = mitEntpacktemCode(frage.allgemeinesFeedback);
            final xml = mitEntpacktemCode(frage.alsXml(_version));
            final lernende = _fuerLernende(xml);

            // Nichts Unbekanntes, keine Entscheidung der Lehrkraft und keine
            // Gegenprobe, nirgends außer im Kommentar und in den Testfällen.
            expect(lernende.contains(_geheim), isFalse);
            expect(lernende.contains('anlaufschutz'), isFalse);
            expect(lernende.contains('gegenproben'), isFalse);
            for (final g in a.gegenproben) {
              expect(
                lernende.contains(jsonEncode(g.name)),
                isFalse,
                reason: g.name,
              );
            }
            // Der Kommentar trägt alles; den Rundweg prüft die Ablage.
            expect(_variablen(xml), contains('$_geheim-gegenprobe'));

            // Die Anforderungen stehen immer darin (der Editor bewertet im
            // Browser, ADR 0008), ihre Texte nur mit Rückmeldung.
            for (final x in a.anforderungen) {
              expect(text.contains('"id":${jsonEncode(x.id)}'), isTrue);
              expect(text.contains('"punkte":${x.punkte}'), isTrue);
              if (x.text == null) continue;
              final feld = '"text":${jsonEncode(x.text)}';
              expect(lernende.contains(feld), feedback, reason: x.id);
            }

            // Die Musterlösung im Fragetext nur mit ihrem Schalter.
            final nurMuster = _nurImMuster(a);
            expect(text.contains(nurMuster), muster);
            expect(text.contains('"musterloesung":{'), muster);
            // Das allgemeine Feedback zeigt Moodle nach den
            // Überprüfungsoptionen: Die Musterlösung steht immer darin, sonst
            // nichts von der Aufgabe.
            expect(feedbackText, contains(nurMuster));
            for (final nicht in ['anforderungen', 'ausdruck', 'regel']) {
              expect(feedbackText.contains('"$nicht"'), isFalse, reason: nicht);
            }
            // Die Vorgabe und die Beschriftungsstufen sind die der Lernenden.
            expect(text, contains('"ausgangsstellung":{"bauteile"'));
            expect(text, contains('"beschriftung":{"kennzeichen":'));
            expect(
              text,
              contains('"vorgabe_gesperrt":${_json(name)['vorgabe_gesperrt']}'),
            );
          });
        }
      }
    }

    test('die Aufgabe im Fragetext hat genau die benannten Felder', () {
      final a = _ausJson(_mitGeheimem(_json('wendeschuetz')));
      final e = planEditorAufgabe(a);
      Set<String> schluessel(Object? o) =>
          (o as Map).keys.cast<String>().toSet();
      expect(schluessel(e), {
        'titel',
        'aufgabentext',
        'betriebsmittel',
        'beschriftung',
        'vorgabe_gesperrt',
        'anforderungen',
        'anzeige',
        'ausgangsstellung',
      });
      for (final b in e['betriebsmittel'] as List) {
        expect(
          schluessel(b).difference({'kennzeichen', 'art', 'text', 'zeit'}),
          isEmpty,
        );
      }
      for (final x in e['anforderungen'] as List) {
        expect(
          schluessel(x).difference({
            'id',
            'art',
            'ausdruck',
            'regel',
            'punkte',
            'kategorie',
            'setzt_voraus',
            'text',
          }),
          isEmpty,
        );
      }
      expect(
        schluessel(e['ausgangsstellung'])
            .difference({'bauteile', 'leitungen', 'strompfade'}),
        isEmpty,
      );
      expect(
        schluessel(e['anzeige']).difference({
          'feedback',
          'musterloesung',
          'export',
          'zwischenablage',
          'vollbild',
        }),
        isEmpty,
      );
    });

    test(
      'Vollbild steht nur in den Daten, der Start gibt die Option nie mit',
      () {
        final a = _mit(
          _json('selbsthaltung'),
          export: true,
          weitere: {'vollbild': true},
        );
        final frage = erzeuger.erzeuge(a);
        final text = mitEntpacktemCode(frage.fragetext);
        expect(text, contains('"vollbild":true'));
        expect(
          text,
          isNot(matches(RegExp(r'\bo\d?\.vollbild|vollbild:\s*true'))),
        );
      },
    );
  });

  group('Ablage der Stromlaufplanaufgabe', () {
    const sonder = 'Schütz „Ü“ "q" \\ < & > */ /* // \' ]]> {@x@}';

    Stromlaufplanaufgabe sonderAufgabe() {
      final j = _json('selbsthaltung');
      j['titel'] = 'Titel $sonder';
      j['aufgabentext'] = 'Text $sonder';
      ((j['anforderungen'] as List).first as Map)['text'] = 'Anf $sonder';
      ((j['betriebsmittel'] as List).first as Map)['text'] = 'BM $sonder';
      return _ausJson(j);
    }

    test('der Kommentar ist die erste Zeile und beendet sich nie selbst', () {
      final zeile = aufgabeAlsKommentar(sonderAufgabe());
      expect(zeile, startsWith('/* ELEKTRO_STROMLAUFPLANAUFGABE {'));
      expect(zeile.indexOf('*/'), zeile.length - 2);
      expect(zeile.contains('/*', 2), isFalse);
      expect(zeile.contains('\n'), isFalse);
    });

    test('Hin- und Rückweg mit Sonderzeichen', () {
      final a = sonderAufgabe();
      expect(
        aufgabeAusFragenvariablen(aufgabeAlsKommentar(a)).alsJson(),
        a.alsJson(),
      );
      // Die Sonderzeichen kommen nur im Kommentar vor; den Fragetext prüft
      // pruefeCode, weshalb hier ohne „]]>“ und „{@“ erzeugt wird.
      final j = a.alsJson();
      for (final k in ['titel', 'aufgabentext']) {
        j[k] = (j[k] as String).replaceAll(']]>', '').replaceAll('{@x@}', '');
      }
      ((j['anforderungen'] as List).first as Map)['text'] = 'a */ /* & < >';
      ((j['betriebsmittel'] as List).first as Map)['text'] = 'Ü „“ " \\';
      final b = _ausJson(j);
      final xml = erzeuger.erzeuge(b).alsXml(_version);
      expect(aufgabeAusStackXml(xml).alsJson(), b.alsJson());
    });

    test('alles überlebt: Gegenproben, unbekannte Felder, Pläne', () {
      final a = _ausJson(_mitGeheimem(_json('wendeschuetz')));
      final xml = erzeuger.erzeuge(a).alsXml(_version);
      expect(aufgabeAusStackXml(xml).alsJson(), a.alsJson());
    });

    test('Frage-Daten: Rundlauf aus den Fragenvariablen', () {
      final a = _aufgabe('selbsthaltung');
      final frage = erzeuger.erzeuge(a);
      final d = frageDatenAusFragenvariablen(frage.variablen);
      expect(d.aufgabe.alsJson(), a.alsJson());
      expect(d.hoechst, frage.punkte);
      expect(d.kennung, _zahlen(frage.variablen).kennung);
      expect(d.schluessel, _zahlen(frage.variablen).schluessel);
    });

    test('Rückweg aus XML mit CDATA und aus einer Kategorie', () {
      final a = _aufgabe('selbsthaltung');
      String frage(String vars) =>
          '<question type="stack"><questionvariables><text><![CDATA[$vars]]>'
          '</text></questionvariables></question>';
      final fremd = frage('x: 1;');
      final eigen = frage('${aufgabeAlsKommentar(a)}\nlk_a: 1;');
      expect(
        aufgabeAusStackXml('<quiz>$fremd$eigen</quiz>').alsJson(),
        a.alsJson(),
      );
      expect(
        () => aufgabeAusStackXml('<quiz>$eigen$fremd$eigen</quiz>'),
        throwsA(isA<FormatFehler>()),
      );
    });

    test('neue Version: Vorgänger aus einem moocp-Export', () {
      final frage = erzeuger.erzeuge(_aufgabe('selbsthaltung'));
      final export = frage
          .alsXml(_version)
          .replaceFirst('<quiz>\n', '<quiz>\n<!-- question: 18214  -->\n')
          .replaceFirst(
            '<idnumber>${frage.idnummer}</idnumber>',
            '<idnumber>alte-nummer</idnumber>',
          );
      final v = vorgaengerAusStackXml(export)!;
      expect((v.frageId, v.idnummer), (18214, 'alte-nummer'));
      final neu = frage.alsXml(_version, vorgaenger: v);
      expect(neu, contains('<quiz>\n<!-- question: 18214  -->\n  <question'));
      expect(neu, contains('<idnumber>alte-nummer</idnumber>'));
      expect(vorgaengerAusStackXml(frage.alsXml(_version)), isNull);
    });

    test('die Frage einer Logikaufgabe ist keine Stromlaufplanaufgabe', () {
      expect(
        () => aufgabeAusFragenvariablen('/* ELEKTRO_LOGIKAUFGABE {} */'),
        throwsA(isA<FormatFehler>()),
      );
      expect(
        () => aufgabeAusFragenvariablen('lk_a: 1;'),
        throwsA(isA<FormatFehler>()),
      );
      expect(
        vorgaengerAusStackXml(
          '<!-- question: 5 -->\n<question><questionvariables><text>'
          '/* ELEKTRO_LOGIKAUFGABE {} */</text></questionvariables>'
          '<idnumber>x</idnumber></question>',
        ),
        isNull,
      );
    });

    test('Kennung der Frage in Moodle aus dem Titel', () {
      expect(
        planIdnummerZu('Wendeschütz Q1/Q2'),
        startsWith('plan-wendeschuetz'),
      );
    });
  });

  group('Blöcke und Fehler', () {
    test('beide Blöcke sind übersetzbare JavaScript-Programme', () {
      final engine = JsEngine();
      addTearDown(engine.freigeben);
      for (final name in _namen) {
        final a = _mit(_json(name), feedback: true, muster: true, export: true);
        for (final code in [
          planEditorCode(quellen, a, kennung: 1, schluessel: 2),
          planMusterCode(quellen, a),
        ]) {
          final r = engine.auswerten(
            '(function(){ new Function(${jsonEncode(code)}); return 1; })()',
          );
          expect(r.istFehler, isFalse, reason: r.text);
        }
      }
    });

    test('Verbotenes im Code der Quellen ergibt keine Frage', () {
      final mitFetch = PlanStackQuellen(
        kernGemeinsam: quellen.kernGemeinsam,
        sim: quellen.sim,
        pruef: '${quellen.pruef}\nfetch(1);',
        editor: quellen.editor,
        editorCss: quellen.editorCss,
        abnahmeMac: quellen.abnahmeMac,
      );
      expect(
        () => PlanStackFrageErzeuger(
          kern,
          mitFetch,
        ).erzeuge(_aufgabe('selbsthaltung')),
        throwsA(isA<StackFrageFehler>()),
      );
    });

    test('unvollständige Aufgabe wird gemeldet', () {
      for (final feld in ['musterloesung', 'titel']) {
        final j = _json('selbsthaltung')..remove(feld);
        expect(
          () => erzeuger.erzeuge(_ausJson(j)),
          throwsA(isA<FormatFehler>()),
          reason: feld,
        );
      }
      final j = _json('selbsthaltung');
      j['anforderungen'] = [
        for (final a in j['anforderungen'] as List)
          {...(a as Map).cast<String, Object?>(), 'punkte': 0},
      ];
      expect(() => erzeuger.erzeuge(_ausJson(j)), throwsA(isA<FormatFehler>()));
    });

    test('der Block der Musterlösung braucht eine Musterlösung', () {
      final j = _json('selbsthaltung')..remove('musterloesung');
      expect(
        () => planMusterCode(quellen, _ausJson(j)),
        throwsA(isA<StackFrageFehler>()),
      );
    });
  });

  group('Abnahme in Dart', () {
    // Die Testfälle der Frage tragen zu jedem Plan ans1 und ans3, wie der
    // Editor sie schreibt; ans2 ist dort ein Platzhalter, hier der Plan.
    for (final name in _namen) {
      test('$name: jede Antwort der Testfälle ist bestätigt und passt', () {
        final a = _aufgabe(name);
        final frage = erzeuger.erzeuge(a);
        final d = frageDatenAusFragenvariablen(frage.variablen);
        final plaene = [
          a.musterloesung!,
          Stromlaufplan.leer,
          for (final g in a.gegenproben) g.schaltung,
        ];
        for (final (i, plan) in plaene.indexed) {
          final t = frage.tests[i];
          final r = rechneAbnahmeNach(
            kern,
            d,
            ans1: t.eingaben['ans1']!,
            ans2: jsonEncode(plan.alsJson()),
            ans3: t.eingaben['ans3']!,
          ) as AbnahmeGerechnet;
          expect(r.antwortPasst, isTrue, reason: t.beschreibung);
          expect(r.bestaetigt, isTrue, reason: t.beschreibung);
          expect(
            r.auswertung!.punkte,
            r.bericht.punkte,
            reason: t.beschreibung,
          );
          expect(r.bericht.hoechstpunkte, d.hoechst);
          expect(t.punkte, closeTo(r.auswertung!.punkte / d.hoechst, 0.0001));
        }
        // Die Auswertung der Musterlösung zum leeren Plan wird nicht bestätigt.
        final fremd = frage.tests.last;
        final r = rechneAbnahmeNach(
          kern,
          d,
          ans1: fremd.eingaben['ans1']!,
          ans2: jsonEncode(Stromlaufplan.leer.alsJson()),
          ans3: fremd.eingaben['ans3']!,
        ) as AbnahmeGerechnet;
        expect(r.bestaetigt, isFalse);
      });
    }

    test('gefälschte Antworten werden erkannt', () {
      final a = _aufgabe('selbsthaltung');
      final frage = erzeuger.erzeuge(a);
      final d = frageDatenAusFragenvariablen(frage.variablen);
      final muster = frage.tests.first.eingaben;
      final leer = frage.tests[1].eingaben;
      AbnahmeGerechnet rechne(String ans1, Stromlaufplan plan, String ans3) =>
          rechneAbnahmeNach(
            kern,
            d,
            ans1: ans1,
            ans2: jsonEncode(plan.alsJson()),
            ans3: ans3,
          ) as AbnahmeGerechnet;

      // Die Auswertung der Musterlösung mit anderen Punkten.
      final teile = muster['ans3']!.replaceAll('"', '').split(';');
      final mehr = rechne(
        muster['ans1']!,
        a.musterloesung!,
        '${d.hoechst - 1};${teile.skip(1).join(';')}',
      );
      expect(mehr.bestaetigt, isFalse);
      // Der Fingerabdruck eines anderen Plans zur Auswertung der Musterlösung.
      final anderer = rechne(leer['ans1']!, a.musterloesung!, muster['ans3']!);
      expect(anderer.bestaetigt, isFalse);
      expect(anderer.antwortPasst, isFalse);
      // Auswertung und Fingerabdruck der Musterlösung zu einem anderen Plan in
      // ans2: Maxima nimmt nur ans1 und ans3 ab; die Bibliothek merkt es.
      final umgetauscht = rechne(
        muster['ans1']!,
        Stromlaufplan.leer,
        muster['ans3']!,
      );
      expect(umgetauscht.bestaetigt, isTrue);
      expect(umgetauscht.antwortPasst, isFalse);
      // Zu viele Punkte.
      expect(
        rechne(
          muster['ans1']!,
          a.musterloesung!,
          '${d.hoechst + 1};${teile.skip(1).join(';')}',
        ).bestaetigt,
        isFalse,
      );
    });

    test('unlesbare Antworten', () {
      final a = _aufgabe('selbsthaltung');
      final d = frageDatenAusFragenvariablen(erzeuger.erzeuge(a).variablen);
      final plan = jsonEncode(Stromlaufplan.leer.alsJson());
      expect(
        rechneAbnahmeNach(kern, d, ans1: 'x', ans2: plan, ans3: ''),
        isA<AbnahmeUnlesbar>().having(
          (u) => u.grund,
          'grund',
          startsWith('ans1'),
        ),
      );
      expect(
        rechneAbnahmeNach(kern, d, ans1: '[[1]]', ans2: plan, ans3: ''),
        isA<AbnahmeUnlesbar>(),
      );
      expect(
        rechneAbnahmeNach(kern, d, ans1: '[2,1]', ans2: '{}', ans3: ''),
        isA<AbnahmeUnlesbar>().having(
          (u) => u.grund,
          'grund',
          startsWith('ans2'),
        ),
      );
      // Ein Plan, den der Kern nicht liest, passt zu keinem Fingerabdruck.
      final r = rechneAbnahmeNach(
        kern,
        d,
        ans1: '[2,1]',
        ans2: '{"bauteile":[{"id":"B1","typ":"gibtesnicht","x":0,"y":0}],"leitungen":[]}',
        ans3: '',
      ) as AbnahmeGerechnet;
      expect(r.antwortPasst, isFalse);
      expect(r.bestaetigt, isFalse);
      expect(r.auswertung, isNull);
    });
  });
}
