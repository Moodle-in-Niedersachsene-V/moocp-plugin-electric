// Rahmen und Papierfassung eines Elements im Quelltext einer Seite: finden, wie
// auch immer Lehrkraft und Editor von Moodle ihn geschrieben haben, und nur sie
// ersetzen.
import 'package:elektro/core/moodle/druck_fassung.dart';
import 'package:elektro/core/moodle/element_datei.dart';
import 'package:elektro/core/moodle/element_rahmen.dart';
import 'package:elektro/core/moodle/seiten_stelle.dart';
import 'package:test/test.dart';

const _entwurf = 'https://moodle.example/draftfile.php/5/user/draft/123/';

/// Ein Element, wie die Erzeuger es liefern; [was] unterscheidet die Fassungen.
ElementDatei _element(
  String stamm, {
  String? text = '<p>Feld.</p>',
  String was = 'neu',
  bool export = false,
  bool vollbild = false,
}) => ElementDatei(
  dateiname: '$stamm.html',
  html: '',
  rahmen: rahmenFuer(
    '$stamm.html',
    'Titel $was',
    herunterladen: export,
    vollbild: vollbild,
  ),
  herunterladen: export,
  vollbild: vollbild,
  abgabe: false,
  papierfassung: druckBlock([
    '<p><strong>Bauteile</strong></p>',
    '<p><img src="${dateiAdresse('$stamm-bauteile.svg')}" alt="Bogen"></p>',
    '<p>Tabelle</p>',
  ], aufgabentextHtml: text),
  dateien: const {},
);

SeitenStelle _suche(
  String html, {
  String datei = 'a.html',
  bool export = false,
  bool vollbild = false,
}) => SeitenStelle.suche(
  {'page': html},
  datei,
  herunterladen: export,
  vollbild: vollbild,
);

Matcher _unklar(String grund) => throwsA(
  isA<StelleUnklar>().having((f) => f.grund, 'grund', contains(grund)),
);

void main() {
  final neu = _element('a');
  final papier = neu.papierfassung;

  group('findet den Rahmen', () {
    for (final (was, rahmen) in [
      (
        'mit Platzhalter',
        '<iframe sandbox="allow-scripts" src="@@PLUGINFILE@@/a.html">',
      ),
      (
        'im Entwurfsbereich',
        '<iframe sandbox="allow-scripts" src="${_entwurf}a.html">',
      ),
      (
        'mit Parametern und &amp;',
        '<iframe sandbox="allow-scripts" src="${_entwurf}a.html?x=1&amp;time=2">',
      ),
      (
        'mit anderer Reihenfolge und einfachen Anführungszeichen',
        "<iframe  title='x > y'\n src = '${_entwurf}a.html'  sandbox='allow-scripts'\t>",
      ),
      (
        'groß geschrieben',
        '<IFRAME SANDBOX="allow-scripts" SRC="@@PLUGINFILE@@/a.html">',
      ),
      (
        'ohne Anführungszeichen',
        '<iframe sandbox=allow-scripts src=@@PLUGINFILE@@/a.html>',
      ),
    ]) {
      test(was, () {
        final alt = '<p>vor</p>$rahmen</iframe>$papier<p>nach</p>';
        final html = _suche(alt).ersetze(neu, feldText: 'Feld.').html;
        expect(html, startsWith('<p>vor</p><'));
        expect(html, contains('src="@@PLUGINFILE@@/a.html"'));
        expect(html, contains('sandbox="allow-scripts"'));
        expect(html, contains('class="w-100 border-0 ab-nicht-drucken"'));
        expect(html, endsWith('</iframe>$papier<p>nach</p>'));
      });
    }

    test('mit Umlaut und Leerzeichen, kodiert oder nicht', () {
      final element = _element('Mühle 1');
      for (final name in ['M%C3%BChle%201', 'Mühle 1', 'M&uuml;hle&#32;1']) {
        final alt =
            '<iframe sandbox="allow-scripts" src="$_entwurf$name.html"></iframe>'
            '<div class="ab-nur-drucken"><p><strong>Bauteile</strong></p>'
            '<img src="$_entwurf$name-bauteile.svg"></div>';
        final html = _suche(
          alt,
          datei: 'Mühle 1.html',
        ).ersetze(element, feldText: 'Feld.').html;
        expect(html, contains('src="@@PLUGINFILE@@/M%C3%BChle%201.html"'));
      }
    });

    test('nicht in Kommentar, Skript oder anderem Rahmen', () {
      final alt =
          '<!-- ${neu.rahmen} --><script>"${neu.rahmen}"</script>'
          '<iframe src="https://video.example/a.html">${neu.rahmen}</iframe>';
      expect(rahmenZu(alt, 'a.html'), isEmpty);
      expect(rahmenZu('$alt${neu.rahmen}', 'a.html'), hasLength(1));
    });
  });

  test('ein Behälter um die Papierfassung lässt keine offene Marke zurück', () {
    final alt =
        '${neu.rahmen}<div class="ab-nur-drucken"><div class="box">'
        '<p>Eigener Text.</p><p><strong>Bauteile</strong></p>'
        '<img src="@@PLUGINFILE@@/a-bauteile.svg"></div></div><p>nach</p>';
    final html = _suche(alt).ersetze(neu, feldText: 'Feld.').html;
    expect(html, contains('<div class="box"><p>Eigener Text.</p></div>'));
    expect(
      RegExp(r'<div\b').allMatches(html).length,
      '</div>'.allMatches(html).length,
    );
  });

  test('alles Übrige bleibt Zeichen für Zeichen', () {
    const rahmen =
        '<iframe style="border:0" height="1200" title="Mein &bdquo;Titel&ldquo;" '
        'src="${_entwurf}a.html" sandbox="allow-scripts" class="alt" '
        'data-x="1"></iframe>';
    final anderes = _element('a-2', was: 'anderes').ausschnitt;
    final vor =
        '<h3>Übung</h3>\r\n<p>Text &nbsp; &amp; <img src="${_entwurf}foto.png"></p>'
        '<iframe src="https://video.example/v"></iframe>\n$anderes\n<p>';
    const zwischen = '</p>\n<p>zwischen</p>\n';
    const nach = '\n<p>nach</p>  ';
    final (:html, :hinweise) = _suche('$vor$rahmen$zwischen$papier$nach')
        .ersetze(neu, feldText: 'Feld.');
    expect(
      html,
      '$vor<iframe style="border:0" height="1200" '
      'title="Mein &bdquo;Titel&ldquo;" src="@@PLUGINFILE@@/a.html" '
      'sandbox="allow-scripts" class="w-100 border-0 ab-nicht-drucken" '
      'data-x="1"></iframe>$zwischen$papier$nach',
    );
    expect(hinweise.single.satz, contains('nur im Druck'));
  });

  test('die Papierfassung darf auch vor dem Rahmen stehen', () {
    final html = _suche('$papier\n${neu.rahmen}!')
        .ersetze(neu, feldText: 'Feld.')
        .html;
    expect(html, '$papier\n${neu.rahmen}!');
  });

  group('Papierfassung', () {
    String mit(String block) => '${neu.rahmen}\n$block';

    test('Aufgabentext, der nur hier steht, bleibt', () {
      final alt = _element('a', text: '<p dir="ltr">Feld.</p>').papierfassung;
      for (final erzeugt in [neu, _element('a', text: null)]) {
        final (:html, :hinweise) = _suche(mit(alt))
            .ersetze(erzeugt, feldText: 'Feld.');
        expect(html, mit(alt));
        expect(hinweise.single.satz, contains('nur im Druck'));
      }
    });

    test('Aufgabentext, der auch darüber gedruckt wird, entfällt', () {
      final ohne = _element('a', text: null);
      final anderes = _element('b').ausschnitt;
      for (final darueber in [
        '<h3>Auftrag</h3><p dir="ltr">Feld.</p>',
        '<p>Feld.</p>\n$anderes\n',
      ]) {
        final (:html, :hinweise) = _suche('$darueber${mit(papier)}')
            .ersetze(ohne, feldText: 'Feld.');
        expect(html, '$darueber${mit(ohne.papierfassung)}');
        expect(hinweise.single.satz, contains('ein zweites Mal'));
      }
      for (final darueber in [
        '',
        '<p>Feld. Und mehr.</p>',
        '<div class="d-print-none"><p>Feld.</p></div>',
        '<details><summary>Auftrag</summary><p>Feld.</p></details>',
        '<div style="display: none"><p>Feld.</p></div>',
        '<details><summary>Hilfe</summary>Ja.</details><p>Feld.</p>',
        '<p class="lead">Feld.</p>',
        for (final klasse in [
          'accesshide',
          'invisible',
          'noprint',
          'no-print',
          'offcanvas offcanvas-end',
          'dropdown-menu',
        ])
          '<div class="$klasse"><p>Feld.</p></div>',
        '<template><p>Feld.</p></template>',
        '<textarea><p>Feld.</p></textarea>',
        anderes,
      ]) {
        final (:html, :hinweise) = _suche('$darueber${mit(papier)}')
            .ersetze(ohne, feldText: 'Feld.');
        expect(html, '$darueber${mit(papier)}', reason: darueber);
        expect(
          hinweise.single.satz,
          contains(
            darueber.isEmpty || darueber == anderes
                ? 'nur im Druck'
                : 'vielleicht doppelt',
          ),
          reason: darueber,
        );
      }
      // Darunter zählt nicht: Lernende lesen den Text dort nicht zuerst.
      expect(
        _suche('${mit(papier)}<p>Feld.</p>')
            .ersetze(ohne, feldText: 'Feld.')
            .html,
        '${mit(papier)}<p>Feld.</p>',
      );
    });

    test('Überschrift und Bild dürfen in einem Absatz stehen', () {
      final zusammen = papier.replaceFirst(
        '</strong></p>\n<p><img',
        '</strong><br><img',
      );
      expect(zusammen, isNot(papier));
      final (:html, :hinweise) = _suche(mit(zusammen))
          .ersetze(neu, feldText: 'Feld.');
      expect(html, mit(papier));
      expect(hinweise.single.satz, contains('nur im Druck'));
    });

    test('abweichender Aufgabentext bleibt', () {
      const text =
          '<p>Anders <img src="${_entwurf}foto.png"></p>\n'
          '<p><strong>Bauteile</strong></p><p>stehen unten.</p>';
      final alt = _element('a', text: text).papierfassung;
      final (:html, :hinweise) = _suche(mit(alt))
          .ersetze(neu, feldText: 'Feld.');
      expect(html, mit(alt));
      expect(hinweise, hasLength(2));
      expect(hinweise.first.satz, contains('nur im Druck'));
      expect(hinweise.last.satz, contains('unverändert geblieben'));
    });

    test('entfernter Aufgabentext bleibt entfernt', () {
      final alt = _element('a', text: null).papierfassung;
      final (:html, :hinweise) = _suche(mit(alt))
          .ersetze(neu, feldText: 'Feld.');
      expect(html, mit(alt));
      expect(hinweise, isEmpty);
    });

    test('sonst abweichender Inhalt ist ersetzt und wird genannt', () {
      final alt = papier
          .replaceFirst('<p>Tabelle</p>', '<p>Tabelle, von mir ergänzt</p>')
          .replaceFirst('<div class="ab-loesungsplatz-2"></div>', '');
      final (:html, :hinweise) = _suche(mit(alt))
          .ersetze(neu, feldText: 'Feld.');
      expect(html, mit(papier));
      expect(hinweise, hasLength(3));
      expect(hinweise[1].ausMoodle, contains('von mir ergänzt'));
      expect(hinweise.last.satz, contains('6 statt 5'));
    });

    test('Schreibweise des Editors von Moodle ist keine Abweichung', () {
      final alt = papier
          .replaceAll('></div>', '>&nbsp;</div>')
          .replaceAll('<p>', '<p dir="ltr">')
          .replaceAll('\n', '\r\n\r\n')
          .replaceAll('@@PLUGINFILE@@/', _entwurf);
      final (:html, :hinweise) = _suche(mit(alt))
          .ersetze(neu, feldText: 'Feld.');
      expect(
        html,
        mit(papier.replaceFirst('<p>Feld.</p>', '<p dir="ltr">Feld.</p>')),
      );
      expect(hinweise.single.satz, contains('nur im Druck'));
    });
  });

  group('braucht die KI', () {
    void fall(String was, String html, String grund) =>
        test(was, () => expect(() => _suche(html), _unklar(grund)));

    fall('Rahmen fehlt', papier, 'Rahmen des Elements fehlt');
    fall('Rahmen doppelt', '${neu.rahmen}${neu.rahmen}$papier', '2-mal');
    fall('Papierfassung fehlt', neu.rahmen, 'Papierfassung des Elements fehlt');
    fall('Papierfassung doppelt', '${neu.rahmen}$papier$papier', '2-mal');
    fall(
      'nur verlinkt',
      '<a href="@@PLUGINFILE@@/a.html">a</a>',
      'nicht mit einem Rahmen',
    );
    fall(
      'Rahmen zeigt auf eine Datei anderswo',
      '<iframe sandbox="allow-scripts" '
          'src="https://moodle.example/pluginfile.php/7/mod_page/content/1/a.html">'
          '</iframe>',
      'nicht mit einem Rahmen',
    );
    fall(
      'Rahmen in der Papierfassung',
      papier.replaceFirst('<p>Feld.</p>', neu.rahmen),
      'in seiner Papierfassung',
    );
    fall(
      'Papierfassung nicht geschlossen',
      '${neu.rahmen}${papier.substring(0, papier.length - '</div>'.length)}',
      'verändert',
    );
    fall(
      'Überschrift der Papierfassung fehlt',
      '${neu.rahmen}'
          '${papier.replaceFirst('<p><strong>Bauteile</strong></p>', '')}',
      'verändert',
    );
    for (final fremd in [
      '<img src="${_entwurf}foto.png">',
      '<a href="https://example.org">x</a>',
      '<img src="${_entwurf}b-bauteile.svg">',
      '<svg width="9"></svg>',
      '<object data="x.pdf"></object>',
      '<span style="background:url(${_entwurf}foto.png)"></span>',
      '<img src="${_entwurf}a-bauteile.svg" srcset="${_entwurf}foto.png 2x">',
    ]) {
      fall(
        'fremder Inhalt $fremd',
        '${neu.rahmen}${papier.replaceFirst('Tabelle', fremd)}',
        'nicht von ihm stammen',
      );
    }
    for (final (was, alt, statt) in [
      ('mehr Rechte', 'allow-scripts', 'allow-scripts allow-same-origin'),
      (
        'Herunterladen ohne Schalter',
        'allow-scripts',
        'allow-scripts allow-downloads',
      ),
      ('keine Abschottung', 'sandbox="allow-scripts"', ''),
      (
        'Vollbild ohne Schalter',
        'class=',
        'allowfullscreen="allowfullscreen" class=',
      ),
      ('allow', 'class=', 'allow="fullscreen" class='),
    ]) {
      fall(
        'Rechte: $was',
        '${neu.rahmen.replaceFirst(alt, statt)}$papier',
        'andere Rechte',
      );
    }
    fall(
      'srcdoc',
      '${neu.rahmen.replaceFirst('class=', 'srcdoc="x" class=')}$papier',
      'nicht erkennt',
    );

    test('Schalter ohne die Rechte am Rahmen', () {
      final html = '${neu.rahmen}$papier';
      expect(() => _suche(html, export: true), _unklar('andere Rechte'));
      expect(() => _suche(html, vollbild: true), _unklar('andere Rechte'));
    });

    test('Rahmen und Papierfassung in verschiedenen Feldern', () {
      expect(
        () => SeitenStelle.suche(
          {'introeditor': neu.rahmen, 'activityeditor': papier},
          'a.html',
          herunterladen: false,
          vollbild: false,
        ),
        _unklar('verschiedenen Feldern'),
      );
    });

    test('je ein Rahmen in zwei Feldern', () {
      final html = '${neu.rahmen}$papier';
      expect(
        () => SeitenStelle.suche(
          {'introeditor': html, 'activityeditor': html},
          'a.html',
          herunterladen: false,
          vollbild: false,
        ),
        _unklar('2-mal'),
      );
    });
  });

  test('mehr Rechte passen, wenn die Schalter sie vorsehen', () {
    final element = _element('a', export: true, vollbild: true);
    final html = element.ausschnitt
        .replaceFirst('allowfullscreen', 'allowfullscreen="allowfullscreen"')
        .replaceFirst(
          'allow-scripts allow-downloads',
          'allow-downloads  allow-scripts',
        );
    expect(
      _suche(
        html,
        export: true,
        vollbild: true,
      ).ersetze(element, feldText: 'Feld.').html,
      element.ausschnitt.replaceFirst(
        'allowfullscreen',
        'allowfullscreen="allowfullscreen"',
      ),
    );
  });

  test('verweistAuf kennt Rahmen, Verweis und Papierfassung', () {
    expect(verweistAuf({'page': neu.rahmen}, 'a.html'), isTrue);
    expect(verweistAuf({'x': '', 'page': papier}, 'a.html'), isTrue);
    expect(
      verweistAuf({'page': '<a href="${_entwurf}a.html">a</a>'}, 'a.html'),
      isTrue,
    );
    expect(verweistAuf({'page': neu.ausschnitt}, 'b.html'), isFalse);
  });
}
