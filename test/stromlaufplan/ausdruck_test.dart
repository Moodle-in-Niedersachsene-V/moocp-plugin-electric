import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Die gemeinsame Anforderungssprache (`gemeinsam/kern/ausdruck.js`): die
/// Erweiterungen des Stromlaufplans (Funktionen, Namensmuster) und dass die
/// Sprache der Logikaufgabe ohne sie unverändert bleibt.
void main() {
  late JsEngine engine;

  /// Wertet [js] aus und liefert das Ergebnis, das als JSON-Text zurückkommt.
  Object? js(String code) {
    final r = engine.auswerten('JSON.stringify($code) ?? "null"');
    if (r.istFehler) throw StateError(r.text);
    return jsonDecode(r.text);
  }

  setUpAll(() async {
    final web = await findeWebOrdner();
    engine = JsEngine();
    for (final datei in [
      p.join('gemeinsam', 'kern', 'ausdruck.js'),
      p.join('logik', 'kern', 'logo-sim.js'),
    ]) {
      final r = engine.auswerten(
        File(p.join(web.path, datei)).readAsStringSync(),
      );
      if (r.istFehler) throw StateError('$datei: ${r.text}');
    }
    final r = engine.auswerten('''
      var NAMEN = new Map([['Q1', {art: 'a', k: 0}], ['1Q1', {art: 'a', k: 1}],
        ['S1', {art: 'e', i: 0}], ['M1', {art: 'a', k: 2}]]);
      var AUFLOESER = {
        rechts: (x) => (x === 'M1' ? {art: 'a', k: 2, drehung: 'rechts'} : null),
        links: (x) => (x === 'M1' ? {art: 'a', k: 2, drehung: 'links'} : null),
      };
      var MUSTER = '[0-9]?[A-Za-z][A-Za-z0-9_]*';
      function fehler(f) {
        try { f(); return null; } catch (e) { return e.message; }
      }
    ''');
    if (r.istFehler) throw StateError(r.text);
  });
  tearDownAll(() => engine.freigeben());

  group('Funktionen', () {
    test('ein Aufruf wird beim Parsen zu einer gewöhnlichen Variablen', () {
      expect(
        js(
          "ElektroAusdruck.parse('rechts(M1) und nicht Q1', NAMEN, {funktionen: AUFLOESER})",
        ),
        {
          'op': 'und',
          'l': {
            'op': 'var',
            'v': {'art': 'a', 'k': 2, 'drehung': 'rechts'},
          },
          'r': {
            'op': 'nicht',
            'x': {
              'op': 'var',
              'v': {'art': 'a', 'k': 0},
            },
          },
        },
      );
    });

    test('ein Aufruf steht auch in vorher, steigt und faellt', () {
      expect(
        js(
          "ElektroAusdruck.parse('steigt(links(M1))', NAMEN, {funktionen: AUFLOESER})",
        ),
        {
          'op': 'steigt',
          'v': {'art': 'a', 'k': 2, 'drehung': 'links'},
        },
      );
    });

    test('unbekannte Funktion', () {
      expect(
        js(
          "fehler(() => ElektroAusdruck.parse('oben(M1)', NAMEN, {funktionen: AUFLOESER}))",
        ),
        'Unbekannte Funktion „oben“ in „oben(M1)“',
      );
    });

    test('falsches Argument', () {
      expect(
        js(
          "fehler(() => ElektroAusdruck.parse('rechts(Q1)', NAMEN, {funktionen: AUFLOESER}))",
        ),
        'Falsches Argument „Q1“ für „rechts“ in „rechts(Q1)“',
      );
      expect(
        js(
          "fehler(() => ElektroAusdruck.parse('rechts()', NAMEN, {funktionen: AUFLOESER}))",
        ),
        'Falsches Argument „)“ für „rechts“ in „rechts()“',
      );
      expect(
        js(
          "fehler(() => ElektroAusdruck.parse('rechts', NAMEN, {funktionen: AUFLOESER}))",
        ),
        '„(“ erwartet in „rechts“',
      );
    });

    test('ohne Funktionen bleibt ein Aufruf ein unbekannter Name', () {
      expect(
        js("fehler(() => ElektroAusdruck.parse('rechts(M1)', NAMEN))"),
        'Unbekannter Name „rechts“ in „rechts(M1)“',
      );
    });
  });

  group('Namensmuster', () {
    test('ein Name mit Anlagenziffer', () {
      expect(
        js("ElektroAusdruck.parse('1Q1 und 1', NAMEN, {muster: MUSTER})"),
        {
          'op': 'und',
          'l': {
            'op': 'var',
            'v': {'art': 'a', 'k': 1},
          },
          'r': {'op': 'konst', 'w': 1},
        },
      );
    });

    test('ohne Muster ist die Ziffer am Anfang kein Name', () {
      expect(
        js("fehler(() => ElektroAusdruck.parse('1Q1', NAMEN))"),
        'Überzähliges „Q1“ in „1Q1“',
      );
    });

    test('mit Muster bleiben die Konstanten und Schlüsselwörter', () {
      expect(
        js(
          "ElektroAusdruck.parse('nicht 0 oder wahr', NAMEN, {muster: MUSTER})",
        ),
        {
          'op': 'oder',
          'l': {
            'op': 'nicht',
            'x': {'op': 'konst', 'w': 0},
          },
          'r': {'op': 'konst', 'w': 1},
        },
      );
    });
  });

  group('Sprache der Logikaufgabe', () {
    const ausdruecke = [
      'S1',
      'Q1 und nicht S1',
      'steigt(S1) -> Q1',
      'vorher(Q1) oder fällt(S1)',
      '(S1 -> Q1) -> 0',
      '',
      'S1 S1',
      'X1',
      'vorher(und)',
      'S1 ?',
      '(S1',
    ];

    test('LogoSim.parse liefert denselben Baum oder dieselbe Meldung', () {
      for (final a in ausdruecke) {
        final text = jsonEncode(a);
        expect(
          js('''(() => {
            const g = (f) => { try { return {baum: f()}; } catch (e) { return {fehler: e.message}; } };
            const direkt = g(() => ElektroAusdruck.parse($text, NAMEN));
            const ueber = g(() => LogoSim.parse($text, NAMEN));
            return JSON.stringify(direkt) === JSON.stringify(ueber);
          })()'''),
          isTrue,
          reason: a,
        );
      }
    });

    test('LogoSim.werte ist die gemeinsame Auswertung', () {
      expect(js('LogoSim.werte === ElektroAusdruck.werte'), isTrue);
      expect(js('LogoSim.parse === ElektroAusdruck.parse'), isTrue);
    });

    test('die Meldungen sind die der Logikaufgabe', () {
      expect(
        js("fehler(() => LogoSim.parse('X1', NAMEN))"),
        'Unbekannter Name „X1“ in „X1“',
      );
      expect(
        js("fehler(() => LogoSim.parse('S1 ?', NAMEN))"),
        'Unerwartetes Zeichen bei „?“',
      );
      expect(
        js("fehler(() => LogoSim.parse('S1 S1', NAMEN))"),
        'Überzähliges „S1“ in „S1 S1“',
      );
      expect(
        js("fehler(() => LogoSim.parse('(S1', NAMEN))"),
        '„)“ erwartet in „(S1“',
      );
    });
  });
}
