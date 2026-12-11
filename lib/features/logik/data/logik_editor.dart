import '../../../core/web/editor_dienst.dart';
import '../../../core/web/editor_ergebnis.dart';

/// Der Editor für Logikaufgaben im Browser: der Erstellmodus unter
/// `web/logik/editor/`. Entwurf und Stand sind JSON-Objekte im Aufbau der
/// Entwurfsdatei des Editors (`entwurf: true`, Titel, Aufgabentext, Ein- und
/// Ausgänge, Schaltungen mit Positionen). Eine `Logikaufgabe` ist daraus nicht
/// ablesbar, ohne die Positionen der Bausteine zu verlieren; die Umwandlung ist
/// Sache des Aufrufers.
final class LogikEditor {
  LogikEditor(this._dienst);

  final EditorDienst _dienst;

  /// Die Seite unter `web/`.
  static const seite = 'logik/editor/erstellen.html';

  /// Öffnet den Editor mit [entwurf] (`null`: leere Aufgabe). Das Ergebnis und
  /// [abbruchDurchKi] haben die Bedeutung wie bei [EditorDienst.oeffne]; bei
  /// [EditorFertig] ist `stand` ein `Map<String, dynamic>`.
  Future<EditorErgebnis> oeffne({
    Map<String, Object?>? entwurf,
    Future<void>? abbruchDurchKi,
  }) => _dienst.oeffne(
    seite: seite,
    entwurf: entwurf,
    abbruchDurchKi: abbruchDurchKi,
    pruefeStand: (stand) =>
        stand is Map<String, dynamic> ? null : 'Der Entwurf ist kein Objekt.',
  );
}
