// Teillösungen der Schema-Prüfung (`elektro_logik_pruefen`): je Ausgang die
// Musterlösung ohne diesen Ausgang, bewertet wie eine Abgabe. An ihren Punkten
// sieht die KI, ob eine unfertige Lösung Punkte für etwas bekommt, das sie gar
// nicht baut.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/teilloesung.dart';
import 'package:test/test.dart';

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

  setUpAll(() async => pruefkern = await JsPruefkern.laden());
  tearDownAll(() => pruefkern.freigeben());

  List<Teilloesung> teile(Map<String, Object?> aufgabe) =>
      pruefkern.teilloesungen(_aufgabe(aufgabe));

  group('Steinmühle', () {
    late List<Teilloesung> alle;
    setUpAll(() => alle = teile(steinmuehleAufgabe));

    test('die Teillösung ohne angeschlossene Mühle', () {
      // Das Flipflop der Mühle bleibt stehen, weil das Band es nutzt; nur Q2
      // ist nicht angeschlossen.
      final ohneMuehle = alle.singleWhere((t) => t.ausgang == 'Q2');
      expect(ohneMuehle.beschreibung, 'Q2 Mühle ist nicht angeschlossen');
      expect(ohneMuehle.punkte, 2);
      expect(ohneMuehle.hoechstpunkte, 8);
      expect(ohneMuehle.angerechnet, ['band_aus', 'anlauf_band']);
    });

    test('Punkte und Bewertungsbild stimmen mit der Bewertung überein', () {
      final aufgabe = _aufgabe(steinmuehleAufgabe);
      expect(alle, isNotEmpty);
      for (final t in alle) {
        final b = pruefkern.bewerte(aufgabe, [t.schaltung]).single;
        expect(b.punkte, t.punkte, reason: t.beschreibung);
        expect(
          [
            for (final r in b.ergebnisse)
              if (r.punkte > 0 && r.erreicht > 0) r.id,
          ],
          t.angerechnet,
          reason: t.beschreibung,
        );
      }
    });

    test('das Ergebnis ist deterministisch', () {
      String text(List<Teilloesung> l) => [
        for (final t in l)
          '${t.ausgang} ${t.beschreibung} ${t.punkte} ${jsonEncode(t.schaltung.alsJson())}',
      ].join('\n');
      expect(text(teile(steinmuehleAufgabe)), text(alle));
    });
  });

  group('Positionen und entfernte Bausteine', () {
    test('Teillösungen übernehmen die Positionen der Musterlösung', () {
      final aufgabe = _mitPositionen(steinmuehleAufgabe);
      final muster = {
        for (final b in (aufgabe['musterloesung']! as Map)['bloecke']! as List)
          (b as Map)['id']: (b['x'], b['y']),
      };
      final alle = teile(aufgabe);
      expect(alle, isNotEmpty);
      for (final t in alle) {
        for (final b in t.schaltung.bloecke) {
          expect((b.x, b.y), muster[b.id], reason: '${t.beschreibung} ${b.id}');
        }
      }
      final ohneMuehle = alle.singleWhere((t) => t.ausgang == 'Q2');
      expect(
        ohneMuehle.schaltung.bloecke.map((b) => b.id),
        isNot(contains('Q2')),
      );
    });

    test('Ausgang und nur zu ihm führende Bausteine fallen weg, '
        'Pins darauf werden unbeschaltet', () {
      final teil = teile(_rueckfuehrung())
          .singleWhere((t) => t.ausgang == 'Q2');
      expect(teil.beschreibung, 'Q2 Mühle fehlt, nur der Rest ist gebaut');
      // B1 und B2 führen nur zu Q2 (über die Rückführung auch zu Q1, aber nur
      // durch Q2 hindurch); B3 bleibt mit offenem zweiten Pin.
      expect(teil.schaltung.bloecke.map((b) => b.id), ['B3', 'Q1']);
      expect(teil.schaltung.bloecke.first.ein, ['I1', null]);
      expect(teil.punkte, 3);
      expect(teil.angerechnet, ['q1_aus', 'q2_aus']);
    });

    test('ohne Musterlösung gibt es keine Teillösungen', () {
      final aufgabe = Map<String, Object?>.of(_rueckfuehrung())
        ..remove('musterloesung');
      expect(teile(aufgabe), isEmpty);
    });
  });

  test('muehle-band: die Beschreibung nennt Nummer, Name und Bedeutung', () {
    final teil = teile(_muehleBand()).singleWhere((t) => t.ausgang == 'Q2');
    expect(
      teil.beschreibung,
      'Q2 (M2) Zuführband fehlt, nur der Rest ist '
      'gebaut',
    );
  });
}
