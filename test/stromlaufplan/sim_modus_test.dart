// Das Band des Simulationsmodus (`editor/sim-modus.js`) mit einer echten
// Steuerung: Was sie über den letzten Schritt sagt, kommt im Band an. Statt des
// DOM gibt es nur, was der Modus dafür anfasst.
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';
import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
    js.ausfuehren(r'''
// Nimmt jeden Aufruf und jedes Feld hin: der Teil des Editors, um den es hier nicht geht.
globalThis.egal = new Proxy(function () {}, {
  get: function (ziel, name) { return name === Symbol.toPrimitive ? function () { return ''; } : egal; },
  set: function () { return true; },
  apply: function () { return egal; },
});
globalThis.document = {
  createElement: function () { return { textContent: '', setAttribute: function () {}, append: function () {} }; },
};
globalThis.addEventListener = function () {};
const Steuerung = SimSteuerung;
globalThis.SimSteuerung = class extends Steuerung {
  constructor(anlage, optionen) {
    super(anlage, Object.assign({ jetzt: function () { return 0; }, takt: { starte: function () { return 1; }, stoppe: function () {} } }, optionen));
  }
};
SimSteuerung.STANDARD_ZEIT = Steuerung.STANDARD_ZEIT;
globalThis.band = { kurz: { textContent: '', classList: egal }, info: { zeilen: [], replaceChildren: function () { this.zeilen = Array.from(arguments); } } };
globalThis.k = null;
globalThis.modus = null;
globalThis.starteModus = function (plan) {
  const felder = {
    svg: egal, aufraeumer: [], sim: null, status: { meldung: '' }, zeigeMeldung: function (text) { felder.status.meldung = text; }, aufgabe: null, modell: { schaltung: function () { return plan; } },
    bauteilMitId: function () { return null; },
    zeichne: function () { felder.sim.letzte = felder.sim.steuerung.anzeige(); modus.aktualisiereBand(); },
  };
  k = new Proxy(felder, { get: function (ziel, name) { return name in ziel ? ziel[name] : egal; } });
  modus = PlanSimModus.baue(k, band);
  return modus.starte();
};
// Was die Statuszeile über den Stand sagt: eine stehende Meldung, sonst die Warnung.
globalThis.zeile = function () { return k.status.meldung || modus.warnung(); };
globalThis.schalte = function (ein) {
  k.sim.steuerung.setze('bet', 0, ein);
  return { kurz: band.kurz.textContent, info: band.info.zeilen.map(function (z) { return z.textContent; }) };
};
''');
    js.ausfuehren(
      File('web/stromlaufplan/editor/sim-modus.js').readAsStringSync(),
    );
  });
  tearDownAll(() => js.freigeben());

  ({String kurz, List<Object?> info}) schalte(List<String> zeilen) {
    expect(js.rufe('starteModus', [Relaisschaltung(zeilen).plan]), isTrue);
    final r = js.rufe('schalte', [1]) as Map;
    return (kurz: r['kurz'] as String, info: r['info'] as List);
  }

  test(
    'die fehlende Versorgung steht da, bis die LOGO! versorgt ist, auch ohne '
    'Klick',
    () {
      // Die LOGO! hängt mit L1 hinter dem Schalter S9.
      final s = PlanSkizze()
        ..alleSchienen()
        ..bauteil('S9', 'schalter_s', 'S9')
        ..bauteil('A1', 'logo', 'A1')
        ..kette(['L1', 'S9.o'])
        ..kette(['S9.u', 'A1.l1'])
        ..kette(['A1.n', 'N']);
      expect(js.rufe('starteModus', [s.plan]), isTrue);
      expect(js.wert('zeile()'), 'Keine Versorgung: L1 und N anschließen.');
      js.ausfuehren("k.sim.steuerung.setze('bet', 0, 1);");
      expect(js.wert('zeile()'), '');
      js.ausfuehren("k.sim.steuerung.setze('bet', 0, 0);");
      expect(js.wert('zeile()'), 'Keine Versorgung: L1 und N anschließen.');
    },
  );

  test('ein Wettlauf steht bei den Hinweisen', () {
    final r = schalte(['K1 = S1 & !K2', 'K2 = S1 & !K1']);
    expect(r.kurz, isEmpty);
    expect(
      r.info.single,
      startsWith('K1 und K2: Wer hier zuerst schaltet, steht nicht fest.'),
    );
  });

  test('schwingen und schwingen können sind unterschieden, ohne Hinweis auf '
      'einen Wettlauf', () {
    final immer = schalte(['K1 = S1 & !K1']);
    expect(immer.kurz, startsWith('Die Schaltung schwingt: K1 schaltet '));
    expect(immer.info, isEmpty);
    final kann = schalte([
      'K1 = S1 & !K2',
      'K2 = S1 & !K1',
      'K3 = S1 & K2 & !K3',
    ]);
    expect(
      kann.kurz,
      startsWith(
        'Die Schaltung kann schwingen: K3 schaltet ständig um, wenn K2 '
        'anzieht, bevor K1 anzieht.',
      ),
    );
    expect(kann.info, isEmpty);
  });

  test('ein zu großer Schritt meldet sich', () {
    final r = schalte([
      for (var i = 1; i <= 6; i++) ...['A$i = S1 & !B$i', 'B$i = S1 & !A$i'],
    ]);
    expect(r.kurz, contains('nicht durchrechnen kann'));
    expect(r.info, isEmpty);
  });
}
