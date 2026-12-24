// Misst die Suche der Bewertung für Pläne mit einer LOGO! 230RCE neben dem
// Plan ohne sie: Selbsthaltung, Wendeschaltung mit der Verriegelung nur im
// Programm, Wendeschaltung mit der Verriegelung in Programm und Verdrahtung und
// ein Belastungsfall mit acht Schaltern und vier RS-Gliedern. Zu den ersten drei
// Fällen stehen Punkte und nicht erfüllte Anforderungen dabei. Prüft nichts;
// deshalb Tag `messung`, standardmäßig übersprungen:
//
//   dart test test/stromlaufplan/messung_logo_test.dart --run-skipped -t messung
//
// Gemessen wird in QuickJS (wie im Plugin) und, falls `node` im Pfad liegt, in
// Node mit V8 (wie im Browser). Die Pläne sind fest, die Zeiten hängen vom
// Rechner und seiner Last ab.
@Tags(['messung'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

/// Die Anschlussbezeichnungen je Bauteiltyp, die die Formregel verlangt; bei den
/// Hilfskontakten die der ersten Ordnungsziffer.
const _bezeichnungen = {
  'taster_s': {'o': '13', 'u': '14'},
  'taster_oe': {'o': '11', 'u': '12'},
  'schliesser': {'o': '13', 'u': '14'},
  'oeffner': {'o': '21', 'u': '22'},
  'spule': {'o': 'A1', 'u': 'A2'},
  'ls1': {'o1': '1', 'u1': '2'},
  'hauptkontakt3': _pole3,
  'motorschutzschalter': _pole3,
  'motorschutzrelais': _pole3,
  'sicherung3': _pole3,
};
const _pole3 = {
  'o1': '1', 'u1': '2', 'o2': '3', 'u2': '4', 'o3': '5', 'u3': '6', //
};

/// Der Plan der Skizze, normgerecht beschriftet, mit dem Programm [bloecke] in
/// der LOGO!.
Map<String, Object?> _fertig(
  PlanSkizze s, [
  List<Map<String, Object?>>? bloecke,
]) {
  final plan = s.plan;
  for (final b in (plan['bauteile'] as List).cast<Map<String, Object?>>()) {
    final typ = b['typ'];
    if (typ == 'logo') b['inneres'] = {'bloecke': bloecke};
    b['anschluesse'] = typ == 'oeffner' && b['bmk'] == 'F2'
        ? {'o': '95', 'u': '96'}
        : _bezeichnungen[typ] ?? <String, String>{};
  }
  return plan;
}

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

/// Die Speisung der Steuerung hinter F1 und der gemeinsame Aus-Zweig: Der Öffner
/// von F2 liegt in Reihe mit S0 am Eingang [eingang] der LOGO!. In der Reihe zur
/// Spule vergäße das Programm den Befehl beim Auslösen nicht, und das Schütz
/// zöge nach dem Zurücksetzen von selbst wieder an.
void _steuerung(PlanSkizze s, String eingang) {
  s
    ..bauteil('F1', 'ls1', 'F1')
    ..bauteil('F2H', 'oeffner', 'F2')
    ..bauteil('S0', 'taster_oe', 'S0')
    ..kette(['L1', 'F1.o1'])
    ..kette(['F1.u1', 'F2H.o'])
    ..kette(['F2H.u', 'S0.o'])
    ..kette(['S0.u', 'K.$eingang'])
    ..kette(['F1.u1', 'K.l1'])
    ..kette(['K.n', 'N']);
}

void _taster(PlanSkizze s, String name, String eingang) => s
  ..bauteil(name, 'taster_s', name)
  ..kette(['F1.u1', '$name.o'])
  ..kette(['$name.u', 'K.$eingang']);

/// Fall 1: S1 an I1, S0 (Öffner) an I2, der Ausgang Q1 der LOGO! schaltet das
/// Schütz Q1.
Map<String, Object?> _selbsthaltungMitLogo() {
  final s = PlanSkizze()
    ..alleSchienen()
    ..bauteil('Q2', 'motorschutzschalter', 'Q2')
    ..bauteil('Q1H', 'hauptkontakt3', 'Q1')
    ..bauteil('F2', 'motorschutzrelais', 'F2')
    ..bauteil('M', 'motor3', 'M1');
  for (final (k, klemme) in ['u1', 'v1', 'w1'].indexed) {
    final p = k + 1;
    s
      ..kette(['L$p', 'Q2.o$p'])
      ..kette(['Q2.u$p', 'Q1H.o$p'])
      ..kette(['Q1H.u$p', 'F2.o$p'])
      ..kette(['F2.u$p', 'M.$klemme']);
  }
  _steuerung(s, 'i2');
  _taster(s, 'S1', 'i1');
  s
    ..bauteil('Q1A', 'spule', 'Q1')
    ..bauteil('Q1S', 'schliesser', 'Q1')
    ..bauteil('P1', 'leuchte', 'P1')
    ..kette(['F1.u1', 'K.q11'])
    ..kette(['K.q12', 'Q1A.o'])
    ..kette(['Q1A.u', 'N'])
    ..kette(['F1.u1', 'Q1S.o'])
    ..kette(['Q1S.u', 'P1.o'])
    ..kette(['P1.u', 'N'])
    // Zuletzt, weil sie breiter ist als der Abstand der Bauteile in der Skizze.
    ..bauteil('K', 'logo', 'K1');
  return _fertig(s, [
    _baustein('B1', 'OR', ['I1', 'Q1']),
    _baustein('B2', 'AND', ['B1', 'I2']),
    _baustein('Q1', 'Q', ['B2']),
  ]);
}

/// Fall 2 und 3: S1 an I1, S2 an I2, S0 (Öffner) an I3; das Programm verriegelt
/// Schütze und Taster. Mit [verdrahtet] liegt in jedem Spulenpfad zusätzlich der
/// Öffner des anderen Schützes.
Map<String, Object?> _wendeschuetzMitLogo({required bool verdrahtet}) {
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
      // Q2 vertauscht L1 und L3.
      ..kette(['Q2H.u$p', 'F2.o${4 - p}'])
      ..kette(['F2.u$p', 'M.$klemme']);
  }
  _steuerung(s, 'i3');
  _taster(s, 'S1', 'i1');
  _taster(s, 'S2', 'i2');
  for (final (n, anderes) in [(1, 2), (2, 1)]) {
    s
      ..bauteil('A$n', 'spule', 'Q$n')
      ..kette(['F1.u1', 'K.q${n}1']);
    if (verdrahtet) {
      s
        ..bauteil('V$n', 'oeffner', 'Q$anderes')
        ..kette(['K.q${n}2', 'V$n.o'])
        ..kette(['V$n.u', 'A$n.o']);
    } else {
      s.kette(['K.q${n}2', 'A$n.o']);
    }
    s.kette(['A$n.u', 'N']);
  }
  s.bauteil('K', 'logo', 'K1');
  return _fertig(s, [
    _baustein('B1', 'OR', ['I1', 'Q1']),
    _baustein('B2', 'AND', ['B1', 'I3', 'I2', 'Q2'], negiert: [3, 4]),
    _baustein('Q1', 'Q', ['B2']),
    _baustein('B3', 'OR', ['I2', 'Q2']),
    _baustein('B4', 'AND', ['B3', 'I3', 'I1', 'Q1'], negiert: [3, 4]),
    _baustein('Q2', 'Q', ['B4']),
  ]);
}

/// Fall 4: Schalter 2n-1 setzt, Schalter 2n setzt das Schütz Qn zurück, mit
/// [logo] über vier RS-Glieder, sonst über vier Selbsthaltungen.
Map<String, Object?> _belastung({required bool logo}) {
  final s = PlanSkizze()..alleSchienen();
  for (var n = 1; n <= 4; n++) {
    final (setzen, ruecksetzen) = ('S${2 * n - 1}', 'S${2 * n}');
    s
      ..bauteil(setzen, 'schalter_s', setzen)
      ..bauteil(ruecksetzen, logo ? 'schalter_s' : 'schalter_oe', ruecksetzen)
      ..bauteil('A$n', 'spule', 'Q$n')
      ..kette(['L1', '$setzen.o'])
      ..kette(['A$n.u', 'N']);
    if (logo) {
      s
        ..kette(['L1', '$ruecksetzen.o'])
        ..kette(['$setzen.u', 'K.i${2 * n - 1}'])
        ..kette(['$ruecksetzen.u', 'K.i${2 * n}'])
        ..kette(['L1', 'K.q${n}1'])
        ..kette(['K.q${n}2', 'A$n.o']);
    } else {
      s
        ..bauteil('H$n', 'schliesser', 'Q$n')
        ..kette(['L1', 'H$n.o'])
        ..kette(['$setzen.u', 'H$n.u', '$ruecksetzen.o'])
        ..kette(['$ruecksetzen.u', 'A$n.o']);
    }
  }
  if (logo) {
    s
      ..kette(['L1', 'K.l1'])
      ..kette(['K.n', 'N'])
      ..bauteil('K', 'logo', 'K1');
  }
  return _fertig(s, [
    for (var n = 1; n <= 4; n++) ...[
      _baustein('B$n', 'RS', ['I${2 * n - 1}', 'I${2 * n}']),
      _baustein('Q$n', 'Q', ['B$n']),
    ],
  ]);
}

final _belastungsAufgabe = {
  'titel': 'Messung',
  'betriebsmittel': [
    for (var i = 1; i <= 8; i++) {'kennzeichen': 'S$i', 'art': 'schalter'},
    for (var n = 1; n <= 4; n++) {'kennzeichen': 'Q$n', 'art': 'schuetz'},
  ],
  'anforderungen': [
    {'id': 'ks', 'art': 'immer', 'ausdruck': 'nicht kurzschluss', 'punkte': 1},
    {'id': 'q', 'art': 'erreichbar', 'ausdruck': 'Q1', 'punkte': 1},
  ],
};

Map<String, Object?> _mitK1(Map<String, Object?> aufgabe) => {
  ...aufgabe,
  'betriebsmittel': [
    ...aufgabe['betriebsmittel'] as List,
    {'kennzeichen': 'K1', 'art': 'logo', 'text': 'Kleinsteuerung'},
  ],
};

/// Je Fall der Plan mit LOGO! und zum Vergleich der ohne sie: die Musterlösung
/// des Beispiels, beim Belastungsfall dieselbe Aufgabe mit Schützen.
List<Map<String, Object?>> _faelle() {
  Map<String, Object?> fall(
    String name,
    Map<String, Object?> aufgabe,
    Map<String, Object?> mitLogo,
    Map<String, Object?> ohneLogo,
  ) => {
    'name': name,
    'mitLogo': {'aufgabe': _mitK1(aufgabe), 'schaltung': mitLogo},
    'ohneLogo': {'aufgabe': aufgabe, 'schaltung': ohneLogo},
  };
  Map<String, Object?> beispiel(
    String name,
    String b,
    Map<String, Object?> mitLogo,
  ) => fall(name, beispielAufgabe(b), mitLogo, beispielLoesung(b, 'muster'));
  return [
    beispiel('1 Selbsthaltung', 'selbsthaltung', _selbsthaltungMitLogo()),
    beispiel(
      '2 Wendeschaltung, Verriegelung nur im Programm',
      'wendeschuetz',
      _wendeschuetzMitLogo(verdrahtet: false),
    ),
    beispiel(
      '3 Wendeschaltung, Verriegelung in Programm und Verdrahtung',
      'wendeschuetz',
      _wendeschuetzMitLogo(verdrahtet: true),
    ),
    fall(
      '4 Belastung, acht Schalter und vier RS',
      _belastungsAufgabe,
      _belastung(logo: true),
      _belastung(logo: false),
    ),
  ];
}

/// Die erste Bewertung steht für sich: Im Browser läuft sie mit noch nicht
/// übersetztem Code. Verglichen wird mit dem Median.
const _messung = r'''
var Messung = {
  miss: function (f) {
    var zeiten = [], b;
    for (var i = 0; i < 9; i++) {
      var t0 = Date.now();
      b = PlanPruef.bericht(f.aufgabe, f.schaltung);
      zeiten.push(Date.now() - t0);
    }
    if (typeof b.fehler === 'string') return { text: 'Aufgabe nicht lesbar: ' + b.fehler, je: 0 };
    var median = zeiten.slice().sort(function (x, y) { return x - y; })[4];
    var je = b.zustaende ? median * 1000 / b.zustaende : 0;
    return { bericht: b, je: je, text: b.zustaende + ' Zustände, ' + median + ' ms (die erste ' + zeiten[0] + ' ms), ' +
      (je / 1000).toFixed(3) + ' ms je Zustand, ' + b.punkte + ' von ' + b.hoechstpunkte + ' Punkten' };
  },
  befund: function (b) {
    var zeilen = b.fehler.map(function (f) { return 'Fehler: ' + f; });
    b.ergebnisse.forEach(function (e) {
      if (e.erfuellt && e.erreicht === e.punkte) return;
      zeilen.push(e.id + ' ' + e.erreicht + '/' + e.punkte + ': ' + (e.gegenbeispiel || e.grund || JSON.stringify(e.verstoesse || null)));
    });
    return zeilen.map(function (z) { return '\n      ' + z; }).join('');
  },
  faelle: function (faelle) {
    return faelle.map(function (f) {
      var mit = Messung.miss(f.mitLogo);
      var ohne = Messung.miss(f.ohneLogo);
      return f.name + '\n    mit LOGO!:  ' + mit.text + '\n    ohne LOGO!: ' + ohne.text +
        '\n    je Zustand das ' + (mit.je / ohne.je).toFixed(2) + '-Fache' + (mit.bericht ? Messung.befund(mit.bericht) : '');
    }).join('\n');
  }
};
''';

/// Was zu den Dateien von [PlanKernZugriff] fehlt.
String _logoQuellen() => [
  for (final d in ['logik/kern/logo-sim.js', 'stromlaufplan/kern/plan-logo.js'])
    File('web/$d').readAsStringSync(),
].join('\n');

void main() {
  test('Pläne mit LOGO! in QuickJS', () async {
    final kern = await PlanKernZugriff.laden(
      zusatz: '${_logoQuellen()}\n$_messung',
    );
    addTearDown(kern.freigeben);
    print('QuickJS:\n${kern.rufe('Messung.faelle', [_faelle()])}');
  }, timeout: Timeout.none);

  test('Pläne mit LOGO! in Node (V8)', () async {
    final web = Directory('web').absolute.path.replaceAll(r'\', '/');
    final skript =
        'const PlanPruef = require(${jsonEncode('$web/stromlaufplan/kern/plan-pruef.js')});\n'
        'require(${jsonEncode('$web/stromlaufplan/kern/plan-logo.js')});\n'
        '$_messung\n'
        'console.log(Messung.faelle(${jsonEncode(_faelle())}));';
    final Process node;
    try {
      node = await Process.start('node', ['-']);
    } on ProcessException {
      markTestSkipped('node liegt nicht im Pfad.');
      return;
    }
    // Über die Standardeingabe: Die Pläne sind zu lang für eine Befehlszeile
    // unter Windows.
    node.stdin.add(utf8.encode(skript));
    await node.stdin.close();
    final [ausgabe, fehler] = await Future.wait([
      node.stdout.transform(utf8.decoder).join(),
      node.stderr.transform(utf8.decoder).join(),
    ]);
    expect(await node.exitCode, 0, reason: fehler);
    print('Node (V8):\n${ausgabe.trim()}');
  }, timeout: Timeout.none);
}
