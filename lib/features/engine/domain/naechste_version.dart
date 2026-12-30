/// Die nächste Version einer Frage mit neu erzeugter Aufgabe: Ob sie die
/// gespeicherten Auswertungen der bisherigen Version annimmt (ADR 0031).
library;

import 'dart:convert';

import '../../../core/engine/engine_liste.dart';
import '../../../core/engine/engine_stand.dart';
import '../../../core/json/json_lesen.dart';
import '../../../core/stack/auswertung_text.dart';
import '../../../core/stack/frage_tausch.dart';
import '../../../core/stack/stack_xml.dart';
import '../../../core/text/zitat.dart';
import 'einordnung.dart';

/// Felder der Aufgabe, die weder in die Bewertung einer Abgabe noch in die
/// gespeicherte Auswertung eingehen. Bewertet wird im Browser der Lernenden; die
/// Musterlösung kommt dort nur mit ihrer Freigabe an, und auch dann liest sie
/// kein Prüfkern beim Bewerten. Der Editor ergänzt in ihr Lage und Eingänge,
/// auch wenn die Lehrkraft nur ein Häkchen setzt. Alles andere zählt als geändert, auch ein Feld, das es heute noch
/// nicht gibt: Wer hier eines einträgt, muss zeigen, dass kein Kern es liest.
/// `anzeige.feedback` gehört nicht dazu, denn ohne diese Freigabe ist die
/// Rückmeldung in der Auswertung leer.
const _ohneEinfluss = {'titel', 'aufgabentext', 'musterloesung'};
const _anzeigeOhneEinfluss = {
  'musterloesung',
  'export',
  'zwischenablage',
  'vollbild',
};

/// Die nächste Version einer Frage; [neueZahlenWeil] sagt in Sätzen, warum sie
/// neue Zahlen trägt und alte Versuche beim Neubewerten 0 Punkte bekämen,
/// `null`: Sie behält die Zahlen und nimmt gespeicherte Auswertungen an.
typedef NaechsteVersion = ({StackFrage frage, String? neueZahlenWeil});

/// Erzeugt die nächste Version von [alt] mit der Aufgabe [aufgabe] (ihr JSON).
/// Kennung und Schlüssel bleiben nur, wenn sich nichts geändert hat, was die
/// Bewertung lesen kann, und die neue Version nachweislich gleich abnimmt; im
/// Zweifel bekommt sie neue. Bei einer anderen Engine gelten dafür dieselben
/// Bedingungen wie beim Austausch ([ordneEin]), auch der [trockenlauf] (leer:
/// bestanden).
///
/// [gleicherCode] sagt, ob beide Fassungen denselben Prüfkern in die Frage legen;
/// das kann auch an der Musterlösung hängen. [erzeuge] bekommt die Zahlen von [alt] oder `null` für neue; seine Fehler
/// zur neuen Aufgabe gehen an den Aufrufer.
NaechsteVersion erzeugeNaechsteVersion({
  required StackFrageExport alt,
  required Map<String, Object?> aufgabe,
  required StackFrage Function(Fragenkennung? fragenkennung) erzeuge,
  required bool Function() gleicherCode,
  required List<String> Function() trockenlauf,
  List<EngineEintrag> liste = engineListe,
}) {
  final Fragenkennung kennung;
  try {
    final grund = _andereBewertung(
      alt,
      aufgabe,
      gleicherCode,
      trockenlauf,
      liste,
    );
    if (grund != null) return (frage: erzeuge(null), neueZahlenWeil: grund);
    kennung = fragenkennungVon(alt);
  } on FormatFehler catch (e) {
    return (
      frage: erzeuge(null),
      neueZahlenWeil:
          'Die bisherige Frage ist nicht sicher lesbar: '
          '${zitat(e.meldung, hoechstens: 400)}',
    );
  }
  final frage = erzeuge(kennung);
  final grund = andereAbnahme(alt, frage);
  return grund == null
      ? (frage: frage, neueZahlenWeil: null)
      : (frage: erzeuge(null), neueZahlenWeil: grund);
}

String? _andereBewertung(
  StackFrageExport alt,
  Map<String, Object?> aufgabe,
  bool Function() gleicherCode,
  List<String> Function() trockenlauf,
  List<EngineEintrag> liste,
) {
  final bisher = jsonDecodeOderFehler(
    zerlegeKommentar(alt.marke, alt.variablen).json,
  );
  if (bisher is! Map<String, Object?>) {
    throw const FormatFehler('Die Aufgabe ist kein JSON-Objekt.');
  }
  final felder = _geaendert(_bewertet(bisher), _bewertet(aufgabe));
  if (felder.isNotEmpty) {
    return 'Geändert ist etwas, das zur Bewertung oder ihrer Rückmeldung '
        'gehören kann: ${felder.map(zitat).join(', ')}.';
  }
  if (!gleicherCode()) {
    return 'Mit der geänderten Aufgabe trägt die Frage einen anderen Prüfkern als '
        'bisher (mit oder ohne LOGO!).';
  }
  final einordnung = ordneEin(
    stand: EngineStand.ausFragenvariablen(alt.variablen),
    trockenlauf: trockenlauf,
    liste: liste,
  );
  return switch (einordnung.gruppe) {
    Gruppe.schonAktuell || Gruppe.aktualisierbar => null,
    _ => einordnung.gruende.join(' '),
  };
}

/// Die Felder von [aufgabe], die zählen; die der Anzeige stehen einzeln da.
Map<String, Object?> _bewertet(Map<String, Object?> aufgabe) => {
  for (final MapEntry(key: name, value: wert) in aufgabe.entries)
    if (name == 'anzeige' && wert is Map<String, Object?>) ...{
      for (final a in wert.entries)
        if (!_anzeigeOhneEinfluss.contains(a.key)) 'anzeige.${a.key}': a.value,
    } else if (!_ohneEinfluss.contains(name))
      name: wert,
};

List<String> _geaendert(Map<String, Object?> alt, Map<String, Object?> neu) => [
  for (final name in {...alt.keys, ...neu.keys})
    if (alt.containsKey(name) != neu.containsKey(name) ||
        _kanonisch(alt[name]) != _kanonisch(neu[name]))
      name,
];

/// Ein JSON-Wert als Text; nur die Reihenfolge der Felder zählt nicht.
String _kanonisch(Object? wert) => jsonEncode(_sortiert(wert));

Object? _sortiert(Object? wert) => switch (wert) {
  Map<String, Object?>() => {
    for (final k in wert.keys.toList()..sort()) k: _sortiert(wert[k]),
  },
  List<Object?>() => [for (final e in wert) _sortiert(e)],
  _ => wert,
};
