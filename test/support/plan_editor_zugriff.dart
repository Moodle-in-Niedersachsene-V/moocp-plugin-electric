import 'js_zugriff.dart';

/// Roher Zugriff auf die reinen Dateien des Stromlaufplan-Editors in QuickJS
/// (alles unter `editor/`, was ohne DOM läuft) samt der Kerndateien, von denen
/// sie abhängen. Aufgerufen wird mit JSON, zurück kommt JSON.
class PlanEditorZugriff extends JsZugriff {
  PlanEditorZugriff._(super.engine);

  /// Die Dateien unter `web/` in Ladereihenfolge, wie sie `erstellen.html`
  /// nennt (ohne die Dateien, die ein DOM brauchen).
  static const _dateien = [
    ['gemeinsam', 'kern', 'ausdruck.js'],
    ['gemeinsam', 'kern', 'auswertung.js'],
    ['gemeinsam', 'kern', 'erkundung.js'],
    ['stromlaufplan', 'kern', 'plan-bibliothek.js'],
    ['stromlaufplan', 'kern', 'plan-sim.js'],
    ['logik', 'kern', 'logo-sim.js'],
    ['stromlaufplan', 'kern', 'plan-logo.js'],
    ['stromlaufplan', 'kern', 'plan-pruef.js'],
    ['gemeinsam', 'editor', 'grund.js'],
    ['gemeinsam', 'editor', 'dom.js'],
    ['gemeinsam', 'editor', 'verlauf.js'],
    ['gemeinsam', 'editor', 'seiten.js'],
    ['gemeinsam', 'editor', 'ablage.js'],
    ['gemeinsam', 'editor', 'dateiablauf.js'],
    ['gemeinsam', 'kern', 'kalender.js'],
    ['gemeinsam', 'editor', 'zeitbasis.js'],
    ['stromlaufplan', 'editor', 'leitungen.js'],
    ['stromlaufplan', 'editor', 'beschriftung.js'],
    ['stromlaufplan', 'editor', 'symbole.js'],
    ['stromlaufplan', 'editor', 'modell.js'],
    ['stromlaufplan', 'editor', 'einrasten.js'],
    ['stromlaufplan', 'editor', 'entwurf.js'],
    ['stromlaufplan', 'editor', 'sim-steuerung.js'],
    ['stromlaufplan', 'editor', 'sim-anzeige.js'],
    ['stromlaufplan', 'editor', 'rueckmeldung.js'],
    ['stromlaufplan', 'editor', 'pruefung.js'],
    ['stromlaufplan', 'editor', 'zuordnung.js'],
    ['stromlaufplan', 'editor', 'programm.js'],
    ['stromlaufplan', 'editor', 'datei.js'],
    ['stromlaufplan', 'editor', 'erstellen.js'],
  ];

  static Future<PlanEditorZugriff> laden() async =>
      PlanEditorZugriff._(await JsZugriff.ladeEngine(_dateien));
}
