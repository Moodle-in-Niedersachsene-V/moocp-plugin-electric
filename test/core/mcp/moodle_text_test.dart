// Der Text einer Seite um ein Element, wie moocp sie in den Arbeitsordner legt:
// `<feld>.html` ist der Quelltext aus dem Formular von Moodle, mit Adressen auf
// dessen Entwurfsbereich.
import 'dart:io';

import 'package:elektro/core/mcp/moodle_text.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory ordner;

  setUp(() => ordner = Directory.systemTemp.createTempSync('elektro_text_'));
  tearDown(() => ordner.deleteSync(recursive: true));

  String seite(String basis) =>
      '<p>Zeichne.</p>\n'
      '<p><iframe title="A" src="${basis}a.html" sandbox="allow-scripts"></iframe></p>\n'
      '<div class="ab-nur-drucken d-none d-print-block">\n<p>Gedruckt.</p>\n'
      '<p><strong>Bauteile</strong></p>\n'
      '<p><img src="${basis}a-bauteile.svg" alt=""></p>\n</div>';

  void lege(String feld, String html) =>
      File(p.join(ordner.path, '$feld.html')).writeAsStringSync(html);

  for (final (was, basis) in [
    ('Platzhalter', '@@PLUGINFILE@@/'),
    (
      'Entwurfsadressen',
      'https://moodle.example/schule/draftfile.php/5/user/draft/123/',
    ),
  ]) {
    test('seitentext findet Rahmen und Papierfassung mit $was', () {
      lege('page', seite(basis));
      final text = seitentext(ordner.path, 'a.html');
      expect(text, isNotNull);
      expect(text!.vorEditor, startsWith('<p>Zeichne.</p>'));
      expect(text.druck, '<p>Gedruckt.</p>');
    });
  }

  test('seitentext nimmt die Papierfassung des Elements, nicht die eines '
      'anderen', () {
    const basis = '@@PLUGINFILE@@/';
    lege('page', '<iframe src="${basis}b.html"></iframe>\n${seite(basis)}');
    expect(seitentext(ordner.path, 'b.html')!.druck, isNull);
    expect(seitentext(ordner.path, 'a.html')!.druck, '<p>Gedruckt.</p>');
    expect(seitentext(ordner.path, 'c.html'), isNull);
  });

  group('der Rahmen in einem Absatz oder Behälter des Editors von Moodle', () {
    const rahmen =
        '<iframe src="@@PLUGINFILE@@/a.html" sandbox="allow-scripts"></iframe>';
    const papier =
        '<div class="ab-nur-drucken">\n<p>Zeichne.</p>\n'
        '<p><strong>Bauteile</strong></p>\n'
        '<p><img src="@@PLUGINFILE@@/a-bauteile.svg" alt=""></p>\n</div>';

    String hinweis(String html, {String feld = 'Zeichne.'}) {
      lege('page', html);
      final element = File(p.join(ordner.path, 'dateien', 'a.html'))
        ..createSync(recursive: true);
      return elementLeseHinweis(element.path, feld);
    }

    for (final (was, vorn, hinten) in [
      ('frei', '<p>Zeichne.</p>\n', ''),
      ('eigener Absatz', '<p>Zeichne.</p>\r\n<p>', '</p>'),
      ('mit Attributen', '<p>Zeichne.</p>\n<p dir="ltr" style="x">', '</p>'),
      ('mit Umbruch', '<p>Zeichne.</p>\n<p><br>', '</p>'),
      ('verschachtelt', '<p>Zeichne.</p><div><p><span>', '</span></p></div>'),
      ('im Absatz des Texts', '<p>Zeichne. ', '</p>'),
    ]) {
      test('$was: der Text entspricht dem Feld', () {
        final html = '$vorn$rahmen$hinten\n$papier';
        expect(hinweis(html), contains('entspricht dem Feld'));
        expect(hinweis(html), isNot(contains('weicht')));
        expect(hinweis(html, feld: 'Anders.'), contains('weicht vom Feld'));
      });
    }

    test('der Text der Druckfassung bleibt ausgeglichen', () {
      lege(
        'page',
        '$rahmen<div class="ab-nur-drucken"><div class="box">'
            '<p>Eigener Text.</p><p><strong>Bauteile</strong></p>'
            '<img src="@@PLUGINFILE@@/a-bauteile.svg"></div></div>',
      );
      expect(
        seitentext(ordner.path, 'a.html')!.druck,
        '<div class="box"><p>Eigener Text.</p></div>',
      );
    });
  });
}
