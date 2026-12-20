import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;

/// Roher Zugriff auf die reinen Dateien des Stromlaufplan-Editors in QuickJS
/// (`editor/leitungen.js`, `editor/modell.js` und was später dazukommt) samt der Kerndateien, von denen
/// sie abhängen. Aufgerufen wird mit JSON, zurück kommt JSON.
class PlanEditorZugriff {
  final JsEngine _engine;

  PlanEditorZugriff._(this._engine);

  /// Die Dateien unter `web/` in Ladereihenfolge; neue Dateien des Editors
  /// werden hier angehängt.
  static const _dateien = [
    'stromlaufplan/kern/plan-bibliothek.js',
    'stromlaufplan/kern/plan-sim.js',
    'gemeinsam/editor/grund.js',
    'gemeinsam/editor/verlauf.js',
    'gemeinsam/editor/seiten.js',
    'stromlaufplan/editor/leitungen.js',
    'stromlaufplan/editor/beschriftung.js',
    'stromlaufplan/editor/modell.js',
    'stromlaufplan/editor/sim-steuerung.js',
  ];

  static Future<PlanEditorZugriff> laden() async {
    final web = await findeWebOrdner();
    final engine = JsEngine();
    try {
      for (final datei in _dateien) {
        final ergebnis = engine.auswerten(
          File(p.join(web.path, datei)).readAsStringSync(),
        );
        if (ergebnis.istFehler) {
          throw StateError(
            'Die Datei $datei lässt sich nicht laden: ${ergebnis.text}',
          );
        }
      }
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
    return PlanEditorZugriff._(engine);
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

  /// Ruft die JavaScript-Funktion [funktion] (etwa `PlanLeitungen.verlege`)
  /// mit [argumente] (JSON) auf und gibt ihr Ergebnis als JSON-Wert zurück.
  /// Wirft [StateError], wenn die Funktion eine Ausnahme wirft.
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
