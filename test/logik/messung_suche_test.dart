// Misst die Suche nach dem Einzelfehler im ungünstigsten Fall: Lösungen mit
// zwei Fehlern, bei denen die Suche oft über den ganzen Vorrat läuft. Prüft
// nichts, gibt nur Zeiten aus (Messwerte in docs/design.md); deshalb Tag
// `messung`, standardmäßig übersprungen:
//
//   dart test test/logik/messung_suche_test.dart --run-skipped -t messung
//
// Gemessen wird in QuickJS (wie im Plugin) und, falls `node` im Pfad liegt, in
// Node mit V8 (wie im Browser). Die Fälle sind fest (fester Startwert), die
// Zeiten hängen vom Rechner und seiner Last ab.
@Tags(['messung'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:test/test.dart';

import '../support/steinmuehle_pruefbeispiel.dart';

/// Misst je Fall bis zu 20 Lösungen mit zwei Fehlern. `extra` hängt vor jeden
/// Ausgang eine Kette aus so vielen UND-Bausteinen mit viermal derselben
/// Quelle: Das Verhalten bleibt, aber die Schaltung wird größer und alle
/// Bausteine liegen im Kegel der Ausgänge, die Abkürzung der Suche greift also
/// nicht.
const _messung = r'''
function messeSuche(LogoSim, P, faelle) {
  const { alleHinweise, anwende, jetzt } = P.intern;
  const zeilen = [];
  for (const { name, aufgabe, muster, extra } of faelle) {
    const daten = P.aufgabeDaten(aufgabe);
    const [bl0, aus0] = LogoSim.antwortListe(aufgabe, muster);
    const n = daten.art.length;
    const bl = bl0.map((b) => b.slice());
    const aus = aus0.slice();
    for (let q = 0; q < aus.length; q++) {
      for (let e = 0; e < extra; e++) { const s = aus[q]; bl.push([1, s, s, s, s, 0]); aus[q] = bl.length; }
    }
    const hoechst = daten.anf.reduce((s, a) => s + a.punkte, 0);
    let seed = 7;
    const zufall = (k) => { seed = (seed * 48271) % 2147483647; return seed % k; };
    const hs = [...alleHinweise(n, bl)];
    const zeiten = [];
    let ohne = 0;
    for (let t = 0; t < 400 && zeiten.length < 20; t++) {
      const a = anwende(n, bl, hs[zufall(hs.length)]);
      if (!a) continue;
      const hs2 = [...alleHinweise(n, a.bl)];
      const b = anwende(n, a.bl, hs2[zufall(hs2.length)]);
      if (!b) continue;
      const r = P.bewerteListe(daten, [b.bl, aus]);
      if (r === false || r[1][0][0] === 0 || r[0] >= hoechst) continue;
      const t0 = jetzt();
      if (P.sucheKorrektur(daten, [b.bl, aus]) === null) ohne++;
      zeiten.push(jetzt() - t0);
    }
    zeiten.sort((x, y) => x - y);
    const ms = (x) => (x === undefined ? '–' : Math.round(x) + ' ms');
    zeilen.push(`${name}, ${bl.length} Bausteine, ${hs.length} Kandidaten: ${zeiten.length} Fälle, ` +
      `${ohne} ohne Korrektur, Median ${ms(zeiten[Math.floor(zeiten.length / 2)])}, größte ${ms(zeiten[zeiten.length - 1])}`);
  }
  return zeilen.join('\n');
}
''';

List<Map<String, Object?>> _faelle() {
  final muehle = jsonDecode(
    File('test/logik/beispiele/muehle-band/aufgabe.json').readAsStringSync(),
  ) as Map<String, Object?>;
  return [
    for (final extra in [0, 10, 20])
      {
        'name': 'muehle-band${extra == 0 ? '' : ' + $extra je Ausgang'}',
        'aufgabe': muehle,
        'muster': muehle['musterloesung'],
        'extra': extra,
      },
    for (final extra in [0, 10])
      {
        'name':
            'Prüfbeispiel Steinmühle${extra == 0 ? '' : ' + $extra je Ausgang'}',
        'aufgabe': pruefbeispielAufgabe,
        'muster': pruefbeispielMuster,
        'extra': extra,
      },
  ];
}

void main() {
  test('Suche nach dem Einzelfehler in QuickJS', () async {
    final q = await StackQuellen.ausWebOrdner();
    final engine = JsEngine();
    addTearDown(engine.freigeben);
    final r = engine.auswerten(
      '${q.logoSim}\n${q.logoPruef}\n$_messung\n'
      'messeSuche(LogoSim, LogoPruef, ${jsonEncode(_faelle())})',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    print('QuickJS:\n${r.text}');
  }, timeout: Timeout.none);

  test('Suche nach dem Einzelfehler in Node (V8)', () async {
    final kern = Directory('web/logik/kern').absolute.path;
    final skript =
        'const LogoSim = global.LogoSim = require(${jsonEncode('$kern/logo-sim.js')});\n'
        'const LogoPruef = require(${jsonEncode('$kern/logo-pruef.js')});\n'
        '$_messung\n'
        'console.log(messeSuche(LogoSim, LogoPruef, ${jsonEncode(_faelle())}));';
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
