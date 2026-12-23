import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Die Texte und die Reihenfolge der Simulationsanzeige
/// (`editor/sim-anzeige.js`) ohne DOM.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
  });
  tearDownAll(() => js.freigeben());

  test('namenListe', () {
    expect(js.wert('PlanSimAnzeige.namenListe([])'), '');
    expect(js.wert('PlanSimAnzeige.namenListe(["L1"])'), 'L1');
    expect(js.wert('PlanSimAnzeige.namenListe(["L1","N"])'), 'L1 und N');
    expect(
      js.wert('PlanSimAnzeige.namenListe(["L1","L2","N"])'),
      'L1, L2 und N',
    );
  });

  test('potentialArt unterscheidet die Leiter', () {
    String art(String p) =>
        js.wert(
              '(function () { '
              'const r = PlanSimAnzeige.potentialArt($p, null); return r.klasse + "|" + r.text'
              ' })()',
            )!
            as String;
    expect(art('[]'), '|ohne Spannung');
    expect(art('["L1"]'), 'sp-pot-phase|Außenleiter L1');
    expect(art('["PE"]'), 'sp-pot-pe|Schutzleiter PE');
    expect(art('["N"]'), 'sp-pot-n|Neutralleiter N');
    expect(art('["L1","N"]'), startsWith('sp-pot-kurz|Kurzschluss'));
  });

  test('potentialArt nennt einen früheren Kurzschluss', () {
    expect(
      js.wert('PlanSimAnzeige.potentialArt([], ["L1","N"]).text'),
      'Kurzschluss, hier waren L1 und N verbunden',
    );
  });

  test('restText rundet auf eine Stelle mit Komma', () {
    expect(js.wert('PlanSimAnzeige.restText(2.54)'), 'noch 2,5 s');
    expect(js.wert('PlanSimAnzeige.restText(0)'), 'noch 0,0 s');
  });

  test('startFehler kürzt lange Listen', () {
    expect(
      js.wert('PlanSimAnzeige.startFehler(["A."])'),
      'Die Simulation startet nicht: A.',
    );
    expect(
      js.wert(
        'PlanSimAnzeige.startFehler(["1.","2.","3.","4.","5.","6.","7.","8."])',
      ),
      contains('weitere Fehler'),
    );
  });

  test(
    'reihenfolge geht spaltenweise von links nach rechts und oben nach unten',
    () {
      expect(
        js.wert(
          '(function () { '
          'const lage = {a: {x: 100, y: 50}, b: {x: 10, y: 80}, c: {x: 10, y: 20}};'
          'const karte = new Map([["a", {haupt: "a"}], ["b", {haupt: "b"}], ["c", {haupt: "c"}]]);'
          'return PlanSimAnzeige.reihenfolge(karte, function (id) { return lage[id]; })'
          '.map(function (e) { return e.haupt; }).join()'
          ' })()',
        ),
        'c,b,a',
      );
    },
  );

  test('bandInhalt kürzt die Hinweise und zählt den Rest', () {
    expect(
      js.wert(
        '(function () { '
        'const a = {ks: false, kurzschlussBleibt: false, kurzschlussAusloeser: [],'
        ' netze: [], ausgeloest: [], diagnosen: [], ohneZeit: [], ereignisse: []};'
        'const r = PlanSimAnzeige.bandInhalt(a, {frueher: null, schwingt: false,'
        ' schwingendeNamen: [], hinweise: ["1","2","3","4","5","6","7"]});'
        'return [r.infos.length, r.mehr, r.kurz === ""].join()'
        ' })()',
      ),
      '5,2,true',
    );
  });

  test('bandInhalt sagt, dass die Reihenfolge nicht feststeht', () {
    expect(
      js.wert(
        '(function () { '
        'const a = {ks: false, kurzschlussBleibt: false, kurzschlussAusloeser: [],'
        ' netze: [], ausgeloest: [], diagnosen: [], ohneZeit: [], ereignisse: []};'
        'return PlanSimAnzeige.bandInhalt(a, {frueher: null, schwingt: false,'
        ' schwingendeNamen: [], wettlauf: ["K1", "K2"], hinweise: []}).infos.join()'
        ' })()',
      ),
      'K1 und K2: Wer hier zuerst schaltet, steht nicht fest. Die Simulation '
      'zeigt einen der möglichen Ausgänge.',
    );
  });

  test('bandInhalt meldet eine schwingende Schaltung', () {
    expect(
      js.wert(
        '(function () { '
        'const a = {ks: false, kurzschlussBleibt: false, kurzschlussAusloeser: [],'
        ' netze: [], ausgeloest: [], diagnosen: [], ohneZeit: [], ereignisse: []};'
        'return PlanSimAnzeige.bandInhalt(a, {frueher: null, schwingt: true,'
        ' schwingendeNamen: ["K1"], hinweise: []}).kurz'
        ' })()',
      ),
      contains('K1 schalten ständig um'),
    );
  });
}
