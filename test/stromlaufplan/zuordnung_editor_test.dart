// Die Zuordnungsliste im Stromlaufplan-Editor, soweit sie ohne Oberfläche läuft:
// das Modell (`setzeZuordnung`, gesperrte Zeilen, Strukturschlüssel), „Aus der
// Verdrahtung füllen“ und die Namen der Klemmen in der Programmansicht.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/logo_plaene.dart';
import '../support/plan_editor_zugriff.dart';

/// Eine Zeile der Liste.
Map<String, Object?> _z(
  String adresse, [
  String? bmk,
  String? verhalten,
  String? kommentar,
]) => {
  'adresse': adresse,
  'bmk': ?bmk,
  'verhalten': ?verhalten,
  'kommentar': ?kommentar,
};

final _vorgegeben = [_z('I1', 'S1', 'schliesser', 'Ein')];

void main() {
  late PlanEditorZugriff js;
  final plan = jsonDecode(
    File('test/support/logo_plan_editor.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final logo = (plan['bauteile'] as List).cast<Map<String, Object?>>().last;
  final id = logo['id'] as String;

  setUpAll(() async {
    js = await PlanEditorZugriff.laden();
    js.ausfuehren('''
globalThis.T = {
  m: null,
  neu: function (plan) { T.m = new PlanModell({}); if (!T.m.lade(plan)) throw new Error(T.m.ladeFehler(plan)); T.m.vergissVerlauf(); return true; },
  // Der Plan als gesperrte Vorgabe; [stand] ist, was Lernende davon geladen haben.
  gesperrt: function (vorgabe, stand) {
    T.m = new PlanModell({ vorgabe_gesperrt: true, ausgangsstellung: vorgabe });
    T.m.lade(PlanModell.mitFestenTeilen(stand));
    T.m.vergissVerlauf();
    return true;
  },
  setze: function (id, zeilen) { return T.m.setzeZuordnung(id, zeilen); },
  liste: function (id) { return T.m.bauteile.find(function (b) { return b.id === id; }).zuordnung || null; },
  fest: function (id) { return T.m.festeZuordnung(id); },
  felder: function (id) { return T.m.festeZeilenfelder(id); },
  pruefe: function (s) { return T.m.pruefeVorgabe(s).fehler || null; },
  zurueck: function () { return T.m.rueckgaengig(); },
  schluessel: function () { return T.m.strukturSchluessel(); },
  fuelle: function (s, id, alt, texte) {
    var a = PlanPruef.zuordnung(s).bauteile.find(function (b) { return b.kennung === id; }).adressen;
    return PlanZuordnung.ausVerdrahtung(a, alt, function (name) { return texte[name] || ''; });
  },
  verstoesse: function (s) {
    return PlanPruef.formregeln({}, s).regeln.zuordnung.verstoesse.map(function (v) { return v.text; });
  },
  namen: function (b) { return PlanProgramm.aufgabeMitNamen(b); },
};
''');
  });
  tearDownAll(() => js.freigeben());

  Object? ruf(String name, List<Object?> args) => js.rufe('T.$name', args);
  Map<String, Object?> mitListe(List<Object?> liste) {
    final p = jsonDecode(jsonEncode(plan)) as Map<String, Object?>;
    (p['bauteile'] as List).cast<Map<String, Object?>>().last['zuordnung'] =
        liste;
    return p;
  }

  group('setzeZuordnung', () {
    setUp(() => ruf('neu', [plan]));

    test('ist ein Rückgängig-Schritt', () {
      expect((ruf('setze', [id, _vorgegeben]) as Map)['ok'], isTrue);
      expect(ruf('liste', [id]), _vorgegeben);
      expect((ruf('setze', [id, _vorgegeben]) as Map)['ok'], isFalse);
      expect(ruf('zurueck', []), isTrue);
      expect(ruf('liste', [id]), isNull);
      expect(ruf('zurueck', []), isFalse);
    });

    test('leere Zeilen bleiben nur neben weiteren derselben Adresse', () {
      ruf('setze', [
        id,
        [_z('I1', ''), _z('I2'), _z('I2', 'S0', '', ''), _z('Q1')],
      ]);
      expect(ruf('liste', [id]), [_z('I2'), _z('I2', 'S0')]);
      ruf('setze', [
        id,
        [_z('I2')],
      ]);
      expect(ruf('liste', [id]), isNull);
    });

    test('lehnt ab, was der Kern nicht lesen könnte', () {
      final r = ruf('setze', [
        id,
        [_z('I9', 'S1')],
      ]) as Map;
      expect(r['ok'], isFalse);
      expect(r['fehler'], isNotEmpty);
    });
  });

  group('gesperrte Vorgabe', () {
    final vorgabe = mitListe(_vorgegeben);
    setUp(() => ruf('gesperrt', [vorgabe, vorgabe]));

    test('ihre Zeilen lassen sich weder ändern noch löschen', () {
      expect(ruf('fest', [id]), _vorgegeben);
      for (final liste in [
        <Object?>[],
        [_z('I1', 'S1', 'oeffner', 'Ein')],
        [_z('I1', 'S0', 'schliesser', 'Ein')],
      ]) {
        final r = ruf('setze', [id, liste]) as Map;
        expect(r['ok'], isFalse, reason: '$liste');
        expect(r['fehler'], contains('vorgegeben'));
      }
      expect(ruf('liste', [id]), _vorgegeben);
    });

    test('eigene Zeilen kommen dazu', () {
      final liste = [..._vorgegeben, _z('I2', 'S0', 'oeffner')];
      expect((ruf('setze', [id, liste]) as Map)['ok'], isTrue);
      expect(ruf('liste', [id]), liste);
      expect(ruf('pruefe', [mitListe(liste)]), isNull);
    });

    test('ein Stand ohne eine Zeile der Vorgabe wird abgelehnt', () {
      expect(
        ruf('pruefe', [mitListe(const [])]),
        contains('die Zuordnungsliste von K1 ist anders'),
      );
    });

    test('was die Vorgabe in einer Zeile leer lässt, ist frei', () {
      final offen = mitListe([_z('I1', 'S1'), _z('I2', null, null, 'Aus')]);
      ruf('gesperrt', [offen, offen]);
      expect(ruf('felder', [id]), [
        ['bmk'],
        ['kommentar'],
      ]);

      final ausgefuellt = [
        _z('I1', 'S1', 'schliesser', 'Ein'),
        _z('I2', 'S0', 'oeffner', 'Aus'),
      ];
      expect((ruf('setze', [id, ausgefuellt]) as Map)['ok'], isTrue);
      expect(ruf('felder', [id]), [
        ['bmk'],
        ['kommentar'],
      ]);
      expect(ruf('pruefe', [mitListe(ausgefuellt)]), isNull);

      for (final falsch in [
        [_z('I1', 'S0', 'schliesser', 'Ein'), ausgefuellt[1]],
        [ausgefuellt[0], _z('I2', 'S0', 'oeffner', 'Halt')],
        [ausgefuellt[0]],
      ]) {
        final r = ruf('setze', [id, falsch]) as Map;
        expect(r['ok'], isFalse, reason: '$falsch');
        expect(r['fehler'], contains('vorgegeben'));
        expect(
          ruf('pruefe', [mitListe(falsch)]),
          contains('die Zuordnungsliste von K1 ist anders'),
        );
      }
    });

    test('jede Zeile der Vorgabe braucht eine eigene Zeile', () {
      final beide = mitListe([_z('I1', 'S1'), _z('I1', 'S1', 'schliesser')]);
      ruf('gesperrt', [beide, beide]);
      // Die genaue Zeile steht vorn: Die ungenaue darf sie ihr nicht nehmen.
      final gedreht = [_z('I1', 'S1', 'schliesser'), _z('I1', 'S1', 'oeffner')];
      expect((ruf('setze', [id, gedreht]) as Map)['ok'], isTrue);
      expect(ruf('felder', [id]), [
        ['bmk', 'verhalten'],
        ['bmk'],
      ]);
      expect(
        (ruf('setze', [
          id,
          [gedreht[0]],
        ]) as Map)['ok'],
        isFalse,
      );
    });

    test('eigene Zeilen haben keine festen Felder', () {
      ruf('setze', [
        id,
        [_z('I1', 'S0'), ..._vorgegeben],
      ]);
      expect(ruf('felder', [id]), [
        isEmpty,
        ['bmk', 'verhalten', 'kommentar'],
      ]);
    });

    test('ein Stand aus früherer Zeit bleibt bearbeitbar', () {
      ruf('gesperrt', [vorgabe, plan]);
      final r = ruf('setze', [
        id,
        [_z('I2', 'S0')],
      ]) as Map;
      expect(r['ok'], isTrue);
    });
  });

  test('der Strukturschlüssel liest das Gerät, nicht den Kommentar', () {
    ruf('neu', [mitListe(_vorgegeben)]);
    final vorher = ruf('schluessel', []);
    ruf('setze', [
      id,
      [_z('I1', 'S1', 'schliesser', 'Start')],
    ]);
    expect(ruf('schluessel', []), vorher);
    ruf('setze', [
      id,
      [_z('I1', 'S0', 'schliesser', 'Start')],
    ]);
    expect(ruf('schluessel', []), isNot(vorher));
  });

  group('Aus der Verdrahtung füllen', () {
    const texte = {'S1': 'Ein-Taster', 'S0': 'Aus-Taster'};

    test('ergibt eine Liste ohne Verstoß', () {
      final r =
          ruf('fuelle', [plan, id, <Object?>[], texte]) as Map<String, Object?>;
      expect(r['offen'], isEmpty);
      expect(r['zeilen'], [
        _z('I1', 'S1', 'schliesser', 'Ein-Taster'),
        _z('I2', 'S0', 'oeffner', 'Aus-Taster'),
        _z('Q1', 'Q1'),
      ]);
      expect(ruf('verstoesse', [mitListe(r['zeilen'] as List)]), isEmpty);
    });

    test('behält Kommentare und weiter entfernte Geräte', () {
      // Darin liegt der Öffner von F2 vor S0 am Eingang I2.
      final mitF2 = selbsthaltungMitLogo();
      final r = ruf('fuelle', [
        mitF2,
        (mitF2['bauteile'] as List).cast<Map<String, Object?>>().last['id'],
        [
          _z('I1', 'S0', null, 'falsch'),
          _z('I2', 'F2', 'schliesser', 'Überlast'),
          _z('I2', 'S0', 'schliesser', 'Halt'),
          _z('I3', null, null, 'Reserve'),
        ],
        texte,
      ]) as Map<String, Object?>;
      expect(r['zeilen'], [
        _z('I1', 'S1', 'schliesser', 'Ein-Taster'),
        _z('I2', 'S0', 'oeffner', 'Halt'),
        _z('I2', 'F2', 'oeffner', 'Überlast'),
        _z('I3', null, null, 'Reserve'),
        _z('Q1', 'Q1'),
      ]);
    });
  });

  group('Namen in der Programmansicht', () {
    Map<String, Object?> klemme(Map<String, Object?> aufgabe, String name) => [
      ...aufgabe['eingaenge'] as List,
      ...aufgabe['ausgaenge'] as List,
    ].cast<Map<String, Object?>>().firstWhere((k) => k['id'] == name);

    test('Kennzeichen, erster Kommentar und Schaltverhalten', () {
      final a = ruf('namen', [
        {
          'typ': 'logo',
          'zuordnung': [
            _z('I2', '-S0', 'oeffner', 'Aus'),
            _z('I1', 'S1', 'schliesser'),
            _z('I1', 'S2', 'oeffner', ' Start '),
            _z('I3', '', null, 'Reserve'),
            _z('Q1', 'Q1', null, 'Motorschütz'),
          ],
        },
      ]) as Map<String, Object?>;
      expect(klemme(a, 'I2'), {
        'id': 'I2',
        'art': 'taster_oeffner',
        'name': 'S0',
        'text': 'Aus',
      });
      expect(klemme(a, 'I1'), {
        'id': 'I1',
        'art': 'taster_schliesser',
        'name': 'S1/S2',
        'text': 'Start',
      });
      expect(klemme(a, 'I3'), {
        'id': 'I3',
        'art': 'taster_schliesser',
        'text': 'Reserve',
      });
      expect(klemme(a, 'Q1'), {
        'id': 'Q1',
        'name': 'Q1',
        'text': 'Motorschütz',
      });
      expect(klemme(a, 'Q2'), {'id': 'Q2'});
    });

    test('ohne Liste bleiben die Klemmen, wie sie sind', () {
      final a = ruf('namen', [
        {'typ': 'logo'},
      ]) as Map<String, Object?>;
      expect(klemme(a, 'I1'), {'id': 'I1', 'art': 'taster_schliesser'});
    });
  });
}
