// Raster und Größe der Zeichenfläche (`web/gemeinsam/editor/ansicht.js`) und der
// Knopf eines Eintrags der Leiste (`leistenzug.js`), wie beide Editoren sie
// einbinden, mit dem Ersatz-DOM.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden();
    js.ausfuehren(r'''
var h = EditorTeile.dom.h;
var flaeche = h('div'), svg = h('svg'), welt = h('g');
var muster = EditorTeile.rastermuster('r1', 20, 'punkt');
var ansicht = new EditorTeile.Ansicht(flaeche, svg, {
  zeichne: function () {}, inhalt: function () { return { x: 0, y: 0 }; }, rand: 0, welt: welt, muster: muster, raster: 20 });
var maße = function () {
  return [svg.getAttribute('width'), svg.getAttribute('height'), welt.getAttribute('transform'), muster.getAttribute('width'), muster.getAttribute('height')];
};
''');
  });
  tearDown(() => js.freigeben());

  test('das Raster ist ein Muster mit einem Punkt', () {
    expect(
      js.wert(
        "[muster.getAttribute('id'), muster.getAttribute('width'), muster.children[0].getAttribute('class')]",
      ),
      ['r1', '20', 'punkt'],
    );
  });

  test('Zeichnung, Welt und Raster folgen Inhalt und Zoom', () {
    js.ausfuehren(
      'ansicht.zoom = 1.5; ansicht.passeGroesseAn({ x: 101, y: 50 });',
    );
    expect(js.wert('maße()'), ['152', '75', 'scale(1.5)', '30', '30']);
  });

  test('verkleinert zeigt das Raster jeden zweiten Punkt', () {
    js.ausfuehren(
      'ansicht.zoom = 0.5; ansicht.passeGroesseAn({ x: 100, y: 100 });',
    );
    expect(js.wert('maße()'), ['50', '50', 'scale(0.5)', '20', '20']);
  });

  test(
    'der Eintrag hat die gemeinsame Klasse, die eigene und seine Kennung',
    () {
      js.ausfuehren(r'''
var bild = h('svg');
var k = EditorTeile.leistenzug.eintragsKnopf({ klasse: 'eigen', daten: { 'data-typ': 'AND' }, titel: 'T', name: 'Und', bild: bild });
var ohne = EditorTeile.leistenzug.eintragsKnopf({ daten: {}, titel: 'T', name: 'Und', bild: h('svg') });
''');
      expect(
        js.wert(
          "[k.getAttribute('class'), k.getAttribute('data-typ'), k.title, k.getAttribute('type'), k.children[0] === bild, k.children[1].textContent]",
        ),
        ['le-eintrag eigen', 'AND', 'T', 'button', true, 'Und'],
      );
      expect(js.wert("ohne.getAttribute('class')"), 'le-eintrag');
    },
  );
}
