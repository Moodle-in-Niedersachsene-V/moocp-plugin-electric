// Der Knopf „Datei“ mit Strg+O, Strg+S und Esc (`verdrahteDateiMenue` in
// `web/gemeinsam/editor/menue.js`), wie beide Editoren ihn einbinden, mit dem
// Ersatz-DOM.
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden();
    js.ausfuehren(r'''
var h = EditorTeile.dom.h;
var wurzel = h('div', { tabindex: '0' }), knopf = h('button'), feld = h('input');
wurzel.append(knopf, feld);
document.body.append(wurzel);
var menues = new EditorTeile.Menue(wurzel, 1), dialoge = new EditorTeile.Dialog(wurzel, function () { menues.schliesse(); });
var getan = [], meldungen = [], gesperrt = false, liste = null;
var normal = function () {
  return [
    { text: 'Öffnen …', kuerzel: 'Strg+O', tu: function () { getan.push('öffnen'); } },
    { trenner: true },
    { text: 'Speichern', kuerzel: 'Strg+S', aus: gesperrt, grund: 'Gerade nicht.', tu: function () { getan.push('speichern'); } },
  ];
};
liste = normal;
var datei = EditorTeile.verdrahteDateiMenue({ menues: menues, dialoge: dialoge, knopf: knopf,
  eintraege: function () { return liste(); }, melde: function (text, fehler) { meldungen.push([text, fehler]); } });
var klick = function () { ausloesen(knopf, 'click'); };
var zustand = function () { return [!!menues.offen, knopf.getAttribute('aria-expanded')]; };
// Gibt zurück, ob die Taste verbraucht ist und ob sie den Browser aufhält.
var taste = function (fall, key, felder) {
  var ev = ausloesen(feld, 'egal', Object.assign({ key: key }, felder));
  return [datei[fall](ev), ev.defaultPrevented];
};
''');
  });
  tearDown(() => js.freigeben());

  Object? nach(String tun, String frage) {
    js.ausfuehren(tun);
    return js.wert(frage);
  }

  test('ein Klick öffnet das Menü am Knopf, ein zweiter schließt es', () {
    expect(nach('klick();', 'zustand()'), [true, 'true']);
    expect(js.wert('menues.offen.anker === knopf'), isTrue);
    expect(
      js.wert('document.activeElement === menues.offen.element.children[0]'),
      isTrue,
    );
    expect(nach('klick();', 'zustand()'), [false, 'false']);
    expect(js.wert('document.activeElement === knopf'), isTrue);
  });

  test('Pfeil nach unten öffnet und lässt ein offenes Menü stehen', () {
    const runter =
        "var ev = ausloesen(knopf, 'keydown', { key: 'ArrowDown' });";
    expect(nach(runter, 'zustand()'), [true, 'true']);
    expect(js.wert('ev.defaultPrevented'), isTrue);
    js.ausfuehren('var menue = menues.offen.element;');
    expect(nach(runter, 'menues.offen.element === menue'), isTrue);
  });

  test('ohne Einträge und bei offenem Fenster gibt es kein Menü', () {
    expect(
      nach('liste = function () { return []; }; klick();', '!!menues.offen'),
      isFalse,
    );
    expect(
      nach(
        "liste = normal; dialoge.oeffne('F', h('p'), false); klick();",
        '!!menues.offen',
      ),
      isFalse,
    );
  });

  test('Strg+O und Strg+S tun, was ihr Eintrag tut', () {
    expect(js.wert("taste('taste', 'o', { ctrlKey: true })"), [true, true]);
    expect(js.wert("taste('taste', 's', { metaKey: true })"), [true, true]);
    expect(js.wert('getan'), ['öffnen', 'speichern']);
    expect(js.wert('meldungen'), isEmpty);
  });

  test('ein ausgegrauter Eintrag sagt seinen Grund', () {
    js.ausfuehren('gesperrt = true;');
    expect(js.wert("taste('taste', 's', { ctrlKey: true })"), [true, true]);
    expect(js.wert('getan'), isEmpty);
    expect(js.wert('meldungen'), [
      ['Gerade nicht.', false],
    ]);
  });

  test('ohne Eintrag hält nur Strg+S den Browser auf', () {
    js.ausfuehren('liste = function () { return []; };');
    expect(js.wert("taste('taste', 's', { ctrlKey: true })"), [true, true]);
    expect(js.wert("taste('taste', 'o', { ctrlKey: true })"), [false, false]);
  });

  test('andere Tasten und offene Menüs oder Fenster bleiben unberührt', () {
    for (final felder in [
      "'s', {}",
      "'s', { ctrlKey: true, shiftKey: true }",
      "'s', { ctrlKey: true, altKey: true }",
      "'z', { ctrlKey: true }",
    ]) {
      expect(js.wert("taste('taste', $felder)"), [false, false]);
    }
    js.ausfuehren('klick();');
    expect(js.wert("taste('taste', 's', { ctrlKey: true })"), [false, false]);
    js.ausfuehren("menues.schliesse(); dialoge.oeffne('F', h('p'), false);");
    expect(js.wert("taste('taste', 's', { ctrlKey: true })"), [false, false]);
    expect(js.wert('getan'), isEmpty);
  });

  test('Esc schließt das Menü am Knopf und gibt ihm den Fokus zurück', () {
    js.ausfuehren('klick();');
    expect(js.wert("taste('schliesseOffenes', 'Escape')"), [true, true]);
    expect(js.wert('zustand()'), [false, 'false']);
    expect(js.wert('document.activeElement === knopf'), isTrue);
  });

  test('nach einem Kontextmenü bekommt die Wurzel den Fokus', () {
    js.ausfuehren(
      "menues.oeffne({ clientX: 0, clientY: 0 }, [['A', function () {}]]);",
    );
    expect(js.wert("taste('schliesseOffenes', 'Escape')"), [true, true]);
    expect(js.wert('document.activeElement === wurzel'), isTrue);
  });

  test('Esc schließt das Fenster; ohne Offenes ist die Taste frei', () {
    js.ausfuehren("dialoge.oeffne('F', h('p'), false);");
    expect(js.wert("taste('schliesseOffenes', 'Enter')"), [false, false]);
    expect(js.wert("taste('schliesseOffenes', 'Escape')"), [true, true]);
    expect(js.wert('!!dialoge.offen'), isFalse);
    expect(js.wert("taste('schliesseOffenes', 'Escape')"), [false, false]);
  });
}
