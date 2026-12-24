import 'dart:convert';

import 'js_zugriff.dart';

/// Zugriff auf die Schaltzeichen des Stromlaufplans (`symbole.js`) in QuickJS,
/// also ohne Browser: Gezeichnet wird in Knotenbäume, die als SVG-Text
/// zurückkommen. Aufgerufen wird mit Ausdrücken, zurück kommt JSON.
class PlanSymboleZugriff extends JsZugriff {
  PlanSymboleZugriff._(super.engine);

  /// Ladereihenfolge wie im Editor: gemeinsame DOM-Bausteine, Bibliothek,
  /// Symbole. Die Dateien der LOGO! tragen ihre Zeile in die Bibliothek ein.
  static const _dateien = [
    ['gemeinsam', 'editor', 'dom.js'],
    ['gemeinsam', 'kern', 'ausdruck.js'],
    ['gemeinsam', 'kern', 'auswertung.js'],
    ['gemeinsam', 'kern', 'erkundung.js'],
    ['stromlaufplan', 'kern', 'plan-bibliothek.js'],
    ['stromlaufplan', 'kern', 'plan-sim.js'],
    ['logik', 'kern', 'logo-sim.js'],
    ['stromlaufplan', 'kern', 'plan-logo.js'],
    ['stromlaufplan', 'editor', 'symbole.js'],
  ];

  static Future<PlanSymboleZugriff> laden() async =>
      PlanSymboleZugriff._(await JsZugriff.ladeEngine(_dateien));

  /// Der Text eines Aufrufs, der im Papierweg läuft (`ohneBrowser`).
  String _druck(String knoten) =>
      wert('EditorTeile.dom.ohneBrowser(() => $knoten.alsText())')! as String;

  /// Alle Einträge der Bibliothek in der Reihenfolge der Tabelle.
  List<Map<String, Object?>> typen() =>
      (wert('PlanBibliothek.typen()') as List).cast<Map<String, Object?>>();

  /// `PlanBibliothek.anschlussLagen` eines gesetzten Bauteils.
  List<Map<String, Object?>> anschlussLagen(Map<String, Object?> bauteil) =>
      (wert('PlanBibliothek.anschlussLagen(${jsonEncode(bauteil)})') as List)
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
      (wert('PlanSymbole.paletteMass(${jsonEncode(typ)})') as Map)
          .cast<String, Object?>();

  /// `PlanSymbole.begrenzung`: x1, y1, x2, y2.
  Map<String, num> begrenzung(Map<String, Object?> bauteil) =>
      (wert('PlanSymbole.begrenzung(${jsonEncode(bauteil)})') as Map)
          .cast<String, num>();

  /// Das Bauteil als eigenständiges SVG, wie es die Papierfassung baut:
  /// `druckSvg` mit `PlanSymbole.DRUCK_STIL`.
  String druckSvg(
    Map<String, Object?> bauteil, [
    Map<String, Object?>? zustand,
  ]) =>
      wert(
            'EditorTeile.dom.ohneBrowser(() => EditorTeile.dom.druckSvg('
            "PlanSymbole.DRUCK_STIL, 'Symbol', 300, 200, "
            '[PlanSymbole.zeichne(${jsonEncode(bauteil)}, ${jsonEncode(zustand ?? {})})]))',
          )!
          as String;
}
