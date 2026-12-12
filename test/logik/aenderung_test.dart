// Die Einordnung einer Änderung gegen den Ausgangsstand: reines Dart, feste
// Beispiele aus test/logik/beispiele/.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/domain/aenderung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:test/test.dart';

Map<String, Object?> _json() => (jsonDecode(
  File('test/logik/beispiele/muehle-band/aufgabe.json').readAsStringSync(),
) as Map).cast<String, Object?>();

Logikaufgabe _aufgabe(Map<String, Object?> j) =>
    Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

List<Map<String, Object?>> _liste(Map<String, Object?> j, String name) =>
    (j[name] as List).cast<Map<String, Object?>>();

Aenderung _ordne(void Function(Map<String, Object?> j) aenderung) {
  final neu = _json();
  aenderung(neu);
  return ordneAenderungEin(_aufgabe(_json()), _aufgabe(neu));
}

void main() {
  test('unverändert ist nur Form', () {
    expect(_ordne((_) {}), isA<NurForm>());
  });

  test('nur Titel, Aufgabentext, Texte und Anzeige sind nur Form', () {
    final a = _ordne((j) {
      j['titel'] = 'Anderer Titel';
      j['aufgabentext'] = 'Neuer Text.';
      _liste(j, 'eingaenge').first['text'] = 'Anders';
      _liste(j, 'ausgaenge').first['text'] = 'Auch anders';
      (j['anzeige'] as Map)['export'] = true;
    });
    expect(a, isA<NurForm>());
    expect(a.anforderungenGeaendert, isFalse);
  });

  test('nur Positionen der Bausteine sind nur Form', () {
    final a = _ordne((j) {
      for (final seite in ['musterloesung', 'ausgangsstellung']) {
        for (final b in _liste(j[seite]! as Map<String, Object?>, 'bloecke')) {
          b['x'] = 999;
          b['y'] = 1;
        }
      }
    });
    expect(a, isA<NurForm>());
  });

  test('die Reihenfolge der Bausteine ändert nichts', () {
    final a = _ordne((j) {
      final m = j['musterloesung']! as Map<String, Object?>;
      m['bloecke'] = (m['bloecke'] as List).reversed.toList();
    });
    expect(a, isA<NurForm>());
  });

  test('eine anders gebaute Musterlösung ist Schaltung', () {
    final a = _ordne((j) {
      final b = _liste(j['musterloesung']! as Map<String, Object?>, 'bloecke');
      b.firstWhere((x) => x['typ'] == 'AND' || x['typ'] == 'OR')['typ'] = 'XOR';
    });
    expect(a, isA<SchaltungGeaendert>());
    expect(a.anforderungenGeaendert, isFalse);
  });

  test('eine geänderte Ausgangsstellung ist Schaltung', () {
    final a = _ordne((j) {
      final s = j['ausgangsstellung']! as Map<String, Object?>;
      (s['bloecke'] as List).add({'id': 'X1', 'typ': 'NOT', 'ein': <String>[]});
    });
    expect(a, isA<SchaltungGeaendert>());
  });

  test('ein geänderter Anlaufschutz ist Schaltung', () {
    final a = _ordne(
      (j) => _liste(j, 'ausgaenge').first['anlaufschutz'] = false,
    );
    expect(a, isA<SchaltungGeaendert>());
  });

  test('eine geänderte Anforderung ist mindestens Schaltung', () {
    final a = _ordne((j) => _liste(j, 'anforderungen').first['punkte'] = 5);
    expect(a, isA<SchaltungGeaendert>());
    expect(a.anforderungenGeaendert, isTrue);
    expect(a.gegenprobenGeaendert, isFalse);
  });

  test('eine geänderte Gegenprobe ist mindestens Schaltung', () {
    final a = _ordne((j) {
      j['gegenproben'] = [
        {
          'name': 'leer',
          'schaltung': {'bloecke': <Object?>[]},
        },
      ];
    });
    expect(a, isA<SchaltungGeaendert>());
    expect(a.gegenprobenGeaendert, isTrue);
    expect(a.anforderungenGeaendert, isFalse);
  });

  test(
    'ein umbenannter Eingang nennt die Anforderungen, die ihn ansprechen',
    () {
      final a = _ordne((j) => _liste(j, 'eingaenge')[2]['name'] = 'Halt');
      expect(a, isA<EinUndAusgaengeGeaendert>());
      final ids = (a as EinUndAusgaengeGeaendert).betroffeneAnforderungen
          .map((x) => x.id)
          .toList();
      // S3 steht in betrifft oder im Ausdruck.
      expect(ids, contains('aus'));
      expect(ids, contains('muehle_ein'));
      expect(ids, contains('muehle_haelt'));
      expect(ids, isNot(contains('notaus')));
      expect(ids, isNot(contains('muehle_laeuft')));
    },
  );

  test('ein entfernter Ausgang nennt seine Anforderungen', () {
    final a = _ordne((j) => (j['ausgaenge'] as List).removeLast());
    expect(a, isA<EinUndAusgaengeGeaendert>());
    final ids = (a as EinUndAusgaengeGeaendert).betroffeneAnforderungen
        .map((x) => x.id)
        .toList();
    expect(ids, contains('band_laeuft'));
    expect(ids, contains('band_ein'));
    expect(ids, isNot(contains('muehle_laeuft')));
  });

  test('ein geändertes Schaltverhalten ist Ein- und Ausgänge', () {
    final a = _ordne((j) => _liste(j, 'eingaenge')[0]['art'] = 'schalter');
    expect(a, isA<EinUndAusgaengeGeaendert>());
  });

  test(
    'ein neuer Eingang ist Ein- und Ausgänge ohne betroffene Anforderung',
    () {
      final a = _ordne((j) {
        (j['eingaenge'] as List).add({
          'id': 'I9',
          'name': 'S9',
          'art': 'schalter',
        });
      });
      expect(a, isA<EinUndAusgaengeGeaendert>());
      expect((a as EinUndAusgaengeGeaendert).betroffeneAnforderungen, isEmpty);
    },
  );

  test(
    'ein Name, der sich im Ausdruck nicht sicher finden lässt, betrifft alle',
    () {
      final alt = _json();
      _liste(alt, 'eingaenge')[0]['name'] = 'Taster Mühle';
      final neu = _json();
      _liste(neu, 'eingaenge')[0]['name'] = 'Taster Mühle ein';
      final a = ordneAenderungEin(_aufgabe(alt), _aufgabe(neu));
      expect(a, isA<EinUndAusgaengeGeaendert>());
      expect(
        (a as EinUndAusgaengeGeaendert).betroffeneAnforderungen,
        hasLength(_aufgabe(alt).anforderungen.length),
      );
    },
  );

  test('Ein- und Ausgänge gehen vor Anforderungen', () {
    final a = _ordne((j) {
      _liste(j, 'eingaenge')[0]['name'] = 'T1';
      _liste(j, 'anforderungen').first['punkte'] = 5;
    });
    expect(a, isA<EinUndAusgaengeGeaendert>());
    expect(a.anforderungenGeaendert, isTrue);
  });
}
