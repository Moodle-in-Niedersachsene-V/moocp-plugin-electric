// Der Leser für die XML aus Moodle: Teile mit ihrer Stelle, und nichts in CDATA,
// Kommentaren oder Attributwerten zählt als Marke.
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/stack/xml_teile.dart';
import 'package:test/test.dart';

void main() {
  test('Elemente und Kommentare mit ihrer Stelle', () {
    const xml =
        '<?xml version="1.0"?>\n<quiz>\n<!-- question: 5  -->\n'
        '<question type="stack"><a>1</a><leer/><a x="/">2</a></question></quiz>';
    final quiz = xmlTeile(xml).single;
    expect(quiz.kinder.map((k) => k.name), [null, 'question']);
    expect(quiz.kinder.first.roh, '<!-- question: 5  -->');
    final frage = quiz.kinder.last;
    expect(frage.attribut('type'), 'stack');
    expect(frage.elemente('a').map((a) => a.text), ['1', '2']);
    expect(frage.element('leer')!.text, '');
    expect(frage.element('leer')!.roh, '<leer/>');
    expect(frage.element('b'), isNull);
  });

  test('Marken in CDATA, Kommentaren und Attributen zählen nicht', () {
    const inhalt = 'a</text></question><input>"\' <!-- &amp; ';
    const xml =
        '<question><!-- </question> --><text><![CDATA[$inhalt]]></text>'
        '<file name="a>b"/></question>';
    final frage = xmlTeile(xml).single;
    expect(frage.ende, xml.length);
    expect(frage.element('text')!.text, inhalt);
    expect(frage.element('file')!.attribut('name'), 'a>b');
  });

  test('Text: Zeichenreferenzen, geteiltes CDATA, Einrückung daneben', () {
    String text(String inhalt) => xmlTeile('<t>$inhalt</t>').single.text;
    expect(
      text('a &lt;b&gt; &amp;amp; &#228;&#xe4; &nbsp;'),
      'a <b> &amp; ää &nbsp;',
    );
    expect(text('\n  <![CDATA[ x ]]>\n'), ' x ');
    expect(text(alsCdata('a]]>b]]>')), 'a]]>b]]>');
    expect(text(' a '), ' a ');
  });

  test('unpassende Marken werden gemeldet', () {
    for (final xml in [
      '<a><b></a>',
      '<a>',
      '</a>',
      '<a><![CDATA[x</a>',
      '<a><!-- x</a>',
      '<a',
    ]) {
      expect(() => xmlTeile(xml), throwsA(isA<FormatFehler>()), reason: xml);
    }
  });
}
