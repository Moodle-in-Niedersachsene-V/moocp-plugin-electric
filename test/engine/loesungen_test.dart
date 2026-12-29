// Die Musterlösungen je Engine-Nummer (`loesungen/<nummer>/<art>/<name>/`):
// Jede Engine, deren Lösungen die aktuelle laut Liste öffnet, hat welche, und
// der Editor von heute liest sie (`standLesen`) und bewertet sie mit der vollen
// Punktzahl. So fällt auf, wenn eine neue Engine alte Lösungen nicht mehr
// öffnet. Die Ordner freigegebener Engines ändert niemand. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/js_zugriff.dart';

class _Editor extends JsZugriff {
  _Editor(super.engine);
}

const _arten = ['logik', 'stromlaufplan'];
const _dateien = ['aufgabe.json', 'stand.json', 'abgabe.txt'];

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n').trimRight();

/// Die Namen der Musterlösungen der Engine [nummer] für die Aufgabenart [art].
List<String> _namen(int nummer, String art) {
  final ordner = Directory('test/engine/loesungen/$nummer/$art');
  if (!ordner.existsSync()) return const [];
  return [
    for (final e in ordner.listSync().whereType<Directory>())
      e.uri.pathSegments.lastWhere((t) => t.isNotEmpty),
  ]..sort();
}

void main() {
  final nummern = [
    for (var n = engineListe.last.oeffnetLoesungenAb; n <= aktuelleEngine; n++)
      n,
  ];
  // Ein Editor je Zusammenstellung der Quellen, wie das Element sie trägt: mit
  // Zeitbausteinen kommen Kalender, Zeitkern und deren Oberfläche dazu.
  final editoren = <String, _Editor>{};
  late StackQuellen quellen;
  late PlanStackQuellen planQuellen;
  late JsPruefkern kern;
  late JsStromlaufplanPruefkern planKern;

  setUpAll(() async {
    quellen = await StackQuellen.ausWebOrdner();
    planQuellen = await PlanStackQuellen.ausWebOrdner();
    kern = await JsPruefkern.laden();
    planKern = await JsStromlaufplanPruefkern.laden();
  });
  tearDownAll(() {
    for (final editor in editoren.values) {
      editor.freigeben();
    }
    kern.freigeben();
    planKern.freigeben();
  });

  Future<_Editor> editor(String name, String Function() code) async =>
      editoren[name] ??= _Editor(
        await JsZugriff.ladeEngine([], zusatz: code()),
      );

  Future<_Editor> logikEditor(Logikaufgabe aufgabe) =>
      editor('logik ${aufgabe.zeitbausteine}', () {
        final q = quellen.fuer(aufgabe);
        return '${q.logoSim}\n;${q.editorMitAbgabe}';
      });

  Future<_Editor> planEditor(Stromlaufplanaufgabe aufgabe) {
    final zeit = aufgabe.enthaeltLogo && aufgabe.zeitbausteine;
    return editor('plan $zeit', () {
      final p = planQuellen;
      return [
        p.kernGemeinsam,
        if (zeit) p.kalender,
        p.sim,
        zeit ? p.logoZeitKern : p.logoKern,
        p.pruef,
        zeit ? p.editorMitAbgabeOhneKalender : p.editorMitAbgabe,
        p.logoEditor,
        if (zeit) p.logoZeitEditor,
      ].join('\n;');
    });
  }

  test('jede Nummer, deren Lösungen die aktuelle Engine öffnet, hat '
      'vollständige Musterlösungen', () {
    final oeffnet =
        'Die Engine-Liste sagt, dass Engine $aktuelleEngine Lösungen ab Engine '
        '${engineListe.last.oeffnetLoesungenAb} öffnet';
    for (final nummer in nummern) {
      for (final art in _arten) {
        final namen = _namen(nummer, art);
        expect(
          namen,
          isNotEmpty,
          reason:
              'Unter test/engine/loesungen/$nummer/$art/ liegt keine '
              'Musterlösung. $oeffnet, dazu braucht jede Nummer welche.',
        );
        for (final name in namen) {
          for (final datei in _dateien) {
            final pfad = 'test/engine/loesungen/$nummer/$art/$name/$datei';
            expect(File(pfad).existsSync(), isTrue, reason: 'Es fehlt $pfad.');
          }
        }
        if (nummer > nummern.first) {
          final fehlend = _namen(nummer - 1, art).toSet()..removeAll(namen);
          expect(
            fehlend,
            isEmpty,
            reason:
                'Engine $nummer hat unter $art/ nicht alle Musterlösungen der '
                'Engine ${nummer - 1}: $oeffnet, jede bisher geprüfte Art von '
                'Lösung muss weiter geprüft werden.',
          );
        }
      }
    }
  });

  /// Der Stand aus `stand.json` und der aus `abgabe.txt`, wie der Editor ihn
  /// aus der Abgabe liest.
  List<String> staende(JsZugriff editor, String ordner) {
    final stand = _lies('$ordner/stand.json');
    final abgabe = editor.rufe('EditorTeile.abgabe.leseAbgabe', [
      _lies('$ordner/abgabe.txt'),
    ]);
    expect(abgabe, {'text': stand}, reason: '$ordner/abgabe.txt');
    return [stand, (abgabe as Map)['text'] as String];
  }

  for (final (nummer, name) in [
    for (final n in nummern)
      for (final name in _namen(n, 'logik')) (n, name),
  ]) {
    test('Engine $nummer, Logikaufgabe $name', () async {
      final ordner = 'test/engine/loesungen/$nummer/logik/$name';
      final json = _lies('$ordner/aufgabe.json');
      final aufgabe = Logikaufgabe.ausJsonText(json);
      final logik = await logikEditor(aufgabe);
      for (final stand in staende(logik, ordner)) {
        final gelesen = logik.wert(
          '(function(){ var a = $json; var r = LogoEditor.standLesen('
          '${jsonEncode(stand)}, a); if (r.fehler) return r; '
          'var f = LogoEditor._modell.neu(a).ladeFehler(r.schaltung); '
          'return f ? { fehler: f } : r; })()',
        ) as Map;
        expect(gelesen['fehler'], isNull, reason: ordner);
        final bericht = kern.bewerte(aufgabe, [
          Schaltung.ausJson(JsonObjekt.von(gelesen['schaltung'], 'schaltung')),
        ]).single;
        expect(bericht.gueltig, isTrue, reason: ordner);
        expect(
          bericht.punkte,
          aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte),
          reason: ordner,
        );
      }
    });
  }

  for (final (nummer, name) in [
    for (final n in nummern)
      for (final name in _namen(n, 'stromlaufplan')) (n, name),
  ]) {
    test('Engine $nummer, Stromlaufplanaufgabe $name', () async {
      final ordner = 'test/engine/loesungen/$nummer/stromlaufplan/$name';
      final json = _lies('$ordner/aufgabe.json');
      final aufgabe = Stromlaufplanaufgabe.ausJsonText(json);
      final plan = await planEditor(aufgabe);
      for (final stand in staende(plan, ordner)) {
        final gelesen = plan.wert(
          '(function(){ var a = $json; var r = PlanEditor.standLesen('
          '${jsonEncode(stand)}); if (r.fehler) return r; '
          'var f = new PlanModell(a).ladeFehler(r.schaltung); '
          'return f ? { fehler: f } : r; })()',
        ) as Map;
        expect(gelesen['fehler'], isNull, reason: ordner);
        final bericht = planKern.bewerte(aufgabe, [
          Stromlaufplan.ausJson(
            JsonObjekt.von(gelesen['schaltung'], 'schaltung'),
          ),
        ]).single;
        expect(bericht.gueltig, isTrue, reason: ordner);
        expect(
          bericht.punkte,
          aufgabe.anforderungen.fold(0, (s, a) => s + a.punkte),
          reason: ordner,
        );
      }
    });
  }
}
