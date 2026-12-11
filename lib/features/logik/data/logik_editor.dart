import '../../../core/web/editor_dienst.dart';
import '../../../core/web/editor_ergebnis.dart';
import '../domain/json_lesen.dart';
import '../domain/logikaufgabe.dart';

/// Wie [LogikEditor.bearbeite] endete.
sealed class LogikEditorAntwort {
  const LogikEditorAntwort();
}

/// Die Lehrkraft hat „Fertig“ gedrückt: [aufgabe] ist die Logikaufgabe als
/// JSON-Objekt, Positionen der Bausteine eingeschlossen.
final class LogikEditorFertig extends LogikEditorAntwort {
  const LogikEditorFertig(
    this.aufgabe, {
    required this.einUndAusgaengeGeaendert,
  });

  final Map<String, Object?> aufgabe;

  /// Ob sich Nummer, Name oder Schaltverhalten der Ein- oder Ausgänge gegen die
  /// Eingabe geändert haben: Anforderungen sprechen die Ein- und Ausgänge mit
  /// ihren Namen an.
  final bool einUndAusgaengeGeaendert;
}

/// Der Editor endete ohne Stand; [grund] sagt, wie.
final class LogikEditorOhneStand extends LogikEditorAntwort {
  const LogikEditorOhneStand(this.grund);

  final String grund;
}

/// Der Editor für Logikaufgaben im Browser: der Erstellmodus unter
/// `web/logik/editor/`. Entwurf und Stand sind JSON-Objekte im Aufbau der
/// Entwurfsdatei des Editors (`entwurf: true`, Titel, Aufgabentext, Ein- und
/// Ausgänge, Schaltungen mit Positionen).
///
/// Die Umwandlung zwischen Entwurf und Logikaufgabe macht die Seite selbst:
/// Ihre Klasse `Entwurf` nimmt eine `aufgabe.json` entgegen, hält alle Felder,
/// die der Editor nicht bearbeitet (Anforderungen, Gegenproben, ...), und
/// exportiert sie wieder samt den Positionen der Bausteine. Hier bleibt nur,
/// was die Seite nicht kennt ([bearbeite]).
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

  /// Öffnet den Editor mit [quelle] (eine Logikaufgabe oder ein Entwurf der KI;
  /// `null`: leere Aufgabe) und liefert, was die Lehrkraft daraus gemacht hat.
  ///
  /// Was der Editor nicht bearbeitet, übernimmt [aufgabeAusStand] aus [quelle].
  Future<LogikEditorAntwort> bearbeite({
    Map<String, Object?>? quelle,
    Future<void>? abbruchDurchKi,
  }) async {
    final ergebnis = await oeffne(
      entwurf: quelle,
      abbruchDurchKi: abbruchDurchKi,
    );
    switch (ergebnis) {
      case EditorFertig(:final stand):
        final aufgabe = aufgabeAusStand(
          (stand as Map).cast<String, Object?>(),
          quelle ?? const {},
        );
        return LogikEditorFertig(
          aufgabe,
          einUndAusgaengeGeaendert: einUndAusgaengeGeaendert(
            quelle ?? const {},
            aufgabe,
          ),
        );
      case EditorAbbruchSeite():
        return const LogikEditorOhneStand(
          'Die Lehrkraft hat den Editor mit „Abbrechen“ beendet.',
        );
      case EditorAbbruchKi():
        return const LogikEditorOhneStand('Der Aufruf wurde abgebrochen.');
      case EditorErsetzt():
        return const LogikEditorOhneStand(
          'Ein neuer Aufruf hat diesen Editor abgelöst.',
        );
    }
  }
}

/// Schaltverhalten eines Eingangs ohne Angabe, wie in `editor.js`.
const _artVorgabe = 'taster_schliesser';

/// Die Logikaufgabe aus dem Stand des Editors ([stand], die Entwurfsdatei) und
/// der [quelle], mit der er geöffnet wurde.
///
/// Der Editor kennt je Ein- oder Ausgang nur Name, Beschreibung und
/// Schaltverhalten und von den Schaltern nur die vier für Lernende. Alles
/// andere, was die Quelle dazu enthielt (etwa `anlaufschutz`), bleibt erhalten.
/// Felder auf oberster Ebene, die er nicht bearbeitet, hält er selbst.
///
/// Wirft [LogikFormatFehler], wenn das Ergebnis keine Logikaufgabe ist.
Map<String, Object?> aufgabeAusStand(
  Map<String, Object?> stand,
  Map<String, Object?> quelle,
) {
  final aufgabe = {...stand}..remove('entwurf');
  for (final liste in const ['eingaenge', 'ausgaenge']) {
    final alt = {
      for (final e in _objekte(quelle[liste]))
        if (e['id'] is String) e['id'] as String: e,
    };
    aufgabe[liste] = [
      for (final e in _objekte(aufgabe[liste])) {...?alt[e['id']], ...e},
    ];
  }
  final anzeigeAlt = quelle['anzeige'];
  final anzeigeNeu = aufgabe['anzeige'];
  if (anzeigeAlt is Map && anzeigeNeu is Map) {
    aufgabe['anzeige'] = {...anzeigeAlt.cast<String, Object?>(), ...anzeigeNeu};
  }
  // Fehler früh melden: Eine Aufgabe, die sich nicht lesen lässt, soll nicht
  // erst bei einem späteren Werkzeug auffallen.
  Logikaufgabe.ausJson(JsonObjekt.von(aufgabe, 'Aufgabe'));
  return aufgabe;
}

/// Haben sich die Ein- oder Ausgänge von [quelle] zu [aufgabe] geändert
/// (Nummer, Name, Schaltverhalten)?
bool einUndAusgaengeGeaendert(
  Map<String, Object?> quelle,
  Map<String, Object?> aufgabe,
) {
  Map<String, String> kennzeichen(Map<String, Object?> j, String liste) => {
    for (final e in _objekte(j[liste]))
      '${e['id']}':
          '${e['name'] ?? ''}|'
          '${liste == 'eingaenge' ? (e['art'] ?? _artVorgabe) : ''}',
  };
  for (final liste in const ['eingaenge', 'ausgaenge']) {
    final alt = kennzeichen(quelle, liste);
    final neu = kennzeichen(aufgabe, liste);
    if (alt.length != neu.length) return true;
    for (final e in neu.entries) {
      if (alt[e.key] != e.value) return true;
    }
  }
  return false;
}

Iterable<Map<String, Object?>> _objekte(Object? liste) => [
  if (liste is List)
    for (final e in liste)
      if (e is Map) e.cast<String, Object?>(),
];
