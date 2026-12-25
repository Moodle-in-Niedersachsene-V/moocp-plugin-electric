// `PlanPruef.vergleiche`: Zwei Pläne derselben Aufgabe im Verhalten
// vergleichen. Gleiche Pläne, auch anders gezeichnet, sind gleich; bei jedem
// falschen Beispiel gegen die Musterlösung liefert der Vergleich einen Ablauf,
// der im Simulationskern nachgespielt den Unterschied zeigt; wo die Suche die
// Grenze erreicht, ist das Ergebnis unbestimmt und nie gleich.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/plan_kern_zugriff.dart';
import '../support/plan_pruef_zugriff.dart';

const _beispiele = [
  'selbsthaltung',
  'wendeschuetz',
  'stern-dreieck',
  'wendeschuetz-logo',
];

/// Die Lösungen, die sich nur in der Form von der Musterlösung unterscheiden:
/// Sie verhalten sich wie sie. Mit LOGO! gehört auch ein anderes Programm mit
/// demselben Verhalten dazu.
const _gleichImVerhalten = {
  'selbsthaltung': {'ohne-sicherung'},
  'wendeschuetz': {'ohne-sicherung'},
  'stern-dreieck': {'ohne-sicherung'},
  'wendeschuetz-logo': {
    'ohne-sicherung',
    'anders-richtig',
    'aus-in-der-liste-als-schliesser',
    'beschriftung-falsch',
  },
};

void main() {
  late PlanKernZugriff kern;

  setUpAll(() async => kern = await ladePruefKern());
  tearDownAll(() => kern.freigeben());

  Map<String, Object?> vergleiche(
    Map<String, Object?> aufgabe,
    Map<String, Object?> a,
    Map<String, Object?> b, [
    Map<String, Object?>? optionen,
  ]) => (kern.rufe('PlanPruef.vergleiche', [aufgabe, a, b, optionen]) as Map)
      .cast();

  List<String> loesungen(String beispiel) => [
    for (final f in Directory(
      'test/stromlaufplan/beispiele/$beispiel/loesungen',
    ).listSync())
      if (f.path.endsWith('.json'))
        f.uri.pathSegments.last.replaceAll('.json', ''),
  ]..sort();

  group('gleich', () {
    for (final beispiel in _beispiele) {
      final aufgabe = beispielAufgabe(beispiel);
      final muster = beispielLoesung(beispiel, 'muster');

      test('$beispiel: ein Plan gleicht sich', () {
        final r = vergleiche(aufgabe, muster, muster);
        expect(r['ergebnis'], 'gleich');
      });

      test('$beispiel: anders gezeichnet ist gleich', () {
        // Listen anders geordnet, Bauteile verschoben und Leitungen
        // umgekehrt: dasselbe Verhalten.
        final q = kopie(muster);
        q['bauteile'] = (q['bauteile'] as List).reversed.toList();
        q['leitungen'] = (q['leitungen'] as List).reversed.toList();
        for (final b in (q['bauteile'] as List).cast<Map>()) {
          b['lage'] = {
            'bmk': [4, 4],
          };
        }
        expect(vergleiche(aufgabe, muster, q)['ergebnis'], 'gleich');
        expect(vergleiche(aufgabe, q, muster)['ergebnis'], 'gleich');
      });
    }

    for (final MapEntry(key: beispiel, value: namen)
        in _gleichImVerhalten.entries) {
      for (final name in namen) {
        test('anders gebaut mit gleichem Verhalten: $beispiel $name', () {
          final r = vergleiche(
            beispielAufgabe(beispiel),
            beispielLoesung(beispiel, 'muster'),
            beispielLoesung(beispiel, name),
          );
          expect(r['ergebnis'], 'gleich');
        });
      }
    }
  });

  group('verschieden', () {
    for (final beispiel in _beispiele) {
      final aufgabe = beispielAufgabe(beispiel);
      final muster = beispielLoesung(beispiel, 'muster');
      for (final name in loesungen(beispiel)) {
        if (name == 'muster') continue;
        if (_gleichImVerhalten[beispiel]!.contains(name)) continue;
        test(
          '$beispiel gegen $name: ein Ablauf, der den Unterschied zeigt',
          () {
            final falsch = beispielLoesung(beispiel, name);
            final r = vergleiche(aufgabe, muster, falsch);
            expect(r['ergebnis'], 'verschieden');
            expect((r['folge'] as List).first, startsWith('Einschalten'));
            expect(r['unterschiede'], isNotEmpty);
            zeigeUnterschied(kern, aufgabe, muster, falsch, r);
            // Dieselbe Frage andersherum.
            final umgekehrt = vergleiche(aufgabe, falsch, muster);
            expect(umgekehrt['ergebnis'], 'verschieden');
            expect(
              (umgekehrt['folge'] as List).length,
              (r['folge'] as List).length,
              reason: 'beide Richtungen finden einen gleich kurzen Ablauf',
            );
          },
        );
      }
    }

    test('eine Betätigung nur im neuen Plan wird so genannt', () {
      final aufgabe = beispielAufgabe('selbsthaltung');
      final muster = beispielLoesung('selbsthaltung', 'muster');
      final falsch = beispielLoesung('selbsthaltung', 'kurzschluss-taster');
      final r = vergleiche(aufgabe, muster, falsch);
      expect((r['folge'] as List).join(' | '), contains('S9 drücken'));
      expect((r['folge'] as List).join(' | '), contains('nur im neuen Plan'));
      final u = vergleiche(aufgabe, falsch, muster);
      expect((u['folge'] as List).join(' | '), contains('nur im bisherigen'));
    });

    test('ein Plan, der nur in einem schwingt, ist verschieden', () {
      final aufgabe = beispielAufgabe('selbsthaltung');
      final r = vergleiche(
        aufgabe,
        beispielLoesung('selbsthaltung', 'muster'),
        beispielLoesung('selbsthaltung', 'flattert'),
      );
      expect(r['ergebnis'], 'verschieden');
      expect(r['neu'], contains('schwingt'));
      expect((r['unterschiede'] as List).single, contains('schwingt'));
    });

    test('Größen, die keine Anforderung liest, zählen mit', () {
      // Die Anforderungen der Aufgabe lesen `spannung(M1)` vielleicht nicht;
      // der Vergleich sieht den überbrückten Pol trotzdem.
      final aufgabe = kopie(beispielAufgabe('selbsthaltung'));
      aufgabe['anforderungen'] = [
        for (final a in (aufgabe['anforderungen'] as List).cast<Map>())
          if (!'${a['ausdruck']}'.contains('spannung')) a,
      ];
      final r = vergleiche(
        aufgabe,
        beispielLoesung('selbsthaltung', 'muster'),
        beispielLoesung('selbsthaltung', 'pol-ueberbrueckt'),
      );
      expect(r['ergebnis'], 'verschieden');
      expect((r['unterschiede'] as List).join(), contains('spannung(M1)'));
    });
  });

  group('unbestimmt', () {
    test('an der Grenze der Zustände, nie gleich', () {
      final aufgabe = beispielAufgabe('stern-dreieck');
      final muster = beispielLoesung('stern-dreieck', 'muster');
      final r = vergleiche(aufgabe, muster, muster, {'grenze': 3});
      expect(r['ergebnis'], 'unbestimmt');
      expect(r['grund'], contains('Grenze'));
    });

    test('ein ungültiger Plan', () {
      final aufgabe = beispielAufgabe('selbsthaltung');
      final muster = beispielLoesung('selbsthaltung', 'muster');
      final kaputt = kopie(muster);
      (kaputt['leitungen'] as List).add({
        'id': 'V99',
        'von': 'gibtEsNicht.o',
        'nach': 'auch.nicht',
      });
      final r = vergleiche(aufgabe, muster, kaputt);
      expect(r['ergebnis'], 'unbestimmt');
      expect(r['grund'], contains('neue Plan ist ungültig'));
    });

    test('eine Aufgabe, die der Kern nicht lesen kann, ist ein Fehler', () {
      final r = vergleiche({'titel': 'x'}, {}, {});
      expect(r['fehler'], isA<String>());
    });
  });
}

/// Spielt den Ablauf von [r] in beiden Plänen im Simulationskern nach: Vor dem
/// letzten Schritt sehen sie dasselbe, danach nicht (oder nur einer schwingt).
/// Ein Schritt, den ein Plan nicht kennt (eine Betätigung, die er nicht hat,
/// das Ablaufen einer Zeit, die dort nicht läuft), bleibt für ihn ohne Wirkung.
void zeigeUnterschied(
  PlanKernZugriff kern,
  Map<String, Object?> aufgabe,
  Map<String, Object?> a,
  Map<String, Object?> b,
  Map<String, Object?> r,
) {
  final quellen = [
    for (final q in r['quellen'] as List) (q as Map).cast<String, Object?>(),
  ];
  String name(Map<String, Object?> q) =>
      (q['kennzeichen'] == '' ? q['bauteil'] : q['kennzeichen']) as String;
  final start = [
    for (final nr in r['start'] as List) name(quellen[(nr as int) - 1]),
  ];
  final ablauf = (r['ablauf'] as List).cast<List>();

  /// Je Schritt (das Einschalten zuerst) die Beobachtung, `null` bei Schwingen.
  List<Map<String, int>?> spiele(Map<String, Object?> plan) {
    final anlage = kern.uebersetze(aufgabe, plan);
    final namen = {
      for (final bm in (anlage['betriebsmittel'] as List).cast<Map>())
        if (bm['abwesend'] != true) bm['kennzeichen'] as String,
    };
    // Was der Plan nicht hat, beobachtet der Test nicht: Es zählt als 0.
    final vorhanden = kopie(aufgabe);
    vorhanden['betriebsmittel'] = [
      for (final bm in (aufgabe['betriebsmittel'] as List).cast<Map>())
        if (namen.contains(bm['kennzeichen'])) bm,
    ];
    final lauf = kern.einschalten(
      anlage,
      betaetigt: {...start.where(namen.contains)},
    );
    final schritte = <Map<String, int>?>[
      lauf.stabil ? beobachtung(lauf, vorhanden, plan) : null,
    ];
    for (final paar in ablauf) {
      if (!lauf.stabil) {
        schritte.add(null);
        continue;
      }
      final q = quellen[(paar[0] as int) - 1];
      final n = name(q);
      if (!namen.contains(n)) {
        schritte.add(schritte.last);
        continue;
      }
      final antwort = switch (q['ort']) {
        'ausg' => lauf.kippe(n, schutz: true),
        'zeit' => lauf.zeit(n),
        _ => lauf.kippe(n),
      };
      schritte.add(
        antwort['fehler'] != null || !lauf.stabil
            ? (lauf.stabil ? schritte.last : null)
            : beobachtung(lauf, vorhanden, plan),
      );
    }
    return schritte;
  }

  final sa = spiele(a);
  final sb = spiele(b);
  expect(sa.length, sb.length);
  final schluessel = {
    for (final s in [...sa, ...sb])
      if (s != null) ...s.keys,
  }.toList()..sort();
  bool gleich(Map<String, int>? x, Map<String, int>? y) =>
      x == null || y == null
      ? x == y
      : jsonEncode([for (final k in schluessel) x[k] ?? 0]) ==
            jsonEncode([for (final k in schluessel) y[k] ?? 0]);
  for (var i = 0; i < sa.length - 1; i++) {
    expect(gleich(sa[i], sb[i]), isTrue, reason: 'Schritt $i ist noch gleich');
  }
  expect(
    gleich(sa.last, sb.last),
    isFalse,
    reason: 'der letzte Schritt zeigt den Unterschied',
  );
}
