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

  test('betaetigteSymbole nennt alle Symbole betätigter und ausgelöster', () {
    expect(
      js.wert(
        '(function () { '
        'const s2 = {bm: 0, liste: "bet", ids: ["a", "b"]};'
        'const f1 = {bm: 1, liste: "ausg", ids: ["c", "d"]};'
        'const s1 = {bm: 2, liste: "bet", ids: ["e"]};'
        'const karte = new Map([["a", s2], ["b", s2], ["c", f1], ["e", s1]]);'
        'const bm = [{betaetigt: true}, {ausgeloest: true}, {betaetigt: false}];'
        'return PlanSimAnzeige.betaetigteSymbole(karte, {betriebsmittel: bm}).join()'
        ' })()',
      ),
      'a,b,c,d',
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

  /// Ein Ausdruck: `bandInhalt` einer Anlage ohne Befund, deren Steuerung sagt,
  /// was in [steuerung] steht (Name → Wert in JavaScript).
  String band(Map<String, String> steuerung, {String hinweise = '[]'}) {
    final sagt = {
      'schwingt': 'false',
      'schwingendeNamen': '[]',
      'schwingtImmer': 'false',
      'schwingBedingungen': '[]',
      'zuGross': 'false',
      'wettlauf': '[]',
      ...steuerung,
    };
    return 'PlanSimAnzeige.bandInhalt('
        '{ks: false, kurzschlussBleibt: false, kurzschlussAusloeser: [],'
        ' netze: [], ausgeloest: [], diagnosen: [], ohneZeit: [], ereignisse: []},'
        ' {${[for (final e in sagt.entries) '${e.key}: function () { return ${e.value}; }'].join(', ')}},'
        ' null, $hinweise)';
  }

  test('bandInhalt kürzt die Hinweise und zählt den Rest', () {
    expect(
      js.wert(
        '(function () { '
        'const r = ${band({}, hinweise: '["1","2","3","4","5","6","7"]')};'
        'return [r.infos.length, r.mehr, r.kurz === ""].join()'
        ' })()',
      ),
      '5,2,true',
    );
  });

  test('bandInhalt sagt, dass die Reihenfolge nicht feststeht', () {
    expect(
      js.wert('${band({'wettlauf': '["K1", "K2"]'})}.infos.join()'),
      'K1 und K2: Wer hier zuerst schaltet, steht nicht fest. Die Simulation '
      'zeigt eine der Möglichkeiten.',
    );
  });

  test('bandInhalt meldet eine schwingende Schaltung', () {
    expect(
      js.wert(
        '${band({'schwingt': 'true', 'schwingendeNamen': '["K1"]', 'schwingtImmer': 'true'})}.kurz',
      ),
      'Die Schaltung schwingt: K1 schaltet ständig um. Die Simulation steht '
      'still. „Zurücksetzen“ beginnt von vorn.',
    );
  });

  test('bandInhalt sagt, dass eine Schaltung nur schwingen kann, und wann', () {
    String kurz(String bedingungen) => js.wert(
      '${band({'schwingt': 'true', 'schwingendeNamen': '["K1", "K2"]', 'schwingBedingungen': bedingungen})}.kurz',
    ) as String;
    expect(
      kurz('["Q2 zuerst anzieht", "K1 jedes Mal abfällt, bevor K2 anzieht"]'),
      startsWith(
        'Die Schaltung kann schwingen: K1 und K2 schalten ständig um, wenn Q2 '
        'zuerst anzieht, und K1 jedes Mal abfällt, bevor K2 anzieht. ',
      ),
    );
    expect(kurz('[]'), contains(', je nachdem, was zuerst schaltet. '));
  });

  test('bandInhalt meldet einen Schritt, der zu groß ist', () {
    final r = js.wert(band({'zuGross': 'true', 'wettlauf': '["K1", "K2"]'}));
    expect((r as Map)['kurz'], contains('nicht durchrechnen kann'));
    expect(r['infos'], isEmpty);
  });
}
