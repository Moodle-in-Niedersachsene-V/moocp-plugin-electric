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
/// auch wenn die Lehrkraft nur ein Häkchen setzt. Alles andere zählt als
/// geändert, auch ein Feld, das es heute noch nicht gibt: Wer hier eines
/// einträgt, muss zeigen, dass kein Kern es liest.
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

/// Der unverpackte Code des Editors zu einer Aufgabe (ihrem JSON) mit den
/// Zahlen [fragenkennung].
typedef Editorcode = String Function(
  Map<String, Object?> aufgabe,
  Fragenkennung fragenkennung,
);

/// Erzeugt die nächste Version von [alt] mit der Aufgabe [aufgabe] (ihr JSON).
/// Kennung und Schlüssel bleiben nur, wenn sich nichts geändert hat, was die
/// Bewertung lesen kann, und die neue Version nachweislich gleich abnimmt; im
/// Zweifel bekommt sie neue. Bei einer anderen Engine gelten dafür dieselben
/// Bedingungen wie beim Austausch ([ordneEin]), auch der [trockenlauf] (leer:
/// bestanden).
///
/// [editorcode] ist der unverpackte Code, den das Plugin zu einer Aufgabe (ihrem
/// JSON) und Zahlen in den Fragetext schreibt. [erzeuge] bekommt die Zahlen von
/// [alt] oder `null` für neue; seine Fehler zur neuen Aufgabe gehen an den
/// Aufrufer.
NaechsteVersion erzeugeNaechsteVersion({
  required StackFrageExport alt,
  required Map<String, Object?> aufgabe,
  required StackFrage Function(Fragenkennung? fragenkennung) erzeuge,
  required Editorcode editorcode,
  required List<String> Function() trockenlauf,
  List<EngineEintrag> liste = engineListe,
}) {
  final Fragenkennung kennung;
  try {
    kennung = fragenkennungVon(alt);
    final grund = _andereBewertung(
      alt,
      kennung,
      aufgabe,
      editorcode,
      trockenlauf,
      liste,
    );
    if (grund != null) return (frage: erzeuge(null), neueZahlenWeil: grund);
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
  Fragenkennung kennung,
  Map<String, Object?> aufgabe,
  Editorcode editorcode,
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
  final einordnung = ordneEin(
    stand: EngineStand.ausFragenvariablen(alt.variablen),
    trockenlauf: trockenlauf,
    liste: liste,
  );
  final aktuelleEngine = einordnung.gruppe == Gruppe.schonAktuell;
  if (!aktuelleEngine && einordnung.gruppe != Gruppe.aktualisierbar) {
    return einordnung.gruende.join(' ');
  }

  final inMoodle = editorcodeAus(
    alt.frage.element('questiontext')?.element('text')?.text ?? '',
    aktuelleEngine: aktuelleEngine,
  );
  final erwartet = editorcode(bisher, kennung);
  if (!(aktuelleEngine
      ? _zeilen(inMoodle) == _zeilen(erwartet)
      : _gleicheAufgabe(_Code.aus(inMoodle), _Code.aus(erwartet)))) {
    return 'Der Code des Editors in Moodle passt nicht zur Aufgabe in den '
        'Fragenvariablen, eines von beiden wurde dort bearbeitet. Womit alte '
        'Versuche bewertet wurden, ist deshalb nicht sicher.';
  }
  if (_Code.aus(erwartet).rest !=
      _Code.aus(editorcode(aufgabe, kennung)).rest) {
    return 'Mit der geänderten Aufgabe trägt die Frage einen anderen Prüfkern '
        'als bisher (mit oder ohne LOGO!).';
  }
  return null;
}

String _zeilen(String code) => code.replaceAll('\r\n', '\n').trim();

/// Den Code einer älteren Engine kann das Plugin nicht mehr erzeugen. Verglichen
/// wird, womit er rechnet: die Aufgabe und die Zahlen darin.
bool _gleicheAufgabe(_Code a, _Code b) =>
    a.kennung == b.kennung &&
    a.schluessel == b.schluessel &&
    _geaendert(_bewertet(a.aufgabe), _bewertet(b.aufgabe)).isEmpty;

/// Was der Startcode des Editors (`stack_vorlagen.dart`) an der Aufgabe trägt;
/// [rest] ist der übrige Code, ohne den Namen der Datei zum Herunterladen.
final class _Code {
  final Map<String, Object?> aufgabe;
  final String kennung, schluessel, rest;

  _Code._(this.aufgabe, this.kennung, this.schluessel, this.rest);

  factory _Code.aus(String code) {
    final zeilen = _zeilen(code);
    String wert(String name) {
      final treffer = _zuweisung(name).allMatches(zeilen).toList();
      if (treffer.length != 1) {
        throw FormatFehler(
          'Im Code des Editors steht nicht genau ein „$name“.',
        );
      }
      return treffer.single[1]!;
    }

    final aufgabe = jsonDecodeOderFehler(wert('AUFGABE'));
    if (aufgabe is! Map<String, Object?>) {
      throw const FormatFehler(
        'Die Aufgabe im Code des Editors ist kein JSON-Objekt.',
      );
    }
    return _Code._(
      aufgabe,
      wert('FRAGE_NR'),
      wert('FRAGE_ZAHL'),
      zeilen
          .replaceAll(_zuweisung('AUFGABE'), '')
          .replaceAll(_zuweisung('DATEINAME'), ''),
    );
  }

  static RegExp _zuweisung(String name) =>
      RegExp('^[ \\t]*var $name = (.*);\$', multiLine: true);
}

/// Die Felder von [aufgabe], die zählen; die der Anzeige stehen einzeln da.
Map<String, Object?> _bewertet(Map<String, Object?> aufgabe) => {
  for (final MapEntry(key: name, value: wert) in _ohneErgaenztes(
    aufgabe,
  ).entries)
    if (name == 'anzeige' && wert is Map<String, Object?>) ...{
      for (final a in wert.entries)
        if (!_anzeigeOhneEinfluss.contains(a.key)) 'anzeige.${a.key}': a.value,
    } else if (!_ohneEinfluss.contains(name))
      name: wert,
};

/// [aufgabe] ohne das, was der Editor beim ersten Durchlauf ergänzt, ohne dass es
/// jemand ändert: eine leere `ausgangsstellung`, leeren `text` an `eingaenge`
/// und `ausgaenge` und `anzeige.feedback: false`. Kerne und Editoren behandeln
/// genau diese Felder leer wie fehlend; bei anderen ist das nicht gesagt.
Map<String, Object?> _ohneErgaenztes(Map<String, Object?> aufgabe) => {
  for (final MapEntry(key: name, value: wert) in aufgabe.entries)
    if (!(name == 'ausgangsstellung' && _istLeererPlan(wert)))
      name: switch ((name, wert)) {
        ('eingaenge' || 'ausgaenge', final List<Object?> liste) => [
          for (final e in liste)
            e is Map<String, Object?> && e['text'] == ''
                ? ({...e}..remove('text'))
                : e,
        ],
        ('anzeige', {'feedback': false}) => {
          ...wert! as Map<String, Object?>,
        }..remove('feedback'),
        _ => wert,
      },
};

bool _istLeererPlan(Object? wert) =>
    wert is Map<String, Object?> &&
    wert.entries.every(
      (e) =>
          const {'bloecke', 'bauteile', 'leitungen'}.contains(e.key) &&
          e.value is List<Object?> &&
          (e.value! as List<Object?>).isEmpty,
    );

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
