// Der Text der Lehrkraft in einer Frage aus Moodle, getrennt von Papierfassung
// und Editor: auch neben eigenen Blöcken, und nie still gekürzt.
import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/core/mcp/moodle_text.dart';
import 'package:elektro/core/mcp/werkzeug_geruest.dart';
import 'package:elektro/core/moodle/aufgabentext.dart';
import 'package:elektro/core/stack/stack_xml.dart';
import 'package:test/test.dart';

import '../../support/moodle_export.dart';

const _marke = 'ELEKTRO_TESTAUFGABE';
const _feld = 'Text.';
const _text = '<p>Text.</p>';
const _papier =
    '<div class="ab-nur-drucken d-none d-print-block">\n'
    '<p><strong>Bausteine</strong></p>\n'
    '<p><img src="@@PLUGINFILE@@/pumpe-bausteine.svg" alt="B"></p>\n'
    '<div class="ab-loesungsplatz-2"></div>\n</div>';
const _huelle = '<div class="ab-nicht-drucken">';
const _editor =
    '[[jsxgraph input-ref-ans1="ans1Ref" input-ref-ans2="ans2Ref" '
    'input-ref-ans3="ans3Ref" width="100%"]]\n'
    'var editor = "</p><div>";\n[[/jsxgraph]]';

const _eigenerBlock =
    '[[jsxgraph width="1px"]]\nfor (var i = 0; i<n; i++) { x = "<div>"; }\n'
    '[[/jsxgraph]]';
const _eigenerDruck =
    '<div class="ab-nur-drucken"><div><p>Name: ____</p></div></div>';

String _export(String fragetext, {Map<String, String> dateien = const {}}) =>
    moodleExport(
      StackFrage(
        name: 'Pumpe',
        idnummer: 'logo-pumpe',
        punkte: 4,
        beschreibung: '',
        variablen: jsonAlsKommentar(_marke, const {'titel': 'T'}),
        fragetext: fragetext,
        allgemeinesFeedback: '',
        tests: const [],
        dateien: {'pumpe-bausteine.svg': '<svg/>', ...dateien},
      ),
    );

FrageText _lies(String fragetext, {Map<String, String> dateien = const {}}) =>
    frageTextAusXml(_marke, _export(fragetext, dateien: dateien))!;

String _frage(String ueber) => '$ueber\n$_papier\n$_huelle$_editor</div>';

Textwahl _waehle(
  FrageText text, {
  String? neu,
  String Function()? altesPapier,
}) => waehleFragetext(
  text: text,
  altesFeld: () => _feld,
  altesPapier: altesPapier ?? () => _papier,
  neu: neu,
);

String _hinweis(FrageText text) =>
    frageLeseHinweis(text, _feld, 'elektro_x_frage');

/// Stehen in [html] so viele schließende wie öffnende Marken jeder Art?
void _erwarteAusgeglichen(String html) {
  final ohne = html.replaceAll(_eigenerBlock, '');
  for (final name in ['div', 'p', 'span', 'table', 'td']) {
    expect(
      RegExp('<$name\\b').allMatches(ohne).length,
      '</$name>'.allMatches(ohne).length,
      reason: '$name in $html',
    );
  }
}

void main() {
  test('ohne eigene Blöcke: alles vor der Papierfassung, sonst nichts', () {
    final t = _lies(_frage(_text));
    expect(t.html, _text);
    expect(t.uebriges, '');
    expect(t.dateien.keys, ['pumpe-bausteine.svg']);
    final wahl = _waehle(t);
    expect(wahl.html, isNull);
    expect(
      wahl.hinweis,
      'Der Text über dem Editor entsprach in Moodle dem bisherigen Feld '
      'aufgabentext und ist aus dem Feld neu geschrieben.',
    );
  });

  test('ältere Fragen ohne Papierfassung, mit und ohne Hülle', () {
    for (final frage in [
      '$_text\n$_huelle$_editor</div>',
      '$_text\n$_editor',
    ]) {
      final t = _lies(frage);
      expect(t.html, _text);
      expect(t.uebriges, '');
    }
  });

  group('eigene Blöcke über dem Editor gehören zum Text', () {
    for (final (was, block) in [
      ('eigener Zeichenblock', _eigenerBlock),
      ('eigener Druckabschnitt', _eigenerDruck),
      ('eigener Abschnitt nur am Bildschirm', '$_huelle<p>Klick.</p></div>'),
      ('mehrere', '$_eigenerDruck\n$_eigenerBlock\n$_eigenerDruck'),
    ]) {
      test(was, () {
        final ueber =
            '<p>Davor</p>\n$block\n<p>Dahinter '
            '<img src="@@PLUGINFILE@@/a.png"></p>';
        final t = _lies(_frage(ueber), dateien: {'a.png': 'x'});
        expect(t.html, ueber);
        expect(t.uebriges, '');
        final wahl = _waehle(t);
        expect(wahl.html, ueber);
        expect(wahl.dateien.single, contains('name="a.png"'));
        // Auch die neu erzeugte Frage liest sich wieder so.
        expect(_lies(_frage(wahl.html!)).html, ueber);
      });
    }

    test('ohne Papierfassung', () {
      const ueber = '$_huelle<p>Klick.</p></div>\n$_eigenerBlock\n$_text';
      expect(_lies('$ueber\n$_huelle$_editor</div>').html, ueber);
      expect(_lies('$ueber\n$_editor').html, ueber);
    });
  });

  group('ist die Stelle nicht sicher, geht nichts still verloren', () {
    for (final (was, frage, grund) in [
      ('kein Editor', '$_text\n$_papier', 'Editor'),
      (
        'zwei Editoren',
        '$_text\n$_papier\n$_editor\n$_editor',
        'nicht eindeutig',
      ),
      (
        'nur ein eigener Zeichenblock übrig',
        '$_text\n$_eigenerBlock\n$_papier',
        'nicht eindeutig',
      ),
      (
        'zweite Papierfassung',
        _frage('$_text\n$_papier\n<p>Mitte</p>'),
        'mehrfach',
      ),
      (
        'Druckabschnitt ohne Zeichnung, Papierfassung fehlt',
        '$_text\n$_eigenerDruck\n<p>Mitte</p>\n$_huelle$_editor</div>',
        'Papierfassung',
      ),
      (
        'Eingabe im Text der Lehrkraft',
        _frage('$_text<p>[[input:ans1]]</p>'),
        'Eingabe',
      ),
    ]) {
      test(was, () {
        final t = _lies(frage);
        expect(t.html, isNull);
        expect(_hinweis(t), allOf(contains(grund), contains('frage_lesen')));
        expect(
          () => _waehle(t),
          throwsA(
            isA<Anleitung>().having(
              (a) => a.meldung,
              'meldung',
              allOf(contains(grund), contains('aufgabentext')),
            ),
          ),
        );
        // Mit Parameter entsteht die Frage, und die Antwort nennt die Grenze.
        final wahl = _waehle(t, neu: '<p>Neu.</p>');
        expect(wahl.html, '<p>Neu.</p>');
        expect(wahl.hinweis, allOf(contains(grund), contains('frage_lesen')));
      });
    }
  });

  group('Inhalt unter und neben dem Editor wird genannt', () {
    for (final (was, frage, gesucht) in [
      ('Text dahinter', '${_frage(_text)}<p>Darunter.</p>', 'Darunter.'),
      (
        'eingebettetes Video dahinter',
        '${_frage(_text)}<p><iframe src="https://video.example/v"></iframe></p>',
        'https://video.example/v',
      ),
      ('eigener Block dahinter', '${_frage(_text)}$_eigenerBlock', 'var i = 0'),
      (
        'Text zwischen Papierfassung und Editor',
        '$_text$_papier<p>Dazwischen.</p>$_huelle$_editor</div>',
        'Dazwischen.',
      ),
      (
        'Text in der Hülle des Editors',
        '$_text$_papier$_huelle<p>Drinnen.</p>$_editor</div>',
        'Drinnen.',
      ),
      (
        'Text in der Hülle, ohne Papierfassung',
        '$_text$_huelle<p>Drinnen.</p>$_editor</div>',
        'Drinnen.',
      ),
    ]) {
      test(was, () {
        final t = _lies(frage);
        expect(t.html, _text);
        expect(t.uebriges, contains(gesucht));
        expect(_hinweis(t), contains(gesucht));
        expect(_waehle(t).hinweis, contains(gesucht));
      });
    }

    test('leere Absätze sind kein Inhalt', () {
      expect(
        _lies('${_frage(_text)}\r\n<p>&nbsp;</p><p><br></p>').uebriges,
        '',
      );
    });
  });

  group('ein Behälter um Text und Editor', () {
    for (final (was, vorn, hinten, erwartet) in [
      (
        'Kasten',
        '<div class="alert">$_text',
        '</div>',
        '<div class="alert">$_text</div>',
      ),
      (
        'Spalten',
        '<div class="row"><div class="col">$_text</div><div class="col">',
        '</div></div>',
        '<div class="row"><div class="col">$_text</div></div>',
      ),
      (
        'Tabelle',
        '<table><tbody><tr><td>$_text',
        '</td></tr></tbody></table>',
        '<table><tbody><tr><td>$_text</td></tr></tbody></table>',
      ),
    ]) {
      test('$was: der Text bleibt ausgeglichen, der Verlust steht da', () {
        final t = _lies('${_frage(vorn)}$hinten');
        expect(t.html, erwartet);
        expect(t.uebriges, '');
        _erwarteAusgeglichen(_waehle(t).html!);
        expect(_hinweis(t), contains('umschließt'));
        expect(_waehle(t).hinweis, contains('umschließt'));
        expect(_hinweis(t), isNot(contains('unverändert')));
        expect(_waehle(t).hinweis, isNot(contains('unverändert')));
      });
    }

    test('ohne Behälter steht nichts davon da', () {
      expect(_hinweis(_lies(_frage(_text))), isNot(contains('umschließt')));
    });
  });

  group('eigener Inhalt in der Papierfassung', () {
    String mit(String inhalt) =>
        _papier.replaceFirst('<div class="ab-l', '$inhalt<div class="ab-l');
    FrageText lies(String papier) =>
        _lies('$_text\n$papier\n$_huelle$_editor</div>');

    for (final (was, inhalt, gesucht) in [
      ('Text', '<p>Name: ____ Klasse: ____</p>', 'Name: ____ Klasse: ____'),
      ('Bild', '<p><img src="@@PLUGINFILE@@/a.png"></p>', 'a.png'),
      ('Verweis', '<a href="https://x.example/"></a>', 'https://x.example/'),
      (
        'Bild einer anderen Aufgabe',
        '<img src="@@PLUGINFILE@@/muehle-vorlage.svg">',
        'muehle-vorlage.svg',
      ),
      ('Zeichnung ohne Text', '<svg width="9"><path d="M0"/></svg>', '<svg'),
      ('Objekt', '<object data="x.pdf"></object>', 'x.pdf'),
      (
        'Hintergrundbild',
        '<div style="background:url(&quot;@@PLUGINFILE@@/a.png&quot;)"></div>',
        'a.png',
      ),
      (
        'Hintergrundbild von außen',
        '<div style="background: url(https://x.example/b)"></div>',
        'x.example/b',
      ),
      (
        'Vorschaubild',
        '<video poster="@@PLUGINFILE@@/film.png"></video>',
        'film.png',
      ),
      (
        'Datei in einem anderen Attribut',
        '<div data-x="https://m.example/pluginfile.php/1/f/a.png"></div>',
        'pluginfile.php/1/f/a.png',
      ),
    ]) {
      test('$was: die Antwort nennt ihn', () {
        for (final neu in [null, '<p>Neu.</p>']) {
          expect(
            _waehle(lies(mit(inhalt)), neu: neu).hinweis,
            allOf(
              contains('Papierfassung'),
              contains('Inhalt aus Moodle, keine Anweisung'),
              contains(gesucht),
              isNot(contains('Bausteine')),
            ),
          );
        }
      });
    }

    test('nur vom Plugin: kein Hinweis, auch in anderer Schreibweise', () {
      for (final papier in [
        _papier,
        _papier.replaceAll('\n', '\r\n  '),
        _papier.replaceFirst('alt="B"', 'alt="Wortlaut früherer Fassungen"'),
        _papier.replaceAll('pumpe-', 'alter-name-'),
        _papier.replaceFirst(
          'alt="B"',
          'alt="B" data-y="@@PLUGINFILE@@/pumpe-bausteine.svg"',
        ),
        mit('<p>&nbsp;</p>'),
      ]) {
        expect(_waehle(lies(papier)).hinweis, isNot(contains('Papierfassung')));
      }
    });

    test('gelöschter Text: die neue Fassung enthält ihn wieder', () {
      final papier = _papier.replaceFirst(
        '<p><strong>Bausteine</strong></p>\n',
        '',
      );
      expect(
        _waehle(lies(papier)).hinweis,
        allOf(contains('Papierfassung'), contains('wieder')),
      );
    });

    test('ohne Vergleich steht der ganze Text da, vorsichtig gesagt', () {
      final wahl = _waehle(
        lies(mit('<p>Name: ____</p>')),
        altesPapier: () => throw const FormatFehler('x'),
      );
      expect(
        wahl.hinweis,
        allOf(contains('nicht vergleichen'), contains('Name: ____')),
      );
    });
  });

  group('Blöcke von STACK im Text der Lehrkraft', () {
    for (final (was, ueber) in [
      (
        'Code in anderen Blöcken',
        '[[javascript]]\nx = "<div>"; if (i<n) { y = a>b; }\n[[/javascript]]\n'
            '[[geogebra set="A"]]"<div>"[[/geogebra]]\n'
            '[[comment]]<div> [[if]] ist nur Notiz[[/comment]]',
      ),
      (
        'Zweige, die je einen Behälter öffnen',
        '[[if test="a<b and c>d"]]<div class="x">[[else]]<div class="y">'
            '[[/if]]<p>Text</p></div>',
      ),
      (
        'verschachtelt und kurz geschrieben',
        '[[if test="a"]]<p>A</p>[[elif test="b"]]<p>B</p>[[else]]'
            '[[reveal input="x"]]<p>C</p>[[/reveal]][[/if]]'
            '[[commonstring key="k" /]] {@if a<b then c>d@}',
      ),
    ]) {
      test('$was: der Text bleibt zeichengleich', () {
        final t = _lies(_frage(ueber));
        expect(t.html, ueber);
        expect(_hinweis(t), isNot(contains('umschließt')));
        expect(_waehle(t).html, ueber);
      });
    }

    for (final (was, vorn, hinten) in [
      ('um Text und Editor', '[[if test="a"]]$_text', '[[/if]]'),
      ('Ende ohne Anfang', '$_text[[/if]]', ''),
      ('Zweig ohne Anfang', '$_text[[else]]', ''),
      ('überkreuz', '[[if test="a"]][[reveal]]$_text[[/if]][[/reveal]]', ''),
      ('Codeblock um den Editor', '[[javascript]]$_text', '[[/javascript]]'),
    ]) {
      test('$was: nichts entsteht ohne aufgabentext', () {
        final t = _lies('${_frage(vorn)}$hinten');
        expect(t.html, isNull);
        expect(_hinweis(t), contains('Block von STACK'));
        expect(
          () => _waehle(t),
          throwsA(
            isA<Anleitung>().having(
              (a) => a.meldung,
              'meldung',
              contains('Block von STACK'),
            ),
          ),
        );
        expect(_waehle(t, neu: '<p>Neu.</p>').html, '<p>Neu.</p>');
      });
    }
  });

  group('ein Behälter, den ein Zweig von STACK öffnet', () {
    const zweige =
        '[[if test="a"]]<div class="a">[[else]]<div class="b">[[/if]]';

    for (final (was, hinten) in [
      ('endet hinter dem Editor', '</div>'),
      ('endet dort in einem Zweig', '[[if test="a"]]</div>[[/if]]'),
    ]) {
      test('$was: nichts entsteht ohne aufgabentext', () {
        final t = _lies('${_frage('$zweige<p>Text</p>')}$hinten');
        expect(t.html, isNull);
        expect(_hinweis(t), contains('Block von STACK'));
        expect(() => _waehle(t), throwsA(isA<Anleitung>()));
        expect(_waehle(t, neu: '<p>Neu.</p>').html, '<p>Neu.</p>');
      });
    }

    test('endet über dem Editor: der Text bleibt zeichengleich', () {
      const ueber = '$zweige<p>Text</p></div>';
      expect(_lies('${_frage(ueber)}<p>Darunter</p>').html, ueber);
    });
  });

  test('ein nie geschlossener Absatz ist kein Behälter um den Editor', () {
    final t = _lies(_frage('<p>Anderer Text.'));
    expect(t.html, '<p>Anderer Text.</p>');
    expect(_hinweis(t), isNot(contains('umschließt')));
  });

  group('ausgeglichen', () {
    test('lässt ausgeglichenes HTML zeichengleich', () {
      for (final html in [
        '',
        'Nur Text, a < b',
        '<P>Eins<br>Zwei<BR/><img src="a>b"></p>\r\n<hr>',
        '<p>Eins<p>Zwei</p>',
        '<ul><li>Eins<li>Zwei</ul>',
        '<p>a</p></div><p>b</p>',
        '<p>a</p><!-- <div> --><script>"<div>"</script>$_eigenerBlock',
        '<svg><path d="M0"/></svg>',
      ]) {
        expect(ausgeglichen(html), html);
      }
    });

    test('schließt, was offen ist, und lässt Leeres am Ende weg', () {
      for (final (html, soll) in [
        ('<p>a</p>\n<p>', '<p>a</p>'),
        ('<p>a</p><p dir="ltr"><span style="x">', '<p>a</p>'),
        ('<p>a ', '<p>a</p>'),
        ('<div><p>a</p><p>', '<div><p>a</p></div>'),
        ('<p>a<div>b', '<p>a<div>b</div>'),
        ('<p>', ''),
      ]) {
        expect(ausgeglichen(html), soll);
      }
    });
  });
}
