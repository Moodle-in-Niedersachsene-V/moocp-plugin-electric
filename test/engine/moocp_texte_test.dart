// Was von einer Meldung von moocp im Bericht steht.
import 'package:elektro/features/engine/data/moocp_texte.dart';
import 'package:test/test.dart';

void main() {
  String kurz(String text) => kurzeMeldung(text, const [r'C:\Users\max\moocp']);

  group('absolute Pfade fehlen ganz', () {
    for (final pfad in [
      r'C:\Users\Max Mustermann\Documents\x.xml',
      r'C:\Users\Max Mustermann\Eigene Dateien\Neuer Ordner (2)\x y.xml',
      'c:/Users/Max Mustermann/moocp/x.xml',
      r'\\server\Max Mustermann\x.xml',
      r'\\?\C:\Users\Max Mustermann\x.xml',
      '//server/Max Mustermann/x.xml',
      '/home/Max Mustermann/moocp/x.xml',
      '/Users/max/x',
      '~/Mustermann/x',
      'file:///C:/Users/Max%20Mustermann/x.xml',
      r'%USERPROFILE%\Mustermann\x.xml',
    ]) {
      for (final (text, erwartet) in [
        (pfad, '(Pfad)'),
        ('Kein Zugriff auf $pfad', 'Kein Zugriff auf (Pfad)'),
        (
          'Kein Zugriff auf „$pfad“: gesperrt.',
          'Kein Zugriff auf „(Pfad)“: gesperrt.',
        ),
        ('Datei ($pfad)', 'Datei ((Pfad)'),
        ('Fehlt: $pfad\nBitte neu lesen.', 'Fehlt: (Pfad) Bitte neu lesen.'),
      ]) {
        test(text.replaceAll('\n', ' | '), () => expect(kurz(text), erwartet));
      }
    }

    test('im Zweifel geht der Satz dahinter mit verloren', () {
      expect(
        kurz(r'Weg: C:\Users\Max Mustermann\x ist gesperrt. Moment!'),
        'Weg: (Pfad)',
      );
    });
  });

  test('was im Arbeitsordner liegt, steht ohne dessen Pfad da', () {
    expect(
      kurz(
        r'Kein Zugriff auf c:\users\max\moocp\cm-1. Und C:/Users/max/moocp/cm-2.',
      ),
      'Kein Zugriff auf cm-1. Und cm-2.',
    );
  });

  test('ein Ordner, der nur so anfängt wie der Arbeitsordner, ist fremd', () {
    expect(kurz(r'Weg: C:\Users\max\moocp-alt\x'), 'Weg: (Pfad)');
  });

  test('eine Adresse in Moodle bleibt samt dem Satz dahinter', () {
    const text =
        'Moodle antwortet mit 404 auf /course/modedit.php?update=5. '
        'Der Ausgang ist unklar.';
    expect(kurz(text), text);
  });

  test('andere Schrägstriche bleiben', () {
    const text =
        'Und/oder 3 / 4 am 1/2, HTTP/1.1, siehe mod/quiz und '
        'https://moodle.example/mod/page/view.php?id=1: weg.';
    expect(kurz(text), text);
  });
}
