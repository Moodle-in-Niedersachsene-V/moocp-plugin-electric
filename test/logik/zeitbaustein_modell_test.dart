// Das Datenmodell der Zeitbausteine und der Anforderung `zeitablauf`: Lesen und
// Schreiben ohne Verlust, Meldungen mit Stellenangabe, Netzliste, Vergleich und
// Einordnung einer Änderung.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/domain/aenderung.dart';
import 'package:elektro/features/logik/domain/aufbau.dart';
import 'package:elektro/features/logik/domain/aufbauvergleich.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/netzliste.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:elektro/features/logik/domain/zeitbaustein.dart';
import 'package:test/test.dart';

const _woche = {
  'nocken': [
    {
      'tage': [1, 2, 3, 4, 5],
      'ein': '08:00',
      'aus': '17:00',
    },
    null,
    null,
  ],
  'impuls': false,
};

const _jahr = {
  'ein': '2026-10-01',
  'aus': '2027-04-01',
  'jaehrlich': true,
  'monatlich': false,
  'impuls': false,
};

const _gueltig = <String, Object>{
  'EAV': {'th': 5000, 'tl': 3000},
  'WOCHE': _woche,
  'JAHR': _jahr,
  'KOMFORT': {'t': 60000, 'tl': 2000, 'tv': 15000, 'tvl': 1000},
  'TAKT': {'th': 100, 'tl': 1000},
  'ZUFALL': {'th': 0, 'tl': 90000},
  'TREPPE': {'t': 90000, 'tv': 0, 'tvl': 0},
};

Schaltung _schaltung(String typ, Object? par, {List<String?> ein = const []}) =>
    Schaltung.ausJsonText(
      jsonEncode({
        'bloecke': [
          {'id': 'B003', 'typ': typ, 'ein': ein, 'par': ?par},
          {
            'id': 'Q1',
            'typ': 'Q',
            'ein': ['B003'],
          },
        ],
      }),
    );

Map<String, Object?> _ablauf() => {
  'id': 'nachlauf',
  'art': 'zeitablauf',
  'beginn': '2026-03-02T07:59:50',
  'ein': ['S2'],
  'ablauf': [
    {
      'bei': 2,
      'ein': ['S1'],
    },
    {'bei': 60, 'uhr': '2026-03-02T21:59:55'},
  ],
  'erwartet': [
    {'von': 2, 'bis': 62.5, 'gilt': 'Q1'},
    {'von': 64, 'bis': 66, 'gilt': 'nicht Q2', 'einmal': true},
  ],
  'punkte': 3,
};

Map<String, Object?> _aufgabe({bool zeit = true}) => {
  'eingaenge': [
    {'id': 'I1', 'name': 'S1', 'art': 'taster_schliesser'},
  ],
  'ausgaenge': [
    {'id': 'Q1'},
  ],
  'anforderungen': [_ablauf()],
  'anzeige': <String, Object?>{},
  if (zeit) 'zeitbausteine': true,
};

Logikaufgabe _lies(Map<String, Object?> j) =>
    Logikaufgabe.ausJsonText(jsonEncode(j));

void main() {
  group('Baustein', () {
    for (final MapEntry(key: typ, value: par) in _gueltig.entries) {
      test('$typ: par ist gültig und übersteht Lesen und Schreiben', () {
        final s = _schaltung(typ, par);
        expect(s.bloecke.first.par, par);
        expect(
          jsonEncode(s.alsJson()),
          jsonEncode(Schaltung.ausJsonText(jsonEncode(s.alsJson())).alsJson()),
        );
        expect(Aufbau.lies(s).fehler, isEmpty);
      });
    }

    test('ungültiges par bleibt erhalten und wird mit Stelle gemeldet, ohne '
        'Text aus der Abgabe', () {
      final faelle = <(String, Object?, String)>[
        ('EAV', null, 'par fehlt.'),
        ('EAV', 'BOESE', 'par muss ein Objekt'),
        ('EAV', {'th': 'BOESE', 'tl': 0}, 'par.th'),
        ('EAV', {'th': 5, 'tl': 0, 'BOESE': 1}, 'par.th'),
        ('EAV', {'th': 0, 'tl': 359950000}, 'par.tl'),
        ('TAKT', {'th': 90, 'tl': 100}, 'par.th'),
        ('TREPPE', {'t': 1000, 'tv': 2000, 'tvl': 0}, 'par.tv darf'),
        ('TREPPE', {'t': 5000, 'tv': 1000, 'tvl': 2000}, 'par.tvl darf'),
        ('KOMFORT', {'t': 1000, 'tl': 1000, 'tv': 0, 'tvl': 0}, 'par.tl muss'),
        (
          'WOCHE',
          {
            'nocken': ['BOESE'],
            'impuls': false,
          },
          'par.nocken',
        ),
        (
          'WOCHE',
          {
            'nocken': [
              null,
              {
                'tage': [8],
                'ein': 'BOESE',
              },
              null,
            ],
            'impuls': false,
          },
          'par.nocken[1].tage',
        ),
        ('JAHR', {..._jahr, 'ein': '2027-02-29'}, 'par.ein'),
        ('JAHR', {..._jahr, 'aus': '2100-01-01'}, 'par.aus'),
        ('JAHR', {..._jahr, 'impuls': 'BOESE'}, 'par.impuls'),
        (
          'JAHR',
          {..._jahr, 'jaehrlich': false, 'monatlich': true},
          'par.monatlich',
        ),
      ];
      for (final (typ, par, stelle) in faelle) {
        final s = _schaltung(typ, par);
        expect(s.bloecke.first.par, par, reason: '$typ $par');
        final fehler = Aufbau.lies(s).fehler.join(' ');
        expect(fehler, contains('B003: '), reason: '$typ $par');
        expect(fehler, contains(stelle), reason: '$typ $par');
        final text = netzliste(s);
        expect(text, contains('Parameter ungültig'));
        expect(text, isNot(contains('BOESE')));
        expect(vergleicheAufbau(s, s), isA<AufbauVerschieden>());
      }
    });

    test('ohne Freigabe der Aufgabe sind die Typen unbekannt', () {
      final s = _schaltung('EAV', _gueltig['EAV']);
      expect(
        netzliste(s, aufgabe: _lies(_aufgabe(zeit: false))),
        contains('B003: unbekannter Bausteintyp.'),
      );
      expect(
        netzliste(s, aufgabe: _lies(_aufgabe())),
        isNot(contains('unbekannt')),
      );
    });

    test('Netzliste nennt Eingänge und Parameter', () {
      expect(
        netzliste(_schaltung('EAV', _gueltig['EAV'], ein: ['I1'])),
        contains('B003 = EAV(Trg: I1; TH 5 s, TL 3 s)'),
      );
      expect(
        netzliste(_schaltung('WOCHE', _woche)),
        contains('B003 = WOCHE(Nocken 1 Mo–Fr 08:00–17:00)'),
      );
      expect(
        netzliste(_schaltung('JAHR', _jahr)),
        contains('B003 = JAHR(Ein 01.10.2026, Aus 01.04.2027, jährlich)'),
      );
    });

    test('der Vergleich nennt die anderen Parameter', () {
      final a = _schaltung('EAV', {'th': 3000, 'tl': 0}, ein: ['I1']);
      final b = _schaltung('EAV', {'th': 5000, 'tl': 0}, ein: ['I1']);
      expect(vergleicheAufbau(a, a), isA<AufbauGleich>());
      final v = vergleicheAufbau(a, b) as AufbauVerschieden;
      expect(v.parameter, ['B003: TH 3 s statt 5 s.']);
      expect(v.unterschiede, v.parameter);
    });

    test('Zeiten in der größten glatten Einheit', () {
      expect([0, 990, 1500, 90000, 5400000, 7200000].map(zeitText), [
        '0 s',
        '990 ms',
        '1,5 s',
        '90 s',
        '90 min',
        '2 h',
      ]);
    });
  });

  group('zeitablauf', () {
    test('Lesen und Schreiben ohne Verlust', () {
      final j = _aufgabe();
      expect(_lies(j).alsJson(), j);
    });

    test('Formfehler nennen die Stelle', () {
      void erwarte(void Function(Map<String, Object?>) aendere, String stelle) {
        final a = _ablauf();
        aendere(a);
        expect(
          () => _lies({
            ..._aufgabe(),
            'anforderungen': [a],
          }),
          throwsA(
            isA<FormatFehler>().having(
              (f) => f.meldung,
              'meldung',
              contains(stelle),
            ),
          ),
          reason: stelle,
        );
      }

      Map<String, Object?> eintrag(Map<String, Object?> a, String feld) =>
          ((a[feld] as List).first as Map).cast();

      erwarte((a) => a['beginn'] = '2026-02-30T00:00:00', 'beginn muss');
      erwarte((a) => a['ein'] = 'S1', 'anforderungen[0].ein muss eine Liste');
      erwarte((a) => a.remove('erwartet'), 'erwartet fehlt');
      erwarte(
        (a) => a['ablauf'] = [
          {'bei': 0.005},
        ],
        'Anforderung nachlauf: ablauf[0].bei',
      );
      erwarte(
        (a) => a['ablauf'] = [
          {
            'ein': ['S1'],
          },
        ],
        'ablauf[0].bei fehlt',
      );
      erwarte(
        (a) => a['erwartet'] = [
          {...eintrag(a, 'erwartet'), 'bis': 2},
        ],
        'erwartet[0].bis muss größer',
      );
      erwarte(
        (a) => a['erwartet'] = [
          {'von': 0, 'bis': 1},
        ],
        'anforderungen[0].erwartet[0].gilt fehlt',
      );
    });

    test('andere Arten brauchen weiter einen Ausdruck', () {
      expect(
        () => _lies({
          ..._aufgabe(),
          'anforderungen': [
            {'id': 'a', 'art': 'immer'},
          ],
        }),
        throwsA(isA<FormatFehler>()),
      );
    });
  });

  group('Aufgabe', () {
    test('die Beispiele ohne Zeit schreiben kein neues Feld', () {
      final ohneZeit = <String>{};
      for (final ordner in Directory(
        'test/logik/beispiele',
      ).listSync().whereType<Directory>()) {
        final datei = File('${ordner.path}/aufgabe.json');
        if (!datei.existsSync()) continue;
        final aufgabe = Logikaufgabe.ausJsonText(datei.readAsStringSync());
        if (aufgabe.zeitbausteine) continue;
        ohneZeit.add(ordner.uri.pathSegments.lastWhere((s) => s.isNotEmpty));
        final text = jsonEncode(aufgabe.alsJson());
        expect(text, isNot(contains('zeitbausteine')));
        expect(text, isNot(contains('"par"')));
      }
      expect(ohneZeit, {'hauptschalter', 'muehle-band', 'steinmuehle'});
    });

    test('das Beispiel mit Zeit übersteht Lesen und Schreiben', () {
      final text = File('test/logik/beispiele/treppenhaus/aufgabe.json')
          .readAsStringSync();
      final geschrieben = Logikaufgabe.ausJsonText(text).alsJson();
      expect(geschrieben['zeitbausteine'], true);
      expect(
        jsonDecode(
          jsonEncode(
            Logikaufgabe.ausJson(
              JsonObjekt.von(jsonDecode(jsonEncode(geschrieben)), ''),
            ).alsJson(),
          ),
        ),
        jsonDecode(jsonEncode(geschrieben)),
      );
      expect(
        jsonEncode(geschrieben['musterloesung']),
        jsonEncode((jsonDecode(text) as Map)['musterloesung']),
      );
    });

    test('Freigabe und geänderter Ablauf sind mehr als Form', () {
      expect(
        ordneAenderungEin(_lies(_aufgabe()), _lies(_aufgabe(zeit: false))),
        isA<SchaltungGeaendert>(),
      );
      final neu = _aufgabe();
      neu['eingaenge'] = [
        {'id': 'I1', 'name': 'S9', 'art': 'taster_schliesser'},
      ];
      final aenderung = ordneAenderungEin(
        _lies(_aufgabe()),
        _lies(neu),
      ) as EinUndAusgaengeGeaendert;
      // Der Ablauf betätigt S1 und S2; S1 gibt es nicht mehr.
      expect(aenderung.betroffeneAnforderungen.single.id, 'nachlauf');
    });
  });
}
