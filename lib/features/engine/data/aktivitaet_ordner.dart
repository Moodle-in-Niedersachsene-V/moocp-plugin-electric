import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/moodle/element_tausch.dart' show leseFelder;
import 'moocp_texte.dart';

/// Der Ordner `cm-<cmid>/`, in dem moocp eine Aktivität ablegt: Felder und
/// Dateien, daneben `.stand/` mit dem Stand beim Lesen
/// (moocp, `lib/moodle/formular_lesen.dart`).
final class AktivitaetOrdner {
  AktivitaetOrdner(String wurzel, this.cmid)
    : name = 'cm-$cmid',
      pfad = p.join(wurzel, 'cm-$cmid');

  final int cmid;

  /// Der Ordner relativ zum Arbeitsordner, wie ihn `aendern` annimmt.
  final String name;
  final String pfad;

  String get _stand => p.join(pfad, '.stand');

  /// Im Ordner liegt etwas, das nicht in Moodle steht. Neu lesen verwürfe es.
  /// Verglichen wird, was `aendern` schreiben würde. Ein Ordner ohne `.stand/`
  /// lässt sich nicht beurteilen und zählt mit.
  bool get hatUngespeichertes {
    if (!Directory(pfad).existsSync()) return false;
    if (!Directory(_stand).existsSync()) return true;
    return !_gleicheTexte(_felder(pfad), _felder(_stand)) ||
        !_gleicheTexte(_einstellungen(pfad), _einstellungen(_stand)) ||
        !_gleicheDateien('dateien') ||
        !_gleicheDateien('bereiche');
  }

  /// Bringt den Ordner auf den Stand beim Lesen zurück. Nur, wenn davor nichts
  /// Ungespeichertes darin lag.
  void stelleWiederHer() {
    final jetzt = _dateien(p.join(pfad, 'dateien'));
    final alt = _dateien(p.join(_stand, 'dateien'));
    for (final name in jetzt.keys) {
      if (!alt.containsKey(name)) jetzt[name]!.deleteSync();
    }
    for (final MapEntry(key: name, value: datei) in alt.entries) {
      File(p.join(pfad, 'dateien', name))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(datei.readAsBytesSync());
    }
    for (final MapEntry(key: feld, value: html) in _felder(_stand).entries) {
      File(p.join(pfad, '$feld.html')).writeAsStringSync(html);
    }
  }

  /// Was `aktivitaet_lesen` in `uebersicht.json` festhält.
  ({String modul, int? kurs, String name, List<String> nichtGelesen})
  uebersicht() {
    final datei = File(p.join(pfad, 'uebersicht.json'));
    try {
      final json = jsonDecode(datei.readAsStringSync());
      if (json case {
        'modul': final String modul,
        'nichtGelesen': final List<Object?> fehlend,
      }) {
        return (
          modul: modul,
          kurs: int.tryParse('${json['kurs']}'),
          name: json['name'] is String ? json['name'] as String : '',
          nichtGelesen: [for (final f in fehlend) '$f'],
        );
      }
    } on FileSystemException {
      // Wie eine Datei in fremder Form.
    } on FormatException {
      // Wie eine Datei in fremder Form.
    }
    throw const Lesefehler(
      'Die Übersicht, die aktivitaet_lesen ablegt, fehlt oder hat nicht die '
      'erwartete Form.',
    );
  }

  static Map<String, String> _felder(String ordner) =>
      leseFelder(ordner)..remove('formular');

  static Map<String, String> _einstellungen(String ordner) {
    final datei = File(p.join(ordner, 'einstellungen.json'));
    return {if (datei.existsSync()) 'einstellungen': datei.readAsStringSync()};
  }

  static bool _gleicheTexte(Map<String, String> a, Map<String, String> b) {
    String zeilen(String s) =>
        s.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    return a.length == b.length &&
        a.keys.every((k) => b[k] != null && zeilen(a[k]!) == zeilen(b[k]!));
  }

  bool _gleicheDateien(String unterordner) {
    final a = _dateien(p.join(pfad, unterordner));
    final b = _dateien(p.join(_stand, unterordner));
    return a.length == b.length &&
        a.keys.every((k) => b[k] != null && _gleicherInhalt(a[k]!, b[k]!));
  }

  static bool _gleicherInhalt(File a, File b) {
    if (a.lengthSync() != b.lengthSync()) return false;
    final x = a.readAsBytesSync(), y = b.readAsBytesSync();
    for (var i = 0; i < x.length; i++) {
      if (x[i] != y[i]) return false;
    }
    return true;
  }

  static Map<String, File> _dateien(String ordner) {
    final verzeichnis = Directory(ordner);
    return {
      if (verzeichnis.existsSync())
        for (final f
            in verzeichnis
                .listSync(recursive: true, followLinks: false)
                .whereType<File>())
          p.relative(f.path, from: ordner): f,
    };
  }
}
