// Misst, wie groß die STACK-Frage einer Stromlaufplanaufgabe mit einer
// LOGO! 230RCE wird, deren beide Blöcke zusätzlich den Simulationskern der
// Logikaufgabe und den Logikeditor tragen, neben der Frage derselben Aufgabe
// ohne LOGO!. Die Aufgabe mit LOGO! ist die Wendeschaltung mit der Verriegelung
// in Programm und Verdrahtung. Prüft nur, dass beide Fragen sich erzeugen lassen
// und ihr Code übersetzbar ist, und nennt die Größe der Logikaufgabe und der
// Elemente; deshalb Tag `messung`, standardmäßig übersprungen:
//
//   dart test test/stromlaufplan/messung_groesse_test.dart --run-skipped -t messung -r expanded
@Tags(['messung'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart'
    show PlanElementErzeuger;
import 'package:elektro/features/stromlaufplan/data/plan_quellen.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_kern_zugriff.dart';

/// Die Grenze für die Frage mit LOGO! (1,65 MB).
const _grenze = 1650000;

Stromlaufplanaufgabe _aufgabe(Map<String, Object?> j) =>
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

String _lies(String unter) =>
    File('web/$unter').readAsStringSync().replaceAll('\r\n', '\n');

int _bytes(String text) => utf8.encode(text).length;

void main() {
  test('Größe der Logikaufgabe und der Elemente', () async {
    final kern = await JsPruefkern.laden();
    addTearDown(kern.freigeben);
    final logikQuellen = await StackQuellen.ausWebOrdner();
    final logik = Logikaufgabe.ausJsonText(
      File('test/logik/beispiele/muehle-band/aufgabe.json').readAsStringSync(),
    );
    final frage = StackFrageErzeuger(
      kern,
      logikQuellen,
      zufall: Random(7),
    ).erzeuge(logik);
    print(
      'Logikfrage muehle-band (XML): ${_bytes(frage.alsXml('2026101500'))} Byte',
    );
    print(
      'Logik-Element muehle-band: '
      '${_bytes(ElementErzeuger(logikQuellen).erzeuge(logik).html)} Byte',
    );

    final planQuellen = await PlanStackQuellen.ausWebOrdner();
    final beispiel = beispielAufgabe('wendeschuetz');
    final mit = _aufgabe({
      ...mitK1(beispiel),
      'musterloesung': wendeschuetzMitLogo(verdrahtet: true),
      'gegenproben': <Object?>[],
    });
    for (final (name, a) in [
      ('ohne LOGO!', _aufgabe(beispiel)),
      ('mit LOGO!', mit),
    ]) {
      final datei = PlanElementErzeuger(planQuellen).erzeuge(a);
      print('Plan-Element $name: ${_bytes(datei.html)} Byte');
    }
  }, timeout: Timeout.none);

  test('Größe der Frage mit LOGO!', () async {
    final kern = await JsStromlaufplanPruefkern.laden();
    addTearDown(kern.freigeben);
    final quellen = await PlanStackQuellen.ausWebOrdner();
    final beispiel = beispielAufgabe('wendeschuetz');
    final ohne = _aufgabe(beispiel);
    final mit = _aufgabe({
      ...mitK1(beispiel),
      'musterloesung': wendeschuetzMitLogo(verdrahtet: true),
      'gegenproben': <Object?>[],
    });

    StackFrage frage(Stromlaufplanaufgabe a) =>
        PlanStackFrageErzeuger(kern, quellen, zufall: Random(7)).erzeuge(a);

    final frageOhne = frage(ohne);
    final frageMit = frage(mit);
    final xmlOhne = _bytes(frageOhne.alsXml('2026101500'));
    final xmlMit = _bytes(frageMit.alsXml('2026101500'));

    final engine = JsEngine();
    addTearDown(engine.freigeben);
    for (final code in [
      planEditorCode(quellen, mit, kennung: 1, schluessel: 2),
      planMusterCode(quellen, mit),
    ]) {
      final r = engine.auswerten(
        '(function(){ new Function(${jsonEncode(code)}); return 1; })()',
      );
      expect(r.istFehler, isFalse, reason: r.text);
    }

    print('XML ohne LOGO!: $xmlOhne Byte');
    print('XML mit LOGO!:  $xmlMit Byte');
    print('Unterschied:    ${xmlMit - xmlOhne} Byte');
    print(
      'G5 (≤ $_grenze Byte): ${xmlMit <= _grenze ? 'eingehalten' : 'verfehlt'}, '
      'Abstand ${_grenze - xmlMit} Byte',
    );

    print('\nDateien der LOGO!: roh -> vorbereitet (je Block) in Byte');
    var summe = 0;
    for (final datei in [...planLogoKernDateien, ...planLogoEditorDateien]) {
      final fertig = _bytes(fuerStack(ohneKommentareUndEinzug(_lies(datei))));
      summe += fertig;
      print('  $datei: ${_bytes(_lies(datei))} -> $fertig');
    }
    for (final datei in planLogoStile) {
      final css = _bytes(jsonEncode(ohneKommentareUndEinzug(_lies(datei)))) - 2;
      summe += css;
      print('  $datei: ${_bytes(_lies(datei))} -> $css');
    }
    final hilfe = _bytes(
      fuerStack(ohneKommentareUndEinzug(_lies(logikHilfeDatei))),
    );
    print(
      '  Summe im Fragetext: $summe, im Block der Musterlösung (ohne '
      '$logikHilfeDatei): ${summe - hilfe}',
    );

    final logikeditor = [
      for (final d in planLogoEditorDateien)
        if (d.startsWith('logik/') && d != logikHilfeDatei)
          _bytes(fuerStack(ohneKommentareUndEinzug(_lies(d)))),
      for (final d in planLogoStile)
        _bytes(jsonEncode(ohneKommentareUndEinzug(_lies(d)))) - 2,
    ].reduce((a, b) => a + b);
    print(
      '  Editor der Logikaufgabe mit CSS im Block der Musterlösung: '
      '$logikeditor',
    );

    // ans2 ist JSON.stringify(editor.schaltung()), also der Plan der Lösung.
    print('\nAntwort ans2 (Plan als JSON-Text) in Zeichen / Byte');
    void antwort(String name, Stromlaufplan plan) {
      final text = jsonEncode(plan.alsJson());
      print('  $name: ${text.length} / ${_bytes(text)}');
    }

    final logo = mit.musterloesung!;
    final programm = jsonEncode(
      (logo.alsJson()['bauteile'] as List).cast<Map>().singleWhere(
        (b) => b['typ'] == 'logo',
      )['inneres'],
    );
    antwort('Musterlösung mit LOGO!', logo);
    print('  davon Programm (inneres): ${programm.length}');
    antwort('Musterlösung wendeschuetz ohne LOGO!', ohne.musterloesung!);
  }, timeout: Timeout.none);
}
