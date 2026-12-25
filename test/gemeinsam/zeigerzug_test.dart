// Das Gerüst der Zeigeraktionen (`web/gemeinsam/editor/zeigerzug.js`), wie beide
// Editoren es einbinden, mit dem Ersatz-DOM.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden();
    js.ausfuehren(r'''
var h = EditorTeile.dom.h;
var flaeche = h('div'), svg = h('svg');
var auswahl = new EditorTeile.Auswahl();
var spur = [];
var zug = EditorTeile.zeigerzug.baue({
  svg: svg, flaeche: flaeche, schwelle: 4,
  punkt: function (e) { return { x: e.clientX, y: e.clientY }; },
  zeichne: function () { spur.push('zeichne'); },
  arten: {
    eigen: {
      bewege: function (a, e, p, weit) { if (weit) a.bewegt = true; spur.push(['bewege', p.x, p.y, weit]); },
      beende: function (a, abbruch) { spur.push(['beende', a.bewegt, abbruch]); },
    },
  },
  rahmen: { auswahl: auswahl, treffer: function (x0, y0, x1, y1) { spur.push(['treffer', x0, y0, x1, y1]); return ['B']; } },
  ziehen: {
    verschiebe: function (a, e) { spur.push(['verschiebe', e.clientX]); return e.clientX > 100 ? 'Dort nicht.' : ''; },
    verbuche: function () { spur.push('verbuche'); },
    stelleWieder: function () { spur.push('zurueck'); },
    waehle: function (ids) { spur.push(['waehle', ids]); },
    gesperrtText: function () { return 'Gesperrt.'; },
    bleibtText: function (a) { return a.festSatz + ' Bleibt.'; },
    melde: function (text) { spur.push(['melde', text]); },
  },
  raeume: function (a) { spur.push(['raeume', a.art]); },
  ohneAktion: function () { spur.push('frei'); },
  losgelassen: function () { spur.push('los'); },
});
var zeiger = function (type, id, x, y, felder) {
  return ausloesen(svg, type, Object.assign({ pointerId: id, clientX: x, clientY: y, shiftKey: false }, felder));
};
var druck = function (id, x, y, felder) { return Object.assign({ pointerId: id, clientX: x, clientY: y, shiftKey: false }, felder); };
''');
  });
  tearDown(() => js.freigeben());

  Object? nach(String tun, String frage) {
    js.ausfuehren(tun);
    return js.wert(frage);
  }

  test('eine Aktion fängt den Zeiger und gehört nur ihm', () {
    expect(
      nach(
        "zug.beginne(druck(1, 10, 10), 'eigen', {}); spur = []; zeiger('pointermove', 2, 50, 50); zeiger('pointerup', 2, 50, 50);",
        '[svg.gefangen, spur, zug.aktion.art]',
      ),
      [
        1,
        ['los'],
        'eigen',
      ],
    );
  });

  test('erst über der Schwelle ist es weit, dann endet die Art', () {
    js.ausfuehren("zug.beginne(druck(1, 10, 10), 'eigen', {}); spur = [];");
    expect(nach("zeiger('pointermove', 1, 14, 10);", 'spur'), [
      ['bewege', 14, 10, false],
    ]);
    expect(
      nach(
        "spur = []; zeiger('pointermove', 1, 15, 10); zeiger('pointerup', 1, 15, 10);",
        'spur',
      ),
      [
        ['bewege', 15, 10, true],
        'los',
        ['raeume', 'eigen'],
        ['beende', true, false],
      ],
    );
    expect(js.wert('zug.aktion'), isNull);
  });

  test('Abbruch und verlorener Zeiger brechen ab', () {
    for (final ereignis in ['pointercancel', 'lostpointercapture']) {
      js.ausfuehren(
        "zug.beginne(druck(1, 0, 0), 'eigen', {}); spur = []; zeiger('$ereignis', 1, 0, 0);",
      );
      expect((js.wert('spur') as List).last, ['beende', false, true]);
    }
  });

  test('Esc bricht über brichAb ab, ohne Aktion passiert nichts', () {
    expect(js.wert('zug.brichAb()'), isFalse);
    js.ausfuehren("zug.beginne(druck(1, 0, 0), 'eigen', {}); spur = [];");
    expect(js.wert('zug.brichAb()'), isTrue);
    expect(js.wert('spur'), [
      ['raeume', 'eigen'],
      ['beende', false, true],
    ]);
  });

  test('ohne Aktion meldet jede Bewegung den Editor', () {
    expect(nach("zeiger('pointermove', 1, 1, 1);", 'spur'), ['frei']);
  });

  test('Schieben rollt die Fläche und endet ohne Zeiger „Greifen“', () {
    js.ausfuehren(
      'flaeche.scrollLeft = 100; flaeche.scrollTop = 100; zug.beginneSchieben(druck(1, 50, 50));',
    );
    expect(js.wert('svg.style.cursor'), 'grabbing');
    expect(
      nach(
        "zeiger('pointermove', 1, 30, 70);",
        '[flaeche.scrollLeft, flaeche.scrollTop]',
      ),
      [120, 80],
    );
    expect(nach("zeiger('pointerup', 1, 30, 70);", 'svg.style.cursor'), '');
  });

  test('ein Rahmen wählt die Treffer, mit Umschalt zur alten Auswahl', () {
    js.ausfuehren(
      "auswahl.waehleKnoten(['A']); zug.beginneRahmen(druck(1, 0, 0, { shiftKey: true }), { x: 0, y: 0 });",
    );
    expect(nach("zeiger('pointermove', 1, 30, 20);", 'auswahl.ids()'), [
      'A',
      'B',
    ]);
  });

  test(
    'ein Klick auf die leere Fläche hebt die Auswahl auf, ein Abbruch nicht',
    () {
      js.ausfuehren(
        "auswahl.waehleKnoten(['A']); zug.beginneRahmen(druck(1, 0, 0), { x: 0, y: 0 }); zug.brichAb();",
      );
      expect(js.wert('auswahl.ids()'), ['A']);
      js.ausfuehren(
        "zug.beginneRahmen(druck(1, 0, 0), { x: 0, y: 0 }); zeiger('pointerup', 1, 0, 0);",
      );
      expect(js.wert('auswahl.ids()'), isEmpty);
    },
  );

  group('Verschieben', () {
    void druecke([String felder = '']) => js.ausfuehren(
      "auswahl.waehleKnoten(['A', 'B']); zug.beginneZiehen(druck(1, 10, 10), "
      "Object.assign({ beweglich: true, ids: ['A', 'B'], klickAuf: 'A', festSatz: '' }, {$felder})); spur = [];",
    );
    Object? spur(String tun) => nach('spur = []; $tun', 'spur');

    test('erst über der Schwelle, sonst wählt der Klick nur den Teil', () {
      druecke();
      expect(spur("zeiger('pointermove', 1, 13, 10);"), isEmpty);
      expect(spur("zeiger('pointerup', 1, 13, 10);"), [
        'los',
        ['raeume', 'ziehen'],
        [
          'waehle',
          ['A'],
        ],
        'zeichne',
      ]);
    });

    test('Loslassen verbucht, ein einziges Mal mit Hinweis auf Gesperrtes', () {
      druecke("festSatz: 'C ist fest.'");
      expect(
        spur(
          "zeiger('pointermove', 1, 30, 10); zeiger('pointermove', 1, 40, 10);",
        ),
        [
          ['melde', 'C ist fest. Bleibt.'],
          ['verschiebe', 30],
          ['verschiebe', 40],
        ],
      );
      expect(
        (spur("zeiger('pointerup', 1, 40, 10);") as List).last,
        'verbuche',
      );
    });

    test('Esc und verlorener Zeiger stellen die alte Lage wieder her', () {
      for (final tun in [
        'zug.brichAb();',
        "zeiger('lostpointercapture', 1, 40, 10);",
      ]) {
        druecke();
        js.ausfuehren("zeiger('pointermove', 1, 40, 10);");
        expect((spur(tun) as List).last, 'zurueck');
      }
    });

    test('an einer Stelle, die nicht gilt, kommt alles zurück', () {
      druecke();
      js.ausfuehren("zeiger('pointermove', 1, 140, 10);");
      expect((spur("zeiger('pointerup', 1, 140, 10);") as List).sublist(2), [
        'zurueck',
        ['melde', 'Dort nicht.'],
      ]);
    });

    test('Gesperrtes zeigt „nicht erlaubt“ erst beim Ziehen', () {
      druecke('beweglich: false');
      expect(js.wert('svg.style.cursor'), isNull);
      expect(spur("zeiger('pointermove', 1, 40, 10);"), [
        ['melde', 'Gesperrt.'],
      ]);
      expect(js.wert('svg.style.cursor'), 'not-allowed');
      expect(nach("zeiger('pointerup', 1, 40, 10);", 'svg.style.cursor'), '');
    });
  });
}
