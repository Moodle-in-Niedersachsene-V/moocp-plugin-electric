// Die Hilfe des Erstellmodus (`editor/hilfe.js`): Jedes Thema ist vollständig,
// und was nur mit einer LOGO! gilt, erscheint erst, wenn eine im Plan steht.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:test/test.dart';

void main() {
  late JsEngine engine;

  setUpAll(() async {
    final quellen = await PlanStackQuellen.ausWebOrdner();
    engine = JsEngine();
    final r = engine.auswerten(
      '${File('web/stromlaufplan/editor/hilfe.js').readAsStringSync()}\n'
      '${quellen.sim}\n${quellen.editor}\n'
      '${File('web/stromlaufplan/editor/erstellen.js').readAsStringSync()}\n;1',
    );
    expect(r.istFehler, isFalse, reason: r.text);
  });
  tearDownAll(() => engine.freigeben());

  List<Map<String, Object?>> themen({required bool mitLogo}) {
    final r = engine.auswerten(
      'JSON.stringify(PlanEditor.hilfeThemen(PLAN_HILFE, $mitLogo))',
    );
    expect(r.istFehler, isFalse, reason: r.text);
    return (jsonDecode(r.text) as List).cast();
  }

  test('jedes Thema hat Titel und Text', () {
    for (final t in themen(mitLogo: true)) {
      expect(t['titel'], isNotEmpty);
      expect(t['kurz'], isNotEmpty, reason: '${t['titel']}');
    }
  });

  test('das Thema zur LOGO! steht nur mit LOGO! im Plan', () {
    final ohne = [for (final t in themen(mitLogo: false)) t['titel']];
    final mit = [for (final t in themen(mitLogo: true)) t['titel']];
    expect(ohne, isNot(contains('LOGO! im Plan')));
    expect(mit.where((t) => !ohne.contains(t)), ['LOGO! im Plan']);
  });

  test('es erklärt Programm, Zuordnungsliste und Simulation', () {
    final t = themen(mitLogo: true)
        .singleWhere((t) => t['titel'] == 'LOGO! im Plan');
    final schritte = (t['schritte'] as List).join(' ');
    for (final wort in [
      'Doppelklick',
      '„Zuordnungsliste“',
      '„Aus der Verdrahtung füllen“',
      'Signalen',
    ]) {
      expect(schritte, contains(wort));
    }
  });

  test('die Hilfe nennt den Knopf „Abgeben“', () {
    expect(jsonEncode(themen(mitLogo: false)), contains('„Abgeben“'));
  });
}
