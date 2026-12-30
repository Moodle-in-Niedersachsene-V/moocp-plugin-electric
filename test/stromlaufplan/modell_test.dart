import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';

/// Das Modell des Stromlaufplan-Editors (`editor/modell.js`): Bearbeiten mit
/// Rückgängig, Abfragen, Format und Strukturschlüssel. Das Modell lebt in der
/// Engine; die Hilfe `T` dort ruft eine Methode über ihren Pfad auf.
void main() {
  late PlanEditorZugriff js;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
    js.ausfuehren('''
globalThis.T = {
  m: null,
  sei: null,
  neu: function (optionen) { T.m = new PlanModell({}, optionen); return true; },
  ruf: function (pfad, args) {
    const teile = pfad.split('.');
    let ziel = T;
    for (let i = 0; i < teile.length - 1; i++) ziel = ziel[teile[i]];
    return ziel[teile[teile.length - 1]].apply(ziel, args);
  },
  seitenNeu: function (anfaenge, ohneLeerenAnfang) {
    T.sei = new EditorTeile.Seiten({}, true, {
      name: 'Plan',
      neuesModell: function () { return new PlanModell({}); },
      leererAnfang: ohneLeerenAnfang ? undefined : function () { return { bauteile: [], leitungen: [] }; },
      anfaenge: anfaenge,
    });
    return T.sei.liste.map(function (s) { return s.id; });
  },
  // Ein Modell einer Aufgabe mit gesperrter Vorgabe; es beginnt mit der Vorgabe, jedes Teil fest (wie der Editor).
  neuGesperrt: function (vorgabe, gesperrt) {
    T.m = new PlanModell({ vorgabe_gesperrt: gesperrt !== false, ausgangsstellung: vorgabe });
    T.m.lade(PlanModell.mitFestenTeilen(vorgabe));
    T.m.vergissVerlauf();
    return true;
  },
  // Die Programmansicht öffnet das Programm des Bauteils `id`; `programm` ist der Stand, mit dem ihr Editor beginnt.
  sitzung: function (id, programm, leer) {
    T.s = new PlanProgramm.Sitzung(T.m, id);
    if (leer) T.s.beginneLeer();
    T.s.beginne(programm);
    return true;
  },
  neuEditor: function () {
    // Körper wie die Zeichnung der Symbole: Der Rand liegt auf der Anschlusslinie.
    const breite = { schliesser: [-9, 0], spule: [-12, 12], leuchte: [-10, 10] };
    T.m = new PlanModell({}, { koerper: function (b) {
      const k = breite[b.typ];
      return k ? { x1: b.x + k[0], y1: b.y, x2: b.x + k[1], y2: b.y + 40 } : null;
    } });
    return true;
  },
  schiebeInEinemSchritt: function (ids, dx, dy) {
    return T.m.buche(function () {
      const e = T.m.verschiebe(ids, dx, dy);
      if (e.ok) T.m.legeAb(ids);
      return e;
    });
  },
  veraendert: function (id) { return T.sei.veraendert(T.sei.finde(id)); },
  seiteDazu: function (id, titel, plan) { T.sei.fuegeHinzu(id, titel, plan); return true; },
};
''');
  });

  tearDownAll(() => js.freigeben());

  setUp(() => js.rufe('T.neu'));

  // ---------------- Zugriff ----------------
  Object? ruf(String methode, [List<Object?> argumente = const []]) =>
      js.rufe('T.ruf', ['m.$methode', argumente]);

  Map<String, Object?> erg(
    String methode, [
    List<Object?> argumente = const [],
  ]) => (ruf(methode, argumente) as Map).cast();

  Map<String, Object?> plan() => (ruf('schaltung') as Map).cast();

  String text(Object? wert) => jsonEncode(wert);

  void lade(Map<String, Object?> schaltung) {
    expect(ruf('lade', [schaltung]), isTrue);
    ruf('vergissVerlauf');
  }

  List<Map<String, Object?>> bauteile() =>
      (plan()['bauteile'] as List).cast<Map<String, Object?>>();

  List<Map<String, Object?>> leitungen() =>
      (plan()['leitungen'] as List).cast<Map<String, Object?>>();

  test('ein Plan mit Not-Halt als Schließer lässt sich weiter öffnen', () {
    lade({
      'bauteile': [
        {'id': 'B1', 'typ': 'nothalt_s', 'x': 100, 'y': 100, 'bmk': 'S0'},
      ],
      'leitungen': <Object?>[],
    });
    expect(bauteile().single['typ'], 'nothalt_s');
  });

  Map<String, Object?> bauteil(String id) =>
      bauteile().singleWhere((b) => b['id'] == id);

  Object? punkte(String id) =>
      leitungen().singleWhere((l) => l['id'] == id)['punkte'];

  Map<String, Object?> b(
    String id,
    String typ,
    int x,
    int y, [
    Map<String, Object?> mehr = const {},
  ]) => {'id': id, 'typ': typ, 'x': x, 'y': y, ...mehr};

  Map<String, Object?> v(String id, List<List<int>> punkte) => {
    'id': id,
    'punkte': punkte,
  };

  Map<String, Object?> schaltung(
    List<Map<String, Object?>> bauteile, [
    List<Map<String, Object?>> leitungen = const [],
    List<Map<String, Object?>>? strompfade,
  ]) => {
    'bauteile': bauteile,
    'leitungen': leitungen,
    'strompfade': ?strompfade,
  };

  /// Prüft die Bearbeitung: gebucht (ein Schritt), Rückgängig stellt den Plan
  /// exakt wieder her, Wiederholen ebenso.
  void gebuchtUndUmkehrbar(void Function() bearbeitung) {
    final vorher = text(plan());
    final schritteVorher = ruf('kannRueckgaengig');
    bearbeitung();
    final nachher = text(plan());
    expect(nachher, isNot(vorher));
    expect(ruf('kannRueckgaengig'), isTrue);
    expect(ruf('rueckgaengig'), isTrue);
    expect(text(plan()), vorher);
    expect(ruf('kannRueckgaengig'), schritteVorher);
    expect(ruf('wiederholen'), isTrue);
    expect(text(plan()), nachher);
  }

  Map<String, Object?> netze(Map<String, Object?> s) =>
      (js.rufe('PlanSim.netze', [s]) as Map).cast();

  List<Object?> fehlerVon(Map<String, Object?> s) =>
      ((js.rufe('PlanSim.lies', [s]) as Map)['fehler'] as List);

  // Ein senkrechter Zweig: Schließer S1 mit o (100,100) und u (100,140), Spule
  // K1 mit o (100,200) und u (100,240), dazwischen die Leitung V1.
  Map<String, Object?> zweig() => schaltung(
    [
      b('B1', 'schliesser', 100, 100, {'bmk': 'K1'}),
      b('B2', 'spule', 100, 200, {'bmk': 'Q1'}),
    ],
    [
      v('V1', [
        [100, 140],
        [100, 200],
      ]),
    ],
  );

  group('gesperrte Vorgabe', () {
    // Schließer K1 über Spule Q1, dazu eine Schiene; eine Leitung mit Knick für den inneren Abschnitt.
    Map<String, Object?> vorgabe() => schaltung(
      [
        b('B1', 'schliesser', 100, 100, {'bmk': 'K1'}),
        b('B2', 'spule', 100, 200, {'bmk': 'Q1'}),
        b('B3', 'schiene', 40, 40, {'leiter': 'L1', 'laenge': 200}),
        b('B4', 'leuchte', 300, 200, {'bmk': 'P1'}),
      ],
      [
        v('V1', [
          [100, 140],
          [100, 200],
        ]),
        v('V2', [
          [100, 100],
          [100, 70],
          [160, 70],
          [160, 40],
        ]),
      ],
    );

    Map<String, Object?> fest(Map<String, Object?> s) =>
        (js.rufe('PlanModell.mitFestenTeilen', [s]) as Map).cast();

    void gesperrt([Map<String, Object?>? v]) =>
        js.rufe('T.neuGesperrt', [v ?? vorgabe()]);

    /// Die Bearbeitung wird mit einem Satz abgelehnt und ändert nichts.
    void abgelehnt(Map<String, Object?> r, String teil) {
      expect(r['ok'], isFalse);
      expect(r['fehler'], contains('gesperrten Vorgabe'));
      expect(r['fehler'], contains(teil));
    }

    test('mitFestenTeilen setzt fest an jedes Bauteil und jede Leitung', () {
      final v0 = vorgabe();
      final f = fest(v0);
      for (final x in [...f['bauteile'] as List, ...f['leitungen'] as List]) {
        expect((x as Map)['fest'], isTrue);
      }
      expect(
        [
          ...v0['bauteile'] as List,
          ...v0['leitungen'] as List,
        ].every((x) => !(x as Map).containsKey('fest')),
        isTrue,
        reason: 'die Vorlage bleibt unverändert',
      );
    });

    test('fest steht im Stand und kommt unverändert wieder heraus', () {
      gesperrt();
      expect(plan(), fest(vorgabe()));
    });

    test('ein festes Bauteil lässt sich nicht verschieben', () {
      gesperrt();
      final vorher = text(plan());
      abgelehnt(
        erg('verschiebe', [
          ['B1'],
          40,
          0,
        ]),
        'Schließer K1',
      );
      abgelehnt(
        erg('verschiebe', [
          ['B1', 'B2'],
          0,
          40,
        ]),
        'weitere',
      );
      expect(text(plan()), vorher);
      expect(ruf('kannRueckgaengig'), isFalse);
    });

    test('auch das Ziehen (mit Anfangszustand) wird abgelehnt', () {
      gesperrt();
      final vorher = ruf('merke');
      abgelehnt(
        erg('verschiebe', [
          ['B1'],
          40,
          0,
          vorher,
        ]),
        'Schließer K1',
      );
    });

    test('ein festes Bauteil lässt sich nicht drehen', () {
      gesperrt();
      final vorher = text(plan());
      abgelehnt(
        erg('drehe', [
          ['B2'],
          90,
        ]),
        'Spule Q1',
      );
      expect(text(plan()), vorher);
    });

    test(
      'ein festes Bauteil und eine feste Leitung lassen sich nicht löschen',
      () {
        gesperrt();
        final vorher = text(plan());
        abgelehnt(
          erg('loesche', [
            ['B1'],
          ]),
          'Schließer K1',
        );
        abgelehnt(
          erg('loesche', [
            ['V1'],
          ]),
          'Die Leitung',
        );
        abgelehnt(
          erg('loesche', [
            ['B3', 'V2'],
          ]),
          'weitere',
        );
        expect(text(plan()), vorher);
      },
    );

    test('ein festes Bauteil lässt sich nicht umbeschriften', () {
      gesperrt();
      final vorher = text(plan());
      abgelehnt(
        erg('beschrifte', [
          'B1',
          {'bmk': 'S9'},
        ]),
        'Schließer K1',
      );
      abgelehnt(
        erg('beschrifte', [
          'B1',
          {'text': 'neu'},
        ]),
        'umbeschriften',
      );
      abgelehnt(
        erg('beschrifte', [
          'B4',
          {
            'anschluesse': {'o': 'X1'},
          },
        ]),
        'Leuchte',
      );
      expect(text(plan()), vorher);
    });

    test('auch ein Endabschnitt einer festen Leitung bleibt stehen', () {
      gesperrt();
      final vorher = text(plan());
      abgelehnt(
        erg('verschiebeAbschnitt', [
          'V1',
          0,
          [140, 170],
        ]),
        'Die Leitung',
      );
      expect(text(plan()), vorher);
    });

    test('eine feste Schiene lässt sich nicht verlängern, eine feste Leitung nicht im Abschnitt verschieben', () {
      gesperrt();
      final vorher = text(plan());
      abgelehnt(erg('verlaengereSchiene', ['B3', 'ende', 400]), 'Schiene');
      abgelehnt(
        erg('verschiebeAbschnitt', [
          'V2',
          1,
          [100, 90],
        ]),
        'Die Leitung',
      );
      expect(text(plan()), vorher);
    });

    test('dass die festen stehen bleiben, steht in Einzahl oder Mehrzahl', () {
      gesperrt();
      String satz(List<String> ids) =>
          ruf('festBleibtSatz', [ids, 'löschen']) as String;
      expect(satz(['B1']), endsWith('nicht löschen. Es bleibt stehen.'));
      expect(
        satz(['B1', 'B4']),
        endsWith('nicht löschen. Sie bleiben stehen.'),
      );
      expect(satz([]), '');
    });

    test('die Lage einer Beschriftung bleibt frei', () {
      gesperrt();
      final r = erg('verschiebeMarke', [
        'B1',
        'bmk',
        [10, -4],
      ]);
      expect(r['ok'], isTrue);
      expect(bauteil('B1')['lage'], {
        'bmk': [10, -4],
      });
      expect(bauteil('B1')['fest'], isTrue);
    });

    test('freie Teile lassen sich wie sonst bearbeiten', () {
      gesperrt();
      final neu = erg('legeAn', ['leuchte', 300, 400]);
      expect(neu['ok'], isTrue);
      final id = neu['id'] as String;
      expect(bauteil(id).containsKey('fest'), isFalse);
      expect(
        erg('verschiebe', [
          [id],
          40,
          0,
        ])['ok'],
        isTrue,
      );
      expect(
        erg('drehe', [
          [id],
          90,
        ])['ok'],
        isTrue,
      );
      expect(
        erg('beschrifte', [
          id,
          {'bmk': 'P7'},
        ])['ok'],
        isTrue,
      );
      expect(
        erg('loesche', [
          [id],
        ])['ok'],
        isTrue,
      );
      expect(bauteile(), hasLength(4));
    });

    test('Leitungen enden an festen Anschlüssen, Schienen und Leitungen', () {
      gesperrt();
      final id = erg('legeAn', ['leuchte', 300, 400])['id'] as String;
      final anAnschluss = erg('zieheLeitung', [
        {'bauteil': 'B2', 'key': 'u'},
        {'bauteil': id, 'key': 'o'},
      ]);
      expect(anAnschluss['ok'], isTrue, reason: '$anAnschluss');
      final anSchiene = erg('zieheLeitung', [
        {
          'schiene': 'B3',
          'punkt': [200, 40],
        },
        {'bauteil': id, 'key': 'u'},
      ]);
      expect(anSchiene['ok'], isTrue, reason: '$anSchiene');
      final anLeitung = erg('zieheLeitung', [
        {
          'leitung': 'V1',
          'punkt': [100, 170],
        },
        {'bauteil': 'B4', 'key': 'o'},
      ]);
      expect(anLeitung['ok'], isTrue, reason: '$anLeitung');
      for (final l in leitungen().where(
        (l) => l['id'] != 'V1' && l['id'] != 'V2',
      )) {
        expect(l.containsKey('fest'), isFalse);
      }
    });

    test(
      'ein festes Teil bleibt, wenn das Bauteil an seinem Ende gelöscht wird',
      () {
        gesperrt();
        final id = erg('legeAn', ['leuchte', 300, 400])['id'] as String;
        erg('zieheLeitung', [
          {
            'leitung': 'V1',
            'punkt': [100, 170],
          },
          {'bauteil': id, 'key': 'o'},
        ]);
        expect(
          erg('loesche', [
            [id],
          ])['ok'],
          isTrue,
        );
        expect(leitungen().map((l) => l['id']), ['V1', 'V2']);
        expect(leitungen().every((l) => l['fest'] == true), isTrue);
      },
    );

    test('ein Bauteil, das eine feste Leitung aufschnitte, wird abgelehnt', () {
      gesperrt();
      final vorher = text(plan());
      final r = erg('legeAn', ['schliesser', 100, 150]);
      expect(r['ok'], isFalse);
      expect(r['fehler'], contains('Leitung der gesperrten Vorgabe'));
      expect(text(plan()), vorher);
      // Ohne die Option schneidet es die Leitung auf (wie immer).
      js.rufe('T.neuGesperrt', [vorgabe(), false]);
      expect(erg('legeAn', ['schliesser', 100, 150])['ok'], isTrue);
    });

    test(
      'ein freies Bauteil lässt sich nicht auf eine feste Leitung ziehen',
      () {
        gesperrt();
        final id = erg('legeAn', ['schliesser', 400, 300])['id'] as String;
        final r = erg('verschiebe', [
          [id],
          -300,
          -150,
        ]);
        expect(r['ok'], isFalse, reason: '$r');
        expect(r['fehler'], contains('Leitung der gesperrten Vorgabe'));
      },
    );

    test('Rückgängig und Wiederholen entfernen nie ein festes Teil', () {
      gesperrt();
      final id = erg('legeAn', ['leuchte', 300, 400])['id'] as String;
      erg('verschiebe', [
        [id],
        40,
        0,
      ]);
      erg('zieheLeitung', [
        {'bauteil': 'B2', 'key': 'u'},
        {'bauteil': id, 'key': 'o'},
      ]);
      while (ruf('kannRueckgaengig') == true) {
        ruf('rueckgaengig');
      }
      expect(plan(), fest(vorgabe()));
      while (ruf('kannWiederholen') == true) {
        ruf('wiederholen');
      }
      expect(bauteile().where((x) => x['fest'] == true), hasLength(4));
      expect(leitungen().where((x) => x['fest'] == true), hasLength(2));
    });

    test('ohne die Option liest das Modell fest nie', () {
      js.rufe('T.neuGesperrt', [vorgabe(), false]);
      expect(
        erg('verschiebe', [
          ['B1'],
          40,
          0,
        ])['ok'],
        isTrue,
      );
      expect(
        erg('beschrifte', [
          'B2',
          {'bmk': 'Q5'},
        ])['ok'],
        isTrue,
      );
      expect(
        erg('loesche', [
          ['B4'],
        ])['ok'],
        isTrue,
      );
      expect(ruf('istFest', ['B3']), isFalse);
    });

    group('Stand laden', () {
      test(
        'ein Stand mit der Vorgabe und mehr wird angenommen und festgesetzt',
        () {
          gesperrt();
          final stand = fest(vorgabe());
          (stand['bauteile'] as List).add({
            ...b('B5', 'leuchte', 300, 400),
            'fest': true,
          });
          final r = erg('pruefeVorgabe', [stand]);
          final s = (r['schaltung'] as Map).cast<String, Object?>();
          expect(r.containsKey('fehler'), isFalse);
          final b5 = (s['bauteile'] as List).cast<Map>().singleWhere(
            (x) => x['id'] == 'B5',
          );
          expect(
            b5.containsKey('fest'),
            isFalse,
            reason: 'fest gilt nur für die Vorgabe',
          );
          expect(
            (s['bauteile'] as List).cast<Map>().where((x) => x['fest'] == true),
            hasLength(4),
          );
        },
      );

      test('ein Stand ohne fest-Zeichen bekommt sie an der Vorgabe', () {
        gesperrt();
        final r = erg('pruefeVorgabe', [vorgabe()]);
        expect(r['schaltung'], fest(vorgabe()));
      });

      test('ein Stand, dem ein Teil der Vorgabe fehlt, wird abgelehnt', () {
        gesperrt();
        final stand = fest(vorgabe());
        (stand['bauteile'] as List).removeAt(0);
        final r = erg('pruefeVorgabe', [stand]);
        expect(r['fehler'], contains('„Schließer K1“ fehlt'));
        expect(r.containsKey('schaltung'), isFalse);
      });

      test('ein verändertes Teil wird abgelehnt, jedes nach Namen', () {
        gesperrt();
        final stand = fest(vorgabe());
        (stand['bauteile'] as List)[1]['bmk'] = 'Q9';
        (stand['bauteile'] as List)[2]['x'] = 80;
        final r = erg('pruefeVorgabe', [stand]);
        expect(r['fehler'], contains('„Spule Q1“ ist anders'));
        expect(r['fehler'], contains('„Schiene“ ist anders'));
      });

      test('eine veränderte oder fehlende Leitung wird abgelehnt', () {
        gesperrt();
        final stand = fest(vorgabe());
        (stand['leitungen'] as List).removeAt(1);
        expect(
          erg('pruefeVorgabe', [stand])['fehler'],
          contains('eine Leitung fehlt oder verläuft anders'),
        );
        final zwei = fest(vorgabe());
        (zwei['leitungen'] as List)[0]['punkte'] = [
          [100, 140],
          [120, 140],
          [120, 200],
          [100, 200],
        ];
        (zwei['leitungen'] as List).removeAt(1);
        expect(
          erg('pruefeVorgabe', [zwei])['fehler'],
          contains('2 Leitungen fehlen oder verlaufen anders'),
        );
      });

      test('die Lage einer Beschriftung und freie Teile ändern nichts', () {
        gesperrt();
        final stand = fest(vorgabe());
        (stand['bauteile'] as List)[0]['lage'] = {
          'bmk': [5, 5],
        };
        (stand['bauteile'] as List).add(b('B7', 'leuchte', 300, 400));
        expect(erg('pruefeVorgabe', [stand]).containsKey('fehler'), isFalse);
      });

      test('der freie Text eines festen Teils gehört nicht zum Vergleich', () {
        gesperrt();
        final stand = fest(vorgabe());
        (stand['bauteile'] as List)[1]['text'] = 'anderer Text';
        expect(erg('pruefeVorgabe', [stand]).containsKey('fehler'), isFalse);
      });

      test('ohne die Option wird jeder Stand unverändert angenommen', () {
        js.rufe('T.neuGesperrt', [vorgabe(), false]);
        final r = erg('pruefeVorgabe', [schaltung([])]);
        expect(r, {'schaltung': schaltung([])});
        expect(ruf('vorgabeAbweichung', [schaltung([])]), isNull);
      });
    });

    test('Seiten: die Seite der Lernenden beginnt mit festen Teilen, die Musterlösung ohne', () {
      final r = js.wert('''
(function () {
  var vorgabe = ${jsonEncode(vorgabe())};
  var aufgabe = { vorgabe_gesperrt: true, ausgangsstellung: vorgabe, musterloesung: vorgabe };
  var sei = new EditorTeile.Seiten(aufgabe, true, {
    name: 'Plan',
    neuesModell: function (a) { return new PlanModell(a); },
    leererAnfang: function () { return { bauteile: [], leitungen: [] }; },
    anfaenge: { eigen: PlanModell.mitFestenTeilen(vorgabe), muster: vorgabe },
  });
  return [sei.finde('eigen').modell.istFest('B1'), sei.finde('muster').modell.istFest('B1'), sei.finde('muster').modell.vorgabeGesperrt];
})()
''');
      expect(r, [true, false, true]);
    });
  });

  group('legeAn', () {
    test('platzFehler nennt, was legeAn ablehnt, und ändert nichts', () {
      js.rufe('T.neuEditor');
      erg('legeAn', ['spule', 100, 200]);
      final vorher = plan();
      Object? pruefe(int x, int y) => js.wert(
        '(function () { var n = T.m.neuesBauteil("spule", $x, $y, {}); '
        'return T.m.platzFehler(n.bauteil); })()',
      );
      expect(pruefe(100, 210), contains('läge auf'));
      expect(pruefe(300, 200), isNull);
      expect(plan(), vorher);
      expect(erg('legeAn', ['spule', 100, 210])['fehler'], pruefe(100, 210));
    });

    test('neuesBauteil ist, was legeAn anlegt, und ändert nichts', () {
      final felder = {'leiter': 'N'};
      final vorschau =
          (erg('neuesBauteil', ['schiene', 43, 57, felder])['bauteil'] as Map)
              .cast<String, Object?>();
      expect(bauteile(), isEmpty);
      final id = erg('legeAn', ['schiene', 43, 57, felder])['id'];
      final angelegt = bauteile().single;
      expect(angelegt['id'], id);
      for (final feld in ['typ', 'x', 'y', 'leiter', 'laenge']) {
        expect(angelegt[feld], vorschau[feld], reason: feld);
      }
    });

    test('setzt das Bauteil aufs Raster und lässt Vorgabewerte weg', () {
      final r = erg('legeAn', ['spule', 103, 207]);
      expect(r, {'ok': true, 'id': 'B1'});
      expect(plan(), {
        'bauteile': [
          {'id': 'B1', 'typ': 'spule', 'x': 100, 'y': 210},
        ],
        'leitungen': [],
      });
    });

    test('ist ein Rückgängig-Schritt', () {
      gebuchtUndUmkehrbar(() => ruf('legeAn', ['spule', 100, 200]));
      ruf('rueckgaengig');
      expect(bauteile(), isEmpty);
    });

    test('eine Schiene bekommt Leiter und Länge, Felder überschreiben', () {
      ruf('legeAn', ['schiene', 40, 40]);
      ruf('legeAn', [
        'schiene',
        40,
        80,
        {'leiter': 'N', 'laenge': 300},
      ]);
      expect(bauteile(), [
        {
          'id': 'B1',
          'typ': 'schiene',
          'x': 40,
          'y': 40,
          'leiter': 'L1',
          'laenge': 200,
        },
        {
          'id': 'B2',
          'typ': 'schiene',
          'x': 40,
          'y': 80,
          'leiter': 'N',
          'laenge': 300,
        },
      ]);
      expect(fehlerVon(plan()), isEmpty);
    });

    test('Anfangswerte: Kennzeichen, Text, Anschlüsse, Zeit, Drehung', () {
      ruf('legeAn', [
        'spule_anzug',
        100,
        100,
        {
          'bmk': 'K1',
          'text': 'Zeitrelais',
          'zeit': 5,
          'dreh': 90,
          'anschluesse': {'o': 'A1', 'u': 'A2'},
        },
      ]);
      expect(bauteile().single, {
        'id': 'B1',
        'typ': 'spule_anzug',
        'x': 100,
        'y': 100,
        'dreh': 90,
        'bmk': 'K1',
        'text': 'Zeitrelais',
        'zeit': 5,
        'anschluesse': {'o': 'A1', 'u': 'A2'},
      });
    });

    test('unbekannter Typ und ungültige Felder werden mit Satz abgelehnt', () {
      final r = erg('legeAn', ['gibtsnicht', 0, 0]);
      expect(r['ok'], isFalse);
      expect(r['fehler'], contains('gibtsnicht'));
      expect(
        erg('legeAn', [
          'spule',
          0,
          0,
          {'zeit': 5},
        ])['fehler'],
        contains('Zeit'),
      );
      expect(
        erg('legeAn', [
          'schiene',
          0,
          0,
          {'dreh': 90},
        ])['fehler'],
        contains('drehen'),
      );
      expect(bauteile(), isEmpty);
      expect(ruf('kannRueckgaengig'), isFalse);
    });

    test('Kennungen sind frisch, gültig und werden nicht wiederverwendet', () {
      lade(
        schaltung(
          [b('B5', 'spule', 0, 0), b('Q_1', 'schliesser', 100, 0)],
          [
            v('V3', [
              [100, 40],
              [100, 100],
            ]),
          ],
        ),
      );
      final a = erg('legeAn', ['spule', 200, 0])['id'];
      final c = erg('legeAn', ['spule', 300, 0])['id'];
      expect(a, 'B6');
      expect(c, 'B7');
      ruf('loesche', [c]);
      expect(erg('legeAn', ['spule', 300, 0])['id'], 'B8');
      expect(fehlerVon(plan()), isEmpty);
      for (final bt in bauteile()) {
        expect(bt['id'], matches(RegExp(r'^[A-Za-z0-9_-]+$')));
      }
    });

    test('auf eine Leitung gelegt schneidet es sie auf', () {
      lade(
        schaltung(
          [b('B1', 'spule', 300, 0)],
          [
            v('V1', [
              [100, 0],
              [100, 200],
            ]),
          ],
        ),
      );
      final vorher = text(plan());
      final r = erg('legeAn', ['schliesser', 100, 60]);
      expect(r['id'], 'B2');
      expect(leitungen(), [
        v('V1', [
          [100, 0],
          [100, 60],
        ]),
        v('V2', [
          [100, 100],
          [100, 200],
        ]),
      ]);
      expect(ruf('rueckgaengig'), isTrue);
      expect(text(plan()), vorher);
    });

    test('mit nur einem Anschluss auf der Leitung wird nichts geschnitten', () {
      lade(
        schaltung([], [
          v('V1', [
            [100, 0],
            [100, 200],
          ]),
        ]),
      );
      ruf('legeAn', ['schliesser', 100, 180]);
      expect(leitungen(), hasLength(1));
    });

    test('ein Stück ohne Länge fällt weg: das Bauteil ersetzt die Leitung', () {
      lade(
        schaltung([], [
          v('V1', [
            [100, 100],
            [100, 140],
          ]),
        ]),
      );
      ruf('legeAn', ['schliesser', 100, 100]);
      expect(leitungen(), isEmpty);
    });
  });

  group('Hauptsymbol unter einem Kennzeichen', () {
    test('die zweite Spule unter Q1 wird abgelehnt, nichts ändert sich', () {
      ruf('legeAn', [
        'spule',
        100,
        100,
        {'bmk': 'Q1'},
      ]);
      final vorher = text(plan());
      final r = erg('legeAn', [
        'spule',
        200,
        100,
        {'bmk': 'Q1'},
      ]);
      expect(r['ok'], isFalse);
      // In der Sprache der Lernenden: ohne Kennung des Bauteils, mit dem, was zu tun ist.
      expect(
        r['fehler'],
        allOf(
          contains('Q1'),
          contains('Spule'),
          contains('eigenes Kennzeichen'),
          contains('zum Beispiel Q2'),
          isNot(contains('B1')),
          isNot(contains('Antrieb')),
        ),
      );
      expect(text(plan()), vorher);

      ruf('legeAn', [
        'spule',
        200,
        100,
        {'bmk': 'Q2'},
      ]);
      final schritte = text(plan());
      final s = erg('beschrifte', [
        'B2',
        {'bmk': 'Q1'},
      ]);
      expect(s['ok'], isFalse);
      expect(s['fehler'], contains('Q1'));
      expect(text(plan()), schritte);
      expect(ruf('rueckgaengig'), isTrue);
      expect(bauteile().map((e) => e['id']), ['B1']);
    });

    test('Leerraum und führendes Minus zählen nicht', () {
      ruf('legeAn', [
        'spule',
        100,
        100,
        {'bmk': 'Q1'},
      ]);
      expect(
        erg('legeAn', [
          'spule',
          200,
          100,
          {'bmk': ' -Q1 '},
        ])['fehler'],
        isNotNull,
      );
    });

    test(
      'mehrere Taster-Kontakte mit Hauptsymbol derselben Art sind erlaubt',
      () {
        expect(
          erg('legeAn', [
            'taster_s',
            100,
            100,
            {'bmk': 'S1'},
          ])['ok'],
          isTrue,
        );
        expect(
          erg('legeAn', [
            'taster_oe',
            200,
            100,
            {'bmk': 'S1'},
          ])['ok'],
          isTrue,
        );
        expect(
          erg('legeAn', [
            'taster_s',
            300,
            100,
            {'bmk': 'S1'},
          ])['ok'],
          isTrue,
        );
        expect(fehlerVon(plan()), isEmpty);
      },
    );

    test('Taster und Schalter unter einem Kennzeichen werden abgelehnt', () {
      ruf('legeAn', [
        'taster_s',
        100,
        100,
        {'bmk': 'S1'},
      ]);
      final r = erg('legeAn', [
        'schalter_s',
        200,
        100,
        {'bmk': 'S1'},
      ]);
      expect(r['ok'], isFalse);
      expect(r['fehler'], isNotNull);
    });

    test('Spule und Taster unter einem Kennzeichen werden abgelehnt', () {
      ruf('legeAn', [
        'spule',
        100,
        100,
        {'bmk': 'K1'},
      ]);
      expect(
        erg('legeAn', [
          'taster_s',
          200,
          100,
          {'bmk': 'K1'},
        ])['ok'],
        isFalse,
      );
    });

    test('Kontakte ohne eigenen Antrieb tragen jedes Kennzeichen', () {
      ruf('legeAn', [
        'spule',
        100,
        100,
        {'bmk': 'Q1'},
      ]);
      expect(
        erg('legeAn', [
          'schliesser',
          200,
          100,
          {'bmk': 'Q1'},
        ])['ok'],
        isTrue,
      );
      expect(
        erg('legeAn', [
          'hauptkontakt3',
          300,
          100,
          {'bmk': 'Q1'},
        ])['ok'],
        isTrue,
      );
    });

    test('kennzeichenFehler fragt ab, ohne etwas zu ändern', () {
      ruf('legeAn', [
        'spule',
        100,
        100,
        {'bmk': 'Q1'},
      ]);
      expect(ruf('kennzeichenFehler', ['Q1', 'spule', null]), isA<String>());
      expect(ruf('kennzeichenFehler', ['Q1', 'spule', 'B1']), isNull);
      expect(ruf('kennzeichenFehler', ['Q1', 'schliesser', null]), isNull);
      expect(ruf('kennzeichenFehler', ['', 'spule', null]), isNull);
    });

    test('eine geladene Schaltung mit Konflikt wird nicht abgelehnt', () {
      lade(
        schaltung([
          b('B1', 'spule', 100, 100, {'bmk': 'Q1'}),
          b('B2', 'spule', 200, 100, {'bmk': 'Q1'}),
        ]),
      );
      expect(bauteile(), hasLength(2));
      // Andere Felder bleiben dann änderbar.
      expect(
        erg('beschrifte', [
          'B2',
          {'text': 'zweite'},
        ])['ok'],
        isTrue,
      );
    });
  });

  group('beschrifte und verschiebeMarke', () {
    setUp(() {
      lade(
        schaltung([
          b('B1', 'spule_anzug', 100, 100),
          b('B2', 'schliesser', 200, 100),
        ]),
      );
    });

    test('Kennzeichen, Text, Anschlüsse und Zeit in einem Schritt', () {
      gebuchtUndUmkehrbar(
        () => expect(
          erg('beschrifte', [
            'B1',
            {
              'bmk': 'K1',
              'text': 'Verzögerung',
              'zeit': 5,
              'anschluesse': {'u': 'A2', 'o': 'A1'},
            },
          ])['ok'],
          isTrue,
        ),
      );
      expect(
        jsonEncode(bauteil('B1')),
        '{"id":"B1","typ":"spule_anzug","x":100,"y":100,"bmk":"K1","text":"Verzögerung","zeit":5,"anschluesse":{"o":"A1","u":"A2"}}',
      );
    });

    test('leere Werte entfernen, Gleiches bucht nichts', () {
      ruf('beschrifte', [
        'B1',
        {
          'bmk': 'K1',
          'text': 'x',
          'zeit': 5,
          'anschluesse': {'o': 'A1', 'u': 'A2'},
        },
      ]);
      ruf('vergissVerlauf');
      expect(
        erg('beschrifte', [
          'B1',
          {'bmk': 'K1'},
        ])['ok'],
        isFalse,
      );
      expect(ruf('kannRueckgaengig'), isFalse);
      ruf('beschrifte', [
        'B1',
        {
          'bmk': '',
          'text': '',
          'zeit': null,
          'anschluesse': {'o': ''},
        },
      ]);
      expect(bauteil('B1'), {
        'id': 'B1',
        'typ': 'spule_anzug',
        'x': 100,
        'y': 100,
        'anschluesse': {'u': 'A2'},
      });
    });

    test(
      'Zeit nur bei verzögerten Spulen, nur positiv; Anschluss muss es geben',
      () {
        expect(
          erg('beschrifte', [
            'B2',
            {'zeit': 3},
          ])['fehler'],
          contains('Zeit'),
        );
        expect(
          erg('beschrifte', [
            'B1',
            {'zeit': 0},
          ])['fehler'],
          contains('Zeit'),
        );
        expect(
          erg('beschrifte', [
            'B1',
            {
              'anschluesse': {'x': '1'},
            },
          ])['fehler'],
          contains('Anschluss'),
        );
        expect(
          erg('beschrifte', [
            'B9',
            {'text': 'a'},
          ]),
          {'ok': false},
        );
        expect(ruf('kannRueckgaengig'), isFalse);
      },
    );

    test('verschiebeMarke setzt und löscht den Versatz', () {
      gebuchtUndUmkehrbar(
        () => expect(
          erg('verschiebeMarke', [
            'B1',
            'bmk',
            [-30.4, 0],
          ])['ok'],
          isTrue,
        ),
      );
      expect(bauteil('B1')['lage'], {
        'bmk': [-30, 0],
      });
      ruf('verschiebeMarke', [
        'B1',
        'o',
        [10, 20],
      ]);
      expect(bauteil('B1')['lage'], {
        'bmk': [-30, 0],
        'o': [10, 20],
      });
      ruf('verschiebeMarke', [
        'B1',
        'bmk',
        [0, 0],
      ]);
      expect(bauteil('B1')['lage'], {
        'o': [10, 20],
      });
      ruf('verschiebeMarke', ['B1', 'o', null]);
      expect(bauteil('B1').containsKey('lage'), isFalse);
    });

    test(
      'verschiebeMarke: unbekannte Beschriftung oder Bauteil ändern nichts',
      () {
        expect(
          erg('verschiebeMarke', [
            'B1',
            'zz',
            [10, 10],
          ]),
          {'ok': false},
        );
        expect(
          erg('verschiebeMarke', [
            'B9',
            'bmk',
            [10, 10],
          ]),
          {'ok': false},
        );
        expect(ruf('kannRueckgaengig'), isFalse);
      },
    );

    test(
      'eine Ziehbewegung der Marke mit merke und verbuche ist ein Schritt',
      () {
        final vorher = ruf('merke');
        ruf('verschiebeMarke', [
          'B1',
          'text',
          [5, 5],
          vorher,
        ]);
        ruf('verschiebeMarke', [
          'B1',
          'text',
          [10, 15],
          vorher,
        ]);
        expect(ruf('verbuche', [vorher]), isTrue);
        expect(bauteil('B1')['lage'], {
          'text': [10, 15],
        });
        expect(ruf('rueckgaengig'), isTrue);
        expect(ruf('kannRueckgaengig'), isFalse);
        expect(bauteil('B1').containsKey('lage'), isFalse);
      },
    );
  });

  group('verschiebe', () {
    test('mehrere Bauteile zusammen: die Leitung dazwischen wandert mit', () {
      lade(zweig());
      gebuchtUndUmkehrbar(
        () => expect(
          erg('verschiebe', [
            ['B1', 'B2'],
            50,
            20,
          ])['ok'],
          isTrue,
        ),
      );
      expect(bauteil('B1')['x'], 150);
      expect(bauteil('B1')['y'], 120);
      expect(bauteil('B2')['y'], 220);
      expect(punkte('V1'), [
        [150, 160],
        [150, 220],
      ]);
    });

    test('ein Bauteil allein: die Leitung wird neu verlegt', () {
      lade(zweig());
      ruf('verschiebe', [
        ['B2'],
        50,
        0,
      ]);
      expect(bauteil('B2')['x'], 150);
      expect(punkte('V1'), [
        [100, 140],
        [100, 200],
        [150, 200],
      ]);
    });

    test(
      'Betrag wird aufs Raster gerundet und in der Zeichenfläche gehalten',
      () {
        lade(zweig());
        ruf('verschiebe', [
          ['B1'],
          13,
          -4,
        ]);
        expect(bauteil('B1')['x'], 110);
        expect(bauteil('B1')['y'], 100);
        ruf('verschiebe', [
          ['B1'],
          1000000,
          0,
        ]);
        expect(bauteil('B1')['x'], 100000);
      },
    );

    test('eine verschobene Schiene behält die Enden, die auf ihr sitzen', () {
      lade(
        schaltung(
          [
            b('B1', 'schiene', 40, 40, {'leiter': 'L1', 'laenge': 200}),
            b('B2', 'schliesser', 100, 100),
          ],
          [
            v('V1', [
              [100, 100],
              [100, 40],
            ]),
          ],
        ),
      );
      final vorher = netze(plan());
      ruf('verschiebe', [
        ['B1'],
        100,
        0,
      ]);
      expect(bauteil('B1')['x'], 140);
      expect(punkte('V1'), [
        [100, 100],
        [100, 40],
        [140, 40],
      ]);
      expect(netze(plan())['anschluss'], vorher['anschluss']);
      // Senkrecht verschoben: das Ende rutscht mit.
      ruf('verschiebe', [
        ['B1'],
        -100,
        -20,
      ]);
      expect(punkte('V1'), [
        [100, 100],
        [100, 40],
        [140, 40],
        [140, 20],
      ]);
    });

    test(
      'Schiene und Bauteil zusammen: die Leitung dazwischen wandert mit',
      () {
        lade(
          schaltung(
            [
              b('B1', 'schiene', 40, 40, {'leiter': 'L1', 'laenge': 200}),
              b('B2', 'schliesser', 100, 100),
            ],
            [
              v('V1', [
                [100, 100],
                [100, 40],
              ]),
            ],
          ),
        );
        ruf('verschiebe', [
          ['B1', 'B2'],
          0,
          30,
        ]);
        expect(punkte('V1'), [
          [100, 130],
          [100, 70],
        ]);
      },
    );

    test('Kette: Leitung auf mitwandernder Leitung wandert ebenfalls mit', () {
      lade(
        schaltung(
          [b('B1', 'schliesser', 100, 100), b('B2', 'spule', 100, 200)],
          [
            v('V1', [
              [100, 140],
              [100, 200],
            ]),
            v('V2', [
              [100, 170],
              [160, 170],
              [160, 250],
            ]),
          ],
        ),
      );
      ruf('verschiebe', [
        ['B1', 'B2'],
        30,
        0,
      ]);
      // V2 hat nur ein Ende auf V1; das andere hängt in der Luft: V2 bleibt
      // dabei, sein Ende auf V1 folgt der Leitung.
      expect(punkte('V1'), [
        [130, 140],
        [130, 200],
      ]);
      final v2 = punkte('V2') as List;
      expect(v2.first, [130, 170]);
      expect(v2.last, [160, 250]);
    });

    test('eine Ziehbewegung mit von: kein Schritt, wenn sie dort endet, wo sie begann', () {
      lade(zweig());
      final vorher = text(plan());
      final anfang = ruf('merke');
      ruf('verschiebe', [
        ['B2'],
        50,
        30,
        anfang,
      ]);
      expect(bauteil('B2')['x'], 150);
      ruf('verschiebe', [
        ['B2'],
        0,
        0,
        anfang,
      ]);
      expect(text(plan()), vorher);
      expect(ruf('verbuche', [anfang]), isFalse);
      expect(ruf('kannRueckgaengig'), isFalse);
    });

    test('eine Ziehbewegung mit von ist ein einziger Schritt', () {
      lade(zweig());
      final vorher = text(plan());
      final anfang = ruf('merke');
      for (final dx in [10, 30, 60]) {
        ruf('verschiebe', [
          ['B2'],
          dx,
          0,
          anfang,
        ]);
      }
      expect(ruf('verbuche', [anfang]), isTrue);
      expect(bauteil('B2')['x'], 160);
      expect(ruf('rueckgaengig'), isTrue);
      expect(text(plan()), vorher);
      expect(ruf('kannRueckgaengig'), isFalse);
    });

    test('Nullbewegung und unbekannte Kennung buchen nichts', () {
      lade(zweig());
      expect(
        erg('verschiebe', [
          ['B1'],
          3,
          4,
        ]),
        {'ok': false},
      );
      expect(
        erg('verschiebe', [
          ['B9'],
          30,
          0,
        ]),
        {'ok': false},
      );
      expect(ruf('kannRueckgaengig'), isFalse);
    });

    test('auf eine Leitung fallen gelassen schneidet es sie auf', () {
      lade(
        schaltung(
          [b('B1', 'schliesser', 300, 300)],
          [
            v('V1', [
              [100, 0],
              [100, 200],
            ]),
          ],
        ),
      );
      gebuchtUndUmkehrbar(
        () => ruf('verschiebe', [
          ['B1'],
          -200,
          -240,
        ]),
      );
      expect(leitungen(), [
        v('V1', [
          [100, 0],
          [100, 60],
        ]),
        v('V2', [
          [100, 100],
          [100, 200],
        ]),
      ]);
    });

    test('mit von wird erst beim Loslassen geschnitten (legeAb)', () {
      lade(
        schaltung(
          [b('B1', 'schliesser', 300, 300)],
          [
            v('V1', [
              [100, 0],
              [100, 200],
            ]),
          ],
        ),
      );
      final anfang = ruf('merke');
      ruf('verschiebe', [
        ['B1'],
        -200,
        -240,
        anfang,
      ]);
      expect(leitungen(), hasLength(1));
      expect(
        erg('legeAb', [
          ['B1'],
        ])['ok'],
        isTrue,
      );
      expect(leitungen(), hasLength(2));
      expect(ruf('verbuche', [anfang]), isTrue);
    });
  });

  group('drehe', () {
    test('dreht um den Ursprung und legt Leitungen neu', () {
      lade(zweig());
      gebuchtUndUmkehrbar(
        () => ruf('drehe', [
          ['B1'],
        ]),
      );
      expect(bauteil('B1')['dreh'], 90);
      // Anschluss u wandert von (100,140) nach (60,100).
      expect((punkte('V1') as List).first, [60, 100]);
      expect((punkte('V1') as List).last, [100, 200]);
    });

    test('viermal 90 Grad ergibt wieder keine Drehung', () {
      lade(zweig());
      for (var i = 0; i < 4; i++) {
        ruf('drehe', [
          ['B1'],
        ]);
      }
      expect(bauteil('B1').containsKey('dreh'), isFalse);
      expect(
        erg('drehe', [
          ['B1'],
          180,
        ])['ok'],
        isTrue,
      );
      expect(bauteil('B1')['dreh'], 180);
    });

    test('Schienen, Texte und Unbekanntes drehen sich nicht', () {
      lade(
        schaltung([
          b('B1', 'schiene', 0, 0, {'leiter': 'L1', 'laenge': 100}),
          b('B2', 'text', 100, 0, {'text': 'Hinweis'}),
        ]),
      );
      expect(
        erg('drehe', [
          ['B1', 'B2'],
        ]),
        {'ok': false},
      );
      expect(
        erg('drehe', [
          ['B9'],
        ]),
        {'ok': false},
      );
      expect(
        erg('drehe', [
          ['B1'],
          45,
        ]),
        {'ok': false},
      );
      expect(ruf('kannRueckgaengig'), isFalse);
    });
  });

  group('loesche', () {
    test('ein Bauteil nimmt die Leitungen an seinen Anschlüssen mit', () {
      lade(
        schaltung(
          [
            b('B1', 'schliesser', 100, 100),
            b('B2', 'spule', 100, 200),
            b('B3', 'spule', 300, 200),
          ],
          [
            v('V1', [
              [100, 140],
              [100, 200],
            ]),
            v('V2', [
              [300, 200],
              [300, 160],
            ]),
          ],
        ),
      );
      gebuchtUndUmkehrbar(
        () => ruf('loesche', [
          ['B2'],
        ]),
      );
      expect(bauteile().map((e) => e['id']), ['B1', 'B3']);
      expect(leitungen().map((e) => e['id']), ['V2']);
    });

    test('eine unbeteiligte Leitung bleibt', () {
      lade(
        schaltung(
          [b('B1', 'schliesser', 100, 100)],
          [
            v('V1', [
              [100, 140],
              [100, 200],
            ]),
            v('V2', [
              [300, 0],
              [300, 100],
            ]),
          ],
        ),
      );
      ruf('loesche', [
        ['B1'],
      ]);
      expect(leitungen().map((e) => e['id']), ['V2']);
    });

    test('eine Leitung löschen lässt Enden anderer Leitungen frei', () {
      lade(
        schaltung([], [
          v('V1', [
            [0, 0],
            [0, 100],
          ]),
          v('V2', [
            [0, 50],
            [50, 50],
          ]),
        ]),
      );
      gebuchtUndUmkehrbar(
        () => ruf('loesche', [
          ['V1'],
        ]),
      );
      expect(leitungen().map((e) => e['id']), ['V2']);
    });

    test(
      'mehrere Bauteile und Leitungen in einem Schritt, Nichts bucht nichts',
      () {
        lade(zweig());
        expect(
          erg('loesche', [
            ['B7'],
          ]),
          {'ok': false},
        );
        expect(ruf('kannRueckgaengig'), isFalse);
        expect(
          erg('loesche', [
            ['B1', 'B2', 'V1'],
          ])['ok'],
          isTrue,
        );
        expect(bauteile(), isEmpty);
        expect(leitungen(), isEmpty);
        expect(ruf('rueckgaengig'), isTrue);
        expect(ruf('kannRueckgaengig'), isFalse);
      },
    );
  });

  group('zieheLeitung', () {
    setUp(() {
      lade(
        schaltung([
          b('B1', 'schliesser', 100, 100),
          b('B2', 'spule', 200, 200),
          b('B3', 'schiene', 0, 40, {'leiter': 'L1', 'laenge': 400}),
        ]),
      );
    });

    test(
      'die Vorschau ist der Weg, den das Ziehen legt, und ändert nichts',
      () {
        final enden = [
          {'bauteil': 'B1', 'key': 'u'},
          {'bauteil': 'B2', 'key': 'o'},
        ];
        final vorher = text(plan());
        final vorschau = ruf('vorschauLeitung', enden);
        expect(text(plan()), vorher);
        expect(ruf('kannRueckgaengig'), isFalse);
        ruf('zieheLeitung', enden);
        expect(vorschau, punkte('V1'));
      },
    );

    test('die Vorschau ist null ohne Weg und bei unbekanntem Ende', () {
      expect(
        ruf('vorschauLeitung', [
          {'bauteil': 'B1', 'key': 'u'},
          {'bauteil': 'B1', 'key': 'u'},
        ]),
        isNull,
      );
      expect(
        ruf('vorschauLeitung', [
          {'bauteil': 'B1', 'key': 'u'},
          {'bauteil': 'B9', 'key': 'o'},
        ]),
        isNull,
      );
    });

    test('von Anschluss zu Anschluss, rechtwinklig verlegt', () {
      gebuchtUndUmkehrbar(
        () => expect(
          erg('zieheLeitung', [
            {'bauteil': 'B1', 'key': 'u'},
            {'bauteil': 'B2', 'key': 'o'},
          ]),
          {'ok': true, 'id': 'V1'},
        ),
      );
      expect(punkte('V1'), [
        [100, 140],
        [100, 200],
        [200, 200],
      ]);
      final n = (netze(plan())['anschluss'] as Map);
      expect(n['B1.u'], n['B2.o']);
      expect(n['B1.o'], isNot(n['B1.u']));
    });

    test('auf eine Schiene wird das Ende projiziert und verbindet', () {
      ruf('zieheLeitung', [
        {'bauteil': 'B1', 'key': 'o'},
        {
          'schiene': 'B3',
          'punkt': [102, 50],
        },
      ]);
      expect(punkte('V1'), [
        [100, 100],
        [100, 40],
      ]);
      final n = netze(plan());
      expect((n['anschluss'] as Map)['B1.o'], (n['schiene'] as Map)['B3']);
    });

    test('auf eine Leitung endet sie auf deren Linie und ist verbunden', () {
      ruf('zieheLeitung', [
        {'bauteil': 'B1', 'key': 'u'},
        {'bauteil': 'B2', 'key': 'o'},
      ]);
      final r = erg('zieheLeitung', [
        {'bauteil': 'B2', 'key': 'u'},
        {
          'leitung': 'V1',
          'punkt': [150, 190],
        },
      ]);
      expect(r['id'], 'V2');
      expect((punkte('V2') as List).last, [150, 200]);
      final n = netze(plan());
      expect((n['anschluss'] as Map)['B2.u'], (n['leitung'] as Map)['V1']);
    });

    test('Ergebnisse von anschlussBei und leitungBei sind gültige Enden', () {
      final a = ruf('anschlussBei', [102, 141, 8]);
      final z = ruf('anschlussBei', [198, 202, 8]);
      expect(erg('zieheLeitung', [a, z])['ok'], isTrue);
      final auf = ruf('leitungBei', [150, 201, 6]);
      expect(auf, isNotNull);
      expect(
        erg('zieheLeitung', [
          {'bauteil': 'B1', 'key': 'o'},
          auf,
        ])['ok'],
        isTrue,
      );
    });

    test('freies Ende auf dem Raster', () {
      ruf('zieheLeitung', [
        {'bauteil': 'B1', 'key': 'o'},
        {
          'punkt': [153, 100],
        },
      ]);
      expect(punkte('V1'), [
        [100, 100],
        [150, 100],
      ]);
    });

    test(
      'unbekannte Enden werden mit Satz abgelehnt, gleiche Enden sind nichts',
      () {
        expect(
          erg('zieheLeitung', [
            {'bauteil': 'B9', 'key': 'o'},
            {'bauteil': 'B2', 'key': 'o'},
          ])['fehler'],
          contains('B9'),
        );
        expect(
          erg('zieheLeitung', [
            {'bauteil': 'B1', 'key': 'zz'},
            {'bauteil': 'B2', 'key': 'o'},
          ])['fehler'],
          contains('zz'),
        );
        expect(
          erg('zieheLeitung', [
            {'bauteil': 'B1', 'key': 'o'},
            {'bauteil': 'B1', 'key': 'o'},
          ]),
          {'ok': false},
        );
        expect(leitungen(), isEmpty);
        expect(ruf('kannRueckgaengig'), isFalse);
      },
    );
  });

  group('verschiebeAbschnitt', () {
    Map<String, Object?> zWeg() => schaltung([], [
      v('V1', [
        [0, 0],
        [0, 40],
        [100, 40],
        [100, 80],
      ]),
      v('V2', [
        [50, 0],
        [50, 40],
      ]),
    ]);

    test('der innere Abschnitt rückt quer, Enden anderer Leitungen folgen', () {
      lade(zWeg());
      gebuchtUndUmkehrbar(
        () => expect(
          erg('verschiebeAbschnitt', [
            'V1',
            1,
            [30, 60],
          ])['ok'],
          isTrue,
        ),
      );
      expect(punkte('V1'), [
        [0, 0],
        [0, 60],
        [100, 60],
        [100, 80],
      ]);
      expect(punkte('V2'), [
        [50, 0],
        [50, 60],
      ]);
    });

    test('ein Endabschnitt mit freiem Ende wandert ganz mit', () {
      lade(zWeg());
      gebuchtUndUmkehrbar(
        () => expect(
          erg('verschiebeAbschnitt', [
            'V1',
            0,
            [30, 20],
          ])['ok'],
          isTrue,
        ),
      );
      expect(punkte('V1'), [
        [30, 0],
        [30, 40],
        [100, 40],
        [100, 80],
      ]);
    });

    test('falsche Kennung, falsche Nummer oder gleiche Lage ändern nichts', () {
      lade(zWeg());
      expect(
        erg('verschiebeAbschnitt', [
          'V1',
          3,
          [30, 60],
        ]),
        {'ok': false},
      );
      expect(
        erg('verschiebeAbschnitt', [
          'V9',
          1,
          [30, 60],
        ]),
        {'ok': false},
      );
      expect(
        erg('verschiebeAbschnitt', [
          'V1',
          1,
          [30, 40],
        ]),
        {'ok': false},
      );
      expect(ruf('kannRueckgaengig'), isFalse);
    });
  });

  group('Leitungsstück an Anschlüssen und Schienen', () {
    // Zum Zweig: die Schiene L1 über dem Schließer und eine Leitung von ihr.
    Map<String, Object?> anSchiene() => schaltung(
      [
        b('B1', 'schliesser', 100, 100, {'bmk': 'K1'}),
        b('B3', 'schiene', 40, 40, {'leiter': 'L1', 'laenge': 200}),
      ],
      [
        v('V1', [
          [100, 40],
          [100, 100],
        ]),
      ],
    );

    /// Der Zweig mit einer Leuchte daneben und weiteren Leitungen.
    Map<String, Object?> mitLeuchte(
      int x,
      int y, [
      List<Map<String, Object?>> mehr = const [],
    ]) {
      final s = zweig();
      (s['bauteile'] as List).add(b('B3', 'leuchte', x, y, {'bmk': 'P1'}));
      (s['leitungen'] as List).addAll(mehr);
      return s;
    }

    Map<String, Object?> schiebe(String id, int index, List<int> ziel) =>
        erg('verschiebeAbschnitt', [id, index, ziel]);

    /// Abgelehnt mit einem Satz, der `teil` nennt; nichts ändert sich.
    void abgelehnt(Map<String, Object?> s, List<int> ziel, String teil) {
      lade(s);
      final vorher = text(plan());
      final r = schiebe('V1', 0, ziel);
      expect(r['ok'], isFalse);
      expect(r['fehler'], startsWith('Dorthin lässt sich'));
      expect(r['fehler'], contains(teil));
      expect(text(plan()), vorher);
      expect(ruf('kannRueckgaengig'), isFalse);
    }

    test('zwischen zwei Anschlüssen entstehen zwei kurze Stummel', () {
      lade(zweig());
      final vorher = netze(plan());
      late Map<String, Object?> r;
      gebuchtUndUmkehrbar(() => r = schiebe('V1', 0, [143, 170]));
      expect(punkte('V1'), [
        [100, 140],
        [100, 150],
        [140, 150],
        [140, 190],
        [100, 190],
        [100, 200],
      ]);
      expect(r['stueck'], [
        [140, 150],
        [140, 190],
      ]);
      expect(netze(plan()), vorher);
      // Zurück auf die alte Stelle wird es wieder die gerade Leitung.
      expect(schiebe('V1', 2, [100, 170])['ok'], isTrue);
      expect(punkte('V1'), [
        [100, 140],
        [100, 200],
      ]);
    });

    test('ein Ende auf einer Schiene gleitet auf ihr mit', () {
      lade(anSchiene());
      final vorher = netze(plan());
      expect(schiebe('V1', 0, [130, 70])['ok'], isTrue);
      expect(punkte('V1'), [
        [130, 40],
        [130, 90],
        [100, 90],
        [100, 100],
      ]);
      expect(netze(plan()), vorher);
    });

    test('reicht die Schiene nicht so weit, bleibt das Ende stehen', () {
      lade(anSchiene());
      final vorher = netze(plan());
      expect(schiebe('V1', 0, [300, 70])['ok'], isTrue);
      expect(punkte('V1'), [
        [100, 40],
        [100, 50],
        [300, 50],
        [300, 90],
        [100, 90],
        [100, 100],
      ]);
      expect(netze(plan()), vorher);
    });

    test('eine Abzweigung auf dem Stück geht mit und bleibt verbunden', () {
      lade(
        mitLeuchte(200, 170, [
          v('V2', [
            [100, 170],
            [200, 170],
          ]),
        ]),
      );
      final vorher = netze(plan());
      expect(schiebe('V1', 0, [60, 170])['ok'], isTrue);
      expect(punkte('V2'), [
        [60, 170],
        [200, 170],
      ]);
      expect(netze(plan()), vorher);
    });

    test(
      'zwei Leitungen, die sich an einer Ecke treffen, bleiben eine Ecke',
      () {
        lade(
          mitLeuchte(200, 190, [
            v('V2', [
              [160, 170],
              [160, 190],
              [200, 190],
            ]),
            v('V3', [
              [100, 170],
              [160, 170],
            ]),
          ]),
        );
        final vorher = netze(plan());
        expect(schiebe('V3', 0, [130, 160])['ok'], isTrue);
        expect(punkte('V3'), [
          [100, 160],
          [160, 160],
        ]);
        expect(punkte('V2'), [
          [160, 160],
          [160, 190],
          [200, 190],
        ]);
        expect(netze(plan()), vorher);
      },
    );

    test('nicht über einen fremden Anschluss', () {
      abgelehnt(mitLeuchte(160, 140), [160, 170], 'Anschluss von „Leuchte P1“');
    });

    test('nicht auf eine andere Leitung', () {
      abgelehnt(
        mitLeuchte(300, 300, [
          v('V2', [
            [140, 100],
            [140, 300],
          ]),
        ]),
        [140, 170],
        'auf einer anderen Leitung',
      );
    });

    test('nicht so, dass etwas anderes verbunden wäre', () {
      // V2 hängt an der Leuchte und endet frei bei (140, 170).
      abgelehnt(
        mitLeuchte(200, 170, [
          v('V2', [
            [200, 170],
            [140, 170],
          ]),
        ]),
        [140, 170],
        'anderes verbunden',
      );
    });

    test('beim Ziehen zeigt sich die abgelehnte Lage ohne Eintrag', () {
      lade(mitLeuchte(160, 140));
      final von = ruf('merke');
      final r = erg('verschiebeAbschnitt', [
        'V1',
        0,
        [160, 170],
        von,
      ]);
      expect(r['ungueltig'], contains('Anschluss'));
      expect(ruf('kannRueckgaengig'), isFalse);
      ruf('stelleWieder', [von]);
      expect(punkte('V1'), [
        [100, 140],
        [100, 200],
      ]);
    });
  });

  group('Abfragen', () {
    setUp(() {
      lade(
        schaltung(
          [
            b('B1', 'schliesser', 100, 100),
            b('B2', 'spule', 100, 200),
            b('B3', 'schiene', 0, 40, {'leiter': 'L1', 'laenge': 400}),
          ],
          [
            v('V1', [
              [100, 140],
              [100, 200],
            ]),
          ],
        ),
      );
    });

    test('anschlussBei: nächster Anschluss innerhalb der Toleranz', () {
      expect(ruf('anschlussBei', [103, 98, 6]), {
        'bauteil': 'B1',
        'key': 'o',
        'punkt': [100, 100],
      });
      expect(ruf('anschlussBei', [100, 138, 6]), {
        'bauteil': 'B1',
        'key': 'u',
        'punkt': [100, 140],
      });
      expect(ruf('anschlussBei', [115, 100, 6]), isNull);
      expect(ruf('anschlussBei', [100, 100]), isNotNull);
    });

    test('leitungBei: Leitung, Punkt auf der Leitung und Abschnitt', () {
      expect(ruf('leitungBei', [103, 170, 5]), {
        'leitung': 'V1',
        'punkt': [100, 170],
        'abschnitt': 0,
      });
      expect(ruf('leitungBei', [120, 170, 5]), isNull);
    });

    test('bauteilBei: Körper, Schiene, Toleranz', () {
      expect(ruf('bauteilBei', [96, 120, 0]), 'B1');
      expect(ruf('bauteilBei', [108, 220, 0]), 'B2');
      expect(ruf('bauteilBei', [200, 43, 4]), 'B3');
      expect(ruf('bauteilBei', [200, 80, 4]), isNull);
      expect(ruf('bauteilBei', [125, 120, 4]), isNull);
      expect(ruf('bauteilBei', [104, 120, 4]), 'B1');
    });

    test('imRahmen: berührende Bauteile und ganz enthaltene Leitungen', () {
      expect(ruf('imRahmen', [80, 90, 120, 160]), {
        'bauteile': ['B1'],
        'leitungen': [],
      });
      expect(ruf('imRahmen', [90, 130, 120, 250]), {
        'bauteile': ['B1', 'B2'],
        'leitungen': ['V1'],
      });
      expect(ruf('imRahmen', [-20, 0, 500, 60]), {
        'bauteile': ['B3'],
        'leitungen': [],
      });
      // Rahmen mit vertauschten Ecken.
      expect(ruf('imRahmen', [120, 160, 80, 90]), {
        'bauteile': ['B1'],
        'leitungen': [],
      });
    });

    test('ausdehnung umfasst alles; leerer Plan hat keine', () {
      expect(ruf('ausdehnung'), {'x1': 0, 'y1': 40, 'x2': 400, 'y2': 240});
      js.rufe('T.neu');
      expect(ruf('ausdehnung'), isNull);
    });

    test('der Körper ist eine austauschbare Funktion', () {
      js.ausfuehren('''
T.neu({ koerper: function (b) {
  return b.typ === 'spule' ? { x1: b.x - 50, y1: b.y, x2: b.x + 50, y2: b.y + 40 } : null;
} });
''');
      lade(
        schaltung([
          b('B1', 'spule', 100, 200),
          b('B2', 'schliesser', 100, 100),
        ]),
      );
      expect(ruf('bauteilBei', [145, 220, 0]), 'B1');
      expect(ruf('bauteilBei', [145, 120, 0]), isNull);
      // null aus der Funktion: kein Körper.
      expect(ruf('bauteilBei', [95, 120, 0]), isNull);
      expect(ruf('ausdehnung'), {'x1': 50, 'y1': 100, 'x2': 150, 'y2': 240});
    });
  });

  group('Format', () {
    test(
      'Vorgabewerte fehlen in der Ausgabe, feste Reihenfolge der Felder',
      () {
        lade(
          schaltung([
            {
              'lage': {
                'u': [0, 0],
                'text': [4, 5],
                'bmk': [-30, 0],
              },
              'anschluesse': {'u': '2', 'o': '1', 'zz': 'x'},
              'zeit': 3,
              'text': 'Beschreibung',
              'bmk': 'F1',
              'dreh': 90,
              'y': 20,
              'x': 10,
              'typ': 'spule_anzug',
              'id': 'B1',
              'unbekannt': {'a': 1},
            },
            {
              'id': 'B2',
              'typ': 'schliesser',
              'x': 0,
              'y': 0,
              'dreh': 0,
              'bmk': '',
              'text': '',
              'anschluesse': {'o': ''},
              'lage': {},
            },
          ]),
        );
        final s = plan();
        expect(
          jsonEncode((s['bauteile'] as List)[0]),
          '{"id":"B1","typ":"spule_anzug","x":10,"y":20,"dreh":90,"bmk":"F1","text":"Beschreibung","zeit":3,'
          '"anschluesse":{"o":"1","u":"2","zz":"x"},"lage":{"bmk":[-30,0],"text":[4,5]},"unbekannt":{"a":1}}',
        );
        expect((s['bauteile'] as List)[1], {
          'id': 'B2',
          'typ': 'schliesser',
          'x': 0,
          'y': 0,
        });
        expect(s.containsKey('strompfade'), isFalse);
      },
    );

    test(
      'unbekannte Felder von Bauteilen, Leitungen und Strompfaden bleiben',
      () {
        final eingabe = schaltung(
          [
            b('B1', 'schliesser', 100, 100, {
              'fest': true,
              'zusatz': {
                'liste': [1, 2],
              },
            }),
          ],
          [
            {
              'id': 'V1',
              'punkte': [
                [100, 140],
                [100, 200],
              ],
              'name': 'Steuerleitung',
            },
          ],
          [
            {'x': 100, 'nr': '1', 'markiert': true},
          ],
        );
        lade(eingabe);
        expect(plan(), eingabe);
        expect(text(plan()), text(eingabe));
      },
    );

    test('lade und schaltung sind deterministisch', () {
      final eingabe = zweig();
      lade(eingabe);
      final a = text(plan());
      js.rufe('T.neu');
      lade(eingabe);
      expect(text(plan()), a);
      expect(text(plan()), text(plan()));
    });

    test(
      'schaltung liefert Kopien: Änderungen daran ändern das Modell nicht',
      () {
        js.ausfuehren('''
T.neu();
T.m.lade({ bauteile: [{ id: 'B1', typ: 'spule', x: 0, y: 0 }], leitungen: [] });
T.m.schaltung().bauteile[0].x = 500;
T.m.schaltung().bauteile.push({});
''');
        expect(bauteil('B1')['x'], 0);
        expect(bauteile(), hasLength(1));
      },
    );

    test('ladeFehler nennt die Fehler von PlanSim.lies, lade lehnt ab und ändert nichts', () {
      lade(zweig());
      final vorher = text(plan());
      final kaputt = schaltung([
        b('B1', 'gibtsnicht', 5, 5),
        b('B1', 'spule', 0, 0),
      ]);
      final fehler = ruf('ladeFehler', [kaputt]);
      expect(fehler, isA<String>());
      expect(fehler, contains('gibtsnicht'));
      expect(ruf('ladeFehler', [zweig()]), isNull);
      expect(ruf('lade', [kaputt]), isFalse);
      expect(text(plan()), vorher);
      expect(ruf('ladeFehler', ['kein Objekt']), isA<String>());
    });

    test('lade ist rückgängig zu machen', () {
      lade(zweig());
      final vorher = text(plan());
      expect(
        ruf('lade', [
          schaltung([b('B1', 'spule', 0, 0)]),
        ]),
        isTrue,
      );
      expect(ruf('rueckgaengig'), isTrue);
      expect(text(plan()), vorher);
    });

    test('Strompfade bleiben erhalten', () {
      final s = schaltung(
        [b('B1', 'spule', 100, 100)],
        [],
        [
          {'x': 100, 'nr': '1'},
          {'x': 200, 'nr': '2'},
        ],
      );
      lade(s);
      expect(plan()['strompfade'], s['strompfade']);
    });

    final beispiele =
        Directory(p.join('test', 'stromlaufplan', 'beispiele'))
            .listSync(recursive: true)
            .whereType<File>()
            .where(
              (f) =>
                  f.path.endsWith('.json') &&
                  p.basename(p.dirname(f.path)) == 'loesungen',
            )
            .toList()
          ..sort((a, c) => a.path.compareTo(c.path));

    test('es gibt Beispielpläne', () => expect(beispiele, isNotEmpty));

    for (final datei in beispiele) {
      final name = p.relative(
        datei.path,
        from: p.join('test', 'stromlaufplan', 'beispiele'),
      );
      test('Hin und zurück: $name', () {
        final original = (jsonDecode(datei.readAsStringSync()) as Map)
            .cast<String, Object?>();
        js.rufe('T.neu');
        expect(
          ruf('ladeFehler', [original]),
          isNull,
          reason: 'Beispiel ist gültig',
        );
        expect(ruf('lade', [original]), isTrue);
        final aus = plan();
        expect(fehlerVon(aus), isEmpty);
        expect(netze(aus), netze(original));
        expect(
          aus['bauteile'],
          hasLength((original['bauteile'] as List).length),
        );
        expect(
          aus['leitungen'],
          hasLength((original['leitungen'] as List).length),
        );
        // Ein zweiter Durchgang ändert nichts mehr.
        js.rufe('T.neu');
        expect(ruf('lade', [aus]), isTrue);
        expect(text(plan()), text(aus));
        // Leitungen mit von und nach sind zu Punkten verlegt, mehr kommt nicht hinzu:
        // je Leitung dieselben Felder wie im Original, ohne von und nach, dazu punkte.
        final vorher = {
          for (final l in (original['leitungen'] as List).cast<Map>())
            l['id']: l.keys.cast<String>().toSet(),
        };
        for (final l in (aus['leitungen'] as List).cast<Map>()) {
          expect(l['punkte'], isA<List>(), reason: 'Leitung ${l['id']}');
          expect(
            l.keys.cast<String>().toSet(),
            vorher[l['id']]!.difference(<String>{'von', 'nach'}).union(<String>{
              'punkte',
            }),
            reason: 'Felder der Leitung ${l['id']}',
          );
        }
      });
    }
  });

  group('strukturSchluessel', () {
    String schluessel() => ruf('strukturSchluessel') as String;

    test('ändert sich bei Aufbau, Kennzeichen, Anschlüssen und Zeit', () {
      lade(zweig());
      final a = schluessel();
      ruf('beschrifte', [
        'B1',
        {'bmk': 'K2'},
      ]);
      final k = schluessel();
      expect(k, isNot(a));
      ruf('rueckgaengig');
      expect(schluessel(), a);
      ruf('beschrifte', [
        'B1',
        {
          'anschluesse': {'o': '13'},
        },
      ]);
      expect(schluessel(), isNot(a));
      ruf('rueckgaengig');
      ruf('legeAn', ['spule_anzug', 300, 300]);
      final mitRelais = schluessel();
      expect(mitRelais, isNot(a));
      ruf('beschrifte', [
        'B3',
        {'zeit': 5},
      ]);
      expect(schluessel(), isNot(mitRelais));
      ruf('rueckgaengig');
      ruf('rueckgaengig');
      expect(schluessel(), a);
    });

    test('ändert sich, wenn Anschlüsse verbunden oder getrennt werden', () {
      lade(zweig());
      final a = schluessel();
      // Eine gerade Leitung von B1.o nach B2.u liefe über die Anschlüsse
      // dazwischen; der Umweg über einen freien Punkt verbindet beide.
      ruf('zieheLeitung', [
        {'bauteil': 'B1', 'key': 'o'},
        {
          'punkt': [60, 100],
        },
      ]);
      ruf('zieheLeitung', [
        {
          'punkt': [60, 100],
        },
        {'bauteil': 'B2', 'key': 'u'},
      ]);
      expect(schluessel(), isNot(a));
      ruf('rueckgaengig');
      ruf('rueckgaengig');
      expect(schluessel(), a);
      ruf('loesche', [
        ['V1'],
      ]);
      expect(schluessel(), isNot(a));
      ruf('rueckgaengig');
      expect(schluessel(), a);
    });

    test(
      'Lage, Drehung, Verlauf der Leitung, Texte und Versatz ändern ihn nicht',
      () {
        lade(zweig());
        final a = schluessel();
        ruf('verschiebe', [
          ['B1', 'B2'],
          50,
          20,
        ]);
        expect(schluessel(), a);
        ruf('verschiebe', [
          ['B2'],
          80,
          0,
        ]);
        expect(schluessel(), a);
        ruf('drehe', [
          ['B1'],
        ]);
        expect(schluessel(), a);
        ruf('beschrifte', [
          'B1',
          {'text': 'freier Text'},
        ]);
        expect(schluessel(), a);
        ruf('verschiebeMarke', [
          'B1',
          'bmk',
          [10, 10],
        ]);
        expect(schluessel(), a);
        ruf('legeAn', [
          'text',
          500,
          500,
          {'text': 'Hinweis'},
        ]);
        expect(schluessel(), a);
        ruf('verschiebeAbschnitt', [
          'V1',
          1,
          [0, 0],
        ]);
        expect(schluessel(), a);
      },
    );

    test(
      'ist unabhängig von der Reihenfolge der Listen und der Kennungsvergabe',
      () {
        final s = zweig();
        lade(s);
        final a = schluessel();
        final umgekehrt = {
          'bauteile': (s['bauteile'] as List).reversed.toList(),
          'leitungen': s['leitungen'],
        };
        js.rufe('T.neu');
        lade(umgekehrt);
        expect(schluessel(), a);
      },
    );

    test('die Reihenfolge der Strompfadnummern zählt, ihre Lage nicht', () {
      Map<String, Object?> mit(int x1, String n1, int x2, String n2) =>
          schaltung(
            [b('B1', 'spule', 100, 100)],
            [],
            [
              {'x': x1, 'nr': n1},
              {'x': x2, 'nr': n2},
            ],
          );
      lade(mit(100, '1', 200, '2'));
      final a = schluessel();
      lade(mit(110, '1', 300, '2'));
      expect(schluessel(), a);
      lade(mit(100, '2', 200, '1'));
      expect(schluessel(), isNot(a));
      lade(mit(200, '2', 100, '1'));
      expect(schluessel(), a);
    });

    test('Seiten.veraendert folgt dem Schlüssel', () {
      js.rufe('T.seitenNeu', [
        {'eigen': zweig(), 'muster': zweig()},
      ]);
      Object? sei(String pfad, [List<Object?> a = const []]) =>
          js.rufe('T.ruf', ['sei.$pfad', a]);
      expect(js.rufe('T.veraendert', ['eigen']), isFalse);
      sei('aktuell.modell.verschiebe', [
        ['B1'],
        30,
        0,
      ]);
      expect(js.rufe('T.veraendert', ['eigen']), isFalse);
      sei('aktuell.modell.beschrifte', [
        'B1',
        {'bmk': 'K9'},
      ]);
      expect(js.rufe('T.veraendert', ['eigen']), isTrue);
    });
  });

  group('Seiten ohne Anfang', () {
    test('beginnen mit der leeren Schaltung, die der Editor nennt', () {
      expect(js.rufe('T.seitenNeu', [<String, Object?>{}]), [
        'eigen',
        'muster',
      ]);
    });

    test('ohne diese Angabe wirft der Konstruktor', () {
      expect(
        () => js.rufe('T.seitenNeu', [<String, Object?>{}, true]),
        throwsA(anything),
      );
    });
  });

  group('Lesemodus', () {
    test('alle Bearbeitungen tun nichts, Abfragen gehen', () {
      lade(zweig());
      final vorher = text(plan());
      final schluessel = ruf('strukturSchluessel');
      ruf('sperre');
      expect(erg('legeAn', ['spule', 0, 0]), {'ok': false});
      expect(
        erg('verschiebe', [
          ['B1'],
          10,
          0,
        ]),
        {'ok': false},
      );
      expect(
        erg('legeAb', [
          ['B1'],
        ]),
        {'ok': false},
      );
      expect(
        erg('drehe', [
          ['B1'],
        ]),
        {'ok': false},
      );
      expect(
        erg('loesche', [
          ['B1'],
        ]),
        {'ok': false},
      );
      expect(
        erg('beschrifte', [
          'B1',
          {'bmk': 'X'},
        ]),
        {'ok': false},
      );
      expect(
        erg('verschiebeMarke', [
          'B1',
          'bmk',
          [1, 1],
        ]),
        {'ok': false},
      );
      expect(
        erg('zieheLeitung', [
          {'bauteil': 'B1', 'key': 'o'},
          {'bauteil': 'B2', 'key': 'o'},
        ]),
        {'ok': false},
      );
      expect(
        erg('verschiebeAbschnitt', [
          'V1',
          1,
          [0, 0],
        ]),
        {'ok': false},
      );
      expect(ruf('lade', [schaltung([])]), isFalse);
      expect(ruf('rueckgaengig'), isFalse);
      expect(ruf('wiederholen'), isFalse);
      expect(text(plan()), vorher);
      expect(ruf('strukturSchluessel'), schluessel);
      expect(ruf('anschlussBei', [100, 100, 3]), isNotNull);
    });

    test('Rückgängig geht im Lesemodus nicht, auch mit Verlauf', () {
      ruf('legeAn', ['spule', 0, 0]);
      ruf('sperre');
      expect(ruf('kannRueckgaengig'), isTrue);
      expect(ruf('rueckgaengig'), isFalse);
      expect(bauteile(), hasLength(1));
    });
  });

  group('Seiten mit PlanModell', () {
    Object? sei(String pfad, [List<Object?> a = const []]) =>
        js.rufe('T.ruf', ['sei.$pfad', a]);

    test('drei Seiten wechseln, behalten ihre Pläne und Verläufe', () {
      final eigen = schaltung([b('B1', 'spule', 100, 100)]);
      final muster = zweig();
      final probe = schaltung([b('B1', 'schliesser', 0, 0)]);
      expect(
        js.rufe('T.seitenNeu', [
          {'eigen': eigen, 'muster': muster},
        ]),
        ['eigen', 'muster'],
      );
      js.rufe('T.seiteDazu', ['probe', 'Ausprobieren', probe]);

      Map<String, Object?> aktuell() =>
          (sei('aktuell.modell.schaltung') as Map).cast();

      expect(aktuell(), eigen);
      sei('aktuell.modell.legeAn', ['spule', 300, 100]);
      expect(sei('wechsle', ['muster']), isTrue);
      expect(aktuell(), muster);
      sei('aktuell.modell.loesche', [
        ['V1'],
      ]);
      expect(sei('wechsle', ['probe']), isTrue);
      expect(aktuell(), probe);
      expect(sei('aktuell.modell.kannRueckgaengig'), isFalse);

      expect(sei('wechsle', ['eigen']), isTrue);
      expect((aktuell()['bauteile'] as List), hasLength(2));
      expect(sei('aktuell.modell.rueckgaengig'), isTrue);
      expect(aktuell(), eigen);

      expect(sei('wechsle', ['muster']), isTrue);
      expect(aktuell()['leitungen'], isEmpty);
      expect(js.rufe('T.veraendert', ['muster']), isTrue);
      expect(sei('zuruecksetzen', ['muster']), isTrue);
      expect(aktuell(), muster);
      expect(js.rufe('T.veraendert', ['muster']), isFalse);
      expect(sei('wechsle', ['gibtsnicht']), isFalse);
    });

    test(
      'uebernimm kopiert den Plan samt Lage, ein Schritt auf der Zielseite',
      () {
        final eigen = schaltung([b('B1', 'spule', 100, 100)]);
        final muster = zweig();
        js.rufe('T.seitenNeu', [
          {'eigen': eigen, 'muster': muster},
        ]);
        expect(sei('uebernimm', ['muster', 'eigen']), isTrue);
        sei('wechsle', ['eigen']);
        expect(sei('aktuell.modell.schaltung'), muster);
        expect(sei('aktuell.modell.rueckgaengig'), isTrue);
        expect(sei('aktuell.modell.schaltung'), eigen);
      },
    );

    test('eine ungültige Seite lässt den Editor nicht starten', () {
      expect(
        () => js.rufe('T.seitenNeu', [
          {
            'eigen': schaltung([b('B1', 'gibtsnicht', 0, 0)]),
            'muster': zweig(),
          },
        ]),
        throwsA(isA<StateError>()),
      );
    });

    test('mit nurLesen sind alle Seiten gesperrt', () {
      js.ausfuehren('''
T.sei = new EditorTeile.Seiten({}, true, {
  name: 'Plan',
  nurLesen: true,
  leererAnfang: function () { return { bauteile: [], leitungen: [] }; },
  neuesModell: function () { return new PlanModell({}); },
  anfaenge: { eigen: { bauteile: [], leitungen: [] }, muster: { bauteile: [], leitungen: [] } },
});
''');
      expect(sei('aktuell.modell.legeAn', ['spule', 0, 0]), {'ok': false});
      sei('wechsle', ['muster']);
      expect(sei('aktuell.modell.legeAn', ['spule', 0, 0]), {'ok': false});
    });
  });

  group('Ergebnisse sind reproduzierbar', () {
    List<String> ablauf() {
      js.rufe('T.neu');
      final zeugen = <String>[];
      void merke() =>
          zeugen.add('${text(plan())}|${ruf('strukturSchluessel')}');
      ruf('legeAn', [
        'schiene',
        40,
        40,
        {'leiter': 'L1', 'laenge': 300},
      ]);
      merke();
      ruf('legeAn', [
        'schliesser',
        100,
        100,
        {'bmk': 'S1'},
      ]);
      merke();
      ruf('legeAn', [
        'spule',
        100,
        200,
        {'bmk': 'Q1'},
      ]);
      merke();
      ruf('zieheLeitung', [
        {'bauteil': 'B2', 'key': 'o'},
        {
          'schiene': 'B1',
          'punkt': [100, 40],
        },
      ]);
      ruf('zieheLeitung', [
        {'bauteil': 'B2', 'key': 'u'},
        {'bauteil': 'B3', 'key': 'o'},
      ]);
      merke();
      ruf('verschiebe', [
        ['B2', 'B3'],
        60,
        10,
      ]);
      ruf('drehe', [
        ['B3'],
      ]);
      ruf('legeAn', ['schliesser', 160, 80]);
      merke();
      ruf('loesche', [
        ['B2'],
      ]);
      merke();
      return zeugen;
    }

    test('dieselbe Folge von Bearbeitungen ergibt dasselbe', () {
      final a = ablauf();
      final c = ablauf();
      expect(c, a);
      expect(a.toSet().length, greaterThan(3));
    });

    test('der ganze Ablauf lässt sich Schritt für Schritt zurücknehmen', () {
      final zeugen = ablauf();
      final schritte = <String>[];
      while (ruf('kannRueckgaengig') as bool) {
        ruf('rueckgaengig');
        schritte.add(text(plan()));
      }
      expect(schritte.last, text(schaltung([])));
      while (ruf('kannWiederholen') as bool) {
        ruf('wiederholen');
      }
      expect('${text(plan())}|${ruf('strukturSchluessel')}', zeugen.last);
    });

    test('jeder Plan, den das Modell ausgibt, ist gültig', () {
      ablauf();
      expect(fehlerVon(plan()), isEmpty);
    });
  });
  group('Strompfadnummern', () {
    List<Object?> nummern() => (plan()['strompfade'] as List?) ?? [];

    test('legeStrompfadAn setzt die Nummer auf das Raster, ein Schritt', () {
      gebuchtUndUmkehrbar(
        () => expect(erg('legeStrompfadAn', [103, ' 4 ']), {
          'ok': true,
          'index': 0,
        }),
      );
      ruf('wiederholen');
      expect(nummern(), [
        {'x': 100, 'nr': '4'},
      ]);
    });

    test('legeStrompfadAn weist leere und zu lange Nummern ab', () {
      expect(erg('legeStrompfadAn', [100, '  '])['ok'], isFalse);
      expect(
        erg('legeStrompfadAn', [100, '12345678901'])['fehler'],
        isA<String>(),
      );
      expect(erg('legeStrompfadAn', ['links', '1'])['ok'], isFalse);
      expect(ruf('kannRueckgaengig'), isFalse);
      expect(nummern(), isEmpty);
    });

    test('beschrifteStrompfad ändert, entfernt und bucht nur Änderungen', () {
      lade(
        schaltung([], [], [
          {'x': 100, 'nr': '1'},
          {'x': 200, 'nr': '2'},
        ]),
      );
      expect(erg('beschrifteStrompfad', [1, '2'])['ok'], isFalse);
      expect(ruf('kannRueckgaengig'), isFalse);
      gebuchtUndUmkehrbar(
        () => expect(erg('beschrifteStrompfad', [1, '7'])['ok'], isTrue),
      );
      ruf('wiederholen');
      expect((nummern()[1] as Map)['nr'], '7');
      gebuchtUndUmkehrbar(
        () => expect(erg('beschrifteStrompfad', [0, ''])['ok'], isTrue),
      );
      ruf('wiederholen');
      expect(nummern(), hasLength(1));
      expect(erg('beschrifteStrompfad', [5, 'x'])['ok'], isFalse);
    });
  });

  group('Beschriftungen ziehen', () {
    test('ein Zug, der am Anfang endet, bucht nichts', () {
      lade(
        schaltung([
          b('B1', 'spule', 100, 100, {'bmk': 'Q1'}),
        ]),
      );
      final vorher = ruf('merke');
      ruf('verschiebeMarke', [
        'B1',
        'bmk',
        [30, 10],
        vorher,
      ]);
      ruf('verschiebeMarke', [
        'B1',
        'bmk',
        [0, 0],
        vorher,
      ]);
      expect(ruf('verbuche', [vorher]), isFalse);
      expect(ruf('kannRueckgaengig'), isFalse);
    });

    test('ein Zug über viele Zwischenstände ist ein Schritt', () {
      lade(
        schaltung([
          b('B1', 'spule', 100, 100, {'bmk': 'Q1'}),
        ]),
      );
      final vorher = ruf('merke');
      for (final dx in [5, 12, 30, 41]) {
        ruf('verschiebeMarke', [
          'B1',
          'text',
          [dx, 3],
          vorher,
        ]);
      }
      expect(ruf('verbuche', [vorher]), isTrue);
      expect(bauteil('B1')['lage'], {
        'text': [41, 3],
      });
      expect(ruf('rueckgaengig'), isTrue);
      expect(bauteil('B1').containsKey('lage'), isFalse);
      expect(ruf('kannRueckgaengig'), isFalse);
    });
  });
  group('Korrekturen nach den Reviews zu Meilenstein 2', () {
    /// Ob die Anschlüsse [a] und [b] im selben Netz liegen.
    bool verbunden(String a, String b) {
      final n = (netze(plan())['anschluss'] as Map);
      return n[a] == n[b];
    }

    group('Leitungen nur mit von und nach (1)', () {
      test('werden beim Laden zu Punkten verlegt und verbinden wie vorher', () {
        final original = schaltung(
          [
            b('B1', 'schiene', 0, 40, {'leiter': 'L1', 'laenge': 300}),
            b('B2', 'schliesser', 100, 100, {'bmk': 'K1'}),
            b('B3', 'spule', 100, 200, {'bmk': 'Q1'}),
          ],
          [
            {'id': 'V1', 'von': 'B2.o', 'nach': 'B1'},
            {'id': 'V2', 'von': 'B2.u', 'nach': 'B3.o'},
          ],
        );
        expect(ruf('lade', [original]), isTrue);
        for (final l in leitungen()) {
          expect(l['punkte'], isA<List>(), reason: '${l['id']}');
          expect(l.containsKey('von'), isFalse);
          expect(l.containsKey('nach'), isFalse);
        }
        expect(netze(plan()), netze(original));
      });

      for (final abstand in [60, 80]) {
        test('ein Anschluss nimmt so viele Abzweige, wie Platz ist '
            '(Spalten $abstand Pixel auseinander)', () {
          final spulen = [for (var i = 0; i < 8; i++) i];
          final original = schaltung(
            [
              b('L', 'schiene', 40, 40, {'leiter': 'L1', 'laenge': 800}),
              b('N', 'schiene', 40, 560, {'leiter': 'N', 'laenge': 800}),
              b('S0', 'oeffner', 60, 120, {'bmk': 'S0'}),
              for (final i in spulen)
                b('K$i', 'spule', 200 + abstand * i, 300, {'bmk': 'K$i'}),
            ],
            [
              {'id': 'w0', 'von': 'L', 'nach': 'S0.o'},
              for (final i in spulen) ...[
                {'id': 'a$i', 'von': 'S0.u', 'nach': 'K$i.o'},
                {'id': 'b$i', 'von': 'K$i.u', 'nach': 'N'},
              ],
            ],
          );
          expect(ruf('ladeFehler', [original]), isNull);
          lade(original);
          for (final i in spulen) {
            expect(verbunden('S0.u', 'K$i.o'), isTrue, reason: 'K$i');
          }
          expect(verbunden('S0.u', 'S0.o'), isFalse);
          expect(fehlerVon(plan()), isEmpty);
        });
      }

      test('löscht man das genannte Bauteil, geht die Leitung mit', () {
        lade(
          schaltung(
            [
              b('B1', 'schliesser', 100, 100, {'bmk': 'K1'}),
              b('B2', 'spule', 100, 200, {'bmk': 'Q1'}),
            ],
            [
              {'id': 'V1', 'von': 'B1.u', 'nach': 'B2.o'},
            ],
          ),
        );
        ruf('loesche', [
          ['B1'],
        ]);
        expect(leitungen(), isEmpty);
        expect(fehlerVon(plan()), isEmpty);
      });

      test('ein gespeicherter Stand mit ihnen lässt sich laden', () {
        lade(
          schaltung(
            [
              b('B1', 'schliesser', 100, 100, {'bmk': 'K1'}),
              b('B2', 'spule', 100, 200, {'bmk': 'Q1'}),
            ],
            [
              {'id': 'V1', 'von': 'B1.u', 'nach': 'B2.o'},
            ],
          ),
        );
        ruf('loesche', [
          ['B1'],
        ]);
        final gespeichert = plan();
        js.rufe('T.neu');
        expect(ruf('lade', [gespeichert]), isTrue);
      });

      test('eine Leitung zwischen zwei Anschlüssen mit Bauteil dazwischen '
          'sucht sich einen Weg ohne fremden Anschluss', () {
        final original = schaltung(
          [
            b('B1', 'schliesser', 100, 100, {'bmk': 'K1'}),
            b('B2', 'schliesser', 100, 160, {'bmk': 'K1'}),
            b('B3', 'spule', 100, 220, {'bmk': 'Q1'}),
          ],
          [
            {'id': 'V1', 'von': 'B1.o', 'nach': 'B3.u'},
          ],
        );
        expect(ruf('lade', [original]), isTrue);
        expect(netze(plan()), netze(original));
        expect(verbunden('B2.o', 'B2.u'), isFalse);
      });

      final aufgaben =
          Directory(p.join('test', 'stromlaufplan', 'beispiele'))
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => p.basename(f.path) == 'aufgabe.json')
              .toList()
            ..sort((a, c) => a.path.compareTo(c.path));
      test('es gibt Aufgaben', () => expect(aufgaben, isNotEmpty));

      for (final datei in aufgaben) {
        final name = p.basename(p.dirname(datei.path));
        for (final feld in ['ausgangsstellung', 'musterloesung']) {
          test('aufgabe.json von $name: $feld hat nach dem Laden nur '
              'Leitungen mit Punkten und dieselben Netze', () {
            final aufgabe = (jsonDecode(datei.readAsStringSync()) as Map)
                .cast<String, Object?>();
            final plan0 = aufgabe[feld];
            if (plan0 == null) return;
            final original = (plan0 as Map).cast<String, Object?>();
            js.rufe('T.neu');
            expect(ruf('ladeFehler', [original]), isNull);
            expect(ruf('lade', [original]), isTrue);
            for (final l in leitungen()) {
              expect(l['punkte'], isA<List>(), reason: '${l['id']}');
              expect(l.containsKey('von'), isFalse);
            }
            expect(netze(plan()), netze(original));
          });
        }
      }
    });

    group('gemeinsames Verschieben (2)', () {
      test('das Ende einer Abzweigung folgt der mitverlegten Leitung', () {
        js.rufe('T.neu');
        ruf('legeAn', [
          'schliesser',
          100,
          100,
          {'bmk': 'S1'},
        ]);
        ruf('legeAn', [
          'schliesser',
          100,
          220,
          {'bmk': 'S2'},
        ]);
        ruf('legeAn', [
          'schliesser',
          200,
          220,
          {'bmk': 'K1'},
        ]);
        expect(
          erg('zieheLeitung', [
            {'bauteil': 'B2', 'key': 'o'},
            {'bauteil': 'B1', 'key': 'u'},
          ])['ok'],
          isTrue,
        );
        expect(
          erg('zieheLeitung', [
            {'bauteil': 'B3', 'key': 'o'},
            {
              'leitung': 'V1',
              'punkt': [100, 180],
            },
          ])['ok'],
          isTrue,
        );
        expect(verbunden('B3.o', 'B1.u'), isTrue);
        expect(
          erg('verschiebe', [
            ['B2', 'B3'],
            -50,
            0,
          ])['ok'],
          isTrue,
        );
        expect(verbunden('B3.o', 'B1.u'), isTrue);
        expect(verbunden('B3.o', 'B2.o'), isTrue);
      });
    });

    group('verlegte Leitungen übereinander (3)', () {
      test(
        'beim Verschieben einer Spule überdecken sich die Leitungen nicht',
        () {
          js.rufe('T.neuEditor');
          ruf('legeAn', [
            'spule',
            100,
            100,
            {'bmk': 'K1'},
          ]);
          ruf('legeAn', [
            'leuchte',
            300,
            300,
            {'bmk': 'P1'},
          ]);
          ruf('legeAn', [
            'leuchte',
            300,
            10,
            {'bmk': 'P2'},
          ]);
          expect(
            erg('zieheLeitung', [
              {'bauteil': 'B1', 'key': 'o'},
              {'bauteil': 'B2', 'key': 'o'},
            ])['ok'],
            isTrue,
          );
          expect(
            erg('zieheLeitung', [
              {'bauteil': 'B1', 'key': 'u'},
              {'bauteil': 'B3', 'key': 'u'},
            ])['ok'],
            isTrue,
          );
          expect(verbunden('B1.o', 'B1.u'), isFalse);
          for (final dx in [-20, -40, -60]) {
            final vorher = ruf('merke');
            ruf('verschiebe', [
              ['B1'],
              dx,
              0,
              vorher,
            ]);
            expect(
              verbunden('B1.o', 'B1.u'),
              isFalse,
              reason: 'Die Spule ist bei dx=$dx überbrückt: ${leitungen()}',
            );
            ruf('stelleWieder', [vorher]);
          }
        },
      );
    });

    group('Anschlüsse eines fremden Bauteils (4)', () {
      Map<String, Object?> kette() => schaltung([
        b('B1', 'schiene', 0, 40, {'leiter': 'L1', 'laenge': 400}),
        b('B2', 'schliesser', 100, 100, {'bmk': 'S1'}),
        b('B3', 'spule', 200, 200, {'bmk': 'K1'}),
      ]);

      test('das L läuft nicht durch die Anschlüsse eines Schließers', () {
        js.rufe('T.neuEditor');
        lade(kette());
        final r = erg('zieheLeitung', [
          {
            'schiene': 'B1',
            'punkt': [100, 40],
          },
          {'bauteil': 'B3', 'key': 'o'},
        ]);
        expect(r['ok'], isTrue);
        expect(punkte('V1'), [
          [100, 40],
          [200, 40],
          [200, 200],
        ]);
        expect(verbunden('B2.o', 'B2.u'), isFalse);
      });

      test(
        'steht ein Schließer dazwischen, führt die Leitung um ihn herum',
        () {
          js.rufe('T.neuEditor');
          lade(
            schaltung([
              b('B1', 'schiene', 0, 40, {'leiter': 'L1', 'laenge': 400}),
              b('B2', 'schliesser', 100, 100, {'bmk': 'S1'}),
              b('B3', 'spule', 100, 200, {'bmk': 'K1'}),
            ]),
          );
          final r = erg('zieheLeitung', [
            {
              'schiene': 'B1',
              'punkt': [100, 40],
            },
            {'bauteil': 'B3', 'key': 'o'},
          ]);
          expect(r['ok'], isTrue);
          expect(verbunden('B2.o', 'B3.o'), isFalse);
          expect(verbunden('B2.u', 'B3.o'), isFalse);
        },
      );

      test('ohne Weg wird keine Leitung gelegt und der Satz sagt, warum', () {
        js.rufe('T.neuEditor');
        // Die Spule hat ihren oberen Anschluss zwischen den Anschlüssen dreier
        // Schließer; nach unten liegt ihr eigener Körper.
        lade(
          schaltung([
            b('B1', 'schiene', 0, 40, {'leiter': 'L1', 'laenge': 400}),
            b('B2', 'schliesser', 100, 150, {'bmk': 'S1'}),
            b('B3', 'spule', 100, 200, {'bmk': 'K1'}),
            b('B4', 'schliesser', 90, 160, {'bmk': 'S2'}),
            b('B5', 'schliesser', 110, 160, {'bmk': 'S3'}),
          ]),
        );
        final vorher = text(plan());
        final r = erg('zieheLeitung', [
          {
            'schiene': 'B1',
            'punkt': [100, 40],
          },
          {'bauteil': 'B3', 'key': 'o'},
        ]);
        expect(r['ok'], isFalse);
        expect(r['fehler'], contains('Anschluss'));
        expect(text(plan()), vorher);
        expect(ruf('kannRueckgaengig'), isFalse);
        expect(
          ruf('vorschauLeitung', [
            {
              'schiene': 'B1',
              'punkt': [100, 40],
            },
            {'bauteil': 'B3', 'key': 'o'},
          ]),
          isNull,
        );
      });

      test('beim Verschieben wird nichts überbrückt', () {
        js.rufe('T.neuEditor');
        ruf('legeAn', [
          'schliesser',
          100,
          100,
          {'bmk': 'S1'},
        ]);
        ruf('legeAn', [
          'schliesser',
          100,
          200,
          {'bmk': 'S2'},
        ]);
        ruf('legeAn', [
          'spule',
          200,
          300,
          {'bmk': 'K1'},
        ]);
        ruf('zieheLeitung', [
          {'bauteil': 'B1', 'key': 'u'},
          {'bauteil': 'B2', 'key': 'o'},
        ]);
        ruf('zieheLeitung', [
          {'bauteil': 'B1', 'key': 'o'},
          {'bauteil': 'B3', 'key': 'u'},
        ]);
        expect(verbunden('B1.o', 'B1.u'), isFalse);
        expect(verbunden('B2.o', 'B2.u'), isFalse);
      });

      test('ein Zug, bei dem eine Leitung einen Anschluss berühren müsste, '
          'ist ungültig und ohne den Zug ein Fehler', () {
        js.rufe('T.neuEditor');
        lade(
          schaltung(
            [
              b('B1', 'schliesser', 100, 100, {'bmk': 'S1'}),
              b('B2', 'schliesser', 100, 180, {'bmk': 'S2'}),
              b('B3', 'spule', 100, 260, {'bmk': 'K1'}),
            ],
            [
              v('V1', [
                [100, 140],
                [100, 180],
              ]),
              v('V2', [
                [100, 220],
                [100, 260],
              ]),
            ],
          ),
        );
        // B3 läge mit der Leitung zu B2.u senkrecht unter B1: Ein Weg gibt es
        // dort; verlangt wird nur, dass nichts überbrückt wird.
        final r = erg('verschiebe', [
          ['B3'],
          0,
          -40,
        ]);
        if (r['ok'] == true) {
          expect(verbunden('B1.o', 'B1.u'), isFalse);
          expect(verbunden('B2.o', 'B2.u'), isFalse);
        } else {
          expect(r['fehler'], isA<String>());
        }
      });
    });

    group('Drehen (5)', () {
      test(
        'schneidet eine Leitung auf, auf der danach zwei Anschlüsse liegen',
        () {
          js.rufe('T.neu');
          ruf('legeAn', [
            'schiene',
            0,
            40,
            {'leiter': 'L1', 'laenge': 400},
          ]);
          ruf('legeAn', [
            'schiene',
            0,
            300,
            {'leiter': 'N', 'laenge': 400},
          ]);
          ruf('legeAn', [
            'leuchte',
            300,
            100,
            {'bmk': 'P1'},
          ]);
          ruf('zieheLeitung', [
            {
              'schiene': 'B1',
              'punkt': [300, 40],
            },
            {'bauteil': 'B3', 'key': 'o'},
          ]);
          ruf('zieheLeitung', [
            {'bauteil': 'B3', 'key': 'u'},
            {
              'schiene': 'B2',
              'punkt': [300, 300],
            },
          ]);
          ruf('zieheLeitung', [
            {
              'punkt': [100, 200],
            },
            {
              'punkt': [380, 200],
            },
          ]);
          expect(
            erg('legeAn', [
              'spule',
              200,
              200,
              {'bmk': 'Q1'},
            ])['ok'],
            isTrue,
          );
          expect(verbunden('B4.o', 'B4.u'), isFalse);
          final r = erg('drehe', [
            ['B4'],
            270,
          ]);
          expect(r['ok'], isTrue);
          // Beide Anschlüsse liegen nun auf der Leitung bei y=200: Sie wird
          // aufgeschnitten, und die Spule ist nicht überbrückt.
          expect(verbunden('B4.o', 'B4.u'), isFalse);
          expect(leitungen(), hasLength(4));
          expect(ruf('rueckgaengig'), isTrue);
          expect(leitungen(), hasLength(3));
        },
      );
    });

    group('Bauteil auf Bauteil (6)', () {
      setUp(() {
        js.rufe('T.neu');
        ruf('legeAn', [
          'spule',
          100,
          100,
          {'bmk': 'Q1'},
        ]);
        ruf('vergissVerlauf');
      });

      test('Ablegen auf einem anderen wird abgelehnt', () {
        final vorher = text(plan());
        final r = erg('legeAn', [
          'leuchte',
          100,
          110,
          {'bmk': 'P1'},
        ]);
        expect(r['ok'], isFalse);
        expect(r['fehler'], contains('Spule Q1'));
        expect(text(plan()), vorher);
        expect(ruf('kannRueckgaengig'), isFalse);
        // Auch die Kennung ist nicht verbraucht.
        expect(
          erg('legeAn', [
            'leuchte',
            200,
            100,
            {'bmk': 'P1'},
          ])['id'],
          'B2',
        );
      });

      test('Aneinanderstoßen mit dem Rand ist erlaubt', () {
        expect(
          erg('legeAn', [
            'spule',
            100,
            140,
            {'bmk': 'Q2'},
          ])['ok'],
          isTrue,
        );
      });

      test('ohne Zug wird das Verschieben auf ein anderes abgelehnt', () {
        ruf('legeAn', [
          'leuchte',
          200,
          100,
          {'bmk': 'P1'},
        ]);
        ruf('vergissVerlauf');
        final vorher = text(plan());
        final r = erg('verschiebe', [
          ['B2'],
          -100,
          0,
        ]);
        expect(r['ok'], isFalse);
        expect(r['fehler'], contains('Spule Q1'));
        expect(text(plan()), vorher);
        expect(ruf('kannRueckgaengig'), isFalse);
      });

      test('im Zug gilt die Lage, ist aber ungültig gemeldet', () {
        ruf('legeAn', [
          'leuchte',
          200,
          100,
          {'bmk': 'P1'},
        ]);
        ruf('vergissVerlauf');
        final vorher = ruf('merke');
        final r = erg('verschiebe', [
          ['B2'],
          -100,
          0,
          vorher,
        ]);
        expect(r['ok'], isTrue);
        expect(r['ungueltig'], contains('Spule Q1'));
        expect(bauteil('B2')['x'], 100);
        final frei = erg('verschiebe', [
          ['B2'],
          0,
          100,
          vorher,
        ]);
        expect(frei['ungueltig'], isNull);
      });

      test('Drehen auf ein anderes Bauteil wird abgelehnt', () {
        ruf('legeAn', [
          'spule',
          130,
          100,
          {'bmk': 'Q2'},
        ]);
        ruf('vergissVerlauf');
        final vorher = text(plan());
        final r = erg('drehe', [
          ['B2'],
          90,
        ]);
        expect(r['ok'], isFalse);
        expect(r['fehler'], contains('Spule Q1'));
        expect(text(plan()), vorher);
      });
    });

    group('Pfeiltaste (8)', () {
      test(
        'ein Schritt mit Verschieben und Ablegen ist ein Rückgängig-Schritt',
        () {
          js.rufe('T.neu');
          ruf('legeAn', [
            'spule',
            100,
            100,
            {'bmk': 'Q1'},
          ]);
          ruf('vergissVerlauf');
          final r = js.rufe('T.schiebeInEinemSchritt', [
            ['B1'],
            10,
            0,
          ]);
          expect((r as Map)['ok'], isTrue);
          expect(bauteil('B1')['x'], 110);
          expect(ruf('rueckgaengig'), isTrue);
          expect(bauteil('B1')['x'], 100);
          expect(ruf('kannRueckgaengig'), isFalse);
          expect(ruf('wiederholen'), isTrue);
          expect(bauteil('B1')['x'], 110);
        },
      );

      test('verschiebe ohne Zug schneidet auf und ist ein Schritt', () {
        js.rufe('T.neu');
        ruf('zieheLeitung', [
          {
            'punkt': [200, 100],
          },
          {
            'punkt': [200, 300],
          },
        ]);
        ruf('legeAn', [
          'spule',
          240,
          150,
          {'bmk': 'Q1'},
        ]);
        ruf('vergissVerlauf');
        erg('verschiebe', [
          ['B1'],
          -40,
          0,
        ]);
        expect(leitungen(), hasLength(2));
        expect(ruf('rueckgaengig'), isTrue);
        expect(leitungen(), hasLength(1));
        expect(ruf('kannRueckgaengig'), isFalse);
      });
    });

    group('Schienen verlängern (12)', () {
      Map<String, Object?> schiene() => bauteil('B1');
      int rechts() => (schiene()['x'] as int) + (schiene()['laenge'] as int);

      setUp(() {
        js.rufe('T.neu');
        lade(
          schaltung(
            [
              b('B1', 'schiene', 100, 40, {'leiter': 'L1', 'laenge': 200}),
              b('B2', 'schliesser', 200, 100, {'bmk': 'S1'}),
            ],
            [
              v('V1', [
                [200, 100],
                [200, 40],
              ]),
            ],
          ),
        );
      });

      test('das rechte Ende wächst im Raster, ein Schritt', () {
        final r = erg('verlaengereSchiene', ['B1', 'ende', 413]);
        expect(r['ok'], isTrue);
        expect(schiene()['laenge'], 310);
        expect(schiene()['x'], 100);
        expect(ruf('rueckgaengig'), isTrue);
        expect(schiene()['laenge'], 200);
        expect(ruf('kannRueckgaengig'), isFalse);
      });

      test('das linke Ende wächst nach links und verschiebt den Anfang', () {
        final r = erg('verlaengereSchiene', ['B1', 'anfang', 40]);
        expect(r['ok'], isTrue);
        expect(schiene()['x'], 40);
        expect(schiene()['laenge'], 260);
      });

      test('Leitungsenden auf der Schiene bleiben verbunden', () {
        final vorher = netze(plan());
        ruf('verlaengereSchiene', ['B1', 'ende', 500]);
        ruf('verlaengereSchiene', ['B1', 'anfang', 0]);
        expect(netze(plan())['anzahl'], vorher['anzahl']);
        expect(verbunden('B2.o', 'B2.o'), isTrue);
      });

      test('wächst sie über den Auslauf einer Leitung, bleiben die Netze, und '
          'am Knick erscheint der Verbindungspunkt', () {
        lade(
          schaltung(
            [
              b('B1', 'schiene', 100, 40, {'leiter': 'L1', 'laenge': 200}),
              b('B2', 'schliesser', 90, 140, {'bmk': 'S1'}),
            ],
            [
              v('V1', [
                [90, 140],
                [90, 40],
                [110, 40],
              ]),
            ],
          ),
        );
        Object? verbindungspunkte() =>
            js.rufe('PlanLeitungen.verzweigungspunkte', [
              leitungen(),
              [
                for (final a in (js.rufe('PlanBibliothek.anschlussLagen', [
                  bauteil('B2'),
                ]) as List).cast<Map>())
                  [a['x'], a['y']],
              ],
              [
                js.rufe('PlanBibliothek.schienenLinie', [schiene()]),
              ],
            ]);
        final vorher = netze(plan());
        expect(verbindungspunkte(), isEmpty);
        ruf('verlaengereSchiene', ['B1', 'anfang', 40]);
        expect(schiene()['x'], 40);
        expect(netze(plan()), vorher);
        expect(verbindungspunkte(), [
          [90, 40],
        ]);
      });

      test('Kürzen endet dort, wo das letzte Ende auf der Schiene sitzt', () {
        ruf('verlaengereSchiene', ['B1', 'ende', 110]);
        expect(schiene()['laenge'], 100);
        expect(rechts(), 200);
        // Von links bleibt mindestens ein Raster, das Ende bei (200,40) darauf.
        ruf('verlaengereSchiene', ['B1', 'anfang', 290]);
        expect(schiene()['x'], 190);
        expect(rechts(), 200);
        // Das Ende bei (200,40) bleibt als Schienenende erhalten.
        expect(
          (netze(plan())['schiene'] as Map)['B1'],
          (netze(plan())['leitung'] as Map)['V1'],
        );
      });

      test('ein Anschluss auf der Schiene hält sie ebenso', () {
        ruf('legeAn', [
          'schliesser',
          260,
          40,
          {'bmk': 'S2'},
        ]);
        ruf('verlaengereSchiene', ['B1', 'ende', 110]);
        expect(rechts(), 260);
      });

      test('eine Schiene bleibt mindestens ein Raster lang', () {
        lade(
          schaltung([
            b('B1', 'schiene', 100, 40, {'leiter': 'L1', 'laenge': 200}),
          ]),
        );
        ruf('verlaengereSchiene', ['B1', 'ende', 0]);
        expect(schiene()['laenge'], 10);
        ruf('verlaengereSchiene', ['B1', 'anfang', 500]);
        expect(schiene()['laenge'], 10);
        expect(schiene()['x'], 100);
      });

      test('sie wächst nicht über ein Leitungsende hinaus, das sie sonst '
          'neu verbände', () {
        ruf('legeAn', [
          'schliesser',
          400,
          100,
          {'bmk': 'S3'},
        ]);
        ruf('zieheLeitung', [
          {'bauteil': 'B3', 'key': 'o'},
          {
            'punkt': [400, 40],
          },
        ]);
        ruf('verlaengereSchiene', ['B1', 'ende', 600]);
        expect(rechts(), 390);
        expect(verbunden('B3.o', 'B2.o'), isFalse);
      });

      test('nur Schienen lassen sich verlängern, nichts im Lesemodus', () {
        expect(erg('verlaengereSchiene', ['B2', 'ende', 400]), {'ok': false});
        expect(erg('verlaengereSchiene', ['B1', 'mitte', 400]), {'ok': false});
        ruf('sperre');
        expect(erg('verlaengereSchiene', ['B1', 'ende', 400]), {'ok': false});
      });
    });
  });

  group('Länge des freien Textes', () {
    final zuLang = 'x' * 501;

    setUp(() => js.rufe('T.neu', const []));

    test('500 Zeichen gehen, 501 nicht: beim Beschriften', () {
      ruf('legeAn', [
        'spule',
        100,
        100,
        {'bmk': 'Q1'},
      ]);
      final vorher = text(plan());
      expect(
        erg('beschrifte', [
          'B1',
          {'text': 'x' * 500},
        ])['ok'],
        isTrue,
      );
      final r = erg('beschrifte', [
        'B1',
        {'text': zuLang},
      ]);
      expect(r['ok'], isFalse);
      expect(r['fehler'], contains('500'));
      expect(vorher, isNot(text(plan())));
      expect(bauteil('B1')['text'], 'x' * 500);
    });

    test('eine Schaltung mit zu langem Text lädt nicht', () {
      final stand = schaltung([
        b('B1', 'spule', 100, 100, {'text': zuLang}),
      ]);
      expect(
        ruf('ladeFehler', [stand]),
        allOf(contains('500'), contains('B1')),
      );
      expect(ruf('lade', [stand]), isFalse);
    });
  });

  group('LOGO!', () {
    const programm = {
      'bloecke': [
        {
          'id': 'Q1',
          'typ': 'Q',
          'ein': ['I1'],
        },
      ],
    };
    Map<String, Object?> logo([Map<String, Object?> mehr = const {}]) =>
        b('B1', 'logo', 100, 100, {'bmk': 'K1', ...mehr});

    test('setzeInneres ist ein Rückgängig-Schritt und ändert den Aufbau', () {
      lade(schaltung([logo()]));
      final vorher = ruf('strukturSchluessel');
      gebuchtUndUmkehrbar(() {
        expect(erg('setzeInneres', ['B1', programm])['ok'], isTrue);
      });
      expect(bauteil('B1')['inneres'], programm);
      expect(ruf('strukturSchluessel'), isNot(vorher));
      expect(erg('setzeInneres', ['B1', programm])['ok'], isFalse);
      expect(erg('setzeInneres', ['B1', null])['ok'], isTrue);
      expect(bauteil('B1'), isNot(contains('inneres')));
    });

    test('nur ein Bauteil mit Innenleben hat ein Programm', () {
      lade(schaltung([b('B1', 'spule', 100, 100)]));
      expect(erg('setzeInneres', ['B1', programm])['ok'], isFalse);
      expect(erg('setzeInneres', ['B9', programm])['ok'], isFalse);
    });

    test('fest: Programm ja, Verschieben und Umbeschriften nein', () {
      final vorgabe = schaltung([logo()]);
      js.rufe('T.neuGesperrt', [vorgabe]);
      expect(erg('setzeInneres', ['B1', programm])['ok'], isTrue);
      expect(
        erg('verschiebe', [
          ['B1'],
          10,
          0,
        ])['ok'],
        isFalse,
      );
      expect(
        erg('beschrifte', [
          'B1',
          {'bmk': 'K2'},
        ])['ok'],
        isFalse,
      );
      // Ein anderes Programm als das der Vorgabe ist keine veränderte Vorgabe.
      expect(ruf('vorgabeAbweichung', [plan()]), isNull);
    });

    test('dreht nicht', () {
      lade(schaltung([logo()]));
      final r = erg('drehe', [
        ['B1'],
        90,
      ]);
      expect(r['ok'], isFalse);
      expect(r['fehler'], 'Die LOGO! 230RCE lässt sich nicht drehen.');
      expect(
        erg('neuesBauteil', [
          'logo',
          0,
          0,
          {'dreh': 90},
        ])['ok'],
        isFalse,
      );
      lade(schaltung([logo(), b('B2', 'spule', 500, 100)]));
      expect(
        erg('drehe', [
          ['B1', 'B2'],
          90,
        ])['ok'],
        isTrue,
      );
      expect(bauteil('B1'), isNot(contains('dreh')));
      expect(bauteil('B2')['dreh'], 90);
    });

    test('eine zweite wird nicht gelegt', () {
      lade(schaltung([logo()]));
      final r = erg('legeAn', ['logo', 500, 100]);
      expect(r['ok'], isFalse);
      expect(
        r['fehler'],
        'Im Plan ist schon eine LOGO! 230RCE. Mehr als eine geht nicht.',
      );
      expect(bauteile(), hasLength(1));
    });

    group('Programmansicht', () {
      const mitLage = {
        'bloecke': [
          {
            'id': 'Q1',
            'typ': 'Q',
            'ein': ['I1'],
            'x': 40,
            'y': 40,
          },
        ],
      };
      const anderes = {
        'bloecke': [
          {
            'id': 'Q2',
            'typ': 'Q',
            'ein': ['I2'],
          },
        ],
      };
      void oeffne([Object? inneres = programm, bool leer = false]) {
        lade(
          schaltung([
            logo({'inneres': inneres}),
          ]),
        );
        js.rufe('T.sitzung', ['B1', mitLage, leer]);
      }

      Object? s(String name, [List<Object?> args = const []]) =>
          js.rufe('T.ruf', ['s.$name', args]);

      test('jede Änderung steht sofort im Plan, zusammen ein Schritt', () {
        oeffne();
        s('schreibe', [programm]);
        s('schreibe', [anderes]);
        expect(bauteil('B1')['inneres'], anderes);
        expect(s('veraendert'), isTrue);
        expect(s('uebernimm'), isTrue);
        ruf('rueckgaengig');
        expect(bauteil('B1')['inneres'], programm);
        ruf('wiederholen');
        expect(bauteil('B1')['inneres'], anderes);
      });

      test('Abbrechen stellt den Plan ohne Schritt wieder her', () {
        oeffne();
        final vorher = text(plan());
        s('schreibe', [anderes]);
        expect(s('verwirf'), isTrue);
        expect(text(plan()), vorher);
        ruf('rueckgaengig');
        expect(text(plan()), vorher);
      });

      test('ohne Änderung bleibt das Programm Zeichen für Zeichen', () {
        oeffne();
        s('schreibe', [anderes]);
        s('schreibe', [mitLage]);
        expect(s('veraendert'), isFalse);
        expect(bauteil('B1')['inneres'], programm);
        expect(s('uebernimm'), isFalse);
      });

      test('ein unlesbares Programm kommt mit Abbrechen und Strg+Z zurück', () {
        const kaputt = {'bloecke': 'kaputt'};
        oeffne(kaputt, true);
        expect(bauteil('B1'), isNot(contains('inneres')));
        expect(s('veraendert'), isFalse);
        expect(s('verwirf'), isTrue);
        expect(bauteil('B1')['inneres'], kaputt);

        oeffne(kaputt, true);
        expect(s('uebernimm'), isTrue);
        ruf('rueckgaengig');
        expect(bauteil('B1')['inneres'], kaputt);
      });
    });

    test('ihr Umfang als Text', () {
      String umfang(Object? inneres) {
        final u = js.rufe('PlanSim.umfangInneres', [
          logo({'inneres': inneres}),
        ]) as Map;
        expect(u['lesbar'], u['text'] != 'nicht lesbar');
        return u['text'] as String;
      }

      Map<String, Object?> und(String id) => {
        'id': id,
        'typ': 'AND',
        'ein': [null, null, null, null],
      };
      expect(umfang(null), 'leer');
      expect(umfang({'bloecke': <Object?>[]}), 'leer');
      expect(umfang(programm), 'nur Ein- und Ausgänge');
      expect(
        umfang({
          'bloecke': [und('B001')],
        }),
        '1 Baustein',
      );
      expect(
        umfang({
          'bloecke': [und('B001'), und('B002')],
        }),
        '2 Bausteine',
      );
      expect(umfang({'bloecke': 'kaputt'}), 'nicht lesbar');
      expect(
        js.rufe('PlanSim.umfangInneres', [b('B2', 'spule', 0, 0)]),
        isNull,
      );
    });

    test('beim Laden fällt eine Drehung weg, zwei bleiben stehen', () {
      lade(
        schaltung([
          logo({'dreh': 90}),
          b('B2', 'logo', 100, 400),
        ]),
      );
      expect(bauteile(), hasLength(2));
      expect(bauteil('B1'), isNot(contains('dreh')));
    });

    test('ein Kontakt kann nicht zu ihr gehören', () {
      expect(
        js.rufe('PlanBeschriftung.gehoertZuKandidaten', [
          [logo()],
        ]),
        isEmpty,
      );
    });
  });

  group('Leitung um das eigene Bauteil', () {
    // Die LOGO! der Beispielaufgabe: N oben, die Schiene N unter dem Kasten.
    void ladeLeer() => expect(
      ruf('lade', [
        jsonDecode(
          File(
            'test/stromlaufplan/beispiele/wendeschuetz-logo/loesungen/leer.json',
          ).readAsStringSync(),
        ),
      ]),
      isTrue,
    );

    for (final (key, x) in [('n', 320), ('i1', 360)]) {
      test('vom Anschluss $key oben zur Schiene N darunter', () {
        ladeLeer();
        final von = {'bauteil': 'B5', 'key': key};
        final nach = {
          'schiene': 'B4',
          'punkt': [x, 740],
        };
        final vorschau = ruf('vorschauLeitung', [von, nach]) as List?;
        expect(vorschau, isNotNull);
        expect(vorschau!.first, [x, 360]);
        expect(vorschau.last, [x, 740]);
        expect((ruf('zieheLeitung', [von, nach]) as Map)['ok'], isTrue);
      });
    }
  });
}
