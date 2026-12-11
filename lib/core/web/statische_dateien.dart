import 'dart:io';

import 'package:path/path.dart' as p;

const _inhaltsarten = <String, String>{
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.txt': 'text/plain; charset=utf-8',
  '.mac': 'text/plain; charset=utf-8',
};

/// Die Datei unter [wurzel] zu den Pfadsegmenten [segmente] einer Anfrage, oder
/// `null`, wenn der Pfad nicht erlaubt ist oder die Datei fehlt.
///
/// Erlaubt sind nur gewöhnliche Namen: Segmente wie `..` oder `.`, leere
/// Segmente und solche mit Trennzeichen, Laufwerksbuchstaben, Datenströmen
/// (`:`) oder NUL fallen aus. Zur Sicherheit muss der Pfad am Ende noch in
/// [wurzel] liegen.
File? dateiUnter(Directory wurzel, List<String> segmente) {
  if (segmente.isEmpty) return null;
  for (final s in segmente) {
    if (s.isEmpty || s == '.' || s == '..') return null;
    if (s.contains(RegExp(r'[\\/:\x00]'))) return null;
  }
  final datei = File(p.joinAll([wurzel.path, ...segmente]));
  if (!p.isWithin(p.normalize(wurzel.absolute.path), datei.absolute.path)) {
    return null;
  }
  return datei.existsSync() ? datei : null;
}

/// Der Inhaltstyp zu [datei] nach der Endung; unbekannte Endungen bleiben
/// `application/octet-stream` und werden nie als Seite gedeutet.
String inhaltsart(File datei) =>
    _inhaltsarten[p.extension(datei.path).toLowerCase()] ??
    'application/octet-stream';
