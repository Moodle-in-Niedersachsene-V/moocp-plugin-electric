// Die Bearbeitungstasten (`web/gemeinsam/editor/tasten.js`), wie beide Editoren
// sie einbinden.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden();
    js.ausfuehren(r'''
var flaeche = {}, knopf = {};
var spur = [], zieht = false, mitEigenschaften = true, mitAuswahl = true;
var merke = function (name) { return function (a, b) { spur.push(a === undefined ? name : [name, a, b]); }; };
var druecke = function (key, felder) {
  spur = [];
  var genommen = false;
  var e = Object.assign({ key: key, target: flaeche, ctrlKey: false, metaKey: false, shiftKey: false, altKey: false,
    preventDefault: function () { genommen = true; } }, felder);
  EditorTeile.tasten.bearbeite(e, {
    gewaehlt: function () { return mitAuswahl; },
    zieht: zieht, brichAb: merke('brichAb'), zurueck: merke('zurueck'), wieder: merke('wieder'),
    waehleAlles: merke('alles'), loesche: merke('loesche'), flaechen: [flaeche], schritt: 10, verschiebe: merke('schiebe'),
    eigenschaften: function () { return mitEigenschaften ? merke('oeffne') : null; }, esc: merke('esc'),
    weitere: { r: merke('drehe') },
  });
  return [spur, genommen];
};
''');
  });
  tearDown(() => js.freigeben());

  Object? druecke(String taste, [String felder = '{}']) =>
      js.wert("druecke('$taste', $felder)");

  test('Rückgängig, Wiederholen und alles wählen', () {
    expect(druecke('z', '{ ctrlKey: true }'), [
      ['zurueck'],
      true,
    ]);
    expect(druecke('Z', '{ ctrlKey: true, shiftKey: true }'), [
      ['wieder'],
      true,
    ]);
    expect(druecke('y', '{ metaKey: true }'), [
      ['wieder'],
      true,
    ]);
    expect(druecke('a', '{ ctrlKey: true }'), [
      ['alles'],
      true,
    ]);
  });

  test('Löschen, Esc und die eigene Taste des Editors', () {
    expect(druecke('Delete'), [
      ['loesche'],
      true,
    ]);
    expect(druecke('Backspace'), [
      ['loesche'],
      true,
    ]);
    expect(druecke('Escape'), [
      ['esc'],
      false,
    ]);
    expect(druecke('R'), [
      ['drehe'],
      true,
    ]);
    expect(druecke('r', '{ ctrlKey: true }'), [isEmpty, false]);
  });

  test('Pfeiltasten und Enter wirken nur auf der Fläche', () {
    expect(druecke('ArrowLeft'), [
      [
        ['schiebe', -10, 0],
      ],
      true,
    ]);
    expect(druecke('ArrowDown'), [
      [
        ['schiebe', 0, 10],
      ],
      true,
    ]);
    expect(druecke('Enter'), [
      ['oeffne'],
      true,
    ]);
    expect(druecke('ArrowLeft', '{ target: knopf }'), [isEmpty, false]);
    expect(druecke('Enter', '{ target: knopf }'), [isEmpty, false]);
    js.ausfuehren('mitEigenschaften = false;');
    expect(druecke('Enter'), [isEmpty, false]);
  });

  test('Alt+Pfeil gehört dem Browser, ohne Auswahl rollt der Pfeil', () {
    expect(druecke('ArrowLeft', '{ altKey: true }'), [isEmpty, false]);
    js.ausfuehren('mitAuswahl = false;');
    expect(druecke('ArrowDown'), [isEmpty, false]);
  });

  test('ohne Bearbeitung markiert Strg+A nichts, außer im Eingabefeld', () {
    Object? genommen(String felder) => js.wert(
      '(function () { var n = false; EditorTeile.tasten.markiereNichts('
      'Object.assign({ key: "a", target: flaeche, preventDefault: '
      'function () { n = true; } }, $felder)); return n; })()',
    );
    expect(genommen('{ ctrlKey: true }'), isTrue);
    expect(genommen('{ metaKey: true, key: "A" }'), isTrue);
    expect(genommen('{}'), isFalse);
    expect(genommen('{ ctrlKey: true, altKey: true }'), isFalse);
    expect(
      genommen('{ ctrlKey: true, target: { tagName: "INPUT" } }'),
      isFalse,
    );
  });

  test('während des Ziehens wirkt nur Esc', () {
    js.ausfuehren('zieht = true;');
    for (final taste in ['Delete', 'ArrowLeft', 'z', 'a', 'r']) {
      expect(druecke(taste), [isEmpty, true], reason: taste);
    }
    expect(druecke('Escape'), [
      ['brichAb'],
      true,
    ]);
    expect(druecke('x'), [isEmpty, false]);
  });
}
