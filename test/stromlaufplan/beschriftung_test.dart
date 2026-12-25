import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Die reinen Regeln der Beschriftung (`editor/beschriftung.js`): Stufen, das
/// nächste freie Kennzeichen, das Betriebsmittel eines abhängigen Kontakts, die
/// Ordnungsziffer, die vorgeschlagenen Kennzeichen und die Plätze der Felder
/// und Strompfadnummern.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async => js = await PlanEditorZugriff.laden());
  tearDownAll(() => js.freigeben());

  Object? ruf(String f, [List<Object?> a = const []]) =>
      js.rufe('PlanBeschriftung.$f', a);

  Map<String, Object?> b(
    String id,
    String typ, [
    String? bmk,
    Map<String, Object?>? anschluesse,
  ]) => {
    'id': id,
    'typ': typ,
    'x': 0,
    'y': 0,
    'bmk': ?bmk,
    'anschluesse': ?anschluesse,
  };

  group('Stufen', () {
    test('ohne Angabe gelten freitext, freitext und automatisch', () {
      expect(ruf('stufen', [null, false]), {
        'kennzeichen': 'freitext',
        'anschluesse': 'freitext',
        'strompfade': 'automatisch',
      });
    });

    test('Angaben der Aufgabe gelten, Unbekanntes fällt auf den Standard', () {
      expect(
        ruf('stufen', [
          {
            'kennzeichen': 'automatisch',
            'anschluesse': 'gibtEsNicht',
            'strompfade': 'von_hand',
          },
          false,
        ]),
        {
          'kennzeichen': 'automatisch',
          'anschluesse': 'freitext',
          'strompfade': 'von_hand',
        },
      );
      // Strompfade kennt keine Auswahlliste.
      expect(
        (ruf('stufen', [
          {'strompfade': 'auswahlliste'},
          false,
        ]) as Map)['strompfade'],
        'automatisch',
      );
    });

    test('für Anschlüsse bietet der Editor keine Auswahlliste an', () {
      expect(ruf('erlaubteStufen', ['anschluesse']), [
        'automatisch',
        'freitext',
      ]);
      expect(ruf('erlaubteStufen', ['kennzeichen']), contains('auswahlliste'));
      expect(
        (ruf('stufen', [
          {'anschluesse': 'auswahlliste'},
          false,
        ]) as Map)['anschluesse'],
        'freitext',
      );
    });

    test('im Erstellmodus Kennzeichen als Auswahlliste, Anschlüsse als '
        'Freitext', () {
      expect(
        ruf('stufen', [
          {
            'kennzeichen': 'freitext',
            'anschluesse': 'automatisch',
            'strompfade': 'von_hand',
          },
          true,
        ]),
        {
          'kennzeichen': 'auswahlliste',
          'anschluesse': 'freitext',
          'strompfade': 'von_hand',
        },
      );
    });
  });

  group('Kennzeichen', () {
    test('das nächste freie Kennzeichen füllt Lücken je Buchstabe', () {
      final plan = [
        b('A', 'spule', 'Q1'),
        b('B', 'spule', 'Q3'),
        b('C', 'spule', 'K1'),
      ];
      expect(ruf('vorschlagKennzeichen', [plan, 'spule']), 'Q2');
      expect(ruf('nummerFrei', [plan, 'K']), 2);
      expect(ruf('nummerFrei', [plan, 'F']), 1);
      expect(ruf('vorschlagKennzeichen', [<Object?>[], 'spule']), 'Q1');
    });

    test('ein Bauteil ohne Hauptsymbol-Art bekommt keinen Vorschlag', () {
      expect(ruf('vorschlagKennzeichen', [<Object?>[], 'schliesser']), '');
    });

    test('Schlüssel ignoriert äußere Leerzeichen und ein führendes Minus', () {
      expect(ruf('kennzeichenSchluessel', [' -Q1 ']), 'Q1');
      expect(ruf('zerlegeKennzeichen', ['-K12']), {
        'buchstabe': 'K',
        'nummer': '12',
      });
      expect(ruf('zerlegeKennzeichen', ['Q']), isNull);
    });

    test('abhängige Kontakte können Hauptsymbole wählen, kein Verbraucher', () {
      final plan = [
        b('A', 'spule', 'Q1'),
        b('B', 'leuchte', 'P1'),
        b('C', 'spule', '-Q1'),
        b('D', 'spule', 'K1'),
        b('E', 'schliesser', 'Q1'),
      ];
      final kandidaten = (ruf('gehoertZuKandidaten', [plan]) as List)
          .cast<Map>();
      expect([for (final k in kandidaten) k['bmk']], ['Q1', 'K1']);
      expect((ruf('vorschlagGehoertZu', [plan]) as Map)['bmk'], 'K1');
      expect(ruf('vorschlagGehoertZu', [<Object?>[]]), isNull);
    });
  });

  group('Anschlussbezeichnungen', () {
    test('Spule A1/A2, dreipoliges Hauptsymbol 1-2, 3-4, 5-6', () {
      expect(ruf('anschlussVorschlag', [<Object?>[], b('S', 'spule', 'Q1')]), {
        'o': 'A1',
        'u': 'A2',
      });
      final haupt = ruf('anschlussVorschlag', [
        <Object?>[],
        b('H', 'hauptkontakt3', 'Q1'),
      ]) as Map;
      expect(haupt.values.toSet(), {'1', '2', '3', '4', '5', '6'});
    });

    test('die Ordnungsziffer des Hilfskontakts ist je Betriebsmittel frei', () {
      final erster = b('E1', 'schliesser', 'Q1', {'o': '13', 'u': '14'});
      final zweiter = b('E2', 'schliesser', 'Q1');
      expect(
        ruf('anschlussVorschlag', [
          [erster],
          zweiter,
        ]),
        {'o': '23', 'u': '24'},
      );
      // Ein Öffner hat die Funktionsziffern 1 und 2.
      expect(
        ruf('anschlussVorschlag', [
          [erster],
          b('E3', 'oeffner', 'Q1'),
        ]),
        {'o': '21', 'u': '22'},
      );
      // Ein anderes Betriebsmittel fängt wieder bei 1 an.
      expect(
        ruf('anschlussVorschlag', [
          [erster],
          b('E4', 'schliesser', 'K1'),
        ]),
        {'o': '13', 'u': '14'},
      );
    });

    test('Motor trägt keine Bezeichnungen, eine Leuchte hat keine Regel', () {
      expect(
        ruf('anschlussVorschlag', [<Object?>[], b('M', 'motor3', 'M1')]),
        {},
      );
      expect(
        ruf('anschlussVorschlag', [<Object?>[], b('L', 'leuchte', 'P1')]),
        {},
      );
    });
  });

  group('Vorschläge beim Eintippen eines Kennzeichens', () {
    test(
      'die Kennzeichen des Plans, jedes einmal, ohne das eigene Bauteil',
      () {
        final plan = [
          b('A', 'spule', 'Q1'),
          b('B', 'schliesser', '-Q1'),
          b('C', 'taster_s', 'S1'),
          b('D', 'leuchte'),
          b('E', 'spule', 'K7'),
        ];
        expect(ruf('kennzeichenImPlan', [plan, 'E']), ['Q1', 'S1']);
        expect(ruf('kennzeichenImPlan', [plan, 'C']), ['Q1', 'K7']);
      },
    );
  });

  group('Felder der Anschlüsse am Bild des Symbols', () {
    test('je Anschluss ein Feld, keines verdeckt ein anderes, alles passt in '
        'die Eigenschaften', () {
      final fehler =
          js.wert('''
(function () {
  const aus = [];
  PlanBibliothek.gruppen().forEach((g) => PlanBibliothek.typenDerGruppe(g).forEach((e) => {
    if (!e.anschluesse.length || e.anschlussregel === 'fest') return;
    [0, 90, 180, 270].forEach((dreh) => {
      const b = { id: 'B1', typ: e.typ, x: 100, y: 100, dreh: dreh, bmk: '', anschluesse: {}, lage: {} };
      const bild = PlanBeschriftung.anschlussBild(b, PlanSymbole.begrenzung(b));
      const name = e.typ + ' ' + dreh;
      if (bild.felder.map((f) => f.key).join() !== e.anschluesse.map((a) => a.key).join()) aus.push(name + ': Anschlüsse');
      if (bild.breite > 290) aus.push(name + ': ' + bild.breite + ' breit');
      bild.felder.forEach((f, i) => {
        if (f.x < 0 || f.y < 0 || f.x + f.breite > bild.breite || f.y + f.hoehe > bild.hoehe) aus.push(name + ': ' + f.key + ' außerhalb');
        bild.felder.slice(i + 1).forEach((g2) => {
          if (f.x < g2.x + g2.breite && g2.x < f.x + f.breite && f.y < g2.y + g2.hoehe && g2.y < f.y + f.hoehe) aus.push(name + ': ' + f.key + ' und ' + g2.key);
        });
      });
    });
  }));
  return JSON.stringify(aus);
})()
''')!
              as String;
      expect(jsonDecode(fehler), isEmpty);
    });

    test('die Felder stehen wie die Bezeichnungen im Plan', () {
      final felder =
          js.wert('''
(function () {
  const b = { id: 'B1', typ: 'hauptkontakt3', x: 100, y: 100, dreh: 0, bmk: '', anschluesse: {}, lage: {} };
  return JSON.stringify(PlanBeschriftung.anschlussBild(b, PlanSymbole.begrenzung(b)).felder);
})()
''')!
              as String;
      final f = {
        for (final x in (jsonDecode(felder) as List).cast<Map>())
          x['key'] as String: x,
      };
      // Die Pole stehen nebeneinander, oben über unten.
      expect(f['o1']!['x'] as num, lessThan(f['o2']!['x'] as num));
      expect(f['o2']!['x'] as num, lessThan(f['o3']!['x'] as num));
      expect(f['o1']!['y'] as num, lessThan(f['u1']!['y'] as num));
      expect(f['o1']!['x'], f['u1']!['x']);
    });
  });

  group('Strompfadnummern', () {
    // Zwei Zweige: die Spule unter einer Schiene, daneben ein Schließer, der
    // mit einem Knick vom ersten Strompfad abzweigt.
    final plan = {
      'bauteile': [
        {'id': 'B1', 'typ': 'spule', 'x': 100, 'y': 200, 'dreh': 0},
        {'id': 'B2', 'typ': 'schliesser', 'x': 200, 'y': 160, 'dreh': 0},
      ],
      'leitungen': [
        {
          'id': 'V1',
          'punkte': [
            [100, 40],
            [100, 200],
          ],
        },
        {
          'id': 'V2',
          'punkte': [
            [100, 100],
            [200, 100],
            [200, 160],
          ],
        },
      ],
    };
    const zweige = [
      {
        'nr': '1',
        'x1': 100,
        'x2': 100,
        'bauteile': ['B1'],
      },
      {
        'nr': '2',
        'x1': 200,
        'x2': 200,
        'bauteile': ['B2'],
      },
    ];

    List<Map> nummern(String stufe, List<Map<String, Object?>> gespeichert) =>
        (ruf('strompfadNummern', [
          {...plan, 'zweige': zweige, 'strompfade': gespeichert},
          stufe,
          10,
        ]) as List).cast<Map>();

    test('die Nummer steht mittig gerade über dem Zweig, wo er oben beginnt: '
        'an der Schiene oder am Abknicken', () {
      final n = nummern('automatisch', []);
      expect(n.map((p) => p['text']), ['1', '2']);
      expect([n[0]['x'], n[0]['y']], [100, 34]);
      expect([n[1]['x'], n[1]['y']], [200, 94]);
    });

    test('ohne Leitung steht sie über dem Anschluss', () {
      final p = ruf('strompfadPlatz', [plan['bauteile'], [], zweige[0]]) as Map;
      expect([p['x'], p['y']], [100, 194]);
    });

    test('im Hauptstromkreis steht sie über dem mittleren Leiter und der '
        'obersten Schiene', () {
      final p = ruf('strompfadPlatz', [
        [
          b('K1', 'hauptkontakt3')..addAll({'x': 100, 'y': 200}),
        ],
        [
          for (final (i, x) in [100, 120, 140].indexed)
            {
              'punkte': [
                [x, 40 + 20 * i],
                [x, 200],
              ],
            },
        ],
        {
          'bauteile': ['K1'],
        },
      ]) as Map;
      expect([p['x'], p['y']], [120, 34]);
    });

    List<Object?> schiene(int y) => [
      ...plan['bauteile']!,
      {'id': 'B9', 'typ': 'schiene', 'x': 0, 'y': y, 'laenge': 300},
    ];

    List<Object?> hoehen(List<Object?> bauteile, List<Object?> zweigliste) => [
      for (final p in ruf('strompfadNummern', [
        {
          'bauteile': bauteile,
          'leitungen': plan['leitungen'],
          'zweige': zweigliste,
          'strompfade': [],
        },
        'automatisch',
        10,
      ]) as List)
        (p as Map)['y'],
    ];

    test('läge sie auf einer Linie, rückt sie darüber', () {
      // Die Schiene 10 Pixel über dem Abknicken des zweiten Zweigs.
      expect(hoehen(schiene(90), zweige), [34, 84]);
    });

    test('über derselben Stelle rückt die zweite Nummer eine Zeile höher', () {
      expect(hoehen(plan['bauteile']!, [zweige[0], zweige[0]]), [34, 16]);
    });

    test(
      'von Hand: je Zweig ein Platz, leer oder mit der gespeicherten Nummer',
      () {
        final n = nummern('von_hand', [
          {'x': 200, 'nr': '7'},
        ]);
        expect(n.map((p) => [p['zweig'], p['text'], p['index']]), [
          ['1', '', -1],
          ['2', '7', 0],
        ]);
        expect(n[0]['neuX'], 100);
      },
    );

    test('von Hand: eine Nummer ohne Strompfad und eine zweite am selben '
        'bleiben sichtbar', () {
      final n = nummern('von_hand', [
        {'x': 100, 'nr': '1'},
        {'x': 110, 'nr': '2'},
        {'x': 400, 'nr': '3'},
      ]);
      final uebrige = n.where((p) => p['zweig'] == null).toList();
      expect(uebrige.map((p) => [p['text'], p['index'], p['y']]), [
        ['2', 1, -4],
        ['3', 2, -4],
      ]);
    });
  });

  group('Plätze der Beschriftungen', () {
    setUpAll(() {
      js.ausfuehren('''
globalThis.ueberschneidungen = function (plan) {
  // Berühren gilt nicht als Überdecken: Die Rechtecke werden um einen Hauch verkleinert, die Prüfung ist die des Modells.
  const innen = (r) => ({ x1: r.x1 + 0.01, y1: r.y1 + 0.01, x2: r.x2 - 0.01, y2: r.y2 - 0.01 });
  const schnitt = (a, b) => PlanModell.ueberlappenRechtecke(innen(a), innen(b));
  const marken = [];
  const koerper = [];
  plan.bauteile.forEach((b) => {
    if (b.typ === 'schiene') return;
    const k = PlanSymbole.begrenzung(b);
    koerper.push({ id: b.id, k: k });
    PlanBeschriftung.marken(b, k, EditorTeile.textBreite).forEach((m) => marken.push({ id: b.id, name: m.name, m: m }));
  });
  const strecken = [];
  plan.leitungen.forEach((l) => {
    if (!l.punkte) return;
    for (let i = 1; i < l.punkte.length; i++) {
      const a = l.punkte[i - 1];
      const c = l.punkte[i];
      strecken.push({ x1: Math.min(a[0], c[0]) - 0.5, x2: Math.max(a[0], c[0]) + 0.5, y1: Math.min(a[1], c[1]) - 0.5, y2: Math.max(a[1], c[1]) + 0.5 });
    }
  });
  const fehler = [];
  marken.forEach((m, i) => {
    marken.forEach((o, j) => { if (j > i && schnitt(m.m, o.m)) fehler.push(m.id + '.' + m.name + ' x ' + o.id + '.' + o.name); });
    koerper.forEach((c) => { if (c.id !== m.id && schnitt(m.m, c.k)) fehler.push(m.id + '.' + m.name + ' x Körper ' + c.id); });
    strecken.forEach((s) => { if (schnitt(m.m, s)) fehler.push(m.id + '.' + m.name + ' x Leitung'); });
  });
  return fehler;
};
''');
    });

    for (final beispiel in [
      'selbsthaltung',
      'wendeschuetz',
      'stern-dreieck',
      'wendeschuetz-logo',
    ]) {
      test('$beispiel: Beschriftungen der Musterlösung überdecken nichts', () {
        final plan = File(
          'test/stromlaufplan/beispiele/$beispiel/loesungen/muster.json',
        ).readAsStringSync();
        expect(js.rufe('ueberschneidungen', [jsonDecode(plan)]), isEmpty);
      });
    }
  });
  group('startwerte', () {
    Map<String, Object?> stufe(String kennzeichen, String anschluesse) => {
      'kennzeichen': kennzeichen,
      'anschluesse': anschluesse,
      'strompfade': 'automatisch',
    };

    Map<String, Object?> startwerte(
      List<Object?> plan,
      String typ,
      Map<String, Object?> stufen,
      bool erstellen,
    ) => (ruf('startwerte', [plan, typ, stufen, erstellen]) as Map).cast();

    test(
      'in der Stufe automatisch bekommt ein Hauptsymbol seine Vorschläge',
      () {
        expect(
          startwerte(
            [b('A', 'spule', 'Q1')],
            'spule',
            stufe('automatisch', 'automatisch'),
            false,
          ),
          {
            'bmk': 'Q2',
            'anschluesse': {'o': 'A1', 'u': 'A2'},
          },
        );
      },
    );

    test('in den anderen Stufen bekommt es nichts', () {
      for (final st in ['freitext', 'auswahlliste']) {
        expect(
          startwerte([b('A', 'spule', 'Q1')], 'spule', stufe(st, st), false),
          isEmpty,
        );
      }
    });

    test('im Erstellmodus ist alles vorbelegt, auch bei der Stufe '
        'Auswahlliste', () {
      // `stufen` setzt im Erstellmodus nur auswahlliste; vorbelegt wird
      // trotzdem mit dem automatischen Vorschlag.
      expect(
        startwerte(
          [b('A', 'spule', 'Q1')],
          'spule',
          (ruf('stufen', [null, true]) as Map).cast(),
          true,
        ),
        {
          'bmk': 'Q2',
          'anschluesse': {'o': 'A1', 'u': 'A2'},
        },
      );
    });

    test('im Erstellmodus bekommt ein Kontakt das Kennzeichen des letzten '
        'Betriebsmittels und dessen Bezeichnungen', () {
      final plan = [b('A', 'spule', 'Q1'), b('B', 'spule', 'K1')];
      final w = startwerte(
        plan,
        'schliesser',
        (ruf('stufen', [null, true]) as Map).cast(),
        true,
      );
      expect(w['bmk'], 'K1');
      expect(w['anschluesse'], isNotNull);
      expect(
        (w['anschluesse'] as Map).values,
        everyElement(matches(RegExp(r'^[1-9][1-4]$'))),
      );
    });

    test('ohne Betriebsmittel hat ein Kontakt kein Kennzeichen, aber '
        'Bezeichnungen nach der Regel', () {
      final w = startwerte(
        [],
        'schliesser',
        (ruf('stufen', [null, true]) as Map).cast(),
        true,
      );
      expect(w.containsKey('bmk'), isFalse);
    });

    test('Text, Quelle und Unbekanntes bekommen nichts', () {
      expect(
        startwerte([], 'text', stufe('automatisch', 'automatisch'), true),
        isEmpty,
      );
      expect(
        startwerte(
          [],
          'gibtEsNicht',
          stufe('automatisch', 'automatisch'),
          true,
        ),
        isEmpty,
      );
    });
  });

  group('Symbole eines Betriebsmittels', () {
    final plan = [
      b('B1', 'taster_s', 'S2'),
      b('B2', 'taster_oe', ' -S2 '),
      b('B3', 'spule', 'Q1'),
      b('B4', 'schliesser', 'Q1'),
      b('B5', 'oeffner'),
      b('B6', 'spule'),
      b('B7', 'text', 'S2'),
    ];
    Object? symbole(String id) => ruf('betriebsmittelSymbole', [plan, id]);
    Object? zugehoerige(List<String> gewaehlt, [String? unterZeiger]) =>
        ruf('zugehoerigeSymbole', [plan, gewaehlt, unterZeiger]);

    test('gleiches Kennzeichen gehört zusammen, auch mit führendem „-“', () {
      expect(symbole('B1'), ['B1', 'B2']);
      expect(symbole('B4'), ['B3', 'B4']);
    });

    test('ohne Kennzeichen, freier Text und Unbekanntes gehören zu nichts', () {
      expect(symbole('B5'), isEmpty);
      expect(symbole('B6'), isEmpty);
      expect(symbole('B7'), isEmpty);
      expect(symbole('B99'), isEmpty);
    });

    test('markiert werden nur die übrigen', () {
      expect(zugehoerige([]), isEmpty);
      expect(zugehoerige([], 'B1'), ['B2']);
      expect(zugehoerige(['B1']), ['B2']);
      expect(zugehoerige(['B1', 'B2']), isEmpty);
      expect(zugehoerige(['B1'], 'B2'), ['B2']);
      expect(zugehoerige(['B1'], 'B3'), ['B2', 'B4']);
    });

    test('dieselbe Zuordnung wie im Simulationskern', () {
      for (final aufgabe in [
        'selbsthaltung',
        'wendeschuetz',
        'stern-dreieck',
        'wendeschuetz-logo',
      ]) {
        final schaltung = File(
          'test/stromlaufplan/beispiele/$aufgabe/loesungen/muster.json',
        ).readAsStringSync();
        final abweichungen = js.wert(
          '(function () { const s = $schaltung; '
          'const anlage = PlanSim.uebersetze(null, s); const aus = []; '
          'anlage.betriebsmittel.forEach(function (bm) { '
          'if (bm.kennzeichen === "") return; '
          'const soll = bm.haupt.concat(bm.abhaengige).sort().join(); '
          'bm.haupt.concat(bm.abhaengige).forEach(function (id) { '
          'const ist = PlanBeschriftung.betriebsmittelSymbole(s.bauteile, id).sort().join(); '
          'if (ist !== soll) aus.push(id); }); }); '
          'return anlage.betriebsmittel.length + "|" + aus.join(); })()',
        );
        expect(abweichungen, matches(RegExp(r'^[1-9]\d*\|$')), reason: aufgabe);
      }
    });
  });
}
