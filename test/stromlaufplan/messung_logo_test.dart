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

import '../support/logo_plaene.dart';
import '../support/plan_kern_zugriff.dart';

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
  return fertigerPlan(s, [
    for (var n = 1; n <= 4; n++) ...[
      baustein('B$n', 'RS', ['I${2 * n - 1}', 'I${2 * n}']),
      baustein('Q$n', 'Q', ['B$n']),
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
    'mitLogo': {'aufgabe': mitK1(aufgabe), 'schaltung': mitLogo},
    'ohneLogo': {'aufgabe': aufgabe, 'schaltung': ohneLogo},
  };
  Map<String, Object?> beispiel(
    String name,
    String b,
    Map<String, Object?> mitLogo,
  ) => fall(name, beispielAufgabe(b), mitLogo, beispielLoesung(b, 'muster'));
  return [
    beispiel('1 Selbsthaltung', 'selbsthaltung', selbsthaltungMitLogo()),
    beispiel(
      '2 Wendeschaltung, Verriegelung nur im Programm',
      'wendeschuetz',
      wendeschuetzMitLogo(verdrahtet: false),
    ),
    beispiel(
      '3 Wendeschaltung, Verriegelung in Programm und Verdrahtung',
      'wendeschuetz',
      wendeschuetzMitLogo(verdrahtet: true),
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

void main() {
  test('Pläne mit LOGO! in QuickJS', () async {
    final kern = await PlanKernZugriff.laden(zusatz: _messung);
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
