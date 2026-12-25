// Teile des Stromlaufplan-Editors, die eine Oberfläche brauchen
// (`editor/programm-anzeige.js`, `editor/zeiger.js`): Statt des DOM gibt es nur,
// was sie dafür anfassen.
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

void main() {
  late PlanEditorZugriff js;

  setUp(() async {
    js = await PlanEditorZugriff.laden();
    js.ausfuehren(r'''
// Nimmt jeden Aufruf und jedes Feld hin: was um die Teile herum liegt.
globalThis.egal = new Proxy(function () {}, {
  get: function (ziel, name) { return name === Symbol.toPrimitive ? function () { return ''; } : egal; },
  set: function () { return true; },
  apply: function () { return egal; },
});
globalThis.ResizeObserver = class { observe() {} disconnect() {} };
globalThis.PlanProgramm = { titelFuer: function () { return ''; }, starteProgrammeditor: function () { return egal; } };
EditorTeile.dom.h = function () { return egal; };
EditorTeile.leiste = { ansichtKnoepfe: function () { return egal; } };
EditorTeile.zeigerzug = { baue: function () { return egal; } };
''');
    for (final datei in ['programm-anzeige.js', 'zeiger.js']) {
      js.ausfuehren(File('web/stromlaufplan/editor/$datei').readAsStringSync());
    }
  });
  tearDown(() => js.freigeben());

  test('auf einer anderen Seite zeigt die Simulation deren LOGO!', () {
    js.ausfuehren(r'''
var seite = ['B1'];
var felder = {
  optionen: {}, aufraeumer: [], sim: null,
  programm: { bauteile: function () { return seite; }, hat: function (id) { return seite.indexOf(id) >= 0; } },
  andockfeld: { offen: function () { return null; }, zeige: function () {}, schliesse: function () {} },
  bauteilMitId: function (id) { return seite.indexOf(id) >= 0 ? { id: id, typ: 'logo' } : null; },
};
var anzeige = PlanProgrammAnzeige.baue(new Proxy(felder, { get: function (z, n) { return n in z ? z[n] : egal; } }));
globalThis.simuliere = function (ids) {
  felder.sim = null;
  anzeige.zeige();
  seite = ids;
  felder.sim = { letzte: { innenleben: {} } };
  anzeige.beginne();
  anzeige.zeige();
  return anzeige.offen();
};
''');
    expect(js.wert("simuliere(['B1'])"), 'B1');
    expect(js.wert("simuliere(['B7'])"), 'B7');
    expect(js.wert('simuliere([])'), isNull);
    expect(js.wert("simuliere(['B1'])"), 'B1');
  });

  test('verlässt der Zeiger die Fläche, verschwindet die Vorschau, außer beim '
      'Ziehen aus der Leiste', () {
    js.ausfuehren(r'''
var zieht = false, entfernt = 0, verlassen = null;
var svg = { style: {}, addEventListener: function (art, f) { if (art === 'pointerleave') verlassen = f; } };
var felder = {
  svg: svg, aktion: null, sim: null, lesen: false, platzEintrag: null,
  pinMarke: { setAttribute: function () {} },
  palette: { zieht: function () { return zieht; }, entferneVorschau: function () { entfernt++; } },
};
PlanZeiger.baue(new Proxy(felder, { get: function (z, n) { return n in z ? z[n] : egal; } }));
globalThis.verlasse = function (beimZiehen) { zieht = beimZiehen; entfernt = 0; verlassen(); return entfernt; };
''');
    expect(js.wert('verlasse(false)'), 1);
    expect(js.wert('verlasse(true)'), 0);
  });
}
