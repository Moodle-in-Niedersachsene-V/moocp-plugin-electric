// Die Papierfassung, die `PlanDruckFassungErzeuger` baut: Bauteilbogen und
// Vorgabe als SVG (wohlgeformt, schwarz auf weiß, ohne Browser gezeichnet), der
// HTML-Block für den Druck, und dass nie etwas von der Lösung hineinkommt. Die
// Beispiele haben als Vorgabe nur die Schienen; für die Beschriftung und die
// Strompfadnummern dient dieselbe Aufgabe mit ihrer Musterlösung als Vorgabe
// (`_mitVollerVorgabe`). Aufgezeichnet sind Block und Bilder der Beispiele
// unter `test/stromlaufplan/vergleich/<beispiel>/papier*`
// (`VERGLEICH_NEU=1 dart test test/stromlaufplan/plan_druck_fassung_test.dart`
// schreibt sie neu). Kein Maxima nötig.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/plan_druck_fassung.dart';
import 'package:elektro/features/stromlaufplan/data/plan_element_datei.dart';
import 'package:elektro/features/stromlaufplan/data/plan_stack_quellen.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/svg_lesen.dart';

const _beispiele = 'test/stromlaufplan/beispiele';
const _vergleich = 'test/stromlaufplan/vergleich';
const _namen = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];

// Dateien können je nach Git-Einstellung mit CRLF ausgecheckt sein.
String _lies(String pfad) =>
    File(pfad).readAsStringSync().replaceAll('\r\n', '\n');

Map<String, Object?> _json(String name) =>
    (jsonDecode(_lies(p.join(_beispiele, name, 'aufgabe.json'))) as Map)
        .cast<String, Object?>();

Stromlaufplanaufgabe _ausJson(Map<String, Object?> j) =>
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

Stromlaufplanaufgabe _aufgabe(String name) => _ausJson(_json(name));

/// Die Aufgabe, deren Vorgabe schon die Musterlösung ist: eine Vorgabe mit
/// allen Bauteilen, Kennzeichen, Anschlüssen und Strompfaden.
Stromlaufplanaufgabe _mitVollerVorgabe(String name) {
  final j = _json(name);
  return _ausJson({...j, 'ausgangsstellung': j['musterloesung']});
}

/// Der Text aller `<text>`-Knoten mit der Klasse [klasse].
List<String> _texte(SvgKnoten svg, String klasse) => [
  for (final k in svg.alle)
    if (k.name == 'text' && k.klassen.contains(klasse)) k.text.toString(),
];

/// Alle Texte der Zeichnung.
Set<String> _alleTexte(SvgKnoten svg) => {
  for (final k in svg.alle)
    if (k.name == 'text') k.text.toString(),
};

/// Alles, was ein Plan an Bezeichnungen trägt: Kennzeichen, freie Texte,
/// Anschlussbezeichnungen und der Leiter einer Schiene.
Set<String> _bezeichnungen(Iterable<Map<String, Object?>> bauteile) {
  final aus = <String>{};
  for (final b in bauteile) {
    for (final feld in ['bmk', 'text', 'leiter']) {
      final w = b[feld];
      if (w is String && w.isNotEmpty) aus.addAll(w.split('\n'));
    }
    final anschluesse = b['anschluesse'];
    if (anschluesse is Map) {
      aus.addAll(anschluesse.values.whereType<String>().where((s) => s != ''));
    }
  }
  return aus;
}

/// Die Beschriftung, die das Symbol einer LOGO! an ihren Ausgängen trägt. Sie
/// steht in der Zeichnung, auch wenn ein Bauteil der Lösung ebenso heißt.
Set<String> _klemmenDerLogo(Iterable<Map<String, Object?>> bauteile) => {
  if (bauteile.any((b) => b['typ'] == 'logo')) ...{
    for (var i = 1; i <= 4; i++) 'Q$i',
    '1',
    '2',
  },
};

void main() {
  late PlanStackQuellen quellen;
  late PlanDruckFassungErzeuger erzeuger;

  setUpAll(() async {
    quellen = await PlanStackQuellen.ausWebOrdner();
    erzeuger = PlanDruckFassungErzeuger(quellen);
  });

  group('Bauteilbogen', () {
    late SvgKnoten svg;
    late String text;

    setUpAll(() {
      text = erzeuger
          .erzeuge(_aufgabe('selbsthaltung'), 'a')
          .dateien['a-bauteile.svg']!;
      svg = leseSvg(text);
    });

    test('wohlgeformtes SVG auf weißer Fläche, ohne Adresse', () {
      expect(svg.name, 'svg');
      expect(svg.attribute['xmlns'], 'http://www.w3.org/2000/svg');
      expect(
        svg.attribute['viewBox'],
        '0 0 ${svg.attribute['width']} ${svg.attribute['height']}',
      );
      final flaeche = svg.kinder.firstWhere((k) => k.name == 'rect');
      expect(flaeche.attribute['fill'], '#fff');
      // Der Namensraum ist die einzige Adresse; der Editor schreibt keine.
      expect(
        text.replaceFirst('http://www.w3.org/2000/svg', ''),
        isNot(contains('http')),
      );
    });

    test('jedes Bauteil der Leiste steht mit seinem Namen darauf', () {
      final namen = <String>{
        for (final k in svg.alle)
          if (k.name == 'text') k.text.toString(),
      };
      // Die Namen sind in Zeilen geteilt; gesucht wird jedes Wort.
      final woerter = namen.join(' ');
      for (final w in [
        'Schiene',
        'Schmelzsicherung,',
        'Leitungsschutzschalter,',
        'Motorschutzschalter',
        'Motorschutzrelais',
        'Schließer',
        'Öffner',
        'Hauptkontakt,',
        'Taster',
        'Schalter',
        'Not-Halt',
        'Grenztaster',
        'Näherungsschalter',
        'Spule',
        'Leuchte',
        'Drehstrommotor',
      ]) {
        expect(woerter, contains(w), reason: w);
      }
      for (final g in [
        'Versorgung',
        'Schutz',
        'Kontakte',
        'Betätigung',
        'Sensoren',
        'Spulen',
        'Verbraucher',
        'Sonstiges',
      ]) {
        expect(namen, contains(g), reason: g);
      }
    });

    test('den Not-Halt gibt es nur als Öffner', () {
      final texte = [
        for (final k in svg.alle)
          if (k.name == 'text') k.text.toString(),
      ];
      expect(texte.where((t) => t.contains('Not-Halt')), hasLength(1));
    });

    test('die Symbole tragen keine Anschlussbezeichnungen', () {
      for (final klasse in [
        'sp-anschlusstext',
        'sp-bmk',
        'sp-freitext',
        'sp-strompfad',
      ]) {
        expect(_texte(svg, klasse), isEmpty, reason: klasse);
      }
    });

    test('nur Schwarz auf Weiß, Schrift lesbar', () {
      final stil = svg.kinder
          .firstWhere((k) => k.name == 'style')
          .text
          .toString();
      expect(
        stil,
        isNot(matches(RegExp(r'#(?!000\b|fff\b|999\b)[0-9a-fA-F]{3,6}'))),
      );
      expect(stil, contains('.sp-text { font-family: Arial'));
      // Die Namen: mindestens 11 Pixel, so wie der Bogen gezeichnet ist.
      for (final k in svg.alle.where(
        (k) => k.name == 'text' && k.attribute.containsKey('font-size'),
      )) {
        expect(k.zahl('font-size'), greaterThanOrEqualTo(11));
      }
    });

    test('nichts ragt über die Fläche hinaus, Namen überlappen nicht', () {
      final breite = svg.zahl('width');
      final hoehe = svg.zahl('height');
      // Die Namen einer Zeile stehen in Zellen von gleicher Breite: Zwei Namen
      // nebeneinander haben mindestens ihre Zellenbreite Abstand.
      final namen = [
        for (final k in svg.alle)
          if (k.name == 'text' && k.attribute['text-anchor'] == 'middle')
            (k.zahl('x'), k.zahl('y'), k.text.toString()),
      ];
      expect(namen, isNotEmpty);
      for (final (x, y, t) in namen) {
        final halb = t.length * 11 * 0.58 / 2;
        expect(x - halb, greaterThanOrEqualTo(0), reason: t);
        expect(x + halb, lessThanOrEqualTo(breite), reason: t);
        expect(y, lessThan(hoehe), reason: t);
      }
      for (final (i, a) in namen.indexed) {
        for (final b in namen.skip(i + 1)) {
          if ((a.$2 - b.$2).abs() > 1) continue;
          final halbA = a.$3.length * 11 * 0.58 / 2;
          final halbB = b.$3.length * 11 * 0.58 / 2;
          expect(
            (a.$1 - b.$1).abs(),
            greaterThan(halbA + halbB),
            reason: '${a.$3} / ${b.$3}',
          );
        }
      }
    });

    test('der Bogen hängt nicht von der Aufgabe ab', () {
      final anderer = erzeuger
          .erzeuge(_aufgabe('stern-dreieck'), 'a')
          .dateien['a-bauteile.svg'];
      expect(anderer, text);
    });
  });

  group('Vorgabe', () {
    for (final name in _namen) {
      test('$name: jede Bezeichnung des Plans steht in der Zeichnung', () {
        final a = _mitVollerVorgabe(name);
        final d = erzeuger.erzeuge(a, 'a');
        final svg = leseSvg(d.dateien['a-vorlage.svg']!);
        final texte = _alleTexte(svg);
        final erwartet = _bezeichnungen([
          for (final b in a.ausgangsstellung!.bauteile) b,
        ]);
        expect(erwartet, isNotEmpty);
        expect(erwartet, contains('Q1'));
        for (final t in erwartet) {
          expect(texte, contains(t), reason: t);
        }
        // Anschlussbezeichnungen und Kennzeichen sind eigene Texte.
        expect(_texte(svg, 'sp-bmk'), containsAll(['Q1', 'M1']));
        expect(_texte(svg, 'sp-anschlusstext'), contains('A1'));
      });

      test('$name: die Strompfadnummern stehen im Plan, von 1 an', () {
        final svg = leseSvg(
          erzeuger
              .erzeuge(_mitVollerVorgabe(name), 'a')
              .dateien['a-vorlage.svg']!,
        );
        final nummern = _texte(svg, 'sp-strompfad');
        expect(nummern, isNotEmpty);
        expect(nummern, [for (var i = 1; i <= nummern.length; i++) '$i']);
        // Sie stehen in derselben Ebene wie die Bauteile, von links nach
        // rechts.
        final planEbene = svg.alle.firstWhere(
          (k) =>
              k.name == 'g' &&
              k.kinder.any((e) => e.klassen.contains('sp-bauteil')),
        );
        final x = [
          for (final k in planEbene.kinder)
            if (k.klassen.contains('sp-strompfad')) k.zahl('x'),
        ];
        expect(x, hasLength(nummern.length));
        for (var i = 1; i < x.length; i++) {
          expect(x[i], greaterThan(x[i - 1]));
        }
      });

      test('$name: ein Plan hat nur Schwarz, Linien und Schrift', () {
        final svg = leseSvg(
          erzeuger
              .erzeuge(_mitVollerVorgabe(name), 'a')
              .dateien['a-vorlage.svg']!,
        );
        // Zustandsklassen der Simulation gibt es auf Papier nicht.
        for (final k in svg.alle) {
          for (final klasse in [
            'sp-erregt',
            'sp-leuchtet',
            'sp-ausgeloest',
            'sp-laeuft',
            'sp-kurzschluss',
            'sp-betaetigt',
            'sp-geschlossen',
            'sp-gewaehlt',
            'sp-ausgewaehlt',
          ]) {
            expect(k.klassen.contains(klasse), isFalse, reason: klasse);
          }
        }
        expect(svg.alle.where((k) => k.name == 'path'), isNotEmpty);
      });
    }

    test('nichts liegt außerhalb der Fläche, auch bei einem breiten Plan', () {
      final j = _json('selbsthaltung');
      final vorgabe = (j['ausgangsstellung'] as Map).cast<String, Object?>();
      final bauteile = [
        for (final b in vorgabe['bauteile'] as List)
          (b as Map).cast<String, Object?>(),
      ];
      final breit = _ausJson({
        ...j,
        'ausgangsstellung': {
          ...vorgabe,
          'bauteile': [
            for (final b in bauteile)
              if (b['id'] == 'B1') {...b, 'laenge': 2400} else b,
          ],
        },
      });
      final d = erzeuger.erzeuge(breit, 'a');
      final svg = leseSvg(d.dateien['a-vorlage.svg']!);
      final breite = svg.zahl('width');
      final hoehe = svg.zahl('height');
      expect(breite, greaterThan(2400));
      // Ein Maßstab für den ganzen Plan: viewBox und Größe gleich, das Bild
      // wird beim Einbinden als Ganzes verkleinert.
      expect(
        svg.attribute['viewBox'],
        '0 0 ${breite.toInt()} ${hoehe.toInt()}',
      );
      expect(d.html, contains('class="img-fluid"'));
      expect(d.html, contains('max-height: 23cm; width: auto;'));
      // Jede Linie der Schienen liegt innerhalb.
      for (final k in svg.alle.where((k) => k.name == 'line')) {
        expect(k.zahl('x2'), lessThanOrEqualTo(breite));
      }
      final ebene = svg.alle.firstWhere(
        (k) =>
            k.name == 'g' &&
            k.kinder.any((e) => e.klassen.contains('sp-bauteil')),
      );
      final (dx, dy) = ebene.verschiebung;
      for (final g in ebene.kinder.where(
        (k) => k.klassen.contains('sp-bauteil'),
      )) {
        final (gx, gy) = g.verschiebung;
        expect(
          dx + gx,
          inInclusiveRange(0, breite),
          reason: '${g.attribute['data-id']}',
        );
        expect(dy + gy, inInclusiveRange(0, hoehe));
        for (final l in g.alle.where((k) => k.name == 'line')) {
          expect(dx + gx + l.zahl('x2'), lessThanOrEqualTo(breite));
          expect(dx + gx + l.zahl('x1'), greaterThanOrEqualTo(0));
        }
      }
    });

    test('der linke Rand schneidet den Leiter einer Schiene nicht ab', () {
      final svg = leseSvg(
        erzeuger
            .erzeuge(_mitVollerVorgabe('selbsthaltung'), 'a')
            .dateien['a-vorlage.svg']!,
      );
      final ebene = svg.alle.firstWhere(
        (k) =>
            k.name == 'g' &&
            k.kinder.any((e) => e.klassen.contains('sp-bauteil')),
      );
      final (dx, _) = ebene.verschiebung;
      for (final g in ebene.kinder.where(
        (k) => k.klassen.contains('sp-typ-schiene'),
      )) {
        final (gx, _) = g.verschiebung;
        final leiter = g.alle.firstWhere((k) => k.name == 'text');
        final breite = leiter.text.length * 14 * 0.58;
        // Die Schrift endet 6 Pixel links vom Anfang der Schiene.
        expect(dx + gx + leiter.zahl('x') - breite, greaterThanOrEqualTo(0));
      }
    });

    test('ohne Bauteile in der Vorgabe gibt es keine Zeichnung', () {
      final j = _json('selbsthaltung');
      for (final leer in [
        {...j}..remove('ausgangsstellung'),
        {
          ...j,
          'ausgangsstellung': {'bauteile': [], 'leitungen': []},
        },
      ]) {
        final d = erzeuger.erzeuge(_ausJson(leer), 'a');
        expect(d.dateien.keys, ['a-bauteile.svg']);
        expect(d.html, isNot(contains('Vorgabe')));
        expect(d.html, isNot(contains('a-vorlage.svg')));
      }
    });
  });

  group('HTML-Block', () {
    test(
      'Aufbau: nur im Druck, Aufgabentext, Bauteile, Tabelle, Vorgabe, Platz',
      () {
        final d = erzeuger.erzeuge(
          _aufgabe('wendeschuetz'),
          'wende',
          aufgabentextHtml: '<p>Zeichne den Plan.</p>',
        );
        final z = d.html.split('\n');
        expect(z.first, '<div class="ab-nur-drucken d-none d-print-block">');
        expect(z.last, '</div>');
        expect(z[1], '<p>Zeichne den Plan.</p>');
        for (final (titel, datei) in [
          ('Bauteile', 'wende-bauteile.svg'),
          ('Vorgabe', 'wende-vorlage.svg'),
        ]) {
          expect(
            d.html,
            contains(
              '<p><strong>$titel</strong><br><img src="@@PLUGINFILE@@/$datei"',
            ),
          );
        }
        expect(
          RegExp('<div class="ab-loesungsplatz-2"></div>').allMatches(d.html),
          hasLength(6),
        );
        expect(d.dateien.keys, ['wende-bauteile.svg', 'wende-vorlage.svg']);
        // Alle Bilder haben einen Alternativtext.
        for (final m in RegExp('<img [^>]*>').allMatches(d.html)) {
          expect(m[0], matches(RegExp(r'alt="[^"]{10,}"')));
        }
        // Wohlgeformt: Ein Block ohne Fehler im Tag-Aufbau.
        expect(RegExp('<table').allMatches(d.html), hasLength(1));
        expect(RegExp('</table>').allMatches(d.html), hasLength(1));
      },
    );

    test('keine Überschrift steht allein: mit ihrem Bild im Absatz oder mit '
        'ihrer Tabelle in einem Block', () {
      for (final name in _namen) {
        final html = erzeuger.erzeuge(_aufgabe(name), 'a').html;
        final ueberschriften = RegExp('<p><strong>[^<]*</strong>')
            .allMatches(html);
        expect(ueberschriften, isNotEmpty);
        for (final m in ueberschriften) {
          expect(
            html.startsWith('<br><img ', m.end) ||
                html
                        .substring(0, m.start)
                        .endsWith(
                          '<div style="page-break-inside: avoid;">\n',
                        ) &&
                    html.startsWith('</p>\n<table ', m.end),
            isTrue,
            reason: '$name: ${m[0]}',
          );
        }
      }
    });

    test('die Betriebsmittel der Aufgabe stehen in einer Tabelle', () {
      final a = _aufgabe('stern-dreieck');
      final d = erzeuger.erzeuge(a, 'a');
      for (final b in a.betriebsmittel) {
        expect(d.html, contains('<td>${b.kennzeichen}</td>'));
        if (b.text != null) expect(d.html, contains(b.text!));
      }
      // Die Zeit steht dort, wo die Aufgabe eine nennt.
      final mitZeit = a.betriebsmittel.where((b) => b.zeit != null);
      expect(mitZeit, isNotEmpty);
      expect(d.html, contains('<th>Zeit</th>'));
      for (final b in mitZeit) {
        expect(d.html, contains('<td>${b.zeit} s</td>'));
      }
      final ohneZeit = erzeuger.erzeuge(_aufgabe('selbsthaltung'), 'a').html;
      expect(ohneZeit, isNot(contains('<th>Zeit</th>')));
    });

    test('Text und Namen sind maskiert', () {
      final j = _json('selbsthaltung');
      final k = {
        ...j,
        'betriebsmittel': [
          {'kennzeichen': 'S1', 'art': 'taster', 'text': '<b>Ein</b> & "aus"'},
          ...(j['betriebsmittel'] as List).skip(1),
        ],
      };
      final d = erzeuger.erzeuge(_ausJson(k), 'a');
      expect(d.html, contains('&lt;b&gt;Ein&lt;/b&gt; &amp; &quot;aus&quot;'));
      expect(d.html, isNot(contains('<b>Ein')));
    });
  });

  group('LOGO!', () {
    // Die Vorgabe des Beispiels hat eine LOGO! mit teils ausgefüllter Liste und
    // ohne Programm.
    Map<String, Object?> json() => _json('wendeschuetz-logo');

    /// Das Beispiel, dessen LOGO! in der Vorgabe [aendere] verändert.
    Stromlaufplanaufgabe mitLogo(void Function(Map<String, Object?>) aendere) {
      final j = json();
      final bauteile = (j['ausgangsstellung'] as Map)['bauteile'] as List;
      aendere(
        (bauteile.singleWhere((b) => (b as Map)['typ'] == 'logo') as Map)
            .cast<String, Object?>(),
      );
      return _ausJson(j);
    }

    List<List<String>> zeilen(String html) => [
      for (final z in RegExp(
        '<tr>(<td>[IQ][1-8]</td>.*)</tr>',
      ).allMatches(html.substring(html.indexOf('Zuordnungsliste'))))
        [for (final f in RegExp('<td>(.*?)</td>').allMatches(z[1]!)) f[1]!],
    ];

    int stelle(String html, String text) {
      final i = html.indexOf(text);
      expect(i, isNonNegative, reason: text);
      return i;
    }

    test('die Liste hat jede Klemme und nur, was die Vorgabe einträgt', () {
      final a = _aufgabe('wendeschuetz-logo');
      expect(zeilen(erzeuger.erzeuge(a, 'a').html), [
        ['I1', 'S0', '', 'Aus'],
        ['I2', 'S1', '', 'Rechtslauf ein'],
        ['I3', 'S2', '', 'Linkslauf ein'],
        ['I4', 'F2', '', 'Motorschutz'],
        for (var i = 5; i <= 8; i++) ['I$i', '', '', ''],
        ['Q1', 'Q1', '–', 'Schütz Rechtslauf'],
        ['Q2', 'Q2', '–', 'Schütz Linkslauf'],
        ['Q3', '', '–', ''],
        ['Q4', '', '–', ''],
      ]);
      // Die Musterlösung hat das Schaltverhalten und ein Programm.
      expect(jsonEncode(a.musterloesung!.alsJson()), contains('"oeffner"'));
    });

    test('ein vorgegebenes Schaltverhalten steht in Worten darin', () {
      final a = mitLogo((k) {
        k['zuordnung'] = [
          {'adresse': 'I1', 'bmk': 'S0', 'verhalten': 'oeffner'},
          {'adresse': 'I2', 'bmk': 'S1', 'verhalten': 'schliesser'},
          {'adresse': 'I2', 'bmk': 'S2', 'kommentar': '<b>zwei</b>'},
        ];
      });
      expect(zeilen(erzeuger.erzeuge(a, 'a').html).take(4), [
        ['I1', 'S0', 'Öffner', ''],
        ['I2', 'S1', 'Schließer', ''],
        ['I2', 'S2', '', '&lt;b&gt;zwei&lt;/b&gt;'],
        ['I3', '', '', ''],
      ]);
    });

    test('erst der Plan mit Platz, dann Liste und Programm mit Platz', () {
      final d = erzeuger.erzeuge(_aufgabe('wendeschuetz-logo'), 'a');
      const platz = '<div class="ab-loesungsplatz-2"></div>';
      expect(RegExp(platz).allMatches(d.html), hasLength(12));
      final stellen = [
        stelle(d.html, 'a-vorlage.svg'),
        stelle(d.html, platz),
        stelle(d.html, 'Zuordnungsliste von K1'),
        // Die Überschrift und die Bausteine trennt kein Seitenumbruch.
        stelle(
          d.html,
          '<p><strong>Programm von K1</strong><br>'
          '<img src="@@PLUGINFILE@@/a-bausteine.svg"',
        ),
        d.html.lastIndexOf(platz),
      ];
      expect(stellen, [...stellen]..sort());
      expect(d.dateien.keys, [
        'a-bauteile.svg',
        'a-vorlage.svg',
        'a-bausteine.svg',
      ]);
    });

    test('ein vorgegebenes Programm ist gezeichnet, mit den Namen aus der '
        'Liste', () {
      final a = mitLogo((k) {
        k['inneres'] = {
          'bloecke': [
            {
              'id': 'B1',
              'typ': 'OR',
              'ein': ['I2', 'Q1'],
            },
            {
              'id': 'Q1',
              'typ': 'Q',
              'ein': ['B1'],
            },
          ],
        };
      });
      final d = erzeuger.erzeuge(a, 'a');
      expect(d.html, contains('src="@@PLUGINFILE@@/a-programm.svg"'));
      final svg = leseSvg(d.dateien['a-programm.svg']!);
      expect(svg.attribute['xmlns'], 'http://www.w3.org/2000/svg');
      final texte = _alleTexte(svg).join(' ');
      expect(texte, contains('≥1'));
      expect(texte, contains('S1'));
      // Auch die Bausteine: dieselben wie in der Papierfassung der Logikaufgabe.
      expect(
        _alleTexte(leseSvg(d.dateien['a-bausteine.svg']!)),
        containsAll(['AND', 'OR', 'NOT']),
      );
    });

    test('steht die LOGO! nur in der Musterlösung, ist die Liste leer', () {
      final j = json();
      final vorgabe = j['ausgangsstellung'] as Map;
      vorgabe['bauteile'] = [
        for (final b in vorgabe['bauteile'] as List)
          if ((b as Map)['typ'] != 'logo') b,
      ];
      final d = erzeuger.erzeuge(_ausJson(j), 'a');
      final z = zeilen(d.html);
      expect(z, hasLength(12));
      expect(z.every((f) => f[1] == '' && f[3] == ''), isTrue);
      expect(d.html, contains('Zuordnungsliste der LOGO! 230RCE'));
      expect(d.dateien.keys, isNot(contains('a-programm.svg')));
    });

    test('eine Aufgabe ohne LOGO! hat nichts davon', () {
      final d = erzeuger.erzeuge(_aufgabe('wendeschuetz'), 'a');
      expect(d.html, isNot(contains('Zuordnungsliste')));
      expect(d.html, isNot(contains('Programm')));
      expect(d.dateien.keys, isNot(contains('a-bausteine.svg')));
    });
  });

  group('Nie die Lösung', () {
    for (final name in _namen) {
      for (final muster in [false, true]) {
        test('$name, musterloesung=$muster', () {
          final j = _json(name);
          final a = _ausJson({
            ...j,
            'anzeige': {
              ...(j['anzeige'] as Map).cast<String, Object?>(),
              'musterloesung': muster,
            },
          });
          final d = erzeuger.erzeuge(a, 'a');
          final alles = [d.html, ...d.dateien.values].join('\n');
          // Was die Musterlösung über die Vorgabe hinaus hat, steht nicht
          // darin: kein Kennzeichen, kein Anschluss, kein Text eines Bauteils.
          final vorgabe = {
            for (final b in a.ausgangsstellung!.bauteile) jsonEncode(b),
          };
          final nurMuster = [
            for (final b in a.musterloesung!.bauteile)
              if (!vorgabe.contains(jsonEncode(b))) b,
          ];
          expect(nurMuster, isNotEmpty);
          final nurInDerLoesung = _bezeichnungen(nurMuster)
              .difference(_bezeichnungen(a.ausgangsstellung!.bauteile))
              .difference(_klemmenDerLogo(a.ausgangsstellung!.bauteile));
          expect(nurInDerLoesung, isNotEmpty);
          final texte = _alleTexte(leseSvg(d.dateien['a-vorlage.svg']!));
          for (final t in nurInDerLoesung) {
            expect(texte, isNot(contains(t)), reason: t);
          }
          expect(alles.contains('musterloesung'), isFalse);
          expect(alles.contains('gegenproben'), isFalse);
          expect(alles.contains('"ausdruck"'), isFalse);
          // Auch kein Text einer Anforderung.
          for (final x in a.anforderungen) {
            if (x.text != null) expect(alles, isNot(contains(x.text!)));
          }
        });
      }
    }

    test(
      'dem Editor geht nur die Vorgabe und die Stufen der Beschriftung zu',
      () {
        // Wären Geheimnisse an die Zeichnung gegangen, könnten sie in einem
        // Titel (<title>) oder einem Text landen.
        final j = _json('selbsthaltung');
        final a = _ausJson({
          ...j,
          'x_geheim': 'GEHEIM',
          'gegenproben': [
            {'name': 'GEHEIM-gegenprobe', 'schaltung': j['musterloesung']},
          ],
        });
        final d = erzeuger.erzeuge(a, 'a');
        expect(
          [d.html, ...d.dateien.values].join('\n').contains('GEHEIM'),
          isFalse,
        );
      },
    );
  });

  group('Ausgabe', () {
    test('gleiche Aufgabe, gleiche Dateien', () {
      final a = _mitVollerVorgabe('wendeschuetz');
      final eins = erzeuger.erzeuge(a, 'a');
      final zwei = erzeuger.erzeuge(a, 'a');
      expect(zwei.html, eins.html);
      expect(zwei.dateien, eins.dateien);
    });

    test('Größen der Bilder', () {
      for (final name in _namen) {
        final d = erzeuger.erzeuge(_aufgabe(name), 'a');
        for (final MapEntry(key: n, value: v) in d.dateien.entries) {
          // Eine Seite mit Bildern bleibt klein (der Rahmen der Seite
          // trägt sie als Dateien neben dem Element).
          expect(v.length, lessThan(40000), reason: '$name $n');
        }
      }
    });

    for (final name in _namen) {
      test('Vergleich mit den aufgezeichneten Dateien: $name', () {
        final d = erzeuger.erzeuge(_aufgabe(name), name);
        final dateien = {
          'papier.html': d.html,
          for (final e in d.dateien.entries)
            'papier-${e.key.substring(name.length + 1)}': e.value,
        };
        for (final MapEntry(key: datei, value: inhalt) in dateien.entries) {
          final f = File(p.join(_vergleich, name, datei));
          if (Platform.environment['VERGLEICH_NEU'] == '1') {
            f.createSync(recursive: true);
            f.writeAsStringSync(inhalt);
          }
          expect(inhalt, _lies(f.path), reason: datei);
        }
      });
    }

    test('im Element steht dieselbe Papierfassung', () {
      final a = _aufgabe('selbsthaltung');
      final element = PlanElementErzeuger(quellen).erzeuge(a);
      final d = erzeuger.erzeuge(a, 'motorsteuerung-mit-selbsthaltung');
      expect(element.papierfassung, d.html);
      expect(element.dateien, d.dateien);
    });
  });
}
