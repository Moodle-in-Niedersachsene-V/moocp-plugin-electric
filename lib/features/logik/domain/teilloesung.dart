import 'json_lesen.dart';
import 'schaltung.dart';

/// Die Musterlösung ohne einen Ausgang und ohne die Bausteine, die nur zu ihm
/// führen, bewertet wie eine Abgabe. Die Schema-Prüfung nennt ihre Punkte als
/// Tatsache: Bekommt sie Punkte für Anforderungen des fehlenden Ausgangs, fehlt
/// diesen eine Voraussetzung.
class Teilloesung {
  /// Die Id des fehlenden Ausgangs, etwa `Q1`.
  final String ausgang;

  /// In der Sprache der Lehrkraft, etwa „Q1 Förderband fehlt, nur der Rest ist
  /// gebaut“ oder „Q2 Mühle ist nicht angeschlossen“.
  final String beschreibung;

  /// Die Musterlösung ohne den Ausgang, mit deren Positionen.
  final Schaltung schaltung;

  final int punkte;
  final int hoechstpunkte;

  /// Die Ids der angerechneten Anforderungen mit Punkten, in der Reihenfolge
  /// der Aufgabe.
  final List<String> angerechnet;

  const Teilloesung({
    required this.ausgang,
    required this.beschreibung,
    required this.schaltung,
    required this.punkte,
    required this.hoechstpunkte,
    required this.angerechnet,
  });

  factory Teilloesung.ausJson(JsonObjekt j) => Teilloesung(
    ausgang: j.text('ausgang'),
    beschreibung: j.text('beschreibung'),
    schaltung:
        j.objektOderNull('schaltung', Schaltung.ausJson) ??
        (throw const LogikFormatFehler('Die Teillösung hat keine Schaltung.')),
    punkte: j.ganzzahl('punkte'),
    hoechstpunkte: j.ganzzahl('hoechstpunkte'),
    angerechnet: j.texte('angerechnet'),
  );
}
