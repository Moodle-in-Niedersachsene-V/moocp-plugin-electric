import 'dart:convert';

import 'logikaufgabe.dart';
import 'schaltung.dart';
import 'zeitablauf.dart';

/// Wie weit eine Änderung an einer Logikaufgabe reicht, gemessen am Ausgangsstand
/// (so, wie die Logikaufgabe in Moodle steht). Je höher die Stufe, desto mehr
/// muss die KI neu durchsehen; siehe [ordneAenderungEin].
sealed class Aenderung {
  const Aenderung({
    this.anforderungenGeaendert = false,
    this.gegenprobenGeaendert = false,
  });

  /// Anforderungen sind anders als im Ausgangsstand (die KI kann sie im Editor
  /// mitgeben).
  final bool anforderungenGeaendert;

  /// Gegenproben sind anders; sie müssen dann gegen die Anforderungen neu
  /// bewertet werden.
  final bool gegenprobenGeaendert;
}

/// Höchstens Titel, Aufgabentext, Texte der Ein- und Ausgänge, Anzeige-Schalter
/// und Lage der Bausteine haben sich geändert: Die Anforderungen gelten
/// unverändert weiter.
final class NurForm extends Aenderung {
  const NurForm();
}

/// Musterlösung oder Ausgangsstellung (ohne Lage der Bausteine), die Sperre der
/// Ausgangsstellung, die Freigabe der Zeitbausteine, Anlaufschutz, Anforderungen oder Gegenproben haben sich
/// geändert; Ein- und Ausgänge sind
/// gleich. Die Prüfung gegen die Anforderungen entscheidet, ob es passt.
final class SchaltungGeaendert extends Aenderung {
  const SchaltungGeaendert({
    this.musterloesungGeaendert = false,
    super.anforderungenGeaendert,
    super.gegenprobenGeaendert,
  });

  /// Die Musterlösung ist (ohne Lage der Bausteine) anders gebaut: Ob sie sich
  /// auch anders verhält, entscheidet der Vergleich im Prüfkern. Nur
  /// Ausgangsstellung, Anlaufschutz, Anforderungen oder Gegenproben geändert:
  /// `false`.
  final bool musterloesungGeaendert;
}

/// Nummer, Name oder Schaltverhalten eines Ein- oder Ausgangs hat sich
/// geändert, oder einer ist weggefallen oder neu. [betroffeneAnforderungen]
/// sprechen einen geänderten oder weggefallenen Ein- oder Ausgang an (über
/// `ausdruck` oder den Zeitablauf, mit altem Namen oder alter Id); sie sind neu
/// durchzusehen. Lässt sich das nicht sicher bestimmen, sind es alle.
final class EinUndAusgaengeGeaendert extends Aenderung {
  const EinUndAusgaengeGeaendert(
    this.betroffeneAnforderungen, {
    super.anforderungenGeaendert,
    super.gegenprobenGeaendert,
  });

  final List<Anforderung> betroffeneAnforderungen;
}

/// Ordnet die Änderung von [alt] (Ausgangsstand) zu [neu] (fertiger Stand) ein.
Aenderung ordneAenderungEin(Logikaufgabe alt, Logikaufgabe neu) {
  final anforderungen =
      _kennzeichen(alt.anforderungen.map((a) => a.alsJson())) !=
      _kennzeichen(neu.anforderungen.map((a) => a.alsJson()));
  final gegenproben =
      _kennzeichen(alt.gegenproben.map((g) => g.alsJson())) !=
      _kennzeichen(neu.gegenproben.map((g) => g.alsJson()));

  final geaendert = geaenderteEinUndAusgaenge(
    alt.eingaenge,
    alt.ausgaenge,
    neu.eingaenge,
    neu.ausgaenge,
  );
  if (geaendert != null) {
    return EinUndAusgaengeGeaendert(
      _betroffene(alt, geaendert),
      anforderungenGeaendert: anforderungen,
      gegenprobenGeaendert: gegenproben,
    );
  }
  final musterloesung =
      _ohneLage(alt.musterloesung) != _ohneLage(neu.musterloesung);
  final schaltung =
      musterloesung ||
      _ohneLage(alt.ausgangsstellung) != _ohneLage(neu.ausgangsstellung) ||
      alt.vorgabeGesperrt != neu.vorgabeGesperrt ||
      alt.zeitbausteine != neu.zeitbausteine ||
      !_gleicherAnlaufschutz(alt, neu);
  if (schaltung || anforderungen || gegenproben) {
    return SchaltungGeaendert(
      musterloesungGeaendert: musterloesung,
      anforderungenGeaendert: anforderungen,
      gegenprobenGeaendert: gegenproben,
    );
  }
  return const NurForm();
}

/// Die Ein- und Ausgänge von alt (Ausgangsstand), die weggefallen sind oder sich in
/// Name oder Schaltverhalten (Art) geändert haben, als Namen und Ids, unter
/// denen Anforderungen sie ansprechen können; `null`, wenn die Ein- und Ausgänge
/// gleich sind (neue Ein- oder Ausgänge zählen als Änderung, ohne Namen). Auch
/// der Editor nimmt es für Stände ohne Ausgangsstand (dann mit Listen, die er
/// aus einem Entwurf liest, der noch keine Logikaufgabe sein muss).
Set<String>? geaenderteEinUndAusgaenge(
  List<Eingang> altEingaenge,
  List<Ausgang> altAusgaenge,
  List<Eingang> neuEingaenge,
  List<Ausgang> neuAusgaenge,
) {
  final namen = <String>{};
  var geaendert = false;

  void vergleiche<T>(
    List<T> vorher,
    List<T> nachher,
    String Function(T) id,
    String? Function(T) name,
    String Function(T) verhalten,
  ) {
    final neuNachId = {for (final e in nachher) id(e): e};
    for (final e in vorher) {
      final gleichnamig = neuNachId[id(e)];
      if (gleichnamig != null &&
          (name(gleichnamig) ?? '') == (name(e) ?? '') &&
          verhalten(gleichnamig) == verhalten(e)) {
        continue;
      }
      geaendert = true;
      namen.add(id(e));
      final n = name(e);
      if (n != null && n.isNotEmpty) namen.add(n);
    }
    if (nachher.length != vorher.length) geaendert = true;
  }

  vergleiche<Eingang>(
    altEingaenge,
    neuEingaenge,
    (e) => e.id,
    (e) => e.name,
    (e) => e.art,
  );
  vergleiche<Ausgang>(
    altAusgaenge,
    neuAusgaenge,
    (a) => a.id,
    (a) => a.name,
    (_) => '',
  );
  return geaendert ? namen : null;
}

/// Zeichen, die in einem Namen im Ausdruck stehen können. Ein Name mit anderen
/// Zeichen (Leerzeichen, Klammern) lässt sich im Ausdruck nicht sicher finden.
final _wort = RegExp(r'[\p{L}\p{N}_]+', unicode: true);
final _nurWort = RegExp(r'^[\p{L}\p{N}_]+$', unicode: true);

List<Anforderung> _betroffene(Logikaufgabe alt, Set<String> namen) {
  if (!namen.every(_nurWort.hasMatch)) return alt.anforderungen;
  return [
    for (final a in alt.anforderungen)
      if ([
        a.ausdruck,
        ...zeitablaufNennungen(a.zeitablauf),
      ].any((t) => _wort.allMatches(t).any((m) => namen.contains(m[0]))))
        a,
  ];
}

/// Anlaufschutz je Ausgang: Er ändert die Prüfung, nicht die Form.
bool _gleicherAnlaufschutz(Logikaufgabe alt, Logikaufgabe neu) {
  final vorher = {for (final a in alt.ausgaenge) a.id: a.anlaufschutz};
  return neu.ausgaenge.every((a) => vorher[a.id] == a.anlaufschutz);
}

/// Die Schaltung ohne Lage der Bausteine, unabhängig von der Reihenfolge, als
/// Text zum Vergleichen; eine fehlende Schaltung ist `null`.
String? _ohneLage(Schaltung? s) {
  if (s == null) return null;
  final bloecke = [for (final b in s.bloecke) _ohneLageUndLeerePins(b)];
  return _kennzeichen(bloecke) + (s.beschreibung ?? '');
}

/// Der Baustein ohne Lage und ohne unbeschaltete Pins am Ende von `ein`: Der
/// Editor füllt `ein` bis zur Pinzahl des Bausteintyps auf.
Map<String, Object?> _ohneLageUndLeerePins(Baustein b) {
  final json = b.alsJson()
    ..remove('x')
    ..remove('y');
  final ein = b.ein;
  if (ein != null) {
    var ende = ein.length;
    while (ende > 0 && ein[ende - 1] == null) {
      ende--;
    }
    json['ein'] = ein.sublist(0, ende);
  }
  return json;
}

/// Eine Liste von JSON-Objekten als Text, unabhängig von der Reihenfolge.
String _kennzeichen(Iterable<Map<String, Object?>> objekte) =>
    (objekte.map(jsonEncode).toList()..sort()).join('\n');
