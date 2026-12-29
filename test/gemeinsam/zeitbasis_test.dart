// Die Zeitbasis (`web/gemeinsam/editor/zeitbasis.js`) mit einer Uhr und einem
// Takt, die der Test von Hand weiterstellt.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden(['gemeinsam/editor/zeitbasis.js']);
    js.ausfuehren(r'''
var uhr = 1000, gestoppt = 0, taktFunktion = null, offen = [], ablauf = [], meldungen = [];
var nachfolger = {};
var basis = new EditorTeile.Zeitbasis({
  jetzt: function () { return uhr; },
  takt: { starte: function (f) { taktFunktion = f; return 7; }, stoppe: function (k) { gestoppt += k; } },
  beginn: 500000,
  naechstes: function () { return EditorTeile.Zeitbasis.frueheste(offen); },
  fuehreAus: function (kennung, frist) {
    ablauf.push([kennung, frist]);
    offen = offen.filter(function (e) { return e.kennung !== kennung; });
    var n = nachfolger[kennung];
    if (n) offen.push({ frist: frist + n.nach, kennung: n.kennung, rang: 0 });
  },
  melde: function (art) { meldungen.push(art); },
});
''');
  });
  tearDown(() => js.freigeben());

  test('führt Fälliges nach Frist, dann nach Rang aus', () {
    js.ausfuehren(r'''
offen = [
  { frist: 3000, kennung: 'd', rang: 0 },
  { frist: 2000, kennung: 'c', rang: [2, 1, 0] },
  { frist: 2000, kennung: 'b', rang: [1, 5] },
  { frist: 2000, kennung: 'b2', rang: [2, 0, 9] },
  { frist: 2000, kennung: 'a', rang: 0 },
  { frist: 9000, kennung: 'spaeter', rang: 0 },
];
uhr = 1000 + 5000;
taktFunktion();
''');
    expect(js.wert('ablauf.map(function (a) { return a[0]; })'), [
      'a',
      'b',
      'b2',
      'c',
      'd',
    ]);
    expect(js.wert('meldungen'), ['schritt']);
  });

  test('ein später Takt: Folgezeiten beginnen am Sollzeitpunkt', () {
    js.ausfuehren(r'''
offen = [{ frist: 3000, kennung: 'a', rang: 0 }];
nachfolger = { a: { kennung: 'b', nach: 4000 } };
uhr = 1000 + 10000;
basis.tick();
''');
    expect(js.wert('ablauf'), [
      ['a', 3000],
      ['b', 7000],
    ]);
  });

  test('höchstens 1000 Ereignisse je Takt', () {
    js.ausfuehren(r'''
offen = [{ frist: 0, kennung: 'x', rang: 0 }];
nachfolger = { x: { kennung: 'x', nach: 0 } };
basis.tick();
''');
    expect(js.wert('ablauf.length'), 1000);
    js.ausfuehren('basis.tick();');
    expect(js.wert('ablauf.length'), 2000);
  });

  test('holeNach führt Fälliges aus und meldet nichts', () {
    js.ausfuehren(r'''
offen = [
  { frist: 2000, kennung: 'a', rang: 0 },
  { frist: 2001, kennung: 'b', rang: 0 },
];
uhr = 3000;
''');
    expect(js.wert('[basis.holeNach(), basis.holeNach()]'), [true, false]);
    expect(js.wert('[ablauf, meldungen]'), [
      [
        ['a', 2000],
      ],
      <Object?>[],
    ]);
  });

  test('holeNach hat die Grenze eines Takts', () {
    js.ausfuehren(r'''
offen = [{ frist: 0, kennung: 'x', rang: 0 }];
nachfolger = { x: { kennung: 'x', nach: 0 } };
basis.holeNach();
''');
    expect(js.wert('ablauf.length'), 1000);
  });

  test('stelleUhr führt zuerst das Fällige aus', () {
    js.ausfuehren(r'''
var beiAusfuehrung = [];
var alt = basis._fuehreAus;
basis._fuehreAus = function (k, f) { beiAusfuehrung.push(basis.kalender()); alt(k, f); };
offen = [{ frist: 2000, kennung: 'a', rang: 0 }];
uhr = 3000;
basis.stelleUhr(900000);
''');
    expect(js.wert('[beiAusfuehrung, basis.kalender(), basis.versatz()]'), [
      [502000],
      900000,
      898000,
    ]);
  });

  test('ohne Fälliges meldet der Takt nur die Zeit', () {
    js.ausfuehren('basis.tick();');
    expect(js.wert('meldungen'), ['takt']);
  });

  test('Uhr stellen ändert die Kalenderzeit, nie die Laufzeit', () {
    js.ausfuehren('uhr = 3000;');
    expect(js.wert('[basis.laufzeit(), basis.kalender()]'), [2000, 502000]);
    js.ausfuehren('basis.stelleUhr(900000);');
    expect(js.wert('[basis.laufzeit(), basis.kalender()]'), [2000, 900000]);
    js.ausfuehren('uhr = 4000; basis.stelleUhr(100);');
    expect(js.wert('[basis.laufzeit(), basis.kalender()]'), [3000, 100]);
  });

  test('die Laufzeit läuft nicht rückwärts', () {
    js.ausfuehren('uhr = 3000; basis.laufzeit(); uhr = 500;');
    expect(js.wert('basis.laufzeit()'), 2000);
    js.ausfuehren('uhr = 800;');
    expect(js.wert('basis.laufzeit()'), 2300);
  });

  test('stoppe hält den Takt an, danach geschieht nichts', () {
    js.ausfuehren(r'''
offen = [{ frist: 0, kennung: 'x', rang: 0 }];
basis.stoppe();
basis.stoppe();
basis.tick();
''');
    expect(js.wert('[gestoppt, ablauf.length, meldungen.length]'), [7, 0, 0]);
  });
}
