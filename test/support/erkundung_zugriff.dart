import 'js_zugriff.dart';

/// Roher Zugriff auf `gemeinsam/kern/erkundung.js` in QuickJS für die Tests der
/// allgemeinen Zustandssuche. Maschinen sind Funktionen und bleiben auf der
/// JavaScript-Seite; der Test legt sie in [zusatz] an und ruft sie mit JSON.
class ErkundungZugriff extends JsZugriff {
  ErkundungZugriff._(super.engine);

  /// Lädt die Suche; [zusatz] ist JavaScript, das danach läuft (die
  /// Spielmaschine des Tests).
  static Future<ErkundungZugriff> laden({String? zusatz}) async =>
      ErkundungZugriff._(
        await JsZugriff.ladeEngine([
          ['gemeinsam', 'kern', 'erkundung.js'],
        ], zusatz: zusatz),
      );
}
