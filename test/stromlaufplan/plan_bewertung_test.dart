// Die Aufgabenprüfung und die Teillösungen des Stromlaufplans über QuickJS:
// Jeder Prüfpunkt hat einen Fall, der aus einem der Beispiele aus Ticket 03
// mit genau einem absichtlichen Fehler gebaut ist; die drei Beispiele selbst
// bestehen die Prüfung.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/core/json/json_lesen.dart';
import 'package:elektro/features/stromlaufplan/data/js_plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bericht.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_bewertung.dart';
import 'package:elektro/features/stromlaufplan/domain/plan_pruefkern.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplan.dart';
import 'package:elektro/features/stromlaufplan/domain/stromlaufplanaufgabe.dart';
import 'package:test/test.dart';

import '../support/plan_editor_zugriff.dart';
import 'schaltungen.dart';

const _beispiele = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];

String _lies(String pfad) => File(pfad).readAsStringSync();

Map<String, Object?> _json(String beispiel) => (jsonDecode(
  _lies('test/stromlaufplan/beispiele/$beispiel/aufgabe.json'),
) as Map).cast<String, Object?>();

Map<String, Object?> _loesung(String beispiel, String name) => (jsonDecode(
  _lies('test/stromlaufplan/beispiele/$beispiel/loesungen/$name.json'),
) as Map).cast<String, Object?>();

Stromlaufplanaufgabe _aufgabe(Map<String, Object?> json) =>
    Stromlaufplanaufgabe.ausJson(JsonObjekt.von(json, 'Aufgabe'));

/// Das Beispiel mit einer Änderung am JSON.
Stromlaufplanaufgabe _mit(
  String beispiel,
  void Function(Map<String, Object?> json) aendere,
) {
  final json = _json(beispiel);
  aendere(json);
  return _aufgabe(json);
}

List<Map<String, Object?>> _zeilen(Map<String, Object?> json) =>
    (json['anforderungen'] as List).cast<Map<String, Object?>>();

Map<String, Object?> _zeile(Map<String, Object?> json, String id) =>
    _zeilen(json).firstWhere((z) => z['id'] == id);

Map<String, Object?> _betriebsmittel(Map<String, Object?> json, String kz) =>
    (json['betriebsmittel'] as List).cast<Map<String, Object?>>().firstWhere(
      (b) => b['kennzeichen'] == kz,
    );

/// Ein Plan mit einem Bauteil, dessen Typ es nicht gibt.
Map<String, Object?> _mitUnbekanntemBauteil(Map<String, Object?> plan) => {
  ...plan,
  'bauteile': [
    ...(plan['bauteile'] as List),
    {'id': 'BX', 'typ': 'gibt_es_nicht', 'x': 0, 'y': 0},
  ],
};

/// Der Kern, wie das Plugin ihn braucht, aber ohne die statische Prüfung der
/// Aufgabe und der Pläne: Für die zu große Aufgabe, deren Plan keine Formregel
/// einhält, zählt nur, was die Suche mit dem Budget macht.
class _OhneStatischePruefung implements StromlaufplanPruefkern {
  final StromlaufplanPruefkern _kern;

  _OhneStatischePruefung(this._kern);

  @override
  List<String> aufgabeFehler(Stromlaufplanaufgabe aufgabe) => const [];

  @override
  List<String> offeneEntscheidungen(Stromlaufplanaufgabe aufgabe) => const [];

  @override
  List<String> schaltungsfehler(
    Stromlaufplanaufgabe aufgabe,
    Stromlaufplan schaltung,
  ) => const [];

  @override
  String? editorLadefehler(Stromlaufplan schaltung) => null;

  @override
  Set<String> steigende(Stromlaufplanaufgabe aufgabe, String ausdruck) =>
      _kern.steigende(aufgabe, ausdruck);

  @override
  List<PlanBericht?> bewerteBegrenzt(
    Stromlaufplanaufgabe aufgabe,
    List<Stromlaufplan> plaene, {
    required int hoechstZustaende,
  }) => _kern.bewerteBegrenzt(
    aufgabe,
    plaene,
    hoechstZustaende: hoechstZustaende,
  );

  @override
  List<PlanOhneHauptsymbol> teilloesungsplaene(Stromlaufplanaufgabe aufgabe) =>
      _kern.teilloesungsplaene(aufgabe);

  @override
  dynamic noSuchMethod(Invocation aufruf) =>
      throw UnsupportedError('${aufruf.memberName} wird hier nicht gebraucht.');
}

/// Eine Aufgabe, deren Suche zu groß ist: fünf Setz- und fünf Rückschalter und
/// fünf Haltekreise (Schütze, die sich über einen eigenen Kontakt halten). Die
/// Beispiele haben bis zu 38 Zustände, diese Aufgabe 3125 (in QuickJS gut 4 s
/// ohne Budget; `messung_suche_test.dart` misst dasselbe).
Stromlaufplanaufgabe _zuGrosseAufgabe() {
  const setz = 5;
  const rueck = 5;
  const haltekreise = 5;
  final bauteile = <Map<String, Object?>>[
    {
      'id': 'L1',
      'typ': 'schiene',
      'leiter': 'L1',
      'x': 3000,
      'y': 200,
      'laenge': 10,
    },
    {
      'id': 'N',
      'typ': 'schiene',
      'leiter': 'N',
      'x': 3000,
      'y': 250,
      'laenge': 10,
    },
  ];
  final leitungen = <Map<String, Object?>>[];
  var nr = 0;
  void teil(String id, String typ, String bmk) =>
      bauteile.add({'id': id, 'typ': typ, 'bmk': bmk, 'x': 100 * nr++, 'y': 0});
  void draht(String von, String nach) => leitungen.add({
    'id': 'W${leitungen.length + 1}',
    'von': von,
    'nach': nach,
  });
  for (var j = 0; j < haltekreise; j++) {
    final s = 'S${1 + j % setz}';
    final r = 'R${1 + (j + j ~/ setz) % rueck}';
    final k = 'Q${j + 1}';
    teil('S$j', 'schalter_s', s);
    teil('R$j', 'schalter_oe', r);
    teil('K$j', 'schliesser', k);
    teil('A$j', 'spule', k);
    if (j.isEven) {
      draht('L1', 'R$j.o');
      draht('R$j.u', 'S$j.o');
      draht('R$j.u', 'K$j.o');
      draht('S$j.u', 'A$j.o');
      draht('K$j.u', 'A$j.o');
    } else {
      draht('L1', 'S$j.o');
      draht('L1', 'K$j.o');
      draht('K$j.u', 'R$j.o');
      draht('R$j.u', 'S$j.u');
      draht('S$j.u', 'A$j.o');
    }
    draht('A$j.u', 'N');
  }
  final plan = {'bauteile': bauteile, 'leitungen': leitungen};
  return _aufgabe({
    'titel': 'Zu groß',
    'betriebsmittel': [
      for (var i = 1; i <= setz; i++) {'kennzeichen': 'S$i', 'art': 'schalter'},
      for (var i = 1; i <= rueck; i++)
        {'kennzeichen': 'R$i', 'art': 'schalter'},
      for (var j = 1; j <= haltekreise; j++)
        {'kennzeichen': 'Q$j', 'art': 'schuetz'},
    ],
    'anforderungen': [
      {
        'id': 'ks',
        'art': 'immer',
        'ausdruck': 'nicht kurzschluss',
        'punkte': 1,
      },
      {'id': 'q', 'art': 'erreichbar', 'ausdruck': 'Q1', 'punkte': 1},
    ],
    'anzeige': {'feedback': true, 'musterloesung': false, 'export': false},
    'ausgangsstellung': {'bauteile': [], 'leitungen': []},
    'musterloesung': plan,
  });
}

void main() {
  late JsStromlaufplanPruefkern kern;
  late PlanBewertung bewertung;

  setUpAll(() async {
    kern = await JsStromlaufplanPruefkern.laden();
    bewertung = PlanBewertung(kern);
  });
  tearDownAll(() => kern.freigeben());

  /// Die Meldungen der Prüfung einer Beispielaufgabe mit einer Änderung.
  List<String> meldungen(
    String beispiel,
    void Function(Map<String, Object?> json) aendere,
  ) => bewertung.pruefeAufgabe(_mit(beispiel, aendere));

  group('pruefeAufgabe: die Beispiele', () {
    for (final beispiel in _beispiele) {
      test('$beispiel besteht die Prüfung', () {
        final aufgabe = _aufgabe(_json(beispiel));
        expect(bewertung.pruefeAufgabe(aufgabe), isEmpty);
        expect(bewertung.tatsachen(aufgabe), isEmpty);
      });
    }
  });

  group('pruefeAufgabe: Anforderungen', () {
    test('die Id „stabil“ ist reserviert', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => _zeile(j, 'meldung')['id'] = 'stabil',
      );
      expect(m, [
        'Die Id „stabil“ ist für die eingebaute Anforderung reserviert.',
      ]);
    });

    test('eine doppelte Id wird genannt', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => _zeile(j, 'motor')['id'] = 'meldung',
      );
      expect(m, hasLength(1));
      expect(m.single, allOf(contains('meldung'), contains('mehreren')));
    });

    test('eine unbekannte Voraussetzung wird genannt', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => _zeile(j, 'meldung')['setzt_voraus'] = ['gibt_es_nicht'],
      );
      expect(m, hasLength(1));
      expect(
        m.single,
        contains('Die Voraussetzung gibt_es_nicht gibt es nicht'),
      );
    });

    test('mehr als zehn Betätigungen und Schutzorgane sind zu viel', () {
      final m = meldungen('selbsthaltung', (j) {
        (j['betriebsmittel'] as List).addAll([
          for (var i = 1; i <= 8; i++) {'kennzeichen': 'T$i', 'art': 'taster'},
        ]);
      });
      expect(m, hasLength(1));
      expect(m.single, contains('Mehr als 10 Betätigungen und Schutzorgane'));
    });
  });

  group('pruefeAufgabe: Plan, den der Editor nicht laden kann', () {
    /// Zwei Leitungen, die nur einander als Ende nennen: Der Kern liest sie,
    /// aber der Editor kann sie nicht verlegen.
    void haengeUnverlegbareAn(Map<String, Object?> plan) {
      final bauteil = (plan['bauteile'] as List).cast<Map>().first;
      (plan['leitungen'] as List).addAll([
        {'id': 'zz1', 'von': 'zz2', 'nach': '${bauteil['id']}'},
        {'id': 'zz2', 'von': 'zz1', 'nach': '${bauteil['id']}'},
      ]);
    }

    for (final feld in ['musterloesung', 'ausgangsstellung']) {
      test('$feld: die Prüfung nennt den Satz des Editors', () {
        final m = meldungen(
          'selbsthaltung',
          (j) => haengeUnverlegbareAn((j[feld] as Map).cast<String, Object?>()),
        );
        expect(
          m,
          contains(
            allOf(
              contains(
                feld == 'musterloesung' ? 'Die Musterlösung' : 'Die Vorgabe',
              ),
              contains('im Editor nicht laden'),
              contains('nennen nur einander als Ende'),
            ),
          ),
        );
      });
    }

    test('die Beispiele laden im Editor', () {
      for (final beispiel in _beispiele) {
        final aufgabe = _aufgabe(_json(beispiel));
        expect(
          bewertung.editorProbleme(
            vorgabe: aufgabe.ausgangsstellung,
            muster: aufgabe.musterloesung,
          ),
          isEmpty,
          reason: beispiel,
        );
      }
    });
  });

  group('pruefeAufgabe: Formzeilen', () {
    test('eine unbekannte Regel wird genannt', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => _zeile(j, 'form_absicherung')['regel'] = 'erfunden',
      );
      expect(m, hasLength(1));
      expect(m.single, contains('Die Regel „erfunden“ gibt es nicht'));
    });

    test(
      'Punkte für eine Regel, die der Editor selbst erfüllt, sind geschenkt',
      () {
        final m = meldungen('selbsthaltung', (j) {
          (_zeilen(j)).add({
            'id': 'form_strompfade',
            'art': 'form',
            'regel': 'strompfade',
            'punkte': 1,
            'setzt_voraus': ['laeuft'],
          });
        });
        expect(m, hasLength(1));
        expect(m.single, contains('Stufe „automatisch“'));
      },
    );

    test('eine Formzeile als Voraussetzung ist nicht erlaubt', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => _zeile(j, 'meldung')['setzt_voraus'] = ['form_kennzeichen'],
      );
      expect(m, hasLength(1));
      expect(m.single, contains('Formregeln lassen sich nicht voraussetzen'));
    });

    test('eine Musterlösung mit Formverstoß wird genannt', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => j['musterloesung'] = _loesung(
          'selbsthaltung',
          'beschriftung-falsch',
        ),
      );
      expect(m, isNotEmpty);
      expect(
        m,
        everyElement(contains('Die Musterlösung verstößt gegen die Regel')),
      );
    });
  });

  group('pruefeAufgabe: Anzeige, Vorgabe, Musterlösung', () {
    for (final schalter in ['feedback', 'musterloesung', 'export']) {
      test('anzeige.$schalter muss entschieden sein', () {
        final m = meldungen(
          'selbsthaltung',
          (j) => (j['anzeige'] as Map).remove(schalter),
        );
        expect(m, [
          'anzeige.$schalter fehlt (true oder false – entscheidet die Lehrkraft).',
        ]);
      });
    }

    test('ohne Vorgabe', () {
      final m = meldungen('selbsthaltung', (j) => j.remove('ausgangsstellung'));
      expect(m, [
        'Keine Vorgabe hinterlegt (leer ist { "bauteile": [], "leitungen": [] }).',
      ]);
    });

    group('gesperrte Vorgabe', () {
      void sperre(Map<String, Object?> j, {void Function(Map)? vorgabe}) {
        j['vorgabe_gesperrt'] = true;
        final v = (j['ausgangsstellung'] as Map).cast<String, Object?>();
        (v['bauteile'] as List).add({
          'id': 'B99',
          'typ': 'leuchte',
          'x': 300,
          'y': 400,
          'bmk': 'H1',
        });
        vorgabe?.call(v);
      }

      test(
        'ein Teil der Vorgabe, das in der Musterlösung fehlt, wird genannt',
        () {
          final m = meldungen('selbsthaltung', sperre);
          expect(m, hasLength(1));
          expect(m.single, contains('Leuchte H1'));
          expect(m.single, contains('Musterlösung'));
        },
      );

      test(
        'eine Leitung der Vorgabe, die in der Musterlösung fehlt, wird genannt',
        () {
          final m = meldungen(
            'selbsthaltung',
            (j) => sperre(
              j,
              vorgabe: (v) => (v['leitungen'] as List).add({
                'id': 'V99',
                'punkte': [
                  [300, 400],
                  [300, 440],
                ],
              }),
            ),
          );
          expect(m.single, contains('Leuchte H1'));
          expect(m.single, contains('Leitung'));
        },
      );

      test('ohne Sperre ist dieselbe Vorgabe in Ordnung', () {
        final m = meldungen('selbsthaltung', (j) {
          sperre(j);
          j['vorgabe_gesperrt'] = false;
        });
        expect(m, isNot(anyElement(contains('H1'))));
      });

      test('eine Vorgabe, die in der Musterlösung steckt, ist in Ordnung', () {
        expect(
          meldungen('selbsthaltung', (j) => j['vorgabe_gesperrt'] = true),
          isEmpty,
        );
      });
    });

    test('ohne Musterlösung', () {
      final m = meldungen('selbsthaltung', (j) => j.remove('musterloesung'));
      expect(m, ['Keine Musterlösung hinterlegt.']);
    });

    test('eine ungültige Vorgabe', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => j['ausgangsstellung'] = _mitUnbekanntemBauteil(
          (j['ausgangsstellung'] as Map).cast(),
        ),
      );
      expect(m, hasLength(1));
      expect(m.single, startsWith('Vorgabe ungültig:'));
    });

    test('eine ungültige Musterlösung', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => j['musterloesung'] = _mitUnbekanntemBauteil(
          (j['musterloesung'] as Map).cast(),
        ),
      );
      expect(m, isNotEmpty);
      expect(m.first, contains('Musterlösung'));
    });
  });

  group('pruefeAufgabe: Punkte', () {
    test('der leere Plan bekommt Punkte', () {
      // „kein_kurzschluss“ ohne Voraussetzung gilt auch ohne Bauteile. Die
      // Vorgabe dieser Aufgabe ist ebenfalls leer und bekommt sie mit, ebenso
      // die Musterlösung ohne Leitungen.
      final m = meldungen(
        'wendeschuetz',
        (j) => _zeile(j, 'kein_kurzschluss').remove('setzt_voraus'),
      );
      expect(m, hasLength(3));
      expect(
        m.first,
        startsWith(
          'Der leere Plan (kein Bauteil) bekommt 2 Punkte (kein_kurzschluss).',
        ),
      );
      expect(
        m[1],
        startsWith('Die Musterlösung ohne Leitungen bekommt 2 Punkte'),
      );
      expect(m.last, startsWith('Die unveränderte Vorgabe bekommt 2 Punkte'));
    });

    test('die unveränderte Vorgabe bekommt Punkte', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => j['ausgangsstellung'] = j['musterloesung'],
      );
      expect(m, hasLength(1));
      expect(
        m.single,
        startsWith('Die unveränderte Vorgabe bekommt 25 Punkte'),
      );
    });

    test('die Musterlösung ohne Leitungen bekommt Punkte', () {
      // Ohne „setzt_voraus“ auf eine Anforderung, die nur ein verdrahteter
      // Plan erfüllt, verdienen Symbole ohne Leitungen Punkte (Aufgabe des
      // Reviews: fünf Zeilen ohne Voraussetzung).
      final m = meldungen('wendeschuetz', (j) {
        for (final id in [
          'ausschalten',
          'verriegelt',
          'kein_kurzschluss',
          'nur_auf_befehl',
          'aus_oeffner',
        ]) {
          _zeile(j, id).remove('setzt_voraus');
        }
      });
      final ohneLeitungen = m.where(
        (t) => t.startsWith('Die Musterlösung ohne Leitungen bekommt'),
      );
      expect(ohneLeitungen, hasLength(1));
      expect(ohneLeitungen.single, contains('Voraussetzung'));
    });

    test('die Musterlösung erreicht nicht alle Punkte', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => j['musterloesung'] = _loesung(
          'selbsthaltung',
          'ohne-selbsthaltung',
        ),
      );
      expect(m, hasLength(1));
      expect(
        m.single,
        startsWith('Musterlösung erreicht nur 22/25 (selbsthaltung'),
      );
    });
  });

  group('pruefeAufgabe: Gegenproben', () {
    Map<String, Object?> gegenprobe(Map<String, Object?> json, String name) =>
        (json['gegenproben'] as List).cast<Map<String, Object?>>().firstWhere(
          (g) => g['name'] == name,
        );

    test('Gegenproben mit genau den festgelegten Punkten bestehen', () {
      final m = meldungen('selbsthaltung', (j) {
        gegenprobe(j, 'ohne Selbsthaltung')['punkte'] = 22;
        gegenprobe(j, 'Steuerstromkreis ohne Sicherung')['punkte'] = 23;
      });
      expect(m, isEmpty);
    });

    test('eine Gegenprobe mit anderen Punkten wird genannt', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => gegenprobe(j, 'ohne Selbsthaltung')['punkte'] = 18,
      );
      expect(m, hasLength(1));
      expect(
        m.single,
        startsWith(
          'Die Gegenprobe „ohne Selbsthaltung“ bekommt 22 Punkte, die Lehrkraft hat 18 Punkte festgelegt.',
        ),
      );
    });

    test('eine ungültige Gegenprobe wird genannt', () {
      final m = meldungen('selbsthaltung', (j) {
        final g = gegenprobe(j, 'ohne Selbsthaltung');
        g['schaltung'] = _mitUnbekanntemBauteil((g['schaltung'] as Map).cast());
        g['punkte'] = 0;
      });
      expect(m, hasLength(1));
      expect(
        m.single,
        startsWith('Die Gegenprobe „ohne Selbsthaltung“ ist ungültig:'),
      );
    });
  });

  group('pruefeAufgabe: Anlaufregel', () {
    test('eine Leuchte ohne Entscheidung wird genannt', () {
      final m = meldungen(
        'selbsthaltung',
        (j) => _betriebsmittel(j, 'P1').remove('anlaufschutz'),
      );
      expect(m, hasLength(1));
      expect(
        m.single,
        startsWith('P1: Keine Anforderung „läuft nur mit Befehl an“'),
      );
    });

    test('ein Motor ohne Entscheidung wird genannt', () {
      final m = meldungen(
        'stern-dreieck',
        (j) => _betriebsmittel(j, 'M1').remove('anlaufschutz'),
      );
      expect(m, hasLength(1));
      expect(
        m.single,
        startsWith('M1: Keine Anforderung „läuft nur mit Befehl an“'),
      );
    });

    test('eine Anforderung mit steigt() erfüllt sie', () {
      final m = meldungen('wendeschuetz', (j) {
        _betriebsmittel(j, 'M1').remove('anlaufschutz');
        _zeilen(j).add({
          'id': 'motor_nur_auf_befehl',
          'art': 'immer',
          'ausdruck': 'steigt(M1) -> Q1 oder Q2',
          'punkte': 0,
          'kategorie': 'sicherheit',
          'setzt_voraus': ['laeuft'],
        });
      });
      expect(m, isEmpty);
    });

    test('ein Schutzorgan braucht sie nicht', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final schutz = aufgabe.betriebsmittel.where(
        (b) => b.art == 'motorschutzrelais',
      );
      expect(schutz, isNotEmpty);
      expect(schutz.single.anlaufschutz, isNull);
      expect(bewertung.pruefeAufgabe(aufgabe), isEmpty);
    });
  });

  group('tatsachen', () {
    test('keine Anforderung der Kategorie Sicherheit ist eine Tatsache, kein Fehler', () {
      final aufgabe = _mit('selbsthaltung', (j) {
        for (final z in _zeilen(j)) {
          if (z['kategorie'] == 'sicherheit') z['kategorie'] = 'funktion';
        }
      });
      expect(bewertung.pruefeAufgabe(aufgabe), isEmpty);
      final tatsachen = bewertung.tatsachen(aufgabe);
      expect(tatsachen, hasLength(1));
      expect(
        tatsachen.single,
        startsWith('Keine Anforderung der Kategorie „Sicherheit“'),
      );
    });
  });

  group('tatsachen: Quellen', () {
    Stromlaufplanaufgabe mitTastern(int zusaetzlich) =>
        _mit('selbsthaltung', (j) {
          (j['betriebsmittel'] as List).addAll([
            for (var i = 0; i < zusaetzlich; i++)
              {'kennzeichen': 'T$i', 'art': 'taster', 'text': 'Taster $i'},
          ]);
        });

    String? quellenTatsache(Stromlaufplanaufgabe a) =>
        bewertung.tatsachen(a).where((t) => t.contains('Quellen')).firstOrNull;

    test('ab 8 Quellen nennt die Prüfung Zahl und Reserve', () {
      final n = kern.quellenZahl(_aufgabe(_json('selbsthaltung'))).belegt;
      final aufgabe = mitTastern(8 - n);
      final satz = quellenTatsache(aufgabe);
      expect(satz, isNotNull);
      expect(satz, contains('8 von höchstens 10'));
      expect(satz, contains('Reserve von 2'));
    });

    test('bei der Obergrenze ist keine Reserve mehr da', () {
      final n = kern.quellenZahl(_aufgabe(_json('selbsthaltung'))).belegt;
      final satz = quellenTatsache(mitTastern(10 - n));
      expect(satz, contains('10 von höchstens 10'));
      expect(satz, contains('keine Reserve'));
    });

    test('unter 8 Quellen sagt die Prüfung nichts dazu', () {
      final n = kern.quellenZahl(_aufgabe(_json('selbsthaltung'))).belegt;
      expect(quellenTatsache(mitTastern(7 - n)), isNull);
    });
  });

  group('Aufgabe zu groß', () {
    test(
      'die Suche bricht beim Budget ab und die Prüfung sagt, was zu tun ist',
      () {
        final aufgabe = _zuGrosseAufgabe();
        final eigene = PlanBewertung(_OhneStatischePruefung(kern));
        final m = eigene.pruefeAufgabe(aufgabe);
        expect(m, hasLength(1));
        expect(
          m.single,
          allOf(
            startsWith('Die Musterlösung ist zu groß zum Prüfen'),
            contains('mehr als $hoechstZustaendeDerPruefung Zustände'),
            contains('weniger Betätigungen und Schutzorgane'),
            contains('weniger Haltekreise'),
          ),
        );
      },
    );

    test(
      'dieselbe Aufgabe ohne Budget wäre gültig und größer als das Budget',
      () {
        final aufgabe = _zuGrosseAufgabe();
        final bericht = kern.bewerte(aufgabe, [aufgabe.musterloesung!]).single;
        expect(bericht.gueltig, isTrue);
        expect(bericht.zustaende, greaterThan(hoechstZustaendeDerPruefung));
      },
    );

    test(
      'begrenzt bewertet: fertige Suchen liefern ihren Bericht, zu große null',
      () {
        final aufgabe = _zuGrosseAufgabe();
        final berichte = kern.bewerteBegrenzt(aufgabe, [
          Stromlaufplan.leer,
          aufgabe.musterloesung!,
        ], hoechstZustaende: 200);
        expect(berichte[0], isNotNull);
        expect(berichte[0]!.punkte, 1);
        expect(berichte[1], isNull);
      },
    );

    test('begrenzt bewertet ist auch ein Plan mit einem zu großen Schritt '
        'null', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final plan = Stromlaufplan.ausJson(
        JsonObjekt.von(
          Relaisschaltung([
            for (var i = 1; i <= 6; i++) ...[
              'A$i = S9 & !B$i',
              'B$i = S9 & !A$i',
            ],
          ]).plan,
          'Plan',
        ),
      );
      expect(kern.bewerteBegrenzt(aufgabe, [plan], hoechstZustaende: 5000), [
        isNull,
      ]);
      expect(kern.bewerte(aufgabe, [plan]).single.zuGrossZumPruefen, isTrue);
    });
  });

  group('Sperre der Vorgabe', () {
    test('fest ändert weder Punkte noch Bericht', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      for (final name in ['muster', 'ohne-selbsthaltung']) {
        Stromlaufplan plan({required bool fest}) {
          final json = jsonDecode(
            jsonEncode(_loesung('selbsthaltung', name)),
          ) as Map<String, Object?>;
          if (fest) {
            for (final x in [
              ...json['bauteile'] as List,
              ...json['leitungen'] as List,
            ]) {
              (x as Map)['fest'] = true;
            }
          }
          return Stromlaufplan.ausJson(JsonObjekt.von(json, 'Plan'));
        }

        final frei = kern.bewerte(aufgabe, [plan(fest: false)]).single;
        final fest = kern.bewerte(aufgabe, [plan(fest: true)]).single;
        expect(fest.punkte, frei.punkte, reason: name);
        expect(berichtText(fest), berichtText(frei), reason: name);
      }
    });
  });

  group('teilloesungen', () {
    // Punkte der Musterlösung ohne das Hauptsymbol des Betriebsmittels, als
    // Tatsache festgehalten; die Beispielaufgaben sind die Messlatte.
    const erwartet = {
      'selbsthaltung': {'Q1': 0, 'P1': 24, 'M1': 0},
      'wendeschuetz': {'Q1': 0, 'Q2': 1, 'M1': 0},
      'stern-dreieck': {'Q1': 0, 'Q2': 5, 'Q3': 5, 'K1': 19, 'M1': 0},
      'wendeschuetz-logo': {'Q1': 0, 'Q2': 1, 'M1': 0},
    };
    const hoechst = {
      'selbsthaltung': 25,
      'wendeschuetz': 30,
      'stern-dreieck': 30,
      'wendeschuetz-logo': 30,
    };

    for (final MapEntry(key: beispiel, value: punkte) in erwartet.entries) {
      test(
        '$beispiel: je Schütz, Zeitrelais, Leuchte und Motor eine Teillösung',
        () {
          final aufgabe = _aufgabe(_json(beispiel));
          final t = bewertung.teilloesungen(aufgabe);
          expect({for (final x in t) x.kennzeichen: x.punkte}, punkte);
          for (final x in t) {
            expect(x.hoechstpunkte, hoechst[beispiel]);
          }
        },
      );
    }

    test('die Teillösung hat das Hauptsymbol nicht mehr und sonst alles', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final muster = aufgabe.musterloesung!;
      final t = bewertung.teilloesungen(aufgabe);
      final ohneSchuetz = t.firstWhere((x) => x.kennzeichen == 'Q1').plan;
      expect(ohneSchuetz.bauteile, hasLength(muster.bauteile.length - 1));
      expect(ohneSchuetz.leitungen, muster.leitungen);
      // Die Spule ist das Hauptsymbol; ihre Kontakte bleiben.
      expect(ohneSchuetz.bauteile.where((b) => b['typ'] == 'spule'), isEmpty);
      expect(ohneSchuetz.bauteile.where((b) => b['bmk'] == 'Q1'), isNotEmpty);
      final ohneLeuchte = t.firstWhere((x) => x.kennzeichen == 'P1').plan;
      expect(ohneLeuchte.bauteile.where((b) => b['typ'] == 'leuchte'), isEmpty);
    });

    test('die Aufgabe des Skills mit von und nach gibt dieselben Tatsachen wie '
        'nach dem Gang durch den Editor', () async {
      final text = _lies(
        'skills/elektro-stromlaufplanaufgabe/references/format.md',
      ).replaceAll('\r\n', '\n');
      final anfang = text.indexOf('```json\n') + '```json\n'.length;
      final json = (jsonDecode(
        text.substring(anfang, text.indexOf('```', anfang)),
      ) as Map).cast<String, Object?>();
      expect(
        (json['musterloesung'] as Map)['leitungen'] as List,
        contains(containsPair('von', 'B9.u1')),
        reason: 'das Beispiel schreibt Leitungen mit von und nach',
      );
      Map<String, int> fakten(Map<String, Object?> j) => {
        for (final t in bewertung.teilloesungen(_aufgabe(j)))
          t.kennzeichen: t.punkte,
      };

      final editor = await PlanEditorZugriff.laden();
      addTearDown(editor.freigeben);
      editor.ausfuehren('''
globalThis.T = { rund: function (s) {
  const m = new PlanModell({});
  if (!m.lade(s)) throw new Error('Der Editor lädt den Plan nicht.');
  return m.schaltung();
} };
''');
      final imEditor = {
        ...json,
        'musterloesung': editor.rufe('T.rund', [json['musterloesung']]),
      };

      final direkt = fakten(json);
      expect(direkt, fakten(imEditor));
      expect(direkt.values, contains(greaterThan(0)));
    });

    test('angerechnet nennt die Anforderungen mit Punkten', () {
      final t = bewertung
          .teilloesungen(_aufgabe(_json('selbsthaltung')))
          .firstWhere((x) => x.kennzeichen == 'P1');
      // Ohne die Leuchte fehlt nur die Anforderung „meldung“ (1 Punkt).
      expect(t.angerechnet, isNot(contains('meldung')));
      expect(
        t.angerechnet,
        containsAll(['einschalten', 'selbsthaltung', 'form_kennzeichen']),
      );
      expect(t.punkte, 24);
    });

    test(
      'die Beschreibung nennt das Betriebsmittel in der Sprache der Lehrkraft',
      () {
        final t = bewertung.teilloesungen(_aufgabe(_json('selbsthaltung')));
        expect(
          t.firstWhere((x) => x.kennzeichen == 'Q1').beschreibung,
          'Q1 (Motorschütz): Das Hauptsymbol fehlt, der Rest der Musterlösung ist gebaut.',
        );
      },
    );

    test('ohne Musterlösung oder mit fehlerhafter Aufgabe gibt es keine', () {
      expect(
        bewertung.teilloesungen(
          _mit('selbsthaltung', (j) => j.remove('musterloesung')),
        ),
        isEmpty,
      );
      expect(
        bewertung.teilloesungen(
          _mit(
            'selbsthaltung',
            (j) => _zeile(j, 'meldung')['setzt_voraus'] = ['gibt_es_nicht'],
          ),
        ),
        isEmpty,
      );
    });
  });

  group('berichtText', () {
    test('die Musterlösung: alle Zeilen erfüllt', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final bericht = kern.bewerte(aufgabe, [aufgabe.musterloesung!]).single;
      final text = berichtText(bericht);
      expect(text, startsWith('25 von 25 Punkten'));
      expect(text, contains('✓ Mit S1 wird das Schütz Q1 eingeschaltet'));
      expect(text, isNot(contains('✗')));
    });

    test('eine verletzte Anforderung zeigt ihr Gegenbeispiel', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final bericht = kern.bewerte(aufgabe, [
        Stromlaufplan.ausJson(
          JsonObjekt.von(
            _loesung('selbsthaltung', 'ohne-selbsthaltung'),
            'Plan',
          ),
        ),
      ]).single;
      final text = berichtText(bericht);
      expect(text, startsWith('22 von 25 Punkten'));
      expect(
        text,
        contains('✗ Q1 bleibt eingeschaltet, wenn S1 losgelassen wird. (0/3)'),
      );
      expect(text, contains('        0. '));
    });

    test('eine Formzeile zeigt ihre Verstöße', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final bericht = kern.bewerte(aufgabe, [
        Stromlaufplan.ausJson(
          JsonObjekt.von(
            _loesung('selbsthaltung', 'beschriftung-falsch'),
            'Plan',
          ),
        ),
      ]).single;
      final text = berichtText(bericht);
      expect(text, startsWith('20 von 25 Punkten'));
      expect(text, contains('        - '));
    });

    test('ein schwingender Plan zeigt nur „stabil“', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final bericht = kern.bewerte(aufgabe, [
        Stromlaufplan.ausJson(
          JsonObjekt.von(_loesung('selbsthaltung', 'flattert'), 'Plan'),
        ),
      ]).single;
      final text = berichtText(bericht);
      expect(text, startsWith('0 von 25 Punkten'));
      expect(
        text,
        contains('✗ Die Schaltung schwingt, es gibt 0 Punkte: Q1 schaltet'),
      );
      expect(text, contains('schwingt: Q1'));
      expect(text, isNot(contains('einschalten')));
    });

    test('ein einziger Zustand heißt „1 Zustand“', () {
      final bericht = kern.bewerte(_aufgabe(_json('selbsthaltung')), [
        Stromlaufplan.leer,
      ]).single;
      expect(bericht.zustaende, 1);
      expect(berichtText(bericht), contains('[1 Zustand]'));
    });

    test('ein fehlendes Betriebsmittel steht nur in den Zeilen', () {
      final bericht = kern.bewerte(_aufgabe(_json('selbsthaltung')), [
        Stromlaufplan.leer,
      ]).single;
      expect(bericht.hinweise, contains('S0 fehlt im Plan.'));
      final text = berichtText(bericht);
      expect(text, contains('fehlt im Plan: '));
      expect(text, isNot(contains('Hinweis: S0 fehlt im Plan.')));
    });

    test('ein unbekannter Name im Ausdruck nennt den nächsten Schritt', () {
      final fehler = bewertung.pruefeAufgabe(
        _mit(
          'selbsthaltung',
          (j) => _zeile(j, 'einschalten')['ausdruck'] = 'S9 -> Q1',
        ),
      );
      expect(fehler.single, contains('Unbekannter Name „S9“'));
      expect(fehler.single, contains('unter „betriebsmittel“ ein'));
    });

    test('ein ungültiger Plan nennt die Fehler', () {
      final aufgabe = _aufgabe(_json('selbsthaltung'));
      final bericht = kern.bewerte(aufgabe, [
        Stromlaufplan.ausJson(
          JsonObjekt.von(
            _mitUnbekanntemBauteil(_loesung('selbsthaltung', 'muster')),
            'Plan',
          ),
        ),
      ]).single;
      expect(berichtText(bericht), startsWith('Plan ungültig:\n  '));
    });
  });
}
