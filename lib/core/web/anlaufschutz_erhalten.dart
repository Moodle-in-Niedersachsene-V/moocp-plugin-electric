/// [entwurf] der KI mit dem `anlaufschutz` aus [bisher], wo er ihn nicht nennt:
/// Kein Editor zeigt das Feld, und die Entscheidung der Lehrkraft ginge sonst
/// unbemerkt verloren. [liste] und [kennung] sind die Felder, in denen die
/// Ausgänge oder Betriebsmittel stehen und an denen sie zu erkennen sind.
Map<String, Object?> mitAnlaufschutz(
  Map<String, Object?> entwurf,
  Map<String, Object?> bisher, {
  required String liste,
  required String kennung,
}) {
  final alt = {
    if (bisher[liste] case final List<Object?> eintraege)
      for (final e in eintraege)
        if (e is Map) e[kennung]: ?e['anlaufschutz'],
  };
  final neu = entwurf[liste];
  if (alt.isEmpty || neu is! List) return entwurf;
  return {
    ...entwurf,
    liste: [
      for (final e in neu)
        e is Map ? {'anlaufschutz': ?alt[e[kennung]], ...e} : e,
    ],
  };
}
