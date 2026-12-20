import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/js/js_engine.dart';
import 'package:elektro/features/logik/data/web_ordner.dart';
import 'package:path/path.dart' as p;

/// Zugriff auf die Schaltzeichen des Stromlaufplans (`symbole.js`) in QuickJS,
/// also ohne Browser: Gezeichnet wird in Knotenbäume, die als SVG-Text
/// zurückkommen. Wie `PlanKernZugriff`: Aufgerufen wird mit JSON.
class PlanSymboleZugriff {
  final JsEngine _engine;

  PlanSymboleZugriff._(this._engine);

  /// Ladereihenfolge wie im Editor: gemeinsame DOM-Bausteine, Bibliothek,
  /// Symbole.
  static const _dateien = [
    ['gemeinsam', 'editor', 'dom.js'],
    ['stromlaufplan', 'kern', 'plan-bibliothek.js'],
    ['stromlaufplan', 'editor', 'symbole.js'],
  ];

  static Future<PlanSymboleZugriff> laden() async {
    final web = await findeWebOrdner();
    final engine = JsEngine();
    try {
      for (final teile in _dateien) {
        final ergebnis = engine.auswerten(
          File(p.joinAll([web.path, ...teile])).readAsStringSync(),
        );
        if (ergebnis.istFehler) {
          throw StateError(
            '${teile.last} lässt sich nicht laden: ${ergebnis.text}',
          );
        }
      }
    } catch (_) {
      engine.freigeben();
      rethrow;
    }
    return PlanSymboleZugriff._(engine);
  }

  void freigeben() => _engine.freigeben();

  /// Wertet [ausdruck] aus und gibt das Ergebnis als JSON-Wert zurück. Wirft
  /// [StateError], wenn der Ausdruck eine Ausnahme wirft.
  Object? rufe(String ausdruck) {
    final ergebnis = _engine.auswerten('JSON.stringify($ausdruck) ?? "null"');
    if (ergebnis.istFehler) throw StateError('$ausdruck: ${ergebnis.text}');
    return jsonDecode(ergebnis.text);
  }

  /// Der Text eines Aufrufs, der im Papierweg läuft (`ohneBrowser`).
  String _druck(String knoten) =>
      rufe('EditorTeile.dom.ohneBrowser(() => $knoten.alsText())')! as String;

  /// Alle Einträge der Bibliothek in der Reihenfolge der Tabelle.
  List<Map<String, Object?>> typen() =>
      (rufe('PlanBibliothek.typen()') as List).cast<Map<String, Object?>>();

  /// `PlanBibliothek.anschlussLagen` eines gesetzten Bauteils.
  List<Map<String, Object?>> anschlussLagen(Map<String, Object?> bauteil) =>
      (rufe('PlanBibliothek.anschlussLagen(${jsonEncode(bauteil)})') as List)
          .cast<Map<String, Object?>>();

  /// `PlanSymbole.zeichne` als SVG-Text (eine Gruppe).
  String zeichne(
    Map<String, Object?> bauteil, [
    Map<String, Object?>? zustand,
  ]) => _druck(
    'PlanSymbole.zeichne(${jsonEncode(bauteil)}, ${jsonEncode(zustand ?? {})})',
  );

  /// `PlanSymbole.palette` als SVG-Text (eine Gruppe).
  String palette(String typ) =>
      _druck('PlanSymbole.palette(${jsonEncode(typ)})');

  /// `PlanSymbole.paletteMass`.
  Map<String, Object?> paletteMass(String typ) =>
      (rufe('PlanSymbole.paletteMass(${jsonEncode(typ)})') as Map)
          .cast<String, Object?>();

  /// `PlanSymbole.begrenzung`: x1, y1, x2, y2.
  Map<String, num> begrenzung(Map<String, Object?> bauteil) =>
      (rufe('PlanSymbole.begrenzung(${jsonEncode(bauteil)})') as Map)
          .cast<String, num>();

  /// Das Bauteil als eigenständiges SVG, wie es die Papierfassung baut:
  /// `druckSvg` mit `PlanSymbole.DRUCK_STIL`.
  String druckSvg(
    Map<String, Object?> bauteil, [
    Map<String, Object?>? zustand,
  ]) =>
      rufe(
            'EditorTeile.dom.ohneBrowser(() => EditorTeile.dom.druckSvg('
            "PlanSymbole.DRUCK_STIL, 'Symbol', 300, 200, "
            '[PlanSymbole.zeichne(${jsonEncode(bauteil)}, ${jsonEncode(zustand ?? {})})]))',
          )!
          as String;
}
