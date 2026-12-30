/// Der Text über dem Editor: Das Feld `aufgabentext` der Aufgabe ist die Notiz,
/// aus der er erzeugt wird; was Lernende lesen, steht in Moodle (Fragetext bzw.
/// Text der Seite). Hier entsteht der Text aus dem Feld, und hier wird
/// entschieden, ob ein Text in Moodle noch dieser erzeugte ist.
library;

import '../stack/block_marken.dart';
import 'element_rahmen.dart';

/// Das Feld [text] (reiner Text) als HTML: Eine Leerzeile beginnt einen neuen
/// Absatz, ein einzelner Umbruch eine neue Zeile. Alles ist maskiert; für eine
/// STACK-Frage gehört zusätzlich `fuerStackText` darum.
String aufgabentextAlsHtml(String? text) {
  final rein = (text ?? '')
      .replaceAll(RegExp(r'\r\n?'), '\n')
      .replaceAll(RegExp(r'^(?:[ \t]*\n)+|(?:\n[ \t]*)+$'), '');
  return [
    for (final absatz in rein.split(RegExp(r'\n(?:[ \t]*\n)+')))
      '<p>${htmlMaskiert(absatz).replaceAll('\n', '<br>')}</p>',
  ].join('\n');
}

/// Ist [html] der Text, den das Plugin aus dem Feld [feld] erzeugt? Verglichen
/// werden nur Absätze, Zeilen und Zeichen ([_kanonisch]): Was Moodle beim
/// Speichern an Weißraum und Schreibweise der Zeichen ändert, ist keine
/// Änderung des Texts. Als erzeugt gilt auch das ganze Feld in einem Absatz,
/// maskiert oder nicht: So stehen ältere Fragen und Seiten in Moodle, und das
/// neu zu schreiben verliert nichts.
bool entsprichtFeld(String html, String? feld) {
  final ist = _kanonisch(html);
  return [
    aufgabentextAlsHtml(feld),
    '<p>${htmlMaskiert(feld ?? '')}</p>',
    '<p>${feld ?? ''}</p>',
  ].any((soll) => _kanonisch(soll) == ist);
}

/// Was im Druck fehlen kann: ausgeblendete und zugeklappte Teile einer Seite.
final _verborgen = RegExp(
  r'\b(?:d-(?:\w+-)?none|ab-nicht-drucken|no-?print|collapse|carousel|modal|'
  r'offcanvas|dropdown-menu|tab-pane|sr-only|accesshide|visually-hidden|'
  r'invisible|hidden)\b|display\s*:\s*none|'
  r'<(?:details|dialog|template|textarea)\b',
  caseSensitive: false,
);

/// Druckt Moodle [text], den Aufgabentext einer Papierfassung, sicher schon aus
/// [darueber], dem Teil der Seite über ihrem Element? Er muss dort als Ganzes
/// stehen, und nichts darüber darf im Druck verborgen sein; im Zweifel nicht.
/// Andere Elemente über diesem und ihre Papierfassungen zählen nicht mit.
bool wirdDarueberGedruckt(String darueber, String text) {
  final gesucht = _kanonisch(text);
  if (gesucht.isEmpty) return false;
  final seite = _ohneAndereElemente(darueber);
  return seite != null &&
      !_verborgen.hasMatch(seite) &&
      _kanonisch(seite).contains(gesucht);
}

/// Stehen die Worte von [text] in [darueber]? Sagt anders als
/// [wirdDarueberGedruckt] nichts darüber, ob sie sichtbar sind und gedruckt
/// werden.
bool stehtDarueber(String darueber, String text) {
  String worte(String html) =>
      htmlAlsLesetext(html, hoechstens: html.length).replaceAll('\n', ' ');
  final gesucht = worte(text);
  return gesucht.isNotEmpty &&
      worte(_ohneAndereElemente(darueber) ?? darueber).contains(gesucht);
}

/// [darueber] ohne die Rahmen und Papierfassungen anderer Elemente; `null`, wenn
/// eine davon nicht geschlossen ist.
String? _ohneAndereElemente(String darueber) {
  final seite = StringBuffer();
  var ab = 0;
  for (final m in divMitKlasse('ab-nur-drucken').allMatches(darueber)) {
    if (m.start < ab) continue;
    final ende = divEnde(darueber, m.start);
    if (ende == null) return null;
    seite.write(darueber.substring(ab, m.start));
    ab = ende;
  }
  seite.write(darueber.substring(ab));
  return '$seite'.replaceAll(
    RegExp(r'<iframe\b[\s\S]*?</iframe\s*>', caseSensitive: false),
    '',
  );
}

final _kommentar = RegExp(r'<!--[\s\S]*?-->');
final _marke = RegExp(
  r'''<(/?)([a-zA-Z][\w:-]*)((?:"[^"]*"|'[^']*'|[^'">])*)>''',
);

/// Vergleichsform von [html]: Marken ohne die Schreibrichtung (`dir`), die die
/// Editoren von Moodle ergänzen, Text mit aufgelösten Zeichenreferenzen und
/// einfachem Weißraum, ohne leere Absätze und Umbrüche am Absatzende.
String _kanonisch(String html) {
  final ohne = html.replaceAll(_kommentar, '');
  final aus = StringBuffer();
  var ab = 0;
  void text(int bis) => aus.write(
    zeichenAufgeloest(ohne.substring(ab, bis))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim(),
  );
  for (final m in _marke.allMatches(ohne)) {
    text(m.start);
    final attribute = m[3]!
        .replaceAll(RegExp('\\sdir\\s*=\\s*("[^"]*"|\'[^\']*\'|[^\\s/]+)'), '')
        .replaceAll(RegExp(r'[\s/]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    aus.write('<${m[1]}${m[2]!.toLowerCase()}$attribute>');
    ab = m.end;
  }
  text(ohne.length);
  var s = aus.toString();
  String vorher;
  do {
    vorher = s;
    s = s.replaceAll('<br></p>', '</p>').replaceAll('<p></p>', '');
  } while (s != vorher);
  return s;
}

const _namen = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'auml': 'ä',
  'ouml': 'ö',
  'uuml': 'ü',
  'Auml': 'Ä',
  'Ouml': 'Ö',
  'Uuml': 'Ü',
  'szlig': 'ß',
  'deg': '°',
  'euro': '€',
  'micro': 'µ',
  'times': '×',
  'ndash': '–',
  'mdash': '—',
  'bdquo': '„',
  'ldquo': '“',
  'rdquo': '”',
  'lsquo': '‘',
  'rsquo': '’',
  'sbquo': '‚',
  'hellip': '…',
  'rarr': '→',
};

/// Löst Zeichenreferenzen auf; ein geschütztes Leerzeichen wird zum Leerzeichen.
String zeichenAufgeloest(String s) => s
    .replaceAllMapped(RegExp(r'&(#[xX][0-9a-fA-F]+|#\d+|\w+);'), (m) {
      final n = m[1]!;
      if (!n.startsWith('#')) return _namen[n] ?? m[0]!;
      final zahl = n[1] == 'x' || n[1] == 'X'
          ? int.tryParse(n.substring(2), radix: 16)
          : int.tryParse(n.substring(1));
      return zahl == null || zahl > 0x10FFFF
          ? m[0]!
          : String.fromCharCode(zahl);
    })
    .replaceAll(' ', ' ');

/// [html] als lesbarer Text für die KI, höchstens [hoechstens] Zeichen: Absätze
/// und Zeilen als Umbrüche, Tabellenzellen mit „|“, Bilder mit ihrem
/// Alternativtext.
String htmlAlsLesetext(String html, {int hoechstens = 1500}) {
  final roh = html
      .replaceAll(_kommentar, '')
      .replaceAll(
        RegExp(r'<(script|style)\b[\s\S]*?</\1\s*>', caseSensitive: false),
        '',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(_marke, (m) {
        final name = m[2]!.toLowerCase();
        if (name == 'img') {
          final alt = RegExp('\\balt\\s*=\\s*"([^"]*)"').firstMatch(m[3]!)?[1];
          return alt == null || alt.isEmpty ? '[Bild]' : '[Bild: $alt]';
        }
        if (name == 'br') return '\n';
        if (m[1] != '/') return name == 'li' ? '- ' : '';
        if (name == 'td' || name == 'th') return ' | ';
        return RegExp(r'^(p|li|tr|div|h[1-6]|table|ul|ol)$').hasMatch(name)
            ? '\n'
            : '';
      });
  final text = zeichenAufgeloest(roh)
      .split('\n')
      .map((z) => z.replaceAll(RegExp(r' {2,}'), ' ').trim())
      .where((z) => z.isNotEmpty)
      .join('\n');
  return text.length <= hoechstens
      ? text
      : '${text.substring(0, hoechstens)} … (gekürzt)';
}

/// Ende (hinter `</div>`) des `<div>`, das in [html] bei [anfang] beginnt;
/// `null`, wenn es nicht geschlossen ist.
int? divEnde(String html, int anfang) {
  var tiefe = 0;
  for (final m in RegExp(
    r'<(/?)div\b[^>]*>',
    caseSensitive: false,
  ).allMatches(html, anfang)) {
    tiefe += m[1] == '/' ? -1 : 1;
    if (tiefe == 0) return m.end;
  }
  return null;
}

/// Das öffnende `<div>` mit der Klasse [klasse].
RegExp divMitKlasse(String klasse) => RegExp(
  '<div\\b[^>]*\\bclass\\s*=\\s*"[^"]*\\b$klasse\\b[^"]*"[^>]*>',
  caseSensitive: false,
);

/// Was in HTML wie eine Marke aussehen kann, aber Text ist: Kommentare und
/// Elemente mit reinem Text.
final _keineMarken = RegExp(
  r'<!--[\s\S]*?-->|'
  r'<(script|style|textarea|title|iframe|xmp)\b[\s\S]*?</\1\s*>',
  caseSensitive: false,
);

/// Elemente ohne schließende Marke.
const _ohneEnde = {
  'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', //
  'meta', 'param', 'source', 'track', 'wbr',
};

/// Elemente, vor denen ein offener Absatz von selbst endet.
final _beendetAbsatz = RegExp(
  r'^(address|article|aside|blockquote|details|div|dl|fieldset|figure|footer|'
  r'form|h[1-6]|header|hr|main|nav|ol|p|pre|section|table|ul)$',
);

typedef _Offen = ({String name, int start, int ende});

/// Die Elemente, die am Ende von [html] offen sind, und ob [html] eines
/// schließt, das darin nicht beginnt; `null`, wenn ein Block von STACK oder ein
/// Zweig darin für sich nicht ausgeglichen ist: Welches HTML daraus wird,
/// entscheidet erst STACK.
({List<_Offen> offen, bool schliesstFremdes})? _offeneMarken(String html) {
  final marken = ohneStack(html)
      .replaceAllMapped(_keineMarken, (m) => ' ' * m[0]!.length);
  final offen = <_Offen>[];
  var schliesstFremdes = false;
  final beginn = <(int, _Offen?)>[];
  final bloecke = blockMarken(html);
  var b = 0;
  bool ausgeglichenBis(int stelle) {
    for (; b < bloecke.length && bloecke[b].start < stelle; b++) {
      final jetzt = (offen.length, offen.lastOrNull);
      if (bloecke[b].art == BlockArt.anfang) {
        beginn.add(jetzt);
      } else if (beginn.isNotEmpty) {
        final anfang = bloecke[b].art == BlockArt.ende
            ? beginn.removeLast()
            : beginn.last;
        if (anfang != jetzt) return false;
      }
    }
    return true;
  }

  for (final m in _marke.allMatches(marken)) {
    if (!ausgeglichenBis(m.start)) return null;
    final name = m[2]!.toLowerCase();
    if (m[1] == '/') {
      final i = offen.lastIndexWhere((o) => o.name == name);
      if (i >= 0) {
        offen.length = i;
      } else {
        schliesstFremdes = true;
      }
      continue;
    }
    if (offen.lastOrNull?.name == 'p' && _beendetAbsatz.hasMatch(name)) {
      offen.removeLast();
    }
    if (!_ohneEnde.contains(name) && !m[3]!.trimRight().endsWith('/')) {
      offen.add((name: name, start: m.start, ende: m.end));
    }
  }
  if (!ausgeglichenBis(html.length)) return null;
  return (offen: offen, schliesstFremdes: schliesstFremdes);
}

/// Hängt es von einem Block von STACK ab, welche Elemente am Ende von [html]
/// offen sind?
bool haengtVonStackAb(String html) => _offeneMarken(html) == null;

/// Schließt [html] ein Element, das darin nicht beginnt, oder kann es das je nach
/// Zweig eines Blocks von STACK?
bool schliesstFremdes(String html) =>
    _offeneMarken(html)?.schliesstFremdes ?? true;

/// [html], der Anfang eines längeren Texts, mit dem Ende der Elemente, die an
/// der Schnittstelle noch offen sind. Ein offenes Element, in dem noch nichts
/// steht, fällt weg: Es gehörte dem Teil dahinter. Ausgeglichenes HTML bleibt
/// zeichengleich, ebenso eines, bei dem es von einem Block von STACK abhängt.
String ausgeglichen(String html) {
  final offen = _offeneMarken(html)?.offen;
  if (offen == null || offen.isEmpty) return html;
  var bis = html.length;
  while (offen.isNotEmpty &&
      html.substring(offen.last.ende, bis).trim().isEmpty) {
    bis = offen.removeLast().start;
  }
  return html.substring(0, bis).trimRight() +
      [for (final o in offen.reversed) '</${o.name}>'].join();
}
