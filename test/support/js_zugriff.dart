import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;

/// Der gemeinsame Teil der Lader unter `test/support/`: lädt JavaScript-Dateien
/// unter `web/` in eine [JsEngine] und ruft Funktionen mit JSON auf. Die
/// Unterklassen sagen, welche Dateien sie laden und was sie damit anbieten.
abstract class JsZugriff {
  final JsEngine _engine;

  JsZugriff(this._engine);

  /// Lädt die [dateien] (Pfadteile unter `web/`) in Reihenfolge in eine neue
  /// Engine; [zusatz] ist JavaScript, das danach läuft. Wirft [StateError] mit
  /// dem Namen der Datei, wenn eine nicht lädt, und gibt die Engine dann frei.
  static Future<JsEngine> ladeEngine(
    List<List<String>> dateien, {
    String? zusatz,
  }) async {
    final web = await findeWebOrdner();
    final engine = JsEngine();
    try {
      for (final teile in dateien) {
        _auswerten(
          engine,
          File(p.joinAll([web.path, ...teile])).readAsStringSync(),
          teile.last,
        );
      }
      if (zusatz != null) _auswerten(engine, zusatz, 'der Zusatz');
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
    return engine;
  }

  static void _auswerten(JsEngine engine, String code, String name) {
    final ergebnis = engine.auswerten(code);
    if (ergebnis.istFehler) {
      throw StateError('$name lässt sich nicht laden: ${ergebnis.text}');
    }
  }

  void freigeben() => _engine.freigeben();

  /// Führt [code] aus (Anweisungen; der Zustand bleibt in der Engine) und wirft
  /// [StateError], wenn er eine Ausnahme wirft.
  void ausfuehren(String code) {
    final ergebnis = _engine.auswerten(code);
    if (ergebnis.istFehler) {
      throw StateError('ausfuehren: ${ergebnis.text}');
    }
  }

  /// Wertet den Ausdruck [ausdruck] aus und gibt das Ergebnis als JSON-Wert
  /// zurück. Wirft [StateError], wenn er eine Ausnahme wirft.
  Object? wert(String ausdruck) {
    final ergebnis = _engine.auswerten('JSON.stringify($ausdruck) ?? "null"');
    if (ergebnis.istFehler) {
      throw StateError('$ausdruck: ${ergebnis.text}');
    }
    return jsonDecode(ergebnis.text);
  }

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
}
