// Misst die Bewertung mit Zeitbausteinen: die Zustandssuche für `immer` mit
// 8 Eingängen und 4 Zeitbausteinen und den Ablauf `zeitablauf` mit vier
// gleichlaufenden Impulsgebern über 1000 Zeitpunkte. Prüft nur, dass gerechnet
// wurde, und gibt Zeiten aus; deshalb Tag `messung`:
//
//   dart test test/logik/messung_zeit_test.dart --run-skipped -t messung
//
// Gemessen wird in QuickJS (wie im Plugin) und, falls `node` im Pfad liegt, in
// Node mit V8 (wie im Browser).
@Tags(['messung'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:test/test.dart';

typedef _Json = Map<String, Object?>;

_Json _block(String id, String typ, List<String?> ein, [_Json? par]) => {
  'id': id,
  'typ': typ,
  'ein': ein,
  'par': ?par,
};

_Json _aufgabe(int eingaenge, List<_Json> anforderungen) => {
  'zeitbausteine': true,
  'eingaenge': [
    for (var i = 1; i <= eingaenge; i++)
      {'id': 'I$i', 'name': 'S$i', 'art': 'taster_schliesser'},
  ],
  'ausgaenge': [
    for (var k = 1; k <= 4; k++) {'id': 'Q$k', 'name': 'M$k'},
  ],
  'anforderungen': anforderungen,
};

_Json _immer(String id, String ausdruck) => {
  'id': id,
  'art': 'immer',
  'punkte': 1,
  'ausdruck': ausdruck,
};

/// 8 Eingänge, 4 Zeitbausteine; mit [verknuepft] lesen diese Verknüpfungen,
/// dann hängt ihre Phase weniger an einem Eingang und es gibt mehr Zustände.
_Json _fallImmer(bool verknuepft) {
  String quelle(int i, String g) => verknuepft ? g : 'I$i';
  return {
    'name':
        'immer, 8 Eingänge, 4 Zeitbausteine'
        '${verknuepft ? ' an Verknüpfungen' : ''}',
    'aufgabe': _aufgabe(8, [
      _immer('a', 'M1 -> S1 oder S2 oder S5'),
      _immer('b', 'steigt(M2) -> S2 oder S6'),
      _immer('c', 'S7 und S8 -> M4'),
      _immer('d', 'M3 -> vorher(M3) oder S3 oder S4'),
    ]),
    'schaltung': {
      'bloecke': [
        _block('G1', 'OR', ['I1', 'I5']),
        _block('G2', 'OR', ['I2', 'I6']),
        _block('T1', 'EAV', [quelle(1, 'G1')], {'th': 1000, 'tl': 2000}),
        _block(
          'T2',
          'TREPPE',
          [quelle(2, 'G2')],
          {'t': 60000, 'tv': 990, 'tvl': 500},
        ),
        _block('T3', 'EAV', ['I3'], {'th': 500, 'tl': 500}),
        _block('T4', 'TAKT', ['I4', null], {'th': 1000, 'tl': 1000}),
        _block('G3', 'AND', ['I7', 'I8']),
        _block('Q1', 'Q', ['T1']),
        _block('Q2', 'Q', ['T2']),
        _block('Q3', 'Q', ['T3']),
        _block('G4', 'OR', ['G3', 'T4']),
        _block('Q4', 'Q', ['G4']),
      ],
    },
  };
}

_Json _fallAblauf() => {
  'name': 'zeitablauf, 4 gleichlaufende Impulsgeber, 1000 Zeitpunkte',
  'aufgabe': _aufgabe(1, [
    {
      'id': 'a',
      'art': 'zeitablauf',
      'punkte': 1,
      'beginn': '2026-03-02T12:00:00',
      'ein': ['S1'],
      'erwartet': [
        {'von': 0, 'bis': 1000, 'gilt': 'M1 oder nicht M1'},
      ],
    },
  ]),
  'schaltung': {
    'bloecke': [
      for (var k = 1; k <= 4; k++) ...[
        _block('T$k', 'TAKT', ['I1', null], {'th': 1000, 'tl': 1000}),
        _block('Q$k', 'Q', ['T$k']),
      ],
    ],
  },
};

const _messung = r'''
function messeZeit(P, faelle) {
  const zeilen = [];
  for (const { name, aufgabe, schaltung } of faelle) {
    const t0 = P.intern.jetzt();
    const b = P.bericht(aufgabe, schaltung, P.aufgabeDaten(aufgabe));
    const ms = Math.round(P.intern.jetzt() - t0);
    zeilen.push(`${name}: ${ms} ms, ${b.zustaende} Zustände, gültig ${b.gueltig}, ${b.punkte}/${b.hoechstpunkte} Punkte`);
  }
  return zeilen.join('\n');
}
''';

List<_Json> _faelle() => [_fallImmer(false), _fallImmer(true), _fallAblauf()];

void main() {
  test('Bewertung mit Zeit in QuickJS', () async {
    final q = (await StackQuellen.ausWebOrdner()).fuer(
      Logikaufgabe.ausJsonText(jsonEncode(_fallAblauf()['aufgabe'])),
    );
    final engine = JsEngine();
    addTearDown(engine.freigeben);
    final r = engine.auswerten(
      '${q.logoSim}\n${q.logoPruef}\n$_messung\n'
      'messeZeit(LogoPruef, ${jsonEncode(_faelle())})',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    print('QuickJS:\n${r.text}');
  }, timeout: Timeout.none);

  test('Bewertung mit Zeit in Node (V8)', () async {
    final kern = Directory('web/logik/kern').absolute.path;
    final skript =
        'const P = require(${jsonEncode('$kern/logo-pruef.js')});\n'
        'require(${jsonEncode('$kern/logo-zeitpruef.js')});\n'
        '$_messung\n'
        'console.log(messeZeit(P, ${jsonEncode(_faelle())}));';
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
