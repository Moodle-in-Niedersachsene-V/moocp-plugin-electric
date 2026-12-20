// Misst die Suchzeit der Bewertung des Stromlaufplans: die Beispielaufgaben und
// ungünstigste Pläne mit 10 Quellen (fünf Setz- und fünf Rücksetzschalter,
// dazu so viele Haltekreise, wie die Zustandszahl verlangt). Prüft nichts, gibt
// nur Zeiten aus (Messwerte im Ticket 26); deshalb Tag `messung`,
// standardmäßig übersprungen:
//
//   dart test test/stromlaufplan/messung_suche_test.dart --run-skipped -t messung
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

/// Haltekreise je Fall: 5 Setz- und 5 Rücksetzschalter, m Haltekreise.
const _haltekreise = [5, 7, 10, 12];

const _messung = r'''
// Ungünstigster Plan: p Setz- und r Rücksetzschalter, m Haltekreise (abwechselnd mit Vorrang Rücksetzen / Setzen).
function bauePlan(p, r, m) {
  const bauteile = [];
  const leitungen = [];
  let nr = 0;
  const teil = (id, typ, bmk) => { bauteile.push({ id: id, typ: typ, bmk: bmk || '', x: 100 * nr++, y: 0 }); };
  const draht = (a, b) => { leitungen.push({ id: 'W' + (leitungen.length + 1), von: a, nach: b }); };
  bauteile.push({ id: 'L1', typ: 'schiene', leiter: 'L1', x: 3000, y: 200, laenge: 10 });
  bauteile.push({ id: 'N', typ: 'schiene', leiter: 'N', x: 3000, y: 250, laenge: 10 });
  for (let j = 0; j < m; j++) {
    const s = 'S' + (1 + (j % p));
    const rr = 'R' + (1 + ((j + Math.floor(j / p)) % r));
    const k = 'Q' + (j + 1);
    const id = (x) => x + j;
    teil(id('S'), 'schalter_s', s); teil(id('R'), 'schalter_oe', rr); teil(id('K'), 'schliesser', k); teil(id('A'), 'spule', k);
    if (j % 2 === 0) {
      draht('L1', id('R') + '.o'); draht(id('R') + '.u', id('S') + '.o'); draht(id('R') + '.u', id('K') + '.o');
    } else {
      draht('L1', id('S') + '.o'); draht('L1', id('K') + '.o'); draht(id('K') + '.u', id('R') + '.o');
      draht(id('R') + '.u', id('S') + '.u');
    }
    if (j % 2 === 0) { draht(id('S') + '.u', id('A') + '.o'); draht(id('K') + '.u', id('A') + '.o'); }
    else draht(id('S') + '.u', id('A') + '.o');
    draht(id('A') + '.u', 'N');
  }
  const bm = [];
  for (let i = 1; i <= p; i++) bm.push({ kennzeichen: 'S' + i, art: 'schalter' });
  for (let i = 1; i <= r; i++) bm.push({ kennzeichen: 'R' + i, art: 'schalter' });
  for (let j = 1; j <= m; j++) bm.push({ kennzeichen: 'Q' + j, art: 'schuetz' });
  const aufgabe = { titel: 'Messung', betriebsmittel: bm, anforderungen: [
    { id: 'ks', art: 'immer', ausdruck: 'nicht kurzschluss', punkte: 1 },
    { id: 'q', art: 'erreichbar', ausdruck: 'Q1', punkte: 1 } ] };
  return { aufgabe: aufgabe, schaltung: { bauteile: bauteile, leitungen: leitungen } };
}

var Messung = {
  zeit: function (aufgabe, schaltung) {
    var t0 = Date.now();
    var b = PlanPruef.bericht(aufgabe, schaltung);
    var ms = Date.now() - t0;
    return { zustaende: b.zustaende, ms: ms, punkte: b.punkte, gueltig: b.gueltig };
  },
  beispiele: function (faelle) {
    return faelle.map(function (f) {
      var r = Messung.zeit(f.aufgabe, f.schaltung);
      return f.name + ': ' + r.zustaende + ' Zustände, ' + r.ms + ' ms';
    }).join('\n');
  },
  ungeuenstigste: function (liste) {
    return liste.map(function (m) {
      var p = bauePlan(5, 5, m);
      var q = PlanPruef.quellen(p.aufgabe).length;
      var r = Messung.zeit(p.aufgabe, p.schaltung);
      return q + ' Quellen, ' + m + ' Haltekreise: ' + r.zustaende + ' Zustände, ' + r.ms + ' ms (' +
        (r.zustaende ? Math.round(r.ms * 1000 / r.zustaende) : 0) + ' µs je Zustand)';
    }).join('\n');
  }
};
''';

List<Map<String, Object?>> _beispiele() => [
  for (final b in ['selbsthaltung', 'wendeschuetz', 'stern-dreieck'])
    for (final l in ['muster', 'ohne-verriegelung'])
      if (File('test/stromlaufplan/beispiele/$b/loesungen/$l.json')
          .existsSync())
        {
          'name': '$b/$l',
          'aufgabe': beispielAufgabe(b),
          'schaltung': beispielLoesung(b, l),
        },
];

void main() {
  test('Suchzeit in QuickJS', () async {
    final kern = await PlanKernZugriff.laden(zusatz: _messung);
    addTearDown(kern.freigeben);
    final beispiele = kern.rufe('Messung.beispiele', [_beispiele()]);
    final schlimm = kern.rufe('Messung.ungeuenstigste', [_haltekreise]);
    print('QuickJS:\n$beispiele\n$schlimm');
  }, timeout: Timeout.none);

  test('Suchzeit in Node (V8)', () async {
    final kern = Directory('web').absolute.path.replaceAll(r'\\', '/');
    final laden = [
      for (final d in [
        'gemeinsam/kern/ausdruck.js',
        'gemeinsam/kern/auswertung.js',
        'gemeinsam/kern/erkundung.js',
        'stromlaufplan/kern/plan-bibliothek.js',
        'stromlaufplan/kern/plan-sim.js',
        'stromlaufplan/kern/plan-pruef.js',
      ])
        'require(${jsonEncode('$kern/$d')});',
    ].join('\n');
    final skript =
        'const PlanPruef = require(${jsonEncode('$kern/stromlaufplan/kern/plan-pruef.js')});\n'
        '$laden\n$_messung\n'
        'console.log(Messung.beispiele(${jsonEncode(_beispiele())}));\n'
        'console.log(Messung.ungeuenstigste(${jsonEncode(_haltekreise)}));';
    final ProcessResult r;
    try {
      r = await Process.run(
        'node',
        ['-e', skript],
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
    } on ProcessException {
      markTestSkipped('node liegt nicht im Pfad.');
      return;
    }
    expect(r.exitCode, 0, reason: '${r.stderr}');
    print('Node (V8):\n${(r.stdout as String).trim()}');
  }, timeout: Timeout.none);
}
