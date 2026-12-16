// Probelösungen (Ticket 03 von „Bewertung prüfen“): Das Plugin wählt aus der
// Musterlösung höchstens fünf Schaltungen, an denen die Lehrkraft sieht, wie
// das Bewertungsschema eine unfertige Lösung bewertet.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/probeloesung.dart';
import 'package:test/test.dart';

import '../support/kern_zugriff.dart';
import '../support/steinmuehle.dart';

Logikaufgabe _aufgabe(Map<String, Object?> j) =>
    Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

Map<String, Object?> _muehleBand() => jsonDecode(
  File('test/logik/beispiele/muehle-band/aufgabe.json').readAsStringSync(),
) as Map<String, Object?>;

/// Die Musterlösung mit Positionen (Spalte je Baustein), wie der Editor sie
/// schreibt.
Map<String, Object?> _mitPositionen(Map<String, Object?> aufgabe) {
  final kopie = jsonDecode(jsonEncode(aufgabe)) as Map<String, Object?>;
  final bloecke = (kopie['musterloesung']! as Map)['bloecke']! as List;
  for (final (i, b) in bloecke.indexed) {
    (b as Map<String, Object?>)['x'] = 100 + 40 * i;
    b['y'] = 20 + 10 * i;
  }
  return kopie;
}

/// Q2 (Rückführung) speist das UND vor Q1; ohne Q2 bleibt von der Mühle
/// nichts übrig. Q1 = S1 und Q2.
Map<String, Object?> _rueckfuehrung() => {
  'titel': 'Rückführung',
  'aufgabentext': 'Q2 läuft nach S2 bis S3; Q1 folgt S1, solange Q2 läuft.',
  'eingaenge': [
    {'id': 'I1', 'name': 'S1', 'art': 'taster_schliesser', 'text': 'Q1 Ein'},
    {'id': 'I2', 'name': 'S2', 'art': 'taster_schliesser', 'text': 'Q2 Ein'},
    {'id': 'I3', 'name': 'S3', 'art': 'taster_oeffner', 'text': 'Q2 Aus'},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'Q1', 'text': 'Band'},
    {'id': 'Q2', 'name': 'Q2', 'text': 'Mühle'},
  ],
  'anforderungen': [
    {
      'id': 'q1_laeuft',
      'art': 'erreichbar',
      'ausdruck': 'Q1',
      'punkte': 0,
      'text': 'Q1 läuft einmal.',
    },
    {
      'id': 'q1_aus',
      'art': 'immer',
      'ausdruck': 'nicht S1 -> nicht Q1',
      'punkte': 2,
      'setzt_voraus': ['q1_laeuft'],
      'text': 'Ohne S1 steht Q1.',
    },
    {
      'id': 'q2_aus',
      'art': 'immer',
      'ausdruck': 'S3 -> nicht Q2',
      'punkte': 1,
      'text': 'S3 schaltet Q2 aus.',
    },
  ],
  'musterloesung': {
    'bloecke': [
      {
        'id': 'B1',
        'typ': 'NOT',
        'ein': ['I3'],
      },
      {
        'id': 'B2',
        'typ': 'RS',
        'ein': ['I2', 'B1'],
      },
      {
        'id': 'Q2',
        'typ': 'Q',
        'ein': ['B2'],
      },
      {
        'id': 'B3',
        'typ': 'AND',
        'ein': ['I1', 'Q2'],
      },
      {
        'id': 'Q1',
        'typ': 'Q',
        'ein': ['B3'],
      },
    ],
  },
};

void main() {
  late JsPruefkern pruefkern;
  late KernZugriff kern;

  setUpAll(() async {
    pruefkern = await JsPruefkern.laden();
    kern = await KernZugriff.laden();
  });
  tearDownAll(() {
    pruefkern.freigeben();
    kern.freigeben();
  });

  List<Probeloesung> proben(Map<String, Object?> aufgabe) =>
      pruefkern.probeloesungen(_aufgabe(aufgabe));

  group('Steinmühle', () {
    late List<Probeloesung> auswahl;
    setUpAll(() => auswahl = proben(steinmuehleAufgabe));

    test('die Auswahl enthält die Teillösung ohne angeschlossene Mühle', () {
      final teile = auswahl.where((p) => p.art == Probeart.teilloesung);
      // Das Flipflop der Mühle bleibt stehen, weil das Band es nutzt; nur Q2
      // ist nicht angeschlossen.
      expect(teile.map((p) => p.beschreibung), [
        'Q2 Mühle ist nicht angeschlossen',
      ]);
      expect(teile.single.regel, 1);
      expect(teile.single.punkte, 2);
      expect(teile.single.hoechstpunkte, 8);
      expect(teile.single.angerechnet, ['band_aus', 'anlauf_band']);
    });

    test('höchstens fünf, ohne Doppelungen im Bewertungsbild, nie voll', () {
      expect(auswahl.length, inInclusiveRange(1, 5));
      final bilder = {for (final p in auswahl) p.angerechnet.join('|')};
      expect(bilder.length, auswahl.length);
      for (final p in auswahl) {
        expect(p.punkte, lessThan(p.hoechstpunkte), reason: p.beschreibung);
      }
      expect([for (final p in auswahl) p.regel], [1, 2, 3, 4, 5]);
    });

    test('die Auswahl ist deterministisch', () {
      String text(List<Probeloesung> l) => [
        for (final p in l)
          '${p.regel} ${p.beschreibung} ${p.punkte} ${jsonEncode(p.schaltung.alsJson())}',
      ].join('\n');
      expect(text(proben(steinmuehleAufgabe)), text(auswahl));
    });

    test('Punkte und Bewertungsbild stimmen mit der Bewertung überein', () {
      final aufgabe = _aufgabe(steinmuehleAufgabe);
      for (final p in auswahl) {
        final b = pruefkern.bewerte(aufgabe, [p.schaltung]).single;
        expect(b.punkte, p.punkte, reason: p.beschreibung);
        expect(
          [
            for (final r in b.ergebnisse)
              if (r.punkte > 0 && r.erreicht > 0) r.id,
          ],
          p.angerechnet,
          reason: p.beschreibung,
        );
      }
    });

    test(
      'jeder Einzelfehler hat im Bericht eine Korrektur, die Punkte bleiben',
      () {
        final aufgabe = _aufgabe(steinmuehleAufgabe);
        for (final p in auswahl.where((p) => p.art == Probeart.einzelfehler)) {
          final b = pruefkern.bewerte(aufgabe, [p.schaltung]).single;
          expect(b.korrektur, isNotNull, reason: p.beschreibung);
          expect(b.punkte, p.punkte, reason: p.beschreibung);
        }
      },
    );

    test('Einzelfehler sind in der Sprache der Rückmeldung beschrieben', () {
      final fehler = auswahl.where((p) => p.art == Probeart.einzelfehler);
      expect(fehler, isNotEmpty);
      for (final p in fehler) {
        expect(p.beschreibung, isNot(contains('vermutlich')));
        expect(p.beschreibung, endsWith('.'));
      }
    });

    test('Einzelfehler unterscheiden sich von der Musterlösung in einem '
        'Baustein', () {
      final muster = steinmuehleAufgabe['musterloesung']! as Map;
      final alt = {
        for (final b in muster['bloecke']! as List)
          (b as Map)['id']: jsonEncode(b),
      };
      for (final p in auswahl.where((p) => p.art == Probeart.einzelfehler)) {
        final geaendert = [
          for (final b in p.schaltung.bloecke)
            if (alt[b.id] != jsonEncode(b.alsJson())) b.id,
        ];
        expect(geaendert, hasLength(1), reason: p.beschreibung);
        expect(p.schaltung.bloecke, hasLength(alt.length));
      }
    });
  });

  group('Positionen und entfernte Bausteine', () {
    test('Probelösungen übernehmen die Positionen der Musterlösung', () {
      final aufgabe = _mitPositionen(steinmuehleAufgabe);
      final muster = {
        for (final b in (aufgabe['musterloesung']! as Map)['bloecke']! as List)
          (b as Map)['id']: (b['x'], b['y']),
      };
      final auswahl = proben(aufgabe);
      expect(auswahl, isNotEmpty);
      for (final p in auswahl) {
        for (final b in p.schaltung.bloecke) {
          expect((b.x, b.y), muster[b.id], reason: '${p.beschreibung} ${b.id}');
        }
      }
      final teil = auswahl.firstWhere((p) => p.art == Probeart.teilloesung);
      expect(teil.schaltung.bloecke.map((b) => b.id), isNot(contains('Q2')));
    });

    test('Teillösung: Ausgang und nur zu ihm führende Bausteine fallen weg, '
        'Pins darauf werden unbeschaltet', () {
      final auswahl = proben(_rueckfuehrung());
      final teil = auswahl.firstWhere((p) => p.art == Probeart.teilloesung);
      expect(teil.beschreibung, 'Q2 Mühle fehlt, nur der Rest ist gebaut');
      // B1 und B2 führen nur zu Q2 (über die Rückführung auch zu Q1, aber nur
      // durch Q2 hindurch); B3 bleibt mit offenem zweiten Pin.
      expect(teil.schaltung.bloecke.map((b) => b.id), ['B3', 'Q1']);
      expect(teil.schaltung.bloecke.first.ein, ['I1', null]);
      expect(teil.punkte, 3);
      expect(teil.angerechnet, ['q1_aus', 'q2_aus']);
    });

    test('ohne Musterlösung gibt es keine Probelösungen', () {
      final aufgabe = Map<String, Object?>.of(_rueckfuehrung())
        ..remove('musterloesung');
      expect(proben(aufgabe), isEmpty);
    });
  });

  group('Steuerung beider Aufgaben', () {
    test('muehle-band: die weitestgehende Teillösung und die Regeln', () {
      final auswahl = proben(_muehleBand());
      expect(auswahl.length, inInclusiveRange(2, 5));
      final teil = auswahl.firstWhere((p) => p.art == Probeart.teilloesung);
      expect(teil.regel, 1);
      expect(teil.beschreibung, endsWith('fehlt, nur der Rest ist gebaut'));
      expect(auswahl.map((p) => p.regel), orderedEquals([1, 2, 3, 4, 5]));
      // Beschreibung nennt Nummer, Name und Bedeutung des Ausgangs.
      expect(
        teil.beschreibung,
        'Q2 (M2) Zuführband fehlt, nur der Rest ist '
        'gebaut',
      );
    });

    test('in Stücken gerechnet kommt dasselbe heraus wie in einem Zug', () {
      final aufgabe = steinmuehleAufgabe;
      final ganz = kern.rufe('LogoPruef.probeloesungen', [aufgabe]);
      const stuecke = '''(function (a) {
        const s = LogoPruef.probeSucher(a);
        let n = 0;
        while (!s.weiter(0)) n++;
        return { n, ergebnis: s.ergebnis() };
      })''';
      final gestueckelt = kern.rufe(stuecke, [aufgabe]) as Map;
      expect(gestueckelt['n'], greaterThan(10));
      expect(jsonEncode(gestueckelt['ergebnis']), jsonEncode(ganz));
    });
  });
}
