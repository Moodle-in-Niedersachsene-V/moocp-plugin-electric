import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

import '../domain/pruefkern.dart';

/// Unterordner von `web/`, in dem der Prüfkern liegt; daran erkennen wir einen
/// brauchbaren `web/`-Ordner.
const _kernUnterordner = 'logik/kern';

/// Findet den Ordner `web/` neben dem Programm.
///
/// Zwei Fälle: Das gebaute Plugin (`bin/elektro.exe`, `lib/`, `web/` im selben
/// Plugin-Ordner) und die Entwicklung (`dart run`, `dart test`; `web/` liegt im
/// Paketordner). Im ersten Fall ist das Programm selbst die ausführbare Datei,
/// im zweiten die `dart`-Laufzeit, und das Paket lässt sich über seine
/// Paketadresse auf den Quelltext zurückführen.
///
/// Wirft [PruefkernFehler] mit allen geprüften Orten, wenn es keinen gibt.
Future<Directory> findeWebOrdner({
  String? programm,
  Future<Uri?> Function()? paketAdresse,
}) async {
  final kandidaten = <String>[];

  final exe = programm ?? Platform.resolvedExecutable;
  final exeName = p.basenameWithoutExtension(exe).toLowerCase();
  if (exeName != 'dart') {
    kandidaten.add(p.join(p.dirname(p.dirname(exe)), 'web'));
  }

  Directory? gefunden = _ersterMitKern(kandidaten);
  if (gefunden != null) return gefunden;

  // Die Paketadresse fragen wir erst jetzt: Im gebauten Programm gibt es sie
  // nicht, und dort hat der Ort neben bin/ schon gepasst.
  final adresse = await (paketAdresse ?? _eigenePaketAdresse)();
  if (adresse != null && adresse.scheme == 'file') {
    // …/lib/elektro.dart → Paketordner
    kandidaten.add(p.join(p.dirname(p.dirname(adresse.toFilePath())), 'web'));
  }
  gefunden = _ersterMitKern(kandidaten);
  if (gefunden != null) return gefunden;
  throw PruefkernFehler(
    'Der Ordner web/ mit dem Prüfkern (web/$_kernUnterordner/) fehlt. '
    'Er gehört neben bin/ und lib/ ins Plugin. Gesucht in: '
    '${kandidaten.isEmpty ? '(kein Ort ableitbar)' : kandidaten.join(', ')}.',
  );
}

Directory? _ersterMitKern(List<String> kandidaten) {
  for (final kandidat in kandidaten) {
    if (File(p.join(kandidat, _kernUnterordner, 'logo-sim.js')).existsSync()) {
      return Directory(kandidat);
    }
  }
  return null;
}

Future<Uri?> _eigenePaketAdresse() =>
    Isolate.resolvePackageUri(Uri.parse('package:elektro/elektro.dart'));
