// Prüft die Beispielaufgaben unter test/stromlaufplan/beispiele/: Aufbau der
// Aufgaben, Lesbarkeit aller Pläne durch den Kern und die Anschlussadressen der
// Musterlösungen (diese aus der Testtabelle, nicht aus dem Kern).
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';

const _wurzel = 'test/stromlaufplan/beispiele';

const _pflichtfelder = [
  'titel',
  'aufgabentext',
  'betriebsmittel',
  'anforderungen',
  'beschriftung',
  'vorgabe_gesperrt',
  'anzeige',
  'ausgangsstellung',
  'musterloesung',
  'gegenproben',
];

const _gemeinsameLoesungen = {
  'muster',
  'leer',
  'ohne-selbsthaltung',
  'flattert',
  'ohne-sicherung',
  'beschriftung-falsch',
};

/// Beispiel mit den Lösungsdateien, die über die gemeinsamen hinaus verlangt sind.
const _beispiele = {
  'selbsthaltung': {
    'aus-als-schliesser',
    'kurzschluss-taster',
    'motor-am-netz',
    'pol-ueberbrueckt',
    'schuetz-dauernd-erregt',
  },
  'wendeschuetz': {
    'ohne-verriegelung',
    'ohne-linkslauf',
    'kurzschluss-taster',
    'motor-am-netz',
    'pol-ueberbrueckt',
    'schuetz-q1-dauernd-erregt',
    'schuetz-q2-dauernd-erregt',
  },
  'stern-dreieck': {
    'ohne-verriegelung',
    'kurzschluss-taster',
    'pol-ueberbrueckt',
    'schuetz-q1-dauernd-erregt',
  },
  'wendeschuetz-logo': {
    'anders-richtig',
    'verriegelung-nur-im-programm',
    'aus-in-der-liste-als-schliesser',
    'eingang-nicht-verdrahtet',
    'motorschutz-nur-im-spulenkreis',
  },
};

const _formregeln = {
  'absicherung',
  'motorschutz',
  'geraeteart',
  'kennzeichen',
  'anschluesse',
  'strompfade',
  'zeitrelais',
  'zuordnung',
};

const _zweiAnschluesse = {
  'schliesser',
  'oeffner',
  'schliesser_anzug',
  'oeffner_anzug',
  'schliesser_abfall',
  'oeffner_abfall',
  'taster_s',
  'taster_oe',
  'schalter_s',
  'schalter_oe',
  'nothalt_s',
  'nothalt_oe',
  'grenztaster_s',
  'grenztaster_oe',
  'naeherung_s',
  'naeherung_oe',
  'spule',
  'spule_anzug',
  'spule_abfall',
  'leuchte',
};

/// Anschlüsse eines Bauteiltyps ungedreht als Schlüssel zu (x, y) relativ zum
/// ersten Anschluss. Schienen und Texte haben keine; unbekannte Typen sind ein
/// Fehler des Tests, nicht der Daten.
Map<String, (int, int)> _anschluesse(String typ) {
  Map<String, (int, int)> pole(int n) => {
    for (var i = 1; i <= n; i++) ...{
      'o$i': ((i - 1) * 20, 0),
      'u$i': ((i - 1) * 20, 40),
    },
  };
  if (_zweiAnschluesse.contains(typ)) {
    return {'o': (0, 0), 'u': (0, 40)};
  }
  switch (typ) {
    case 'schiene' || 'text':
      return {};
    case 'sicherung1' || 'ls1':
      return pole(1);
    case 'sicherung3' ||
        'ls3' ||
        'motorschutzschalter' ||
        'motorschutzrelais' ||
        'hauptkontakt3':
      return pole(3);
    case 'motor3':
      return {'u1': (0, 0), 'v1': (20, 0), 'w1': (40, 0)};
    case 'motor6':
      return {
        'u1': (0, 0),
        'v1': (20, 0),
        'w1': (40, 0),
        'w2': (0, 80),
        'u2': (20, 80),
        'v2': (40, 80),
      };
    case 'logo':
      return {
        'l1': (0, 0),
        'n': (20, 0),
        for (var i = 1; i <= 8; i++) 'i$i': (40 + 20 * i, 0),
        for (var q = 1; q <= 4; q++) ...{
          'q${q}1': (60 * (q - 1), 140),
          'q${q}2': (60 * (q - 1) + 20, 140),
        },
      };
  }
  throw StateError('Bauteiltyp $typ fehlt in der Testtabelle');
}

List<Map<String, Object?>> _liste(Object? wert) => [
  for (final e in wert as List) (e as Map).cast<String, Object?>(),
];

/// Alle Pläne eines Beispiels mit einem Namen für Fehlermeldungen.
Map<String, Map<String, Object?>> _plaene(String beispiel) {
  final aufgabe = beispielAufgabe(beispiel);
  final plaene = <String, Map<String, Object?>>{
    'Vorgabe': (aufgabe['ausgangsstellung'] as Map).cast(),
    'Musterlösung': (aufgabe['musterloesung'] as Map).cast(),
  };
  final dateien =
      Directory('$_wurzel/$beispiel/loesungen')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final datei in dateien) {
    final dateiname = datei.uri.pathSegments.last;
    plaene['loesungen/$dateiname'] = beispielLoesung(
      beispiel,
      dateiname.substring(0, dateiname.length - '.json'.length),
    );
  }
  for (final g in _liste(aufgabe['gegenproben'])) {
    plaene['Gegenprobe ${g['name']}'] = (g['schaltung'] as Map).cast();
  }
  return plaene;
}

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await PlanKernZugriff.laden());
  tearDownAll(() => kern.freigeben());

  test('alle drei Beispiele sind vorhanden', () {
    final ordner = Directory(_wurzel)
        .listSync()
        .whereType<Directory>()
        .map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last)
        .toSet();
    expect(ordner, _beispiele.keys.toSet());
  });

  for (final MapEntry(key: beispiel, value: zusaetzliche)
      in _beispiele.entries) {
    group(beispiel, () {
      final aufgabe = beispielAufgabe(beispiel);

      test('die Aufgabe hat alle Felder', () {
        for (final feld in _pflichtfelder) {
          expect(aufgabe, contains(feld), reason: feld);
        }
        expect(aufgabe['titel'], isA<String>());
        expect(aufgabe['aufgabentext'], isNotEmpty);
        expect(aufgabe['vorgabe_gesperrt'], isA<bool>());
        expect(aufgabe['beschriftung'], isA<Map>());
        expect(aufgabe['anzeige'], isA<Map>());
        expect(_liste(aufgabe['betriebsmittel']), isNotEmpty);
        expect(_liste(aufgabe['gegenproben']), isNotEmpty);
      });

      test('Betriebsmittel und Anforderungen sind in sich stimmig', () {
        final kennzeichen = [
          for (final b in _liste(aufgabe['betriebsmittel'])) b['kennzeichen'],
        ];
        expect(kennzeichen.toSet().length, kennzeichen.length);
        final zeilen = _liste(aufgabe['anforderungen']);
        final ids = [for (final z in zeilen) z['id']];
        expect(ids.toSet().length, ids.length);
        var erreichbar = 0;
        for (final z in zeilen) {
          for (final v in (z['setzt_voraus'] as List? ?? const [])) {
            expect(ids, contains(v), reason: '${z['id']} setzt $v voraus');
          }
          if (z['art'] == 'form') {
            expect(_formregeln, contains(z['regel']), reason: '${z['id']}');
            expect(z, isNot(contains('ausdruck')));
          } else {
            expect(z['ausdruck'], isNotEmpty, reason: '${z['id']}');
            expect(['immer', 'erreichbar'], contains(z['art']));
          }
          if (z['art'] == 'erreichbar') {
            erreichbar++;
            expect(z['punkte'], 0);
          }
          expect(z['text'], isNotEmpty, reason: '${z['id']}');
        }
        expect(erreichbar, 1);
        expect(
          zeilen.where((z) => z['art'] != 'form').length,
          inInclusiveRange(5, 11),
        );
      });

      test('die Gegenproben haben einen Namen und keine Punkte', () {
        for (final g in _liste(aufgabe['gegenproben'])) {
          expect(g['name'], isNotEmpty);
          expect(g, isNot(contains('punkte')));
          expect(g['schaltung'], isA<Map>());
        }
      });

      test('die Musterlösung der Aufgabe ist loesungen/muster.json', () {
        expect(
          aufgabe['musterloesung'],
          equals(beispielLoesung(beispiel, 'muster')),
        );
      });

      test(
        'die Leitungen der Musterlösung sind gezeichnet, nicht nur verbunden',
        () {
          // Eine Leitung mit von/nach würde erst beim Laden im Editor verlegt.
          final muster = (aufgabe['musterloesung'] as Map)
              .cast<String, Object?>();
          for (final l in _liste(muster['leitungen'])) {
            expect(l['punkte'], isNotNull, reason: '${l['id']}');
            expect(l, isNot(contains('von')), reason: '${l['id']}');
          }
        },
      );

      test('die Lösungsdateien sind vollständig und unterscheiden sich', () {
        final erwartet = {..._gemeinsameLoesungen, ...zusaetzliche};
        final vorhanden = Directory('$_wurzel/$beispiel/loesungen')
            .listSync()
            .map((f) => f.uri.pathSegments.last.replaceAll('.json', ''))
            .toSet();
        expect(vorhanden, erwartet);
        final muster = beispielLoesung(beispiel, 'muster');
        for (final name in erwartet.difference({'muster'})) {
          expect(
            beispielLoesung(beispiel, name),
            isNot(equals(muster)),
            reason: name,
          );
        }
        expect(
          beispielLoesung(beispiel, 'leer'),
          equals(aufgabe['ausgangsstellung']),
        );
      });

      test('jeder Plan wird ohne Fehler gelesen', () {
        final plaene = _plaene(beispiel);
        expect(plaene.length, greaterThan(8));
        plaene.forEach((name, plan) {
          expect(kern.fehler(plan), isEmpty, reason: name);
        });
      });

      test('die Anschlussadressen der Musterlösung gibt es', () {
        final muster = (aufgabe['musterloesung'] as Map)
            .cast<String, Object?>();
        final bauteile = {
          for (final b in _liste(muster['bauteile'])) b['id'] as String: b,
        };
        final leitungen = {
          for (final l in _liste(muster['leitungen'])) l['id'] as String: l,
        };
        expect(bauteile.length, _liste(muster['bauteile']).length);
        expect(leitungen.length, _liste(muster['leitungen']).length);
        for (final l in leitungen.values) {
          for (final seite in ['von', 'nach']) {
            final ende = l[seite] as String?;
            if (ende == null) continue;
            final teile = ende.split('.');
            if (teile.length == 2) {
              final b = bauteile[teile[0]];
              expect(b, isNotNull, reason: '${l['id']}.$seite = $ende');
              expect(
                _anschluesse(b!['typ'] as String),
                contains(teile[1]),
                reason: '${l['id']}.$seite = $ende',
              );
            } else if (bauteile.containsKey(ende)) {
              expect(bauteile[ende]!['typ'], 'schiene', reason: ende);
            } else {
              expect(leitungen, contains(ende), reason: '${l['id']}.$seite');
            }
          }
        }
      });

      test('in der Musterlösung liegen keine zwei Anschlüsse aufeinander', () {
        final muster = (aufgabe['musterloesung'] as Map)
            .cast<String, Object?>();
        final belegt = <String, String>{};
        for (final b in _liste(muster['bauteile'])) {
          expect(b['dreh'] ?? 0, 0, reason: 'Der Test kennt keine Drehung');
          final x = b['x'] as int;
          final y = b['y'] as int;
          _anschluesse(b['typ'] as String).forEach((key, d) {
            final lage = '${x + d.$1},${y + d.$2}';
            final name = '${b['id']}.$key';
            final vorher = belegt[lage];
            if (vorher != null) {
              fail('$name und $vorher liegen beide auf $lage');
            }
            belegt[lage] = name;
          });
        }
        expect(belegt, isNotEmpty);
      });
    });
  }
}
