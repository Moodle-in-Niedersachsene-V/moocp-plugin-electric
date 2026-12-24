// Misst, wie groß die STACK-Frage einer Stromlaufplanaufgabe mit einer
// LOGO! 230RCE wird, wenn beide Blöcke zusätzlich den Simulationskern der
// Logikaufgabe und den Logikeditor tragen. Die Aufgabe ist die Wendeschaltung
// mit der Verriegelung in Programm und Verdrahtung (Fall 3 in
// messung_logo_test.dart). Prüft nur, dass die erweiterte Frage sich erzeugen
// lässt und ihr Code übersetzbar ist; deshalb Tag `messung`, standardmäßig
// übersprungen:
//
//   dart test test/stromlaufplan/messung_groesse_test.dart --run-skipped -t messung -r expanded
//
// Die Papierfassung zeichnet in beiden Läufen der unveränderte Editor: Ein
// Symbol der LOGO! im Bauteilbogen ist in den Zahlen nicht enthalten.
@Tags(['messung'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/stack/stack_text.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_druck_fassung.dart';
import 'package:elektro/features/stromlaufplan/data/plan_quellen.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_frage.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

const _logoSim = 'logik/kern/logo-sim.js';
const _planLogo = 'stromlaufplan/kern/plan-logo.js';
const _logikHilfe = 'logik/editor/hilfe.js';
const _logikEditor = 'logik/editor/editor.js';
const _logikStil = 'logik/editor/editor.css';

/// Die Grenze für die Frage mit LOGO! (1,65 MB).
const _grenze = 1650000;

/// Die Anschlussbezeichnungen je Bauteiltyp, die die Formregel verlangt.
const _bezeichnungen = {
  'taster_s': {'o': '13', 'u': '14'},
  'taster_oe': {'o': '11', 'u': '12'},
  'oeffner': {'o': '21', 'u': '22'},
  'spule': {'o': 'A1', 'u': 'A2'},
  'hauptkontakt3': _pole3,
  'motorschutzrelais': _pole3,
  'sicherung3': _pole3,
};
const _pole3 = {
  'o1': '1', 'u1': '2', 'o2': '3', 'u2': '4', 'o3': '5', 'u3': '6', //
};

Map<String, Object?> _baustein(
  String id,
  String typ,
  List<String> ein, {
  List<int> negiert = const [],
}) => {
  'id': id,
  'typ': typ,
  'ein': ein,
  if (negiert.isNotEmpty) 'neg_ein': negiert,
};

/// Die Wendeschaltung mit LOGO! wie Fall 3 in messung_logo_test.dart: S1 an I1,
/// S2 an I2, S0 und F2 an I3; Programm und Spulenpfade verriegeln.
Map<String, Object?> _wendeschuetzMitLogo() {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('F3', 'sicherung3', 'F3')
    ..bauteil('Q1H', 'hauptkontakt3', 'Q1')
    ..bauteil('Q2H', 'hauptkontakt3', 'Q2')
    ..bauteil('F2', 'motorschutzrelais', 'F2')
    ..bauteil('M', 'motor3', 'M1');
  for (final (k, klemme) in ['u1', 'v1', 'w1'].indexed) {
    final p = k + 1;
    s
      ..kette(['L$p', 'F3.o$p'])
      ..kette(['F3.u$p', 'Q1H.o$p'])
      ..kette(['F3.u$p', 'Q2H.o$p'])
      ..kette(['Q1H.u$p', 'F2.o$p'])
      ..kette(['Q2H.u$p', 'F2.o${4 - p}'])
      ..kette(['F2.u$p', 'M.$klemme']);
  }
  s
    ..bauteil('F1', 'ls1', 'F1')
    ..bauteil('F2H', 'oeffner', 'F2')
    ..bauteil('S0', 'taster_oe', 'S0')
    ..kette(['L1', 'F1.o1'])
    ..kette(['F1.u1', 'F2H.o'])
    ..kette(['F2H.u', 'S0.o'])
    ..kette(['S0.u', 'K.i3'])
    ..kette(['F1.u1', 'K.l1'])
    ..kette(['K.n', 'N']);
  for (final (name, eingang) in [('S1', 'i1'), ('S2', 'i2')]) {
    s
      ..bauteil(name, 'taster_s', name)
      ..kette(['F1.u1', '$name.o'])
      ..kette(['$name.u', 'K.$eingang']);
  }
  for (final (n, anderes) in [(1, 2), (2, 1)]) {
    s
      ..bauteil('A$n', 'spule', 'Q$n')
      ..kette(['F1.u1', 'K.q${n}1'])
      ..bauteil('V$n', 'oeffner', 'Q$anderes')
      ..kette(['K.q${n}2', 'V$n.o'])
      ..kette(['V$n.u', 'A$n.o'])
      ..kette(['A$n.u', 'N']);
  }
  s.bauteil('K', 'logo', 'K1');
  final plan = s.plan;
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    final typ = b['typ'];
    if (typ == 'logo') {
      b['inneres'] = {
        'bloecke': [
          _baustein('B1', 'OR', ['I1', 'Q1']),
          _baustein('B2', 'AND', ['B1', 'I3', 'I2', 'Q2'], negiert: [3, 4]),
          _baustein('Q1', 'Q', ['B2']),
          _baustein('B3', 'OR', ['I2', 'Q2']),
          _baustein('B4', 'AND', ['B3', 'I3', 'I1', 'Q1'], negiert: [3, 4]),
          _baustein('Q2', 'Q', ['B4']),
        ],
      };
    }
    b['anschluesse'] = typ == 'oeffner' && b['bmk'] == 'F2'
        ? {'o': '95', 'u': '96'}
        : _bezeichnungen[typ] ?? <String, String>{};
  }
  return plan;
}

Stromlaufplanaufgabe _aufgabe() {
  final j = beispielAufgabe('wendeschuetz');
  return Stromlaufplanaufgabe.ausJson(
    JsonObjekt.von({
      ...j,
      'betriebsmittel': [
        ...j['betriebsmittel'] as List,
        {'kennzeichen': 'K1', 'art': 'logo', 'text': 'Kleinsteuerung'},
      ],
      'musterloesung': _wendeschuetzMitLogo(),
    }, 'Aufgabe'),
  );
}

String _lies(String unter) =>
    File('web/$unter').readAsStringSync().replaceAll('\r\n', '\n');

int _bytes(String text) => utf8.encode(text).length;

/// Der Prüfkern mit der LOGO!: die LOGO!-Kerne zwischen Simulation und
/// Bewertung.
Future<JsStromlaufplanPruefkern> _kernMitLogo() async {
  final q = await PlanQuellen.ausWebOrdner();
  final vorPruef = q.kern.length - 1;
  return JsStromlaufplanPruefkern.laden(
    quellen: PlanQuellen([
      ...q.kern.sublist(0, vorPruef),
      _lies(_logoSim),
      _lies(_planLogo),
      q.kern[vorPruef],
    ], q.modell),
  );
}

void main() {
  test('Größe der Frage mit LOGO!', () async {
    final kern = await _kernMitLogo();
    addTearDown(kern.freigeben);
    final ohne = await PlanStackQuellen.ausWebOrdner();
    final mit = PlanStackQuellen(
      kernGemeinsam: ohne.kernGemeinsam,
      sim: [ohne.sim, _lies(_logoSim), _lies(_planLogo)].join('\n'),
      pruef: ohne.pruef,
      hilfe: ohne.hilfe,
      editor: [ohne.editor, _lies(_logikHilfe), _lies(_logikEditor)].join('\n'),
      editorCss: [ohne.editorCss, _lies(_logikStil)].join('\n'),
      abnahmeMac: ohne.abnahmeMac,
    );
    final aufgabe = _aufgabe();

    StackFrage frage(PlanStackQuellen q) => PlanStackFrageErzeuger(
      kern,
      q,
      zufall: Random(7),
      druck: PlanDruckFassungErzeuger(ohne),
    ).erzeuge(aufgabe);

    final frageOhne = frage(ohne);
    final frageMit = frage(mit);
    final xmlOhne = _bytes(frageOhne.alsXml('2026101500'));
    final xmlMit = _bytes(frageMit.alsXml('2026101500'));

    final engine = JsEngine();
    addTearDown(engine.freigeben);
    for (final code in [
      planEditorCode(mit, aufgabe, kennung: 1, schluessel: 2),
      planMusterCode(mit, aufgabe),
    ]) {
      final r = engine.auswerten(
        '(function(){ new Function(${jsonEncode(code)}); return 1; })()',
      );
      expect(r.istFehler, isFalse, reason: r.text);
    }
    expect(frageOhne.fragetext, isNot(contains('LogoSim')));
    expect(frageOhne.fragetext, isNot(contains('LogoEditor')));
    for (final block in [frageMit.fragetext, frageMit.allgemeinesFeedback]) {
      expect(block, contains('LogoSim'));
      expect(block, contains('LogoEditor'));
    }

    print('XML ohne Logikcode: $xmlOhne Byte');
    print('XML mit Logikcode:  $xmlMit Byte');
    print('Unterschied:        ${xmlMit - xmlOhne} Byte');
    print(
      'G5 (≤ $_grenze Byte): ${xmlMit <= _grenze ? 'eingehalten' : 'verfehlt'}, '
      'Abstand ${_grenze - xmlMit} Byte',
    );

    print('\nAngehängte Datei: roh -> vorbereitet (je Block) in Byte');
    var summe = 0;
    for (final datei in [_logoSim, _planLogo, _logikHilfe, _logikEditor]) {
      final fertig = _bytes(fuerStack(ohneKommentare(_lies(datei))));
      summe += fertig;
      print('  $datei: ${_bytes(_lies(datei))} -> $fertig');
    }
    // Das CSS geht mit seinen Kommentaren als JSON-Text in den Code.
    final css = _bytes(jsonEncode(_lies(_logikStil))) - 2;
    summe += css;
    print('  $_logikStil: ${_bytes(_lies(_logikStil))} -> $css');
    print('  Summe je Block: $summe, in beiden Blöcken: ${2 * summe}');

    // ans2 ist JSON.stringify(editor.schaltung()), also der Plan der Lösung.
    print('\nAntwort ans2 (Plan als JSON-Text) in Zeichen / Byte');
    void antwort(String name, Stromlaufplan plan) {
      final text = jsonEncode(plan.alsJson());
      print('  $name: ${text.length} / ${_bytes(text)}');
    }

    final logo = aufgabe.musterloesung!;
    final programm = jsonEncode(
      (logo.alsJson()['bauteile'] as List).cast<Map>().singleWhere(
        (b) => b['typ'] == 'logo',
      )['inneres'],
    );
    antwort('Fall 3 mit LOGO!', logo);
    print('  davon Programm (inneres): ${programm.length}');
    antwort(
      'Musterlösung wendeschuetz ohne LOGO!',
      Stromlaufplan.ausJson(
        JsonObjekt.von(beispielLoesung('wendeschuetz', 'muster'), 'Plan'),
      ),
    );
  }, timeout: Timeout.none);
}
