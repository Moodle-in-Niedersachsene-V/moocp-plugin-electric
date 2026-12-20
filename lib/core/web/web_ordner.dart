import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

/// Der Ordner `web/` lässt sich nicht finden. [meldung] nennt alle geprüften
/// Orte.
class WebOrdnerFehler implements Exception {
  final String meldung;

  const WebOrdnerFehler(this.meldung);

  @override
  String toString() => 'WebOrdnerFehler: $meldung';
}

/// Findet den Ordner `web/` neben dem Programm.
///
/// Zwei Fälle: Das gebaute Plugin (`bin/elektro.exe`, `lib/`, `web/` im selben
/// Plugin-Ordner) und die Entwicklung (`dart run`, `dart test`; `web/` liegt im
/// Paketordner). Im ersten Fall ist das Programm selbst die ausführbare Datei,
/// im zweiten die `dart`-Laufzeit, und das Paket lässt sich über seine
/// Paketadresse auf den Quelltext zurückführen.
///
/// [kennDatei] ist eine Datei des Prüfkerns der Aufgabenart, relativ zu `web/`
/// mit `/` (etwa `logik/kern/logo-sim.js`); nur ein Ordner, in dem sie liegt,
/// gilt als brauchbarer `web/`-Ordner.
///
/// Wirft [WebOrdnerFehler] mit allen geprüften Orten, wenn es keinen gibt.
Future<Directory> findeWebOrdner({
  required String kennDatei,
  String? programm,
  Future<Uri?> Function()? paketAdresse,
}) async {
  final kandidaten = <String>[];

  final exe = programm ?? Platform.resolvedExecutable;
  final exeName = p.basenameWithoutExtension(exe).toLowerCase();
  if (exeName != 'dart') {
    kandidaten.add(p.join(p.dirname(p.dirname(exe)), 'web'));
  }

  Directory? gefunden = _ersterMitKern(kandidaten, kennDatei);
  if (gefunden != null) return gefunden;

  // Die Paketadresse fragen wir erst jetzt: Im gebauten Programm gibt es sie
  // nicht, und dort hat der Ort neben bin/ schon gepasst.
  final adresse = await (paketAdresse ?? _eigenePaketAdresse)();
  if (adresse != null && adresse.scheme == 'file') {
    // …/lib/elektro.dart → Paketordner
    kandidaten.add(p.join(p.dirname(p.dirname(adresse.toFilePath())), 'web'));
  }
  gefunden = _ersterMitKern(kandidaten, kennDatei);
  if (gefunden != null) return gefunden;
  throw WebOrdnerFehler(
    'Der Ordner web/ mit dem Prüfkern (web/${p.posix.dirname(kennDatei)}/) '
    'fehlt. Er gehört neben bin/ und lib/ ins Plugin. Gesucht in: '
    '${kandidaten.isEmpty ? '(kein Ort ableitbar)' : kandidaten.join(', ')}.',
  );
}

Directory? _ersterMitKern(List<String> kandidaten, String kennDatei) {
  for (final kandidat in kandidaten) {
    if (File(p.joinAll([kandidat, ...p.posix.split(kennDatei)])).existsSync()) {
      return Directory(kandidat);
    }
  }
  return null;
}

Future<Uri?> _eigenePaketAdresse() =>
    Isolate.resolvePackageUri(Uri.parse('package:elektro/elektro.dart'));
