import 'package:test/test.dart';

import '../support/gemeinsam_zugriff.dart';
import '../support/zeit_kern_zugriff.dart';

/// Die Hilfetexte der Bausteine: vollständig, leicht zu lesen und passend zu
/// dem, was Editor und Simulation tun.
void main() {
  late GemeinsamZugriff js;
  late ZeitKernZugriff kern;
  late Map<String, Map<String, Object?>> hilfe;

  setUpAll(() async {
    js = await GemeinsamZugriff.laden(_dateien);
    kern = await ZeitKernZugriff.laden();
    hilfe = {
      for (final MapEntry(:key, :value)
          in (js.wert('LOGO_HILFE') as Map).entries)
        key as String: (value as Map).cast<String, Object?>(),
    };
  });
  tearDownAll(() {
    js.freigeben();
    kern.freigeben();
  });

  List<List<Object?>> tabelle(Object? zeilen) => [
    for (final z in (zeilen as List? ?? const [])) z as List,
  ];
  List<Map<String, Object?>> diagramme(Map<String, Object?> h) => [
    for (final d in (h['diagramme'] as List? ?? const []))
      (d as Map).cast<String, Object?>(),
  ];

  test('jeder Baustein hat eine Hilfe', () {
    expect(
      hilfe.keys,
      unorderedEquals([
        ...['I', 'Q', 'M', 'AND', 'OR', 'NOT', 'NAND', 'NOR', 'XOR', 'RS'],
        ...js.wert('LogoZeitEigenschaften.TYPEN') as List,
      ]),
    );
  });

  test('kein Satz hat mehr als 14 Wörter', () {
    final lang = <String>[];
    hilfe.forEach((typ, h) {
      final texte = [
        h['wofuer'],
        ...h['kurz'] as List,
        ...?h['wissen'] as List?,
        for (final z in tabelle(h['anschluesse'])) z[1],
        for (final z in tabelle(h['einstellungen'])) z[1],
        for (final d in diagramme(h)) d['text'],
      ].cast<String>();
      for (final satz in texte.expand((t) => t.split(RegExp('(?<=[.!?:]) ')))) {
        if (satz.split(' ').length > 14) lang.add('$typ: $satz');
      }
    });
    expect(lang, isEmpty);
  });

  test('die Anschlüsse passen zu den Pins des Bausteins', () {
    hilfe.forEach((typ, h) {
      final namen = [for (final z in tabelle(h['anschluesse'])) z[0]];
      final links = namen.where((n) => n != 'Ausgang').toList();
      final form = js.wert("LogoEditor._modell.kastenVon('$typ')") as Map;
      final pins = switch (form['ein']) {
        final List l => l.length,
        null => 0,
        _ => 1,
      };
      // Mehrere gleichartige Eingänge dürfen eine gemeinsame Zeile haben.
      expect(links.length, anyOf(pins, pins == 4 ? 1 : pins), reason: typ);
      if (form['pinNamen'] case final List pinNamen) {
        expect(links, pinNamen, reason: typ);
      }
    });
  });

  test('die Einstellungen heißen wie im Fenster der Eigenschaften', () {
    for (final typ in (js.wert('LogoZeitEigenschaften.TYPEN') as List)) {
      final text = js.wert(
        "LogoZeitEigenschaften.formular('$typ', "
        "LogoZeitEigenschaften.vorgabePar('$typ'), 1, "
        '{ uebernimm() {}, abbrechen() {} }).form.textContent',
      ) as String;
      final zeilen = tabelle(hilfe[typ]!['einstellungen']);
      expect(zeilen, isNotEmpty, reason: '$typ');
      for (final z in zeilen) {
        final name = z[0] == 'Mo bis So' ? 'Mo' : z[0] as String;
        expect(text, contains(name), reason: '$typ');
      }
    }
  });

  test('die Simulation ergibt die gezeigten Zeitdiagramme', () {
    var anzahl = 0;
    hilfe.forEach((typ, h) {
      for (final d in diagramme(h)) {
        anzahl++;
        final zeilen = {
          for (final z in tabelle(d['zeilen']))
            z[0] as String: (z[1] as List).cast<int>(),
        };
        final ausgang = zeilen.remove('Ausgang')!;
        final eingaenge = zeilen.values.toList();
        final gezogen = d['gezogen'] as Map?;
        final par = d['par'] as Map?;
        if (gezogen != null) {
          for (final feld in gezogen.keys) {
            expect(gezogen[feld], lessThanOrEqualTo(par![feld] as int));
          }
        }
        final pins =
            ((js.wert("LogoEditor._modell.kastenVon('$typ')") as Map)['ein']
                    as List)
                .length;
        final spur = kern.lauf(
          [
            {
              'id': 'B001',
              // Mit den gezogenen Zeiten ist der Zufallsgenerator eine
              // Ein-/Ausschaltverzögerung.
              'typ': gezogen == null ? typ : 'EAV',
              'ein': [
                for (var i = 0; i < pins; i++)
                  i < eingaenge.length ? 'I${i + 1}' : null,
              ],
              if (par != null) 'par': gezogen ?? par,
            },
            {
              'id': 'Q1',
              'typ': 'Q',
              'ein': ['B001'],
            },
          ],
          aktionen: [
            for (var t = 0; t < ausgang.length; t++)
              for (final (i, werte) in eingaenge.indexed)
                if (werte[t] != (t == 0 ? 0 : werte[t - 1]))
                  [t * 1000, i + 1, werte[t]],
          ],
          bis: ausgang.length * 1000 - 1,
        );
        expect(spur, [
          for (var t = 0; t < ausgang.length; t++)
            if (ausgang[t] != (t == 0 ? 0 : ausgang[t - 1]))
              [t * 1000, ausgang[t]],
        ], reason: '$typ ${d['titel'] ?? ''}');
      }
    });
    expect(anzahl, 8);
  });
}

const _dateien = [
  'gemeinsam/kern/ausdruck.js',
  'logik/kern/logo-sim.js',
  'gemeinsam/kern/kalender.js',
  'logik/kern/logo-zeit.js',
  'gemeinsam/editor/zeitbasis.js',
  'gemeinsam/editor/uhr.js',
  'logik/editor/zeit-steuerung.js',
  'logik/editor/zeit-eigenschaften.js',
  'gemeinsam/kern/auswertung.js',
  'logik/kern/logo-pruef.js',
  'gemeinsam/kern/erkundung.js',
  'gemeinsam/kern/zeitablauf.js',
  'logik/kern/logo-zeitpruef.js',
  'logik/editor/hilfe.js',
  'logik/editor/editor.js',
  'logik/editor/erstellen.js',
];
