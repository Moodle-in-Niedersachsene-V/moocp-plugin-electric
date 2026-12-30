// Der Text der Lehrkraft in einer Frage aus Moodle, getrennt von Papierfassung
// und Editor: auch neben eigenen Blöcken, und nie still gekürzt.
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

Textwahl _waehle(FrageText text, {String? neu}) =>
    waehleFragetext(text: text, altesFeld: () => _feld, neu: neu);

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
      });
    }

    test('ohne Behälter steht nichts davon da', () {
      expect(_hinweis(_lies(_frage(_text))), isNot(contains('umschließt')));
    });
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
