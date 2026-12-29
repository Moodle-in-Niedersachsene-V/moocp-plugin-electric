// Die Musterlösungen je Engine-Nummer (`loesungen/<nummer>/`): Jede Engine,
// deren Lösungen die aktuelle laut Liste öffnet, hat welche, und der Editor von
// heute liest sie (`standLesen`) und bewertet sie mit der vollen Punktzahl. So
// fällt auf, wenn eine neue Engine alte Lösungen nicht mehr öffnet. Die Ordner
// freigegebener Engines ändert niemand. Kein Maxima nötig.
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

const _dateien = ['aufgabe.json', 'stand.json', 'abgabe.txt'];

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n').trimRight();

void main() {
  final nummern = [
    for (var n = engineListe.last.oeffnetLoesungenAb; n <= aktuelleEngine; n++)
      n,
  ];
  late _Editor logik;
  late _Editor plan;
  late JsPruefkern kern;
  late JsStromlaufplanPruefkern planKern;

  setUpAll(() async {
    final q = await StackQuellen.ausWebOrdner();
    final p = await PlanStackQuellen.ausWebOrdner();
    logik = _Editor(
      await JsZugriff.ladeEngine(
        [],
        zusatz: '${q.logoSim}\n;${q.editorMitAbgabe}',
      ),
    );
    plan = _Editor(
      await JsZugriff.ladeEngine(
        [],
        zusatz:
            '${p.kernGemeinsam}\n;${p.sim}\n;${p.logoKern}\n;${p.pruef}\n;'
            '${p.editorMitAbgabe}\n;${p.logoEditor}',
      ),
    );
    kern = await JsPruefkern.laden();
    planKern = await JsStromlaufplanPruefkern.laden();
  });
  tearDownAll(() {
    logik.freigeben();
    plan.freigeben();
    kern.freigeben();
    planKern.freigeben();
  });

  test('jede Nummer, deren Lösungen die aktuelle Engine öffnet, hat '
      'Musterlösungen', () {
    for (final nummer in nummern) {
      for (final art in ['logik', 'stromlaufplan']) {
        for (final datei in _dateien) {
          final pfad = 'test/engine/loesungen/$nummer/$art/$datei';
          expect(
            File(pfad).existsSync(),
            isTrue,
            reason:
                'Es fehlt $pfad: Die Engine-Liste sagt, dass Engine '
                '$aktuelleEngine Lösungen ab Engine '
                '${engineListe.last.oeffnetLoesungenAb} öffnet, dazu braucht '
                'jede Nummer Musterlösungen.',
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

  for (final nummer in nummern) {
    test('Engine $nummer, Logikaufgabe', () {
      final ordner = 'test/engine/loesungen/$nummer/logik';
      final json = _lies('$ordner/aufgabe.json');
      final aufgabe = Logikaufgabe.ausJsonText(json);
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

    test('Engine $nummer, Stromlaufplanaufgabe', () {
      final ordner = 'test/engine/loesungen/$nummer/stromlaufplan';
      final json = _lies('$ordner/aufgabe.json');
      final aufgabe = Stromlaufplanaufgabe.ausJsonText(json);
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
