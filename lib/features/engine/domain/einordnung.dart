/// Ordnet eine Aufgabe in Moodle für den Austausch ihrer Engine ein (ADR 0031).
library;

import '../../../core/engine/engine_liste.dart';
import '../../../core/engine/engine_stand.dart';

/// Die Gruppe einer Aufgabe im Bericht.
enum Gruppe {
  /// Der Austausch ist möglich.
  aktualisierbar,

  /// Nach dem Schreiben; die Einordnung selbst vergibt sie nicht.
  aktualisiert,
  schonAktuell,
  brauchtKi,
  wartetAbgaben,
  nichtMoeglich,
}

/// Die Gruppe und warum. Die Gründe sind Sätze des Plugins, Inhalt aus Moodle
/// steht darin nur als Zitat; bei [Gruppe.aktualisierbar] und [Gruppe.schonAktuell]
/// ohne Gründe.
final class Einordnung {
  final Gruppe gruppe;
  final List<String> gruende;

  const Einordnung(this.gruppe, [this.gruende = const []]);

  @override
  String toString() => 'Einordnung(${gruppe.name}, $gruende)';
}

/// Die Gruppe einer Aufgabe mit dem gelesenen [stand]; die erste zutreffende
/// Lage gilt, in der Reihenfolge der Fälle hier.
///
/// [stand] ist `null`, wenn die Zahlen nicht lesbar sind. [grund] sagt, warum
/// die Aufgabe nicht lesbar oder ihre Stelle nicht sicher erkannt ist; er kommt
/// von außen, weil ihn erst das Lesen und der Austausch kennen. [trockenlauf]
/// (leer = bestanden) wird nur gerufen, wenn es auf ihn ankommt. [trotzAbgaben]
/// ist die Anordnung der Lehrkraft, ein Element trotz vorhandener Abgaben zu
/// tauschen. [beschaedigt] heißt, dass der Code der Aufgabe in Moodle nicht mehr
/// startet: Dann hilft der Austausch auch bei der neuesten Engine.
Einordnung ordneEin({
  required EngineStand? stand,
  required List<String> Function() trockenlauf,
  String? grund,
  bool frageOhneSachnummer = false,
  bool elementMitAbgabe = false,
  bool trotzAbgaben = false,
  bool beschaedigt = false,
  List<EngineEintrag> liste = engineListe,
}) {
  final aktuell = liste.last.nummer;
  if (stand != null && stand.engine > aktuell) {
    return const Einordnung(Gruppe.nichtMoeglich, [
      'Die Aufgabe hat eine neuere Engine als dieses Plugin. Zuerst das Plugin '
          'aktualisieren.',
    ]);
  }
  if (stand != null && stand.engine == aktuell && !beschaedigt) {
    return const Einordnung(Gruppe.schonAktuell);
  }
  if (stand == null || grund != null) {
    return Einordnung(Gruppe.brauchtKi, [
      grund ?? 'Die Nummer der Engine der Aufgabe ist nicht lesbar.',
    ]);
  }
  if (liste.any(
    (e) => e.nummer > stand.engine && e.aufgabendatenUnvertraeglich,
  )) {
    return const Einordnung(Gruppe.brauchtKi, [
      'Die Angaben dieser Aufgabe passen nicht mehr zur neuen Engine. Sie muss '
          'umgeschrieben werden.',
    ]);
  }
  final gruende = trockenlauf();
  if (gruende.isNotEmpty) return Einordnung(Gruppe.brauchtKi, gruende);
  if (frageOhneSachnummer) {
    return const Einordnung(Gruppe.nichtMoeglich, [
      'Die Frage hat keine Sachnummer. Die Lehrkraft vergibt sie in Moodle.',
    ]);
  }
  if (elementMitAbgabe &&
      !trotzAbgaben &&
      !oeffnetLoesungenAus(stand.abgabenAb, liste: liste)) {
    return const Einordnung(Gruppe.wartetAbgaben, [warnungAbgaben]);
  }
  return const Einordnung(Gruppe.aktualisierbar);
}
