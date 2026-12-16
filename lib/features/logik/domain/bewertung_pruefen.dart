import 'json_lesen.dart';
import 'logikaufgabe.dart';

/// Eine Lösung, die die Lehrkraft im Modus „Bewertung prüfen“ beurteilt hat:
/// eine Probelösung des Plugins oder eine eigene Lösung.
class BeurteilteLoesung {
  /// Von der Lehrkraft hinzugefügt (sonst eine Probelösung des Plugins).
  final bool eigene;

  /// In der Sprache der Lehrkraft, etwa „Q2 Mühle ist nicht angeschlossen“.
  final String beschreibung;

  /// Die Punkte, die die Bewertung der Lösung gibt, und das Maximum.
  final int punkte;
  final int hoechstpunkte;

  /// Die Punkte, die die Lehrkraft für richtig hält (Soll); gleich [punkte],
  /// wenn sie „Punkte passen“ gewählt hat.
  final int soll;

  /// Warum die Lehrkraft andere Punkte will; leer, wenn sie nichts sagte.
  final String grund;

  /// Die Ids der Anforderungen mit Punkten, die angerechnet wurden.
  final List<String> angerechnet;

  /// Der Text der Korrektur („Nur ein Fehler“), wenn die Lösung genau einen
  /// Fehler hat; sonst `null`.
  final String? korrektur;

  const BeurteilteLoesung({
    required this.eigene,
    required this.beschreibung,
    required this.punkte,
    required this.hoechstpunkte,
    required this.soll,
    required this.grund,
    required this.angerechnet,
    this.korrektur,
  });

  /// Die Lehrkraft will andere Punkte, als die Bewertung gibt.
  bool get weicht => punkte != soll;

  factory BeurteilteLoesung.ausJson(JsonObjekt j) => BeurteilteLoesung(
    eigene: switch (j.text('art')) {
      'probe' => false,
      'eigen' => true,
      final a => throw LogikFormatFehler('Unbekannte Art der Lösung: $a'),
    },
    beschreibung: j.text('beschreibung'),
    punkte: j.ganzzahl('punkte'),
    hoechstpunkte: j.ganzzahl('hoechstpunkte'),
    soll: j.ganzzahl('soll'),
    grund: j.textOderNull('grund') ?? '',
    angerechnet: j.texte('angerechnet'),
    korrektur: j.textOderNull('korrektur'),
  );
}

/// Was der Modus „Bewertung prüfen“ nach „Fertig“ liefert: [aufgabe] ist die
/// Logikaufgabe mit allen Urteilen als Gegenproben mit Soll-Punkten, dazu je
/// Lösung, was die KI zum Besprechen braucht.
class BewertungPruefenErgebnis {
  final Logikaufgabe aufgabe;

  /// Dieselbe Logikaufgabe als JSON, so wie die Seite sie gesendet hat (mit den
  /// Feldern, die das Plugin nicht kennt).
  final Map<String, Object?> aufgabeJson;
  final List<BeurteilteLoesung> loesungen;

  const BewertungPruefenErgebnis(
    this.aufgabe,
    this.aufgabeJson,
    this.loesungen,
  );

  /// Die Lösungen, deren Soll von den Punkten der Bewertung abweicht.
  List<BeurteilteLoesung> get abweichungen => [
    for (final l in loesungen)
      if (l.weicht) l,
  ];

  /// Liest den Stand, den die Seite mit „Fertig“ sendet:
  /// `{aufgabe, loesungen: [{art, beschreibung, punkte, hoechstpunkte, soll,
  /// grund, angerechnet, korrektur?}]}`. Wirft [LogikFormatFehler].
  factory BewertungPruefenErgebnis.ausJson(Object? stand) {
    final j = JsonObjekt.von(stand, 'Ergebnis');
    final aufgabe = j.objektOderNull('aufgabe', Logikaufgabe.ausJson);
    if (aufgabe == null) {
      throw const LogikFormatFehler('Ergebnis.aufgabe fehlt.');
    }
    return BewertungPruefenErgebnis(
      aufgabe,
      ((stand! as Map)['aufgabe'] as Map).cast<String, Object?>(),
      j.objekte('loesungen', BeurteilteLoesung.ausJson),
    );
  }
}
