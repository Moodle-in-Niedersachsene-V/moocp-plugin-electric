import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import 'schaltungen.dart';

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  /// Die Beobachtungen nach dem Einschalten und nach jedem Ereignis.
  List<String> ablauf(Map<String, Object?> plan, List<Schritt> folge) {
    final l = kern.einschalten(kern.uebersetze(null, plan));
    final aus = [l.beobachtung()];
    for (final (art, name) in folge) {
      switch (art) {
        case 'kippe':
          l.kippe(name);
        case 'schutz':
          l.kippe(name, schutz: true);
        case 'zeit':
          l.zeit(name);
      }
      expect(l.fehlerhaft, isFalse, reason: '$art $name: ${l.fehler}');
      aus.add(l.beobachtung());
    }
    return aus;
  }

  for (final fall in faelle) {
    test(
      '${fall.name}: gleicher Ablauf bei anderer Reihenfolge und Kennungen',
      () {
        final plan = fall.bau().plan;
        final erwartet = ablauf(plan, fall.folge);
        for (final variante in [0, 1]) {
          expect(
            ablauf(gemischt(plan, variante), fall.folge),
            erwartet,
            reason: 'Variante $variante',
          );
        }
      },
    );
  }
}
