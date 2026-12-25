// Der Rahmen von „Lösung prüfen“ (`web/gemeinsam/editor/pruefrahmen.js`), wie
// beide Editoren ihn einbinden, mit dem Ersatz-DOM.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden();
    js.ausfuehren(r'''
var geplant = [], zurueckgenommen = [];
this.setTimeout = function (fn) { geplant.push(fn); return geplant.length; };
this.clearTimeout = function (id) { zurueckgenommen.push(id); };
var aufraeumer = [];
var plane = EditorTeile.pruefrahmen.zeitplanung(aufraeumer);
var gezeichnet = 0, spur = [];
var spalte = EditorTeile.pruefrahmen.spalte({
  praefix: 'xx', klasse: 'xx-spalte', zuKlasse: 'xx-zu', plane: plane, zeichne: function () { gezeichnet++; spalte.zeige(); },
});
var zeile = function (z) {
  return spalte.zeile(Object.assign({ k: 1, art: 'falsch', text: 'Text', grund: null, grundK: null, punkte: null }, z));
};
var klick = function (e) { ausloesen(spalte.inhalt, 'click', { target: e }); };
''');
  });
  tearDown(() => js.freigeben());

  test('die Spalte klappt ein und aus', () {
    js.ausfuehren("var knopf = spalte.rahmen.querySelector('.xx-fb-zu');");
    expect(js.wert('knopf.textContent'), '▸');
    js.ausfuehren("ausloesen(knopf, 'click');");
    expect(
      js.wert(
        "[gezeichnet, spalte.rahmen.classList.contains('xx-zu'), knopf.title]",
      ),
      [1, true, 'Rückmeldung ausklappen'],
    );
    js.ausfuehren('spalte.oeffne(); spalte.zeige();');
    expect(js.wert("spalte.rahmen.classList.contains('xx-zu')"), isFalse);
  });

  test('eine Zeile hat Zeichen, Text, Grund, Anhang und Punkte', () {
    js.ausfuehren(
      "var li = zeile({ grund: 'weil', punkte: '0/2', klassen: ['alt'], anhang: [EditorTeile.dom.h('b', { text: '!' })] });",
    );
    expect(js.wert("[li.getAttribute('data-k'), li.textContent]"), [
      '1',
      '✗Textweil!0/2',
    ]);
    expect(
      js.wert("li.children[0].getAttribute('class')"),
      'le-fb-zeile xx-fb-zeile le-fb-falsch xx-fb-falsch le-fb-alt xx-fb-alt',
    );
  });

  test('ein Grund mit Sprung rollt zur Zeile und hebt sie kurz hervor', () {
    js.ausfuehren(r'''
var ziel = zeile({ k: 0 });
var link = zeile({ k: 1, art: 'offen', grund: 'nicht angerechnet', grundK: 0 });
spalte.inhalt.replaceChildren(ziel, link);
klick(link.querySelector('button'));
''');
    expect(js.wert("[ziel.gerollt, ziel.classList.contains('xx-fb-blitz')]"), [
      true,
      true,
    ]);
    js.ausfuehren('geplant[0]();');
    expect(js.wert("ziel.classList.contains('xx-fb-blitz')"), isFalse);
  });

  test('die Klicks gehen an das zuerst gemeldete Attribut', () {
    js.ausfuehren(r'''
spalte.beiKlick('data-a', function (w) { spur.push(['a', w]); });
spalte.beiKlick('data-b', function (w) { spur.push(['b', w]); });
var e = EditorTeile.dom.h('div', { 'data-b': '2' }, EditorTeile.dom.h('span', { 'data-a': '1' }));
klick(e.children[0]);
klick(e);
''');
    expect(js.wert('spur'), [
      ['a', '1'],
      ['b', '2'],
    ]);
  });

  test('beim Abbau verschwinden die Zeitgeber', () {
    js.ausfuehren(
      'var lief = 0; plane(function () { lief++; }, 5); aufraeumer.forEach(function (f) { f(); });',
    );
    expect(js.wert('zurueckgenommen.length'), 1);
    js.ausfuehren(
      'geplant.forEach(function (f) { f(); }); plane(function () {}, 5);',
    );
    expect(js.wert('[lief, geplant.length]'), [0, 1]);
  });
}
