// Die Papierfassung, die `DruckFassungErzeuger` baut: die SVG-Dateien (alle
// Bausteine, Ausgangsstellung, eigenständig und ohne Skript oder Adresse),
// der HTML-Block, ihr Platz im Element und in der STACK-Frage, und dass die
// Lösung nie darin steht. Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _beispiele = 'test/logik/beispiele';
const _version = '2026101500';

String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Logikaufgabe _aufgabe(String name, {String? ausgangsstellung}) {
  final j = jsonDecode(
    _lies(p.join(_beispiele, name, 'aufgabe.json')),
  ) as Map<String, Object?>;
  if (ausgangsstellung != null) {
    j['ausgangsstellung'] = jsonDecode(
      _lies(p.join(_beispiele, name, 'loesungen', '$ausgangsstellung.json')),
    );
  }
  return Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
}

/// Prüft, dass [xml] wohlgeformt ist (Tags geschachtelt, Attribute in
/// Anführungszeichen, keine rohen `<` und `&` im Text), und gibt die Namen der
/// Elemente zurück.
List<String> _wohlgeformt(String xml) {
  final namen = <String>[];
  final stapel = <String>[];
  var ende = 0;
  void text(String t) {
    expect(t.contains('<'), isFalse, reason: t);
    expect(
      RegExp(r'&(?!amp;|lt;|gt;|quot;|apos;|#\d+;)').hasMatch(t),
      isFalse,
      reason: t,
    );
  }

  for (final m in RegExp('<[^>]*>').allMatches(xml)) {
    text(xml.substring(ende, m.start));
    ende = m.end;
    final tag = m[0]!;
    if (tag.startsWith('</')) {
      expect(stapel, isNotEmpty, reason: tag);
      expect(tag, '</${stapel.removeLast()}>');
      continue;
    }
    final k = RegExp(r'^<([A-Za-z][\w-]*)((?:\s+[\w:-]+="[^"<]*")*)\s*(/?)>$')
        .firstMatch(tag);
    expect(k, isNotNull, reason: tag);
    namen.add(k![1]!);
    if (k[3] != '/') stapel.add(k[1]!);
  }
  text(xml.substring(ende));
  expect(stapel, isEmpty);
  return namen;
}

void _eigenstaendig(String svg) {
  expect(svg, startsWith('<svg xmlns="http://www.w3.org/2000/svg" '));
  expect(svg, contains('viewBox="0 0 '));
  expect(svg, contains('role="img"'));
  expect(svg, contains('<title>'));
  expect(svg, contains('<style>'));
  expect(svg, isNot(contains('<script')));
  expect(
    svg.replaceFirst('http://www.w3.org/2000/svg', ''),
    isNot(contains('http')),
  );
  // Schwarz auf Weiß: keine Signalfarben, kein Webfont.
  expect(svg, isNot(contains('#E00000')));
  expect(svg, isNot(contains('#1A2B7A')));
  expect(svg, isNot(contains('@font-face')));
  expect(svg, contains('sans-serif'));
  _wohlgeformt(svg);
}

void main() {
  late StackQuellen quellen;
  late DruckFassungErzeuger erzeuger;

  setUpAll(() async {
    quellen = await StackQuellen.ausWebOrdner();
    erzeuger = DruckFassungErzeuger(quellen);
  });

  group('SVG der Bausteine', () {
    late String svg;
    setUpAll(() {
      svg = erzeuger
          .erzeuge(_aufgabe('hauptschalter'), 'x')
          .dateien['x-bausteine.svg']!;
    });

    test(
      'enthält alle zehn Typen mit ihrem Namen, in der Reihenfolge der Leiste',
      () {
        final namen = RegExp(r'<text class="le-etikett"[^>]*>([^<]*)</text>')
            .allMatches(svg)
            .map((m) => m[1])
            .toList();
        expect(namen, [
          'Eingang (I)',
          'Ausgang (Q)',
          'Merker (M)',
          'AND',
          'OR',
          'NOT',
          'NAND',
          'NOR',
          'XOR',
          'RS-Flipflop',
        ]);
        for (final s in ['&amp;', '≥1', '=1', '>RS<']) {
          expect(svg, contains(s));
        }
      },
    );

    test('ist eigenständig', () => _eigenstaendig(svg));
  });

  group('SVG der Vorlage', () {
    test('enthält die Bausteine der Ausgangsstellung und ihre Leitungen', () {
      final a = _aufgabe(
        'muehle-band',
        ausgangsstellung: 'richtig_selbsthaltung',
      );
      final svg = erzeuger.erzeuge(a, 'x').dateien['x-vorlage.svg']!;
      _eigenstaendig(svg);
      final namen = _wohlgeformt(svg);
      // 4 Bausteine B001..B004, 2 Ausgänge und die Eingänge der Lösung.
      for (final id in ['B001', 'B002', 'B003', 'B004']) {
        expect(svg, contains('>$id</text>'));
      }
      expect(svg, contains('>Q1</text>'));
      expect(svg, contains('>I1</text>'));
      expect(svg, contains('le-symbol-or'));
      expect(svg, contains('le-symbol le-symbol-and'));
      // Kopfzeile über Ein- und Ausgängen
      expect(svg, contains('class="le-kopf"'));
      // Eine Leitung je belegtem Eingangspin: 2 + 3 + 2 + 4 + 2.
      expect(namen.where((n) => n == 'path').length, 2 + 3 + 2 + 4 + 2 - 0);
      // Keine Signale, keine Bedienung.
      expect(svg, isNot(contains('le-sig')));
      expect(svg, isNot(contains('le-halo')));
      expect(svg, isNot(contains('le-treffer')));
    });

    test('leere Ausgangsstellung ergibt kein Bild und keine Überschrift', () {
      final f = erzeuger.erzeuge(_aufgabe('hauptschalter'), 'x');
      expect(f.dateien.keys, ['x-bausteine.svg']);
      expect(f.html, isNot(contains('x-vorlage.svg')));
      expect(f.html, isNot(contains('Vorgabe')));
    });
  });

  group('HTML-Block', () {
    test('Reihenfolge, Tabelle und Platz zum Zeichnen', () {
      final a = _aufgabe(
        'muehle-band',
        ausgangsstellung: 'richtig_selbsthaltung',
      );
      final f = erzeuger.erzeuge(a, 'mm', aufgabentextHtml: '<p>Text</p>');
      final h = f.html;
      expect(
        h,
        startsWith('<div class="ab-nur-drucken d-none d-print-block">'),
      );
      expect(h, endsWith('</div>'));
      final reihe = [
        '<p>Text</p>',
        // Überschrift und Bild in einem Absatz, damit keine Seite dazwischen
        // endet.
        '<p><strong>Bausteine</strong><br><img src="@@PLUGINFILE@@/mm-bausteine.svg"',
        '<table class="table table-sm">',
        '<p><strong>Vorgabe</strong><br><img src="@@PLUGINFILE@@/mm-vorlage.svg"',
        '<div class="ab-loesungsplatz-2"></div>',
      ];
      var pos = 0;
      for (final s in reihe) {
        final i = h.indexOf(s, pos);
        expect(i, greaterThanOrEqualTo(0), reason: s);
        pos = i;
      }
      expect('<div class="ab-loesungsplatz-2"></div>'.allMatches(h).length, 6);
      for (final e in a.eingaenge) {
        expect(h, contains('<td>${e.id}</td>'));
      }
      expect(h, contains('Taster Öffner'));
      expect(h, contains('class="img-fluid"'));
    });

    test('Text in der Tabelle ist maskiert', () {
      final j = _aufgabe('hauptschalter').alsJson();
      ((j['eingaenge'] as List).first as Map)['text'] = 'a <b> & "c"';
      final a = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
      final h = erzeuger.erzeuge(a, 'x').html;
      expect(h, contains('a &lt;b&gt; &amp; &quot;c&quot;'));
    });

    test('die Lösung steht nie darin', () {
      // Ausgangsstellung: nur ein UND; die Musterlösung hat RS und NOT.
      final j = _aufgabe('hauptschalter').alsJson();
      j['ausgangsstellung'] = {
        'bloecke': [
          {
            'id': 'B001',
            'typ': 'AND',
            'ein': ['I1', 'I2'],
          },
        ],
      };
      j['anzeige'] = {'feedback': true, 'musterloesung': true, 'export': false};
      final a = Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));
      expect(a.musterloesung, isNotNull);
      final f = erzeuger.erzeuge(a, 'x');
      final vorlage = f.dateien['x-vorlage.svg']!;
      expect(vorlage, contains('le-symbol le-symbol-and'));
      expect(vorlage, isNot(contains('le-symbol le-symbol-rs')));
      expect(vorlage, isNot(contains('le-symbol le-symbol-not')));
      expect(vorlage, isNot(contains('B004')));
      for (final x in a.anforderungen) {
        if (x.text != null) expect(f.html, isNot(contains(x.text!)));
      }
      expect(f.html, isNot(contains('Musterl')));
      expect(f.html, isNot(contains('Selbsthaltung')));
    });
  });

  group('Element', () {
    test('Ausschnitt: Rahmen ohne Druck und Papierfassung, Dateien dabei', () {
      final a = _aufgabe(
        'muehle-band',
        ausgangsstellung: 'richtig_selbsthaltung',
      );
      final d = ElementErzeuger(quellen).erzeuge(a);
      expect(d.rahmen, contains('class="w-100 border-0 ab-nicht-drucken"'));
      // muehle-band schaltet export ein.
      expect(d.rahmen, contains('sandbox="allow-scripts allow-downloads"'));
      expect(d.ausschnitt, '${d.rahmen}\n${d.papierfassung}');
      expect(d.papierfassung, contains('ab-nur-drucken d-none d-print-block'));
      // Der Aufgabentext gehört über den Rahmen und wird von dort gedruckt.
      expect(d.ausschnitt, isNot(contains('Eine Mühle (M1)')));
      expect(
        ElementErzeuger(quellen)
            .erzeuge(a, aufgabentextHtml: '<p>Nur hier.</p>')
            .papierfassung,
        contains('d-print-block">\n<p>Nur hier.</p>\n'),
      );
      expect(d.dateien.keys, [
        'muehle-mit-zufuehrband-bausteine.svg',
        'muehle-mit-zufuehrband-vorlage.svg',
      ]);
      expect(elementFehler(d.html), isEmpty);
    });
  });

  group('STACK-Frage', () {
    late JsPruefkern kern;
    setUpAll(() async => kern = await JsPruefkern.laden());
    tearDownAll(() => kern.freigeben());

    test(
      'Papierfassung im Fragetext, Editor ohne Druck, Dateien in Base64',
      () {
        final a = _aufgabe(
          'muehle-band',
          ausgangsstellung: 'richtig_selbsthaltung',
        );
        final frage = StackFrageErzeuger(kern, quellen).erzeuge(a);
        final text = frage.fragetext;
        final aufgabe = text.indexOf('<p>${a.aufgabentext}</p>');
        final papier = text.indexOf(
          '<div class="ab-nur-drucken d-none d-print-block">',
        );
        final editor = text.indexOf('<div class="ab-nicht-drucken">[[jsxgraph');
        expect(aufgabe, 0);
        expect(papier, greaterThan(aufgabe));
        expect(editor, greaterThan(papier));
        // Der Aufgabentext steht nur einmal im Fragetext.
        expect('<p>${a.aufgabentext}</p>'.allMatches(text).length, 1);
        expect(text, endsWith('[[/jsxgraph]]</div>'));

        final xml = frage.alsXml(_version);
        final dateien = RegExp(
          r'<file name="([^"]+)" path="/" encoding="base64">([^<]*)</file>',
        ).allMatches(xml).toList();
        expect(dateien.map((m) => m[1]), [
          'muehle-mit-zufuehrband-bausteine.svg',
          'muehle-mit-zufuehrband-vorlage.svg',
        ]);
        for (final m in dateien) {
          _eigenstaendig(utf8.decode(base64.decode(m[2]!)));
        }
        // Die Dateien gehören zum Fragetext.
        expect(
          xml.indexOf('<file '),
          inInclusiveRange(
            xml.indexOf('<questiontext'),
            xml.indexOf('</questiontext>'),
          ),
        );
        // Die Frage lässt sich zurücklesen.
        expect(aufgabeAusStackXml(xml).alsJson(), a.alsJson());
      },
    );

    test(
      'ohne Ausgangsstellung nur die Bausteine, Musterlösung nur im Feedback',
      () {
        final a = _aufgabe('hauptschalter');
        final frage = StackFrageErzeuger(kern, quellen).erzeuge(a);
        expect(frage.dateien.keys, ['pumpe-mit-hauptschalter-bausteine.svg']);
        expect(frage.fragetext, isNot(contains('Vorgabe')));
        expect(frage.allgemeinesFeedback, contains('Musterlösung'));
        expect(frage.allgemeinesFeedback, isNot(contains('ab-nur-drucken')));
      },
    );
  });
}
