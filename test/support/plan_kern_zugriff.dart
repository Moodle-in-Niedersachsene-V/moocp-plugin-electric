import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;

/// Roher Zugriff auf die Kerndateien des Stromlaufplans (`plan-bibliothek.js`,
/// `plan-sim.js`) in QuickJS für die Kerntests. Wie `KernZugriff` für die
/// Logikaufgabe: Aufgerufen wird mit JSON, zurück kommt JSON.
class PlanKernZugriff {
  final JsEngine _engine;

  PlanKernZugriff._(this._engine);

  /// Die Kerndateien in Ladereihenfolge; Dateien späterer Pakete kommen dazu.
  static const _dateien = ['plan-bibliothek.js', 'plan-sim.js'];

  static Future<PlanKernZugriff> laden() async {
    final web = await findeWebOrdner();
    final engine = JsEngine();
    try {
      for (final datei in _dateien) {
        final ergebnis = engine.auswerten(
          File(p.join(web.path, 'stromlaufplan', 'kern', datei))
              .readAsStringSync(),
        );
        if (ergebnis.istFehler) {
          throw StateError(
            'Der Kern $datei lässt sich nicht laden: ${ergebnis.text}',
          );
        }
      }
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
    return PlanKernZugriff._(engine);
  }

  void freigeben() => _engine.freigeben();

  /// Ruft die JavaScript-Funktion [funktion] (etwa `PlanSim.lies`) mit
  /// [argumente] (JSON) auf und gibt ihr Ergebnis als JSON-Wert zurück. Wirft
  /// [StateError], wenn die Funktion eine Ausnahme wirft.
  Object? rufe(String funktion, [List<Object?> argumente = const []]) {
    // jsonEncode eines Textes ist ein gültiges JavaScript-Zeichenkettenliteral.
    final literal = jsonEncode(jsonEncode(argumente));
    final ergebnis = _engine.auswerten(
      'JSON.stringify($funktion(...JSON.parse($literal))) ?? "null"',
    );
    if (ergebnis.istFehler) {
      throw StateError('$funktion: ${ergebnis.text}');
    }
    return jsonDecode(ergebnis.text);
  }

  /// `PlanSim.lies`: Fehler, normalisierte Bauteile, Leitungen und Strompfade.
  Map<String, Object?> lies(Object? schaltung) =>
      (rufe('PlanSim.lies', [schaltung]) as Map).cast();

  /// `PlanSim.netze`: Netznummern je Anschluss, Leitung und Schiene.
  Map<String, Object?> netze(Object? schaltung) =>
      (rufe('PlanSim.netze', [schaltung]) as Map).cast();

  /// `PlanSim.uebersetze`: die Anlage; [aufgabe] darf null sein.
  Map<String, Object?> uebersetze(
    Object? aufgabe,
    Object? schaltung, {
    bool fremde = false,
  }) =>
      (rufe('PlanSim.uebersetze', [aufgabe, schaltung, fremde]) as Map).cast();

  /// Nur die Fehlermeldungen von `PlanSim.lies`.
  List<String> fehler(Object? schaltung) => [
    for (final f in lies(schaltung)['fehler'] as List) '$f',
  ];
}
