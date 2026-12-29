// Die Uhr der Simulation (`web/gemeinsam/editor/uhr.js`) mit dem Ersatz-DOM und
// einer Zeit, die der Test von Hand stellt.
import 'package:elektro/core/web/gemeinsame_quellen.dart';
import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';

void main() {
  late GemeinsamZugriff js;

  setUp(() async {
    js = await GemeinsamZugriff.laden(zeitEditorDateien);
    js.ausfuehren(r'''
var h = EditorTeile.dom.h, wurzel = h('div');
document.body.append(wurzel);
// Montag, 2. März 2026, 07:59:50
var zeit = ElektroKalender.ausText('2026-03-02T07:59:50'), gestellt = [];
var dialog = new EditorTeile.Dialog(wurzel);
var uhr = new EditorTeile.Uhr({
  dialog: dialog, kennung: 3,
  lies: function () { return zeit; },
  stelle: function (ms) { gestellt.push(ElektroKalender.alsText(ms)); zeit = ms; },
});
wurzel.append(uhr.element);
var anzeige = function () { return uhr.element.querySelector('.le-uhr-zeit').textContent; };
var knopf = uhr.element.querySelector('.le-uhr-knopf');
var oeffne = function () { ausloesen(knopf, 'click'); };
var feld = function (art) { return wurzel.querySelector('input[type="' + art + '"]'); };
var fehler = function () {
  var f = wurzel.querySelector('form').children.filter(function (k) { return k.classList.contains('le-uhr-fehler'); });
  return f.map(function (k) { return k.hidden ? null : k.textContent; });
};
var gib = function (datum, uhrzeit) { feld('date').value = datum; feld('time').value = uhrzeit; };
var ok = function () { ausloesen(wurzel.querySelector('form'), 'submit'); };
var offen = function () { return dialog.offen !== null; };
''');
  });
  tearDown(() => js.freigeben());

  test('die Anzeige zeigt Datum und Uhrzeit mit Sekunden', () {
    expect(js.wert('anzeige()'), 'Mo 02.03.2026 07:59:50');
    js.ausfuehren('zeit += 11000; uhr.zeichne();');
    expect(js.wert('anzeige()'), 'Mo 02.03.2026 08:00:01');
  });

  test('das Fenster zeigt beim Öffnen die aktuelle Zeit', () {
    js.ausfuehren('zeit += 5000; oeffne();');
    expect(js.wert("[feld('date').value, feld('time').value]"), [
      '2026-03-02',
      '07:59:55',
    ]);
    expect(js.wert("document.activeElement === feld('date')"), isTrue);
  });

  test('OK stellt die Uhr genau einmal und schließt', () {
    js.ausfuehren("oeffne(); gib('2026-12-31', '23:59:59'); ok();");
    expect(js.wert('gestellt'), ['2026-12-31T23:59:59']);
    expect(js.wert('offen()'), isFalse);
    expect(js.wert('anzeige()'), 'Do 31.12.2026 23:59:59');
    expect(js.wert('document.activeElement === knopf'), isTrue);
  });

  test('Enter in einem Feld wirkt wie OK; fehlende Sekunden sind 0', () {
    js.ausfuehren(
      "oeffne(); gib('2026-03-03', '10:15'); "
      "ausloesen(feld('time'), 'keydown', { key: 'Enter' });",
    );
    expect(js.wert('gestellt'), ['2026-03-03T10:15:00']);
    expect(js.wert('offen()'), isFalse);
  });

  test('Esc und Abbrechen stellen nichts', () {
    js.ausfuehren(
      "oeffne(); ausloesen(feld('date'), 'keydown', { key: 'Escape' });",
    );
    expect(js.wert('[offen(), gestellt.length]'), [false, 0]);
    js.ausfuehren(r'''
oeffne();
var knoepfe = wurzel.querySelector('.le-form-knoepfe').children;
ausloesen(knoepfe[1], 'click');
''');
    expect(js.wert('[offen(), gestellt.length]'), [false, 0]);
  });

  test('ein Datum, das es nicht gibt, meldet sich am Feld', () {
    js.ausfuehren("oeffne(); gib('2026-02-31', '10:00:00'); ok();");
    expect(js.wert('fehler()'), ['Dieses Datum gibt es nicht.', null]);
    expect(js.wert('[offen(), gestellt.length]'), [true, 0]);
  });

  test('Jahre außerhalb von 2000 bis 2099 melden sich am Feld', () {
    js.ausfuehren("oeffne(); gib('1999-12-31', '10:00:00'); ok();");
    expect(js.wert('fehler()'), [
      'Das Jahr muss zwischen 2000 und 2099 liegen.',
      null,
    ]);
    expect(js.wert('[offen(), gestellt.length]'), [true, 0]);
  });

  test('leere oder unmögliche Eingaben bleiben im Fenster', () {
    js.ausfuehren("oeffne(); gib('', '24:00'); ok();");
    expect(js.wert('fehler()'), [
      'Gib ein vollständiges Datum ein, das es gibt.',
      'Gib eine vollständige Uhrzeit ein.',
    ]);
    expect(js.wert('[offen(), gestellt.length]'), [true, 0]);
    js.ausfuehren("gib('2026-03-02', '08:00:00'); ok();");
    expect(js.wert('gestellt'), ['2026-03-02T08:00:00']);
  });
}
