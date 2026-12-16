import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';

import 'kern_zugriff.dart';
import 'maxima.dart';

/// Die Aufgabe als Maxima-Ausdruck für `lk_bewerte`.
String aufgabeMaxima(MaximaUebersetzung uebersetzung, Map<String, Object?> a) =>
    uebersetzung.aufgabeZuMaxima(
      Logikaufgabe.ausJson(JsonObjekt.von(a, 'Aufgabe')),
    );

/// Berichte zu [schaltungen], bewertet im Maxima-Kern (ein Lauf für alle
/// gültigen) und aufbereitet vom JS-Kern (`berichtAus`, mit der Korrektur, die
/// seine Suche findet; Maxima sucht nicht). Die Aufgabe muss
/// vorher mit [KernZugriff.ladeAufgabe] unter [schluessel] geladen sein.
Future<List<Map<String, Object?>>> maximaBerichte(
  KernZugriff kern,
  MaximaUebersetzung uebersetzung,
  String schluessel,
  Map<String, Object?> aufgabe,
  List<Map<String, Object?>> schaltungen,
) async {
  final netze = [for (final s in schaltungen) kern.uebersetze(schluessel, s)];
  final gueltig = [
    for (final (i, n) in netze.indexed)
      if (n.fehler.isEmpty) i,
  ];
  final ergebnisse = gueltig.isEmpty
      ? const <({Object? ergebnis, int ms})>[]
      : await maximaErgebnisse(aufgabeMaxima(uebersetzung, aufgabe), [
          for (final i in gueltig)
            (
              name: 'Schaltung $i',
              antwort: kern.antwort(netze[i].netz),
              grenze: null,
            ),
        ]);
  final nachIndex = {for (final (k, i) in gueltig.indexed) i: ergebnisse[k]};
  return [
    for (final (i, n) in netze.indexed)
      kern.berichtAus(
        schluessel,
        n.netz,
        nachIndex[i]?.ergebnis,
        nachIndex[i]?.ms ?? 0,
        hinweis: nachIndex[i] == null
            ? null
            : kern.suche(schluessel, kern.antwort(n.netz)),
      ),
  ];
}
