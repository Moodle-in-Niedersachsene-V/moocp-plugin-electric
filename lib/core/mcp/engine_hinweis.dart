/// Was die Werkzeuge beim Lesen einer Aufgabe zu ihrer Engine sagen, gleich für
/// beide Aufgabenarten (ADR 0031).
library;

import '../engine/engine_liste.dart';
import '../engine/engine_stand.dart';
import '../json/json_lesen.dart';

/// Der Hinweis zur Engine einer gelesenen Aufgabe; [lesen] liest ihre Zahlen,
/// [neu] ist der Text eines Eintrags für die Aufgabenart. `null`, wenn es nichts
/// zu sagen gibt: Die Engine ist aktuell, die übersprungenen bringen dieser
/// Aufgabenart nichts, oder die Zahlen sind nicht lesbar (das Lesen der Aufgabe
/// scheitert daran nie).
String? engineHinweis(
  EngineStand Function() lesen, {
  required String? Function(EngineEintrag eintrag) neu,
  List<EngineEintrag> liste = engineListe,
}) {
  final EngineStand stand;
  try {
    stand = lesen();
  } on FormatFehler {
    return null;
  }
  if (stand.engine > liste.last.nummer) {
    return 'Achtung: Diese Aufgabe hat eine neuere Engine als dieses Plugin. '
        'Rate der Lehrkraft, zuerst das Plugin zu aktualisieren, bevor jemand '
        'die Aufgabe ändert.';
  }
  final texte = [
    for (final e in liste)
      if (e.nummer > stand.engine) ?neu(e),
  ];
  if (texte.isEmpty) return null;
  final alt = stand.engine == 0 ? 'ohne Nummer' : 'Engine ${stand.engine}';
  return 'Diese Aufgabe hat eine ältere Engine ($alt) als dieses Plugin. Neu '
      'seither: ${texte.join(' ')}\n'
      'Du kannst der Lehrkraft anbieten, den ganzen Kurs zu prüfen '
      '(elektro_engine_pruefen); warte dafür auf ihr Ja.';
}
