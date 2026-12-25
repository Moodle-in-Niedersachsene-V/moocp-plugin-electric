// Zoom und Vollbild der Gruppe „Ansicht“ (`web/gemeinsam/editor/leiste.js`), wie
// beide Editoren sie einbinden, mit dem Ersatz-DOM.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden();
    js.ausfuehren(r'''
var leiste = EditorTeile.leiste, h = EditorTeile.dom.h;
var knoepfe = leiste.ansichtKnoepfe(true);
var flaeche = h('div'), svg = h('svg'), element = h('div'), meldungen = [], aufraeumer = [], gezeichnet = 0;
flaeche.breite = 800;
flaeche.hoehe = 600;
element.append(flaeche);
document.body.append(element);
var ansicht = new EditorTeile.Ansicht(flaeche, svg, { zeichne: function () { gezeichnet++; }, inhalt: function () { return { x: 1600, y: 600 }; }, rand: 0 });
var melde = function (text, fehler) { meldungen.push([text, fehler]); };
var klick = function (knopf) { ausloesen(knopf, 'click'); };
var zustand = function () {
  var k = knoepfe.vollbild;
  return [k.getAttribute('aria-pressed'), k.title, k.getAttribute('aria-label'),
    k.querySelector('.le-knopf-text').textContent, k.querySelector('.le-knopf-symbol').textContent];
};
var vollbild = function (entfernt) {
  leiste.verdrahteVollbild({ knopf: knoepfe.vollbild, element: element, melde: melde, aufraeumer: aufraeumer, entferntesAbmelden: entfernt });
};
''');
  });
  tearDown(() => js.freigeben());

  test('die Zoomknöpfe und Strg+Mausrad stellen die Ansicht', () {
    js.ausfuehren(
      'leiste.verdrahteZoom({ knoepfe: knoepfe, ansicht: ansicht, flaeche: flaeche });',
    );
    Object? zoom(String tun) {
      js.ausfuehren(tun);
      return js.wert('Math.round(ansicht.zoom * 1000) / 1000');
    }

    expect(zoom('klick(knoepfe.groesser);'), 1.25);
    expect(zoom('klick(knoepfe.kleiner); klick(knoepfe.kleiner);'), 0.8);
    expect(zoom('klick(knoepfe.stufe);'), 1);
    expect(zoom('klick(knoepfe.einpassen);'), 0.5);
    expect(zoom("ausloesen(flaeche, 'wheel', { deltaY: -100 });"), 0.5);
    expect(
      zoom(
        "var rad = ausloesen(flaeche, 'wheel', { ctrlKey: true, deltaY: -100, deltaMode: 0 });",
      ),
      0.581,
    );
    expect(js.wert('rad.defaultPrevented'), isTrue);
    expect(
      js.wert("flaeche.hoerer.filter((x) => x.type === 'wheel')[0].passiv"),
      isFalse,
    );
  });

  test('die Anzeige nennt die Stufe und graut die Grenzen aus', () {
    List<Object?> anzeige(String zoom) {
      js.ausfuehren(
        'ansicht.zoom = $zoom; leiste.zeigeZoom({ knoepfe: knoepfe, ansicht: ansicht });',
      );
      return js.wert(
        '[knoepfe.stufe.textContent, !!knoepfe.kleiner.disabled, !!knoepfe.groesser.disabled]',
      ) as List<Object?>;
    }

    expect(anzeige('1.25'), ['125 %', false, false]);
    expect(anzeige('EditorTeile.Ansicht.ZOOM_MIN'), ['40 %', true, false]);
    expect(anzeige('EditorTeile.Ansicht.ZOOM_MAX'), ['300 %', false, true]);
  });

  const aus = [
    'false',
    'Editor im Vollbild zeigen (Esc beendet es)',
    'Vollbild',
    'Vollbild',
    '⛶',
  ];
  const an = [
    'true',
    'Vollbild beenden (Esc)',
    'Vollbild beenden',
    'Vollbild beenden',
    '⤡',
  ];

  test('der Knopf schaltet das Vollbild des Elements um', () {
    js.ausfuehren('vollbild(false);');
    expect(js.wert("knoepfe.vollbild.getAttribute('aria-pressed')"), 'false');
    js.ausfuehren('klick(knoepfe.vollbild);');
    expect(js.wert('document.fullscreenElement === element'), isTrue);
    expect(js.wert('zustand()'), an);
    js.ausfuehren('klick(knoepfe.vollbild);');
    expect(js.wert('document.fullscreenElement'), isNull);
    expect(js.wert('zustand()'), aus);
    // Esc beendet es im Browser, ohne den Knopf.
    js.ausfuehren('klick(knoepfe.vollbild); document.exitFullscreen();');
    expect(js.wert('zustand()'), aus);
    // Das Vollbild eines anderen Elements ist nicht das dieses Editors.
    js.ausfuehren("h('div').requestFullscreen();");
    expect(js.wert('zustand()'), aus);
    expect(js.wert('meldungen'), isEmpty);
  });

  test('ein abgelehntes Vollbild meldet der Editor', () {
    js.ausfuehren(r'''
vollbild(false);
document.vollbildAntwort = function () { throw new Error('nicht erlaubt'); };
klick(knoepfe.vollbild);
document.vollbildAntwort = function () { return { catch: function (f) { f({}); } }; };
klick(knoepfe.vollbild);
''');
    expect(js.wert('meldungen'), [
      ['Vollbild ist hier nicht möglich: nicht erlaubt', true],
      ['Vollbild ist hier nicht möglich.', true],
    ]);
  });

  test('der Aufräumer nimmt den Hörer am Dokument ab', () {
    js.ausfuehren('vollbild(false);');
    expect(js.wert("hoererZahl(document, 'fullscreenchange')"), 1);
    js.ausfuehren('aufraeumer.forEach(function (f) { f(); });');
    expect(js.wert("hoererZahl(document, 'fullscreenchange')"), 0);
  });

  test('nur auf Wunsch meldet sich der Hörer eines entfernten Editors ab', () {
    js.ausfuehren(
      'vollbild(false); element.remove(); document.exitFullscreen();',
    );
    expect(js.wert("hoererZahl(document, 'fullscreenchange')"), 1);
    js.ausfuehren(
      'aufraeumer.forEach(function (f) { f(); }); vollbild(true); document.exitFullscreen();',
    );
    expect(js.wert("hoererZahl(document, 'fullscreenchange')"), 0);
  });

  test('ohne Knopf geschieht nichts', () {
    js.ausfuehren(
      'leiste.verdrahteVollbild({ knopf: null, element: element, melde: melde, aufraeumer: aufraeumer });',
    );
    expect(js.wert("hoererZahl(document, 'fullscreenchange')"), 0);
    expect(js.wert('aufraeumer.length'), 0);
  });
}
