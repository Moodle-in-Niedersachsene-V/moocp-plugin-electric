// Der Text über dem Editor: aus dem Feld `aufgabentext` erzeugt, in Moodle
// wiedererkannt.
import 'package:elektro/core/moodle/aufgabentext.dart';
import 'package:test/test.dart';

void main() {
  group('aufgabentextAlsHtml', () {
    test('ohne Umbruch ein Absatz, maskiert', () {
      expect(
        aufgabentextAlsHtml('S1 < S2 & "Halt"'),
        '<p>S1 &lt; S2 &amp; &quot;Halt&quot;</p>',
      );
    });

    test('Leerzeile: neuer Absatz; einzelner Umbruch: neue Zeile', () {
      expect(
        aufgabentextAlsHtml('Erstens.\r\nZweitens.\n \n\nDrittens.\n'),
        '<p>Erstens.<br>Zweitens.</p>\n<p>Drittens.</p>',
      );
    });

    test('leeres und fehlendes Feld: ein leerer Absatz', () {
      expect(aufgabentextAlsHtml(''), '<p></p>');
      expect(aufgabentextAlsHtml(null), '<p></p>');
    });
  });

  group('entsprichtFeld', () {
    const feld = 'Die Mühle läuft.\nS0 schaltet aus.\n\nEin "Halt" <jetzt>.';

    test('der erzeugte Text, auch so, wie Moodle ihn speichert', () {
      expect(entsprichtFeld(aufgabentextAlsHtml(feld), feld), isTrue);
      expect(
        entsprichtFeld(
          '<p dir="ltr">Die M&uuml;hle l&auml;uft.<br />\r\n'
          'S0 schaltet&nbsp;aus.</p>\r\n<p>&nbsp;</p>\r\n'
          '<p dir="ltr">Ein "Halt" &lt;jetzt&gt;.<br></p>',
          feld,
        ),
        isTrue,
      );
    });

    test('ein Absatz mit dem ganzen Feld, wie in älteren Fragen', () {
      expect(entsprichtFeld('<p>a\n\nb &amp; c</p>', 'a\n\nb & c'), isTrue);
      expect(entsprichtFeld('<p>a & b</p>', 'a & b'), isTrue);
    });

    test('geänderter Wortlaut oder Aufbau ist nicht der erzeugte Text', () {
      for (final html in [
        '<p>Die Mühle steht.</p>',
        '${aufgabentextAlsHtml(feld)}<p>Zusatz</p>',
        aufgabentextAlsHtml(feld).replaceFirst('läuft', '<b>läuft</b>'),
        aufgabentextAlsHtml(feld).replaceFirst('<p>', '<p style="x">'),
      ]) {
        expect(entsprichtFeld(html, feld), isFalse, reason: html);
      }
    });
  });

  test('htmlAlsLesetext: Absätze, Tabellen, Bilder, gekürzt', () {
    expect(
      htmlAlsLesetext(
        '<p>Die&nbsp;Anlage</p><p><img src="x" alt="Schema"></p>'
        '<table><tr><td>S1</td><td>Ein</td></tr></table>',
      ),
      'Die Anlage\n[Bild: Schema]\nS1 | Ein |',
    );
    expect(
      htmlAlsLesetext('<p>${'a' * 20}</p>', hoechstens: 5),
      contains('gekürzt'),
    );
  });
}
