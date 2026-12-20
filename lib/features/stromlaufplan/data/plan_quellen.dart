import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/web/gemeinsame_quellen.dart';
import '../../../core/web/web_ordner.dart';
import '../domain/plan_pruefkern.dart';

/// Findet den Ordner `web/` neben dem Programm und erkennt ihn am Prüfkern des
/// Stromlaufplans. Wirft [PlanPruefkernFehler], wenn es keinen gibt.
Future<Directory> findePlanWebOrdner() async {
  try {
    return await findeWebOrdner(kennDatei: 'stromlaufplan/kern/plan-sim.js');
  } on WebOrdnerFehler catch (e) {
    throw PlanPruefkernFehler(e.meldung);
  }
}

/// Die JavaScript-Quellen des Prüfkerns des Stromlaufplans in der Reihenfolge,
/// in der sie geladen werden: erst die gemeinsamen Kerne (`web/gemeinsam/kern/`),
/// dann die des Stromlaufplans (`web/stromlaufplan/kern/`).
class PlanQuellen {
  /// Pfade unter `web/`, in Ladereihenfolge.
  static final dateien = [
    for (final datei in gemeinsameKernDateien) p.normalize(datei),
    p.join('gemeinsam', 'kern', 'erkundung.js'),
    p.join('stromlaufplan', 'kern', 'plan-bibliothek.js'),
    p.join('stromlaufplan', 'kern', 'plan-sim.js'),
    p.join('stromlaufplan', 'kern', 'plan-pruef.js'),
  ];

  /// Der Text der Dateien aus [dateien], in derselben Reihenfolge.
  final List<String> kern;

  const PlanQuellen(this.kern);

  /// Liest die Quellen aus dem Ordner [webOrdner]; ohne Angabe wird der Ordner
  /// neben dem Programm gesucht. Wirft [PlanPruefkernFehler], wenn der Ordner
  /// oder eine Datei fehlt.
  static Future<PlanQuellen> ausWebOrdner([Directory? webOrdner]) async {
    final web = webOrdner ?? await findePlanWebOrdner();
    return PlanQuellen([
      for (final datei in dateien) _lesen(p.join(web.path, datei)),
    ]);
  }

  static String _lesen(String pfad) {
    try {
      return File(pfad).readAsStringSync();
    } on FileSystemException catch (e) {
      throw PlanPruefkernFehler(
        'Die Datei des Prüfkerns lässt sich nicht lesen: $pfad (${e.message}).',
      );
    }
  }
}
