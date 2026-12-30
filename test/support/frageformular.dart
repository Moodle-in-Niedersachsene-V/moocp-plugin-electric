/// Was der Texteditor von Moodle (TinyMCE) aus Fragetext und allgemeinem
/// Feedback macht, wenn jemand die Frage im Frageformular speichert, nachgebildet
/// an einer Frage der Engine 1 vor und nach dem Speichern.
///
/// Den Code eines Blocks `[[jsxgraph]]` hält der Editor für Text einer
/// HTML-Seite: Leerraum fällt zu einem Leerzeichen zusammen, `&`, `<` und `>`
/// stehen maskiert, und was wie ein Tag aussieht, verschwindet oder wird
/// umgebaut. Steht der Block in keinem Behälter, bekommt er einen Absatz.
library;

final _block = RegExp(
  r'(<div[^>]*>)?(\[\[jsxgraph [^\]]*\]\])([\s\S]*?)(\[\[/jsxgraph\]\])',
);

String speichereImFormular(String html) {
  final aus = StringBuffer();
  var ab = 0;
  for (final m in _block.allMatches(html)) {
    aus.write(_seite(html.substring(ab, m.start)));
    final imAbsatz = m[1] == null;
    final code = _code(m[3]!, imAbsatz: imAbsatz);
    aus.write(
      imAbsatz ? '<p>${m[2]}$code${m[4]}</p>' : '${m[1]}${m[2]}$code${m[4]}',
    );
    ab = m.end;
  }
  aus.write(_seite(html.substring(ab)));
  return aus.toString();
}

/// Die Felder einer Frage, die im Formular einen eigenen Texteditor haben, je
/// als Name des Elements, das `<text>` enthält.
const textfelderImFormular = [
  'questiontext',
  'generalfeedback',
  'specificfeedback',
  'questiondescription',
  'prtcorrect',
  'prtpartiallycorrect',
  'prtincorrect',
  'truefeedback',
  'falsefeedback',
];

/// Ein Textfeld ohne Block: Absätze in eigenen Zeilen, bloßer Text als Absatz.
String speichereTextfeld(String html) => html.isEmpty || html.startsWith('<')
    ? html.replaceAll('</p><p>', '</p>\n<p>')
    : '<p>$html</p>';

final _tag = RegExp(
  // Ein `<` vor etwas anderem ist auch in HTML nur ein Zeichen.
  r'<(title|style)>[\s\S]*?</\1>|<(?=[A-Za-z/!])(/?)([A-Za-z][\w-]*)?[^>]*>',
);

String _code(String code, {required bool imAbsatz}) {
  final aus = StringBuffer();
  void block(String html, {bool eigeneZeile = false}) => aus.write(
    imAbsatz
        ? '</p>\n$html\n<p>'
        : eigeneZeile
        ? '\n$html\n'
        : html,
  );
  var ab = 0;
  for (final m in _tag.allMatches(code)) {
    if (m.start < ab) continue;
    aus.write(_text(code.substring(ab, m.start)));
    ab = m.end;
    final name = m[3];
    if (name == 'div' || name == 'svg') {
      final ende = code.indexOf('</$name>', m.end);
      if (m[2] == '' && ende >= 0) {
        ab = ende + name!.length + 3;
        block(code.substring(m.start, ab), eigeneZeile: name == 'div');
      }
    } else if (m[2] == '/' && name == null) {
      block('<!--${code.substring(m.start + 2, m.end - 1)}-->');
    }
  }
  aus.write(_text(code.substring(ab)));
  return aus.toString();
}

String _text(String code) => code
    .replaceAll('&quot;', '"')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll(RegExp(r'[ \t\r\n]+'), ' ');

/// Der Teil außerhalb der Blöcke: Attribute eines Bilds in anderer Reihenfolge,
/// ein geschütztes Leerzeichen in leeren Kästen und Zellen, jede Zelle in ihrer
/// eigenen Zeile.
String _seite(String html) => html
    .replaceAllMapped(
      RegExp('<img (src="[^"]*" alt="[^"]*") (class="[^"]*" style="[^"]*")>'),
      (m) => '<img ${m[2]} ${m[1]}>',
    )
    .replaceAllMapped(
      RegExp(r'(<(td|div class="ab-loesungsplatz[^"]*")>)(</(?:td|div)>)'),
      (m) => '${m[1]}\u00a0${m[3]}',
    )
    .replaceAllMapped(
      RegExp('(</t[hdr]>|</?t(?:head|body|r)>)(?=<)'),
      (m) => '${m[1]}\n',
    );
