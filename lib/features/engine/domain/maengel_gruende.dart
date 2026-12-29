/// Die Gründe eines Trockenlaufs, an dem die Aufgabenprüfung scheitert.
library;

import '../../../core/text/zitat.dart';

/// Sagt der Lehrkraft, was die [maengel] der Aufgabenprüfung für sie heißen.
/// Die Meldungen selbst sind an die KI gerichtet, die die Aufgabe erstellt;
/// wenn sich aus den nachgerechneten Punkten sagen lässt, was nicht mehr
/// stimmt, stehen stattdessen diese Sätze da.
///
/// [muster] und [gegenproben] sind die nachgerechneten Punkte, `null`, wenn
/// sich die Lösung nicht bewerten lässt; [muster] ist als Ganzes `null`, wenn
/// nicht nachgerechnet wurde. Die Namen und [maengel] können Inhalt aus Moodle
/// enthalten und stehen als [zitat] da.
List<String> maengelGruende(
  List<String> maengel, {
  ({int? punkte, int hoechst})? muster,
  List<({String name, int? punkte, int soll})> gegenproben = const [],
}) {
  if (maengel.isEmpty) return const [];
  final gruende = [
    if (muster != null && muster.punkte == null)
      'Die Musterlösung lässt sich mit der neuen Engine nicht mehr bewerten.'
    else if (muster != null && muster.punkte != muster.hoechst)
      'Die Musterlösung bekommt mit der neuen Engine nicht die volle '
          'Punktzahl (${muster.punkte} von ${muster.hoechst} Punkten).',
    for (final g in gegenproben)
      if (g.punkte == null)
        'Die Gegenprobe ${zitat(g.name)} lässt sich mit der neuen Engine nicht mehr '
            'bewerten.'
      else if (g.punkte != g.soll)
        'Die Gegenprobe ${zitat(g.name)} bekommt jetzt ${g.punkte} Punkte, '
            'festgelegt sind ${g.soll}.',
  ];
  if (gruende.isNotEmpty) return gruende;
  return [
    for (final m in maengel)
      'Die Aufgabe besteht die Prüfung nicht: ${zitat(m, hoechstens: 400)}',
  ];
}
