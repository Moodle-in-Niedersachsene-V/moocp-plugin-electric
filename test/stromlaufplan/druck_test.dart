import 'dart:math' as math;

import 'package:test/test.dart';

import '../support/plan_symbole_zugriff.dart';

/// Die Schaltzeichen ohne Browser: Jeder Bauteiltyp der Bibliothek ergibt
/// wohlgeformtes SVG, jede Anschlusslage der Bibliothek ist Endpunkt einer
/// gezeichneten Linie (für alle vier Drehungen), die Zeichen der Leiste tragen
/// keine Schrift, das Rechteck um ein Symbol enthält alle gezeichneten Punkte,
/// und gezeichnet wird deterministisch.

/// Ein Knoten des gezeichneten SVG.
class _Knoten {
  final String name;
  final Map<String, String> attribute;
  final List<_Knoten> kinder = [];
  final StringBuffer text = StringBuffer();

  _Knoten(this.name, this.attribute);

  Iterable<_Knoten> get alle sync* {
    yield this;
    for (final k in kinder) {
      yield* k.alle;
    }
  }

  double zahl(String schluessel) => double.parse(attribute[schluessel]!);
}

String _entschluesselt(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&amp;', '&');

/// Liest [xml] und prüft dabei, dass es wohlgeformt ist (Tags geschachtelt,
/// Attribute in Anführungszeichen, keine rohen `<` und `&` im Text).
_Knoten _lies(String xml) {
  final stapel = <_Knoten>[];
  _Knoten? wurzel;
  var ende = 0;
  void text(String t) {
    expect(t.contains('<'), isFalse, reason: t);
    expect(
      RegExp(r'&(?!amp;|lt;|gt;|quot;|apos;|#\d+;)').hasMatch(t),
      isFalse,
      reason: t,
    );
    if (stapel.isNotEmpty) stapel.last.text.write(_entschluesselt(t));
  }

  for (final m in RegExp('<[^>]*>').allMatches(xml)) {
    text(xml.substring(ende, m.start));
    ende = m.end;
    final tag = m[0]!;
    if (tag.startsWith('</')) {
      expect(stapel, isNotEmpty, reason: tag);
      expect(tag, '</${stapel.removeLast().name}>');
      continue;
    }
    final k = RegExp(r'^<([A-Za-z][\w-]*)((?:\s+[\w:-]+="[^"<]*")*)\s*(/?)>$')
        .firstMatch(tag);
    expect(k, isNotNull, reason: tag);
    final attribute = {
      for (final a in RegExp(r'([\w:-]+)="([^"]*)"').allMatches(k![2]!))
        a[1]!: _entschluesselt(a[2]!),
    };
    final knoten = _Knoten(k[1]!, attribute);
    if (stapel.isEmpty) {
      expect(wurzel, isNull, reason: 'Es gibt nur eine Wurzel.');
      wurzel = knoten;
    } else {
      stapel.last.kinder.add(knoten);
    }
    if (k[3] != '/') stapel.add(knoten);
  }
  text(xml.substring(ende));
  expect(stapel, isEmpty);
  return wurzel!;
}

/// Lage und Drehung einer Gruppe aus ihrer Transformation.
(double, double, int) _lage(_Knoten g) {
  final m = RegExp(r'^translate\((-?[\d.]+) (-?[\d.]+)\)(?: rotate\((\d+)\))?$')
      .firstMatch(g.attribute['transform'] ?? '');
  expect(m, isNotNull, reason: '${g.attribute['transform']}');
  return (double.parse(m![1]!), double.parse(m[2]!), int.parse(m[3] ?? '0'));
}

(double, double) _dreh(double x, double y, int grad) {
  final w = grad * math.pi / 180;
  // Nur Vielfache von 90 Grad kommen vor: auf ganze Zahlen runden, damit der
  // Vergleich nicht an Fließkommafehlern scheitert.
  final c = math.cos(w).round();
  final s = math.sin(w).round();
  return (x * c - y * s, x * s + y * c);
}

String _punkt(double x, double y) =>
    '${x.toStringAsFixed(2)},${y.toStringAsFixed(2)}';

/// Alle Punkte, die ein Symbol zeichnet (Linien, Rechtecke, Kreise,
/// Pfadpunkte, Textanker), in der Ebene des Plans.
List<(double, double)> _punkte(_Knoten g) {
  final (gx, gy, grad) = _lage(g);
  final aus = <(double, double)>[];
  void add(double x, double y) {
    final (dx, dy) = _dreh(x, y, grad);
    aus.add((gx + dx, gy + dy));
  }

  for (final k in g.alle) {
    switch (k.name) {
      case 'line':
        add(k.zahl('x1'), k.zahl('y1'));
        add(k.zahl('x2'), k.zahl('y2'));
      case 'rect':
        add(k.zahl('x'), k.zahl('y'));
        add(k.zahl('x') + k.zahl('width'), k.zahl('y') + k.zahl('height'));
      case 'circle':
        add(k.zahl('cx') - k.zahl('r'), k.zahl('cy') - k.zahl('r'));
        add(k.zahl('cx') + k.zahl('r'), k.zahl('cy') + k.zahl('r'));
      case 'path':
        final zahlen = RegExp(r'[MLA]|-?\d+(?:\.\d+)?')
            .allMatches(k.attribute['d']!)
            .map((m) => m[0]!)
            .toList();
        var i = 0;
        while (i < zahlen.length) {
          final befehl = zahlen[i++];
          if (befehl == 'A') i += 5;
          add(double.parse(zahlen[i]), double.parse(zahlen[i + 1]));
          i += 2;
        }
      case 'text':
        add(k.zahl('x'), k.zahl('y'));
    }
  }
  return aus;
}

/// Die Endpunkte aller Linien eines Symbols in der Ebene des Plans.
Set<String> _linienEnden(_Knoten g) {
  final (gx, gy, grad) = _lage(g);
  final aus = <String>{};
  for (final k in g.alle.where((k) => k.name == 'line')) {
    for (final n in ['1', '2']) {
      final (dx, dy) = _dreh(k.zahl('x$n'), k.zahl('y$n'), grad);
      aus.add(_punkt(gx + dx, gy + dy));
    }
  }
  return aus;
}

void main() {
  late PlanSymboleZugriff z;
  late List<Map<String, Object?>> typen;

  setUpAll(() async {
    z = await PlanSymboleZugriff.laden();
    typen = z.typen();
  });
  tearDownAll(() => z.freigeben());

  Map<String, Object?> bauteil(String typ, {int dreh = 0}) => {
    'id': 'B1',
    'typ': typ,
    'x': 100,
    'y': 60,
    'dreh': dreh,
    'laenge': 120,
    'leiter': 'L1',
    'text': 'Freier Text\nzweite Zeile',
    'bmk': 'Q1',
  };

  /// Die Stellungen, die die Simulation anzeigen kann.
  const stellungen = <Map<String, Object?>>[
    {},
    {'geschlossen': true},
    {'geschlossen': false},
    {'betaetigt': true, 'geschlossen': true},
    {'erregt': true},
    {'leuchtet': true},
    {'ausgeloest': true, 'geschlossen': false},
    {
      'motor': {'laeuft': true, 'richtung': 'rechts', 'schaltung': 'stern'},
    },
    {
      'motor': {'laeuft': true, 'richtung': 'links', 'schaltung': 'dreieck'},
    },
    {'kurzschluss': true},
  ];

  test('die Bibliothek hat Typen', () {
    expect(typen, isNotEmpty);
  });

  group('SVG je Typ', () {
    test('wohlgeformt, mit genau einer Gruppe je Bauteil', () {
      for (final e in typen) {
        final typ = e['typ']! as String;
        final svg = _lies(z.druckSvg(bauteil(typ)));
        expect(svg.name, 'svg', reason: typ);
        final gruppen = svg.kinder.where((k) => k.name == 'g').toList();
        expect(gruppen, hasLength(1), reason: typ);
        expect(gruppen.single.attribute['class'], contains('sp-bauteil'));
        expect(gruppen.single.attribute['class'], contains('sp-typ-$typ'));
        expect(gruppen.single.attribute['data-id'], 'B1');
        expect(
          svg.alle.where(
            (k) => k.attribute['class']?.contains('sp-bauteil') ?? false,
          ),
          hasLength(1),
          reason: typ,
        );
      }
    });

    test('in jeder Stellung wohlgeformt', () {
      for (final e in typen) {
        final typ = e['typ']! as String;
        for (final zustand in stellungen) {
          _lies(z.zeichne(bauteil(typ), zustand));
        }
      }
    });

    test('ohne Adresse, Skript und Vorlagenzeichen', () {
      for (final e in typen) {
        final svg = z.druckSvg(bauteil(e['typ']! as String));
        expect(svg, isNot(contains('http')));
        expect(svg, isNot(contains('<script')));
        expect(svg, contains('sp-bauteil'));
      }
    });

    test('ein unbekannter Typ wirft', () {
      expect(() => z.zeichne({'typ': 'gibt_es_nicht'}), throwsStateError);
      expect(() => z.palette('gibt_es_nicht'), throwsStateError);
    });
  });

  group('Anschlüsse', () {
    for (final dreh in [0, 90, 180, 270]) {
      test('jede Anschlusslage ist Endpunkt einer Linie, Drehung $dreh', () {
        for (final e in typen) {
          final typ = e['typ']! as String;
          final b = bauteil(typ, dreh: dreh);
          final lagen = z.anschlussLagen(b);
          for (final zustand in stellungen) {
            final g = _lies(z.zeichne(b, zustand));
            final enden = _linienEnden(g);
            for (final lage in lagen) {
              final punkt = _punkt(
                (lage['x']! as num).toDouble(),
                (lage['y']! as num).toDouble(),
              );
              expect(
                enden,
                contains(punkt),
                reason: '$typ ${lage['key']} bei $dreh Grad, $zustand',
              );
            }
          }
        }
      });
    }

    test('Schiene und Text haben keine Anschlüsse, drehen aber auch nicht', () {
      for (final typ in ['schiene', 'text']) {
        final g = _lies(z.zeichne(bauteil(typ, dreh: 90)));
        expect(_lage(g).$3, 0, reason: typ);
      }
    });
  });

  group('Zeichen der Leiste', () {
    test('tragen keine Schrift und keine Kennung', () {
      for (final e in typen) {
        final typ = e['typ']! as String;
        final svg = z.palette(typ);
        expect(svg, isNot(contains('<text')), reason: typ);
        final g = _lies(svg);
        expect(g.name, 'g');
        expect(g.attribute['class'], contains('sp-palette'));
        expect(g.attribute.containsKey('data-id'), isFalse);
        expect(g.alle.where((k) => k.name != 'g'), isNotEmpty, reason: typ);
      }
    });

    test('liegen mit der Größe von paletteMass in ihrem Feld', () {
      for (final e in typen) {
        final typ = e['typ']! as String;
        final mass = z.paletteMass(typ);
        final breite = (mass['breite']! as num).toDouble();
        final hoehe = (mass['hoehe']! as num).toDouble();
        final g = _lies(z.palette(typ));
        final m = RegExp(r'^translate\((-?[\d.]+) (-?[\d.]+)\)$')
            .firstMatch(g.attribute['transform']!)!;
        final dx = double.parse(m[1]!);
        final dy = double.parse(m[2]!);
        for (final k in g.alle.where((k) => k.name == 'line')) {
          for (final n in ['1', '2']) {
            final x = k.zahl('x$n') + dx;
            final y = k.zahl('y$n') + dy;
            expect(x, inInclusiveRange(0, breite), reason: typ);
            expect(y, inInclusiveRange(0, hoehe), reason: typ);
          }
        }
      }
    });
  });

  group('Rechteck um das Symbol', () {
    for (final dreh in [0, 90, 180, 270]) {
      test('enthält alle gezeichneten Punkte, Drehung $dreh', () {
        for (final e in typen) {
          final typ = e['typ']! as String;
          final b = bauteil(typ, dreh: dreh);
          final box = z.begrenzung(b);
          for (final zustand in stellungen) {
            final g = _lies(z.zeichne(b, zustand));
            for (final (x, y) in _punkte(g)) {
              const t = 1e-6;
              expect(
                x,
                inInclusiveRange(box['x1']! - t, box['x2']! + t),
                reason: '$typ $dreh $zustand x',
              );
              expect(
                y,
                inInclusiveRange(box['y1']! - t, box['y2']! + t),
                reason: '$typ $dreh $zustand y',
              );
            }
          }
        }
      });
    }

    test('eine längere Schiene und mehr Text machen das Rechteck größer', () {
      final kurz = z.begrenzung({...bauteil('schiene'), 'laenge': 50});
      final lang = z.begrenzung({...bauteil('schiene'), 'laenge': 400});
      expect(lang['x2']! - lang['x1']!, greaterThan(kurz['x2']! - kurz['x1']!));
      final eine = z.begrenzung({...bauteil('text'), 'text': 'Eins'});
      final zwei = z.begrenzung({...bauteil('text'), 'text': 'Eins\nZwei'});
      expect(zwei['y2']! - zwei['y1']!, greaterThan(eine['y2']! - eine['y1']!));
    });
  });

  group('Gezeichnet wird deterministisch', () {
    test('gleiche Eingabe, gleicher Text', () {
      for (final e in typen) {
        final typ = e['typ']! as String;
        for (final zustand in stellungen) {
          expect(
            z.zeichne(bauteil(typ), zustand),
            z.zeichne(bauteil(typ), zustand),
            reason: typ,
          );
        }
        expect(z.palette(typ), z.palette(typ), reason: typ);
      }
    });

    test(
      'die Eingabe bleibt unverändert und die Reihenfolge der Felder egal',
      () {
        final a = bauteil('motor3');
        final b = {for (final k in a.keys.toList().reversed) k: a[k]};
        expect(z.zeichne(a), z.zeichne(b));
      },
    );
  });

  group('Inhalt der Symbole', () {
    String blattEnde(String typ, Map<String, Object?> zustand) {
      final g = _lies(z.zeichne(bauteil(typ), zustand));
      final klinge = g.alle.firstWhere(
        (k) => k.attribute['class']?.contains('sp-klinge') ?? false,
      );
      return _punkt(klinge.zahl('x2'), klinge.zahl('y2'));
    }

    test(
      'Schließer ist offen, Öffner geschlossen, solange nichts anderes gilt',
      () {
        expect(
          blattEnde('schliesser', {}),
          isNot(blattEnde('schliesser', {'geschlossen': true})),
        );
        expect(
          blattEnde('oeffner', {}),
          blattEnde('oeffner', {'geschlossen': true}),
        );
        expect(
          blattEnde('oeffner', {}),
          isNot(blattEnde('oeffner', {'geschlossen': false})),
        );
        expect(blattEnde('schliesser', {'geschlossen': true}), '0.00,11.00');
      },
    );

    test('Öffner hat den Anschlag, Schließer nicht', () {
      int waagerechte(String typ) => _lies(z.zeichne(bauteil(typ))).alle
          .where(
            (k) =>
                k.name == 'line' &&
                k.attribute['y1'] == k.attribute['y2'] &&
                k.attribute['class'] == 'sp-l',
          )
          .length;
      expect(waagerechte('oeffner'), waagerechte('schliesser') + 1);
    });

    test('der Hauptkontakt hat drei Klingen und eine Wirklinie dazwischen', () {
      final g = _lies(z.zeichne(bauteil('hauptkontakt3')));
      expect(
        g.alle.where(
          (k) => k.attribute['class']?.contains('sp-klinge') ?? false,
        ),
        hasLength(3),
      );
      expect(
        g.alle.where(
          (k) => k.name == 'line' && k.attribute['class'] == 'sp-wirk',
        ),
        hasLength(1),
      );
    });

    /// Die Seite, auf die der Bogen des Kontakts ausschlägt, aus der Geometrie
    /// des Pfads `M x0 y0 A r r 0 gross sweep x1 y1` (y zeigt nach unten): Der
    /// Mittelpunkt liegt bei einem kleinen Bogen mit sweep 1 rechts der
    /// Laufrichtung, mit sweep 0 links; der Bogen wölbt sich davon weg.
    String bogenSeite(String typ) {
      final g = _lies(z.zeichne(bauteil(typ)));
      final d = g.alle.firstWhere((k) => k.name == 'path').attribute['d']!;
      final m = RegExp(
        r'^M(\S+) (\S+) A(\S+) (\S+) (\S+) (\d) (\d) (\S+) (\S+)$',
      ).firstMatch(d)!;
      final dx = double.parse(m[8]!) - double.parse(m[1]!);
      final dy = double.parse(m[9]!) - double.parse(m[2]!);
      expect(m[6], '0', reason: 'ein kleiner Bogen');
      expect(dx, 0, reason: 'die Sehne steht senkrecht');
      // Die Richtung vom Mittelpunkt weg: rechts der Laufrichtung ist (-dy, dx).
      final woelbung = m[7] == '1' ? dy : -dy;
      return woelbung > 0 ? 'rechts' : 'links';
    }

    test('verzögerte Kontakte: der Bogen hängt nur von der Art der Verzögerung ab', () {
      // Jede Betätigung bewegt die Klinge von links nach rechts. Anzugverzögert
      // wölbt sich der Bogen nach links wie "(", abfallverzögert nach rechts
      // wie ")", beim Schließer und beim Öffner gleich.
      expect(bogenSeite('schliesser_anzug'), 'links');
      expect(bogenSeite('oeffner_anzug'), 'links');
      expect(bogenSeite('schliesser_abfall'), 'rechts');
      expect(bogenSeite('oeffner_abfall'), 'rechts');
    });

    const alleStellungen = <Map<String, Object?>>[
      {},
      {'geschlossen': true},
      {'geschlossen': false},
    ];

    _Knoten klingeVon(_Knoten g) => g.alle.firstWhere(
      (k) => k.attribute['class']?.contains('sp-klinge') ?? false,
    );

    // x der Klinge in der Höhe y
    double klingeX(_Knoten klinge, double y) {
      final t =
          (klinge.zahl('y1') - y) / (klinge.zahl('y1') - klinge.zahl('y2'));
      return klinge.zahl('x1') + t * (klinge.zahl('x2') - klinge.zahl('x1'));
    }

    test('der Bogen ist durch eine Doppellinie mit der Klinge verbunden', () {
      for (final typ in ['schliesser_anzug', 'oeffner_abfall']) {
        for (final zustand in alleStellungen) {
          final g = _lies(z.zeichne(bauteil(typ), zustand));
          final klinge = klingeVon(g);
          final doppel = g.alle
              .where((k) => k.name == 'line' && k.attribute['class'] == 'sp-l')
              .where((k) => k.attribute['y1'] == k.attribute['y2'])
              .where((k) => (k.zahl('y1') - 20).abs() == 1.5)
              .toList();
          expect(doppel, hasLength(2), reason: '$typ $zustand');
          for (final l in doppel) {
            expect(
              l.zahl('x2'),
              closeTo(klingeX(klinge, l.zahl('y1')), 0.01),
              reason: '$typ $zustand',
            );
          }
        }
      }
    });

    test('Wirklinien enden auf der Klinge, in Ruhe und betätigt', () {
      for (final typ in [
        'taster_oe',
        'taster_s',
        'grenztaster_oe',
        'naeherung_s',
      ]) {
        for (final zustand in alleStellungen) {
          final g = _lies(z.zeichne(bauteil(typ), zustand));
          final link = g.alle.firstWhere(
            (k) => k.name == 'line' && k.attribute['class'] == 'sp-wirk',
          );
          expect(
            link.zahl('x1'),
            closeTo(klingeX(klingeVon(g), link.zahl('y1')), 0.01),
            reason: '$typ $zustand',
          );
        }
      }
    });

    test(
      'die Klinge sitzt am unteren Anschluss, der Schließer schließt senkrecht',
      () {
        for (final typ in ['schliesser', 'oeffner']) {
          expect(
            klingeVon(_lies(z.zeichne(bauteil(typ)))).zahl('y1'),
            29,
            reason: typ,
          );
        }
        final k = klingeVon(
          _lies(z.zeichne(bauteil('schliesser'), {'geschlossen': true})),
        );
        expect(k.attribute['x1'], k.attribute['x2']);
      },
    );

    test(
      'Spulen: anzugverzögert mit Kreuz, abfallverzögert mit gefülltem Kasten',
      () {
        int linien(String typ) =>
            _lies(z.zeichne(bauteil(typ))).alle
                .where((k) => k.name == 'line')
                .length;
        int rechtecke(String typ, String klasse) =>
            _lies(z.zeichne(bauteil(typ))).alle
                .where(
                  (k) =>
                      k.name == 'rect' &&
                      k.attribute['class']!.contains(klasse),
                )
                .length;
        expect(linien('spule_anzug'), linien('spule') + 2);
        expect(linien('spule_abfall'), linien('spule'));
        expect(rechtecke('spule', 'sp-voll'), 0);
        expect(rechtecke('spule_anzug', 'sp-voll'), 0);
        expect(rechtecke('spule_abfall', 'sp-voll'), 1);
      },
    );

    test('Zustandsklassen stehen an der Gruppe', () {
      String klassen(String typ, Map<String, Object?> zustand) =>
          _lies(z.zeichne(bauteil(typ), zustand)).attribute['class']!;
      expect(klassen('spule', {'erregt': true}), contains('sp-erregt'));
      expect(klassen('leuchte', {'leuchtet': true}), contains('sp-leuchtet'));
      expect(klassen('ls1', {'ausgeloest': true}), contains('sp-ausgeloest'));
      expect(
        klassen('motor3', {
          'motor': {'laeuft': true},
        }),
        contains('sp-laeuft'),
      );
      expect(klassen('spule', {}), isNot(contains('sp-erregt')));
    });

    test('Motoren tragen ihre Klemmenbezeichnungen fest', () {
      List<String> beschriftung(String typ) =>
          _lies(z.zeichne(bauteil(typ))).alle
              .where((k) => k.name == 'text')
              .map((k) => k.text.toString())
              .toList();
      expect(
        beschriftung('motor3'),
        containsAll(['M', '3~', 'U1', 'V1', 'W1']),
      );
      expect(
        beschriftung('motor6'),
        containsAll(['U1', 'V1', 'W1', 'W2', 'U2', 'V2']),
      );
    });

    test('die Schiene trägt den Namen des Leiters links', () {
      final g = _lies(z.zeichne(bauteil('schiene')));
      final t = g.alle.firstWhere((k) => k.name == 'text');
      expect(t.text.toString(), 'L1');
      expect(t.attribute['text-anchor'], 'end');
      final linie = g.alle.firstWhere((k) => k.name == 'line');
      expect(linie.zahl('x2') - linie.zahl('x1'), 120);
    });
  });

  group('LOGO!', () {
    int zaehle(String text, String klasse) =>
        RegExp('class="[^"]*$klasse[ "]').allMatches(text).length;
    Map<String, Object?> stand(bool versorgt) => {
      'innenleben': {
        'versorgt': versorgt,
        'ein': [1, 0, 1, 0, 0, 0, 0, 0],
        'aus': [1, 0, 0, 0],
      },
    };

    test('trägt Klemmenbezeichnungen und Namen', () {
      final svg = z.zeichne(bauteil('logo'));
      for (final t in ['L1', 'N', 'I1', 'I8', 'Q1', 'Q4', 'LOGO! 230RCE']) {
        expect(svg, contains('>$t</text>'));
      }
    });

    test('im Plan ohne Marken', () {
      expect(zaehle(z.zeichne(bauteil('logo')), 'sp-logo-marke'), 0);
    });

    /// Die Höhe des freien Endes jedes Kontakts an den Ausgängen Q1 bis Q4:
    /// Er liegt mit der Leitung auf gleicher Höhe, wenn er geschlossen ist.
    List<num> kontakte(String svg) => [
      for (final k in _lies(svg).alle)
        if (k.name == 'line' && k.zahl('y1') == 117) k.zahl('y2'),
    ];

    test('im Plan sind die vier Ausgänge offene Schließer', () {
      expect(kontakte(z.zeichne(bauteil('logo'))), [110, 110, 110, 110]);
    });

    test('versorgt: Marken an den Eingängen, Kontakte an den Ausgängen', () {
      final svg = z.zeichne(bauteil('logo'), stand(true));
      expect(zaehle(svg, 'sp-logo-marke'), 8);
      // I1 und I3 mit Marke, Bezeichnung und Anschlussleitung, dazu „Q1“.
      expect(zaehle(svg, 'sp-logo-ein'), 7);
      expect(zaehle(svg, 'sp-logo-an'), 4);
      expect(kontakte(svg), [117, 110, 110, 110]);
    });

    test('ohne Versorgung dunkel, ohne Marken und mit dem Grund', () {
      final svg = z.zeichne(bauteil('logo'), stand(false));
      expect(zaehle(svg, 'sp-logo-marke'), 0);
      expect(zaehle(svg, 'sp-logo-ein'), 0);
      expect(zaehle(svg, 'sp-logo-dunkel'), 1);
      expect(svg, contains('>Keine Versorgung:</text>'));
      expect(svg, contains('>L1 und N anschließen.</text>'));
      expect(kontakte(svg), [110, 110, 110, 110]);
    });

    test('die Papierfassung zeigt offene Kontakte und die Tasten', () {
      final svg = z.zeichne(bauteil('logo'));
      expect(svg, contains('>ESC</text>'));
      expect(svg, contains('>OK</text>'));
    });
  });
}
