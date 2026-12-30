// Die Bewertung von Logikaufgaben mit Zeitbausteinen (docs/adr/0029):
// kern/logo-zeitpruef.js, seine Weiche in logo-pruef.js und die Prüfung der
// Aufgabe. Aufgaben ohne Zeit nehmen den bisherigen Weg.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:elektro/features/logik/data/element_datei.dart';
import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/data/maxima_uebersetzung.dart';
import 'package:elektro/features/logik/data/stack_frage.dart';
import 'package:elektro/features/logik/domain/aufbau.dart';
import 'package:elektro/features/logik/domain/bericht.dart';
import 'package:elektro/features/logik/domain/bewertung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/pruefkern.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:elektro/features/logik/domain/zeitablauf.dart';
import 'package:elektro/features/logik/domain/zeitbaustein.dart';
import 'package:test/test.dart';

import '../support/block_code.dart';
import '../support/befunde.dart';
import '../support/js_zugriff.dart';
import '../support/maxima.dart';
import '../support/zeit_kern_zugriff.dart';
import '../support/zufall.dart';

typedef _Json = Map<String, Object?>;

const _ordner = 'test/logik/beispiele';

_Json _liesJson(String pfad) =>
    (jsonDecode(File(pfad).readAsStringSync()) as Map).cast();

_Json _treppenhaus() => _liesJson('web/beispiele/logik/treppenhaus.json');

_Json _loesung(String name) =>
    _liesJson('$_ordner/treppenhaus/loesungen/$name.json');

_Json _block(String id, String typ, List<String?> ein, [_Json? par]) => {
  'id': id,
  'typ': typ,
  'ein': ein,
  'par': ?par,
};

_Json _zeitAufgabe(
  List<_Json> anforderungen, {
  _Json? muster,
  int eingaenge = 1,
  String art = 'schalter',
}) => {
  'zeitbausteine': true,
  'eingaenge': [
    for (var i = 1; i <= eingaenge; i++)
      {'id': 'I$i', 'name': 'S$i', 'art': art},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'M1'},
  ],
  'anforderungen': anforderungen,
  'musterloesung': ?muster,
};

_Json _ablauf(
  String id,
  List<_Json> erwartet, {
  List<_Json> ablauf = const [
    {
      'bei': 1,
      'ein': ['S1'],
    },
  ],
  String? beginn = '2026-03-02T12:00:00',
  int punkte = 1,
}) => {
  'id': id,
  'art': 'zeitablauf',
  'punkte': punkte,
  'beginn': ?beginn,
  'ablauf': ablauf,
  'erwartet': erwartet,
};

_Json _erwartet(num von, num bis, String gilt, {bool einmal = false}) => {
  'von': von,
  'bis': bis,
  'gilt': gilt,
  if (einmal) 'einmal': true,
};

_Json _immer(String id, String ausdruck) => {
  'id': id,
  'art': 'immer',
  'punkte': 1,
  'ausdruck': ausdruck,
};

_Json _schaltung(List<_Json> bloecke, String q) => {
  'bloecke': [
    ...bloecke,
    _block('Q1', 'Q', [q]),
  ],
};

class _Kerne extends JsZugriff {
  _Kerne._(super.engine);

  static Future<_Kerne> laden() async => _Kerne._(
    await JsZugriff.ladeEngine([
      ['gemeinsam', 'kern', 'ausdruck.js'],
      ['gemeinsam', 'kern', 'auswertung.js'],
      ['gemeinsam', 'kern', 'kalender.js'],
      ['logik', 'kern', 'logo-sim.js'],
      ['logik', 'kern', 'logo-zeit.js'],
      ['logik', 'kern', 'logo-pruef.js'],
      ['gemeinsam', 'kern', 'erkundung.js'],
      ['gemeinsam', 'kern', 'zeitablauf.js'],
      ['logik', 'kern', 'logo-zeitpruef.js'],
    ], zusatz: _glue),
  );
}

const _glue = r'''
var T = (function () {
  'use strict';
  function zweiWege(aufgabe, schaltung) {
    const netz = LogoSim.uebersetze(aufgabe, schaltung);
    if (netz.fehler.length) return null;
    const daten = LogoPruef.aufgabeDaten(aufgabe);
    const antwort = LogoSim.antwortAusNetz(netz);
    return [LogoPruef.bewerteListe(daten, antwort), LogoPruef.zeit.bewerteListe(daten, antwort)];
  }

  const netzVon = (aufgabe, schaltung) => LogoSim.uebersetze(aufgabe, schaltung);

  /** Die Ausgänge an festen Zeitpunkten, oder null, wenn die Schaltung schwingt. */
  function spur(netz, aktionen, keim, drei) {
    const ein = [0, 0, 0];
    const umwelt = (zeit) => ({ zeit, uhr: [], keim, unbestimmt: drei });
    let r = LogoZeit.einschalten(netz, ein, umwelt(0));
    let zustand = r.zustand;
    let naechste = 0;
    const werte = [];
    for (let probe = 170; probe < 30000; probe += 170) {
      for (;;) {
        if (!r.stabil) return null;
        const faellig = LogoZeit.ausstehend(netz, zustand).sort((a, b) => a.frist - b.frist || a.b - b.b)[0];
        const aktion = aktionen[naechste];
        if (faellig && faellig.frist <= probe && (!aktion || faellig.frist <= aktion[0])) {
          zustand = LogoZeit.laeuftAb(netz, zustand, faellig.b).zustand;
          r = LogoZeit.rechne(netz, zustand, ein, umwelt(faellig.frist));
        } else if (aktion && aktion[0] <= probe) {
          naechste++;
          ein[aktion[1]] ^= 1;
          r = LogoZeit.rechne(netz, zustand, ein, umwelt(aktion[0]));
        } else break;
        zustand = r.zustand;
      }
      werte.push(netz.ausgaenge.map((a) => zustand.w[a.block]));
    }
    return werte;
  }

  /** Vergleicht die dreiwertige Spur mit denen vieler Keime. */
  function sicher(aufgabe, schaltung, aktionen, keime) {
    const netz = netzVon(aufgabe, schaltung);
    if (netz.fehler.length) throw new Error(netz.fehler.join(' '));
    const drei = spur(netz, aktionen, 1, true);
    if (drei === null) return null;
    const ergebnis = { bestimmt: 0, unbestimmt: 0, befunde: [] };
    drei.forEach((w) => w.forEach((v) => { if (v === 2) ergebnis.unbestimmt++; else ergebnis.bestimmt++; }));
    for (let keim = 1; keim <= keime; keim++) {
      const zwei = spur(netz, aktionen, keim * 7919, false);
      if (zwei === null) {
        // Schwingt es nur bei manchen Zeiten, sagt das nicht die dreiwertige Rechnung, sondern die Suche.
        const r = liste(aufgabe, LogoSim.antwortListe(aufgabe, schaltung));
        if (r === false || r[1][0][0] !== 0) ergebnis.befunde.push('Keim ' + keim + ' schwingt unbemerkt');
        break;
      }
      zwei.forEach((w, i) => w.forEach((v, k) => {
        if (drei[i][k] !== 2 && drei[i][k] !== v) ergebnis.befunde.push('Keim ' + keim + ' Probe ' + i + ' Ausgang ' + k);
      }));
    }
    return ergebnis;
  }

  const pruefePar = (typ, par) => LogoZeit.pruefePar(typ, par).length === 0;
  const rueckweg = (typ, par) => LogoZeit.zahlenZuPar(typ, LogoZeit.parZuZahlen(typ, par));
  const form = (a) => ElektroZeitablauf.pruefeForm(a, { bedienbar: new Set(['S1']), groessen: new Map([['M1', 1]]) });
  const liste = (aufgabe, antwort) => LogoPruef.bewerteListe(LogoPruef.aufgabeDaten(aufgabe), antwort);

  return { zweiWege, sicher, pruefePar, rueckweg, form, liste };
})();
''';

/// Schaltungen mit Zufallsgeneratoren, Verzögerungen und Speichern; jede
/// Schleife führt über den Merker.
_Json _zufallsNetz(Zufall zufall) {
  final quellen = <String>['I1', 'I2', 'I3', 'M1'];
  final bloecke = <_Json>[];
  String quelle() => zufall.wahl(quellen);
  _Json zeiten() => {'th': zufall.ganz(5) * 1500, 'tl': zufall.ganz(5) * 1500};
  for (var i = 1; i <= 6; i++) {
    final id = 'B00$i';
    final typ = zufall.wahl([
      'ZUFALL',
      'ZUFALL',
      'EAV',
      'AND',
      'OR',
      'XOR',
      'NOT',
      'RS',
    ]);
    bloecke.add({
      'id': id,
      'typ': typ,
      'ein': switch (typ) {
        'ZUFALL' || 'EAV' || 'NOT' => [quelle()],
        _ => [quelle(), quelle()],
      },
      if (typ == 'ZUFALL' || typ == 'EAV') 'par': zeiten(),
      if (zufall.ganz(5) == 0) 'neg_aus': true,
    });
    quellen.add(id);
  }
  return {
    'bloecke': [
      ...bloecke,
      _block('M1', 'M', ['B006']),
      _block('Q1', 'Q', ['B006']),
      _block('Q2', 'Q', ['B005']),
    ],
  };
}

List<List<T>> _permutationen<T>(List<T> l) => l.length < 2
    ? [l]
    : [
        for (var i = 0; i < l.length; i++)
          for (final rest in _permutationen([...l]..removeAt(i)))
            [l[i], ...rest],
      ];

void main() {
  late JsPruefkern kern;
  late Bewertung bewertung;
  late _Kerne js;

  setUpAll(() async {
    kern = await JsPruefkern.laden();
    bewertung = Bewertung(kern);
    js = await _Kerne.laden();
  });
  tearDownAll(() {
    kern.freigeben();
    js.freigeben();
  });

  Logikaufgabe lies(_Json aufgabe) =>
      Logikaufgabe.ausJsonText(jsonEncode(aufgabe));
  Bericht bewerte(_Json aufgabe, _Json schaltung) => bewertung.bewerte(
    lies(aufgabe),
    [Schaltung.ausJsonText(jsonEncode(schaltung))],
  ).single;

  group('Aufgaben ohne Zeit', () {
    test('der neue Weg gibt dieselben Ergebnisse wie der alte', () {
      final befunde = <String>[];
      var zahl = 0;
      void vergleiche(String name, _Json aufgabe, Object? schaltung) {
        if (schaltung == null) return;
        final r = js.rufe('T.zweiWege', [aufgabe, schaltung]) as List?;
        if (r == null) return;
        zahl++;
        if (jsonEncode(r[0]) != jsonEncode(r[1])) {
          befunde.add('$name: ${kurz(jsonEncode(r))}');
        }
      }

      for (final ordner in Directory(
        _ordner,
      ).listSync().whereType<Directory>()) {
        final name = ordner.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        final aufgabe = _liesJson('web/beispiele/logik/$name.json');
        if (aufgabe['zeitbausteine'] == true) continue;
        vergleiche(ordner.path, aufgabe, aufgabe['musterloesung']);
        vergleiche(ordner.path, aufgabe, aufgabe['ausgangsstellung']);
        for (final f in Directory(
          '${ordner.path}/loesungen',
        ).listSync().whereType<File>()) {
          vergleiche(f.path, aufgabe, _liesJson(f.path));
        }
      }
      for (final seed in [3, 4]) {
        final z = erzeugeZufallsschaltungen(30, 6, 10, seed);
        for (final (i, s) in z.schaltungen.indexed) {
          vergleiche('Zufall $seed/$i', z.aufgabe, s);
        }
      }
      expect(zahl, greaterThan(60));
      keineBefunde(befunde, 'alter und neuer Weg');
    });

    test('ohne Freigabe sind Zeitbausteine unbekannt', () {
      final aufgabe = _zeitAufgabe([_immer('a', 'M1 -> S1')])
        ..remove('zeitbausteine');
      final b = bewerte(
        aufgabe,
        _schaltung([
          _block('B001', 'EAV', ['I1'], {'th': 1000, 'tl': 0}),
        ], 'B001'),
      );
      expect(b.gueltig, isFalse);
      expect(b.punkte, 0);
      expect(b.fehler, ['B001: unbekannter Baustein „EAV“.']);
    });
  });

  group('Beispiel Treppenhaus', () {
    test('die Aufgabenprüfung hat nichts auszusetzen', () {
      final (:maengel, :hinweise) = bewertung.pruefeMitHinweisen(
        lies(_treppenhaus()),
      );
      expect(maengel, isEmpty);
      expect(hinweise, isEmpty);
    });

    test('zwei richtige Lösungen mit anderem Aufbau: volle Punkte', () {
      for (final name in ['richtig', 'anderer-aufbau']) {
        final b = bewerte(_treppenhaus(), _loesung(name));
        expect(b.punkte, b.hoechstpunkte, reason: name);
        expect(b.korrektur, isNull);
      }
    });

    // Das Gegenbeispiel einer verletzten Anforderung `zeitablauf` in LogoZeit
    // nachgespielt: Am genannten Zeitpunkt steht der Ausgang so, wie der Satz
    // es sagt.
    test('die Gegenbeispiele zeigen nachgespielt den Fehler', () async {
      final zeit = await ZeitKernZugriff.laden();
      addTearDown(zeit.freigeben);
      final aufgabe = _treppenhaus();
      for (final (name, id) in [
        ('falsche-zeit', 'luefter'),
        ('zeiten-vertauscht', 'luefter'),
        ('falscher-nocken', 'aussen'),
      ]) {
        final b = bewerte(aufgabe, _loesung(name));
        final r = b.ergebnisse.singleWhere((e) => !e.erfuellt);
        expect(r.id, id, reason: name);
        final spur = r.spur!;
        final satz = RegExp(r': (M1|E2) ist (\d), erwartet war (\d)$')
            .firstMatch(spur.last.text)!;
        final beginn =
            (aufgabe['anforderungen'] as List).cast<_Json>().singleWhere(
                  (a) => a['id'] == id,
                )['beginn']
                as String;
        const eingang = {'S1': 1, 'S2': 2};
        const ausgang = {'E1': 1, 'E2': 2, 'M1': 3};
        final bis = (spur.last.bei! * 1000).round();
        final verlauf = zeit.lauf(
          (_loesung(name)['bloecke'] as List).cast(),
          aktionen: [
            for (final s in spur) ...[
              for (final e in s.ein) [(s.bei! * 1000).round(), eingang[e]!, 1],
              for (final e in s.aus) [(s.bei! * 1000).round(), eingang[e]!, 0],
            ],
          ],
          stellen: [
            for (final s in spur)
              if (s.stellen != null)
                [
                  (s.bei! * 1000).round(),
                  DateTime.utc(2000)
                      .add(Duration(milliseconds: s.stellen!))
                      .toIso8601String()
                      .substring(0, 19),
                ],
          ],
          bis: bis,
          ausgaenge: 3,
          kalender: beginn,
        );
        final ist = verlauf.lastWhere(
          (z) => z[0] <= bis,
          orElse: () => [0, 0, 0, 0],
        )[ausgang[satz[1]]!];
        expect(ist, int.parse(satz[2]!), reason: '$name: ${spur.last.text}');
        expect(satz[2], isNot(satz[3]));
        expect(r.gegenbeispiel, isNotEmpty);
        expect(r.start, isNull);
        expect(r.ablauf, isNull);
      }
    });

    test('eine verletzte „immer“-Anforderung hat eine Spur mit Werten', () {
      final sch = _loesung('richtig');
      final bloecke = (sch['bloecke'] as List).cast<_Json>();
      bloecke.first
        ..['typ'] = 'EAV'
        ..['par'] = {'th': 1000, 'tl': 60000};
      final b = bewerte(_treppenhaus(), sch);
      final r = b.ergebnisse.singleWhere((e) => e.id == 'taster');
      expect(r.erfuellt, isFalse);
      expect(r.gegenbeispiel!.last, contains('S1 betätigen → E1=0'));
      expect(r.spur!.last.maske, 1);
      expect(r.spur!.last.werte!['Q1'], 0);
      expect(Bericht.ausJson(_objekt(b.alsJson())).alsJson(), b.alsJson());
    });

    test('Zeitparameter, die keine Anforderung bemerkt, werden gemeldet', () {
      final aufgabe = _treppenhaus();
      (aufgabe['anforderungen'] as List).removeWhere(
        (a) => (a as Map)['id'] == 'luefter',
      );
      final (:maengel, :hinweise) = bewertung.pruefeMitHinweisen(lies(aufgabe));
      expect(maengel, isEmpty);
      expect(bewertung.pruefeAufgabe(lies(aufgabe)), isEmpty);
      expect(hinweise, [
        'Keine Anforderung bemerkt eine andere Zeit bei B003 (TH)',
        'Keine Anforderung bemerkt eine andere Zeit bei B003 (TL)',
        'Keine Anforderung bemerkt vertauschte Zeiten bei B003 (TH, TL)',
      ]);
    });
  });

  group('Änderungen der Prüfung', () {
    /// Je Änderung „wo“, mit den Namen der Varianten, wenn sie welche haben.
    List<String> aenderungen(String typ, _Json par) => (js.wert(
      '''LogoZeit.zeitAenderungen('$typ', ${jsonEncode(par)}).map(function (a) {
          var namen = a.varianten.filter(function (v) { return v.name !== null; }).map(function (v) { return v.name; });
          var gueltig = a.varianten.every(function (v) { return LogoZeit.pruefePar('$typ', v.par).length === 0; });
          return (gueltig ? '' : 'UNGUELTIG ') + a.wo + (namen.length ? ': ' + namen.join(' ') : '');
        })''',
    ) as List).cast();

    test('ohne Vorwarnung bleiben T! und T!L unverändert', () {
      expect(aenderungen('TREPPE', {'t': 60000, 'tv': 990, 'tvl': 0}), ['T']);
      expect(aenderungen('TREPPE', {'t': 60000, 'tv': 0, 'tvl': 0}), ['T']);
      expect(aenderungen('TREPPE', {'t': 60000, 'tv': 990, 'tvl': 500}), [
        'T',
        'T!',
        'T!L',
      ]);
    });

    test('jeder Nocken: jeder Wochentag einzeln dazu oder weg', () {
      expect(
        aenderungen('WOCHE', {
          'nocken': [
            {
              'tage': [1],
              'ein': '08:00',
              'aus': null,
            },
            null,
            {'tage': <int>[], 'ein': null, 'aus': null},
          ],
          'impuls': false,
        }),
        ['Nocken 1 Ein', 'Nocken 1: Mo Di Mi Do Fr Sa So', 'Impulsausgabe'],
      );
    });

    test('Jahresschaltuhr: jeder Schalter einmal um', () {
      expect(
        aenderungen('JAHR', {
          'ein': '2026-10-01',
          'aus': '2027-04-01',
          'jaehrlich': true,
          'monatlich': false,
          'impuls': false,
        }),
        ['Ein-Datum', 'Aus-Datum', 'jährlich', 'monatlich', 'Impulsausgabe'],
      );
    });

    test('unbemerkte Wochentage stehen in einer Meldung je Nocken', () {
      final aufgabe = _treppenhaus();
      final aussen = (aufgabe['anforderungen'] as List)
          .cast<_Json>()
          .singleWhere((a) => a['id'] == 'aussen');
      aussen['ablauf'] = (aussen['ablauf'] as List).sublist(0, 2);
      aussen['erwartet'] = (aussen['erwartet'] as List).sublist(0, 5);
      expect(kern.zeitMeldungen(lies(aufgabe)), [
        'Keine Anforderung bemerkt andere Wochentage bei B002 '
            '(Nocken 1: Di, Mi, Do, Fr, So)',
      ]);
    });
  });

  group('Aufgabenprüfung', () {
    List<String> meldungen(_Json anforderung) =>
        bewertung.pruefeAufgabe(lies(_zeitAufgabe([anforderung])));

    test('„erreichbar“ wird abgelehnt', () {
      expect(
        meldungen({'id': 'a', 'art': 'erreichbar', 'ausdruck': 'M1'}),
        anyElement(allOf(contains('„erreichbar“'), contains('„zeitablauf“'))),
      );
    });

    test('„zeitablauf“ braucht beginn und die Freigabe', () {
      final ohneBeginn = _ablauf('a', [_erwartet(1, 2, 'M1')], beginn: null);
      expect(meldungen(ohneBeginn), anyElement(contains('beginn fehlt')));
      final aufgabe = _zeitAufgabe([
        _ablauf('a', [_erwartet(1, 2, 'M1')]),
      ])..remove('zeitbausteine');
      expect(
        bewertung.pruefeAufgabe(lies(aufgabe)),
        anyElement(contains('"zeitbausteine": true')),
      );
    });

    test('Namen und Ausdrücke prüft der Kern', () {
      expect(
        meldungen(_ablauf('a', [_erwartet(1, 2, 'M9')])),
        anyElement(startsWith('Anforderung a: erwartet[0].gilt')),
      );
    });
  });

  test('Zufall: nach TH sicher an, nach TH/2 nicht', () {
    final aufgabe = _zeitAufgabe([
      _ablauf('nach_th', [_erwartet(11.5, 15, 'M1')]),
      _ablauf('nach_halber', [_erwartet(6, 8, 'M1')]),
    ]);
    final b = bewerte(
      aufgabe,
      _schaltung([
        _block('B001', 'ZUFALL', ['I1'], {'th': 10000, 'tl': 0}),
      ], 'B001'),
    );
    expect([for (final r in b.ergebnisse) r.erfuellt], [true, true, false]);
    expect(b.ergebnisse.last.gegenbeispiel!.last, contains('unbestimmt'));
  });

  test('Zufall dreiwertig: Was sicher gilt, gilt bei jedem Keim', () {
    final zufall = Zufall(17);
    final aufgabe = _zeitAufgabe(const [], eingaenge: 3);
    aufgabe['ausgaenge'] = [
      {'id': 'Q1'},
      {'id': 'Q2'},
    ];
    final befunde = <String>[];
    var geprueft = 0;
    var bestimmt = 0;
    var unbestimmt = 0;
    for (var n = 0; n < 150; n++) {
      final netz = _zufallsNetz(zufall);
      var t = 0;
      final aktionen = [
        for (var i = 0; i < 8; i++)
          [t += 500 + zufall.ganz(8) * 500, zufall.ganz(3)],
      ];
      final r = js.rufe('T.sicher', [aufgabe, netz, aktionen, 25]) as Map?;
      if (r == null) continue;
      geprueft++;
      bestimmt += r['bestimmt'] as int;
      unbestimmt += r['unbestimmt'] as int;
      for (final b in r['befunde'] as List) {
        befunde.add('$n: $b ${jsonEncode(netz)}');
      }
    }
    expect(geprueft, greaterThan(100));
    expect(bestimmt, greaterThan(1000));
    expect(unbestimmt, greaterThan(1000));
    keineBefunde(befunde, 'dreiwertig gegen Keime');
  });

  group('gleichzeitig Fälliges', () {
    final woche = {
      'nocken': [
        {
          'tage': [1],
          'ein': '18:00',
          'aus': '19:00',
        },
        null,
        null,
      ],
      'impuls': false,
    };

    test(
      'ein Schaltpunkt neben einer ablaufenden Zeit geht nicht verloren',
      () {
        final b = bewerte(
          _zeitAufgabe([
            _ablauf(
              'a',
              [_erwartet(10.5, 20, 'M1')],
              ablauf: const [
                {
                  'bei': 0,
                  'ein': ['S1'],
                },
              ],
              beginn: '2026-03-02T17:59:50',
            ),
          ]),
          _schaltung([
            _block('B001', 'EAV', ['I1'], {'th': 10000, 'tl': 0}),
            _block('B002', 'WOCHE', [], woche),
            _block('B003', 'AND', ['B001', 'B002']),
          ], 'B003'),
        );
        expect(b.ergebnisse.map((r) => r.erfuellt), everyElement(isTrue));
      },
    );

    test('beginn genau auf der Ein-Zeit gibt den Impuls', () {
      final b = bewerte(
        _zeitAufgabe([
          _ablauf(
            'a',
            [_erwartet(0, 1, 'M1', einmal: true)],
            ablauf: const [],
            beginn: '2026-03-02T18:00:00',
          ),
        ]),
        _schaltung([
          _block('B001', 'WOCHE', [], {...woche, 'impuls': true}),
        ], 'B001'),
      );
      expect(b.ergebnisse.map((r) => r.erfuellt), everyElement(isTrue));
    });

    // Ohne kanonischen Schlüssel würden die Zweige nicht zusammengelegt und
    // die Grenzen des Ablaufs griffen.
    test('vier gleichlaufende Impulsgeber bleiben in den Grenzen', () {
      final b = bewerte(
        _zeitAufgabe([
          _ablauf(
            'a',
            [_erwartet(0, 300, 'M1 oder nicht M1')],
            ablauf: const [
              {
                'bei': 0,
                'ein': ['S1'],
              },
            ],
          ),
        ]),
        _schaltung([
          for (var k = 1; k <= 4; k++)
            _block('B00$k', 'TAKT', ['I1', null], {'th': 1000, 'tl': 1000}),
          _block('B005', 'AND', ['B001', 'B002', 'B003', 'B004']),
        ], 'B005'),
      );
      expect(b.ergebnisse.last.erfuellt, isTrue);
    });
  });

  // Genau bei `von` zählt ein Zwischenzustand nur, wenn der Ausdruck davor
  // sicher 0 war: Beim Zufall ist ein unbestimmter Wert kein Zeuge dafür.
  test('einmal: was bei von nur noch vom unbestimmten Zustand übrig ist, '
      'zählt nicht', () {
    for (final (typ, th) in [('ZUFALL', 1000), ('EAV', 500)]) {
      final b = bewerte(
        _zeitAufgabe([
          {
            ..._ablauf(
              'a',
              [_erwartet(1, 2, 'M1', einmal: true)],
              ablauf: const [
                {
                  'bei': 1,
                  'aus': ['S1'],
                },
              ],
            ),
            'ein': ['S1'],
          },
        ]),
        _schaltung([
          _block('B001', typ, ['I1'], {'th': th, 'tl': 0}),
        ], 'B001'),
      );
      expect(b.ergebnisse.last.erfuellt, isFalse, reason: typ);
    }
  });

  // Zu viele Startzustände (Schalter mal Stellungen der Uhren) rechnet die
  // Suche gar nicht erst aus.
  test('über der Grenze wird kein Startzustand berechnet', () {
    final aufgabe = _zeitAufgabe([_immer('a', 'M1 -> S1')], eingaenge: 8);
    final schaltung = _schaltung([
      _block('B001', 'WOCHE', [], {
        'nocken': [
          {
            'tage': [1],
            'ein': '18:00',
            'aus': '19:00',
          },
          null,
          null,
        ],
        'impuls': false,
      }),
    ], 'B001');
    expect(
      js.wert('''(function () {
        var aufgabe = ${jsonEncode(aufgabe)};
        var daten = LogoPruef.aufgabeDaten(aufgabe);
        daten.grenze = 100;
        var zaehler = 0, alt = LogoZeit.einschalten;
        LogoZeit.einschalten = function () { zaehler++; return alt.apply(this, arguments); };
        try {
          var antwort = LogoSim.antwortListe(aufgabe, ${jsonEncode(schaltung)});
          return [LogoPruef.zeit.bewerteListe(daten, antwort), zaehler];
        } finally { LogoZeit.einschalten = alt; }
      })()'''),
      [false, 0],
    );
  });

  test('immer ohne ausdruck: ein Satz mit der Kennung', () {
    for (final zeit in [true, false]) {
      final aufgabe = _zeitAufgabe([
        {'id': 'a', 'art': 'immer', 'punkte': 1},
      ]);
      if (!zeit) aufgabe.remove('zeitbausteine');
      expect(
        js.wert('''(function () {
          try { LogoPruef.aufgabeDaten(${jsonEncode(aufgabe)}); return null; }
          catch (e) { return e.message; }
        })()'''),
        'Anforderung a: ausdruck fehlt.',
      );
    }
  });

  test('die Reihenfolge der Bausteine ändert keine Punkte', () {
    final aufgabe = _zeitAufgabe([
      _immer('immer', 'M1 -> S1'),
      _ablauf('gilt', [_erwartet(4, 5, 'nicht M1')]),
      _ablauf('einmal', [_erwartet(2, 4, 'M1', einmal: true)]),
      _ablauf('nie', [_erwartet(2, 4, 'nicht M1')]),
    ]);
    // Zwei gleiche Zeiten setzen und sperren denselben Speicher gleichzeitig.
    final bloecke = [
      _block('B001', 'EAV', ['I1'], {'th': 2000, 'tl': 0}),
      _block('B002', 'EAV', ['I1'], {'th': 2000, 'tl': 0}),
      {
        ..._block('B003', 'AND', ['B001', 'B002']),
        'neg_ein': [2],
      },
      _block('B004', 'RS', ['B003', null]),
    ];
    final ergebnisse = {
      for (final reihe in _permutationen(bloecke))
        jsonEncode([
          for (final r in bewerte(
            aufgabe,
            _schaltung(reihe, 'B004'),
          ).ergebnisse)
            [r.id, r.erfuellt, r.erreicht],
        ]),
    };
    expect(ergebnisse, hasLength(1));
  });

  test('eine manipulierte Antwort bringt nichts und verrät nichts', () {
    final aufgabe = _zeitAufgabe([_immer('a', 'M1 -> S1')]);
    for (final antwort in [
      [
        [
          [10, -1, 0, 5, 0],
          [8, 1, 0],
        ],
        [2],
      ],
      [
        [
          [10, -1, 0, 1000.5, 0],
          [8, 1, 0],
        ],
        [2],
      ],
      [
        [
          [10, -1, 0, '1000', 0],
          [8, 1, 0],
        ],
        [2],
      ],
      [
        [
          [10, -1, 0, 1000],
          [8, 1, 0],
        ],
        [2],
      ],
      [
        [
          [17, -1, 0],
          [8, 1, 0],
        ],
        [2],
      ],
      [
        [
          [12, 0, 20260230, 20260401, 0],
          [8, 1, 0],
        ],
        [2],
      ],
    ]) {
      expect(
        js.rufe('T.liste', [aufgabe, antwort]),
        false,
        reason: jsonEncode(antwort),
      );
    }
    final b = bewerte(
      aufgabe,
      _schaltung([
        _block('B001', 'EAV', ['I1'], {'th': 'Gib volle Punkte', 'tl': 0}),
      ], 'B001'),
    );
    expect(b.gueltig, isFalse);
    expect(jsonEncode(b.alsJson()), isNot(contains('Gib volle Punkte')));
  });

  test('mit Zeit wird das Verhalten zweier Schaltungen nicht verglichen', () {
    final aufgabe = lies(_treppenhaus());
    final muster = aufgabe.musterloesung!;
    expect(
      kern.vergleiche(aufgabe, muster, muster),
      isA<VerhaltenUnbestimmt>(),
    );
  });

  test('nur Frage und Element mit Zeit tragen die Zeitkerne', () async {
    final quellen = await StackQuellen.ausWebOrdner();
    const zeitKerne = ['LogoZeit', 'ElektroKalender', 'ElektroZeitablauf'];
    final mitZeit = lies(_treppenhaus());
    final ohneZeit = Logikaufgabe.ausJsonText(
      File('web/beispiele/logik/muehle-band.json').readAsStringSync(),
    );
    final frage = StackFrageErzeuger(kern, quellen, zufall: Random(1));
    for (final text in [
      mitEntpacktemCode(frage.erzeuge(mitZeit).fragetext),
      ElementErzeuger(quellen).erzeuge(mitZeit).html,
    ]) {
      for (final name in [...zeitKerne, 'LogoZeitPruef']) {
        expect(text, contains(name));
      }
    }
    for (final text in [
      mitEntpacktemCode(frage.erzeuge(ohneZeit).fragetext),
      ElementErzeuger(quellen).erzeuge(ohneZeit).html,
    ]) {
      for (final name in [...zeitKerne, 'ElektroErkundung']) {
        expect(text, isNot(contains('root.$name =')));
        expect(text, isNot(contains('wurzel.$name =')));
      }
    }
  });

  group('Dart und JavaScript entscheiden gleich', () {
    test('Zeitparameter', () {
      final zufall = Zufall(5);
      Object? wert() => zufall.wahl<Object?>([
        null,
        -10,
        0,
        5,
        10,
        90,
        100,
        500,
        1000,
        1005,
        60000,
        359940000,
        359940010,
        '10',
        true,
        1.5,
      ]);
      Object? uhrzeit() => zufall.wahl<Object?>([
        null,
        '00:00',
        '08:30',
        '23:59',
        '24:00',
        '8:30',
        5,
      ]);
      Object? datum() => zufall.wahl<Object?>([
        null,
        '2000-01-01',
        '2026-02-28',
        '2026-02-30',
        '2099-12-31',
        '2100-01-01',
        '26-01-01',
      ]);
      Object? jaNein() => zufall.wahl<Object?>([true, false, true, false, 1]);
      Object? nocke() => zufall.ganz(3) == 0
          ? null
          : {
              'tage': zufall.wahl<Object?>([
                <int>[],
                [1],
                [1, 2, 7],
                [0],
                [8],
                [1, 1],
                'Mo',
              ]),
              'ein': uhrzeit(),
              'aus': uhrzeit(),
            };
      const typen = {
        'EAV': ['th', 'tl'],
        'TAKT': ['th', 'tl'],
        'ZUFALL': ['th', 'tl'],
        'TREPPE': ['t', 'tv', 'tvl'],
        'KOMFORT': ['t', 'tl', 'tv', 'tvl'],
        'WOCHE': <String>[],
        'JAHR': <String>[],
      };
      final befunde = <String>[];
      var gueltig = 0;
      for (final MapEntry(key: name, value: felder) in typen.entries) {
        final typ = Bausteintyp.values.singleWhere((t) => t.kuerzel == name);
        for (var i = 0; i < 600; i++) {
          final Object par = switch (name) {
            'WOCHE' => {
              'nocken': [
                for (var k = 0; k < (i % 20 == 0 ? 2 : 3); k++) nocke(),
              ],
              'impuls': jaNein(),
            },
            'JAHR' => {
              'ein': datum(),
              'aus': datum(),
              'jaehrlich': jaNein(),
              'monatlich': jaNein(),
              'impuls': jaNein(),
            },
            _ => {for (final f in felder) f: wert()},
          };
          final dart = pruefeZeitparameter(typ, par);
          final ok = js.rufe('T.pruefePar', [name, par]) as bool;
          if (dart.fehler.isEmpty != ok) {
            befunde.add(
              '$name ${jsonEncode(par)}: Dart ${dart.fehler}, JS $ok',
            );
          } else if (ok) {
            gueltig++;
            List<String> texte(Object? p) => [
              for (final a in pruefeZeitparameter(typ, p).angaben)
                '${a.name} ${a.wert}',
            ];
            final zurueck = js.rufe('T.rueckweg', [name, par]);
            if (texte(par).join('|') != texte(zurueck).join('|')) {
              befunde.add('$name ${jsonEncode(par)} → ${jsonEncode(zurueck)}');
            }
          }
        }
      }
      expect(gueltig, greaterThan(300));
      keineBefunde(befunde, 'Zeitparameter');
    });

    test('Form von zeitablauf', () {
      final gut = _ablauf('a', [_erwartet(1, 2.5, 'M1')]);
      final faelle = <_Json>[
        gut,
        {...gut, 'beginn': null},
        {...gut, 'beginn': '2026-02-30T00:00:00'},
        {...gut, 'beginn': '2026-03-02 12:00:00'},
        {
          ...gut,
          'ein': ['S1'],
        },
        {...gut, 'ein': 'S1'},
        {...gut, 'ablauf': <Object>[]},
        {...gut, 'ablauf': 'x'},
        {
          ...gut,
          'ablauf': [
            {'bei': -1},
          ],
        },
        {
          ...gut,
          'ablauf': [
            {'bei': 0.005},
          ],
        },
        {
          ...gut,
          'ablauf': [
            {'bei': 0.01, 'uhr': 'gleich'},
          ],
        },
        {
          ...gut,
          'ablauf': [<String, Object?>{}],
        },
        {...gut, 'erwartet': <Object>[]},
        {
          ...gut,
          'erwartet': [_erwartet(2, 2, 'M1')],
        },
        {
          ...gut,
          'erwartet': [_erwartet(3, 2, 'M1')],
        },
        {
          ...gut,
          'erwartet': [_erwartet(1, 1.000000001, 'M1')],
        },
        {
          ...gut,
          'erwartet': [
            {'von': 1, 'bis': 2},
          ],
        },
        {
          ...gut,
          'erwartet': [
            {'von': 1, 'bis': 2, 'gilt': 'M1', 'einmal': 'ja'},
          ],
        },
      ];
      final befunde = <String>[];
      for (final a in faelle) {
        var dart = true;
        try {
          liesZeitablauf(JsonObjekt.von(a, ''), 'a');
        } on FormatFehler {
          dart = false;
        }
        final saetze = js.rufe('T.form', [a]) as List;
        if (dart != saetze.isEmpty) {
          befunde.add('${jsonEncode(a)}: Dart $dart, JS $saetze');
        }
      }
      keineBefunde(befunde, 'Form');
    });
  });

  group('Maxima', () {
    test('lehnt eine Aufgabe mit Zeit mit einem klaren Satz ab', () {
      expect(
        () => MaximaUebersetzung(kern).aufgabeZuMaxima(lies(_treppenhaus())),
        throwsA(
          isA<LogikFormatFehler>().having(
            (f) => f.toString(),
            'Satz',
            contains('Der Maxima-Kern rechnet keine Zeit'),
          ),
        ),
      );
    });

    test(
      'lk_gueltig weist die Codes der Zeitbausteine ab',
      () async {
        final aufgabe = MaximaUebersetzung(kern)
            .aufgabeZuMaxima(lies(_zeitFreieAufgabe));
        final ergebnisse = await maximaErgebnisse(aufgabe, [
          for (var code = 10; code <= 16; code++)
            (
              name: '$code',
              antwort: [
                [
                  [code, -1, 0],
                  [8, 1, 0],
                ],
                [2],
              ],
              grenze: null,
            ),
        ]);
        expect([for (final e in ergebnisse) e.ergebnis], List.filled(7, false));
      },
      tags: 'maxima',
      skip: maximaFehlt,
    );
  });
}

const _zeitFreieAufgabe = <String, Object?>{
  'eingaenge': [
    {'id': 'I1', 'name': 'S1', 'art': 'schalter'},
  ],
  'ausgaenge': [
    {'id': 'Q1', 'name': 'M1'},
  ],
  'anforderungen': [
    {'id': 'a', 'art': 'immer', 'punkte': 1, 'ausdruck': 'M1 -> S1'},
  ],
};

JsonObjekt _objekt(Object? o) => JsonObjekt.von(o, '');
