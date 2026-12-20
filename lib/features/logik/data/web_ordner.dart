import 'dart:io';

import '../../../core/web/web_ordner.dart' as web;
import '../domain/pruefkern.dart';

/// Eine Datei des Prüfkerns der Logikaufgabe, an der [findeWebOrdner] einen
/// brauchbaren `web/`-Ordner erkennt.
const _kennDatei = 'logik/kern/logo-sim.js';

/// Findet den Ordner `web/` neben dem Programm ([web.findeWebOrdner]) und
/// erkennt ihn am Prüfkern der Logikaufgabe.
///
/// Wirft [PruefkernFehler] mit allen geprüften Orten, wenn es keinen gibt.
Future<Directory> findeWebOrdner({
  String? programm,
  Future<Uri?> Function()? paketAdresse,
}) async {
  try {
    return await web.findeWebOrdner(
      kennDatei: _kennDatei,
      programm: programm,
      paketAdresse: paketAdresse,
    );
  } on web.WebOrdnerFehler catch (e) {
    throw PruefkernFehler(e.meldung);
  }
}
