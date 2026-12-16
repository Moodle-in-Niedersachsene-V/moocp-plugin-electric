import 'json_lesen.dart';
import 'schaltung.dart';

/// Wie eine [Probeloesung] entstanden ist.
enum Probeart {
  /// Die Musterlösung ohne einen Ausgang und ohne die Bausteine, die nur zu
  /// ihm führen.
  teilloesung,

  /// Die Musterlösung mit einer Ein-Schritt-Änderung.
  einzelfehler,
}

/// Eine Schaltung, die zeigt, wie das Bewertungsschema eine unfertige Lösung
/// bewertet („Bewertung prüfen“). Das Plugin erzeugt sie aus der Musterlösung
/// und den Anforderungen, nie die KI.
class Probeloesung {
  final Probeart art;

  /// Die Auswahlregel (1 bis 5), nach der sie gewählt wurde.
  final int regel;

  /// In der Sprache der Lehrkraft, etwa „Q2 Mühle fehlt, nur der Rest ist
  /// gebaut“ oder „Am Eingang R von B002 fehlt eine Negation.“
  final String beschreibung;

  /// Die geänderte Musterlösung mit den Positionen der Musterlösung.
  final Schaltung schaltung;

  /// Punkte der Probelösung, bewertet wie eine Abgabe (nach Verhalten, ohne Gutschrift für die Korrektur).
  final int punkte;
  final int hoechstpunkte;

  /// Die Anforderungen mit Punkten, die angerechnet werden (das
  /// Bewertungsbild), in der Reihenfolge der Aufgabe.
  final List<String> angerechnet;

  const Probeloesung({
    required this.art,
    required this.regel,
    required this.beschreibung,
    required this.schaltung,
    required this.punkte,
    required this.hoechstpunkte,
    required this.angerechnet,
  });

  factory Probeloesung.ausJson(JsonObjekt j) => Probeloesung(
    art: switch (j.text('art')) {
      'teilloesung' => Probeart.teilloesung,
      'einzelfehler' => Probeart.einzelfehler,
      final a => throw LogikFormatFehler('Unbekannte Art der Probelösung: $a'),
    },
    regel: j.ganzzahl('regel'),
    beschreibung: j.text('beschreibung'),
    schaltung:
        j.objektOderNull('schaltung', Schaltung.ausJson) ??
        (throw const LogikFormatFehler('Die Probelösung hat keine Schaltung.')),
    punkte: j.ganzzahl('punkte'),
    hoechstpunkte: j.ganzzahl('hoechstpunkte'),
    angerechnet: j.texte('angerechnet'),
  );
}
