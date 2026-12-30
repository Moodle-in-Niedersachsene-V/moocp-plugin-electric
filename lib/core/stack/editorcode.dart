/// Der Code des Editors im Fragetext und die Aufgabe, mit der er bewertet:
/// Gehören sie zur Aufgabe in den Fragenvariablen (ADR 0031)?
library;

import 'dart:convert';

import '../json/json_lesen.dart';
import 'auswertung_text.dart';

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

/// Der unverpackte Code des Editors zu einer Aufgabe (ihrem JSON) mit den
/// Zahlen [fragenkennung].
typedef Editorcode = String Function(
  Map<String, Object?> aufgabe,
  Fragenkennung fragenkennung,
);

/// Der Grund, wenn der Code nachweislich eine andere Aufgabe oder andere Zahlen
/// trägt als die Fragenvariablen.
const codePasstNicht =
    'Der Code des Editors in Moodle passt nicht zur Aufgabe in den '
    'Fragenvariablen, eines von beiden wurde dort bearbeitet. Womit alte '
    'Versuche bewertet wurden, ist deshalb nicht sicher.';

/// [code] ohne Unterschiede, die nur vom Speichern kommen.
String codezeilen(String code) => code.replaceAll('\r\n', '\n').trim();

/// Womit der Code des Editors rechnet, gelesen aus seinem Start
/// (`stack_vorlagen.dart`): die Aufgabe und die Zahlen der Frage; [rest] ist der
/// übrige Code, ohne den Namen der Datei zum Herunterladen.
final class Editoraufgabe {
  final Map<String, Object?> aufgabe;
  final String kennung, schluessel, rest;

  Editoraufgabe._(this.aufgabe, this.kennung, this.schluessel, this.rest);

  /// Wirft [FormatFehler], wenn [code] sie nicht eindeutig nennt.
  factory Editoraufgabe.aus(String code) {
    final zeilen = codezeilen(code);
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
    return Editoraufgabe._(
      aufgabe,
      wert('FRAGE_NR'),
      wert('FRAGE_ZAHL'),
      zeilen
          .replaceAll(_zuweisung('AUFGABE'), '')
          .replaceAll(_zuweisung('DATEINAME'), ''),
    );
  }

  /// Ob beide gleich bewerten und dieselben Auswertungen schreiben. Den Code einer
  /// älteren Engine kann das Plugin nicht mehr erzeugen, vergleichbar ist nur dies.
  bool gleicht(Editoraufgabe andere) =>
      kennung == andere.kennung &&
      schluessel == andere.schluessel &&
      geaenderteBewertung(aufgabe, andere.aufgabe).isEmpty;

  /// Nicht `.`: Der Punkt endet auch vor U+2028 und U+2029, und die stehen im JSON
  /// unmaskiert, wenn ein Text sie enthält.
  static RegExp _zuweisung(String name) =>
      RegExp('^[ \\t]*var $name = ([^\\n]*);\$', multiLine: true);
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

/// Die Felder, in denen sich [alt] und [neu] so unterscheiden, dass es zur
/// Bewertung oder ihrer Rückmeldung gehören kann.
List<String> geaenderteBewertung(
  Map<String, Object?> alt,
  Map<String, Object?> neu,
) => _geaendert(_bewertet(alt), _bewertet(neu));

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
