import 'dart:io';

import 'package:path/path.dart' as p;

import 'app_zugang.dart';

/// Ein Pfad ist unbrauchbar (außerhalb des Arbeitsordners, nicht vorhanden,
/// falsche Art); [meldung] ist für die KI bestimmt.
final class PfadFehler implements Exception {
  const PfadFehler(this.meldung);

  final String meldung;

  @override
  String toString() => 'PfadFehler: $meldung';
}

/// Der Arbeitsordner von moocp, in dem das Plugin liest und schreibt. Ein
/// Werkzeug rührt nur Pfade an, die dieser Ordner geprüft hat: Die KI nennt
/// Pfade, und was sie nennt, ist nicht vertrauenswürdig.
final class Arbeitsordner {
  Arbeitsordner._(this.wurzel, this.eigener, this.genannt);

  /// Der Arbeitsordner, mit aufgelösten Verknüpfungen.
  final String wurzel;

  /// Der Unterordner des Plugins darin.
  final String eigener;

  /// Der Arbeitsordner, wie moocp ihn nennt: So steht er in seinen Meldungen.
  final String genannt;

  /// Fragt moocp nach dem Unterordner des Plugins; der Arbeitsordner ist sein
  /// Elternordner (moocp E35: `plugin-<Kurzname>` direkt darunter). Ohne
  /// [zugang] (moocp hat keine Adresse genannt oder der Aufruf trägt kein
  /// Token) wirft es [PfadFehler].
  static Future<Arbeitsordner> ermittle(AppZugang? zugang) async {
    if (zugang == null) {
      throw const PfadFehler(
        'moocp hat dem Plugin für diesen Aufruf keinen Zugang zum Arbeitsordner '
        'gegeben; ohne ihn legt das Plugin keine Dateien ab und liest keine.',
      );
    }
    final String unterordner;
    try {
      unterordner = await zugang.arbeitsunterordner();
    } on AppZugangFehler catch (f) {
      throw PfadFehler(f.meldung);
    }
    return ausUnterordner(unterordner);
  }

  /// Für Tests und für [ermittle]: [unterordner] ist der Ordner des Plugins im
  /// Arbeitsordner.
  static Arbeitsordner ausUnterordner(String unterordner) {
    final eigener = Directory(unterordner);
    try {
      eigener.createSync(recursive: true);
      final aufgeloest = eigener.resolveSymbolicLinksSync();
      return Arbeitsordner._(
        p.dirname(aufgeloest),
        aufgeloest,
        p.dirname(unterordner),
      );
    } on FileSystemException {
      throw const PfadFehler(
        'Der Ordner des Plugins im Arbeitsordner von moocp lässt sich nicht '
        'anlegen oder lesen.',
      );
    }
  }

  /// [pfad] relativ zum Arbeitsordner, für Antworten an die KI. moocp nimmt
  /// relative Pfade an; ein absoluter Pfad enthielte den Benutzernamen von
  /// Windows, und den hält moocp zu Recht für einen möglichen Personennamen.
  String fuerAntwort(String pfad) => p.relative(pfad, from: wurzel);

  /// Die vorhandene Datei [pfad] (absolut oder relativ zum Arbeitsordner).
  String vorhandeneDatei(String pfad) =>
      _pruefe(pfad, FileSystemEntityType.file);

  /// Den vorhandenen Ordner [pfad] (absolut oder relativ zum Arbeitsordner).
  String vorhandenerOrdner(String pfad) =>
      _pruefe(pfad, FileSystemEntityType.directory);

  String _pruefe(String pfad, FileSystemEntityType art) {
    final voll = p.isAbsolute(pfad) ? pfad : p.join(wurzel, pfad);
    final String aufgeloest;
    try {
      aufgeloest = art == FileSystemEntityType.directory
          ? Directory(voll).resolveSymbolicLinksSync()
          : File(voll).resolveSymbolicLinksSync();
    } on FileSystemException {
      throw PfadFehler(
        '${_benenne(pfad)} gibt es nicht. Das Plugin arbeitet nur im '
        'Arbeitsordner von moocp; nimm den Pfad, den moocp genannt hat.',
      );
    }
    if (!p.isWithin(wurzel, aufgeloest)) {
      throw PfadFehler(
        '${_benenne(pfad)} liegt außerhalb des Arbeitsordners von moocp. Das '
        'Plugin liest und schreibt nur darin.',
      );
    }
    if (FileSystemEntity.typeSync(aufgeloest) != art) {
      throw PfadFehler(
        art == FileSystemEntityType.directory
            ? '${_benenne(pfad)} ist kein Ordner.'
            : '${_benenne(pfad)} ist keine Datei.',
      );
    }
    return aufgeloest;
  }

  /// [pfad] für eine Fehlermeldung, aus demselben Grund wie [fuerAntwort] nie
  /// absolut: Ein absoluter Pfad außerhalb des Arbeitsordners wird gar nicht
  /// wiederholt, die KI kennt ihn ja.
  String _benenne(String pfad) {
    if (!p.isAbsolute(pfad)) return '„$pfad“';
    if (p.isWithin(wurzel, pfad)) return '„${fuerAntwort(pfad)}“';
    return 'Der genannte Pfad';
  }
}
