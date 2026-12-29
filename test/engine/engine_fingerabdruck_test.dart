// Der Fingerabdruck der Engine (`fingerabdruck.dart`) gegen den Eintrag der
// aktuellen Engine, und was ihn ändert und was nicht. Kein Maxima nötig.
// Jeder Fingerabdruck erzeugt alle Beispiele neu; das dauert.
@Timeout(Duration(minutes: 5))
library;

import 'package:elektro/core/engine/engine_liste.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:test/test.dart';

import 'fingerabdruck.dart';

/// [q] mit ausgetauschtem Editor, Stil oder Abnahme.
StackQuellen _mit(
  StackQuellen q, {
  String? editor,
  String? editorCss,
  String? abnahmeMac,
}) => StackQuellen(
  logoSim: q.logoSim,
  logoPruef: q.logoPruef,
  hilfe: q.hilfe,
  editor: editor ?? q.editor,
  editorCss: editorCss ?? q.editorCss,
  kernMac: q.kernMac,
  abnahmeMac: abnahmeMac ?? q.abnahmeMac,
  editorMitAbgabe: q.editorMitAbgabe,
  abgabeCss: q.abgabeCss,
  zeitSim: q.zeitSim,
  zeitPruef: q.zeitPruef,
  zeitEditor: q.zeitEditor,
  zeitEditorMitAbgabe: q.zeitEditorMitAbgabe,
  zeitEditorCss: q.zeitEditorCss,
);

void main() {
  late StackQuellen quellen;
  late PlanStackQuellen planQuellen;
  late JsPruefkern kern;
  late JsStromlaufplanPruefkern planKern;
  late List<Teil> ausgaben;
  late String wert;

  List<Teil> alleTeile(StackQuellen q) => [
    ...quellTeile(q, planQuellen),
    ...ausgabeTeile(q, planQuellen, kern, planKern),
  ];

  setUpAll(() async {
    quellen = await StackQuellen.ausWebOrdner();
    planQuellen = await PlanStackQuellen.ausWebOrdner();
    kern = await JsPruefkern.laden();
    planKern = await JsStromlaufplanPruefkern.laden();
    ausgaben = ausgabeTeile(quellen, planQuellen, kern, planKern);
    wert = fingerabdruck([...quellTeile(quellen, planQuellen), ...ausgaben]);
  });
  tearDownAll(() {
    kern.freigeben();
    planKern.freigeben();
  });

  test('der Fingerabdruck passt zum Eintrag der aktuellen Engine', () {
    final eintrag = leseFingerabdruecke().singleWhere(
      (e) => e.engine == aktuelleEngine,
    );
    expect(wert, eintrag.sha256, reason: abweichung(eintrag, wert));
  });

  test('Liste und Fingerabdrücke haben dieselben Nummern, alle vor der letzten '
      'sind freigegeben', () {
    final eintraege = leseFingerabdruecke();
    expect(
      [for (final e in eintraege) e.engine],
      [for (final e in engineListe) e.nummer],
    );
    for (final e in eintraege.take(eintraege.length - 1)) {
      expect(e.freigegeben, isTrue, reason: 'Engine ${e.engine}');
    }
  });

  test('zweimal hintereinander gleich', () {
    expect(fingerabdruck(alleTeile(quellen)), wert);
  });

  test('ein geänderter Kommentar ändert ihn nicht', () {
    final neu = _mit(
      quellen,
      editor: '// Ein neuer Kommentar.\n${quellen.editor}',
      abnahmeMac: '/* Ein neuer Kommentar. */\n${quellen.abnahmeMac}',
    );
    expect(fingerabdruck(alleTeile(neu)), wert);
  });

  test('ein geändertes Zeichen in Code, CSS oder Abnahme ändert ihn', () {
    for (final neu in [
      _mit(quellen, editor: '${quellen.editor}\nvar x;'),
      _mit(quellen, editorCss: '${quellen.editorCss}\n.x { top: 0; }'),
      _mit(quellen, abnahmeMac: '${quellen.abnahmeMac}\nlk_x: 1;'),
    ]) {
      expect(fingerabdruck(alleTeile(neu)), isNot(wert));
    }
  });

  test('ein geändertes Zeichen in einer Vorlage in Dart ändert ihn', () {
    final (name, inhalt) = ausgaben.firstWhere((t) => t.$1.endsWith('.html'));
    final neu = [
      ...quellTeile(quellen, planQuellen),
      for (final t in ausgaben)
        t.$1 == name
            ? (name, inhalt.replaceFirst('<meta charset', '<meta  charset'))
            : t,
    ];
    expect(fingerabdruck(neu), isNot(wert));
  });

  test('die Meldung nennt den neuen Wert und den Weg je nach freigegeben', () {
    final offen = abweichung((
      engine: 1,
      sha256: 'alt',
      freigegeben: false,
    ), 'abc123');
    expect(offen, contains('abc123'));
    expect(offen, contains('die Nummer bleibt'));
    final fest = abweichung((
      engine: 1,
      sha256: 'alt',
      freigegeben: true,
    ), 'abc123');
    expect(fest, contains('abc123'));
    expect(fest, contains('Neue Nummer'));
  });
}
