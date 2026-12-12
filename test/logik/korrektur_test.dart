// Die Korrektursuche (Ticket 19): ein einzelner Fehler in der Schaltung kippt
// mehrere Anforderungen; die nicht vom Fehler betroffenen zählen trotzdem. Der
// JS-Kern sucht die Korrektur, rechnet die Punkte und schreibt die Auswertung
// für die STACK-Frage. Die Gleichheit mit dem Maxima-Kern prüft
// `kern_vergleich_test.dart`, die Abnahme in Maxima `abnahme_test.dart`.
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
import '../support/zufall.dart';

Logikaufgabe _aufgabe(Map<String, Object?> j) =>
    Logikaufgabe.ausJson(JsonObjekt.von(j, 'Aufgabe'));

Schaltung _schaltung(Map<String, Object?> j) =>
    Schaltung.ausJson(JsonObjekt.von(j, 'Schaltung'));

String _lies(String pfad) => File(pfad).readAsStringSync();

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
      'fehlende Negation: Einschalten zählt, Halten und Ausschalten nicht',
      () {
        final b = bewertung.bewerte(_aufgabe(korrekturAufgabe), [
          _schaltung(korrekturFehler),
        ]).single;
        final punkte = {for (final r in b.ergebnisse) r.id: r.erreicht};
        expect(punkte['ein'], 1, reason: 'Einschalten zählt (betrifft S3)');
        expect(punkte['haelt'], 0, reason: 'Halten betrifft S4');
        expect(punkte['aus'], 0, reason: 'Ausschalten betrifft S4');
        expect(punkte['kein_anlauf'], 1);
        expect(b.punkte, 2);
        final k = b.korrektur!;
        expect(k.text, 'Am Eingang R von B1 fehlt vermutlich eine Negation.');
        expect(k.hinweis, [1, 1, 1, 0]);
        expect(k.ort, ['S4']);
        expect(k.zaehlt, ['ein']);
        expect(k.gewinn, 1);
        // Der Fehler selbst bleibt verletzt, zählt aber dank der Korrektur.
        final ein = b.ergebnisse.firstWhere((r) => r.id == 'ein');
        expect((ein.erfuellt, ein.durchKorrektur), (false, true));
        expect(ein.gegenbeispiel, isNotEmpty);
        expect(
          berichtText(b),
          allOf(
            contains('Vermutlich ein einzelner Fehler: Am Eingang R von B1'),
            contains('zählt trotzdem (vermutete Korrektur)'),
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

    test('ohne betrifft zählt nie etwas über eine Korrektur', () {
      final j =
          jsonDecode(jsonEncode(korrekturAufgabe)) as Map<String, Object?>;
      for (final a in j['anforderungen'] as List) {
        (a as Map).remove('betrifft');
      }
      final b = bewertung.bewerte(_aufgabe(j), [
        _schaltung(korrekturFehler),
      ]).single;
      expect(b.korrektur, isNull);
      expect(b.punkte, 1);
    });
  });

  group('Beispiel muehle-band', () {
    test('eine Korrektur, die nichts mehr laufen lässt, bringt keine Punkte', () {
      // gefaehrlich_notaus_fehlt: Eine Korrektur, die die Mühle abklemmt, würde
      // „Not-Aus schaltet ab“ leer erfüllen; die Voraussetzung „läuft überhaupt
      // einmal“ gilt in der korrigierten Schaltung nicht.
      final j = jsonDecode(
        _lies('test/logik/beispiele/muehle-band/aufgabe.json'),
      ) as Map<String, Object?>;
      final s = jsonDecode(
        _lies(
          'test/logik/beispiele/muehle-band/loesungen/gefaehrlich_notaus_fehlt.json',
        ),
      ) as Map<String, Object?>;
      final b = bewertung.bewerte(_aufgabe(j), [_schaltung(s)]).single;
      expect(b.korrektur, isNull);
      expect(b.punkte, 10);
    });
  });

  group('Fehlerort', () {
    test(
      'fehler_negation_fehlt: die fehlende Negation am Ausgang von B001',
      () {
        final j = jsonDecode(
          _lies('test/logik/beispiele/muehle-band/aufgabe.json'),
        ) as Map<String, Object?>;
        final s = jsonDecode(
          _lies(
            'test/logik/beispiele/muehle-band/loesungen/fehler_negation_fehlt.json',
          ),
        ) as Map<String, Object?>;
        final b = bewertung.bewerte(_aufgabe(j), [_schaltung(s)]).single;
        final k = b.korrektur!;
        expect(k.text, 'Am Ausgang von B001 fehlt vermutlich eine Negation.');
        expect(k.hinweis, [1, 1, 4, 0]);
        expect(b.punkte, 8);
      },
    );

    test('das Negieren eines offenen Pins bringt nie Punkte', () {
      final beispiele = <(String, Map<String, Object?>, Map<String, Object?>)>[
        ('ticket', korrekturAufgabe, korrekturFehler),
      ];
      final ordner = 'test/logik/beispiele/muehle-band';
      final aufgabe =
          jsonDecode(_lies('$ordner/aufgabe.json')) as Map<String, Object?>;
      for (final s in _loesungen(ordner)) {
        beispiele.add(('muehle-band', aufgabe, s));
      }
      var offene = 0;
      for (final (name, aufgabeJson, schaltung) in beispiele) {
        kern.ladeAufgabe(name, aufgabeJson);
        final antwort = kern.antwortListe(name, schaltung);
        final bl = (antwort[0] as List).cast<List<Object?>>();
        for (final (j, baustein) in bl.indexed) {
          final stellen = baustein.length - 2;
          for (var pin = 0; pin < stellen; pin++) {
            if (baustein[1 + pin] != 0) continue;
            offene++;
            final r = kern.bewerteListe(name, [
              antwort[0],
              antwort[1],
              [1, j + 1, pin, 0],
            ]);
            final ohne = kern.bewerteListe(name, [antwort[0], antwort[1]]);
            expect(
              r,
              ohne,
              reason: '$name, Baustein ${j + 1}, offener Pin ${pin + 1}',
            );
          }
        }
      }
      expect(offene, greaterThan(0));
    });
  });

  group('Meldungen der Aufgabenprüfung', () {
    test('betrifft nennt einen unbekannten Eingang', () {
      final j =
          jsonDecode(jsonEncode(korrekturAufgabe)) as Map<String, Object?>;
      ((j['anforderungen'] as List).first as Map)['betrifft'] = ['S9'];
      j['musterloesung'] = korrekturMuster;
      final meldungen = bewertung.pruefeAufgabe(_aufgabe(j));
      expect(meldungen.join(' '), contains('betrifft'));
      expect(meldungen.join(' '), contains('S9'));
    });

    test('Anforderungen ohne betrifft sind ein Hinweis, kein Fehler', () {
      final j =
          jsonDecode(jsonEncode(korrekturAufgabe)) as Map<String, Object?>;
      expect(bewertung.hinweise(_aufgabe(j)), isEmpty);
      final anf = (j['anforderungen'] as List).cast<Map<String, Object?>>();
      anf[1].remove('betrifft');
      anf[2].remove('betrifft');
      final h = bewertung.hinweise(_aufgabe(j));
      expect(h, hasLength(1));
      expect(h.single, contains('ein, haelt'));
    });
  });

  group('Suche', () {
    test('die Abkürzungen ändern das Ergebnis nicht (Zufallsschaltungen)', () {
      var gefunden = 0, schaltungen = 0;
      for (final (eingaenge, bausteine, seed) in [
        (6, 6, 31),
        (6, 10, 32),
        (7, 12, 33),
      ]) {
        final z = erzeugeZufallsschaltungen(25, eingaenge, bausteine, seed);
        final schluessel = 'suche-$eingaenge-$bausteine';
        kern.ladeAufgabe(schluessel, z.aufgabe);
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

    test('die Reihenfolge ist fest: bei Gleichstand die erste Korrektur', () {
      kern.ladeAufgabe('ticket', korrekturAufgabe);
      final antwort = kern.antwortListe('ticket', korrekturFehler);
      // Negation am R-Pin ([1,1,1,0]) und Abklemmen von R ([3,1,2,0]) bringen
      // dasselbe; die Negationen kommen vor den Verbindungen.
      expect(kern.suche('ticket', antwort), [1, 1, 1, 0]);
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
        'Am Eingang S von B2 fehlt vermutlich eine Negation.',
      );
      expect(
        text(bl, [1, 2, 1, 0]),
        'Am Eingang R von B2 ist vermutlich eine Negation zu viel.',
      );
      expect(
        text(bl, [1, 3, 1, 0]),
        'Am Eingang 2 von B3 fehlt vermutlich eine Negation.',
      );
      expect(
        text(bl, [1, 4, 0, 0]),
        'Am Eingang von B4 fehlt vermutlich eine Negation.',
      );
      expect(
        text(bl, [1, 3, 4, 0]),
        'Am Ausgang von B3 fehlt vermutlich eine Negation.',
      );
    });

    test('Typtausch', () {
      expect(
        text(bl, [2, 1, 0, 1]),
        'B1 ist vermutlich kein ODER, sondern ein UND.',
      );
      expect(
        text(bl, [2, 2, 0, 7]),
        'Bei B2 sind vermutlich die Eingänge S und R vertauscht.',
      );
    });

    test('Verbindung', () {
      expect(
        text(bl, [3, 3, 2, -2]),
        'Eingang 2 von B3 ist vermutlich falsch angeschlossen; vermutlich gehört S4 dorthin.',
      );
      expect(
        text(bl, [3, 1, 3, 4]),
        'Eingang 3 von B1 ist vermutlich nicht angeschlossen; vermutlich gehört B4 dorthin.',
      );
      expect(
        text(bl, [3, 2, 2, 0]),
        'Eingang R von B2 sollte vermutlich nicht angeschlossen sein.',
      );
    });
  });

  group('Auswertung für die STACK-Frage', () {
    ({int punkte, int z, int offen, String text}) lies(String auswertung) {
      final teile = auswertung.split(';');
      return (
        punkte: int.parse(teile[0]),
        z: int.parse(teile[1]),
        offen: int.parse(teile[2]),
        text: teile.sublist(3).join(';'),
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
        a.offen,
        a.text,
      ]) as int;
    }

    setUp(() => kern.ladeAufgabe('ticket', korrekturAufgabe));

    test('innerhalb des Budgets genau eine vollständige Auswertung', () {
      final w = kern.auswerten('ticket', korrekturFehler);
      expect(w, hasLength(1));
      final a = lies(w.single[1] as String);
      expect((a.punkte, a.offen), (2, 0));
      expect(a.z, hash(korrekturFehler, 'ticket', w.single));
      expect(
        a.text,
        contains('Am Eingang R von B1 fehlt vermutlich eine Negation.'),
      );
      expect(a.text, isNot(contains('"')));
    });

    test('ohne Suche (richtige Lösung) bleibt der Text leer', () {
      final w = kern.auswerten('ticket', korrekturMuster);
      expect(w, hasLength(1));
      final a = lies(w.single[1] as String);
      expect((a.punkte, a.offen, a.text), (4, 0, ''));
    });

    test('dauert die Suche länger: erst offen, dann nie schlechter, am Ende fertig', () {
      final w = kern.auswerten('ticket', korrekturFehler, budgetMs: 0);
      expect(w.length, greaterThanOrEqualTo(2));
      final a = [for (final x in w) lies(x[1] as String)];
      expect(a.first.offen, 1, reason: 'zuerst die Grundbewertung mit Vermerk');
      expect(a.first.punkte, 1, reason: 'ohne Korrektur');
      expect(a.last.offen, 0);
      expect(a.last.punkte, 2);
      for (final x in a.take(a.length - 1)) {
        expect(x.offen, 1, reason: 'nur die letzte Auswertung ist fertig');
      }
      var davor = 0;
      for (final (i, x) in a.indexed) {
        expect(x.punkte, greaterThanOrEqualTo(davor), reason: 'Schreiben $i');
        expect(x.z, hash(korrekturFehler, 'ticket', w[i]), reason: 'Hash $i');
        davor = x.punkte;
      }
      // Alle Schreibvorgänge tragen dieselbe Zahlenliste: Schaltung und
      // Auswertung gehören immer zusammen.
      expect({for (final x in w) x[0]}, hasLength(1));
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
      expect((a.punkte, a.offen), (4, 0));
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
      expect((a.punkte, a.text), (2, ''));
    });

    test('Text ohne Zeichen, die Maxima oder STACK stören', () {
      final t = kern.rufe('LogoPruef.bereinigeText', [
        'a "b" \\ c <d> & e\nf \u{1F600} Äß „x“',
      ]) as String;
      expect(t, "a 'b' / c d e f ? Äß „x“".replaceAll('  ', ' '));
    });
  });
}
