import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;

/// Roher Zugriff auf `gemeinsam/kern/erkundung.js` in QuickJS für die Tests der
/// allgemeinen Zustandssuche. Maschinen sind Funktionen und bleiben auf der
/// JavaScript-Seite; der Test legt sie in [zusatz] an und ruft sie mit JSON.
class ErkundungZugriff {
  final JsEngine _engine;

  ErkundungZugriff._(this._engine);

  /// Lädt die Suche; [zusatz] ist JavaScript, das danach läuft (die
  /// Spielmaschine des Tests).
  static Future<ErkundungZugriff> laden({String? zusatz}) async {
    final web = await findeWebOrdner();
    final engine = JsEngine();
    try {
      _auswerten(
        engine,
        File(p.join(web.path, 'gemeinsam', 'kern', 'erkundung.js'))
            .readAsStringSync(),
      );
      if (zusatz != null) _auswerten(engine, zusatz);
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
    return ErkundungZugriff._(engine);
  }

  static void _auswerten(JsEngine engine, String code) {
    final ergebnis = engine.auswerten(code);
    if (ergebnis.istFehler) {
      throw StateError(
        'Das JavaScript lässt sich nicht laden: ${ergebnis.text}',
      );
    }
  }

  void freigeben() => _engine.freigeben();

  /// Ruft die JavaScript-Funktion [funktion] mit [argumente] (JSON) auf und
  /// gibt ihr Ergebnis als JSON-Wert zurück. Wirft [StateError], wenn die
  /// Funktion eine Ausnahme wirft.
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
