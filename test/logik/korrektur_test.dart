// Punkte nach Verhalten und Einzelfehler (ADR 0009): Die Punkte zählen nur, was
// die abgegebene Schaltung tut; hat sie genau einen Fehler, den eine
// Ein-Schritt-Änderung (die Korrektur) behebt, nennt die Rückmeldung ihn, ohne
// die Punkte zu ändern. Der JS-Kern sucht die Korrektur und schreibt die
// Auswertung für die STACK-Frage. Die Gleichheit der Bewertung mit dem
// Maxima-Kern prüft `kern_vergleich_test.dart`, die Abnahme in Maxima
// `abnahme_test.dart`.
import 'dart:convert';
import 'dart:io';

import 'package:elektro/features/logik/data/js_pruefkern.dart';
import 'package:elektro/features/logik/domain/bericht.dart';
import 'package:elektro/features/logik/domain/bewertung.dart';
import 'package:elektro/features/logik/domain/json_lesen.dart';
import 'package:elektro/features/logik/domain/logikaufgabe.dart';
import 'package:elektro/features/logik/domain/schaltung.dart';
import 'package:test/test.dart';

import '../support/kern_zugriff.dart';
import '../support/korrektur_beispiel.dart';
import '../support/steinmuehle_pruefbeispiel.dart';
import '../support/zufall.dart';

Logikaufgabe _aufgabe(Map<String, Object?> j) =>
    Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

Schaltung _schaltung(Map<String, Object?> j) =>
    Schaltung.ausJson(JsonObjekt.von(j, 'Schaltung'));

String _lies(String pfad) => File(pfad).readAsStringSync();

/// Die Aufgabe der Zufallsschaltungen mit drei ihrer Anforderungen: Mit allen
/// sieben erreicht keine Zufallsschaltung durch eine einzige Änderung die volle
/// Punktzahl, mit diesen drei etwa jede dritte der nicht schwingenden.
Map<String, Object?> _leichtere(Map<String, Object?> aufgabe) => {
  ...aufgabe,
  'anforderungen': [
    for (final a in aufgabe['anforderungen']! as List)
      if (['a1', 'a2', 'a7'].contains((a as Map)['id'])) a,
  ],
};

/// Alle Lösungen eines Beispiels als Schaltungen (ohne ihre Kommentarfelder).
List<Map<String, Object?>> _loesungen(String ordner) => [
  for (final f in Directory('$ordner/loesungen').listSync().whereType<File>())
    if (f.path.endsWith('.json'))
      {'bloecke': (jsonDecode(_lies(f.path)) as Map)['bloecke']},
];

void main() {
  late JsPruefkern pruefkern;
  late KernZugriff kern;
  late Bewertung bewertung;

  setUpAll(() async {
    pruefkern = await JsPruefkern.laden();
    kern = await KernZugriff.laden();
    bewertung = Bewertung(pruefkern);
  });
  tearDownAll(() {
    pruefkern.freigeben();
    kern.freigeben();
  });

  group('Beispiel aus dem Ticket', () {
    test('die richtige Lösung bekommt alle Punkte ohne Korrektur', () {
      final b = bewertung.bewerte(_aufgabe(korrekturAufgabe), [
        _schaltung(korrekturMuster),
      ]).single;
      expect(b.punkte, b.hoechstpunkte);
      expect(b.korrektur, isNull);
    });

    test(
      'fehlende Negation: Punkte nach Verhalten, die Korrektur nennt sie',
      () {
        final b = bewertung.bewerte(_aufgabe(korrekturAufgabe), [
          _schaltung(korrekturFehler),
        ]).single;
        final punkte = {for (final r in b.ergebnisse) r.id: r.erreicht};
        expect(punkte['ein'], 0, reason: 'verletzt, keine Gutschrift');
        expect(punkte['haelt'], 0);
        expect(punkte['aus'], 0);
        expect(punkte['kein_anlauf'], 1);
        expect(b.punkte, 1);
        final k = b.korrektur!;
        expect(k.text, 'Am Eingang R von B1 fehlt eine Negation.');
        expect(k.hinweis, [1, 1, 1, 0]);
        expect(k.baustein, 'B1');
        final ein = b.ergebnisse.firstWhere((r) => r.id == 'ein');
        expect(ein.erfuellt, isFalse);
        expect(ein.gegenbeispiel, isNotEmpty);
        expect(
          berichtText(b),
          allOf(
            contains(
              'Einzelfehler: Am Eingang R von B1 fehlt eine Negation. '
              'Mit dieser einen Änderung erreicht die Schaltung die volle Punktzahl.',
            ),
            isNot(contains('trotzdem')),
          ),
        );
      },
    );

    test('Bericht schreibt und liest die Korrektur', () {
      final b = bewertung.bewerte(_aufgabe(korrekturAufgabe), [
        _schaltung(korrekturFehler),
      ]).single;
      final zurueck = jsonEncode(
        Bericht.ausJsonText(jsonEncode(b.alsJson())).alsJson(),
      );
      expect(zurueck, jsonEncode(b.alsJson()));
      expect(
        (b.alsJson()['korrektur'] as Map).keys,
        unorderedEquals(['text', 'hinweis', 'baustein']),
      );
    });

    test(
      'eine leere Abgabe und die Ausgangsstellung bekommen keine Punkte',
      () {
        final b = bewertung.bewerte(_aufgabe(korrekturAufgabe), [
          Schaltung.leer,
        ]).single;
        expect(b.punkte, 0);
        expect(b.korrektur, isNull);
      },
    );

    test('ein betrifft in der Aufgabe ändert nichts', () {
      final j =
          jsonDecode(jsonEncode(korrekturAufgabe)) as Map<String, Object?>;
      for (final a in j['anforderungen'] as List) {
        (a as Map)['betrifft'] = ['S3'];
      }
      final mit = bewertung.bewerte(_aufgabe(j), [
        _schaltung(korrekturFehler),
      ]).single;
      final ohne = bewertung.bewerte(_aufgabe(korrekturAufgabe), [
        _schaltung(korrekturFehler),
      ]).single;
      expect(
        jsonEncode(ohne.mitMs(0).alsJson()),
        jsonEncode(mit.mitMs(0).alsJson()),
      );
    });
  });

  group('Prüfbeispiel Steinmühle', () {
    const name = 'pruefbeispiel';
    late Logikaufgabe aufgabe;

    setUpAll(() {
      aufgabe = _aufgabe(pruefbeispielAufgabe);
      kern.ladeAufgabe(name, pruefbeispielAufgabe);
    });

    Bericht bewerte(Map<String, Object?> s) =>
        bewertung.bewerte(aufgabe, [_schaltung(s)]).single;

    List<String> verletzt(Bericht b) => [
      for (final r in b.ergebnisse)
        if (!r.erfuellt && r.punkte > 0) r.id,
    ];

    /// Die Korrektur angewandt ergibt die volle Punktzahl.
    void erwarteHeilung(Map<String, Object?> s, Bericht b) {
      final antwort = kern.antwortListe(name, s);
      final heil = kern.anwenden(name, antwort, b.korrektur!.hinweis);
      expect(heil, isNotNull);
      final r = kern.bewerteListe(name, heil) as List;
      expect(r[0], b.hoechstpunkte);
    }

    test('die Musterlösung bekommt 25 Punkte, keine Korrektur', () {
      final b = bewerte(pruefbeispielMuster);
      expect((b.punkte, b.hoechstpunkte), (25, 25));
      expect(b.korrektur, isNull);
    });

    test('B001 Pin 1 an I6: 23 Punkte, Korrektur nennt S4', () {
      final s = pruefbeispielLoesungen['B001 Pin 1 an I6']!;
      final b = bewerte(s);
      expect(b.punkte, 23);
      expect(verletzt(b), ['muehle_aus_s4']);
      expect(
        b.korrektur!.text,
        'Eingang 1 von B001 ist falsch angeschlossen; dorthin gehört S4.',
      );
      erwarteHeilung(s, b);
    });

    test('B001 Pin 1 an B003 (Rückführung): 0 Punkte, dieselbe Korrektur', () {
      final s = pruefbeispielLoesungen['B001 Pin 1 an B003']!;
      final b = bewerte(s);
      expect(b.punkte, 0);
      expect(
        b.korrektur!.text,
        'Eingang 1 von B001 ist falsch angeschlossen; dorthin gehört S4.',
      );
      erwarteHeilung(s, b);
    });

    test('Negation zu viel an S von B002: 20 Punkte', () {
      final s = pruefbeispielLoesungen['B002 Negation an S']!;
      final b = bewerte(s);
      expect(b.punkte, 20);
      expect(verletzt(b), ['anlauf_muehle', 'muehle_ein']);
      expect(
        b.korrektur!.text,
        'Am Eingang S von B002 ist eine Negation zu viel.',
      );
      erwarteHeilung(s, b);
    });

    test('ohne Band: 11 Punkte, keine Korrektur', () {
      final b = bewerte(pruefbeispielLoesungen['ohne Band']!);
      expect(b.punkte, 11);
      expect(b.korrektur, isNull);
      final halt = b.ergebnisse.firstWhere((r) => r.id == 'band_halt');
      expect(halt.erreicht, 0);
    });

    test('B003 Pin 2 an I4: 23 Punkte, eine Korrektur führt zu 25', () {
      final s = pruefbeispielLoesungen['B003 Pin 2 an I4']!;
      final b = bewerte(s);
      expect(b.punkte, 23);
      expect(verletzt(b), ['band_ein']);
      expect(
        b.korrektur!.text,
        startsWith(
          'Eingang 2 von B003 ist falsch angeschlossen; dorthin gehört',
        ),
      );
      erwarteHeilung(s, b);
    });

    test('ein Pin an einem Eingang ohne Aufgabe: gesucht wie unbeschaltet, genannt als angeschlossen', () {
      final fremd = pruefbeispielMit({
        'id': 'B001',
        'typ': 'OR',
        'ein': ['I9', 'I6'],
        'neg_ein': [1, 2],
      });
      final offen = pruefbeispielMit({
        'id': 'B001',
        'typ': 'OR',
        'ein': [null, 'I6'],
        'neg_ein': [1, 2],
      });
      final bf = kern.bericht(name, fremd, fremde: true);
      final bo = kern.bericht(name, offen);
      expect(bf['punkte'], bo['punkte']);
      final kf = bf['korrektur']! as Map;
      final ko = bo['korrektur']! as Map;
      expect(kf['hinweis'], ko['hinweis']);
      expect(
        kf['text'],
        'Eingang 1 von B001 ist falsch angeschlossen; dorthin gehört S4.',
      );
      expect(
        ko['text'],
        'Eingang 1 von B001 ist nicht angeschlossen; dorthin gehört S4.',
      );
    });

    test('bei mehreren Korrekturen gilt die erste der festen Reihenfolge', () {
      var mehrere = 0;
      for (final s in pruefbeispielLoesungen.values) {
        final antwort = kern.antwortListe(name, s);
        final voll = kern.hoechstpunkte(name);
        final heilend = <List<int>>[];
        for (final h in kern.hinweise(name, antwort)) {
          final neu = kern.anwenden(name, antwort, h);
          if (neu == null) continue;
          final r = kern.bewerteListe(name, neu);
          if (r is List &&
              (r[1] as List)[0] is List &&
              ((r[1] as List)[0] as List)[0] != 0 &&
              r[0] == voll) {
            heilend.add(h);
          }
        }
        expect(
          kern.suche(name, antwort),
          heilend.isEmpty ? isNull : heilend.first,
        );
        if (heilend.length > 1) mehrere++;
      }
      expect(mehrere, greaterThan(0), reason: 'kein Fall mit mehreren');
    });

    test('jede Ein-Schritt-Änderung der Musterlösung, die nicht schwingt und Punkte kostet, hat eine Korrektur', () {
      final antwort = kern.antwortListe(name, pruefbeispielMuster);
      final voll = kern.hoechstpunkte(name);
      var kosten = 0;
      for (final h in kern.hinweise(name, antwort)) {
        final geaendert = kern.anwenden(name, antwort, h);
        if (geaendert == null) continue;
        final r = kern.bewerteListe(name, geaendert);
        if (r is! List || ((r[1] as List)[0] as List)[0] == 0 || r[0] == voll) {
          continue;
        }
        kosten++;
        final k = kern.suche(name, geaendert);
        expect(k, isNotNull, reason: 'Änderung $h');
        final heil =
            kern.bewerteListe(name, kern.anwenden(name, geaendert, k!)) as List;
        expect(heil[0], voll, reason: 'Änderung $h, Korrektur $k');
      }
      expect(kosten, 221);
    });
  });

  group('Beispiel muehle-band', () {
    final ordner = 'test/logik/beispiele/muehle-band';

    test('eine Korrektur, die nichts mehr laufen lässt, gibt es nicht', () {
      // gefaehrlich_notaus_fehlt: Das Abklemmen der Mühle ließe „Not-Aus
      // schaltet ab“ leer erfüllen, erreicht aber nicht die volle Punktzahl.
      final j =
          jsonDecode(_lies('$ordner/aufgabe.json')) as Map<String, Object?>;
      final s = jsonDecode(
        _lies('$ordner/loesungen/gefaehrlich_notaus_fehlt.json'),
      ) as Map<String, Object?>;
      final b = bewertung.bewerte(_aufgabe(j), [_schaltung(s)]).single;
      expect(b.korrektur, isNull);
      expect(b.punkte, 10);
    });

    test(
      'fehler_negation_fehlt: die fehlende Negation am Ausgang von B001',
      () {
        final j =
            jsonDecode(_lies('$ordner/aufgabe.json')) as Map<String, Object?>;
        final s = jsonDecode(
          _lies('$ordner/loesungen/fehler_negation_fehlt.json'),
        ) as Map<String, Object?>;
        final b = bewertung.bewerte(_aufgabe(j), [_schaltung(s)]).single;
        final k = b.korrektur!;
        expect(k.text, 'Am Ausgang von B001 fehlt eine Negation.');
        expect(k.hinweis, [1, 1, 4, 0]);
        expect(b.punkte, 7);
      },
    );

    test('jede Ein-Schritt-Änderung der Musterlösung, die nicht schwingt und Punkte kostet, hat eine Korrektur', () {
      final j =
          jsonDecode(_lies('$ordner/aufgabe.json')) as Map<String, Object?>;
      kern.ladeAufgabe('muehle-band', j);
      final antwort = kern.antwortListe(
        'muehle-band',
        (j['musterloesung']! as Map).cast(),
      );
      final voll = kern.hoechstpunkte('muehle-band');
      var kosten = 0;
      for (final h in kern.hinweise('muehle-band', antwort)) {
        final geaendert = kern.anwenden('muehle-band', antwort, h);
        if (geaendert == null) continue;
        final r = kern.bewerteListe('muehle-band', geaendert);
        if (r is! List || ((r[1] as List)[0] as List)[0] == 0 || r[0] == voll) {
          continue;
        }
        kosten++;
        final k = kern.suche('muehle-band', geaendert);
        expect(k, isNotNull, reason: 'Änderung $h');
        final heil = kern.bewerteListe(
          'muehle-band',
          kern.anwenden('muehle-band', geaendert, k!),
        ) as List;
        expect(heil[0], voll, reason: 'Änderung $h, Korrektur $k');
      }
      expect(kosten, greaterThan(100));
    });

    test('jede gefundene Korrektur der Beispiellösungen führt zur vollen Punktzahl', () {
      // Es gibt keine Sonderregel für offene Pins: Eine Änderung zählt als
      // Korrektur, wenn die Schaltung danach die volle Punktzahl erreicht.
      final j =
          jsonDecode(_lies('$ordner/aufgabe.json')) as Map<String, Object?>;
      kern.ladeAufgabe('muehle-band', j);
      final voll = kern.hoechstpunkte('muehle-band');
      for (final s in _loesungen(ordner)) {
        final antwort = kern.antwortListe('muehle-band', s);
        final k = kern.suche('muehle-band', antwort);
        if (k == null) continue;
        final heil = kern.bewerteListe(
          'muehle-band',
          kern.anwenden('muehle-band', antwort, k),
        ) as List;
        expect(heil[0], voll);
      }
    });
  });

  group('Suche', () {
    test('die Punkte des Berichts sind die von bewerteListe; mit Korrektur ist die korrigierte Schaltung voll, ohne erreicht keine Änderung die volle Punktzahl', () {
      var mitEinzelfehler = 0, ohneEinzelfehler = 0;
      for (final (eingaenge, bausteine, seed) in [(6, 6, 31), (6, 10, 32)]) {
        final z = erzeugeZufallsschaltungen(12, eingaenge, bausteine, seed);
        final schluessel = 'bericht-$eingaenge-$bausteine';
        kern.ladeAufgabe(schluessel, _leichtere(z.aufgabe));
        final voll = kern.hoechstpunkte(schluessel);
        for (final (k, s) in z.schaltungen.indexed) {
          final grund = 'Startwert $seed, Schaltung $k';
          final antwort = kern.antwortListe(schluessel, s);
          final r = kern.bewerteListe(schluessel, antwort);
          final b = kern.bericht(schluessel, s);
          expect(b['punkte'], (r as List)[0], reason: grund);
          final korrektur = b['korrektur'] as Map?;
          if (korrektur != null) {
            mitEinzelfehler++;
            final heil = kern.anwenden(schluessel, antwort, [
              for (final x in korrektur['hinweis'] as List) x as int,
            ]);
            final rk = kern.bewerteListe(schluessel, heil) as List;
            expect(rk[0], voll, reason: grund);
            expect((rk[1] as List)[0], [
              1,
              0,
              [],
              [],
            ], reason: '$grund schwingt');
          } else {
            ohneEinzelfehler++;
            for (final h in kern.hinweise(schluessel, antwort)) {
              final neu = kern.anwenden(schluessel, antwort, h);
              if (neu == null || r[0] == voll) continue;
              final rk = kern.bewerteListe(schluessel, neu);
              if (rk is! List || ((rk[1] as List)[0] as List)[0] == 0) continue;
              expect(rk[0], lessThan(voll), reason: '$grund, Änderung $h');
            }
          }
        }
      }
      printOnFailure('$mitEinzelfehler mit, $ohneEinzelfehler ohne Korrektur');
      expect(mitEinzelfehler, greaterThan(0));
      expect(ohneEinzelfehler, greaterThan(0));
    });

    test('die Abkürzungen ändern das Ergebnis nicht (Zufallsschaltungen)', () {
      var gefunden = 0, schaltungen = 0;
      for (final (eingaenge, bausteine, seed) in [(6, 6, 31), (6, 10, 32)]) {
        final z = erzeugeZufallsschaltungen(15, eingaenge, bausteine, seed);
        final schluessel = 'suche-$eingaenge-$bausteine';
        kern.ladeAufgabe(schluessel, _leichtere(z.aufgabe));
        for (final (k, s) in z.schaltungen.indexed) {
          final antwort = kern.antwortListe(schluessel, s);
          final voll = kern.suche(schluessel, antwort, ohneAbkuerzung: true);
          final kurz = kern.suche(schluessel, antwort);
          expect(kurz, voll, reason: 'Startwert $seed, Schaltung $k');
          schaltungen++;
          if (voll != null) gefunden++;
        }
      }
      printOnFailure('$gefunden von $schaltungen Schaltungen mit Korrektur');
      expect(gefunden, greaterThan(0));
    });

    test('Beispiele: dieselbe Korrektur mit und ohne Abkürzungen', () {
      for (final name in ['muehle-band', 'hauptschalter']) {
        final j = jsonDecode(
          _lies('test/logik/beispiele/$name/aufgabe.json'),
        ) as Map<String, Object?>;
        kern.ladeAufgabe(name, j);
        for (final s in _loesungen('test/logik/beispiele/$name')) {
          final antwort = kern.antwortListe(name, s);
          expect(
            kern.suche(name, antwort),
            kern.suche(name, antwort, ohneAbkuerzung: true),
          );
        }
      }
    });

    test('Prüfbeispiel: dieselbe Korrektur mit und ohne Abkürzungen', () {
      kern.ladeAufgabe('pruefbeispiel-suche', pruefbeispielAufgabe);
      final antwort = kern.antwortListe(
        'pruefbeispiel-suche',
        pruefbeispielMuster,
      );
      final voll = kern.hoechstpunkte('pruefbeispiel-suche');
      var verglichen = 0;
      final hinweise = kern.hinweise('pruefbeispiel-suche', antwort);
      for (var i = 0; i < hinweise.length; i += 7) {
        final geaendert = kern.anwenden(
          'pruefbeispiel-suche',
          antwort,
          hinweise[i],
        );
        if (geaendert == null) continue;
        final r = kern.bewerteListe('pruefbeispiel-suche', geaendert);
        if (r is! List || r[0] == voll) continue;
        expect(
          kern.suche('pruefbeispiel-suche', geaendert),
          kern.suche('pruefbeispiel-suche', geaendert, ohneAbkuerzung: true),
          reason: 'Änderung ${hinweise[i]}',
        );
        verglichen++;
      }
      expect(verglichen, greaterThan(10));
    });

    test('das Beispiel aus dem Ticket: die Korrektur ist die Negation', () {
      kern.ladeAufgabe('ticket', korrekturAufgabe);
      final antwort = kern.antwortListe('ticket', korrekturFehler);
      expect(kern.suche('ticket', antwort), [1, 1, 1, 0]);
    });

    test('eine Antwort mit drittem Eintrag ist keine gültige Antwort', () {
      kern.ladeAufgabe('ticket', korrekturAufgabe);
      final antwort = kern.antwortListe('ticket', korrekturFehler);
      expect(
        kern.bewerteListe('ticket', [
          ...antwort,
          [1, 1, 1, 0],
        ]),
        false,
      );
    });
  });

  group('Texte', () {
    String text(List<List<int>> bl, List<int> h, [List<String>? ids]) =>
        kern.rufe('LogoPruef.korrekturText', [
          korrekturAufgabe,
          ids ?? [for (var i = 1; i <= bl.length; i++) 'B$i'],
          bl,
          h,
        ]) as String;

    // [typ, q1..qK, neg]: 1 AND, 3 OR, 6 NOT, 7 RS (S, R).
    final bl = [
      [3, -1, -2, 0, 0, 0], // B1 ODER
      [7, 1, -2, 2], // B2 RS, R negiert
      [1, 1, 2, 0, 0, 0], // B3 UND
      [6, 3, 0], // B4 NICHT
    ];

    test('Negation fehlt oder ist zu viel, am Pin und am Ausgang', () {
      expect(
        text(bl, [1, 2, 0, 0]),
        'Am Eingang S von B2 fehlt eine Negation.',
      );
      expect(
        text(bl, [1, 2, 1, 0]),
        'Am Eingang R von B2 ist eine Negation zu viel.',
      );
      expect(
        text(bl, [1, 3, 1, 0]),
        'Am Eingang 2 von B3 fehlt eine Negation.',
      );
      expect(text(bl, [1, 4, 0, 0]), 'Am Eingang von B4 fehlt eine Negation.');
      expect(text(bl, [1, 3, 4, 0]), 'Am Ausgang von B3 fehlt eine Negation.');
    });

    test('Typtausch', () {
      expect(text(bl, [2, 1, 0, 1]), 'B1 ist kein ODER, sondern ein UND.');
      expect(
        text(bl, [2, 2, 0, 7]),
        'Bei B2 sind die Eingänge S und R vertauscht.',
      );
    });

    test('Verbindung', () {
      expect(
        text(bl, [3, 3, 2, -2]),
        'Eingang 2 von B3 ist falsch angeschlossen; dorthin gehört S4.',
      );
      expect(
        text(bl, [3, 1, 3, 4]),
        'Eingang 3 von B1 ist nicht angeschlossen; dorthin gehört B4.',
      );
      expect(
        text(bl, [3, 2, 2, 0]),
        'Eingang R von B2 sollte nicht angeschlossen sein.',
      );
    });
  });

  group('Meldungen der Aufgabenprüfung', () {
    test('ein betrifft mit unbekanntem Eingang stört den JS-Kern nicht', () {
      final j =
          jsonDecode(jsonEncode(korrekturAufgabe)) as Map<String, Object?>;
      ((j['anforderungen'] as List).first as Map)['betrifft'] = ['S9'];
      j['musterloesung'] = korrekturMuster;
      expect(bewertung.pruefeAufgabe(_aufgabe(j)), isEmpty);
    });
  });

  group('Auswertung für die STACK-Frage', () {
    ({int punkte, int z, String text}) lies(String auswertung) {
      final teile = auswertung.split(';');
      return (
        punkte: int.parse(teile[0]),
        z: int.parse(teile[1]),
        text: teile.sublist(2).join(';'),
      );
    }

    int hash(Map<String, Object?> s, String schluessel, List<Object?> w) {
      final a = lies(w[1] as String);
      final zahlen = (jsonDecode(w[0] as String) as List).expand<Object?>(
        (x) => x is List ? x.expand<Object?>((y) => y is List ? y : [y]) : [x],
      );
      return kern.rufe('LogoPruef.kennzeichen', [
        98765,
        4711,
        zahlen.toList(),
        a.punkte,
        a.text,
      ]) as int;
    }

    setUp(() => kern.ladeAufgabe('ticket', korrekturAufgabe));

    test('innerhalb des Budgets genau eine vollständige Auswertung', () {
      final w = kern.auswerten('ticket', korrekturFehler);
      expect(w, hasLength(1));
      final a = lies(w.single[1] as String);
      expect(a.punkte, 1);
      expect(a.z, hash(korrekturFehler, 'ticket', w.single));
      expect(
        a.text,
        startsWith(
          'Nur ein Fehler: Am Eingang R von B1 fehlt eine Negation. '
          'Mit dieser einen Änderung bekommt die Schaltung die volle Punktzahl. '
          'Nicht erfüllt: ',
        ),
      );
      expect(a.text, isNot(contains('"')));
    });

    test('ohne Suche (richtige Lösung) bleibt der Text leer', () {
      final w = kern.auswerten('ticket', korrekturMuster);
      expect(w, hasLength(1));
      final a = lies(w.single[1] as String);
      expect((a.punkte, a.text), (4, ''));
    });

    test(
      'dauert die Suche länger: dieselben Punkte, die Korrektur kommt dazu',
      () {
        // Die Korrektur dieser Lösung steht weit hinten in der Reihenfolge der
        // Suche, sie läuft also in mehreren Stücken. Das Budget 0 macht das vom
        // Takt der Uhr unabhängig.
        kern.ladeAufgabe('pruefbeispiel', pruefbeispielAufgabe);
        final s = pruefbeispielLoesungen['B003 Pin 2 an I4']!;
        final w = kern.auswerten('pruefbeispiel', s, budgetMs: 0);
        expect(w, hasLength(2));
        final a = [for (final x in w) lies(x[1] as String)];
        expect(a.first.text, isNot(contains('Nur ein Fehler')));
        expect(a.last.text, startsWith('Nur ein Fehler: '));
        expect(a.first.punkte, a.last.punkte);
        expect(a.first.punkte, 23, reason: 'nie eine Auswertung ohne Punkte');
        for (final (i, x) in a.indexed) {
          expect(x.z, hash(s, 'pruefbeispiel', w[i]), reason: 'Hash $i');
        }
        // Beide Schreibvorgänge tragen dieselbe Zahlenliste: Schaltung und
        // Auswertung gehören immer zusammen.
        expect({for (final x in w) x[0]}, hasLength(1));
      },
    );

    test('findet die längere Suche keine Korrektur, bleibt es bei einer', () {
      kern.ladeAufgabe('pruefbeispiel', pruefbeispielAufgabe);
      final s = pruefbeispielLoesungen['ohne Band']!;
      final w = kern.auswerten('pruefbeispiel', s, budgetMs: 0);
      expect(w, hasLength(1));
      final a = lies(w.single[1] as String);
      expect(a.punkte, 11);
      expect(a.text, isNot(contains('Nur ein Fehler')));
      expect(a.z, hash(s, 'pruefbeispiel', w.single));
    });

    test('eine neue Änderung verwirft die laufende Suche', () {
      final laufende = <String>[];
      final r = kern.rufe('T.verwerfen', [
        'ticket',
        korrekturFehler,
        korrekturMuster,
      ]) as List;
      for (final x in r) {
        laufende.add((x as List)[1] as String);
      }
      // Die Suche zur ersten Schaltung bricht ab; zuletzt steht die zweite da.
      final a = lies(laufende.last);
      expect(a.punkte, 4);
      expect(r.map((x) => (x as List)[0]).toSet(), hasLength(2));
    });

    test('Kennung und Schlüssel gehen in den Hash ein', () {
      final a = kern.auswerten('ticket', korrekturFehler);
      final b = kern.auswerten('ticket', korrekturFehler, kennung: 4712);
      final c = kern.auswerten('ticket', korrekturFehler, geheim: 1);
      final z = [
        for (final w in [a, b, c]) lies(w.single[1] as String).z,
      ];
      expect(z.toSet(), hasLength(3));
    });

    test('ohne Feedback der Aufgabe bleibt der Text leer', () {
      final j =
          jsonDecode(jsonEncode(korrekturAufgabe)) as Map<String, Object?>;
      j['anzeige'] = {'feedback': false};
      kern.ladeAufgabe('ohne', j);
      final w = kern.auswerten('ohne', korrekturFehler);
      final a = lies(w.single[1] as String);
      expect((a.punkte, a.text), (1, ''));
    });

    test('Text ohne Zeichen, die Maxima oder STACK stören', () {
      final t = kern.rufe('LogoPruef.bereinigeText', [
        'a "b" \\ c <d> & e\nf \u{1F600} Äß „x“',
      ]) as String;
      expect(t, "a 'b' / c d e f ? Äß „x“".replaceAll('  ', ' '));
    });
  });
}
