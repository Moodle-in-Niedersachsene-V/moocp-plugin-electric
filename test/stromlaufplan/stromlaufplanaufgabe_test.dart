// Die Dart-Modelle der Stromlaufplanaufgabe: Lesen und Schreiben ohne Verlust
// (auch unbekannter Felder), Vorgabewerte, Meldungen mit Stellenangabe und
// Unveränderlichkeit des Plans.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart'
    show LogikFormatFehler;
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

const _beispiele = ['selbsthaltung', 'wendeschuetz', 'stern-dreieck'];

String _lies(String beispiel, String datei) =>
    File('test/stromlaufplan/beispiele/$beispiel/$datei').readAsStringSync();

Object? _json(String text) => jsonDecode(text);

/// Eine Kopie von [wert], die der Test verändern darf.
Map<String, Object?> _kopie(Object? wert) =>
    (jsonDecode(jsonEncode(wert)) as Map).cast();

void main() {
  group('Aufgabe', () {
    for (final beispiel in _beispiele) {
      test('$beispiel: lesen und schreiben ergibt dieselbe Aufgabe', () {
        final text = _lies(beispiel, 'aufgabe.json');
        final aufgabe = Stromlaufplanaufgabe.ausJsonText(text);
        expect(aufgabe.alsJson(), _json(text));
        expect(aufgabe.betriebsmittel, isNotEmpty);
        expect(aufgabe.anforderungen, isNotEmpty);
        expect(aufgabe.musterloesung, isNotNull);
      });
    }

    test('die Felder der Beispielaufgabe selbsthaltung', () {
      final aufgabe = Stromlaufplanaufgabe.ausJsonText(
        _lies('selbsthaltung', 'aufgabe.json'),
      );
      expect(aufgabe.titel, isNotEmpty);
      final q1 = aufgabe.betriebsmittel.singleWhere(
        (b) => b.kennzeichen == 'Q1',
      );
      expect(q1.art, 'schuetz');
      final form = aufgabe.anforderungen.where((a) => a.art == 'form');
      expect(form, isNotEmpty);
      expect(form.first.regel, isNotNull);
      expect(form.first.ausdruck, isNull);
      final verhalten = aufgabe.anforderungen.firstWhere(
        (a) => a.art == 'immer',
      );
      expect(verhalten.ausdruck, isNotNull);
      expect(verhalten.kategorie, isNotNull);
    });

    test('unbekannte Felder gehen auf jeder Ebene mit', () {
      final roh = _kopie(_json(_lies('selbsthaltung', 'aufgabe.json')));
      roh['entwurf'] = true;
      roh['neu'] = {
        'a': [1, 2],
      };
      (roh['betriebsmittel'] as List).first['bemerkung'] = 'x';
      (roh['anforderungen'] as List).first['gewicht'] = 3;
      (roh['beschriftung'] as Map)['farbe'] = 'blau';
      (roh['anzeige'] as Map)['hilfe'] = true;
      (roh['musterloesung'] as Map)['name'] = 'M';
      ((roh['musterloesung'] as Map)['bauteile'] as List).first['inneres'] = {
        'zustand': [1],
      };
      ((roh['musterloesung'] as Map)['leitungen'] as List).first['farbe'] = 'r';
      roh['gegenproben'] = [
        {
          'name': 'G',
          'schaltung': {'bauteile': [], 'leitungen': []},
          'punkte': 3,
          'notiz': 'n',
        },
      ];

      final aufgabe = Stromlaufplanaufgabe.ausJson(JsonObjekt.von(roh, 'A'));
      expect(aufgabe.weitere['entwurf'], true);
      expect(aufgabe.alsJson(), roh);
      // Auch über Text hin und zurück.
      expect(
        Stromlaufplanaufgabe.ausJsonText(jsonEncode(aufgabe.alsJson()))
            .alsJson(),
        roh,
      );
    });

    test('fehlende Angaben haben Vorgabewerte, die beim Schreiben stehen', () {
      final aufgabe = Stromlaufplanaufgabe.ausJsonText(
        '{"betriebsmittel": [{"kennzeichen": "S1", "art": "taster"}]}',
      );
      expect(aufgabe.beschriftung.kennzeichen, 'freitext');
      expect(aufgabe.beschriftung.anschluesse, 'freitext');
      expect(aufgabe.beschriftung.strompfade, 'automatisch');
      expect(aufgabe.vorgabeGesperrt, isFalse);
      expect(aufgabe.anforderungen, isEmpty);
      expect(aufgabe.gegenproben, isEmpty);
      expect(aufgabe.ausgangsstellung, isNull);
      // Keine Anzeigeschalter entschieden: kein Schalter wird erfunden.
      expect(aufgabe.anzeige.feedback, isNull);
      expect(aufgabe.alsJson()['anzeige'], isEmpty);
      expect(aufgabe.alsJson()['beschriftung'], {
        'kennzeichen': 'freitext',
        'anschluesse': 'freitext',
        'strompfade': 'automatisch',
      });
    });

    test('der Name einer Anforderung ist ihr Text, sonst ihre Kennung', () {
      final a = PlanAnforderung.ausJson(
        JsonObjekt.von({'id': 'x', 'art': 'immer', 'text': 'Text'}, 'a'),
      );
      expect(a.name, 'Text');
      expect(const PlanAnforderung(id: 'x', art: 'immer').name, 'x');
      expect(const PlanAnforderung(id: 'x', art: 'immer', text: '').name, 'x');
    });

    group('Fehler nennen die Stelle', () {
      void erwarteFehler(String text, String enthaelt) {
        expect(
          () => Stromlaufplanaufgabe.ausJsonText(text),
          throwsA(
            isA<FormatFehler>().having(
              (e) => e.meldung,
              'meldung',
              contains(enthaelt),
            ),
          ),
        );
      }

      test('kein JSON', () => erwarteFehler('{', 'Kein gültiges JSON'));
      test(
        'keine Aufgabe',
        () => erwarteFehler('[]', 'Aufgabe muss ein Objekt'),
      );
      test(
        'Betriebsmittel fehlen',
        () => erwarteFehler('{}', 'betriebsmittel fehlt'),
      );
      test(
        'Kennzeichen fehlt',
        () => erwarteFehler(
          '{"betriebsmittel": [{"art": "taster"}]}',
          'betriebsmittel[0].kennzeichen fehlt',
        ),
      );
      test(
        'Punkte keine Zahl',
        () => erwarteFehler(
          '{"betriebsmittel": [], "anforderungen": [{"id": "a", "art": "immer", "punkte": "x"}]}',
          'anforderungen[0].punkte muss eine ganze Zahl sein',
        ),
      );
      test(
        'Plan ohne Leitungen',
        () => erwarteFehler(
          '{"betriebsmittel": [], "musterloesung": {"bauteile": []}}',
          'musterloesung.leitungen fehlt',
        ),
      );
      test(
        'Gegenprobe ohne Plan',
        () => erwarteFehler(
          '{"betriebsmittel": [], "gegenproben": [{"name": "g"}]}',
          'gegenproben[].schaltung fehlt',
        ),
      );
    });
  });

  group('Plan', () {
    for (final beispiel in _beispiele) {
      for (final datei in Directory(
        'test/stromlaufplan/beispiele/$beispiel/loesungen',
      ).listSync().whereType<File>().map((f) => f.uri.pathSegments.last)) {
        test('$beispiel/$datei: lesen und schreiben ergibt denselben Plan', () {
          final text = _lies(beispiel, 'loesungen/$datei');
          expect(Stromlaufplan.ausJsonText(text).alsJson(), _json(text));
        });
      }
    }

    test('unbekannte Felder des Plans und seiner Einträge bleiben', () {
      final roh = {
        'bauteile': [
          {
            'id': 'B1',
            'typ': 'taster',
            'lage': {
              'bmk': [-30, 0],
            },
            'zukunft': [
              {'x': 1},
            ],
          },
        ],
        'leitungen': [
          {
            'id': 'V1',
            'punkte': [
              [0, 0],
              [0, 10],
            ],
          },
        ],
        'strompfade': [
          {'x': 120, 'nr': '1'},
        ],
        'ansicht': {'zoom': 2},
      };
      final plan = Stromlaufplan.ausJson(JsonObjekt.von(roh, 'Plan'));
      expect(plan.weitere, {
        'ansicht': {'zoom': 2},
      });
      expect(plan.alsJson(), roh);
    });

    test('ohne Strompfade schreibt er keine', () {
      final plan = Stromlaufplan.ausJsonText('{"bauteile":[],"leitungen":[]}');
      expect(plan.strompfade, isNull);
      expect(plan.alsJson().containsKey('strompfade'), isFalse);
      expect(Stromlaufplan.leer.alsJson(), {'bauteile': [], 'leitungen': []});
    });

    test('ist unveränderlich, die Ausgabe eine Kopie', () {
      final plan = Stromlaufplan.ausJsonText(
        _lies('selbsthaltung', 'loesungen/muster.json'),
      );
      expect(() => plan.bauteile.add({}), throwsUnsupportedError);
      expect(() => plan.bauteile.first['id'] = 'x', throwsUnsupportedError);
      expect(
        () =>
            (plan.bauteile.firstWhere(
                      (b) => b['anschluesse'] != null,
                    )['anschluesse']
                    as Map)['x'] =
                'y',
        throwsUnsupportedError,
      );
      final json = plan.alsJson();
      (json['bauteile'] as List).clear();
      expect(plan.bauteile, isNotEmpty);
    });

    test('eine Änderung der Eingabe nach dem Lesen ändert ihn nicht', () {
      final roh = _kopie(
        _json(_lies('selbsthaltung', 'loesungen/muster.json')),
      );
      final plan = Stromlaufplan.ausJson(JsonObjekt.von(roh, 'Plan'));
      final vorher = jsonEncode(plan.alsJson());
      (roh['bauteile'] as List).first['id'] = 'geaendert';
      expect(jsonEncode(plan.alsJson()), vorher);
    });

    test('Fehler nennen die Stelle', () {
      expect(
        () => Stromlaufplan.ausJsonText('{"bauteile": [1], "leitungen": []}'),
        throwsA(
          isA<FormatFehler>().having(
            (e) => e.meldung,
            'meldung',
            contains('bauteile[0] muss ein Objekt sein'),
          ),
        ),
      );
    });
  });

  group('FormatFehler der Logikaufgabe', () {
    test('LogikFormatFehler ist derselbe Typ wie FormatFehler', () {
      expect(() => Logikaufgabe.ausJsonText('{'), throwsA(isA<FormatFehler>()));
      expect(
        () => Stromlaufplanaufgabe.ausJsonText('{'),
        throwsA(isA<LogikFormatFehler>()),
      );
    });
  });
}
