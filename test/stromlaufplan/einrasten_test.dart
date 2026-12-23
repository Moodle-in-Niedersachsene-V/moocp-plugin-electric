import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Das Einrasten der Schienen (`editor/einrasten.js`): Sie beginnen
/// untereinander.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async => js = await PlanEditorZugriff.laden());
  tearDownAll(() => js.freigeben());

  Map<String, Object?> schiene(String id, int x, int y) => {
    'id': id,
    'typ': 'schiene',
    'x': x,
    'y': y,
    'leiter': 'L1',
    'laenge': 200,
    'dreh': 0,
  };

  const eintrag = {
    'typ': 'schiene',
    'felder': {'leiter': 'L2'},
  };

  Map setze(List<Object?> bauteile, int x, int y) =>
      js.rufe('PlanEinrasten.platzLage', [
        bauteile,
        eintrag,
        {'x': x, 'y': y},
      ]) as Map;

  Map fange(List<Object?> bauteile, int x, [List<String> ausser = const []]) =>
      js.rufe('PlanEinrasten.anfangFangen', [bauteile, x, 80, ausser]) as Map;

  test('eine neue Schiene übernimmt das linke Ende der vorhandenen', () {
    final plan = [schiene('B1', 60, 40), schiene('B2', 40, 60)];
    final p = setze(plan, 300, 80);
    expect([p['x'], p['y']], [40, 80]);
    expect(p['fuehrung'], {'x': 40, 'y1': 60, 'y2': 80});
  });

  test('die erste Schiene liegt, wo der Zeiger ist', () {
    final p = setze([], 300, 80);
    expect(p['x'], isNot(40));
    expect(p['fuehrung'], isNull);
  });

  test('beim Ziehen rastet das linke Ende nahe am Ende einer anderen ein', () {
    final plan = [schiene('B1', 40, 40), schiene('B2', 200, 60)];
    expect(fange(plan, 60)['x'], 40);
    expect(fange(plan, 190)['x'], 200);
  });

  test('weiter weg bleibt es frei, und die gezogene Schiene zählt nicht', () {
    final plan = [schiene('B1', 40, 40)];
    expect(fange(plan, 70), {'x': 70, 'fuehrung': null});
    expect(fange(plan, 50, ['B1'])['x'], 50);
  });
}
