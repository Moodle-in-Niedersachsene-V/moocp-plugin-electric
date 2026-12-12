import 'dart:convert';

import '../domain/logikaufgabe.dart';
import 'stack_quellen.dart';
import 'stack_vorlagen.dart';

/// Die Frage lässt sich nicht erzeugen, etwa weil der Code der Blöcke etwas
/// enthält, das moocp oder STACK abweisen.
class StackFrageFehler implements Exception {
  final String meldung;

  const StackFrageFehler(this.meldung);

  @override
  String toString() => 'StackFrageFehler: $meldung';
}

/// Was moocp in Fragen abweist (references/jsxgraph.md des Skills
/// moodle-fragen).
final _verboten = [
  RegExp(r'https?://'),
  RegExp(r'''["'`]//[a-z]''', caseSensitive: false),
  RegExp(r'\bimport\b'),
  RegExp(r'\bfetch\b'),
  RegExp('XMLHttpRequest'),
  RegExp('WebSocket'),
  RegExp('EventSource'),
  RegExp('sendBeacon'),
  RegExp(r'\[\[(iframe|javascript|script|style|geogebra|parsons|include)\b'),
];

/// Höhe der Rahmen in Pixel: der Editor füllt sie ganz aus (Option fuellen).
const hoeheEditor = 760;
const hoeheMuster = 520;

/// Quelltext ohne Zeilen, die nur aus einem Kommentar bestehen (spart rund ein
/// Fünftel; die Frage trägt den Editor zweimal und die heruntergeladene Seite
/// noch einmal). Nur ganze Kommentarzeilen: Mehrzeilige Zeichenketten gibt es
/// in den Quellen nicht, ein Test prüft, dass der Code danach noch übersetzbar
/// bleibt.
String ohneKommentare(String code) {
  final aus = <String>[];
  var block = false;
  for (final z in code.split(RegExp(r'\r?\n'))) {
    final s = z.trim();
    if (block) {
      if (s.contains('*/')) {
        if (!s.endsWith('*/')) {
          throw StackFrageFehler(
            'Code nach dem Ende eines Blockkommentars: $z',
          );
        }
        block = false;
      }
      continue;
    }
    if (s.isEmpty || s.startsWith('//')) continue;
    if (s.startsWith('/*')) {
      if (!s.contains('*/')) {
        block = true;
      } else if (!s.endsWith('*/')) {
        aus.add(z);
      }
      continue;
    }
    aus.add(z);
  }
  return aus.join('\n');
}

/// STACK deutet „[[“ und „]]“ als eigene Blöcke; in unserem Code sind sie nur
/// Array-Schreibweisen, deshalb wird ein Leerzeichen eingefügt (für JavaScript
/// gleich). Die Frage trägt den Code an zwei Stellen, beide laufen hierdurch.
String fuerStack(String code) => code
    .replaceAll(RegExp(r'\[(?=\[)'), '[ ')
    .replaceAll(RegExp(r'\](?=\])'), '] ');

/// Wirft [StackFrageFehler], wenn der Block-Code etwas enthält, das moocp
/// abweist, STACK als CAS deutet oder eine HTML-Seite stört. [name] sagt, um
/// welchen Block es geht.
void pruefeCode(String code, String name) {
  for (final muster in _verboten) {
    final m = muster.firstMatch(code);
    if (m != null) {
      throw StackFrageFehler(
        'Im $name steht etwas, das moocp abweist: „${m[0]}“.',
      );
    }
  }
  if (RegExp(r'\{[@#]').hasMatch(code)) {
    throw StackFrageFehler(
      'Im $name steht „{@“ oder „{#“; STACK würde es als CAS-Ausdruck lesen.',
    );
  }
  if (RegExp(r'\[\[|\]\]').hasMatch(code)) {
    throw StackFrageFehler(
      'Im $name steht „[[“ oder „]]“; STACK würde es als Block deuten.',
    );
  }
  // Die heruntergeladene Seite enthält den Code in einem Skriptelement.
  final m = RegExp(
    r'</script|<script|<!--',
    caseSensitive: false,
  ).firstMatch(code);
  if (m != null) {
    throw StackFrageFehler(
      'Im $name steht „${m[0]}“; in der heruntergeladenen HTML-Seite würde '
      'das Skript abbrechen.',
    );
  }
}

const _umlaute = {'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'ß': 'ss'};
const _akzente = {
  'à': 'a',
  'á': 'a',
  'â': 'a',
  'ã': 'a',
  'å': 'a',
  'ā': 'a',
  'ç': 'c',
  'ć': 'c',
  'č': 'c',
  'è': 'e',
  'é': 'e',
  'ê': 'e',
  'ë': 'e',
  'ē': 'e',
  'ì': 'i',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ī': 'i',
  'ñ': 'n',
  'ń': 'n',
  'ò': 'o',
  'ó': 'o',
  'ô': 'o',
  'õ': 'o',
  'ō': 'o',
  'ù': 'u',
  'ú': 'u',
  'û': 'u',
  'ū': 'u',
  'ý': 'y',
  'ÿ': 'y',
  'š': 's',
  'ž': 'z',
};

String _ersetze(String text, Map<String, String> tabelle) =>
    text.replaceAllMapped(
      RegExp('[${tabelle.keys.join()}]'),
      (m) => tabelle[m[0]]!,
    );

/// Dateiname ohne Endung aus dem Titel: „Mühle mit Zuführband“ wird
/// `muehle-mit-zufuehrband`; ohne brauchbaren Titel `aufgabe`.
String dateinamenStammZu(String? titel) {
  var name = _ersetze((titel ?? '').trim().toLowerCase(), _umlaute);
  name = _ersetze(
    name,
    _akzente,
  ).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  if (name.length > 60) name = name.substring(0, 60);
  name = name.replaceAll(RegExp(r'-+$'), '');
  return name.isEmpty ? 'aufgabe' : name;
}

/// Dateiname der heruntergeladenen Seite aus dem Titel: „Mühle mit
/// Zuführband“ wird `muehle-mit-zufuehrband-loesung.html`.
String dateinameZu(String? titel) => '${dateinamenStammZu(titel)}-loesung.html';

/// Kennung der Frage in Moodle aus dem Titel.
String idnummerZu(String titel) {
  final name = _ersetze(
    titel.toLowerCase(),
    _umlaute,
  ).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  return 'logo-$name';
}

List<Map<String, Object?>> _ausgaenge(Logikaufgabe a) => [
  // Was die Lernenden kennen; `anlaufschutz` ist eine Entscheidung der
  // Lehrkraft für die Prüfung der Aufgabe und gehört nicht in den Browser.
  for (final g in a.ausgaenge) {'id': g.id, 'name': ?g.name, 'text': ?g.text},
];

/// Die Aufgabe, wie der Editor im Fragetext sie bekommt: eine Positivliste
/// dessen, was er braucht. Der Editor bewertet in STACK selbst, deshalb stehen
/// die Anforderungen immer darin (Lernende können sie im Quelltext lesen; die
/// Entscheidung steht im ADR 0008), ihre Texte aber nur mit Feedback. Die
/// Musterlösung gibt es nur mit freigegebener Musterlösung; Gegenproben und
/// andere Felder für Lehrkräfte nie. Der Fragetext erreicht den Browser der
/// Lernenden.
Map<String, Object?> editorAufgabe(Logikaufgabe a) => {
  'titel': ?a.titel,
  'aufgabentext': ?a.aufgabentext,
  'eingaenge': [for (final e in a.eingaenge) e.alsJson()],
  'ausgaenge': _ausgaenge(a),
  'anforderungen': [
    for (final x in a.anforderungen)
      a.anzeige.feedback == true ? x.alsJson() : (x.alsJson()..remove('text')),
  ],
  'anzeige': a.anzeige.alsJson(),
  'ausgangsstellung': ?a.ausgangsstellung?.alsJson(),
  if (a.anzeige.musterloesung == true)
    'musterloesung': ?a.musterloesung?.alsJson(),
};

String _einsetzen(String vorlage, Map<String, String> werte) =>
    vorlage.replaceAllMapped(RegExp(r'@@(\w+)@@'), (m) => werte[m[1]]!);

/// JavaScript für den Block im Fragetext: Simulation, Prüfkern (der Editor
/// bewertet damit und schreibt die Auswertung ins Antwortfeld), Hilfe und
/// Editor mit der Aufgabe von [editorAufgabe]. [kennung] und [schluessel] sind
/// die Zahlen der Frage, mit denen der Editor die Auswertung kennzeichnet
/// (siehe `logo-abnahme.mac`).
///
/// Alles steckt in der Funktion `logoHaupt`. Ihr Text
/// (`Function.prototype.toString`) ist die Quelle der heruntergeladenen
/// HTML-Seite: Sie enthält denselben Code und startet ihn ohne `stack_js` im
/// eigenständigen Betrieb.
String editorCode(
  StackQuellen quellen,
  Logikaufgabe aufgabe, {
  required int kennung,
  required int schluessel,
}) {
  final teile = [
    quellen.logoSim,
    quellen.logoPruef,
    quellen.hilfe,
    quellen.editor,
  ].map(ohneKommentare);
  final start = _einsetzen(editorStart, {
    'CSS': jsonEncode(quellen.editorCss),
    'AUFGABE': jsonEncode(editorAufgabe(aufgabe)),
    'DIAGNOSE': 'false',
    'DATEINAME': jsonEncode(dateinameZu(aufgabe.titel)),
    'KENNUNG': '$kennung',
    'SCHLUESSEL': '$schluessel',
    'STARTFEHLER': startFehler,
  });
  const kopf = "(function logoHaupt() {\n  'use strict';\n";
  return fuerStack('$kopf${[...teile, start].join('\n;\n')}\n})();');
}

/// JavaScript für den zweiten Block im allgemeinen Feedback: nur Simulation
/// und Editor, die Musterlösung als eigene Lösung im Lesemodus. Ohne Prüfkern
/// und Hilfe (nichts davon ist im Lesemodus erreichbar), ohne gebundene
/// Eingaben. Wirft [StackFrageFehler], wenn die Aufgabe keine Musterlösung hat.
String musterCode(StackQuellen quellen, Logikaufgabe aufgabe) {
  final muster = aufgabe.musterloesung;
  if (muster == null) {
    throw const StackFrageFehler('Die Aufgabe hat keine Musterlösung.');
  }
  final teile = [quellen.logoSim, quellen.editor].map(ohneKommentare);
  final klein = {
    'titel': ?aufgabe.titel,
    'eingaenge': [for (final e in aufgabe.eingaenge) e.alsJson()],
    'ausgaenge': _ausgaenge(aufgabe),
    'anzeige': {'feedback': false, 'musterloesung': false, 'export': false},
  };
  final start = _einsetzen(musterStart, {
    'CSS': jsonEncode(quellen.editorCss),
    'AUFGABE': jsonEncode(klein),
    'MUSTER': jsonEncode(muster.alsJson()),
    'STARTFEHLER': startFehler,
  });
  return fuerStack(
    "(function () {\n  'use strict';\n${[...teile, start].join('\n;\n')}\n})();",
  );
}
