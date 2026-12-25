import 'dart:convert';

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

/// JavaScript oder CSS, wie es in Frage und Element steht: ohne Zeilen, die nur
/// aus einem Kommentar bestehen, ohne Leerzeilen und ohne Leerraum am Anfang und
/// Ende jeder Zeile. Die Frage trägt den Editor zweimal, deshalb zählt jedes
/// Byte. Die Zeilenumbrüche bleiben: JavaScript ergänzt an ihnen Semikolons,
/// und in CSS trennen sie wie jeder Leerraum. Der Leerraum am Zeilenrand gehört
/// nie zu einer Zeichenkette, weil in den Quellen keine über mehrere Zeilen geht
/// (weder als Vorlagenzeichenkette noch mit Fortsetzung durch `\`); ein Test
/// prüft das und dass der Code danach noch übersetzbar ist. Mehr wird bewusst nicht
/// gekürzt: Kommentare hinter Code ließen sich ohne Zerlegen in Tokens nicht
/// sicher erkennen.
String ohneKommentareUndEinzug(String code) {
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
        aus.add(s);
      }
      continue;
    }
    aus.add(s);
  }
  return aus.join('\n');
}

/// STACK deutet „[[“ und „]]“ als eigene Blöcke; in unserem Code sind sie nur
/// Array-Schreibweisen, deshalb wird ein Leerzeichen eingefügt (für JavaScript
/// gleich). Die Frage trägt den Code an zwei Stellen, beide laufen hierdurch.
String fuerStack(String code) => code
    .replaceAll(RegExp(r'\[(?=\[)'), '[ ')
    .replaceAll(RegExp(r'\](?=\])'), '] ');

/// Die Wörter, die die Prüfungen von moocp in Code abweisen, auch wenn sie in
/// einer Zeichenkette stehen: in [jsonFuerCode] ist ihr erster Buchstabe
/// escaped.
final _gesperrteWoerter = RegExp(
  r'\b(?:importScripts|import|fetch|XMLHttpRequest|WebSocket|EventSource|'
  r'sendBeacon|localStorage|sessionStorage|indexedDB|cookie|parent|top|opener)\b',
);

/// [wert] als JSON für den Einsatz in Code, den moocp und STACK prüfen: Eine
/// Zeichenkette enthält nichts davon, was sie als Code oder Befehl
/// erscheinen ließe, ohne dass sich ihr Wert ändert. Jedes `<` und `/` steht
/// als `\u003c` und `\/` da (keine Adresse, kein `</script`, `<!--` und kein
/// `//`), `{@`, `{#`, `[[` und `]]` sind aufgebrochen (STACK deutet sie als
/// CAS-Ausdruck und Block), und der erste Buchstabe eines Wortes, das moocp in
/// Code abweist (`import`, `fetch`, …), steht als `\uXXXX`. Ein ordentlicher
/// Text bleibt sonst, wie [jsonEncode] ihn schreibt.
String jsonFuerCode(Object? wert) => switch (wert) {
  String() => _jsonZeichenkette(wert),
  List() => '[${wert.map(jsonFuerCode).join(',')}]',
  Map() =>
    '{${wert.entries.map((e) => '${_jsonZeichenkette('${e.key}')}:${jsonFuerCode(e.value)}').join(',')}}',
  _ => jsonEncode(wert),
};

String _jsonZeichenkette(String s) {
  final wortAnfang = {for (final m in _gesperrteWoerter.allMatches(s)) m.start};
  final aus = StringBuffer('"');
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    final naechstes = i + 1 < s.length ? s[i + 1] : '';
    final escapen =
        wortAnfang.contains(i) ||
        c == '<' ||
        (c == '{' && (naechstes == '@' || naechstes == '#')) ||
        (c == '[' && naechstes == '[') ||
        (c == ']' && naechstes == ']');
    if (escapen) {
      aus.write('\\u${c.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}');
    } else if (c == '/') {
      aus.write(r'\/');
    } else {
      final json = jsonEncode(c);
      aus.write(json.substring(1, json.length - 1));
    }
  }
  return (aus..write('"')).toString();
}

/// [html] (bereits maskierter Text) so, dass STACK darin weder einen
/// CAS-Ausdruck (`{@`, `{#`) noch einen Block (`[[`) findet: Die Klammer steht
/// als Zeichenreferenz da, die der Browser wieder zur Klammer macht.
String fuerStackText(String html) => html
    .replaceAllMapped(RegExp(r'\{(?=[@#])'), (_) => '&#123;')
    .replaceAllMapped(RegExp(r'\[(?=\[)'), (_) => '&#91;');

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

/// Der Teil der Kennung einer Frage in Moodle, der aus dem Titel kommt:
/// „Pumpe mit Hauptschalter“ wird `pumpe-mit-hauptschalter`. Anders als
/// [dateinamenStammZu] kürzt er nicht und kennt keinen Ersatz für einen leeren
/// Titel; jede Aufgabenart setzt ihre Vorsilbe davor.
String idnummerStammZu(String titel) => _ersetze(
  titel.toLowerCase(),
  _umlaute,
).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
