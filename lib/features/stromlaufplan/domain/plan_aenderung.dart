import 'dart:convert';

import '../../../core/json/json_lesen.dart';
import '../../logik/domain/zeitablauf.dart';
import 'plan_pruefkern.dart';
import 'stromlaufplan.dart';
import 'stromlaufplanaufgabe.dart';

/// Wie weit eine Änderung an einer Stromlaufplanaufgabe reicht, gemessen am
/// Ausgangsstand (so, wie die Aufgabe in Moodle steht). Je höher die Stufe,
/// desto mehr muss die KI neu durchsehen; siehe [ordnePlanAenderungEin].
sealed class PlanAenderung {
  const PlanAenderung({
    this.anforderungenGeaendert = false,
    this.gegenprobenGeaendert = false,
  });

  /// Anforderungen sind anders als im Ausgangsstand.
  final bool anforderungenGeaendert;

  /// Gegenproben sind anders; sie müssen dann gegen die Anforderungen neu
  /// bewertet werden.
  final bool gegenprobenGeaendert;
}

/// Höchstens Titel, Aufgabentext, Texte der Betriebsmittel, Anzeige-Schalter,
/// freie Texte und Versatz der Beschriftungen haben sich geändert: Kein
/// Fingerabdruck von Ausgangsstellung und Musterlösung ändert sich, also gibt
/// es für keinen Plan andere Punkte.
final class PlanNurForm extends PlanAenderung {
  const PlanNurForm();
}

/// Ausgangsstellung oder Musterlösung (ihr Fingerabdruck, also auch die
/// Lage der Bauteile, soweit die Strompfade sie lesen), Anforderungen,
/// Gegenproben, Beschriftungsstufen, die Sperre der Vorgabe, die Freigabe der
/// Zeitbausteine, Anlaufschutz oder ein Feld, das dieses Plugin nicht kennt, haben sich geändert; die
/// Betriebsmittel sind gleich. Im Zweifel gehört eine Änderung hierher, nie zu
/// [PlanNurForm].
final class PlanSchaltungGeaendert extends PlanAenderung {
  const PlanSchaltungGeaendert({
    this.musterloesungGeaendert = false,
    super.anforderungenGeaendert,
    super.gegenprobenGeaendert,
  });

  /// Die Musterlösung hat einen anderen Fingerabdruck: Ob sie sich auch anders
  /// verhält, entscheidet `PlanPruefkern.vergleiche`. Sonst `false`.
  final bool musterloesungGeaendert;
}

/// Kennzeichen, Art oder Sollzeit eines Betriebsmittels hat sich geändert, oder
/// eines ist weggefallen oder neu. [betroffeneAnforderungen] sprechen ein
/// geändertes oder weggefallenes Betriebsmittel an (über `ausdruck` oder den
/// Zeitablauf, mit dem alten Kennzeichen); sie sind neu durchzusehen. Lässt sich das nicht sicher
/// bestimmen, sind es alle.
final class PlanBetriebsmittelGeaendert extends PlanAenderung {
  const PlanBetriebsmittelGeaendert(
    this.betroffeneAnforderungen, {
    super.anforderungenGeaendert,
    super.gegenprobenGeaendert,
  });

  final List<PlanAnforderung> betroffeneAnforderungen;
}

/// Ordnet die Änderung von [alt] (Ausgangsstand) zu [neu] (fertiger Stand)
/// ein. Ob sich ein Plan geändert hat, sagt allein der Fingerabdruck des Kerns
/// (`PlanPruefkern.fingerabdruck`): alles, was die Bewertung liest, ändert ihn,
/// und nur, was sie nie liest (freier Text, Versatz einer Beschriftung), lässt
/// ihn gleich. Ein Plan, den der Kern nicht lesen kann, gilt als geändert.
PlanAenderung ordnePlanAenderungEin(
  StromlaufplanPruefkern kern,
  Stromlaufplanaufgabe alt,
  Stromlaufplanaufgabe neu,
) {
  final anforderungen =
      _menge(alt.anforderungen.map((a) => a.alsJson())) !=
      _menge(neu.anforderungen.map((a) => a.alsJson()));
  final gegenproben =
      _menge(alt.gegenproben.map((g) => g.alsJson())) !=
      _menge(neu.gegenproben.map((g) => g.alsJson()));

  final geaendert = _geaenderteBetriebsmittel(
    alt.betriebsmittel,
    neu.betriebsmittel,
  );
  if (geaendert != null) {
    return PlanBetriebsmittelGeaendert(
      _betroffene(alt, geaendert),
      anforderungenGeaendert: anforderungen,
      gegenprobenGeaendert: gegenproben,
    );
  }
  final musterloesung = !_gleicherFingerabdruck(
    kern,
    alt.musterloesung,
    neu.musterloesung,
  );
  final schaltung =
      musterloesung ||
      !_gleicherFingerabdruck(
        kern,
        alt.ausgangsstellung,
        neu.ausgangsstellung,
      ) ||
      _kanonisch(alt.beschriftung.alsJson()) !=
          _kanonisch(neu.beschriftung.alsJson()) ||
      alt.vorgabeGesperrt != neu.vorgabeGesperrt ||
      alt.zeitbausteine != neu.zeitbausteine ||
      !_gleicherAnlaufschutz(alt, neu) ||
      _kanonisch(alt.anzeige.weitere) != _kanonisch(neu.anzeige.weitere) ||
      _kanonisch(alt.weitere) != _kanonisch(neu.weitere);
  if (schaltung || anforderungen || gegenproben) {
    return PlanSchaltungGeaendert(
      musterloesungGeaendert: musterloesung,
      anforderungenGeaendert: anforderungen,
      gegenprobenGeaendert: gegenproben,
    );
  }
  return const PlanNurForm();
}

/// Ob zwei Pläne (oder zwei fehlende) denselben Fingerabdruck haben.
bool _gleicherFingerabdruck(
  StromlaufplanPruefkern kern,
  Stromlaufplan? alt,
  Stromlaufplan? neu,
) {
  if (alt == null || neu == null) return alt == null && neu == null;
  try {
    return _kanonisch(kern.fingerabdruck(alt)) ==
        _kanonisch(kern.fingerabdruck(neu));
  } on FormatFehler {
    return false;
  }
}

/// Die Kennzeichen der Betriebsmittel von [alt], die weggefallen sind oder sich
/// in Art, Sollzeit oder einem unbekannten Feld geändert haben, und `null`,
/// wenn die Betriebsmittel gleich sind (ein neues zählt als Änderung, ohne
/// Namen). Der Text und die Reihenfolge ändern keine Punkte.
Set<String>? _geaenderteBetriebsmittel(
  List<Betriebsmittel> alt,
  List<Betriebsmittel> neu,
) {
  String ohneText(Betriebsmittel b) =>
      _kanonisch({...b.alsJson(), 'text': null, 'anlaufschutz': null});
  final neuNachKennzeichen = {for (final b in neu) b.kennzeichen: b};
  final namen = <String>{};
  var geaendert = alt.length != neu.length;
  for (final b in alt) {
    final gleichnamig = neuNachKennzeichen[b.kennzeichen];
    if (gleichnamig != null && ohneText(gleichnamig) == ohneText(b)) continue;
    geaendert = true;
    namen.add(b.kennzeichen);
  }
  return geaendert ? namen : null;
}

/// Zeichen, die in einem Kennzeichen im Ausdruck stehen können. Ein Name mit
/// anderen Zeichen lässt sich im Ausdruck nicht sicher finden.
final _wort = RegExp(r'[\p{L}\p{N}_]+', unicode: true);
final _nurWort = RegExp(r'^[\p{L}\p{N}_]+$', unicode: true);

List<PlanAnforderung> _betroffene(Stromlaufplanaufgabe alt, Set<String> namen) {
  if (!namen.every(_nurWort.hasMatch)) return alt.anforderungen;
  return [
    for (final a in alt.anforderungen)
      if ([
        ?a.ausdruck,
        if (a.art == artZeitablauf) ...zeitablaufNennungen(a.weitere),
      ].any((t) => _wort.allMatches(t).any((m) => namen.contains(m[0]))))
        a,
  ];
}

/// Anlaufschutz je Betriebsmittel: Er ändert die Prüfung der Aufgabe, nicht den
/// Plan.
bool _gleicherAnlaufschutz(Stromlaufplanaufgabe alt, Stromlaufplanaufgabe neu) {
  final vorher = {
    for (final b in alt.betriebsmittel) b.kennzeichen: b.anlaufschutz,
  };
  return neu.betriebsmittel.every(
    (b) => vorher[b.kennzeichen] == b.anlaufschutz,
  );
}

/// Eine Liste von JSON-Objekten als Text, unabhängig von der Reihenfolge.
String _menge(Iterable<Map<String, Object?>> objekte) =>
    (objekte.map(_kanonisch).toList()..sort()).join('\n');

/// Ein JSON-Wert als Text, unabhängig von der Reihenfolge der Felder von
/// Objekten (die der Listen bleibt).
String _kanonisch(Object? wert) => jsonEncode(_sortiert(wert));

Object? _sortiert(Object? wert) => switch (wert) {
  Map() => {
    for (final k in (wert.keys.cast<String>().toList()..sort()))
      k: _sortiert(wert[k]),
  },
  List() => [for (final e in wert) _sortiert(e)],
  _ => wert,
};
