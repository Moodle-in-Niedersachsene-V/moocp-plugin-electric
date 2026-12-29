/// Die Form einer Anforderung der Art `zeitablauf` beider Aufgabenarten.
///
/// Geprüft wird, was zum Lesen gehört: Felder, ihre Art, Zeiten im Raster und
/// Zeitpunkte. Ob Namen und Ausdrücke zur Aufgabe passen, sagt der Kern
/// (`web/gemeinsam/kern/zeitablauf.js`).
library;

import 'dart:math' as math;

import '../../../core/json/json_lesen.dart';
import 'zeitbaustein.dart';

/// `art` der Anforderung mit beschriebenem Ablauf.
const artZeitablauf = 'zeitablauf';

/// Die Felder, die nur diese Art hat.
const zeitablaufFelder = {'beginn', 'ein', 'ablauf', 'erwartet'};

/// Prüft die Form der Anforderung [j] mit der Kennung [id] und gibt ihre
/// Felder aus [zeitablaufFelder] unverändert zurück. Wirft [FormatFehler] mit
/// Stellenangabe.
Map<String, Object?> liesZeitablauf(JsonObjekt j, String id) {
  Never fehler(String stelle, String was) =>
      throw FormatFehler('Anforderung $id: $stelle $was');

  void zeitpunkt(JsonObjekt o, String schluessel, String stelle) {
    final text = o.textOderNull(schluessel);
    if (text != null && !istKalenderZeitpunkt(text)) {
      fehler(
        stelle,
        'muss ein Zeitpunkt JJJJ-MM-TTTHH:MM:SS von 2000 bis 2099 sein.',
      );
    }
  }

  num sekunden(JsonObjekt o, String schluessel, String stelle) {
    final wert = o.zahlOderNull(schluessel) ?? fehler(stelle, 'fehlt.');
    // Die Rechenungenauigkeit wächst mit dem Wert, deshalb auch die Toleranz.
    // Dieselbe Regel steht in JavaScript. `round` wirft bei unendlich, deshalb
    // zuerst `isFinite` und dann `roundToDouble`.
    final raster = wert.toDouble() * 1000 / zeitRasterMs;
    if (wert < 0 ||
        !raster.isFinite ||
        (raster - raster.roundToDouble()).abs() >
            math.max(1e-6, raster * 1e-15)) {
      fehler(stelle, 'muss eine Zahl von Sekunden ab 0 im Raster 10 ms sein.');
    }
    return wert;
  }

  zeitpunkt(j, 'beginn', 'beginn');
  j.texte('ein');
  var i = 0;
  j.objekte('ablauf', (schritt) {
    final stelle = 'ablauf[${i++}]';
    sekunden(schritt, 'bei', '$stelle.bei');
    schritt.texte('ein');
    schritt.texte('aus');
    zeitpunkt(schritt, 'uhr', '$stelle.uhr');
  });
  var k = 0;
  final erwartet = j.objekte('erwartet', (e) {
    final stelle = 'erwartet[${k++}]';
    final von = sekunden(e, 'von', '$stelle.von');
    final bis = sekunden(e, 'bis', '$stelle.bis');
    // Verglichen wird im Raster: Sonst wäre ein leeres Fenster stets erfüllt.
    double imRaster(num s) => (s * 1000 / zeitRasterMs).roundToDouble();
    if (imRaster(bis) <= imRaster(von)) {
      fehler('$stelle.bis', 'muss größer als von sein.');
    }
    e.text('gilt');
    e.wahrheitswertOderNull('einmal');
  });
  if (erwartet.isEmpty) fehler('erwartet', 'fehlt.');

  return Map.unmodifiable({
    for (final e in j.ohne(const {}).entries)
      if (zeitablaufFelder.contains(e.key)) e.key: e.value,
  });
}

/// Die Texte eines gelesenen Ablaufs, die Ein- und Ausgänge oder
/// Betriebsmittel nennen.
Iterable<String> zeitablaufNennungen(Map<String, Object?> felder) sync* {
  Iterable<String> texte(Object? wert) =>
      wert is List ? wert.whereType<String>() : const [];
  yield* texte(felder['ein']);
  if (felder['ablauf'] case final List ablauf) {
    for (final s in ablauf.whereType<Map>()) {
      yield* texte(s['ein']);
      yield* texte(s['aus']);
    }
  }
  if (felder['erwartet'] case final List erwartet) {
    for (final e in erwartet.whereType<Map>()) {
      if (e['gilt'] case final String gilt) yield gilt;
    }
  }
}
